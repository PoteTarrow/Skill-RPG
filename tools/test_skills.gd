# スキル成長と上限のテスト: godot --headless --path . -s tools/test_skills.gd
extends SceneTree

var _fails := 0

func _check(cond: bool, msg: String) -> void:
	print(("OK   " if cond else "FAIL ") + msg)
	if not cond:
		_fails += 1


func _make() -> SkillSet:
	return SkillSet.load_file("res://data/skills.json")


func _init() -> void:
	# --- データ読み込み ---
	var s := _make()
	_check(s.ids.size() == 8, "スキル定義を8種読み込む (%d)" % s.ids.size())
	_check(s.get_total_cap() == 700.0 and s.get_skill_max() == 100.0, "上限 700 / 1スキル最大 100")
	_check(s.get_name("sword") == "剣", "名前をデータから読む")

	# --- 使用で上がる ---
	var gained := s.use_skill("sword", 0.0)
	_check(gained > 0.0 and s.get_value("sword") == gained, "使うと上がる (+%.1f)" % gained)
	_check(s.use_skill("bow", 0.0) == 0.1, "成長率1.0は +0.1")
	_check(s.use_skill("sword", 0.999) == 0.0, "確率に外れると上がらない")
	_check(s.use_skill("nothing", 0.0) == 0.0, "存在しないスキルは無視")

	# --- 高いほど上がりにくい ---
	s.set_value("sword", 0.0)
	var low := s.gain_chance("sword")
	s.set_value("sword", 90.0)
	var high := s.gain_chance("sword")
	_check(low > high and high >= s.min_chance, "値が高いほど上がりにくい (%.2f > %.2f)" % [low, high])

	# --- 1スキル最大 ---
	s.set_value("sword", 99.8)
	s.use_skill("sword", 0.0)
	_check(s.get_value("sword") == 100.0, "1スキル100で止まる (%.1f)" % s.get_value("sword"))
	_check(s.use_skill("sword", 0.0) == 0.0, "100からは上がらない")

	# --- 固定・下げるは上がらない ---
	s = _make()
	s.set_lock("bow", SkillSet.Lock.LOCK)
	_check(s.use_skill("bow", 0.0) == 0.0, "固定のスキルは上がらない")
	s.set_lock("bow", SkillSet.Lock.DOWN)
	_check(s.use_skill("bow", 0.0) == 0.0, "下げるのスキルは上がらない")
	_check(s.cycle_lock("bow") == SkillSet.Lock.UP, "切り替えは 下げる → 上げる に戻る")

	# --- 合計上限 ---
	s = _make()
	for id in ["bow", "staff", "attack_magic", "heal_magic", "shield", "evasion"]:
		s.set_value(id, 100.0)
	s.set_value("gathering", 70.0)
	_check(s.get_total() == 670.0, "準備: 合計670")
	s.set_value("sword", 29.9)
	s.use_skill("sword", 0.0)  # +0.5 → 合計 700.4 になるはずが 700 で止まる
	_check(s.get_total() == 700.0, "▼が無いと合計700を超えない (%.1f)" % s.get_total())
	_check(is_equal_approx(s.get_value("sword"), 30.0), "上限までの分だけ上がる (剣 %.1f)" % s.get_value("sword"))
	_check(s.use_skill("sword", 0.0) == 0.0, "上限ちょうどで▼が無いと上がらない")

	s.set_lock("bow", SkillSet.Lock.DOWN)
	var before_bow := s.get_value("bow")
	var g := s.use_skill("sword", 0.0)
	_check(g == 0.5, "▼があれば上がる (+%.1f)" % g)
	_check(is_equal_approx(s.get_value("bow"), before_bow - 0.5), "▼のスキルから同じ量が減る (弓 %.1f)" % s.get_value("bow"))
	_check(s.get_total() == 700.0, "合計は700のまま")

	# 値の大きい▼から減る
	s.set_lock("gathering", SkillSet.Lock.DOWN)
	s.use_skill("sword", 0.0)
	_check(is_equal_approx(s.get_value("gathering"), 70.0), "値の大きい▼(弓)から先に減る")

	# ▼が足りない分は上がらない
	s = _make()
	s.total_cap = 6000  # このテストだけ上限を600にする(0.1単位)
	for id in ["bow", "staff", "attack_magic", "heal_magic", "shield"]:
		s.set_value(id, 100.0)
	s.set_value("evasion", 99.8)
	s.set_value("gathering", 0.2)  # 合計 = 500 + 99.8 + 0.2 = 600.0
	s.set_lock("gathering", SkillSet.Lock.DOWN)
	var g2 := s.use_skill("sword", 0.0)
	_check(is_equal_approx(g2, 0.2), "▼が0.2しか無ければ0.2だけ上がる (+%.1f)" % g2)
	_check(s.get_value("gathering") == 0.0 and s.get_total() == 600.0, "▼は0で止まり合計は上限のまま")

	# --- シグナル ---
	s = _make()
	var log := []
	s.value_changed.connect(func(id, v, d): log.append([id, d]))
	s.use_skill("sword", 0.0)
	_check(log.size() == 1 and log[0][0] == "sword", "上がるとシグナルが出る")

	# --- セーブ形式の往復 ---
	s.set_value("bow", 42.3)
	s.set_lock("staff", SkillSet.Lock.DOWN)
	var s2 := _make()
	s2.load_dict(s.to_dict())
	_check(s2.get_value("bow") == 42.3 and s2.get_lock("staff") == SkillSet.Lock.DOWN, "to_dict / load_dict で復元")

	# --- ダメージ式 ---
	_check(CombatFormulas.melee_damage(10, 0.0) == 10, "剣0でダメージ10")
	_check(CombatFormulas.melee_damage(10, 100.0) == 20, "剣100でダメージ20")

	# --- ゲーム内: 敵に当てると剣が上がる、空振りでは上がらない ---
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 2:
		await physics_frame
	main._spawn_timer = 9999.0
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await physics_frame
	var player: Player = main.get_node("Player")
	player.global_position = Vector2.ZERO
	player.skills.rng.seed = 1
	player.facing = Vector2.RIGHT
	player._attack()
	_check(player.skills.get_value("sword") == 0.0, "空振りでは剣が上がらない")
	var enemy: Enemy = load("res://scenes/enemy.tscn").instantiate()
	enemy.position = Vector2(40, 0)
	enemy.sight_range = 0.0
	main.get_node("Enemies").add_child(enemy)
	await physics_frame
	player.facing = Vector2.RIGHT  # 毎フレームマウス方向に向き直るので攻撃直前に設定
	player._attack()
	_check(player.skills.get_value("sword") > 0.0, "敵に当てると剣が上がる (%.1f)" % player.skills.get_value("sword"))
	_check(main.get_node("HUD/InfoLabel").text.contains("剣 0.5"), "画面の剣の値が更新される")

	# スキル画面の開閉
	var panel: SkillPanel = main.skill_panel
	panel.toggle()
	_check(panel.visible and paused, "スキル画面を開くとゲームが止まる")
	var bow_button: Button = panel._rows["bow"]["lock"]
	bow_button.pressed.emit()
	_check(player.skills.get_lock("bow") == SkillSet.Lock.LOCK and bow_button.text.contains("固定"), "ボタンで固定に切り替わる")
	panel._fill_for_cap_test()
	_check(player.skills.get_total() == 695.0, "テスト用ボタンで合計695")
	panel.toggle()
	_check(not panel.visible and not paused, "閉じるとゲームが再開")

	print("RESULT: %s" % ("PASS" if _fails == 0 else "%d FAIL" % _fails))
	quit(_fails)
