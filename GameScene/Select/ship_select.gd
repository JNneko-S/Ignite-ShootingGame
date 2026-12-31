extends Node
class_name ShipSelect
## 共有の状態をまとめて戻す場所(エディタがクラス名を覚える前でも動くように、ファイルを直接読み込む)
const _RunState := preload("res://Component/Settings/run_state.gd")
const _WebBuild := preload("res://Component/Settings/web_build.gd")
## 出撃機体の選択画面。シーン(GameScene/Select/ship_select.tscn)で使う。
## 閉まったシャッターの上に、電光掲示板・機体のプレビュー・選択の輪・説明の欄が並ぶ。
##
## 流れ:
##   1. 機体を選ぶ: 左右で機体を変え、ショットで決める。掲示板は「SELECT YOUR FIGHTER」が流れる
##   2. 難易度を選ぶ: 掲示板に「< NORMAL >」が出て、左右で難易度を変える。説明の欄は難易度の説明になる。
##      戻るボタンで、機体の選択に戻る
##   3. 出撃: 掲示板に LAUNCH! が点滅して、画面が消え、ステージを読み込んでからシャッターが開く
## 選んだ内容は RunConfig に入り、ステージの GameManager が読む。
##
## 操作: 左右 = UI_Left / UI_Right(と矢印キー) / 決める = UI_Shoot(と Enter) / 戻る = UI_Ignite(と Esc)
## 機体を選んでいるときに戻ると、タイトル画面(Title Scene)へ戻る

## 選べる機体(並べた順に出る)
@export var ships : Array[ShipData] = []
## 出撃するステージのシーン
@export_file("*.tscn") var stage_scene : String = "res://stage1.tscn"
## 機体を選んでいるときに戻るボタンで戻る、タイトル画面のシーン(空なら戻れない)
@export_file("*.tscn") var title_scene : String = "res://title.tscn"

@export_group("掲示板の文字")
@export var title_text : String = "SELECT YOUR FIGHTER"
@export var launch_text : String = "LAUNCH!"

@export_group("難易度(EASY, NORMAL, HARD の順)")
@export var difficulty_names : Array[String] = ["EASY", "NORMAL", "HARD"]
## 説明の欄の、見出しの下に出る短い説明
@export var difficulty_subtitles : Array[String] = ["はじめての人向け", "標準・STG初見でも突破可能", "上級者向け"]
## 説明の欄に出す説明
@export var difficulty_texts : Array[String] = [
	"敵は多いが、どれも脆く、弾もまばらだ。撃てば撃つほど落ちていく。\nただし放っておいた敵は怒り、弾幕の嵐を呼ぶ。赤い印から撃ち落とせ。\n何もSTGを知らないルーキーなら、ここからスタートしよう。",
	"群れで押し寄せる敵を、ショットとイグナイトで焼き払え。\n弾をかすめてゲージを溜め、攻めに使えば道が開ける。\nSTGが初めてでも、遊びながら攻略を掴める標準難易度だ。",
	"グレイズでゲージを溜め、イグナイトで焼き払う。\nゲージは溜まりやすく、焼いた弾は高く売れる。厚い弾幕こそ稼ぎ場だ。\n行き先は地獄、地獄帰りの切符は用意されていない。",
]
## 旧難易度(↑↑↓↓←→←→BA で出る、作り直す前の EASY / NORMAL / HARD)の説明
@export var legacy_subtitle : String = "作り直す前の難易度"
@export var legacy_texts : Array[String] = [
	"イグナイトゲージが通常より多く、グレイズできる範囲も広い。\nまた、いくらかゲージ回復が早くなっているぞ。\n(作り直す前の EASY。機体の選択に戻ると元に戻る)",
	"グレイズでゲージを溜め、イグナイトで焼き払う。\nこのゲームのちょうどいい難易度に設定されている。\n(作り直す前の NORMAL。機体の選択に戻ると元に戻る)",
	"通常より少ないゲージで出撃し、グレイズできる範囲が狭い。\nまた、ゲージの貯めやすさもいくらか難しくなっている。\n(作り直す前の HARD。機体の選択に戻ると元に戻る)",
]
## 旧難易度の掲示板の文字の色
@export var legacy_color : Color = Color(0.78, 0.72, 0.6)
## 掲示板の文字の色
@export var difficulty_colors : Array[Color] = [Color(0.35, 1.0, 0.4), Color(1.0, 0.62, 0.12), Color(1.0, 0.22, 0.15)]
## 最初に選んである難易度(前に選んだことがあれば、そちらを使う)
@export_range(0, 2) var default_difficulty : int = 1

