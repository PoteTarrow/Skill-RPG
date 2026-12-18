# 簡易動作テスト: godot --headless --path . -s tools/test_combat.gd
extends SceneTree

var _fails := 0

func _check(cond: bool, msg: String) -> void:
	print(("OK   " if cond else "FAIL ") + msg)
	if not cond:
		_fails += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	var player: Player = main.get_node("Player")
	main._spawn_timer = 9999.0  # テスト中は自動で湧かせない
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await _frames(2)

	# 移動
	var start := player.global_position
	Input.action_press("move_right")
	await _frames(30)
	Input.action_release("move_right")
	_check(player.global_position.x > start.x + 50.0, "右に移動できる (%.0f -> %.0f)" % [start.x, player.global_position.x])

	# 壁で止まる
	Input.action_press("move_left")
	await _frames(400)
	Input.action_release("move_left")
	_check(player.global_position.x > -600.0, "壁を抜けない (x=%.0f)" % player.global_position.x)
	player.global_position = Vector2.ZERO
	await _frames(2)

	# 攻撃で敵を倒す
	var enemy: Enemy = load("res://scenes/enemy.tscn").instantiate()
	enemy.position = Vector2(40, 0)
	enemy.sight_range = 0.0
	enemy.killed.connect(main._on_enemy_killed)
	main.get_node("Enemies").add_child(enemy)
	await _frames(1)
	player.facing = Vector2.RIGHT
	player._attack()
	_check(enemy.hp == enemy.max_hp - player.attack_damage, "攻撃が当たる (hp=%d)" % enemy.hp)
	var kills_before: int = main.kills
	for i in 5:
		if not is_instance_valid(enemy):
			break
		player._attack_timer = 0
		player.facing = (enemy.global_position - player.global_position).normalized()
		player._attack()
		await _frames(1)
	_check(not is_instance_valid(enemy), "HP30の敵を倒せる")
	_check(main.kills == kills_before + 1, "倒した数が増える")

	# 後ろの敵には当たらない
	var e2: Enemy = load("res://scenes/enemy.tscn").instantiate()
	e2.position = Vector2(-55, 0)
	e2.sight_range = 0.0
	main.get_node("Enemies").add_child(e2)
	await _frames(1)
	player._attack_timer = 0
	player.facing = Vector2.RIGHT
	player._attack()
	_check(e2.hp == e2.max_hp, "背後の敵には当たらない")

	# 敵が追ってきて接触ダメージ
	e2.sight_range = 400.0
	await _frames(60)
	_check(player.hp < player.max_hp, "敵に触れるとダメージ (hp=%d)" % player.hp)
	var hp_after := player.hp
	await _frames(10)
	_check(player.hp == hp_after, "無敵時間中は連続で減らない")

	# 死亡
	player._invincible_timer = 0
	player.take_damage(999)
	_check(player.is_dead(), "HP0でやられる")
	_check(main.get_node("HUD/MessageLabel").text != "", "やられたメッセージ表示")

	print("RESULT: %s" % ("PASS" if _fails == 0 else "%d FAIL" % _fails))
	quit(_fails)
