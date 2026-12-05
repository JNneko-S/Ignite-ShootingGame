extends Control
class_name AssistMenu
## アシストのメニュー(機体選択・難易度選択の画面で、Tab / L スティック押し込みで開く)。
## クリアの報酬で解禁したアシストを、オン・オフする(いくつでも組み合わせられる)。選んだものは RunConfig.assist_choice に残る。
## 解禁していないアシストは、解禁の条件を出す。1つも解禁していなければ、開けない(can_open)。
## 操作: 上下で選ぶ / ショットでオン・オフ / 戻る・Tab・L スティック押し込みで閉じる

signal closed

const ROWS : Array = [
	[RunConfig.ASSIST_LOOP2, "二周目からスタート", "一周目を飛ばして、二周目の一面から出撃する。\n実績も、スコアボードの記録も、ふつうに残る。", "二周目をクリアすると解禁"],
	[RunConfig.ASSIST_OPTIONS, "子機フルからスタート", "子機を最大の数だけ連れて出撃する。", "EASY をクリアすると解禁"],
	[RunConfig.ASSIST_IGNITE_MAX, "IGNITE MAX からスタート", "イグナイトゲージが MAX の状態で出撃する。", "NORMAL をクリアすると解禁"],
	[RunConfig.ASSIST_INVINCIBLE, "無敵モード", "弾に当たっても、ゲージが減らず、撃墜されない。", "HARD をクリアすると解禁"],
	[RunConfig.ASSIST_FULL_POWER, "フルパワー", "いつも POWER MAX・SPEED MAX。\nふつうのショットが、MAXイグナイトのショットになる。", "ANOTHER をクリアすると解禁"],
]
const NOTE := "「二周目からスタート」のほかを使うと、実績は解除されず、
スコアボードには ASSIST CLEAR と残る。運命は変わりません！"
## 選択画面と同じ、紙と墨と朱の色・字体
const FONT := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const INK := Color(0.12, 0.09, 0.09)
const SUB_INK := Color(0.45, 0.38, 0.36)
const LOCK_INK := Color(0.68, 0.62, 0.6)
const ACCENT := Color(0.8, 0.14, 0.06)
## 画面の上に出す、オンのアシストの色(朱)
const ON_COLOR := ACCENT

var _row : int = 0
var _names : Array[Label] = []
var _stamps : Array[Stamp] = []
var _bar : ColorRect
var _desc_title : Label
var _desc_lines : Array[Label] = []
var _open : bool = false
## 開いた瞬間・閉じた瞬間のボタンを、もう一度拾わないため
var _armed : bool = false
var _sheet : Control

## アシストを1つでも解禁しているか(していなければ開けない)
static func can_open() -> bool:
	return Achievements.any_assist_unlocked()

## 次の出撃に使うアシスト(選んだもののうち、解禁しているものだけ)
static func usable() -> int:
	var bits := 0
	for bit in RunConfig.ASSIST_BITS:
		if RunConfig.assist_choice & bit and Achievements.assist_unlocked(bit):
			bits |= bit
	return bits

