extends TitlePanel
class_name ScoreBoardPanel
## タイトル画面の SCORE BOARD。過去 20 回のプレイの記録(ScoreBoard)を一覧にする。
## 上下で記録を選ぶと、下の欄に詳しい内容(日時・機体・到達ステージ・被弾数・ボム使用数・撃破数・レート)が出る。
## 左右で並び順(新しい順 / スコア順)を変える。戻るボタンか決定で閉じる。
## RATE の列は、そのプレイのレート(0〜16。プラクティスと同じ色の段階)。下に、ゲームレート(RECENT 15 回と
## HIGH SCORE 15 回から出す)を出す。HIGH SCORE は、古くなって RECENT から消えた上位の記録も並べる。

const _Rating := preload("res://Component/Practice/practice_rating.gd")

const SORT_NAMES : Array[String] = ["RECENT", "HIGH SCORE"]
const LIST_ROWS : int = ScoreBoard.MAX_ENTRIES
const ROW_STEP : float = 11.0

var _entries : Array = []
var _sorted : Array = []
var _sort : int = 0
var _row : int = 0
var _bar : ColorRect
var _sort_labels : Array[Label] = []
var _rows : Array = [] # 1行ごとの [番号, 日付, スコア, 難易度, 評価] の Label
var _empty : Label
var _detail : Array[Label] = []
var _high : Array = []
var _badge : RateBadge

