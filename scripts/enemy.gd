class_name Enemy
extends CharacterBody2D
## 敵: プレイヤーが近づくと追いかけ、触れるとダメージを与える。

signal killed

@export var speed := 110.0
@export var max_hp := 30
@export var contact_damage := 10
@export var sight_range := 320.0
@export var knockback_power := 320.0

const RADIUS := 13.0

var hp := max_hp
var _knockback := Vector2.ZERO
var _flash_timer := 0.0
var _player: Player


func _ready() -> void:
	add_to_group("enemy")
	hp = max_hp


func _physics_process(delta: float) -> void:
	_flash_timer = maxf(_flash_timer - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player

	var chase := Vector2.ZERO
	if _player and not _player.is_dead():
		var to_player := _player.global_position - global_position
		var dist := to_player.length()
		if dist < sight_range:
			chase = to_player.normalized() * speed
		if dist <= RADIUS + _player.RADIUS + 4.0:
			_player.take_damage(contact_damage)

	velocity = chase + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 1400.0 * delta)
	move_and_slide()
	queue_redraw()


func take_damage(amount: int, from_dir: Vector2) -> void:
	hp -= amount
	_flash_timer = 0.1
	_knockback = from_dir * knockback_power
	_spawn_damage_text(amount)
	if hp <= 0:
		killed.emit()
		queue_free()


func _spawn_damage_text(amount: int) -> void:
	var label := Label.new()
	label.text = str(amount)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.position = global_position + Vector2(-8, -36)
	label.z_index = 10
	get_parent().add_child(label)
	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y - 24.0, 0.6)
	tw.tween_property(label, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(label.queue_free)


func _draw() -> void:
	var c := Color(0.9, 0.3, 0.3) if _flash_timer <= 0.0 else Color.WHITE
	draw_circle(Vector2.ZERO, RADIUS, c)
	# HPバー
	var w := 26.0
	var ratio := clampf(float(hp) / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-w / 2, -RADIUS - 9, w, 4), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-w / 2, -RADIUS - 9, w * ratio, 4), Color(0.4, 1, 0.4))
