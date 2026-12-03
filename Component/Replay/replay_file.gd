extends RefCounted
class_name ReplayFile
## リプレイのファイル(user://replays/)の読み書き。中身は Dictionary を store_var したもの。
##   last.rpy    … 直前のプレイ(終わるたびに自動で上書き)
##   slot01.rpy〜 … プレイヤーが選んで残したもの(SLOT_COUNT 個)
##
## 中身(Dictionary):
##   version, date(unix 秒), seed, stage_scene, difficulty, ship(機体の .tres のパス), slow_mode,
##   tutorial_intro_done, tutorial_ignite_used, frame_locked(60fps 固定で記録したか),
##   segments: [{scene, frames, data(圧縮した入力), size(圧縮前の大きさ), checks(照合用の値)}],
##   result: {score, kills, stage, end}

const DIR : String = "user://replays"
const LAST : String = "last"
const SLOT_COUNT : int = 10
const VERSION : int = 3

static func path_of(slot : String) -> String:
	return "%s/%s.rpy" % [DIR, slot]

static func slot_name(index : int) -> String:
	return "slot%02d" % (index + 1)

static func save(slot : String, data : Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(path_of(slot), FileAccess.WRITE)
	if file == null:
		push_warning("Replay: 保存できません: %s (%s)" % [path_of(slot), error_string(FileAccess.get_open_error())])
		return false
	file.store_var(data)
	return true

## 読めなければ空の Dictionary
static func load_slot(slot : String) -> Dictionary:
	var path := path_of(slot)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data = file.get_var()
	if not (data is Dictionary) or int(data.get("version", 0)) != VERSION:
		return {}
	return data

## 一覧に出す1行ぶんの文字(日付・機体・難易度・スコア・到達)
static func describe(data : Dictionary) -> Dictionary:
	if data.is_empty():
		return {}
	var result : Dictionary = data.get("result", {})
	var ship_name := "?"
	var ship_path : String = data.get("ship", "")
	if ship_path != "" and ResourceLoader.exists(ship_path):
		var ship = load(ship_path)
		if ship and "ship_name" in ship:
			ship_name = str(ship.ship_name)
		else:
			ship_name = ship_path.get_file().get_basename().to_upper()
	var levels := ["EASY", "NORMAL", "HARD", "ANOTHER"]
	var difficulty := int(data.get("difficulty", 1))
	return {
		"date": Time.get_datetime_string_from_unix_time(int(data.get("date", 0)) + _utc_offset(), true).substr(5, 11),
		"ship": ship_name,
		"level": levels[difficulty] if difficulty >= 0 and difficulty < levels.size() else "?",
		"score": int(result.get("score", 0)),
		"kills": int(result.get("kills", 0)),
		"stage": str(result.get("stage", "")),
		"end": str(result.get("end", "")),
		"locked": bool(data.get("frame_locked", false)),
	}

static func _utc_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

## 保存したリプレイが1つでもあるか(タイトル画面の REPLAY の色に使う)
static func has_any() -> bool:
	if FileAccess.file_exists(path_of(LAST)):
		return true
	for i in SLOT_COUNT:
		if FileAccess.file_exists(path_of(slot_name(i))):
			return true
	return false
