extends TitlePanel
class_name OptionPanel
const _WebBuild := preload("res://Component/Settings/web_build.gd")
## タイトル画面の OPTION。値は GameSettings に入れて、すぐに反映する。
##   BGM / SE VOL : 左右で音量(0〜10)
##   GRAPHIC      : 左右でウインドウの大きさ(ゲーム画面 336x448 の整数倍。モニタに収まるものだけ)
##   MODE         : 左右で WINDOW / FULLSCREEN / BORDERLESS
##   VSYNC        : 左右で垂直同期のオン・オフ
##   SHAKE        : 左右で画面の揺れの強さ(0〜100%)
##   FLASH        : 左右で画面のフラッシュの明るさ(0〜100%)
##   HITBOX       : 左右で自機の当たり判定の表示(FOCUS / ALWAYS / OFF)
##   COUNTDOWN    : 左右でオン・オフ(ポーズ画面の RESUME で、3・2・1 と数えてから再開する)
##   SLOW MODE    : 左右でオン・オフ(オンだとスコアとリプレイが保存されない)
##   RATE DOWN    : 左右でオン・オフ(オンだと、直近のプレイが悪いとゲームレートが下がる)
##   KEY CONFIG   : 決定で、キーの割り当ての画面へ
##   RESET        : 決定で、設定を初期状態に戻す
##   DELETE DATA  : 決定で、セーブデータを削除する(3回確認する)
##   QUIT         : 決定で、設定を保存してオプションを閉じる(戻るボタンでも同じ)
## キーの割り当ての画面: 決定してから、割り当てたいキーかボタンを押す(Capture Time 秒で取り消し)。

## キーの入力を待つ時間(秒)
@export var capture_time : float = 5.0

enum Row { BGM, SE, GRAPHIC, MODE, VSYNC, SHAKE, FLASH, EYE_CARE, HITBOX, UI_STYLE, COUNTDOWN, SLOW, RATE_DOWN, KEY_CONFIG, RESET, DELETE_DATA, QUIT }
const ROW_NAMES : Array[String] = ["BGM", "SE VOL", "GRAPHIC", "MODE", "VSYNC", "SHAKE", "FLASH", "EYE CARE", "HITBOX", "UI",
	"COUNTDOWN", "SLOW MODE", "RATE DOWN", "KEY CONFIG", "RESET", "DELETE DATA", "QUIT"]
const ROW_HELP : Array[String] = [
	"BGM の音量を調整します。",
	"効果音の音量を調整します。",
	"ウインドウの大きさを変更します(ゲーム画面の整数倍)。\nウインドウ表示のときだけ有効です。",
	"表示モードを切り替えます。\nWINDOW / FULLSCREEN / BORDERLESS",
	"垂直同期を切り替えます。\n画面のちらつき(ティアリング)を防ぎます。",
	"爆発などでの、画面の揺れの強さを変更します。\n0% で揺れなくなります。",
	"画面全体が光る演出の明るさを変更します。\nまぶしいときは下げてください。",
	"弾幕による目の疲れを和らげます。\nSOFT: 背景暗化＋眩しさ抑制 / MAX: 弾の点滅停止＋閃光大幅減",
	"自機の当たり判定の表示を切り替えます。\nFOCUS: 低速移動中 / ALWAYS: 常に / OFF: なし",
	"ゲーム中の画面表示を切り替えます。\nNEW: ゲージは画面の下 / OLD: 以前の配置(左上)",
	"ポーズ画面で RESUME を選んだとき、
3・2・1 と数えてから再開します。",
	"敵弾が増えたときに、意図的に処理落ちさせます。\n有効にすると、スコアやリプレイが保存されません。",
	"ゲームレートが下がるようにします。直近15回の\nうち5回以上が今のレートより低いと下がります。",
	"ショット・イグナイト・低速移動・ポーズ・\n方向移動の割り当てを変更します。",
	"すべての設定を初期状態に戻します。\n(遊んだ記録は消えません)",
	"セーブデータを削除します。実績・解禁・記録・\nリプレイが消えます(設定は残ります)。",
	"設定を保存して、オプションを終了します。",
]
const KEY_HELP : String = "決定を押してから、割り当てたいキーか\nボタンを押してください。(%d秒で取り消し)\n同じキーを使っていた操作とは、入れ替わります。"

