extends TitlePanel
class_name ReplayPanel
## タイトル画面の REPLAY。保存したリプレイ(ReplayFile)を一覧にして、選んだものを再生する。
## save_mode で開くと、終わったばかりのプレイ(Replay.pending)を、どの枠に残すか選ぶ画面になる。
##   一覧:   上下で選ぶ → ショットで再生 / イグナイトで戻る
##   保存:   上下で枠を選ぶ → ショットで保存(上書き)/ 「保存しない」かイグナイトで、残さずに閉じる
## 欄に入りきらない文字は「…」で切り、選んでいる行では、少し待つと横に流れて全部見える(MarqueeCell)。
## 一覧の下には、選んだリプレイの結果・印(EXTRA STAGE 踏破など)と、ステージごとのスコア・撃破・ミスを出す。
## LEVEL は難易度の色(EASY 緑 / NORMAL 黄 / HARD 赤 / ANOTHER 紅のグラデーション)、SHIP は機体の色。

## 再生するリプレイを選んだ(タイトル画面が、画面を暗くしてから Replay.play する)
signal play_requested(data : Dictionary)

const ROW_STEP : float = 13.0
const STAGE_ROW_STEP : float = 12.0
## ステージごとの表に出せる行の数(足りなければ、最後のほうを出す)
const STAGE_ROWS : int = 9
const GRADIENT := preload("res://Component/UI/logo_gradient_text.gdshader")

## 難易度の色(白い紙の上で読めるよう、少し濃いめ)。ANOTHER は紅のグラデーション(上 → 下)
const LEVEL_COLORS : Array[Color] = [
	Color(0.12, 0.55, 0.22), # EASY
	Color(0.78, 0.58, 0.0), # NORMAL
	Color(0.85, 0.12, 0.1), # HARD
	Color(0.62, 0.0, 0.14), # ANOTHER(グラデーションにできないとき)
]
const ANOTHER_TOP := Color(0.95, 0.12, 0.3)
const ANOTHER_BOTTOM := Color(0.38, 0.0, 0.08)

## 保存する枠を選ぶ画面か
var save_mode : bool = false

var _heading : Label
var _slots : Array[String] = []
var _datas : Array = []
var _row : int = 0
var _bar : ColorRect
var _rows : Array = [] # 行ごとの MarqueeCell の並び
var _list_top : float = 0.0
## 一覧の下: 結果の2行・印の行・表の見出し・表の行(MarqueeCell の並び)
var _summary : Array[MarqueeCell] = []
var _badges : MarqueeCell
var _note : MarqueeCell
var _stage_head : Array[Label] = []
var _stage_rows : Array = []
var _help : Label
var _another_material : ShaderMaterial