@export_group("高難易度: ANOTHER")
## 難易度で HARD を選んだ状態で、右をこの回数押すと、ANOTHER が選べる(赤黒の画面になる)。0 なら出ない
@export var another_secret_presses : int = 12
@export var another_name : String = "ANOTHER"
@export var another_subtitle : String = "危険度、測定不能。"
@export_multiline var another_text : String = "あなたが取った行動に応じて、敵が際限なく強くなる。\n撃ち続け、拾い、焼くほど危険が増す鬼畜難易度。\nそこは地獄ですら生ぬるい。ここは、人の身で踏み入るべき場所ではない。"

@export_group("音")
## 選ぶものを変えたとき・決めたとき・戻ったとき(シーンに置いた AudioStreamPlayer)
@export var move_sound : AudioStreamPlayer
@export var confirm_sound : AudioStreamPlayer
@export var back_sound : AudioStreamPlayer
## 選択画面の曲(ループする)と、出撃するときに消えていく時間(秒)
@export var music : AudioStreamPlayer
@export var music_fade_time : float = 1.0
## バチンと火花が散ったとき
@export var spark_sound : AudioStreamPlayer
## ANOTHER が出た瞬間に鳴る警告音(火花の音の代わり)。空なら火花の音
@export var another_alarm_sound : AudioStreamPlayer
## ANOTHER を選んでいるあいだに流す曲(ループする)。空なら、ふつうの曲のまま
@export var another_music : AudioStream

enum Step { BOOT, SHIP, DIFFICULTY, LAUNCH }
## 難易度の番号のうち、隠し難易度 ANOTHER(HARD を元に、ハザードランクで強くなる)
const ANOTHER : int = 3
const RED_LINE := Color(1.0, 0.13, 0.1)
const RED_FILL := Color(0.02, 0.0, 0.0, 0.8)

@onready var _shutter : ShutterTransition = $Shutter
@onready var _ui_root : Control = $UI/Root
@onready var _board : LedBoard = $UI/Root/TitleBoard
@onready var _preview : Sprite2D = $UI/Root/PreviewFrame/PreviewPanel/PreviewShip
## プレビューの機体に、子機付きで撃たせる(なければ撃たない)
@onready var _preview_fire : ShipPreviewFire = get_node_or_null("UI/Root/PreviewFrame/PreviewPanel/FireClip/PreviewFire")
@onready var _selector : SelectorRing = $UI/Root/Selector
@onready var _icon : Sprite2D = $UI/Root/Selector/Icon
@onready var _ship_name : Label = $UI/Root/ShipName
@onready var _ship_index : Label = $UI/Root/ShipIndex
@onready var _desc_title : Label = $UI/Root/DescPanel/DescTitle
@onready var _desc_sub : Label = $UI/Root/DescPanel/DescSub
@onready var _desc_text : Label = $UI/Root/DescPanel/DescText
@onready var _hint : Label = $UI/Root/DescPanel/Hint

var _step : Step = Step.BOOT
var _ship_index_value : int = 0
var _difficulty : int = 1
var _board_color : Color
var _time : float = 0.0
var _preview_base : Vector2
var _icon_base : Vector2
## HARD で右を押した回数(ANOTHER を出すため)
var _secret_presses : int = 0
## 旧難易度(作り直す前の EASY / NORMAL / HARD)を選んでいるか。機体の選択に戻ると false に戻る
var _legacy : bool = false
## 隠しコマンド ↑↑↓↓←→←→BA の、どこまで入ったか。と、入れ始めたときの難易度(←→ で動いた分を戻す)
const LEGACY_COMMAND : Array[String] = ["U", "U", "D", "D", "L", "R", "L", "R", "B", "A"]
var _command_step : int = 0
var _command_from : int = 1
## 赤黒にする前の色
var _theme_saved : Dictionary = {}
var _another_backdrop : AnotherBackdrop
## ふつうの選択画面の曲(ANOTHER から戻すとき用)
var _normal_music : AudioStream
## 解禁したばかりで、お披露目の演出のあとに並べる隠し機体
var _reveal_ships : Array[ShipData] = []
## アシストのメニュー(Tab / L スティック押し込みで開く)と、オンのアシストを出す文字
var _assist_menu : AssistMenu
var _ship_guide : ShipGuide
var _escape_down : bool = false
var _assist_label : Label
var _assist_key_down : bool = false
## 機体説明の操作行(ショット・低速・長押し)を本文から分けて見やすく出す
var _desc_spec : Label
var _desc_sep : ColorRect