const ROW_TOP : float = 64.0
const ROW_STEP : float = 16.4 # 17行が、説明の欄の線と重ならない間隔
const WEB_ROW_STEP : float = 23.0 # Web 版(11行)はゆったり並べる
## Web 版で表示する項目(ウィンドウ/VSync/処理落ち/レート/データ削除を除く)
const WEB_ROWS : Array[int] = [Row.BGM, Row.SE, Row.SHAKE, Row.FLASH, Row.EYE_CARE, Row.HITBOX, Row.UI_STYLE, Row.COUNTDOWN, Row.KEY_CONFIG, Row.RESET, Row.QUIT]
const NAME_X : float = 34.0
const VALUE_X : float = 150.0
const PAD_X : float = 238.0

## 実際に画面に並んでいる Row の一覧
var _active_rows : Array[int] = []
var _row : int = 0
var _names : Array[Label] = []
var _values : Array[Label] = []
var _bar : ColorRect
var _help : Label
var _hint : Label
## キーの割り当ての画面
var _keys_page : Control
var _key_names : Array[Label] = []
var _key_values : Array[Label] = []
var _pad_values : Array[Label] = []
var _key_bar : ColorRect
var _key_row : int = 0
var _in_keys : bool = false
## キーの入力を待っている残り時間(秒)。0 なら待っていない
var _capture_left : float = 0.0
var _main_page : Control
## セーブデータ削除の確認の画面。3回とも「はい」を選んだら消す
const DELETE_QUESTIONS : Array[String] = ["セーブデータを削除しますか", "本当に削除していいんですか？", "後悔しないんですよね？"]
const WIPE := preload("res://GameScene/Title/save_wipe_sequence.gd")
var _confirm_page : Control
var _confirm_question : Label
var _confirm_count : Label
var _confirm_choices : Array[Label] = []
var _confirm_bar : ColorRect
## 確認の何回目か(0 なら、確認していない)と、選んでいる答え(0: いいえ / 1: はい)
var _confirm_step : int = 0
var _confirm_choice : int = 0
var _wiping : bool = false

