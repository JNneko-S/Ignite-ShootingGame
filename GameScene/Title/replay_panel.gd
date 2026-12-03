extends TitlePanel
class_name ReplayPanel
## タイトル画面の REPLAY。保存したリプレイ(ReplayFile)を一覧にして、選んだものを再生する。
## save_mode で開くと、終わったばかりのプレイ(Replay.pending)を、どの枠に残すか選ぶ画面になる。
##   一覧:   上下で選ぶ → ショットで再生 / イグナイトで戻る
##   保存:   上下で枠を選ぶ → ショットで保存(上書き)/ 「保存しない」かイグナイトで、残さずに閉じる

## 再生するリプレイを選んだ(タイトル画面が、画面を暗くしてから Replay.play する)
signal play_requested(data : Dictionary)

const ROW_STEP : float = 13.0

## 保存する枠を選ぶ画面か
var save_mode : bool = false

var _heading : Label
var _slots : Array[String] = []
var _datas : Array = []
var _row : int = 0
var _bar : ColorRect
var _rows : Array = []
var _detail : Array[Label] = []
var _help : Label
var _list_top : float = 0.0

func _build() -> void:
	_heading = make_label("REPLAY", 20, accent_color, Vector2(margin, 20.0), size.x - margin * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	var line := ColorRect.new()
	line.color = accent_color
	line.position = Vector2(size.x * 0.5 - 70.0, 48.0)
	line.size = Vector2(140.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	var y := 58.0
	var columns := _columns()
	for i in columns.size():
		var column : Array = columns[i]
		make_label(["", "DATE", "SHIP", "LEVEL", "ST", "SCORE"][i], 9, dim_color, Vector2(column[0], y), column[1], column[2])
	y += 13.0
	_list_top = y
	_bar = make_bar()
	for r in ReplayFile.SLOT_COUNT + 1:
		var labels : Array[Label] = []
		for column in columns:
			labels.append(make_label("", 10, ink_color, Vector2(column[0], y + r * ROW_STEP), column[1], column[2]))
		_rows.append(labels)
	var top := y + (ReplayFile.SLOT_COUNT + 1) * ROW_STEP + 8.0
	var rule := ColorRect.new()
	rule.color = Color(accent_color, 0.5)
	rule.position = Vector2(28.0, top)
	rule.size = Vector2(size.x - 56.0, 1.0)
	add_child(rule)
	for i in 3:
		_detail.append(make_label("", 11, ink_color, Vector2(30.0, top + 6.0 + i * 15.0), size.x - 60.0))
	_help = make_label("", 10, dim_color, Vector2(margin, size.y - margin - 22.0), size.x - margin * 2.0, HORIZONTAL_ALIGNMENT_CENTER)

## 列の [左の位置, 幅, 揃え]
func _columns() -> Array:
	return [
		[22.0, 40.0, HORIZONTAL_ALIGNMENT_LEFT],
		[62.0, 64.0, HORIZONTAL_ALIGNMENT_LEFT],
		[128.0, 62.0, HORIZONTAL_ALIGNMENT_LEFT],
		[186.0, 50.0, HORIZONTAL_ALIGNMENT_LEFT],
		[236.0, 16.0, HORIZONTAL_ALIGNMENT_CENTER],
		[252.0, 64.0, HORIZONTAL_ALIGNMENT_RIGHT],
	]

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
		var labels : Array = _rows[r]
		var has := r < _slots.size()
		for label in labels:
			label.text = ""
			set_color(label, Color.WHITE if r == _row else ink_color)
		if not has:
			continue
		var slot : String = _slots[r]
		if slot == "":
			labels[1].text = "保存しない"
			continue
		labels[0].text = "LAST" if slot == ReplayFile.LAST else "No.%s" % slot.substr(4)
		var info := ReplayFile.describe(_datas[r])
		if info.is_empty():
			labels[1].text = "-- EMPTY --"
			if r != _row:
				set_color(labels[1], dim_color)
			continue
		labels[1].text = info["date"]
		labels[2].text = info["ship"]
		labels[3].text = info["level"]
		labels[4].text = str(info["stage"]).replace("STAGE", "")
		labels[5].text = str(info["score"])
	_bar.position = Vector2(18.0, _list_top + _row * ROW_STEP - 1.0)
	_bar.size = Vector2(size.x - 36.0, ROW_STEP)
	_show_detail()

func _show_detail() -> void:
	for label in _detail:
		label.text = ""
	var info : Dictionary = {}
	if save_mode:
		info = ReplayFile.describe(Replay.pending)
		_detail[0].text = "今のプレイ:  %s  %s  %s" % [info.get("ship", ""), info.get("level", ""), info.get("end", "")]
		_detail[1].text = "SCORE %s   撃破 %s" % [str(info.get("score", 0)), str(info.get("kills", 0))]
		if _slots[_row] != "" and not (_datas[_row] as Dictionary).is_empty():
			_detail[2].text = "この枠のリプレイは上書きされます"
		return
	info = ReplayFile.describe(_datas[_row])
	if info.is_empty():
		return
	_detail[0].text = "%s   %s" % [info["end"], info["stage"]]
	_detail[1].text = "SCORE %d   撃破 %d" % [info["score"], info["kills"]]
	if not info["locked"]:
		_detail[2].text = "※ 60fps 固定でない状態で記録(ずれることがあります)"
