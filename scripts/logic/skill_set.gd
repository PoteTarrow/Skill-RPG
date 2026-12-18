class_name SkillSet
extends RefCounted
## スキル値の計算だけを受け持つ純粋なロジック(画面やノードに依存しない)。
## 将来サーバー側でも同じ処理を動かせるよう、表示は signal で外に任せる。
##
## ルール:
## - スキルは使うと一定確率で上がる(値が高いほど上がりにくい)
## - 1スキルの最大値 (skill_max) と全スキル合計の上限 (total_cap) がある
## - スキルごとに 上げる(UP) / 固定(LOCK) / 下げる(DOWN) を切り替えられる
## - 合計が上限に達した後は、DOWN のスキルから値を移して上げる。
##   DOWN のスキルが無い(または 0)なら、それ以上は上がらない
##
## 値の誤差を避けるため、内部では 0.1 単位の整数で持つ(100.0 → 1000)。

signal value_changed(id: String, value: float, delta: float)
signal lock_changed(id: String, state: int)

enum Lock { UP, LOCK, DOWN }

const SCALE := 10  # 0.1 単位

var total_cap := 7000
var skill_max := 1000
var gain_step := 1
var base_chance := 1.0
var min_chance := 0.05

## スキル定義 (id -> {id, name, category, growth})。並び順は ids に保持
var defs := {}
var ids: Array[String] = []
var rng := RandomNumberGenerator.new()

var _values := {}  # id -> int (0.1 単位)
var _locks := {}   # id -> Lock


## data/skills.json と同じ形の Dictionary から作る。
static func from_data(data: Dictionary) -> SkillSet:
	var s := SkillSet.new()
	var rules: Dictionary = data.get("rules", {})
	s.total_cap = _to_units(rules.get("total_cap", 700.0))
	s.skill_max = _to_units(rules.get("skill_max", 100.0))
	s.gain_step = maxi(_to_units(rules.get("gain_step", 0.1)), 1)
	s.base_chance = float(rules.get("base_chance", 1.0))
	s.min_chance = float(rules.get("min_chance", 0.05))
	for d in data.get("skills", []):
		var id := String(d["id"])
		s.defs[id] = {
			"id": id,
			"name": String(d.get("name", id)),
			"category": String(d.get("category", "")),
			"growth": float(d.get("growth", 1.0)),
		}
		s.ids.append(id)
		s._values[id] = 0
		s._locks[id] = Lock.UP
	return s


## JSON ファイルから読み込む。
static func load_file(path: String) -> SkillSet:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("スキル定義を読めません: %s" % path)
		return SkillSet.new()
	return from_data(data)


static func _to_units(v) -> int:
	return roundi(float(v) * SCALE)


# --- 参照 ---------------------------------------------------------------

func has_skill(id: String) -> bool:
	return _values.has(id)


func get_value(id: String) -> float:
	return float(_values.get(id, 0)) / SCALE


func get_total() -> float:
	return float(_total_units()) / SCALE


func get_total_cap() -> float:
	return float(total_cap) / SCALE


func get_skill_max() -> float:
	return float(skill_max) / SCALE


func get_lock(id: String) -> int:
	return _locks.get(id, Lock.UP)


func get_name(id: String) -> String:
	return defs[id]["name"] if defs.has(id) else id


## 今の値で 1 回使ったときに上がる確率 (0〜1)。
func gain_chance(id: String) -> float:
	if not has_skill(id):
		return 0.0
	var ratio := float(_values[id]) / skill_max
	return clampf(base_chance * (1.0 - ratio), min_chance, 1.0)


# --- 操作 ---------------------------------------------------------------

func set_lock(id: String, state: int) -> void:
	if not has_skill(id) or _locks[id] == state:
		return
	_locks[id] = state
	lock_changed.emit(id, state)


## UP → LOCK → DOWN → UP の順に切り替える(画面のボタン用)。
func cycle_lock(id: String) -> int:
	set_lock(id, (get_lock(id) + 1) % 3)
	return get_lock(id)


## 値を直接設定する(セーブの読み込み・テスト用)。1スキルの最大値で切り詰める。
## 合計上限はここではチェックしない。
func set_value(id: String, value: float) -> void:
	if not has_skill(id):
		return
	var old: int = _values[id]
	var v := clampi(_to_units(value), 0, skill_max)
	_values[id] = v
	if v != old:
		value_changed.emit(id, float(v) / SCALE, float(v - old) / SCALE)


## スキルを 1 回使ったときに呼ぶ。上がった量(上がらなければ 0)を返す。
## roll に 0〜1 の値を渡すと乱数の代わりに使う(テスト用)。
func use_skill(id: String, roll := -1.0) -> float:
	if not has_skill(id) or _locks[id] != Lock.UP:
		return 0.0
	var current: int = _values[id]
	if current >= skill_max:
		return 0.0
	var r := roll if roll >= 0.0 else rng.randf()
	if r >= gain_chance(id):
		return 0.0

	var growth: float = defs[id]["growth"]
	var amount := mini(maxi(roundi(gain_step * growth), 1), skill_max - current)

	# 合計上限を超える分は DOWN のスキルから移す
	var over := _total_units() + amount - total_cap
	if over > 0:
		var freed := _take_from_down_skills(over, id)
		amount -= over - freed
		if amount <= 0:
			return 0.0

	_values[id] = current + amount
	value_changed.emit(id, get_value(id), float(amount) / SCALE)
	return float(amount) / SCALE


## DOWN のスキルから最大 need 単位を減らし、実際に減らせた量を返す。
## 値の大きい DOWN スキルから順に削る。
func _take_from_down_skills(need: int, exclude: String) -> int:
	var freed := 0
	while freed < need:
		var best := ""
		for id in ids:
			if id == exclude or _locks[id] != Lock.DOWN or _values[id] <= 0:
				continue
			if best == "" or _values[id] > _values[best]:
				best = id
		if best == "":
			break
		var take := mini(need - freed, _values[best])
		_values[best] -= take
		freed += take
		value_changed.emit(best, get_value(best), -float(take) / SCALE)
	return freed


func _total_units() -> int:
	var t := 0
	for id in ids:
		t += _values[id]
	return t


# --- セーブ用 -----------------------------------------------------------

func to_dict() -> Dictionary:
	var out := {}
	for id in ids:
		out[id] = {"value": get_value(id), "lock": _locks[id]}
	return out


func load_dict(d: Dictionary) -> void:
	for id in d:
		if not has_skill(id):
			continue
		set_value(id, float(d[id].get("value", 0.0)))
		set_lock(id, int(d[id].get("lock", Lock.UP)))