func _build() -> void:
	var heading_bottom := make_heading("OPTION", 22.0)
	_main_page = _page()
	_bar = _page_bar(_main_page)
	var is_web := _WebBuild.is_web()
	_active_rows.clear()
	if is_web:
		_active_rows.assign(WEB_ROWS)
	else:
		for i in ROW_NAMES.size():
			_active_rows.append(i)
	var row_step := WEB_ROW_STEP if is_web else ROW_STEP
	var row_start := heading_bottom + (16.0 if is_web else 8.0)
	for i in _active_rows.size():
		var row_id := _active_rows[i]
		var y := row_start + i * row_step
		_names.append(_page_label(_main_page, ROW_NAMES[row_id], 13, Vector2(NAME_X, y)))
		_values.append(_page_label(_main_page, "", 13, Vector2(VALUE_X, y), size.x - VALUE_X - 32.0, HORIZONTAL_ALIGNMENT_CENTER))
	_keys_page = _page()
	_key_bar = _page_bar(_keys_page)
	_page_label(_keys_page, "KEY", 11, Vector2(VALUE_X, heading_bottom - 4.0), 80.0, HORIZONTAL_ALIGNMENT_CENTER).add_theme_color_override("font_color", dim_color)
	_page_label(_keys_page, "PAD", 11, Vector2(PAD_X, heading_bottom - 4.0), 70.0, HORIZONTAL_ALIGNMENT_CENTER).add_theme_color_override("font_color", dim_color)
	var key_rows := GameSettings.BINDABLE.size() + 2
	for i in key_rows:
		var y := heading_bottom + 12.0 + i * 21.0
		var title : String = "DEFAULT" if i == key_rows - 2 else ("BACK" if i == key_rows - 1 else GameSettings.BINDABLE[i][1])
		_key_names.append(_page_label(_keys_page, title, 13, Vector2(NAME_X, y)))
		_key_values.append(_page_label(_keys_page, "", 13, Vector2(VALUE_X, y), 80.0, HORIZONTAL_ALIGNMENT_CENTER))
		_pad_values.append(_page_label(_keys_page, "", 13, Vector2(PAD_X, y), 70.0, HORIZONTAL_ALIGNMENT_CENTER))
	_confirm_page = _page()
	_confirm_bar = _page_bar(_confirm_page)
	_confirm_question = _page_label(_confirm_page, "", 14, Vector2(20.0, 130.0), size.x - 40.0, HORIZONTAL_ALIGNMENT_CENTER)
	_confirm_count = _page_label(_confirm_page, "", 10, Vector2(20.0, 100.0), size.x - 40.0, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 2:
		_confirm_choices.append(_page_label(_confirm_page, ["いいえ", "はい"][i], 14, Vector2(60.0, 186.0 + i * 30.0), size.x - 120.0, HORIZONTAL_ALIGNMENT_CENTER))
	# 説明の欄と、操作の案内
	var line := ColorRect.new()
	line.color = Color(accent_color, 0.5)
	line.position = Vector2(28.0, size.y - 98.0) # 項目(COUNTDOWN を足して15行)と重ならない高さ
	line.size = Vector2(size.x - 56.0, 1.0)
	add_child(line)
	_help = make_label("", 11, ink_color, Vector2(28.0, size.y - 90.0), size.x - 56.0)
	_help.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_hint = make_label("↑↓ 選択   ←→ 変更   SHOT 決定   IGNITE 戻る", 10, dim_color, Vector2(margin, size.y - margin - 22.0),
		size.x - margin * 2.0, HORIZONTAL_ALIGNMENT_CENTER)

func _page() -> Control:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size = size
	add_child(page)
	return page

func _page_bar(page : Control) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = accent_color
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(bar)
	return bar

func _page_label(page : Control, text : String, font_size : int, at : Vector2, width : float = 0.0,
		align : HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := make_label(text, font_size, ink_color, at, width, align)
	label.reparent(page, false)
	return label

func _on_open() -> void:
	_in_keys = false
	_capture_left = 0.0
	_confirm_step = 0
	_row = 0
	_show_page()

func _show_page() -> void:
	_main_page.visible = not _in_keys and _confirm_step == 0
	_confirm_page.visible = _confirm_step > 0
	_keys_page.visible = _in_keys
	_refresh()

# ---------------------------------------------------------------- 入力

func _handle_input() -> void:
	if _wiping:
		return
	if _confirm_step > 0:
		_handle_confirm_input()
		return
	if _capture_left > 0.0:
		_capture_left -= get_process_delta_time()
		if _capture_left <= 0.0:
			_capture_left = 0.0
			SoundManager.play(back_sound)
		_refresh()
		return
	if _in_keys:
		_handle_keys_input()
		return
	if pressed_up():
		_select(_row - 1)
	elif pressed_down():
		_select(_row + 1)
	elif pressed_left():
		_change(-1)
	elif pressed_right():
		_change(1)
	elif pressed_ok():
		_decide()
	elif pressed_back():
		_quit()

func _current_row_id() -> int:
	if _active_rows.is_empty():
		return Row.QUIT
	return _active_rows[clampi(_row, 0, _active_rows.size() - 1)]

func _select(row : int) -> void:
	_row = wrapi(row, 0, _active_rows.size())
	SoundManager.play(move_sound)
	_refresh()

## 左右で値を変える
func _change(direction : int) -> void:
	match _current_row_id():
		Row.BGM:
			GameSettings.bgm_volume = clampi(GameSettings.bgm_volume + direction, 0, GameSettings.VOLUME_STEPS)
			GameSettings.apply_audio()
		Row.SE:
			GameSettings.se_volume = clampi(GameSettings.se_volume + direction, 0, GameSettings.VOLUME_STEPS)
			GameSettings.apply_audio()
		Row.GRAPHIC:
			# 右で大きく、左で小さく(1 倍 〜 モニタに収まる倍率)
			GameSettings.window_scale = wrapi(GameSettings.window_scale + direction, 1, GameSettings.max_window_scale() + 1)
			GameSettings.apply_video()
		Row.MODE:
			GameSettings.mode = wrapi(GameSettings.mode + direction, 0, GameSettings.MODE_NAMES.size())
			GameSettings.apply_video()
		Row.VSYNC:
			GameSettings.vsync = not GameSettings.vsync
			GameSettings.apply_video()
		Row.SHAKE:
			GameSettings.shake_percent = GameSettings.step_effect(GameSettings.shake_percent, direction)
		Row.FLASH:
			GameSettings.flash_percent = GameSettings.step_effect(GameSettings.flash_percent, direction)
		Row.EYE_CARE:
			GameSettings.eye_care = wrapi(GameSettings.eye_care + direction, 0, GameSettings.EYE_CARE_NAMES.size())
			GameSettings.changed.emit()
		Row.HITBOX:
			GameSettings.hitbox_mode = wrapi(GameSettings.hitbox_mode + direction, 0, GameSettings.HITBOX_NAMES.size())
		Row.UI_STYLE:
			GameSettings.ui_style = wrapi(GameSettings.ui_style + direction, 0, GameSettings.UI_STYLE_NAMES.size())
		Row.COUNTDOWN:
			GameSettings.resume_countdown = not GameSettings.resume_countdown
		Row.SLOW:
			GameSettings.slow_mode = not GameSettings.slow_mode
		Row.RATE_DOWN:
			GameSettings.rate_can_drop = not GameSettings.rate_can_drop
		_:
			return
	SoundManager.play(move_sound) # SE の音量を変えたときは、新しい音量で鳴る
	_refresh()

func _decide() -> void:
	match _current_row_id():
		Row.KEY_CONFIG:
			SoundManager.play(confirm_sound)
			_in_keys = true
			_key_row = 0
			_show_page()
		Row.RESET:
			SoundManager.play(confirm_sound)
			GameSettings.reset_to_defaults()
			_refresh()
			_help.text = "すべての設定を、初期状態に戻しました。"
		Row.DELETE_DATA:
			SoundManager.play(confirm_sound)
			_ask(1)
		Row.QUIT:
			_quit()
		Row.COUNTDOWN, Row.SLOW, Row.RATE_DOWN, Row.VSYNC, Row.EYE_CARE, Row.HITBOX, Row.UI_STYLE:
			_change(1)
		_:
			pass

## 設定を保存して閉じる
func _quit() -> void:
	GameSettings.save_settings()
	close()

# ---------------------------------------------------------------- セーブデータの削除

## step 回目の確認を出す。選んでいるのは、いつも「いいえ」から(連打で消えないように)
func _ask(step : int) -> void:
	_confirm_step = step
	_confirm_choice = 0
	_opened_frame = Engine.get_process_frames()
	_show_page()

func _handle_confirm_input() -> void:
	if pressed_up() or pressed_down() or pressed_left() or pressed_right():
		_confirm_choice = 1 - _confirm_choice
		SoundManager.play(move_sound)
		_refresh()
	elif pressed_back() or (pressed_ok() and _confirm_choice == 0):
		SoundManager.play(back_sound)
		_confirm_step = 0
		_show_page()
	elif pressed_ok():
		SoundManager.play(confirm_sound)
		if _confirm_step < DELETE_QUESTIONS.size():
			_ask(_confirm_step + 1)
		else:
			_wiping = true
			WIPE.play(get_tree())

func _refresh_confirm() -> void:
	_confirm_question.text = DELETE_QUESTIONS[_confirm_step - 1]
	_confirm_count.text = "確認 %d / %d" % [_confirm_step, DELETE_QUESTIONS.size()]
	for i in _confirm_choices.size():
		set_color(_confirm_choices[i], Color.WHITE if i == _confirm_choice else ink_color)
	_place_bar(_confirm_bar, _confirm_choices[_confirm_choice])
	_help.text = "実績・解禁・プラクティスとスコアの記録・\nリプレイが消えます。元には戻せません。"

# ---------------------------------------------------------------- キーの割り当て

func _handle_keys_input() -> void:
	var rows := _key_names.size()
	if pressed_up():
		_key_row = wrapi(_key_row - 1, 0, rows)
		SoundManager.play(move_sound)
		_refresh()
	elif pressed_down():
		_key_row = wrapi(_key_row + 1, 0, rows)
		SoundManager.play(move_sound)
		_refresh()
	elif pressed_ok():
		SoundManager.play(confirm_sound)
		if _key_row == rows - 1:
			_leave_keys()
		elif _key_row == rows - 2:
			GameSettings.bindings = GameSettings._default_bindings.duplicate(true)
			GameSettings.apply_bindings()
			_refresh()
		else:
			_capture_left = capture_time
			_opened_frame = Engine.get_process_frames() # 決定に使ったキーを、割り当てに使わない
			_refresh()
	elif pressed_back():
		SoundManager.play(back_sound)
		_leave_keys()

func _leave_keys() -> void:
	_in_keys = false
	_show_page()

## キーの入力を待っているときに、押したキーかボタンを割り当てる
func _input(event : InputEvent) -> void:
	if not is_open or _capture_left <= 0.0 or Engine.get_process_frames() == _opened_frame:
		return
	var action : StringName = GameSettings.BINDABLE[_key_row][0]
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		GameSettings.bind_key(action, code)
	elif event is InputEventJoypadButton and event.pressed:
		GameSettings.bind_pad(action, (event as InputEventJoypadButton).button_index)
	else:
		return
	get_viewport().set_input_as_handled()
	_capture_left = 0.0
	# 押したキーが、そのまま決定や戻るにならないよう、次のフレームまで待つ
	_opened_frame = Engine.get_process_frames() + 1
	SoundManager.play(confirm_sound)
	_refresh()

# ---------------------------------------------------------------- 表示

func _refresh() -> void:
	if _confirm_step > 0:
		_refresh_confirm()
		return
	if _in_keys:
		_refresh_keys()
		return
	for i in _active_rows.size():
		var row_id := _active_rows[i]
		_values[i].text = _row_value_text(row_id)
		var selected := i == _row
		var color := Color.WHITE if selected else ink_color
		if row_id == Row.GRAPHIC and GameSettings.mode != GameSettings.Mode.WINDOW and not selected:
			color = dim_color # 全画面のときは効かない
		set_color(_names[i], color)
		set_color(_values[i], color)
	_place_bar(_bar, _names[_row])
	_help.text = ROW_HELP[_current_row_id()]

func _row_value_text(row_id : int) -> String:
	match row_id:
		Row.BGM: return _volume_text(GameSettings.bgm_volume)
		Row.SE: return _volume_text(GameSettings.se_volume)
		Row.GRAPHIC: return "<  %s  >" % GameSettings.resolution_name()
		Row.MODE: return "<  %s  >" % GameSettings.MODE_NAMES[GameSettings.mode]
		Row.VSYNC: return "<  %s  >" % ("ON" if GameSettings.vsync else "OFF")
		Row.SHAKE: return "<  %d%%  >" % GameSettings.shake_percent
		Row.FLASH: return "<  %d%%  >" % GameSettings.flash_percent
		Row.EYE_CARE: return "<  %s  >" % GameSettings.EYE_CARE_NAMES[GameSettings.eye_care]
		Row.HITBOX: return "<  %s  >" % GameSettings.HITBOX_NAMES[GameSettings.hitbox_mode]
		Row.UI_STYLE: return "<  %s  >" % GameSettings.UI_STYLE_NAMES[GameSettings.ui_style]
		Row.COUNTDOWN: return "<  %s  >" % ("ON" if GameSettings.resume_countdown else "OFF")
		Row.SLOW: return "<  %s  >" % ("ON" if GameSettings.slow_mode else "OFF")
		Row.RATE_DOWN: return "<  %s  >" % ("ON" if GameSettings.rate_can_drop else "OFF")
	return ""

func _refresh_keys() -> void:
	var rows := _key_names.size()
	for i in rows:
		var selected := i == _key_row
		var color := Color.WHITE if selected else ink_color
		set_color(_key_names[i], color)
		set_color(_key_values[i], color)
		set_color(_pad_values[i], color)
		if i < GameSettings.BINDABLE.size():
			var action : StringName = GameSettings.BINDABLE[i][0]
			var waiting := selected and _capture_left > 0.0
			_key_values[i].text = ("PRESS..." if fmod(_time, 0.5) < 0.3 else "") if waiting else GameSettings.key_name(action)
			_pad_values[i].text = "" if waiting else GameSettings.pad_name(action)
	_place_bar(_key_bar, _key_names[_key_row])
	if _key_row == rows - 2:
		_help.text = "キーの割り当てを、初期状態に戻します。"
	elif _key_row == rows - 1:
		_help.text = "オプションに戻ります。"
	else:
		_help.text = KEY_HELP % int(capture_time)

func _place_bar(bar : ColorRect, label : Label) -> void:
	bar.position = Vector2(margin + 10.0, label.position.y + 1.0)
	bar.size = Vector2(size.x - (margin + 10.0) * 2.0, label.get_minimum_size().y - 2.0)

func _volume_text(value : int) -> String:
	return "%s %2d" % ["■".repeat(value) + "□".repeat(GameSettings.VOLUME_STEPS - value), value]
