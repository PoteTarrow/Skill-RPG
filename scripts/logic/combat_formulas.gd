class_name CombatFormulas
extends RefCounted
## ダメージなどの計算式(画面に依存しない純粋な関数)。


## 近接攻撃のダメージ: 基本値 + 武器スキル 10 ごとに +1。
## 例: 基本10 / 剣0 → 10、剣55.5 → 15、剣100 → 20
static func melee_damage(base: int, weapon_skill: float) -> int:
	return base + floori(weapon_skill / 10.0)
