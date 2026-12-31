extends RefCounted
class_name WebBuild
## Web(HTML5)体験版ビルドの判定と定数。
## Web 書き出し(OS.has_feature("web"))、または確認用の起動引数 --web-mode のとき true。
## PC 版の仕様はそのまま残し、Web 版だけで 1〜2 面・PHOENIX のみ・リプレイ/プラクティス無し・
## オプション簡略化の体験版仕様へ切り替える。

## Web 版で使える唯一の機体
const PHOENIX_PATH : String = "res://Resources/Ships/phoenix.tres"
## Web 版の最終ステージ(この面をクリアしたらタイトルへ戻る)
const LAST_STAGE_PATH : String = "res://stage2.tscn"
## クリア後に戻るタイトル画面
const TITLE_SCENE_PATH : String = "res://title.tscn"

static func is_web() -> bool:
	return OS.has_feature("web") or OS.get_cmdline_user_args().has("--web-mode") or OS.get_cmdline_args().has("--web-mode")
