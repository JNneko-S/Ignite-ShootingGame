extends RefCounted
class_name TutorialProgress
## 操作を覚えたかどうかの記録(user://progress.cfg)。覚えたら、そのヒントは二度と出さない。
## ハイスコアとは別のファイルにしてある。デバッグ機能を使ったプレイでは、保存しない。

const SAVE_PATH : String = "user://progress.cfg"

static var _loaded : bool = false
static var _ignite_used : bool = false
static var _intro_done : bool = false

## 出撃のときの操作チュートリアル(雲の上)を、もう終えたか(スキップしたときも終えたことにする)
static func intro_done() -> bool:
	_load()
	return _intro_done

## 操作チュートリアルを終えた。次からは出さない
static func mark_intro_done() -> void:
	_load()
	if _intro_done:
		return
	_intro_done = true
	if DebugTools.used:
		return
	var config := ConfigFile.new()
	SaveCrypto.load_config(config, SAVE_PATH)
	config.set_value("tutorial", "intro_done", true)
	SaveCrypto.save_config(config, SAVE_PATH)

## イグナイトを一度でも使ったことがあるか
static func ignite_used() -> bool:
	_load()
	return _ignite_used

## イグナイトを使った。次からは、イグナイトのヒントを出さない
static func mark_ignite_used() -> void:
	_load()
	if _ignite_used:
		return
	_ignite_used = true
	if DebugTools.used:
		return
	var config := ConfigFile.new()
	SaveCrypto.load_config(config, SAVE_PATH)
	config.set_value("tutorial", "ignite_used", true)
	SaveCrypto.save_config(config, SAVE_PATH)

## 読み込んである記録を忘れる(次に使うとき、ファイルから読み直す)
static func reset_memory() -> void:
	_loaded = false
	_ignite_used = false
	_intro_done = false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var config := ConfigFile.new()
	if SaveCrypto.load_config(config, SAVE_PATH) == OK:
		_ignite_used = bool(config.get_value("tutorial", "ignite_used", false))
		_intro_done = bool(config.get_value("tutorial", "intro_done", false))
