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
		"level": ("OLD-" + levels[difficulty].left(1)) if difficulty >= 0 and difficulty < 3 and bool(data.get("legacy", true)) 			else (levels[difficulty] if difficulty >= 0 and difficulty < levels.size() else "?"),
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

# ---------------------------------------------------------------- ステージごとの記録(一覧の下に出す)

## ステージのシーン名 → [短い札, ステージ名, 道中の順番(周の中で、前のステージより小さくなったら次の周)]
const STAGES := {
	"stage1": ["1", "渡牙 -基地-", 1.0],
	"stage2": ["2", "The Genius of the Ruined Track", 2.0],
	"stage3": ["3", "大空を穿つ黒丸", 3.0],
	"stage_sea_ice": ["EX", "吹雪、深海、台風", 3.5],
	"stage4": ["4", "流牙 -決戦-", 4.0],
}

## 区切り(ステージ)ごとの行: {code(1-3 / 2-EX), name, gain(そのステージで稼いだ点), total, kills, deaths(古い記録は -1), loop, extra}
static func stage_rows(data : Dictionary) -> Array:
	var rows : Array = []
	var loop := 1
	var last_order := 0.0
	var last_score := 0
	for segment in data.get("segments", []):
		var key := str(segment.get("scene", "")).get_file().get_basename()
		if not STAGES.has(key):
			continue
		var info : Array = STAGES[key]
		if segment.has("loop"):
			loop = int(segment["loop"])
		elif float(info[2]) < last_order:
			loop += 1 # 古い記録(周を残していない): ステージの順番が戻ったら、次の周
		last_order = float(info[2])
		var total := int(segment.get("score", 0))
		rows.append({
			"code": "%d-%s" % [loop, info[0]],
			"name": info[1],
			"gain": maxi(total - last_score, 0),
			"total": total,
			"kills": int(segment.get("kills", 0)),
			"deaths": int(segment.get("deaths", -1)),
			"loop": loop,
			"extra": key == "stage_sea_ice",
		})
		last_score = total
	return rows

## 一覧の ST の欄: 最後に遊んだステージ(1周目は「4」、2周目は「2-4」、Extra は「EX」)
static func stage_code(rows : Array) -> String:
	if rows.is_empty():
		return ""
	var last : Dictionary = rows.back()
	var code := str(last["code"])
	return code.substr(2) if int(last["loop"]) == 1 else code

## 印(EXTRA STAGE 踏破・二周目突入・隠しボス撃破)
static func badges(data : Dictionary, rows : Array) -> Array[String]:
	var out : Array[String] = []
	var result : Dictionary = data.get("result", {})
	for i in rows.size():
		if rows[i]["extra"]:
			out.append("EXTRA STAGE 踏破" if i < rows.size() - 1 or str(result.get("end", "")) == "ALL CLEAR" else "EXTRA STAGE 到達")
			break
	if rows.any(func(r : Dictionary) -> bool: return int(r["loop"]) >= 2):
		out.append("二周目突入")
	if bool(result.get("hidden_boss", false)):
		out.append("隠しボス撃破")
	var deaths := 0
	var known := not rows.is_empty()
	for r in rows:
		if int(r["deaths"]) < 0:
			known = false
		else:
			deaths += int(r["deaths"])
	if known and deaths == 0 and str(result.get("end", "")) == "ALL CLEAR":
		out.append("ノーミス")
	return out

## 3 けたごとにカンマ
static func comma(value : int) -> String:
	var s := str(absi(value))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if value < 0 else "") + s + out