func _ready() -> void:
	# Web 版は PHOENIX 1機のみ。通常版は隠し機体を解禁するまで並べない
	if _WebBuild.is_web():
		var web_ships : Array[ShipData] = []
		for ship in ships:
			if ship and (ship.resource_path == _WebBuild.PHOENIX_PATH or ship.ship_name == "PHOENIX"):
				web_ships.append(ship)
				break
		if web_ships.is_empty():
			var fallback := load(_WebBuild.PHOENIX_PATH) as ShipData
			if fallback:
				web_ships.append(fallback)
		ships = web_ships
	else:
		var reveal_ids := Achievements.take_ship_reveals()
		var open_ships : Array[ShipData] = []
		for ship in ships:
			if ship and ship.is_available():
				if ship.unlock_id != "" and ship.unlock_id in reveal_ids:
					_reveal_ships.append(ship)
				else:
					open_ships.append(ship)
		ships = open_ships
	_board_color = _board.lit_color
	_preview_base = _preview.position
	_icon_base = _icon.position
	# シャッターの材質は、シャッターのシーンを使うどの画面とも共有なので、この画面だけのものにする
	# (しないと、ANOTHER で赤くした色が、次に選択画面へ戻ったときにも残る)
	for shutter in [$Shutter/ShutterTop, $Shutter/ShutterBottom]:
		shutter.material = shutter.material.duplicate()
	if music:
		_normal_music = music.stream
		_music_base_db = music.volume_db
	_difficulty = default_difficulty
	if RunConfig.has_selection:
		_difficulty = clampi(RunConfig.difficulty, 0, difficulty_names.size() - 1)
		var index := ships.find(RunConfig.ship)
		_ship_index_value = maxi(index, 0)
	if ships.is_empty():
		push_warning("ShipSelect: Ships に機体がありません")
	_build_assist()
	_build_desc_spec()
	_ship_guide = ShipGuide.new()
	$UI.add_child(_ship_guide)
	_build_another_backdrop()
	_show_ship(false)
	_start_music()
	_boot()

## 選択画面の曲を流す。終わったら、ビート一致のループ位置へシームレスに戻す
var _music_base_db : float = -19.0
var _music_loop_start : float = 0.0
var _music_loop_end : float = 0.0

func _start_music() -> void:
	if music == null or music.stream == null:
		return
	if "loop" in music.stream:
		music.stream.loop = true
	if not music.finished.is_connected(music.play):
		music.finished.connect(music.play)
	music.volume_db = _music_base_db + StageBGM.track_volume_offset(music.stream)
	var info := StageBGM.loop_info(music.stream)
	var start_pos := float(info.get("start", 0.0))
	_music_loop_start = float(info.get("loop_start", 0.0))
	_music_loop_end = float(info.get("loop_end", 0.0))
	music.play(start_pos)

## 選択画面の曲を、別の曲に差し替えて頭から流す(ANOTHER に入った・出たとき)
func _switch_music(stream : AudioStream) -> void:
	if music == null or stream == null or music.stream == stream:
		return
	music.stream = stream
	_start_music()

## 曲を消していって止める(出撃するとき)
func _stop_music() -> void:
	if music == null or not music.playing:
		return
	if music.finished.is_connected(music.play):
		music.finished.disconnect(music.play)
	var tween := create_tween()
	tween.tween_property(music, "volume_db", -60.0, music_fade_time)
	tween.tween_callback(music.stop)

## 画面が点く: ちらついてから点き、掲示板の文字が流れ始める
func _boot() -> void:
	_ui_root.modulate.a = 0.0
	await get_tree().create_timer(0.25).timeout
	for alpha in [0.6, 0.1, 0.9, 0.3, 1.0]:
		_ui_root.modulate.a = alpha
		await get_tree().create_timer(0.05).timeout
	_board.set_text(title_text, false)
	if not _reveal_ships.is_empty():
		await _reveal()
	_step = Step.SHIP

func _process(delta : float) -> void:
	_time += delta
	if _music_loop_end > 0.0 and music and music.playing:
		var mpos := music.get_playback_position() + AudioServer.get_time_since_last_mix()
		if mpos >= _music_loop_end:
			music.seek(_music_loop_start + maxf(mpos - _music_loop_end, 0.0))
	# 機体がふわふわ浮く
	_preview.position = _preview_base + Vector2(0.0, sin(_time * 2.0) * 3.0)
	_icon.position = _icon_base + Vector2(0.0, sin(_time * 2.4 + 1.0) * 1.5)
	var assist_key := _assist_key()
	if _ship_guide.is_open():
		match _ship_guide.handle():
			"move":
				SoundManager.play(move_sound)
			"close":
				SoundManager.play(back_sound)
				_close_guide()
		return
	if _assist_menu.is_open():
		match _assist_menu.handle(assist_key):
			"move":
				SoundManager.play(move_sound)
			"toggle":
				SoundManager.play(confirm_sound)
				_update_assist_label()
			"locked", "close":
				SoundManager.play(back_sound)
		return
	if not _WebBuild.is_web() and assist_key and (_step == Step.SHIP or _step == Step.DIFFICULTY) and AssistMenu.can_open():
		SoundManager.play(confirm_sound)
		_assist_menu.open()
		return
	match _step:
		Step.SHIP:
			if _pressed(["UI_Left", "UI_StickLeft", "ui_left"]):
				_change_ship(-1)
			elif _pressed(["UI_Right", "UI_StickRight", "ui_right"]):
				_change_ship(1)
			elif _pressed(["UI_Shoot", "ui_accept"]):
				_to_difficulty()
			elif _pressed(["UI_Ignite"]) and not ships.is_empty():
				SoundManager.play(confirm_sound)
				_ship_guide.open(ships, _ship_index_value) # 機体説明(イグナイトキー)
			elif (_escape_key() or _pressed(["ui_cancel"])) and title_scene != "":
				_to_title()
		Step.DIFFICULTY:
			if not _WebBuild.is_web() and _legacy_command_input():
				return
			if _pressed(["UI_Left", "UI_StickLeft", "ui_left"]):
				_change_difficulty(-1)
			elif _pressed(["UI_Right", "UI_StickRight", "ui_right"]):
				_change_difficulty(1)
			elif _pressed(["UI_Shoot", "ui_accept"]):
				_launch()
			elif _pressed(["UI_Ignite", "ui_cancel"]):
				_to_ship()

