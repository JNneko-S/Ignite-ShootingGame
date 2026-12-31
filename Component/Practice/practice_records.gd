extends RefCounted
## プラクティスの記録(解禁・新しく解禁した印・クリア)。user://practice.cfg に保存する。
##   ・解禁: ふつうのプレイで、その難易度でそのボスの攻撃を受けた / 道中の区間を生き残った(通知はしない)
##   ・新しい印(new!): 解禁してから、一覧でまだ選んでいない
##   ・クリア: CLEAR(ふつう)・PLUS(イグナイトなしのプラクティス+)・ASSIST(残機を変えた)
## デバッグ機能を使ったプレイと、プラクティス中は、解禁しない
## デバッグ機能が使えるとき(DebugTools.unlocked)は、全部のミッションを一時的に解禁したことにする(記録には残さない。
## 本当は解禁していないミッションのクリアも、記録しない)

const PATH := "user://practice.cfg"
const _PracticeRun := preload("res://Component/Practice/practice_run.gd")

## クリアの種類(強い順に、上書きする)
const CLEAR_NONE := ""
const CLEAR_ASSIST := "assist"
const CLEAR_NORMAL := "clear"
const CLEAR_PLUS := "plus"
const _RANK := {"": 0, "assist": 1, "clear": 2, "plus": 3}

static var _config : ConfigFile
## 空でなければ、PATH の代わりにこのファイルを使う(開発用のテストで、遊んでいる人の記録を汚さないため)
static var path_override : String = ""

static func _path() -> String:
	return path_override if path_override != "" else PATH

static func _cfg() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		SaveCrypto.load_config(_config, _path())
		_migrate_phase_keys()
	return _config

## 前の版は、ボスの攻撃を弾幕1つずつのミッションにしていた(key の最後が弾幕の名前)。
## 今は形態1つずつ(最後が "phase")なので、弾幕を1つでも解禁していた形態は、その形態のミッションを解禁したことにする
static func _migrate_phase_keys() -> void:
	if not _config.has_section("unlocked"):
		return
	var changed := false
	for key in _config.get_section_keys("unlocked"):
		var parts : PackedStringArray = key.split("|")
		if parts.size() != 7 or parts[3] != "atk" or parts[6] == "phase" or not bool(_config.get_value("unlocked", key, false)):
			continue
		parts[6] = "phase"
		var phase_key := "|".join(parts)
		if not bool(_config.get_value("unlocked", phase_key, false)):
			_config.set_value("unlocked", phase_key, true)
			changed = true
	if changed:
		SaveCrypto.save_config(_config, _path())

## 読み込んである記録を忘れる(次に使うとき、ファイルから読み直す)
static func reset_memory() -> void:
	_config = null

static func _save() -> void:
	SaveCrypto.save_config(_cfg(), _path())

## key を解禁する(もう解禁していれば何もしない)
static func unlock(key : String) -> void:
	if DebugTools.used or _PracticeRun.active:
		return
	if _cfg().get_value("unlocked", key, false):
		return
	_cfg().set_value("unlocked", key, true)
	_save()

static func is_unlocked(key : String) -> bool:
	return DebugTools.unlocked or saved_unlocked(key)

## 記録の上で解禁しているか(デバッグの一時的な解禁を含まない)
static func saved_unlocked(key : String) -> bool:
	return bool(_cfg().get_value("unlocked", key, false))

## 解禁して、まだ一覧で選んでいない(new!)
static func is_new(key : String) -> bool:
	return saved_unlocked(key) and not bool(_cfg().get_value("seen", key, false))

static func mark_seen(key : String) -> void:
	if saved_unlocked(key) and not _cfg().get_value("seen", key, false):
		_cfg().set_value("seen", key, true)
		_save()

static func clear_of(key : String) -> String:
	return str(_cfg().get_value("clear", key, CLEAR_NONE))

## クリアを記録する(今の記録より強いときだけ上書き)
static func set_clear(key : String, kind : String) -> void:
	if not saved_unlocked(key):
		return # デバッグで一時的に解禁しただけのミッション
	if _RANK.get(kind, 0) <= _RANK.get(clear_of(key), 0):
		return
	_cfg().set_value("clear", key, kind)
	_save()

## デバッグ: 全部解禁する
static func unlock_all(keys : Array) -> void:
	for key in keys:
		_cfg().set_value("unlocked", key, true)
	_save()

## クリアの記録があるミッションの key
static func cleared_keys() -> PackedStringArray:
	if not _cfg().has_section("clear"):
		return PackedStringArray()
	return _cfg().get_section_keys("clear")

## いちばん長く生き残った秒数(耐久時間を変えて遊んだ記録。なければ 0)
static func best_time(key : String) -> float:
	return float(_cfg().get_value("best_time", key, 0.0))

## 生き残った秒数を記録する(今の記録より長いときだけ)。デバッグで一時的に解禁しただけのミッションは記録しない
static func set_best_time(key : String, seconds : float) -> bool:
	if not saved_unlocked(key) or seconds <= best_time(key):
		return false
	_cfg().set_value("best_time", key, snappedf(seconds, 0.1))
	_save()
	return true
