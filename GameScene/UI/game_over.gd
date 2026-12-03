extends CanvasLayer
class_name GameOverScreen
const _RunState := preload("res://Component/Settings/run_state.gd")
## ゲームオーバーの画面。シーン(GameScene/UI/game_over.tscn)を GameManager が出す(Game Over Scene)。
## 見た目はタイトル画面に合わせる(白い紙に墨の滲み、回る赤いリング、明朝体の赤いグラデーションの文字)。
##
## 流れ:
##   1. 自機が最後の残機で撃墜される → Appear Delay 秒(爆発を見せる)のあいだ、ゲームはそのまま動く。BGM は消えていく
##   2. 画面が白い紙で覆われていき、四隅に墨が落ちて滲む。タイトルの背景(街の線画)とリングが浮かび上がる
##   3. ゲームが止まり、GAME OVER が大きく現れて、スコアと操作の案内が出る
##   4. ショット(Continue Action)  : 墨が画面を塗りつぶし → ステージを読み直し → 墨が引いて、新しいステージが見える
##      ポーズ(Title Action)       : 墨が画面を塗りつぶし → タイトル画面へ戻る

## 撃墜されてから、画面が覆われ始めるまでの時間(秒)
@export var appear_delay : float = 1.2
## 白い紙で覆われるまでの時間(秒)
@export var wash_time : float = 0.7
## BGM が消えていく時間(秒)
@export var music_fade_time : float = 1.5
## コンティニューするボタン・タイトルへ戻るボタン(Input Map のアクション名)
@export var continue_action : StringName = &"UI_Shoot"
@export var title_action : StringName = &"UI_Pause"
@export_file("*.tscn") var title_scene : String = "res://title.tscn"
## 墨が画面を塗りつぶす時間と、読み直したあとに引いていく時間(秒)
@export var flood_time : float = 0.45
@export var open_time : float = 0.6
## 墨が落ちた音と、文字が出た音(シーンに置いた AudioStreamPlayer)
@export var slam_sound : AudioStreamPlayer
@export var board_sound : AudioStreamPlayer
## 決めたとき(UI の決定音)
@export var confirm_sound : AudioStreamPlayer

const RING_SPEEDS : Array[float] = [-8.0, 13.0]
const DIFFICULTY_NAMES : Array[String] = ["EASY", "NORMAL", "HARD"]

@onready var _root : Control = $Root
@onready var _wash : ColorRect = $Root/Wash
@onready var _paper : TextureRect = $Root/Paper
@onready var _rings : Array[TextureRect] = [$Root/Ring, $Root/Ring2]
@onready var _ink : InkLayer = $Root/Ink
@onready var _title : Label = $Root/TitleLabel
@onready var _line : ColorRect = $Root/Line
@onready var _score_label : Label = $Root/ScoreLabel
@onready var _prompt_label : Label = $Root/PromptLabel
@onready var _title_prompt : Label = $Root/TitlePrompt

var _started : bool = false
var _can_input : bool = false
var _leaving : bool = false
var _prompt_blink : Tween
var _difficulty : int = 1
## 難易度を下げてやり直すか
var _ease_down : bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # ゲームを止めたあとも動く
	visible = false