func _build() -> void:
	_heading = make_label("REPLAY", 20, accent_color, Vector2(margin, 20.0), size.x - margin * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	var line := ColorRect.new()
	line.color = accent_color
	line.position = Vector2(size.x * 0.5 - 70.0, 48.0)
	line.size = Vector2(140.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	_another_material = ShaderMaterial.new()
	_another_material.shader = GRADIENT
	_another_material.set_shader_parameter("top_color", ANOTHER_TOP)
	_another_material.set_shader_parameter("bottom_color", ANOTHER_BOTTOM)
	_another_material.set_shader_parameter("top_y", 2.0)
	_another_material.set_shader_parameter("bottom_y", 11.0)
	var y := 56.0
	var columns := _columns()
	for i in columns.size():
		var column : Array = columns[i]
		make_label(["", "DATE", "SHIP", "LEVEL", "ST", "SCORE"][i], 8, dim_color, Vector2(column[0], y), column[1], column[2])
	y += 12.0
	_list_top = y
	_bar = make_bar()
	for r in ReplayFile.SLOT_COUNT + 1:
		var cells : Array[MarqueeCell] = []
		for column in columns:
			cells.append(_cell(Vector2(column[0], y + r * ROW_STEP), column[1], column[2], 9))
		_rows.append(cells)
	# 一覧の下: 結果
	var top := y + (ReplayFile.SLOT_COUNT + 1) * ROW_STEP + 6.0
	_rule(top)
	var inner := size.x - 60.0
	_summary.append(_cell(Vector2(30.0, top + 5.0), inner, HORIZONTAL_ALIGNMENT_LEFT, 11))
	_summary.append(_cell(Vector2(30.0, top + 20.0), inner, HORIZONTAL_ALIGNMENT_LEFT, 11))
	_badges = _cell(Vector2(30.0, top + 36.0), inner, HORIZONTAL_ALIGNMENT_LEFT, 9)
	# ステージごとの表
	var table := top + 52.0
	var stage_columns := _stage_columns()
	for i in stage_columns.size():
		var column : Array = stage_columns[i]
		_stage_head.append(make_label(["ST", "STAGE", "SCORE", "撃破", "ミス"][i], 8, dim_color,
			Vector2(column[0], table), column[1], column[2]))
	for r in STAGE_ROWS:
		var cells : Array[MarqueeCell] = []
		for column in stage_columns:
			cells.append(_cell(Vector2(column[0], table + 11.0 + r * STAGE_ROW_STEP), column[1], column[2], 9))
		_stage_rows.append(cells)
	_note = _cell(Vector2(30.0, table + 11.0 + STAGE_ROWS * STAGE_ROW_STEP + 2.0), inner, HORIZONTAL_ALIGNMENT_LEFT, 9)
	_help = make_label("", 10, dim_color, Vector2(margin, size.y - margin - 22.0), size.x - margin * 2.0, HORIZONTAL_ALIGNMENT_CENTER)

func _rule(y : float) -> void:
	var rule := ColorRect.new()
	rule.color = Color(accent_color, 0.5)
	rule.position = Vector2(28.0, y)
	rule.size = Vector2(size.x - 56.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)

## 一覧の列の [左の位置, 幅, 揃え](No / DATE / SHIP / LEVEL / ST / SCORE)
func _columns() -> Array:
	# 文字の大きさ 9 で、No.10 / 12-03 21:45 / ANOTHER / 2-EX / 123,456,789 がちょうど入る幅(機体名の長いものは流す)
	var right := size.x - 18.0
	return [
		[20.0, 30.0, HORIZONTAL_ALIGNMENT_LEFT],
		[52.0, 59.0, HORIZONTAL_ALIGNMENT_LEFT],
		[113.0, 52.0, HORIZONTAL_ALIGNMENT_LEFT],
		[167.0, 57.0, HORIZONTAL_ALIGNMENT_LEFT],
		[226.0, 26.0, HORIZONTAL_ALIGNMENT_CENTER],
		[right - 64.0, 64.0, HORIZONTAL_ALIGNMENT_RIGHT],
	]

## ステージごとの表の列(ST / STAGE / SCORE / 撃破 / ミス)
func _stage_columns() -> Array:
	var right := size.x - 30.0
	return [
		[30.0, 26.0, HORIZONTAL_ALIGNMENT_LEFT],
		[58.0, right - 58.0 - 136.0, HORIZONTAL_ALIGNMENT_LEFT],
		[right - 132.0, 70.0, HORIZONTAL_ALIGNMENT_RIGHT],
		[right - 58.0, 34.0, HORIZONTAL_ALIGNMENT_RIGHT],
		[right - 20.0, 20.0, HORIZONTAL_ALIGNMENT_RIGHT],
	]

func _cell(at : Vector2, width : float, align : HorizontalAlignment, font_size : int) -> MarqueeCell:
	var l := make_label("", font_size, ink_color, Vector2.ZERO, width, align)
	remove_child(l)
	var cell := MarqueeCell.make(l, Vector2(width, font_size + 6.0))
	cell.position = at
	add_child(cell)
	return cell

func _on_open() -> void:
	_slots.clear()
	_datas.clear()
	if not save_mode:
		_slots.append(ReplayFile.LAST)
	for i in ReplayFile.SLOT_COUNT:
		_slots.append(ReplayFile.slot_name(i))
	for slot in _slots:
		_datas.append(ReplayFile.load_slot(slot))
	if save_mode:
		_slots.append("") # 保存しない
		_datas.append({})
	_heading.text = "SAVE REPLAY" if save_mode else "REPLAY"
	_help.text = "↑↓ 選択   SHOT 保存   IGNITE 保存しない" if save_mode else "↑↓ 選択   SHOT 再生   IGNITE 戻る"
	_row = 0
	if save_mode:
		# 空いている枠を、はじめから選んでおく
		for i in ReplayFile.SLOT_COUNT:
			if (_datas[i] as Dictionary).is_empty():
				_row = i
				break
	_refresh()

func _handle_input() -> void:
	if pressed_up():
		_move(-1)
	elif pressed_down():
		_move(1)
	elif pressed_ok():
		_decide()
	elif pressed_back():
		if save_mode:
			Replay.pending = {}
		close()

func _move(direction : int) -> void:
	_row = wrapi(_row + direction, 0, _slots.size())
	SoundManager.play(move_sound)
	_refresh()

func _decide() -> void:
	var slot : String = _slots[_row]
	if save_mode:
		if slot != "" and not Replay.pending.is_empty():
			ReplayFile.save(slot, Replay.pending)
			SoundManager.play(confirm_sound)
		Replay.pending = {}
		close()
		return
	var data : Dictionary = _datas[_row]
	if data.is_empty():
		SoundManager.play(back_sound)
		return
	SoundManager.play(confirm_sound)
	is_open = false
	play_requested.emit(data)

func _refresh() -> void:
	for r in _rows.size():
		var cells : Array = _rows[r]
		var selected := r == _row
		for cell in cells:
			cell.show_text("", Color.WHITE if selected else ink_color)
			cell.set_scrolling(selected)
		if r >= _slots.size():
			continue
		var slot : String = _slots[r]
		if slot == "":
			cells[1].show_text("保存しない", Color.WHITE if selected else ink_color)
			continue
		var base := Color.WHITE if selected else ink_color
		cells[0].show_text("LAST" if slot == ReplayFile.LAST else "No.%s" % slot.substr(4), base)
		var info := ReplayFile.describe(_datas[r])
		if info.is_empty():
			cells[1].show_text("EMPTY", Color.WHITE if selected else dim_color)
			continue
		var rows := ReplayFile.stage_rows(_datas[r])
		cells[1].show_text(info["date"], base)
		cells[2].show_text(info["ship"], Color.WHITE if selected else _ship_color(_datas[r]))
		var difficulty := int((_datas[r] as Dictionary).get("difficulty", 1))
		# ANOTHER は紅のグラデーション(シェーダーは白い文字だけを塗り替えるので、白で書く)。
		# 選んでいる行は、赤い帯の上なので白のまま
		var gradient := difficulty == RunConfig.ANOTHER and not selected
		cells[3].show_text(info["level"], Color.WHITE if selected or gradient else _level_color(difficulty))
		cells[3].label.material = _another_material if gradient else null
		cells[4].show_text(ReplayFile.stage_code(rows), base)
		cells[5].show_text(ReplayFile.comma(int(info["score"])), base)
	_bar.position = Vector2(18.0, _list_top + _row * ROW_STEP - 1.0)
	_bar.size = Vector2(size.x - 36.0, ROW_STEP)
	_show_detail()

func _level_color(difficulty : int) -> Color:
	return LEVEL_COLORS[clampi(difficulty, 0, LEVEL_COLORS.size() - 1)]

## 機体の色(イグナイトの色を、白い紙の上で読めるくらいに濃くする)
func _ship_color(data : Dictionary) -> Color:
	var path := str(data.get("ship", ""))
	if path != "" and ResourceLoader.exists(path):
		var ship = load(path)
		if ship and "ignite_color" in ship:
			var c : Color = ship.ignite_color
			return Color.from_hsv(c.h, clampf(c.s + 0.1, 0.0, 1.0), minf(c.v, 0.72))
	return ink_color

func _show_detail() -> void:
	for cell in _summary:
		cell.show_text("", ink_color)
		cell.set_scrolling(true) # 結果の行も、入りきらなければ流す
	_badges.show_text("", accent_color)
	_note.show_text("", dim_color)
	for cells in _stage_rows:
		for cell in cells:
			cell.show_text("", ink_color)
	var data : Dictionary = Replay.pending if save_mode else _datas[_row]
	var info := ReplayFile.describe(data)
	var has := not info.is_empty()
	for label in _stage_head:
		label.visible = has
	if not has:
		return
	var rows := ReplayFile.stage_rows(data)
	var reached := ""
	if not rows.is_empty():
		var last : Dictionary = rows.back()
		reached = "%s周目 %s" % [last["loop"], "EXTRA STAGE" if last["extra"] else "STAGE " + str(last["code"]).substr(2)]
	var head := "今のプレイ:  " if save_mode else ""
	_summary[0].show_text("%s%s   %s   %s %s" % [head, info["end"], reached, info["ship"], info["level"]], ink_color)
	var deaths := 0
	var known := not rows.is_empty()
	for r in rows:
		if int(r["deaths"]) < 0:
			known = false
		else:
			deaths += int(r["deaths"])
	var misses := ("   ミス %d" % deaths) if known else ""
	_summary[1].show_text("SCORE %s   撃破 %s%s" % [ReplayFile.comma(int(info["score"])), ReplayFile.comma(int(info["kills"])), misses], ink_color)
	_badges.show_text("  ".join(ReplayFile.badges(data, rows).map(func(b : String) -> String: return "◆ " + b)), accent_color)
	# ステージごと(多すぎるときは、最後のほう)
	var first := maxi(rows.size() - STAGE_ROWS, 0)
	for i in mini(rows.size(), STAGE_ROWS):
		var row : Dictionary = rows[first + i]
		var cells : Array = _stage_rows[i]
		var tint := Color(0.2, 0.55, 0.75) if row["extra"] else ink_color # Extra は氷の水色
		cells[0].show_text(str(row["code"]), tint)
		cells[1].show_text(str(row["name"]), tint)
		cells[2].show_text("+" + ReplayFile.comma(int(row["gain"])), ink_color)
		cells[3].show_text(ReplayFile.comma(int(row["kills"])), ink_color)
		cells[4].show_text(str(row["deaths"]) if int(row["deaths"]) >= 0 else "-", ink_color)
		cells[1].set_scrolling(true) # ステージ名は長いので、入りきらなければ流す
	if save_mode:
		if _slots[_row] != "" and not (_datas[_row] as Dictionary).is_empty():
			_note.show_text("この枠のリプレイは上書きされます", accent_color)
	elif not info["locked"]:
		_note.show_text("※ 60fps 固定でない状態で記録(ずれることがあります)", dim_color)
