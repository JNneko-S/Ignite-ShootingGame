extends CanvasLayer
class_name PauseMenu
## ポーズ画面。シーン(GameScene/UI/pause_menu.tscn)を GameManager が出す(Pause Scene)。
##
## Pause Action(Esc)でゲームが止まり、画面が暗く・灰色になって、電光掲示板の PAUSE と、メニューが出る。
##   RESUME     : 続ける(Pause Action でも戻れる)。オプションの COUNTDOWN がオンなら、3・2・1 と数えてから再開する
##                (数えているあいだに Pause Action を押すと、メニューへ戻る)。
##                再開するとき、ショットのボタンは一度離したことにする(決定に使った SHOT / Space で、そのまま撃たない)
##   RETRY      : シャッターが閉まって、ステージを最初からやり直す(2面以降で使うと、ノーコンティニューのクリア・二周目・隠しボスの対象外)
##   SHIP SELECT: シャッターが閉まって、機体選択の画面へ戻る(選んでいた機体・難易度のまま)
## 上下で選び、ショットで決める。
## ゲームオーバーの画面が出ているあいだと、自機がいないときは開かない。
## 裏ボス Union 戦のあいだ(union_mode)は、RESUME と CONTINUE だけになる(どちらも、続ける)。
## プラクティス中は、RESUME(続ける)・RETRY(同じミッションを同じ設定でやり直す)・MISSION LIST(ミッションの一覧へ戻る)になる。

## ポーズの切り替え(Input Map のアクション名。UI_Pause は Esc とゲームパッドの START)。
@export var pause_action : StringName = &"UI_Pause"
## 機体選択の画面のシーン
@export_file("*.tscn") var ship_select_scene : String = "res://GameScene/Select/ship_select.tscn"
## 閉まるシャッター(shutter.tscn)
@export var shutter_scene : PackedScene = preload("res://GameScene/UI/shutter.tscn")
## 選ぶものを変えたとき・決めたとき・開いたとき(シーンに置いた AudioStreamPlayer)
@export var move_sound : AudioStreamPlayer
@export var confirm_sound : AudioStreamPlayer
@export var open_sound : AudioStreamPlayer
## 選んでいる項目の色と、選んでいない項目の色
@export var selected_color : Color = Color(0.85, 0.97, 1.0)
@export var normal_color : Color = Color(0.35, 0.55, 0.65)

@export_group("隠しコマンド(デバッグ)")
## ポーズ中に Shift + F1 + Space を同時に押してから、この秒数のうちにこの文字を打つと、デバッグ機能が使えるようになる
## (ゲーム中に F1 でデバッグパネルが開く)
@export var debug_code : String = "debug"
@export var debug_code_time : float = 2.0

enum Item { RESUME, RETRY, SHIP_SELECT, RETIRE }
## この面の RETRY は、条件の「RETRY」に数えない
const FIRST_STAGE : String = "res://stage1.tscn"
## リタイアの確かめ: 記録を残す・残さない・もどる(コンティニューしたあとは、リタイア・もどる)
const CONFIRM_TEXTS : Array[String] = ["RECORD", "NO RECORD", "BACK"]
const CONFIRM_TEXTS_CONTINUED : Array[String] = ["RETIRE", "BACK"]
const MENU_TEXTS : Array[String] = ["RESUME", "RETRY", "SHIP SELECT", "RETIRE"]
## 裏ボス Union 戦のあいだのメニュー(どちらを選んでも、続ける)
const UNION_TEXTS : Array[String] = ["RESUME", "CONTINUE"]
## プラクティス中のメニュー
const PRACTICE_TEXTS : Array[String] = ["RESUME", "RETRY", "MISSION LIST"]
## タイトルの UNION モード(プラクティスの仕組みで動く)。やめるとタイトルへ
const UNION_MODE_TEXTS : Array[String] = ["RESUME", "RETRY", "TITLE"]
const _PracticeRun := preload("res://Component/Practice/practice_run.gd")
## 裏ボス Union 戦のあいだか(EndingSequence が入れる)。やり直し・機体選択・リタイアはできない
static var union_mode : bool = false

@onready var _root : Control = $Root
@onready var _board : LedBoard = $Root/Board
@onready var _panel : TechPanel = $Root/Panel
@onready var _items : Array[Label] = [$Root/Panel/Resume, $Root/Panel/Retry, $Root/Panel/ShipSelect, $Root/Panel/Retire]
@onready var _cursor : Control = $Root/Panel/Cursor
@onready var _fx : ColorRect = $Root/ScreenFx
@onready var _note : Label = $Root/Note
## リタイアしたあとに出る、タイトル画面
@export_file("*.tscn") var title_scene : String = "res://title.tscn"
## リタイアの確かめをしているところか
var _confirm : bool = false

