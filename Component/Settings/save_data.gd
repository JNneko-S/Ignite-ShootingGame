extends RefCounted
class_name SaveData
## セーブデータ(遊んだ記録)の削除。OPTION の DELETE DATA から使う。
## 消すもの: 実績・解禁、プラクティスの記録、チュートリアルの記録、ハイスコアとスコアボード、リプレイ。
## 残すもの: オプションの設定(settings.cfg。音量・画面・キーの割り当て)

const FILES : Array[String] = ["achievements.cfg", "practice.cfg", "progress.cfg", "score.cfg", "scores.cfg"]
const REPLAY_DIR : String = "replays"

## 空でなければ、user:// の代わりにこのフォルダを消す(開発用のテストで、遊んでいる人の記録を消さないため)
static var base_override : String = ""

static func base() -> String:
	return base_override if base_override != "" else "user://"

## セーブデータを消して、読み込んである記録も初期状態に戻す
static func delete_all(tree : SceneTree) -> void:
	var root := base()
	for file in FILES:
		_remove(root.path_join(file))
	var replays := root.path_join(REPLAY_DIR)
	var dir := DirAccess.open(replays)
	if dir:
		for file in dir.get_files():
			_remove(replays.path_join(file))
	# テストのときは、読み込んである本物の記録には触らない
	if base_override == "":
		_forget(tree)

static func _remove(path : String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## ゲームを起動したままでも、消した記録が残らないようにする
static func _forget(tree : SceneTree) -> void:
	var achievements := tree.root.get_node_or_null("Achievements")
	if achievements:
		achievements.reset_all()
	TutorialProgress.reset_memory()
	load("res://Component/Practice/practice_records.gd").reset_memory()
	# 消した記録で解禁していた機体や、続きの周回を、持ち越さない
	RunConfig.has_selection = false
	RunConfig.ship = null
	RunConfig.loop = 1