func _build() -> void:
	var y := make_heading("SCORE BOARD", 20.0)
	_sort_labels.append(make_label(SORT_NAMES[0], 12, ink_color, Vector2(size.x * 0.5 - 120.0, y), 110.0, HORIZONTAL_ALIGNMENT_CENTER))
	_sort_labels.append(make_label(SORT_NAMES[1], 12, ink_color, Vector2(size.x * 0.5 + 10.0, y), 110.0, HORIZONTAL_ALIGNMENT_CENTER))
	y += 20.0
	# 見出しの行
	var columns := _columns()
	for i in columns.size():
		var column : Array = columns[i]
		make_label(["No.", "DATE", "SCORE", "LEVEL", "RATE"][i], 9, dim_color, Vector2(column[0], y), column[1], column[2])
	y += 13.0
	_bar = make_bar()
	for r in LIST_ROWS:
		var labels : Array[Label] = []
		for column in columns:
			labels.append(make_label("", 10, ink_color, Vector2(column[0], y + r * ROW_STEP), column[1], column[2]))
		_rows.append(labels)
	_empty = make_label("NO RECORDS", 14, dim_color, Vector2(margin, y + 90.0), size.x - margin * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	# 詳しい内容の欄
	var top := y + LIST_ROWS * ROW_STEP + 6.0
	var line := ColorRect.new()
	line.color = Color(accent_color, 0.5)
	line.position = Vector2(28.0, top)
	line.size = Vector2(size.x - 56.0, 1.0)
	add_child(line)
	for i in 4:
		_detail.append(make_label("", 11, ink_color, Vector2(30.0, top + 5.0 + i * 15.0), size.x - 60.0))
	# ゲームレート(枠の色は段階。16 に届いたら、豪華な枠と王冠)
	_badge = RateBadge.new()
	_badge.title = "GAME RATE"
	_badge.font = font
	_badge.font_size = 10
	_badge.size = Vector2(150.0, 28.0)
	_badge.position = Vector2((size.x - _badge.size.x) * 0.5, top + 68.0)
	add_child(_badge)
	make_label("↑↓ 選択   ←→ 並び順   IGNITE 戻る", 10, dim_color, Vector2(margin, size.y - margin - 22.0),
		size.x - margin * 2.0, HORIZONTAL_ALIGNMENT_CENTER)

## 列の [左の位置, 幅, 揃え]
func _columns() -> Array:
	return [
		[20.0, 22.0, HORIZONTAL_ALIGNMENT_RIGHT],
		[56.0, 44.0, HORIZONTAL_ALIGNMENT_LEFT],
		[96.0, 96.0, HORIZONTAL_ALIGNMENT_RIGHT],
		[204.0, 62.0, HORIZONTAL_ALIGNMENT_LEFT],
		[268.0, 40.0, HORIZONTAL_ALIGNMENT_CENTER],
	]

func _on_open() -> void:
	_entries = ScoreBoard.load_entries()
	_high = ScoreBoard.load_high_scores()
	var game_rate := ScoreBoard.game_rate()
	_badge.rate = game_rate
	_badge.crowned = game_rate >= _Rating.MAX_RATE
	_row = 0
	_apply_sort()

func _handle_input() -> void:
	if pressed_up():
		_move(-1)
	elif pressed_down():
		_move(1)
	elif pressed_left() or pressed_right():
		_sort = 1 - _sort
		_row = 0
		SoundManager.play(move_sound)
		_apply_sort()
	elif pressed_back() or pressed_ok():
		close()

func _move(direction : int) -> void:
	if _sorted.is_empty():
		return
	_row = wrapi(_row + direction, 0, _sorted.size())
	SoundManager.play(move_sound)
	_refresh()

func _apply_sort() -> void:
	_sorted = _entries.duplicate()
	if _sort == 1:
		# RECENT から消えた、上位の記録も並べる(同じプレイは1つに)
		var seen := {}
		for e in _sorted:
			seen[_entry_id(e)] = true
		for e in _high:
			if not seen.has(_entry_id(e)):
				_sorted.append(e)
		_sorted.sort_custom(func(a : Dictionary, b : Dictionary) -> bool: return int(a.get("score", 0)) > int(b.get("score", 0)))
		if _sorted.size() > LIST_ROWS:
			_sorted.resize(LIST_ROWS)
	_refresh()

func _refresh() -> void:
	for i in _sort_labels.size():
		set_color(_sort_labels[i], accent_color if i == _sort else dim_color)
		_sort_labels[i].text = ("<  %s  >" if i == _sort else "%s") % SORT_NAMES[i]
	_empty.visible = _sorted.is_empty()
	for r in LIST_ROWS:
		var labels : Array = _rows[r]
		var has := r < _sorted.size()
		var color := Color.WHITE if r == _row and has else ink_color
		for label in labels:
			set_color(label, color)
			label.text = ""
		if not has:
			continue
		var entry : Dictionary = _sorted[r]
		if r != _row:
			var result_color := _result_color(entry)
			for label in labels:
				set_color(label, result_color)
		labels[0].text = "%02d" % (r + 1)
		labels[1].text = _short_date(entry)
		labels[2].text = format_score(int(entry.get("score", 0)))
		labels[3].text = ScoreBoard.difficulty_name(entry)
		var play := ScoreBoard.play_rate(entry)
		labels[4].text = "%.1f" % play
		if r != _row:
			set_color(labels[4], _Rating.color_of(play))
	_bar.visible = not _sorted.is_empty()
	if _sorted.is_empty():
		for label in _detail:
			label.text = ""
		_detail[0].text = "まだ記録がありません。"
		return
	var first : Label = _rows[_row][0]
	_bar.position = Vector2(margin + 8.0, first.position.y)
	_bar.size = Vector2(size.x - (margin + 8.0) * 2.0, ROW_STEP)
	_show_detail(_sorted[_row])

func _show_detail(entry : Dictionary) -> void:
	var stage := str(entry.get("stage", "---"))
	_detail[0].text = "%s    %s" % [str(entry.get("date", "")).replace("T", " ").left(16), str(entry.get("ship", "---"))]
	if entry.has("play_time"):
		_detail[0].text += "    %s" % _format_time(float(entry["play_time"]))
	_detail[1].text = "%s  /  %s  /  %s" % [ScoreBoard.difficulty_name(entry), ScoreBoard.result_text(entry) + ("" if ScoreBoard.result_of(entry) != ScoreBoard.FAILED else "  (" + stage + ")"),
		format_score(int(entry.get("score", 0)))]
	set_color(_detail[1], _result_color(entry))
	_detail[2].text = "ミス %s   被弾 %d   グレイズ %s   イグナイト %d" % [str(entry.get("misses", "-")), int(entry.get("hits", 0)),
		str(entry.get("grazes", "-")), int(entry.get("bombs", 0))]
	var play := ScoreBoard.play_rate(entry)
	_detail[3].text = "RATE  %.2f  %s    技術 %d点  評価 %s" % [play, _Rating.tier_name(play), roundi(ScoreBoard.skill_value(entry)), ScoreBoard.grade(entry)]
	set_color(_detail[3], _Rating.color_of(play))

## 結果の色: 一周目のクリア(CLEAR)は黄色、二周目のクリア(ALL CLEAR)は赤、それ以外は墨
func _result_color(entry : Dictionary) -> Color:
	if bool(entry.get("assist", false)) and ScoreBoard.result_of(entry) != ScoreBoard.FAILED:
		return Color(0.15, 0.62, 0.3) # アシストを使ったクリアは緑
	match ScoreBoard.result_of(entry):
		ScoreBoard.CLEAR:
			return Color(0.86, 0.62, 0.0)
		ScoreBoard.ALL_CLEAR:
			return Color(0.85, 0.08, 0.05)
	return ink_color

static func _entry_id(entry : Dictionary) -> String:
	return "%s|%s" % [str(entry.get("time", "")), str(entry.get("score", 0))]

func _short_date(entry : Dictionary) -> String:
	var date := str(entry.get("date", ""))
	return date.substr(5, 5).replace("-", "/") if date.length() >= 10 else "--/--"

## 1234567 → "1,234,567"
static func format_score(value : int) -> String:
	var digits := str(absi(value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.right(3) + result
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + result

## 秒を「分:秒.百分の一」の文字にする(クリアタイム)
func _format_time(seconds : float) -> String:
	var total := maxf(seconds, 0.0)
	return "%d:%05.2f" % [int(total / 60.0), fmod(total, 60.0)]
