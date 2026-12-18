class_name SkillPanel
extends PanelContainer
## 確認用のスキル画面。K キーで開閉し、開いている間はゲームを止める。
## 各スキルの値と、上げる(▲)/固定(■)/下げる(▼)の切り替えボタンを表示する。

const LOCK_TEXT := ["▲ 上げる", "■ 固定", "▼ 下げる"]
const LOCK_COLOR := [Color(0.55, 1.0, 0.55), Color(0.8, 0.8, 0.8), Color(1.0, 0.55, 0.5)]

var skills: SkillSet
var _rows := {}  # id -> {value: Label, bar: ProgressBar, lock: Button}
var _total_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(560, 0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.11, 0.95)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(18)
	add_theme_stylebox_override("panel", bg)


func setup(skill_set: SkillSet) -> void:
	skills = skill_set
	_build()
	skills.value_changed.connect(func(_id, _v, _d): _refresh())
	skills.lock_changed.connect(func(_id, _s): _refresh())
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_skills") or (visible and event.is_action_pressed("ui_cancel")):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		_refresh()
		# 中央に置き直す(中身の大きさが決まった後)
		reset_size()
		set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)


func _build() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	var title := Label.new()
	title.text = "スキル  (K / Esc で閉じる)"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)

	_total_label = Label.new()
	box.add_child(_total_label)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	box.add_child(grid)
	for id in skills.ids:
		var name_label := Label.new()
		name_label.text = skills.get_name(id)
		name_label.custom_minimum_size.x = 90
		var bar := ProgressBar.new()
		bar.max_value = skills.get_skill_max()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(200, 18)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var value_label := Label.new()
		value_label.custom_minimum_size.x = 60
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var lock_button := Button.new()
		lock_button.custom_minimum_size.x = 110
		lock_button.focus_mode = Control.FOCUS_NONE
		lock_button.pressed.connect(func(): skills.cycle_lock(id))
		grid.add_child(name_label)
		grid.add_child(bar)
		grid.add_child(value_label)
		grid.add_child(lock_button)
		_rows[id] = {"value": value_label, "bar": bar, "lock": lock_button}

	var help := Label.new()
	help.text = ("剣は敵に当てると上がります(値が高いほど上がりにくい)。\n"
		+ "合計が上限に達すると、▼のスキルから値が移ります。▼が無いと上がりません。")
	help.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	box.add_child(help)

	var debug := Button.new()
	debug.text = "テスト用: 合計を上限近くにする"
	debug.focus_mode = Control.FOCUS_NONE
	debug.pressed.connect(_fill_for_cap_test)
	box.add_child(debug)


## 上限の動きをすぐ試せるよう、剣以外を高めにして合計を 695 にする。
func _fill_for_cap_test() -> void:
	var preset := {
		"sword": 30.0, "bow": 100.0, "staff": 100.0, "attack_magic": 100.0,
		"heal_magic": 100.0, "shield": 100.0, "evasion": 100.0, "gathering": 65.0,
	}
	for id in preset:
		skills.set_value(id, preset[id])


func _refresh() -> void:
	if skills == null or _total_label == null:
		return
	var total := skills.get_total()
	var cap := skills.get_total_cap()
	_total_label.text = "合計 %.1f / %.0f   (1スキル最大 %.0f)" % [total, cap, skills.get_skill_max()]
	_total_label.add_theme_color_override("font_color",
		Color(1, 0.8, 0.3) if total >= cap else Color.WHITE)
	for id in _rows:
		var row: Dictionary = _rows[id]
		var v := skills.get_value(id)
		row["value"].text = "%.1f" % v
		row["bar"].value = v
		var state := skills.get_lock(id)
		row["lock"].text = LOCK_TEXT[state]
		row["lock"].add_theme_color_override("font_color", LOCK_COLOR[state])
		var fill := StyleBoxFlat.new()
		fill.bg_color = LOCK_COLOR[state].darkened(0.3)
		row["bar"].add_theme_stylebox_override("fill", fill)