## 自機(いないときは開かない)。GameManager が入れる
var player : Node
var _open : bool = false
## 隠しコマンド: 文字の入力を待つ残り時間(秒)、今まで打った文字、同時押しが続いているか
var _code_left : float = 0.0
var _typed : String = ""
var _chord_held : bool = false
## メニューで決めたあと(シャッターが閉まるあいだ)は、何も受け付けない
var _busy : bool = false
var _index : int = 0
var _time : float = 0.0
## 3・2・1 と数えているところか(ゲームは止まったまま)。_count_run は、数え直し・取り消しで増える
var _counting : bool = false
var _count_run : int = 0
var _count_label : Label
## 1 つの数字を出す秒数
const COUNT_STEP : float = 0.7
## 再開してから、ショットのボタンを一度離すか押し直すまで、押していないことにする(押しっぱなしのキーリピートでも撃たない)
var _shot_lock : bool = false
const COUNT_FONT : FontFile = preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000 # 自機の処理より先に、ショットのボタンを離したことにする
	visible = false
	_count_label = Label.new()
	_count_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_label.add_theme_font_override("font", COUNT_FONT)
	_count_label.add_theme_font_size_override("font_size", 72)
	_count_label.add_theme_color_override("font_color", selected_color)
	_count_label.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08))
	_count_label.add_theme_constant_override("outline_size", 12)
	_count_label.visible = false
	add_child(_count_label)

func _process(delta : float) -> void:
	# ヒットストップ・処理落ちの途中でポーズすると Engine.time_scale が小さいまま止まるので、実際の時間に直して使う
	delta /= maxf(Engine.time_scale, 0.001)
	_time += delta
	if _busy:
		return
	if not _open:
		if _pressed([pause_action]) and _can_open():
			_open_menu()
		return
	if _counting:
		if _pressed([pause_action]):
			_cancel_countdown()
		return
	# リプレイの再生中は、記録した入力だけでメニューを動かす(実際のキーで隠しコマンドを見ない)
	if not Replay.is_playing():
		_check_debug_chord(delta)
		if _code_left > 0.0 or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_F1):
			return # 隠しコマンドの入力中は、メニューを動かさない(Shift + Space で決定しないように)
	if _confirm and _pressed([pause_action, "UI_Ignite", "ui_cancel"]):
		SoundManager.play(move_sound, 0.7)
		_close_confirm()
	elif _pressed([pause_action]):
		_close_menu()
	elif _pressed(["UI_Forward", "UI_StickUp", "ui_up"]):
		_select(_index - 1)
	elif _pressed(["UI_Back", "UI_StickDown", "ui_down"]):
		_select(_index + 1)
	elif _pressed(["UI_Shoot", "ui_accept"]):
		_decide()
	# 選んでいる項目の印が、ゆっくり左右に動く
	_cursor.position.x = 18.0 + sin(_time * 6.0) * 2.0

# ---------------------------------------------------------------- 隠しコマンド(デバッグの解放)

## Shift + F1 + Space を同時に押した瞬間から、Debug Code Time 秒のあいだ、文字の入力を待つ
func _check_debug_chord(delta : float) -> void:
	var chord := Input.is_key_pressed(KEY_SHIFT) and Input.is_key_pressed(KEY_F1) and Input.is_key_pressed(KEY_SPACE)
	if chord and not _chord_held:
		_code_left = debug_code_time
		_typed = ""
	_chord_held = chord
	if _code_left > 0.0 and not chord:
		_code_left -= delta
		if _code_left <= 0.0:
			_typed = ""

func _physics_process(_delta : float) -> void:
	if _shot_lock:
		Input.action_release(&"UI_Shoot")

func _input(event : InputEvent) -> void:
	# 再開したあと、ショットのボタンを本当に離した・押し直したら、ふつうに戻す(キーリピートは数えない)
	if _shot_lock and InputMap.has_action(&"UI_Shoot") and event.is_action(&"UI_Shoot") and not event.is_echo():
		_shot_lock = false
	if not _open or _code_left <= 0.0:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var letter := OS.get_keycode_string(key.keycode).to_lower()
	if letter.length() != 1:
		return # Shift や F1 などは数えない
	_typed = (_typed + letter).right(debug_code.length())
	get_viewport().set_input_as_handled()
	if _typed == debug_code:
		_code_left = 0.0
		_unlock_debug()

## デバッグ機能を使えるようにした: 掲示板が切り替わって知らせる
func _unlock_debug() -> void:
	DebugTools.unlocked = true
	SoundManager.play(confirm_sound, 1.5)
	var color := _board.lit_color
	_board.lit_color = Color(0.35, 1.0, 0.4)
	_board.set_text("DEBUG ON")
	await get_tree().create_timer(1.4, true, false, true).timeout
	if is_instance_valid(_board):
		_board.lit_color = color
		_board.set_text("PAUSE")