## 今オンのアシストの短い名前(画面の隅に出す)。なければ空
static func summary() -> String:
	var names : Array[String] = []
	var short := {RunConfig.ASSIST_LOOP2: "2ND START", RunConfig.ASSIST_OPTIONS: "OPTION", RunConfig.ASSIST_IGNITE_MAX: "IGNITE MAX",
		RunConfig.ASSIST_INVINCIBLE: "INVINCIBLE", RunConfig.ASSIST_FULL_POWER: "FULL POWER"}
	var bits := usable()
	for bit in RunConfig.ASSIST_BITS:
		if bits & bit:
			names.append(short[bit])
	return "" if names.is_empty() else "ASSIST  " + " ・ ".join(names)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 50
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.02, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	# 紙の板(選択画面と同じ紙に、朱の縁と四隅の印)
	_sheet = Control.new()
	_sheet.position = Vector2(18.0, 64.0)
	_sheet.size = Vector2(300.0, 318.0)
	_sheet.clip_contents = true
	add_child(_sheet)
	var paper := ColorRect.new()
	paper.color = Color(1.0, 0.99, 0.97, 0.97) # タイトル・プラクティスの板と同じ紙の色
	paper.size = _sheet.size
	_sheet.add_child(paper)
	var frame := Frame.new()
	frame.size = _sheet.size
	_sheet.add_child(frame)
	var title := _label("ASSIST", 20, ACCENT, 0)
	title.position = Vector2(0.0, 10.0)
	title.size = Vector2(_sheet.size.x, 26.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label("支援の設定 ― 選んだものが、次の出撃にかかる", 9, SUB_INK, 0)
	sub.position = Vector2(0.0, 36.0)
	sub.size = Vector2(_sheet.size.x, 14.0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rule := ColorRect.new()
	rule.color = Color(ACCENT, 0.5)
	rule.position = Vector2(20.0, 54.0)
	rule.size = Vector2(_sheet.size.x - 40.0, 1.0)
	_sheet.add_child(rule)
	# 選んでいる行の、朱の帯(タイトル・選択画面と同じ)
	_bar = ColorRect.new()
	_bar.color = ACCENT
	_bar.size = Vector2(_sheet.size.x - 24.0, 24.0)
	_sheet.add_child(_bar)
	for i in ROWS.size():
		var y := 62.0 + i * 28.0
		var name_label := _label(ROWS[i][1], 13, INK, 0)
		name_label.position = Vector2(24.0, y + 3.0)
		name_label.size = Vector2(200.0, 20.0)
		_names.append(name_label)
		var stamp := Stamp.new()
		stamp.position = Vector2(_sheet.size.x - 74.0, y + 2.0)
		stamp.size = Vector2(52.0, 20.0)
		_sheet.add_child(stamp)
		_stamps.append(stamp)
	var rule2 := ColorRect.new()
	rule2.color = Color(ACCENT, 0.5)
	rule2.position = Vector2(20.0, 206.0)
	rule2.size = Vector2(_sheet.size.x - 40.0, 1.0)
	_sheet.add_child(rule2)
	_desc_title = _label("", 11, ACCENT, 0)
	_desc_title.position = Vector2(22.0, 212.0)
	_desc_title.size = Vector2(_sheet.size.x - 44.0, 16.0)
	# 説明と注意は、1行ずつ別の文字にする(この字体は、改行すると行の間がとても広い)
	for i in 2:
		var line := _label("", 10, INK, 0)
		line.position = Vector2(22.0, 230.0 + i * 15.0)
		line.size = Vector2(_sheet.size.x - 44.0, 14.0)
		_desc_lines.append(line)
	var note_lines := NOTE.split("
")
	for i in note_lines.size():
		var note := _label(note_lines[i], 8, SUB_INK, 0)
		note.position = Vector2(22.0, 262.0 + i * 11.0)
		note.size = Vector2(_sheet.size.x - 44.0, 12.0)
	# 背中を押す一言(朱)
	var cheer := _label("アシストに慣れたら、アシストを外して挑戦しよう！", 8, ACCENT, 0)
	cheer.position = Vector2(22.0, 262.0 + note_lines.size() * 11.0 + 1.0)
	cheer.size = Vector2(_sheet.size.x - 44.0, 12.0)
	var hint := _label("上下: えらぶ   SHOT: 入れる / 切る   TAB・IGNITE: 閉じる", 8, SUB_INK, 0)
	hint.position = Vector2(0.0, _sheet.size.y - 18.0)
	hint.size = Vector2(_sheet.size.x, 12.0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _label(text : String, font_size : int, color : Color, outline : int) -> Label:
	var label := Label.new()
	label.text = text
	var settings := LabelSettings.new()
	settings.font = FONT
	settings.font_size = font_size
	settings.font_color = color
	if outline > 0:
		settings.outline_size = outline
		settings.outline_color = Color(1.0, 1.0, 1.0, 0.9)
	label.label_settings = settings
	_sheet.add_child(label)
	return label

func open() -> void:
	_open = true
	_armed = false
	visible = true
	_refresh()

func is_open() -> bool:
	return _open

func close() -> void:
	_open = false
	visible = false
	closed.emit()

## 開いているあいだ、毎フレーム呼ぶ(ShipSelect の _process から)。音を鳴らしたい操作の種類を返す("move" / "toggle" / "locked" / "close" / "")
func handle(toggle_key : bool) -> String:
	if not _armed:
		_armed = not toggle_key # 開いたボタンを離すまで、閉じる操作を受け付けない
		return ""
	if toggle_key or _pressed(["UI_Ignite", "ui_cancel"]):
		close()
		return "close"
	if _pressed(["UI_Forward", "UI_StickUp", "ui_up"]):
		_row = wrapi(_row - 1, 0, ROWS.size())
		_refresh()
		return "move"
	if _pressed(["UI_Back", "UI_StickDown", "ui_down"]):
		_row = wrapi(_row + 1, 0, ROWS.size())
		_refresh()
		return "move"
	if _pressed(["UI_Shoot", "ui_accept"]):
		var bit : int = ROWS[_row][0]
		if not Achievements.assist_unlocked(bit):
			return "locked"
		RunConfig.assist_choice ^= bit
		_refresh()
		return "toggle"
	return ""

func _pressed(actions : Array) -> bool:
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false

func _refresh() -> void:
	for i in ROWS.size():
		var bit : int = ROWS[i][0]
		var unlocked := Achievements.assist_unlocked(bit)
		var on := unlocked and RunConfig.assist_choice & bit != 0
		var selected := i == _row
		_names[i].text = ROWS[i][1] if unlocked else "？？？？？？"
		_names[i].label_settings.font_color = Color.WHITE if selected else (INK if unlocked else LOCK_INK)
		_stamps[i].state = (Stamp.ON if on else Stamp.OFF) if unlocked else Stamp.LOCKED
		_stamps[i].inverted = selected
		_stamps[i].queue_redraw()
	_bar.position = Vector2(12.0, 62.0 + _row * 28.0)
	var row : Array = ROWS[_row]
	var text := ""
	if Achievements.assist_unlocked(row[0]):
		_desc_title.text = row[1]
		text = row[2]
	else:
		_desc_title.text = "解禁の条件"
		text = str(row[3])
	var lines := text.split("
")
	for i in _desc_lines.size():
		_desc_lines[i].text = lines[i] if i < lines.size() else ""

## 紙の板の縁: 朱の二重線と、四隅の印
class Frame extends Control:
	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size).grow(-1.0)
		draw_rect(rect, ACCENT, false, 1.5)
		draw_rect(rect.grow(-4.0), Color(ACCENT, 0.35), false, 1.0)
		var corner := 12.0
		for point in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			var sx := 1.0 if point.x < rect.get_center().x else -1.0
			var sy := 1.0 if point.y < rect.get_center().y else -1.0
			draw_line(point, point + Vector2(corner * sx, 0.0), ACCENT, 3.0)
			draw_line(point, point + Vector2(0.0, corner * sy), ACCENT, 3.0)

## オン・オフの判子(オンは朱の判子、オフは薄い枠、未解禁は錠)
class Stamp extends Control:
	enum { ON, OFF, LOCKED }
	var state : int = OFF
	## 朱の帯の上(選んでいる行)では、白で描く
	var inverted : bool = false

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var red := Color.WHITE if inverted else ACCENT
		var text := ""
		var color := red
		match state:
			ON:
				if inverted:
					draw_rect(rect, Color.WHITE)
					color = ACCENT
				else:
					draw_rect(rect, ACCENT)
					color = Color.WHITE
				draw_rect(rect.grow(-2.0), Color(color, 0.6), false, 1.0)
				text = "ON"
			OFF:
				draw_rect(rect, Color(red, 0.7), false, 1.0)
				color = Color(red, 0.75)
				text = "OFF"
			LOCKED:
				draw_rect(rect, Color(Color.WHITE if inverted else LOCK_INK, 0.8), false, 1.0)
				color = Color.WHITE if inverted else LOCK_INK
				text = "LOCKED"
		var font_size := 10
		var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(FONT, Vector2((size.x - width) * 0.5, size.y * 0.5 + font_size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