## タイトル画面へ戻る: 画面がちらついて消えてから切り替える
func _to_title() -> void:
	_step = Step.LAUNCH
	SoundManager.play(back_sound)
	_stop_music()
	for alpha in [0.5, 0.1, 0.4, 0.0]:
		_ui_root.modulate.a = alpha
		await get_tree().create_timer(0.04).timeout
	SceneSwitcher.change(title_scene)

## 隠しコマンド ↑↑↓↓←→←→BA(旧難易度)。B と A の入力を、ここで使ったら true(戻る・出撃をしない)。
## ←→ は、ふつうに難易度も動かす(入れ終わったら、入れ始めたときの難易度に戻す)
func _legacy_command_input() -> bool:
	# キーボードの B キー(アクションに割り当てられていないので、押した瞬間を自分で見る)
	var b_now := Input.is_physical_key_pressed(KEY_B)
	var b_key := b_now and not _key_b_down
	_key_b_down = b_now
	var token := ""
	if _pressed(["UI_Forward", "UI_StickUp", "ui_up"]):
		token = "U"
	elif _pressed(["UI_Back", "UI_StickDown", "ui_down"]):
		token = "D"
	elif _pressed(["UI_Left", "UI_StickLeft", "ui_left"]):
		token = "L"
	elif _pressed(["UI_Right", "UI_StickRight", "ui_right"]):
		token = "R"
	elif _pressed(["UI_Ignite", "ui_cancel"]) or b_key:
		token = "B"
	elif _pressed(["UI_Shoot", "ui_accept"]):
		token = "A"
	if token == "":
		return false
	if _difficulty == ANOTHER:
		_command_step = 0
		return false
	if token == LEGACY_COMMAND[_command_step]:
		if _command_step == 0:
			_command_from = _difficulty
		_command_step += 1
	else:
		_command_step = 1 if token == "U" else 0
		if _command_step == 1:
			_command_from = _difficulty
	if _command_step >= LEGACY_COMMAND.size():
		_command_step = 0
		_toggle_legacy()
		return true
	# B・A の途中の入力は、戻る・出撃に使わない(コマンドの一部として飲み込む)
	return (token == "B" and _command_step == 9) or (token == "A" and _command_step == 10)

var _key_b_down : bool = false

func _toggle_legacy() -> void:
	_legacy = not _legacy
	_difficulty = clampi(_command_from, 0, difficulty_names.size() - 1)
	_secret_presses = 0
	SoundManager.play(spark_sound if spark_sound else confirm_sound)
	var board_center := _board.position + _board.size * 0.5
	SparkBurst.spawn(_ui_root, board_center, 18, legacy_color if _legacy else Color(1.0, 0.85, 0.5))
	_shake(_ui_root, 3.0)
	_show_difficulty()
	_flash(_board)

# ---------------------------------------------------------------- アシスト

func _build_assist() -> void:
	_assist_menu = AssistMenu.new()
	_assist_menu.closed.connect(_update_assist_label)
	$UI.add_child(_assist_menu)
	# 選択画面の文字と同じ: 明朝の朱に、白い縁
	_assist_label = Label.new()
	var settings := LabelSettings.new()
	settings.font = AssistMenu.FONT
	settings.font_size = 9
	settings.font_color = AssistMenu.ACCENT
	settings.outline_size = 3
	settings.outline_color = Color(1.0, 1.0, 1.0, 0.9)
	_assist_label.label_settings = settings
	_assist_label.position = Vector2(4.0, 2.0)
	_assist_label.size = Vector2(328.0, 12.0)
	_assist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui_root.add_child(_assist_label)
	_update_assist_label()