func _pressed(actions : Array) -> bool:
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false

## 開いてよいか(ゲームオーバーなどで、ほかが止めているときは開かない)
func _can_open() -> bool:
	if IntroTutorial.active:
		return false # 出撃のチュートリアル中は、ポーズのボタンでチュートリアルを飛ばす
	return not get_tree().paused and is_instance_valid(player) and player.is_inside_tree()

func _open_menu() -> void:
	if _confirm:
		_close_confirm()
	_open = true
	get_tree().paused = true
	visible = true
	_root.visible = true
	SoundManager.play(open_sound)
	_apply_menu_texts()
	_select(0, false)
	# 画面が乱れてから、暗く・灰色になる
	var material := _fx.material as ShaderMaterial
	material.set_shader_parameter("tear_chance", 0.5)
	var tween := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tween.tween_method(func(v : float) -> void: material.set_shader_parameter("strength", v), 0.0, 1.0, 0.15)
	tween.tween_method(func(v : float) -> void: material.set_shader_parameter("tear_chance", v), 0.5, 0.02, 0.3)
	_panel.scale = Vector2(1.0, 0.0)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_board.run_marquee(90.0)

## 続ける(RESUME・Pause Action)。COUNTDOWN がオンなら、3・2・1 と数えてから
func _close_menu() -> void:
	SoundManager.play(move_sound, 0.7)
	_release_shot()
	if GameSettings.resume_countdown:
		_start_countdown()
	else:
		_resume_now()

func _resume_now() -> void:
	_counting = false
	_count_label.visible = false
	_open = false
	visible = false
	get_tree().paused = false

## 決定に使ったショットのボタン(押したまま)で、再開した瞬間に撃たないように、離すまで押していないことにする。
## 押し直せば、ふつうに撃てる(数えているあいだに押し直しても、再開してから撃てる)
func _release_shot() -> void:
	if InputMap.has_action(&"UI_Shoot") and Input.is_action_pressed(&"UI_Shoot"):
		_shot_lock = true
		Input.action_release(&"UI_Shoot")

## メニューを消して、止まったままの画面の上で、3・2・1 と数える。数え終わったら再開する
func _start_countdown() -> void:
	_counting = true
	_count_run += 1
	var run := _count_run
	_root.visible = false
	_count_label.visible = true
	for n in [3, 2, 1]:
		if run != _count_run:
			return
		_show_count(n)
		await get_tree().create_timer(COUNT_STEP, true, false, true).timeout
	if run != _count_run or not is_instance_valid(self):
		return
	_resume_now()

## 数字が大きく出てから、すっと縮んで、薄くなる
func _show_count(n : int) -> void:
	_count_label.text = str(n)
	_count_label.pivot_offset = _count_label.size * 0.5
	_count_label.scale = Vector2.ONE * 1.6
	_count_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	SoundManager.play(move_sound, 1.0 + 0.15 * (3 - n))
	var tween := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tween.tween_property(_count_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_count_label, "modulate:a", 0.35, COUNT_STEP).set_delay(0.25)

## 数えているあいだに Pause Action: 数えるのをやめて、メニューへ戻る
func _cancel_countdown() -> void:
	_count_run += 1
	_counting = false
	_count_label.visible = false
	_open_menu()

func _select(index : int, with_sound : bool = true) -> void:
	_index = wrapi(index, 0, _visible_count())
	for i in _items.size():
		_items[i].modulate = selected_color if i == _index else normal_color
	_cursor.position.y = _items[_index].position.y + _items[_index].size.y * 0.5 - _cursor.size.y * 0.5
	if with_sound:
		SoundManager.play(move_sound)

func _decide() -> void:
	if _confirm:
		_decide_confirm()
		return
	if union_mode:
		_close_menu() # Union 戦: RESUME も CONTINUE も、続ける
		return
	if _PracticeRun.active:
		match _index:
			0:
				_close_menu()
			1:
				_leave_practice(true)
			2:
				_leave_practice(false)
		return
	match _index:
		Item.RESUME:
			_close_menu()
		Item.RETRY:
			var path := get_tree().current_scene.scene_file_path
			if path == FIRST_STAGE:
				_leave(path, true, _restart_first_stage) # 1面の RETRY は、条件の「RETRY」に数えない
			else:
				StageIntro.skip_next = true # やり直しは、出撃の演出を飛ばす
				RunConfig.retry_used = true # ノーコンティニューのクリア・二周目・隠しボスの対象外になる
				_leave(path, true)
		Item.SHIP_SELECT:
			_leave(ship_select_scene, false)
		Item.RETIRE:
			_open_confirm()

