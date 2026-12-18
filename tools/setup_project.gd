# Run once headless to write project settings (input map etc.) into project.godot.
extends SceneTree

func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = code
	return e

func _mouse(button: int) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.device = -1
	e.button_index = button
	return e

func _init() -> void:
	var actions := {
		"move_left": [_key(KEY_A), _key(KEY_LEFT)],
		"move_right": [_key(KEY_D), _key(KEY_RIGHT)],
		"move_up": [_key(KEY_W), _key(KEY_UP)],
		"move_down": [_key(KEY_S), _key(KEY_DOWN)],
		"attack": [_mouse(MOUSE_BUTTON_LEFT), _key(KEY_SPACE)],
		"restart": [_key(KEY_R)],
		"toggle_skills": [_key(KEY_K)],
	}
	for a in actions:
		ProjectSettings.set_setting("input/" + a, {"deadzone": 0.2, "events": actions[a]})
	ProjectSettings.set_setting("application/config/name", "Skill RPG")
	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/main.tscn")
	ProjectSettings.set_setting("display/window/size/viewport_width", 1280)
	ProjectSettings.set_setting("display/window/size/viewport_height", 720)
	ProjectSettings.set_setting("display/window/stretch/mode", "canvas_items")
	ProjectSettings.set_setting("layer_names/2d_physics/layer_1", "player")
	ProjectSettings.set_setting("layer_names/2d_physics/layer_2", "enemy")
	ProjectSettings.set_setting("layer_names/2d_physics/layer_3", "wall")
	ProjectSettings.save()
	quit()