## 機体の操作行(ショット・イグナイト長押し)を本文から分けて見せる欄を作る
func _build_desc_spec() -> void:
	var panel := _desc_text.get_parent()
	_desc_sep = ColorRect.new()
	_desc_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_sep.color = Color(0.8, 0.14, 0.06, 0.35)
	_desc_sep.size = Vector2(_desc_text.size.x, 1.0)
	_desc_sep.visible = false
	panel.add_child(_desc_sep)
	_desc_spec = Label.new()
	_desc_spec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_spec.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ls := _desc_text.label_settings.duplicate() as LabelSettings
	ls.font_color = Color(0.62, 0.14, 0.08, 1.0)
	_desc_spec.label_settings = ls
	_desc_spec.size = Vector2(_desc_text.size.x, 32.0)
	_desc_spec.visible = false
	panel.add_child(_desc_spec)

func _set_ship_description(raw : String) -> void:
	var lore : PackedStringArray = []
	var specs : PackedStringArray = []
	for line in raw.split("\n"):
		if line.begins_with("ショット:") or line.begins_with("イグナイト"):
			specs.append(line)
		else:
			lore.append(line)
	_desc_text.text = "\n".join(lore)
	if specs.is_empty():
		_clear_desc_spec()
		return
	var spec_lines := specs.size()
	var spec_h := 13.0 * spec_lines + 4.0
	var spec_y := _hint.position.y - spec_h - 3.0
	_desc_sep.position = Vector2(_desc_text.position.x, spec_y - 4.0)
	_desc_sep.visible = true
	_desc_spec.position = Vector2(_desc_text.position.x, spec_y)
	_desc_spec.size = Vector2(_desc_text.size.x, spec_h)
	_desc_spec.text = "\n".join(specs)
	_desc_spec.visible = true

func _clear_desc_spec() -> void:
	if _desc_sep:
		_desc_sep.visible = false
	if _desc_spec:
		_desc_spec.visible = false

## 右上に、オンのアシスト(なければ開き方)を出す。1つも解禁していなければ何も出さない
func _update_assist_label() -> void:
	if _WebBuild.is_web():
		_assist_label.text = ""
		return
	var summary := AssistMenu.summary()
	_assist_label.text = summary if summary != "" else ("TAB / L3: ASSIST" if AssistMenu.can_open() else "")
	_assist_label.label_settings.font_color = AssistMenu.ACCENT if summary != "" else AssistMenu.SUB_INK

## Tab キー・L スティック押し込みを、押した瞬間だけ true
func _assist_key() -> bool:
	var down := Input.is_physical_key_pressed(KEY_TAB)
	for pad in Input.get_connected_joypads():
		down = down or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_STICK)
	var edge := down and not _assist_key_down
	_assist_key_down = down
	return edge

func _usable_assist() -> int:
	return 0 if _WebBuild.is_web() else AssistMenu.usable()

## 説明の欄の操作の案内(アシストの開き方は、右上の文字で出す)
func _assist_hint(text : String) -> String:
	return text

## 機体説明を閉じる: 見ていた機体を、選択の機体にする
func _close_guide() -> void:
	if _ship_guide.ship_index() != _ship_index_value:
		_ship_index_value = _ship_guide.ship_index()
		_show_ship(true, 1)

## Esc キー・パッドの BACK ボタン(タイトルへ戻る)を、押した瞬間だけ true
func _escape_key() -> bool:
	var down := Input.is_physical_key_pressed(KEY_ESCAPE)
	for pad in Input.get_connected_joypads():
		down = down or Input.is_joy_button_pressed(pad, JOY_BUTTON_BACK)
	var edge := down and not _escape_down
	_escape_down = down
	return edge

func _pressed(actions : Array) -> bool:
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false

# ---------------------------------------------------------------- 機体

func _change_ship(direction : int) -> void:
	_selector.pulse(direction)
	SoundManager.play(move_sound)
	if ships.size() <= 1:
		_shake_icon(direction) # 1機しかないときは、少しゆれるだけ
		return
	_ship_index_value = wrapi(_ship_index_value + direction, 0, ships.size())
	_show_ship(true, direction)

func _show_ship(animate : bool, direction : int = 1) -> void:
	_desc_title.text = "FIGHTER"
	_hint.text = _assist_hint("SHOT: OK   IGNITE: GUIDE" if ships.size() <= 1 else "L/R: SELECT   SHOT: OK   IGNITE: GUIDE")
	if ships.is_empty():
		return
	var ship := ships[_ship_index_value]
	for sprite in [_preview, _icon]:
		sprite.texture = ship.texture
		sprite.material = ship.ship_material
		sprite.hframes = maxi(ship.hframes, 1)
		sprite.frame = ship.frame
	_preview.scale = Vector2.ONE * ship.preview_scale
	_icon.scale = Vector2.ONE * ship.icon_scale
	_ship_name.text = ship.ship_name
	_ship_index.text = "%d / %d" % [_ship_index_value + 1, ships.size()]
	_desc_title.text = ship.ship_name
	_desc_sub.text = ship.subtitle
	_set_ship_description(ship.description)
	if _preview_fire and not animate:
		_preview_fire.configure(ship) # 最初に出たときも、その機体の撃ち方にする
	if animate:
		# 新しい機体が、押した向きから滑り込んでくる
		_icon.position.x = _icon_base.x + direction * 30.0
		_icon.modulate.a = 0.0
		var tween := create_tween().set_parallel(true)
		tween.tween_property(_icon, "position:x", _icon_base.x, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_icon, "modulate:a", 1.0, 0.15)
		_flash(_preview)
		if _preview_fire:
			_preview_fire.configure(ship)
			_preview_fire.reset()

