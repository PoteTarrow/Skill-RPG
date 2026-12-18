extends Node2D
## 試作用のフィールド: 壁で囲った部屋に敵が湧き続ける。

const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const ARENA := Rect2(-600, -400, 1200, 800)
const MAX_ENEMIES := 6
const SPAWN_INTERVAL := 2.0

@onready var player: Player = $Player
@onready var hp_label: Label = $HUD/HPLabel
@onready var info_label: Label = $HUD/InfoLabel
@onready var message_label: Label = $HUD/MessageLabel

var kills := 0
var _spawn_timer := 0.0


func _ready() -> void:
	randomize()
	_build_walls()
	player.hp_changed.connect(_on_player_hp_changed)
	player.died.connect(_on_player_died)
	_on_player_hp_changed(player.hp, player.max_hp)
	message_label.text = ""
	_update_info()
	for i in 3:
		_spawn_enemy()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if player.is_dead():
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_INTERVAL
		if get_tree().get_nodes_in_group("enemy").size() < MAX_ENEMIES:
			_spawn_enemy()


func _spawn_enemy() -> void:
	var pos := Vector2.ZERO
	for attempt in 10:
		pos = Vector2(
			randf_range(ARENA.position.x + 40, ARENA.end.x - 40),
			randf_range(ARENA.position.y + 40, ARENA.end.y - 40))
		if pos.distance_to(player.global_position) > 250.0:
			break
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	enemy.position = pos
	enemy.killed.connect(_on_enemy_killed)
	$Enemies.add_child(enemy)


func _build_walls() -> void:
	var t := 20.0
	var r := ARENA
	var rects := [
		Rect2(r.position.x - t, r.position.y - t, r.size.x + t * 2, t),
		Rect2(r.position.x - t, r.end.y, r.size.x + t * 2, t),
		Rect2(r.position.x - t, r.position.y, t, r.size.y),
		Rect2(r.end.x, r.position.y, t, r.size.y),
	]
	for rect in rects:
		var body := StaticBody2D.new()
		body.collision_layer = 4  # wall
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		shape.position = rect.get_center()
		body.add_child(shape)
		add_child(body)


func _draw() -> void:
	# 床と壁(仮表示)
	draw_rect(ARENA, Color(0.16, 0.2, 0.17))
	var step := 64.0
	var x := ARENA.position.x
	while x <= ARENA.end.x:
		draw_line(Vector2(x, ARENA.position.y), Vector2(x, ARENA.end.y), Color(1, 1, 1, 0.05))
		x += step
	var y := ARENA.position.y
	while y <= ARENA.end.y:
		draw_line(Vector2(ARENA.position.x, y), Vector2(ARENA.end.x, y), Color(1, 1, 1, 0.05))
		y += step
	draw_rect(ARENA.grow(10), Color(0.45, 0.4, 0.35), false, 20.0)


func _on_player_hp_changed(hp: int, max_hp: int) -> void:
	hp_label.text = "HP %d / %d" % [hp, max_hp]


func _on_enemy_killed() -> void:
	kills += 1
	_update_info()


func _update_info() -> void:
	info_label.text = "倒した数: %d\n移動: WASD / 矢印   攻撃: 左クリック / スペース   やり直し: R" % kills


func _on_player_died() -> void:
	message_label.text = "やられた!  R でやり直し"