## ゲームオーバーを始める。score は最後のスコア、difficulty は今の難易度(0 = EASY)
func play(score : int, difficulty : int = 1) -> void:
	if _started:
		return
	_started = true
	# 続けて何回もゲームオーバーになったら、やり直しのときに難易度を1つ下げる
	RunConfig.consecutive_game_overs += 1
	_difficulty = difficulty
	_ease_down = RunConfig.consecutive_game_overs >= RunConfig.EASE_AFTER_GAME_OVERS and difficulty > 0 and not HazardRank.active # ANOTHER は下げない
	if _ease_down:
		_prompt_label.text = "SHOT [SPACE] : CONTINUE ON %s" % DIFFICULTY_NAMES[difficulty - 1]
	_fade_music()
	await _wait(appear_delay)
	_score_label.text = "SCORE %09d" % score
	for item in [_title, _line, _score_label, _prompt_label, _title_prompt]:
		item.modulate.a = 0.0
	_paper.modulate.a = 0.0
	for ring in _rings:
		ring.modulate.a = 0.0
	_wash.color.a = 0.0
	_ink.grow = 0.0
	_ink.flood = 0.0
	visible = true

	# 白い紙で覆われていき、四隅に墨が落ちて滲む
	var wash := create_tween().set_parallel(true)
	wash.tween_property(_wash, "color:a", 0.93, wash_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	wash.tween_property(_ink, "grow", 1.0, wash_time * 1.1).set_delay(wash_time * 0.35)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	wash.tween_property(_paper, "modulate:a", 1.0, wash_time).set_delay(wash_time * 0.5)
	for ring in _rings:
		wash.tween_property(ring, "modulate:a", 1.0, wash_time).set_delay(wash_time * 0.7)
	await _wait(wash_time * 0.4)
	SoundManager.play(slam_sound)
	_shake(4.0)
	await wash.finished

	Replay.note_game_over()
	get_tree().paused = true # ゲームを止める
	_can_input = true # ここからは、文字が出ている途中でも、すぐ選べる
	# GAME OVER が大きく現れて、締まる
	SoundManager.play(board_sound)
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2.ONE * 1.35
	var pop := create_tween().set_parallel(true)
	pop.tween_property(_title, "modulate:a", 1.0, 0.25)
	pop.tween_property(_title, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	# 文字の下の赤い線が、真ん中から伸びる
	var line_width := _line.size.x
	var line_x := _line.position.x
	_line.size.x = 0.0
	_line.position.x = line_x + line_width * 0.5
	pop.tween_property(_line, "modulate:a", 1.0, 0.2).set_delay(0.2)
	pop.tween_property(_line, "size:x", line_width, 0.4).set_delay(0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	pop.tween_property(_line, "position:x", line_x, 0.4).set_delay(0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	pop.tween_property(_score_label, "modulate:a", 1.0, 0.3).set_delay(0.4)
	pop.tween_property(_prompt_label, "modulate:a", 1.0, 0.3).set_delay(0.55)
	pop.tween_property(_title_prompt, "modulate:a", 1.0, 0.3).set_delay(0.65)
	await pop.finished
	if _leaving:
		return
	_prompt_blink = create_tween().set_loops()
	_prompt_blink.tween_property(_prompt_label, "modulate:a", 0.25, 0.6)
	_prompt_blink.tween_property(_prompt_label, "modulate:a", 1.0, 0.6)

func _process(delta : float) -> void:
	if visible:
		for i in _rings.size():
			_rings[i].rotation_degrees += RING_SPEEDS[i % RING_SPEEDS.size()] * delta
	if not _can_input:
		return
	if InputMap.has_action(continue_action) and Input.is_action_just_pressed(continue_action):
		_can_input = false
		_leaving = true
		_continue()
	elif InputMap.has_action(title_action) and Input.is_action_just_pressed(title_action):
		_can_input = false
		_leaving = true
		_to_title()

## 墨が広がって、画面を塗りつぶす
func _flood() -> void:
	if _prompt_blink:
		_prompt_blink.kill()
	SoundManager.play(confirm_sound)
	var fade := create_tween().set_parallel(true)
	for item in [_title, _line, _score_label, _prompt_label, _title_prompt]:
		fade.tween_property(item, "modulate:a", 0.0, flood_time * 0.5)
	var flood := create_tween()
	flood.tween_property(_ink, "flood", 1.0, flood_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await flood.finished

## コンティニュー: 墨で塗りつぶし、ステージを読み直してから、墨が引いて新しいステージが見える
func _continue() -> void:
	await _flood()
	await _wait(0.1)
	# 次のステージは、出撃の演出を飛ばしてすぐ始める。続けて負けたときは、難易度を1つ下げる
	StageIntro.skip_next = true
	# 長いステージの救済: 中ボスなどを越えていたら、そこから始め直す(StageData の Continue Checkpoint Tag)
	var scene := get_tree().current_scene
	if _RunState.checkpoint_scene != "" and scene and scene.scene_file_path == _RunState.checkpoint_scene:
		DebugTools.pending_start_time = _RunState.checkpoint_time
		_RunState.checkpoint_restart = true
	RunConfig.continues_used += 1 # コンティニューした(二周目には入れなくなる)
	HazardRank.on_continue() # ANOTHER: ランクは下限まで戻る(下限はそのまま)
	if _ease_down:
		RunConfig.has_selection = true
		RunConfig.difficulty = _difficulty - 1
		RunConfig.consecutive_game_overs = 0
	# ステージを読み直す。この画面は、読み直しても消えないように、ステージの外(ルート)へ移しておく
	reparent(get_tree().root)
	get_tree().paused = false
	HitStop.reset()
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
	await get_tree().process_frame
	await get_tree().process_frame

	# 紙と墨が、すっと引いていく
	var open := create_tween().set_parallel(true)
	open.tween_property(_root, "modulate:a", 0.0, open_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	open.tween_property(_ink, "flood", 0.6, open_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await open.finished
	queue_free()

## タイトルへ戻る: 墨で塗りつぶしてから、タイトル画面へ
func _to_title() -> void:
	await _flood()
	if RunConfig.continues_used > 0:
		ScoreBoard.discard_run() # コンティニューしたあとは、記録は残さない(ゲームオーバーの時点で、記録するものは記録済み)
	RunConfig.loop = 1
	get_tree().paused = false
	HitStop.reset()
	Engine.time_scale = 1.0
	SceneSwitcher.change(title_scene)

## 墨が落ちた衝撃で、だんだん弱く揺れる
func _shake(strength : float) -> void:
	var tween := create_tween()
	for i in 6:
		var power := strength * (1.0 - i / 6.0)
		tween.tween_property(_root, "position", Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * power, 0.035)
	tween.tween_property(_root, "position", Vector2.ZERO, 0.04)

## ステージの BGM(ステージ直下で鳴っている AudioStreamPlayer)を消していく
func _fade_music() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for node in scene.get_children():
		var music := node as AudioStreamPlayer
		if music and music.playing:
			var tween := create_tween()
			tween.tween_property(music, "volume_db", -60.0, music_fade_time)
			tween.tween_callback(music.stop)

## ゲームを止めていても進むタイマーで待つ
func _wait(seconds : float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds, true).timeout