func _shake_icon(direction : int) -> void:
	var tween := create_tween()
	tween.tween_property(_icon, "position:x", _icon_base.x + direction * 5.0, 0.05)
	tween.tween_property(_icon, "position:x", _icon_base.x, 0.08)

## 一瞬白く光る(切り替わった感じ)
func _flash(node : CanvasItem) -> void:
	node.modulate = Color(2.5, 2.5, 2.5)
	create_tween().tween_property(node, "modulate", Color.WHITE, 0.2)

# ---------------------------------------------------------------- 難易度

func _to_difficulty() -> void:
	if ships.is_empty():
		return
	_step = Step.DIFFICULTY
	SoundManager.play(confirm_sound)
	_selector.active = false
	_flash(_icon)
	_ship_index.text = "READY"
	_show_difficulty()

func _change_difficulty(direction : int) -> void:
	_selector.pulse(direction)
	if _difficulty == ANOTHER:
		if direction < 0:
			# HARD に戻ると、色も元に戻る
			_secret_presses = 0
			SoundManager.play(move_sound)
			_difficulty = difficulty_names.size() - 1
			_set_red_theme(false)
			_switch_music(_normal_music)
			_show_difficulty()
		else:
			SoundManager.play(back_sound) # これより先はない
		return
	var last := difficulty_names.size() - 1
	if not _WebBuild.is_web() and direction > 0 and _difficulty == last and another_secret_presses > 0 and Achievements.can_choose_another():
		# HARD で右を何回も押すと、隠し難易度 ANOTHER が出てくる
		_secret_presses += 1
		if _secret_presses >= another_secret_presses:
			_unlock_another()
			return
		SoundManager.play(back_sound, 1.0 + 0.05 * _secret_presses)
		return
	if direction < 0:
		_secret_presses = 0
	var next := clampi(_difficulty + direction, 0, last)
	if next == _difficulty:
		SoundManager.play(back_sound) # 端より先はない
		return
	_difficulty = next
	SoundManager.play(move_sound)
	_show_difficulty()

func _show_difficulty() -> void:
	_clear_desc_spec()
	_hint.text = _assist_hint("L/R: SELECT   SHOT: LAUNCH   IGNITE: BACK")
	if _difficulty == ANOTHER:
		_board.set_text("< %s >" % another_name, false)
		_desc_title.text = another_name
		_desc_sub.text = another_subtitle
		_desc_text.text = another_text
		_hint.text = _assist_hint("L: SELECT   SHOT: LAUNCH   IGNITE: BACK")
		return
	var d := clampi(_difficulty, 0, difficulty_names.size() - 1)
	if _legacy:
		# 旧難易度: くすんだ色で「OLD」を付ける
		var base_color := difficulty_colors[d] if d < difficulty_colors.size() else _board_color
		_board.lit_color = base_color.lerp(legacy_color, 0.6)
		_board.set_text("< OLD %s >" % difficulty_names[d])
		_desc_title.text = "OLD " + difficulty_names[d]
		_desc_sub.text = legacy_subtitle
		_desc_text.text = legacy_texts[d] if d < legacy_texts.size() else ""
		return
	_board.lit_color = difficulty_colors[d] if d < difficulty_colors.size() else _board_color
	_board.set_text("< %s >" % difficulty_names[d])
	_desc_title.text = difficulty_names[d]
	_desc_sub.text = difficulty_subtitles[d] if d < difficulty_subtitles.size() else ""
	_desc_text.text = difficulty_texts[d] if d < difficulty_texts.size() else ""

# ---------------------------------------------------------------- 隠し難易度: ANOTHER

