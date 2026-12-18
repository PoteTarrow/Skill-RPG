class_name Player
extends CharacterBody2D
## プレイヤー: WASD/矢印で移動、左クリック/スペースでマウス方向に近接攻撃。

signal hp_changed(hp: int, max_hp: int)
signal died

@export var speed := 220.0
@export var max_hp := 100
@export var attack_damage := 10          # 剣スキル0のときのダメージ
@export var attack_range := 64.0          # 攻撃が届く距離
@export var attack_arc_deg := 100.0       # 攻撃の扇の角度
@export var attack_cooldown := 0.35       # 秒
@export var invincible_time := 0.6        # 被弾後の無敵時間

const RADIUS := 14.0
const SKILLS_PATH := "res://data/skills.json"

## このキャラのスキル値(ロジック本体は SkillSet)
var skills: SkillSet = SkillSet.load_file(SKILLS_PATH)

var hp := max_hp
var facing := Vector2.RIGHT
var _attack_timer := 0.0
var _swing_timer := 0.0
var _invincible_timer := 0.0
var _dead := false


func _ready() -> void:
	add_to_group("player")
	hp = max_hp
	hp_changed.emit(hp, max_hp)


func _physics_process(delta: float) -> void:
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_swing_timer = maxf(_swing_timer - delta, 0.0)
	_invincible_timer = maxf(_invincible_timer - delta, 0.0)

	if _dead:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_dir * speed
	move_and_slide()

	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length() > 4.0:
		facing = to_mouse.normalized()

	if Input.is_action_pressed("attack") and _attack_timer <= 0.0:
		_attack()

	queue_redraw()


func _attack() -> void:
	_attack_timer = attack_cooldown
	_swing_timer = 0.12
	var damage := CombatFormulas.melee_damage(attack_damage, skills.get_value("sword"))
	var hit_any := false
	var half_arc := deg_to_rad(attack_arc_deg) * 0.5
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		var to_enemy := enemy.global_position - global_position
		var reach := attack_range + enemy.RADIUS
		if to_enemy.length() > reach:
			continue
		if absf(facing.angle_to(to_enemy)) > half_arc and to_enemy.length() > RADIUS + enemy.RADIUS:
			continue
		enemy.take_damage(damage, to_enemy.normalized())
		hit_any = true
	# 空振りでは上がらない(敵に当てたときだけ剣スキルが伸びる)
	if hit_any:
		skills.use_skill("sword")


func take_damage(amount: int) -> void:
	if _dead or _invincible_timer > 0.0:
		return
	hp = max(hp - amount, 0)
	_invincible_timer = invincible_time
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		_dead = true
		died.emit()


func is_dead() -> bool:
	return _dead


func _draw() -> void:
	# 仮の見た目(素材を入れるまで図形で表示)
	var body_color := Color(0.35, 0.65, 1.0)
	if _dead:
		body_color = Color(0.4, 0.4, 0.4)
	elif _invincible_timer > 0.0 and int(_invincible_timer * 20.0) % 2 == 0:
		body_color = Color(1, 1, 1, 0.5)
	draw_circle(Vector2.ZERO, RADIUS, body_color)
	draw_line(Vector2.ZERO, facing * (RADIUS + 8.0), Color.WHITE, 3.0)
	if _swing_timer > 0.0:
		var half_arc := deg_to_rad(attack_arc_deg) * 0.5
		var a := facing.angle()
		draw_arc(Vector2.ZERO, attack_range, a - half_arc, a + half_arc, 16, Color(1, 1, 0.6, 0.9), 4.0)
		draw_arc(Vector2.ZERO, attack_range * 0.6, a - half_arc, a + half_arc, 16, Color(1, 1, 0.6, 0.5), 2.0)