## 1面の RETRY(シャッターが閉じたあと、読み込む直前に呼ぶ)。条件の「RETRY」には数えない。
##   出撃した最初のステージなら、同じ設定で出撃し直したのと同じにする(失敗した回のミス・被弾なども残さない)
##   二周目の1面は、一周目の記録を残すので、何も戻さない
func _restart_first_stage() -> void:
	var fresh := RunConfig.has_selection and (RunConfig.loop == 1 or (RunConfig.assist & RunConfig.ASSIST_LOOP2) != 0)
	if fresh and not Replay.is_playing():
		RunState.begin_sortie(RunConfig.difficulty, RunConfig.ship, RunConfig.legacy_difficulty, RunConfig.assist)
		Replay.begin_recording(FIRST_STAGE) # リプレイは、やり直したところから記録し直す
	else:
		Replay.stop_for_retry() # 途中からのやり直しは再現できないので、記録はそこまで
	StageIntro.skip_next = true # やり直しは、出撃の演出を飛ばす(begin_sortie が戻すので、あとで)

## シャッターが閉まってから、ステージを出る。
## reopen がオンなら、読み込んだ先でシャッターが開く(やり直し)。オフなら、閉まったまま切り替える
## (機体選択の画面は、閉まったシャッターが背景なので、そのままつながる)
func _leave(path : String, reopen : bool, before_change : Callable = Callable()) -> void:
	if path == "":
		return
	_busy = true
	SoundManager.play(confirm_sound)
	# 選んだ項目が点滅して、メニューが消える
	for i in 3:
		_items[_index].modulate = Color.WHITE
		await get_tree().create_timer(0.06, true, false, true).timeout
		_items[_index].modulate = normal_color
		await get_tree().create_timer(0.06, true, false, true).timeout
	_root.visible = false
	var shutter := shutter_scene.instantiate() as ShutterTransition
	add_child(shutter)
	shutter.layout_open()
	await shutter.close()
	await get_tree().create_timer(0.15, true, false, true).timeout
	if before_change.is_valid():
		before_change.call()
	if reopen:
		shutter.change_scene_and_open(path)
	else:
		get_tree().paused = false
		SceneSwitcher.change(path)

## プラクティス: 選んだ項目が点滅してから、やり直す(retry)か、ミッションの一覧へ戻る。
## シャッターの演出は PracticeRun が受け持つ(始めるときと同じ)
func _leave_practice(retry : bool) -> void:
	_busy = true
	SoundManager.play(confirm_sound)
	for i in 3:
		_items[_index].modulate = Color.WHITE
		await get_tree().create_timer(0.06, true, false, true).timeout
		_items[_index].modulate = normal_color
		await get_tree().create_timer(0.06, true, false, true).timeout
	_root.visible = false
	get_tree().paused = false
	if retry:
		_PracticeRun.retry(get_tree())
	else:
		_PracticeRun.finish(get_tree())

# ---------------------------------------------------------------- リタイア

## いま並んでいる項目の数
func _visible_count() -> int:
	var count := 0
	for item in _items:
		if item.visible:
			count += 1
	return count

## リタイアの確かめ: ノーコンティニューなら、記録を残すか選べる。コンティニューしたあとは、記録は残せない
func _open_confirm() -> void:
	_confirm = true
	SoundManager.play(confirm_sound)
	var continued := RunConfig.continues_used > 0
	var texts : Array[String] = CONFIRM_TEXTS_CONTINUED if continued else CONFIRM_TEXTS
	for i in _items.size():
		_items[i].visible = i < texts.size()
		if i < texts.size():
			_items[i].text = texts[i]
	_note.text = "コンティニューしたので、記録は残せません" if continued else "リタイアします。記録を残しますか?"
	_note.visible = true
	_select(0, false)

func _close_confirm() -> void:
	_confirm = false
	for i in _items.size():
		_items[i].visible = true
		_items[i].text = MENU_TEXTS[i]
	_note.visible = false
	_select(Item.RETIRE, false)

func _decide_confirm() -> void:
	var continued := RunConfig.continues_used > 0
	var back_index := 1 if continued else 2
	if _index == back_index:
		SoundManager.play(move_sound, 0.7)
		_close_confirm()
		return
	if not continued and _index == 0:
		ScoreBoard.finish_run(get_tree(), ScoreBoard.FAILED) # 記録を残す
	else:
		ScoreBoard.discard_run() # 記録を残さない
	RunConfig.loop = 1
	_leave(title_scene, false)

## メニューの項目を並べ直す(Union 戦のあいだは、RESUME と CONTINUE だけ)
func _apply_menu_texts() -> void:
	var texts : Array[String] = UNION_TEXTS if union_mode else (PRACTICE_TEXTS if _PracticeRun.active else MENU_TEXTS)
	if not union_mode and _PracticeRun.active and bool(_PracticeRun.mission.get("full", false)):
		texts = UNION_MODE_TEXTS
	for i in _items.size():
		_items[i].visible = i < texts.size()
		if i < texts.size():
			_items[i].text = texts[i]