## バチンと火花が散って、画面が赤と黒になり、ANOTHER が選べるようになる
func _unlock_another() -> void:
	_difficulty = ANOTHER
	_secret_presses = 0
	SoundManager.play(another_alarm_sound if another_alarm_sound else spark_sound)
	_switch_music(another_music)
	# 白く光る
	var flash := ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1.0, 0.95, 0.9, 0.85)
	flash.size = get_viewport().get_visible_rect().size
	_ui_root.add_child(flash)
	var fade := flash.create_tween()
	fade.tween_property(flash, "color:a", 0.0, 0.3)
	fade.tween_callback(flash.queue_free)
	# 火花: 掲示板と、選択の輪から
	var board_center := _board.position + _board.size * 0.5
	var ring_center := _selector.position + _selector.size * 0.5
	SparkBurst.spawn(_ui_root, board_center, 26, Color(1.0, 0.85, 0.5))
	SparkBurst.spawn(_ui_root, ring_center, 20, Color(1.0, 0.6, 0.3))
	for i in 4:
		SparkBurst.spawn(_ui_root, board_center + Vector2(randf_range(-140, 140), randf_range(-8, 8)), 8, Color(1.0, 0.4, 0.2))
	_glitch()
	_shake(_ui_root, 6.0)
	_set_red_theme(true)
	_show_difficulty()
	# ちらついて消えるのを待ってから、点け直す(ちらつきの長さはランダムなので、時間で待つと、点けたあとに消えることがある)
	await _board.flicker_off(3)
	# (ちらついているあいだに HARD へ戻っていても、そのときの文字を点ける)
	_board.show_now()
	_board._on = true

## 画面全体の色を、赤と黒にする(off で元の色に戻す)
func _set_red_theme(on : bool) -> void:
	if _theme_saved.is_empty():
		_save_theme()
	for panel in _ui_root.find_children("*", "TechPanel", true, false):
		panel.line_color = RED_LINE if on else _theme_saved[panel]["line"]
		panel.fill_color = RED_FILL if on else _theme_saved[panel]["fill"]
		panel.queue_redraw()
	_selector.ring_color = RED_LINE if on else _theme_saved[_selector]["ring"]
	_selector.arrow_color = RED_LINE if on else _theme_saved[_selector]["arrow"]
	_selector.locked_color = RED_LINE if on else _theme_saved[_selector]["locked"]
	_selector.fill_color = RED_FILL if on else _theme_saved[_selector]["fill"]
	_board.lit_color = RED_LINE if on else _board_color
	_board.dim_color = Color(0.16, 0.02, 0.02) if on else _theme_saved[_board]["dim"]
	# 紙の画風: 文字は墨色なので、黒い板の上では明るい赤に描き直す。背景の紙も暗くする
	for label in [_ship_name, _ship_index, _desc_title, _desc_sub, _desc_text, _hint]:
		label.label_settings = _red_label_settings(label) if on else _theme_saved[label]["settings"]
	var paper := get_node_or_null("UI/Root/Paper") as CanvasItem
	var wash := get_node_or_null("UI/Root/Wash") as ColorRect
	if paper:
		paper.modulate = Color(0.3, 0.06, 0.05) if on else Color.WHITE
	if wash:
		wash.color = Color(0.05, 0.0, 0.0, 0.7) if on else _theme_saved[wash]["color"]
	if _another_backdrop:
		_another_backdrop.show_backdrop(on)
	for shutter in [$Shutter/ShutterTop, $Shutter/ShutterBottom]:
		var material := shutter.material as ShaderMaterial
		material.set_shader_parameter("metal_color", Color(0.16, 0.12, 0.12) if on else _theme_saved[shutter]["metal"])
		material.set_shader_parameter("stripe_color", Color(0.85, 0.08, 0.06) if on else _theme_saved[shutter]["stripe"])

## ANOTHER のときだけ出す、禍々しい背景(紙と白い紗の上、板や文字の下)
func _build_another_backdrop() -> void:
	var wash := get_node_or_null("UI/Root/Wash")
	if wash == null:
		return
	_another_backdrop = AnotherBackdrop.new()
	var view := get_viewport().get_visible_rect().size
	var center := _selector.get_global_transform_with_canvas().origin
	if _selector is Control:
		center += (_selector as Control).size * 0.5
	_another_backdrop.focus = Vector2(center.x / maxf(view.x, 1.0), center.y / maxf(view.y, 1.0))
	wash.get_parent().add_child(_another_backdrop)
	wash.get_parent().move_child(_another_backdrop, wash.get_index() + 1)

func _save_theme() -> void:
	for panel in _ui_root.find_children("*", "TechPanel", true, false):
		_theme_saved[panel] = {"line": panel.line_color, "fill": panel.fill_color}
	_theme_saved[_selector] = {"ring": _selector.ring_color, "arrow": _selector.arrow_color,
		"locked": _selector.locked_color, "fill": _selector.fill_color}
	_theme_saved[_board] = {"dim": _board.dim_color}
	for label in [_ship_name, _ship_index, _desc_title, _desc_sub, _desc_text, _hint]:
		_theme_saved[label] = {"settings": label.label_settings}
	var wash := get_node_or_null("UI/Root/Wash") as ColorRect
	if wash:
		_theme_saved[wash] = {"color": wash.color}
	for shutter in [$Shutter/ShutterTop, $Shutter/ShutterBottom]:
		var material := shutter.material as ShaderMaterial
		_theme_saved[shutter] = {"metal": material.get_shader_parameter("metal_color"),
			"stripe": material.get_shader_parameter("stripe_color")}

