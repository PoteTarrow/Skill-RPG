# Skill-RPG

完全スキル制の2D見下ろし型RPG (Godot 4)。

## 今できること (フェーズ0: 移動と戦闘の試作)

- WASD / 矢印キーで移動、カメラが追従
- 左クリック / スペースでマウスの方向に剣を振る(扇形の近接攻撃)
- 敵は近づくと追ってきて、触れるとダメージ。攻撃でノックバック、ダメージ数字表示
- HP が 0 になると終了、R キーでやり直し
- 絵と音はまだ図形の仮表示(素材は後で差し替え)

## 開き方

1. [Godot 4.8](https://godotengine.org/download/) (標準版、.NET版ではない方) を起動
2. 「インポート」でこのフォルダの `project.godot` を選ぶ
3. F5 (または右上の ▶) で実行

## ファイル構成

- `scenes/` … main(フィールド), player, enemy のシーン
- `scripts/` … それぞれの動き
- `tools/setup_project.gd` … 入力キー設定などを project.godot に書き込むスクリプト
- `tools/test_combat.gd` … 簡易動作テスト
  `godot --headless --path . -s tools/test_combat.gd` で実行し、`RESULT: PASS` なら OK