## ANOTHER のときの文字の設定(元の設定を写して、色だけ明るい赤にする)
func _red_label_settings(label : Label) -> LabelSettings:
	var original : LabelSettings = _theme_saved[label]["settings"]
	if original == null:
		return null
	var settings := original.duplicate() as LabelSettings
	settings.font_color = Color(1.0, 0.82, 0.78) if label == _desc_text else Color(1.0, 0.38, 0.3)
	settings.outline_color = Color(0.0, 0.0, 0.0, 0.9)
	return settings

## 映像が一瞬大きく乱れる
func _glitch() -> void:
	var fx := get_node_or_null("Shutter/FxLayer/ScreenFx") as ColorRect
	if fx == null:
		return
	var material := fx.material as ShaderMaterial
	var tween := create_tween().set_parallel(true)
	tween.tween_method(func(v : float) -> void: material.set_shader_parameter("tear_chance", v), 0.6, 0.04, 0.4)
	tween.tween_method(func(v : float) -> void: material.set_shader_parameter("strength", v), 1.0, 0.4, 0.4)

func _shake(node : Control, power : float) -> void:
	var tween := create_tween()
	for i in 6:
		var p := power * (1.0 - i / 6.0)
		tween.tween_property(node, "position", Vector2(randf_range(-p, p), randf_range(-p, p)), 0.03)
	tween.tween_property(node, "position", Vector2.ZERO, 0.04)

func _to_ship() -> void:
	_step = Step.SHIP
	SoundManager.play(back_sound)
	_selector.active = true
	if _difficulty == ANOTHER:
		_difficulty = difficulty_names.size() - 1 # 機体の選択に戻ったら、ANOTHER は HARD に戻す
		_set_red_theme(false)
		_switch_music(_normal_music)
	_secret_presses = 0
	_legacy = false # 機体の選択に戻ったら、旧難易度は元に戻す
	_command_step = 0
	_board.lit_color = _board_color
	_board.set_text(title_text)
	_show_ship(false)

# ---------------------------------------------------------------- 出撃

func _launch() -> void:
	_step = Step.LAUNCH
	SoundManager.play(confirm_sound)
	_stop_music()
	# 一回のプレイの状態(周回・コンティニュー・ランク・引き継ぎ・クリアタイムなど)を、まっさらにして、難易度と機体を決める
	_RunState.begin_sortie(_difficulty, ships[_ship_index_value] if not ships.is_empty() else null, _legacy and _difficulty != ANOTHER,
		_usable_assist())
	Replay.begin_recording(stage_scene) # ここから、ゲームが終わるまでの入力を記録する
	await _board.set_text(launch_text, false)
	await _board.blink(3, 0.1, 0.16)
	# 画面が、ちらついて消える
	for alpha in [0.2, 0.8, 0.1, 0.5, 0.0]:
		_ui_root.modulate.a = alpha
		await get_tree().create_timer(0.04).timeout
	await get_tree().create_timer(0.04).timeout
	# 本編リソースはタイトル→セレクト間で事前読み込み済み: ロード画面を一切挟まず即ステージへシームレス移行!
	_shutter.change_scene_and_open(stage_scene, false, false)

# ---------------------------------------------------------------- 隠し機体のお披露目

## 隠し機体を解禁したあと、はじめて機体選択を開いたときだけ: 暗くなり、ソナーが何回か鳴って、明るく戻ると、機体の数が増える(1 / 3 → 1 / 4)
func _reveal() -> void:
	var fx := SonarReveal.new()
	fx.size = get_viewport().get_visible_rect().size
	fx.center = _selector.position + _selector.size * 0.5
	if move_sound:
		fx.bus = move_sound.bus
	_ui_root.add_child(fx)
	var volume := music.volume_db if music else 0.0
	if music:
		create_tween().tween_property(music, "volume_db", volume - 14.0, 0.6) # 曲を小さくして、ソナーを聞かせる
	await fx.play(3)
	if music:
		create_tween().tween_property(music, "volume_db", volume, 1.0)
	for ship in _reveal_ships:
		ships.append(ship)
	_reveal_ships.clear()
	_ship_index.text = "%d / %d" % [_ship_index_value + 1, ships.size()]
	SoundManager.play(confirm_sound)
	_ship_index.pivot_offset = _ship_index.size * 0.5
	_ship_index.modulate = Color(0.6, 2.2, 1.0)
	_ship_index.scale = Vector2.ONE * 1.5
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_ship_index, "modulate", Color.WHITE, 0.6)
	tween.tween_property(_ship_index, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.4).timeout
