extends Node2D
class_name StageIntro
## ステージ開始の登場演出。シーン(GameScene/Intro/stage_intro.tscn)を、ステージのシーンに置いて使う。
## 暗い画面に READY? が出たあと、雲の中、画面の下のワープゲートから母艦が自機をアームでつかんだまま現れ、
## アームを伸ばして自機を切り離し、加速して画面の上へ飛び去る。全部で約5秒(READY? を含めて6秒以内)。
## 演出が終わったら、自機を操作できるようにして、StageRunner を開始する。
##
## 使い方: ステージのシーンに置き、StageRunner の Autostart をオフにする。
## ノードの順番は、背景より後、Player より前にする(雲が背景の上、自機の下に出る)。
##
## 見た目と配置は、シーンの中で変える:
##   Clouds        雲(scrolling_clouds.gdshader)。演出の始めに、画面に合わせて広げる
##   Mist / Wind   霧と風のパーティクル
##   Gate          ワープゲート(warp_gate.tscn)。演出では、画面の下(Gate Bottom Margin)へ動かして使う
##   Mothership    母艦。この位置まで上がって止まる。子の Sprite が見た目、Thruster が噴射、
##                 CableAnchorL / R がアームの付け根
##   GateSparkle / GateStreak   ゲートのきらめきと、母艦が出る瞬間の光の筋
##   CableL / R    アーム(Line2D)
##   DetachSparks / DetachTwinkle   切り離しの火花と、自機のまわりのきらめき
##
## 流れ(秒は目安):
##   0.0  シャッターが開くと、画面は暗いまま。真ん中に電光掲示板の READY? が出て、点滅する(Ready Time 秒)
##   1.0  画面が明るくなる。雲が地面の12倍の速さで流れ、画面の下でワープゲートが開く
##   1.35 パァン! とゲートが弾け、きらめきの中から、自機をアームでつかんだ母艦が現れて上がってくる
##   2.55 アームを下へ伸ばして、自機を定位置まで降ろす
##   3.45 ガチン! と火花を散らして切り離す
##   3.7  母艦が加速して画面の上へ飛び去り、雲が晴れる → 自機を操作できるようになり、ステージが始まる

signal finished

## false なら演出をせず、すぐにステージを始める(テスト用)
@export var play_intro : bool = true
## true なら1面の母艦演出ではなく、横斜め3Dソニックブーム→斜め上→真上トップダウンの疑似3D開幕を再生する(3面等)
@export var pseudo3d_intro : bool = false
## 疑似3D開幕のテーマ（0=蒼穹天空塔, 1=工業都市, 2=紅蓮要塞）
@export var pseudo3d_theme : int = 0
@export var pseudo3d_duration : float = 4.6
## true なら1面開幕の雲抜け直後に、敵迎撃編隊の追い抜き布陣演出（非ブロック）を繋げる
@export var play_vanguard_after : bool = false
## 未設定なら "stage_runner" グループから探す
@export var stage_runner : StageRunner
## 未設定なら "player" グループから探す
@export var player : Player

@export_group("READY?")
## 暗い画面に READY? を出しておく時間(秒)
@export var ready_time : float = 1.0
@export var ready_text : String = "READY?"
@export var ready_color : Color = Color(1.0, 0.75, 0.25)
## 暗い画面が明るくなるまでの時間(秒)
@export var brighten_time : float = 0.35

@export_group("UI が出るとき")
## 演出が終わって UI が出るとき、画面の幅のこの割合だけ横から滑り込む。かかる時間(秒)と、UI ごとのずらし(秒)
@export var ui_slide_distance : float = 0.6
@export var ui_slide_time : float = 0.45
@export var ui_slide_stagger : float = 0.07

@export_group("アーム")
## 艦載ドック上の自機位置（母艦中心からのオフセット。高速飛行中の搭載位置）
@export var dock_offset : Vector2 = Vector2(0.0, 44.0)
## パージ時に自機が後方（下）へ切り離される時間(秒)
@export var purge_drop_time : float = 0.55
var cable_hook : Vector2 = Vector2(6, -8)

@export_group("母艦")
## ゲートから出る瞬間の大きさ(止まったときの大きさに対する割合)。自機も同じ割合で小さく出る
@export var emerge_start_scale : float = 0.24
## 高速巡航しながら上空を抜け去るときの最大スケール（手前上空を通り過ぎる遠近感）
@export var depart_scale : float = 1.24
## ゲートを開く高さ（画面の上端から画面高さに対する割合。上空に空間ゲートを開く）
@export var gate_height_ratio : float = 0.44

@export_group("時間(秒)")
## ゲートが開くまでの時間(前兆の重力歪み・空間亀裂 → 黒蝕展開をじっくり見せる)
@export var gate_open_time : float = 0.88
## 母艦が上空ゲートから高速出現し、パージ体制へ移るまでの巡航時間
@export var emerge_time : float = 0.95
## パージ直前のレール点灯・ロック解除の溜め時間
@export var purge_lead_time : float = 0.32
## 母艦が加速して画面の上へ去る時間
@export var depart_time : float = 1.05
## 雲が薄れて消えるまでの時間(パージ＆急降下と同時に始まる)
@export var clear_time : float = 1.25

@export_group("雲")
## 雲の流れる速さ: 地面の流れる速さ(px/秒)の何倍か。演出の最後に clear_speed(画面の高さ / 秒)まで遅くなる
@export var ground_scroll_speed : float = 60.0
@export var cloud_speed_scale : float = 12.0
@export var clear_speed : float = 0.4
## 演出の始めの雲の量(0〜1)
@export var cloud_coverage : float = 0.55

@export_group("雲抜け・急降下ズーム")
## オンなら、雲を抜ける瞬間にカメラをズームイン→ワイド引き＋スピード線＋アフターバーナーで高度降下を演出する
@export var dive_zoom_enabled : bool = true
## 雲層へ突入するときのズーム倍率(基準ズーム比)
@export var dive_zoom_in : float = 1.16
## 雲を抜けて戦場全体を見渡す瞬間のワイド引き倍率(基準ズーム比)
@export var dive_zoom_out : float = 0.93
## 急降下中に自機が少し小さく見える倍率(高度が下がる感覚)
@export var dive_player_scale : float = 0.90
## 雲を抜ける瞬間の画面フラッシュの強さ
@export var cloud_break_flash : float = 0.34
## 急降下中の微振動の強さ(px)
@export var dive_shake_strength : float = 3.0

@onready var _clouds : ColorRect = $Clouds
@onready var _mist : GPUParticles2D = $Mist
@onready var _wind : GPUParticles2D = $Wind
@onready var _gate : WarpGate = $Gate
@onready var _mothership : Node2D = $Mothership
@onready var _ship_sprite : Sprite2D = $Mothership/Sprite
@onready var _anchors : Array[Node2D] = [$Mothership/CableAnchorL, $Mothership/CableAnchorR]
@onready var _cables : Array[Line2D] = [$CableL, $CableR]
@onready var _gate_sparkle : GPUParticles2D = $GateSparkle
@onready var _gate_streak : GPUParticles2D = $GateStreak
@onready var _detach_sparks : GPUParticles2D = $DetachSparks
@onready var _detach_twinkle : GPUParticles2D = $DetachTwinkle

const SPARKLE_SOUND : AudioStream = preload("res://Assets/Sounds/Score/AS_897229_ポチン（報酬獲得・クーポン・エントリー）.mp3")
const _ImpactFrame := preload("res://Component/Effect/impact_frame.gd")
const _Pseudo3DDirector := preload("res://Component/Stage/pseudo3d_director.gd")
const BEEP_SOUND : AudioStream = preload("res://Assets/Sounds/Rockon/AS_119891_コックピットなどの細かい電子音_10.mp3")
## ゲートから母艦が現れる(テレポート)音と、自機を切り離す音
const TELEPORT_SOUND : AudioStream = preload("res://Assets/Sounds/Start/AS_75293_敵ユニット出現.mp3")
const DETACH_SOUND : AudioStream = preload("res://Assets/Sounds/Start/AS_1432437_ワイヤー打ち出し＿バンヂリヂリヂリ.mp3")

var _thrusters : Array[GPUParticles2D] = []
var _cloud_material : ShaderMaterial
## アームの、自機側の端がどこまで伸びているか(1 = 自機まで、0 = 母艦の付け根まで巻き上げた)
var _cable_reach : float = 1.0
var _scroll : float = 0.0
var _speed : float = 0.0
## 演出を飛ばしたか、終わったか。飛ばしたあとに、待っていた続きが動かないようにする
var _done : bool = false
## 演出で使っている Tween(飛ばすときに止める)
var _tweens : Array[Tween] = []
var _spawn : Vector2
var _playing_time : float = 0.0
## 母艦がアームで自機をつかんでいる(自機が母艦に付いて動く)。アームの長さ(付け根から自機まで、px)
var _holding : bool = false
var _arm_length : float = 0.0
## 暗い画面と READY? と、白い光(画面の手前に出す)
var _overlay : CanvasLayer
var _dark : ColorRect
var _flash : ColorRect
var _board : LedBoard
## 演出のあいだ隠している UI(ゲージ・スコア・残機など)。演出が終わったら出す
var _hidden_ui : Array[CanvasLayer] = []
## 雲抜け・急降下ズームで触るカメラの元の状態と、一時エフェクト
var _camera : Camera2D
var _base_zoom : Vector2 = Vector2.ONE
var _has_base_zoom : bool = false
var _streaks : DashStreaks
var _dive_flame : EmergeFlame
## 艦載ドックの電磁クランプ＋カタパルトレール演出（コード描画・近未来幾何学UI）
var _dock_fx : _DockLaunchFX
var _dock_locked : bool = false
var _purge_flash_t : float = -1.0
var _pseudo3d_dir : Node = null
var _played_full_intro : bool = false

## 次のステージ開始で、演出を飛ばす(ゲームオーバーからのやり直しで使う)
static var skip_next : bool = false
## true のあいだ、背景(BackgroundScroller)を流さない。操作チュートリアル(長さがプレイヤーしだい)のあいだに
## 背景だけ先へ進んで、タイムライン(演出のあとに始まる)とずれないようにする
static var hold_scroll : bool = false
## 演出を飛ばすボタン(Input Map のアクション名)
const SKIP_ACTION : StringName = &"UI_Shoot"

func _ready() -> void:
	_cloud_material = _clouds.material as ShaderMaterial
	for child in _mothership.get_children():
		if child is GPUParticles2D:
			_thrusters.append(child)
	# 全ノードの準備(Player・StageRunner の _ready)が終わってから始める
	_begin.call_deferred()

func _begin() -> void:
	if stage_runner == null:
		stage_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if StageCarry.arriving:
		# 2・3面の疑似3D開幕を持つステージは、StageTransition が引き継ぎ適用後に _play() を呼ぶため子ノードを消さずに待機する
		if play_intro and pseudo3d_intro and player != null:
			return
		# 前のステージから霧を抜けて入ってくる。演出の雲や母艦は出さず、StageTransition が終わってから _finish() を呼ぶ
		for child in get_children():
			child.queue_free()
		_cloud_material = null
		set_process(false)
		return
	if skip_next:
		skip_next = false # ゲームオーバーからのやり直しでは、出撃の演出を飛ばす
		_finish()
		return
	if DebugTools.skip_intro_once:
		DebugTools.skip_intro_once = false # デバッグパネルのジャンプでは、出撃の演出を飛ばす
		_finish()
		return
	if not play_intro or player == null:
		_finish()
		return
	_play()

func _process(delta : float) -> void:
	var intro_active := (_cloud_material != null) or is_instance_valid(_pseudo3d_dir)
	if not _done and intro_active and player and not player.is_physics_processing():
		_playing_time += delta
		# 演出の途中でショットを押すと、飛ばしてすぐ始める(押しっぱなしの誤爆を避けて、少し待ってから受け付ける)。はじめての出撃は飛ばせない(チュートリアルまで飛んでしまうので)
		var can_skip := true if pseudo3d_intro else (not IntroTutorial.should_run())
		if _playing_time > 0.25 and can_skip and InputMap.has_action(SKIP_ACTION) and Input.is_action_just_pressed(SKIP_ACTION):
			_skip()
			return
	if _cloud_material:
		_scroll += _speed * delta
		_cloud_material.set_shader_parameter("scroll", _scroll)
	if _holding and player:
		player.global_position = _mothership.global_position + dock_offset * _mothership.scale
		player.scale = _mothership.scale
	if is_instance_valid(_dock_fx):
		_dock_fx.queue_redraw()

func _play() -> void:
	if pseudo3d_intro:
		_play_pseudo3d()
		return
	_played_full_intro = true
	_camera = get_viewport().get_camera_2d()
	if _camera:
		_base_zoom = _camera.zoom
		_has_base_zoom = true
	var area := CameraView.visible_rect(self)
	_fit_clouds(area)
	var gate_at := Vector2(area.get_center().x, area.position.y + area.size.y * gate_height_ratio)
	var cruise_pos := Vector2(area.get_center().x, area.position.y + area.size.y * 0.30)
	_gate.global_position = gate_at
	_gate.scale = Vector2(1.38, 1.38)
	_gate_sparkle.global_position = gate_at
	_gate_streak.global_position = gate_at

	# ケーブルは使わず、近未来の電磁ドック＋ローンチレール描画を母艦へ付ける
	for cable in _cables:
		cable.visible = false
	_dock_fx = _DockLaunchFX.new()
	_dock_fx.owner_intro = self
	_dock_fx.z_index = 4
	_mothership.add_child(_dock_fx)

	# 母艦と自機は、ゲートが開くまで出さない。自機は演出のあいだ動かさない(撃たない)
	_mothership.visible = false
	_mothership.global_position = gate_at + Vector2(0.0, 26.0)
	_mothership.scale = Vector2.ONE * emerge_start_scale
	_mothership.modulate = Color(2.4, 2.8, 3.2) # 空間転移直後の青白い光学発光
	_spawn = player.global_position
	player.set_physics_process(false)
	player.visible = false
	_speed = 0.0

	_hide_ui()
	# 1. 暗い画面に READY?（テンポよく締める）
	_make_overlay()
	_board.visible = true
	_play_sound(BEEP_SOUND, 1.3, -6.0)
	_board.pivot_offset = _board.size * 0.5
	_board.scale = Vector2(1.0, 0.0)
	_tween().tween_property(_board, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var r_dur := minf(ready_time, 0.85)
	await _wait(maxf(r_dur - 0.28, 0.0))
	if _done:
		return
	_board.blink(2, 0.06, 0.09)
	await _wait(minf(0.28, r_dur))
	if _done:
		return

	# 2. 画面が明るくなり、高高度の雲海が猛スピードで流れる中、上空に重力歪み前兆 → 空間亀裂 → 黒蝕ゲートが展開!
	_speed = ground_scroll_speed * (cloud_speed_scale * 1.25) / maxf(area.size.y, 1.0)
	var light := _tween().set_parallel(true)
	light.tween_property(_dark, "color:a", 0.0, brighten_time)
	light.tween_property(_board, "modulate:a", 0.0, brighten_time * 0.6)
	_gate.scale = Vector2(1.65, 1.65)
	_gate_sparkle.emitting = false # 安っぽい水色キラキラはオフにし、黒蝕の厳粛さを際立たせる
	await _gate.open_gate(gate_open_time).finished
	if _done:
		return

	# 3. 黒蝕の中から母艦が「漆黒シルエット → 実体」へ浮かび上がりながら高速出現!
	_gate.flash()
	_flash_screen(0.28, 0.24)
	_play_sound(TELEPORT_SOUND, 0.92, -2.0)
	_mothership.visible = true
	for thruster in _thrusters:
		thruster.emitting = true
		thruster.speed_scale = 1.5
	_holding = true
	_dock_locked = true
	player.visible = true
	_mothership.modulate = Color(0.05, 0.05, 0.07) # 黒蝕の虚無から漆黒の影として現れ、実体化する!
	player.modulate = Color(0.08, 0.08, 0.10)
	player.scale = Vector2.ONE * emerge_start_scale
	player.global_position = _mothership.global_position + dock_offset * _mothership.scale

	var emerge := _tween().set_parallel(true)
	emerge.tween_property(_mothership, "scale", Vector2.ONE, emerge_time) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	emerge.tween_property(_mothership, "global_position", cruise_pos, emerge_time) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	emerge.tween_property(_mothership, "modulate", Color.WHITE, emerge_time * 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	emerge.tween_property(player, "modulate", Color.WHITE, emerge_time * 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _wait(emerge_time * 0.58)
	if _done:
		return
	_gate.close_gate(0.48)
	if emerge.is_valid() and emerge.is_running():
		await emerge.finished
	if _done:
		return

	# 4. 高速飛行を止めずに巡航継続 ＋ カタパルトレール点灯（パージ予告）
	var pre_cruise := _tween()
	pre_cruise.tween_property(_mothership, "global_position:y", cruise_pos.y - 38.0, purge_lead_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_play_sound(BEEP_SOUND, 1.65, -8.0)
	await pre_cruise.finished
	if _done:
		return

	# 5. 高速飛行中マグネットパージ! 瞬間の白黒インパクトフレーム → 母艦離脱＆自機急降下!
	_holding = false
	_dock_locked = false
	_purge_flash_t = 0.0
	var purge_at := player.global_position
	_detach_sparks.global_position = purge_at
	_detach_sparks.restart()
	_play_sound(DETACH_SOUND, 1.1, -3.5)
	_ImpactFrame.play(get_tree(), purge_at, _ImpactFrame.Style.PURGE)
	SpriteShake.shake(_mothership, 5.5)

	var tutorial_first := IntroTutorial.should_run() and player != null
	var ship_tex_h : float = float(_ship_sprite.texture.get_height()) if (_ship_sprite and _ship_sprite.texture) else 256.0
	var half_height := ship_tex_h * _ship_sprite.scale.y * depart_scale * 0.5

	# 自機が艦載レールから後方へパージ→滑らかに定位置へ降下
	var p_drop := _tween().set_parallel(true)
	p_drop.tween_property(player, "global_position", Vector2(area.get_center().x, _spawn.y), purge_drop_time) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	p_drop.tween_property(player, "scale", Vector2.ONE, purge_drop_time * 0.7) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 同時に母艦はアフターバーナー全開で上空（手前拡大）へ飛び去り、雲抜け急降下ズームへ直結!
	var depart := _tween().set_parallel(true)
	depart.tween_property(_mothership, "global_position:y", area.position.y - half_height - 90.0, depart_time) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	depart.tween_property(_mothership, "scale", Vector2.ONE * depart_scale, depart_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	depart.tween_method(func(v : float) -> void: _purge_flash_t = v, 0.0, 1.0, 0.45)
	if not tutorial_first:
		_clear_clouds(depart)
	for thruster in _thrusters:
		thruster.speed_scale = 2.4
	await depart.finished
	if _done:
		return
	if tutorial_first:
		hold_scroll = true
		_show_ui()
		player.set_physics_process(true)
		var tutorial := IntroTutorial.new()
		tutorial.player = player
		get_tree().current_scene.add_child(tutorial)
		await tutorial.run()
		if _done:
			return
		var clear := _tween().set_parallel(true)
		_clear_clouds(clear)
		await clear.finished
		if _done:
			return

	# 6. 操作を返して、ステージを始める（直後に墨韻・光陰の章タイトルが開幕）
	_finish()

## 雲と風を薄れさせ、流れを遅くする(雲が晴れる)。tween は並列のもの
## オンなら「雲層へ急降下ズームイン → フラッシュと共に雲海ブチ抜き＆ワイド引き → 戦場高度へ安定」を同期させる
func _clear_clouds(tween : Tween) -> void:
	if not dive_zoom_enabled:
		tween.tween_property(self, "_speed", clear_speed, clear_time)
		tween.tween_method(_set_cloud_param.bind("coverage"), cloud_coverage, 0.0, clear_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_method(_set_cloud_param.bind("sky_alpha"), 1.0, 0.0, clear_time * 0.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(_wind, "modulate:a", 0.0, clear_time * 0.8)
		tween.tween_property(_mist, "modulate:a", 0.0, clear_time * 0.6)
		return

	var dive_in_t := clear_time * 0.28 # 雲層へ突入(0.0 → ~0.36s)
	var break_t := clear_time * 0.34   # 雲海ブチ抜き＆ワイド引き(~0.36 → ~0.81s)
	var settle_t := clear_time * 0.38  # 戦場高度へ安定(~0.81 → 1.30s)

	# 1) スピード線(DashStreaks)を急降下に合わせて一気に走らせる
	_streaks = DashStreaks.new()
	_streaks.count = 54
	_streaks.max_speed = 4.5
	_streaks.max_length = 0.28
	_streaks.color = Color(0.88, 0.96, 1.0)
	add_child(_streaks)
	var streak_tw := _tween()
	streak_tw.tween_property(_streaks, "amount", 1.0, dive_in_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	streak_tw.tween_property(_streaks, "amount", 0.72, break_t).set_trans(Tween.TRANS_SINE)
	streak_tw.tween_property(_streaks, "amount", 0.0, settle_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# 2) 自機に一時的な双発アフターバーナー＋ピッチ降下スケール変化を付ける
	if player and is_instance_valid(player):
		_dive_flame = EmergeFlame.new()
		_dive_flame.rotation = PI
		_dive_flame.root_offset = 10.0
		_dive_flame.length = 52.0
		_dive_flame.width = 7.5
		_dive_flame.spacing = 10.0
		_dive_flame.color = Color(1.0, 0.52, 0.16)
		player.add_child(_dive_flame)
		var flame_tw := _tween()
		flame_tw.tween_property(_dive_flame, "amount", 1.0, dive_in_t * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flame_tw.tween_property(_dive_flame, "amount", 0.85, break_t)
		flame_tw.tween_property(_dive_flame, "amount", 0.0, settle_t * 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

		var p_tw := _tween()
		p_tw.tween_property(player, "scale", Vector2.ONE * dive_player_scale, dive_in_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		p_tw.tween_property(player, "scale", Vector2.ONE * 1.04, break_t * 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		p_tw.tween_property(player, "scale", Vector2.ONE, settle_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# 3) カメラ: 雲突入ズームイン → ブチ抜きワイド引き → 基準ズームへ安定 ＋ 突入時の微振動
	if _camera and is_instance_valid(_camera) and _has_base_zoom:
		var cam_tw := _tween()
		cam_tw.tween_property(_camera, "zoom", _base_zoom * dive_zoom_in, dive_in_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		cam_tw.tween_callback(func() -> void:
			if not _done:
				_flash_screen(cloud_break_flash, 0.34))
		cam_tw.tween_property(_camera, "zoom", _base_zoom * dive_zoom_out, break_t).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		cam_tw.tween_property(_camera, "zoom", _base_zoom, settle_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		var shake_amp := dive_shake_strength * GameSettings.shake_scale()
		if shake_amp > 0.0:
			var shake_tw := _tween()
			shake_tw.tween_method(func(k : float) -> void:
				if is_instance_valid(_camera):
					_camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_amp * k,
				1.0, 0.0, dive_in_t + break_t * 0.65)
			shake_tw.tween_callback(func() -> void:
				if is_instance_valid(_camera):
					_camera.offset = Vector2.ZERO)

	# 4) 雲: 突入時に一瞬さらに加速してから、ブチ抜きタイミングで一気に晴れる!
	var surge_speed := _speed * 1.55
	var speed_tw := _tween()
	speed_tw.tween_property(self, "_speed", surge_speed, dive_in_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	speed_tw.tween_property(self, "_speed", clear_speed, break_t + settle_t).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	var cloud_tw := _tween()
	cloud_tw.tween_interval(dive_in_t * 0.7)
	cloud_tw.tween_method(_set_cloud_param.bind("coverage"), cloud_coverage, 0.0, break_t + settle_t * 0.7) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	var sky_tw := _tween()
	sky_tw.tween_interval(dive_in_t * 0.75)
	sky_tw.tween_method(_set_cloud_param.bind("sky_alpha"), 1.0, 0.0, break_t * 0.85) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tween.tween_property(_wind, "modulate:a", 0.0, clear_time * 0.85)
	tween.tween_property(_mist, "modulate:a", 0.0, clear_time * 0.65)
	# 雲抜けズームの settle 完了まで depart / clear の await を確実に待たせる
	tween.tween_interval(clear_time)

## 暗い画面・READY? の電光掲示板・白い光を、画面の手前に作る
func _make_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 70 # ゲームの UI より手前、ポーズ(80)より奥
	add_child(_overlay)
	var view := get_viewport().get_visible_rect().size
	_dark = ColorRect.new()
	_dark.color = Color(0.0, 0.0, 0.0, 1.0)
	_dark.size = view
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_dark)
	_board = LedBoard.new()
	_board.text = ready_text
	_board.lit_color = ready_color
	_board.dim_color = Color(ready_color.r * 0.12, ready_color.g * 0.12, ready_color.b * 0.12)
	_board.fixed_pitch = 5.0
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_board)
	var width := view.x - 60.0
	_board.size = Vector2(width, _board.height_for(width))
	_board.position = (view - _board.size) * 0.5
	_board.set_text(ready_text, false) # 文字を点の列にして、真ん中に出す
	_board.visible = false
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash.size = view
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_flash)

## 演出のあいだ、ゲームの UI(ゲージ・スコア・残機・ボスのゲージなど)を隠す。
## ステージの中の CanvasLayer のうち、演出の暗幕(70)より奥のものが対象(ポーズ・ゲームオーバーは対象外)
func _hide_ui() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for node in scene.find_children("*", "CanvasLayer", true, false):
		var layer := node as CanvasLayer
		if layer.visible and layer.layer < 70 and not is_ancestor_of(layer):
			layer.visible = false
			_hidden_ui.append(layer)

## 隠していた UI を出す。画面の左にある UI は左から、右にある UI は右から、少し行き過ぎて戻るように滑り込む
func _show_ui() -> void:
	var width := get_viewport().get_visible_rect().size.x
	var order := 0
	for layer in _hidden_ui:
		if not is_instance_valid(layer):
			continue
		layer.visible = true
		var side := _ui_side(layer, width)
		if side == 0.0:
			continue # 自機に付いて動く表示など、場所の決まっていないものは、そのまま出す
		var home := layer.offset
		layer.offset = home + Vector2(side * width * ui_slide_distance, 0.0)
		var slide := layer.create_tween()
		slide.tween_interval(order * ui_slide_stagger)
		slide.tween_property(layer, "offset", home, ui_slide_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		order += 1
	_hidden_ui.clear()

## UI が画面の左右どちらにあるか(-1 = 左、1 = 右、0 = 決まらない)。中の表示(子を持たない Control)の真ん中で決める
func _ui_side(layer : CanvasLayer, width : float) -> float:
	if layer is IgniteHint:
		return 0.0
	var total := 0.0
	var count := 0
	for node in layer.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size.x >= width * 0.9:
			continue
		if control.find_children("*", "Control", false, false).size() > 0:
			continue
		total += control.get_global_rect().get_center().x
		count += 1
	if count == 0:
		return 0.0
	return -1.0 if total / count < width * 0.5 else 1.0

## 画面全体を一瞬白く光らせる
func _flash_screen(strength : float, time : float) -> void:
	if _flash == null:
		return
	_flash.color.a = strength
	_tween().tween_property(_flash, "color:a", 0.0, time).set_ease(Tween.EASE_OUT)

func _play_sound(stream : AudioStream, pitch : float = 1.0, volume_db : float = 0.0) -> void:
	if _done or not is_inside_tree():
		return
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.pitch_scale = pitch
	sound.volume_db = volume_db
	add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)

func _wait(seconds : float) -> void:
	await get_tree().create_timer(seconds, false).timeout

## 雲を、カメラに映る範囲いっぱいに広げる(ズームアウトしても端が見えないよう余白を持たせる)
func _fit_clouds(area : Rect2) -> void:
	var padded := area.grow(140.0)
	_clouds.global_position = padded.position
	_clouds.size = padded.size
	_cloud_material.set_shader_parameter("coverage", cloud_coverage)
	_cloud_material.set_shader_parameter("sky_alpha", 1.0)
	_cloud_material.set_shader_parameter("aspect", padded.size.x / padded.size.y)
	_cloud_material.set_shader_parameter("rect_size", padded.size)

## 切り離し: ガチン! と付け根で火花が散り、アームが母艦へ巻き上がって消える。自機は反動で少し沈む
func _detach(spawn : Vector2) -> void:
	_detach_sparks.global_position = player.global_position + Vector2(0.0, cable_hook.y)
	_detach_sparks.restart()
	_play_sound(DETACH_SOUND, 1.0, -4.0)
	_flash_screen(0.25, 0.15)
	SpriteShake.shake(_mothership, 5.0)
	# 切り離された自機のまわりで、星がまたたく
	_detach_twinkle.global_position = spawn
	_detach_twinkle.emitting = true
	get_tree().create_timer(0.8, false).timeout.connect(func() -> void:
		if is_instance_valid(_detach_twinkle):
			_detach_twinkle.emitting = false)

	var retract := _tween().set_parallel(true)
	retract.tween_property(self, "_cable_reach", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for cable in _cables:
		retract.tween_property(cable, "modulate:a", 0.0, 0.3)
	var bob := _tween()
	bob.tween_property(player, "global_position", spawn + Vector2(0.0, 8.0), 0.1).set_ease(Tween.EASE_OUT)
	bob.tween_property(player, "global_position", spawn, 0.22).set_trans(Tween.TRANS_SINE)

func _set_cloud_param(value : float, param : String) -> void:
	_cloud_material.set_shader_parameter(param, value)

## 2本のアームの付け根の真ん中
func _anchor_center() -> Vector2:
	return (_anchors[0].global_position + _anchors[1].global_position) * 0.5

func _update_cables() -> void:
	if not _cables[0].visible or player == null:
		return
	for i in _cables.size():
		var side := -1.0 if i == 0 else 1.0
		var top := _anchors[i].global_position
		var hook := player.global_position + Vector2(cable_hook.x * side, cable_hook.y) * player.scale.x
		_cables[i].points = PackedVector2Array([top, top.lerp(hook, _cable_reach)])

## 演出で使う Tween を作る(飛ばすときに止められるように覚えておく)
func _tween() -> Tween:
	var tween := create_tween()
	_tweens.append(tween)
	return tween

## ショットで演出を飛ばす: 自機を定位置に置いてすぐ始め、雲や母艦はさっと消す
func _skip() -> void:
	for tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	_holding = false
	_played_full_intro = false
	if is_instance_valid(_pseudo3d_dir):
		_pseudo3d_dir.stop_all()
		_pseudo3d_dir.queue_free()
		_pseudo3d_dir = null
	if player:
		player.global_position = _spawn
	_finish(0.25)

## 疑似3D開幕（3面『玄丸』等）：実3Dドット背景＋実自機スプライト斜めソニックブーム→真上着地
func _play_pseudo3d() -> void:
	_clouds.visible = false
	_mist.visible = false
	_wind.visible = false
	_gate.visible = false
	_mothership.visible = false
	for cable in _cables:
		cable.visible = false
	_cloud_material = null
	_spawn = player.global_position
	_hide_ui()
	_pseudo3d_dir = _Pseudo3DDirector.new()
	add_child(_pseudo3d_dir)
	if pseudo3d_theme == 1:
		# 2面開幕：左側斜めカメラで雲の中から降下 → 疑似3D架線門・電線・線路＆都市の影 → 少しずつトップダウンへ!
		_pseudo3d_dir.play_stage2_rail_descent(player, pseudo3d_duration)
	elif pseudo3d_theme == 2:
		# 4面開幕（案A）：静寂の縦穴ダイブ → 底部ハッチ開放＆紅蓮再点火で外殻デッキへ着地!
		_pseudo3d_dir.play_stage4_shaft_dive(player, pseudo3d_duration)
	else:
		_pseudo3d_dir.play_side_to_topdown(player, pseudo3d_theme, pseudo3d_duration)
	await _pseudo3d_dir.finished
	if _done:
		return
	_pseudo3d_dir = null
	_finish()

## 雲抜けズームで動かしたカメラと一時エフェクトを必ず元の状態へ戻す
func _restore_dive_fx() -> void:
	if _camera and is_instance_valid(_camera) and _has_base_zoom:
		_camera.zoom = _base_zoom
		_camera.offset = Vector2.ZERO
	if is_instance_valid(_dive_flame):
		_dive_flame.queue_free()
		_dive_flame = null
	if is_instance_valid(_streaks):
		_streaks.queue_free()
		_streaks = null
	if is_instance_valid(_dock_fx):
		_dock_fx.queue_free()
		_dock_fx = null

## 出撃の演出を終えて、ステージを始める。fade_time があれば、演出の雲や母艦をその時間で消していく
func _finish(fade_time : float = 0.0) -> void:
	if _done:
		return
	_done = true
	_holding = false
	hold_scroll = false
	_restore_dive_fx()
	_show_ui()
	if player:
		player.visible = true
		player.modulate = Color.WHITE
		player.scale = Vector2.ONE
		player.set_physics_process(true)
	# 演出のノードは、もう使わないので消す(このノード自身は残す)
	if fade_time > 0.0:
		var fade := create_tween().set_parallel(true)
		fade.tween_property(self, "modulate:a", 0.0, fade_time)
		if _dark:
			fade.tween_property(_dark, "color:a", 0.0, fade_time)
		if _board:
			fade.tween_property(_board, "modulate:a", 0.0, fade_time)
		fade.chain().tween_callback(_clear_children)
	else:
		_clear_children()
	if stage_runner:
		stage_runner.start()
	if play_vanguard_after and _played_full_intro and fade_time == 0.0:
		var host := get_tree().current_scene
		if host:
			var vdir = _Pseudo3DDirector.new()
			host.add_child(vdir)
			vdir.finished.connect(vdir.queue_free)
			vdir.play_vanguard_pursuit(2.4)
	finished.emit()

func _clear_children() -> void:
	for child in get_children():
		child.queue_free()
	_cloud_material = null
	_overlay = null
	_dark = null
	_board = null
	_flash = null
	set_process(false)
	modulate.a = 1.0

## 母艦の艦載ドック：近未来の電磁クランプ・ローンチレール・パージ衝撃波を描く
class _DockLaunchFX extends Node2D:
	var owner_intro

	func _draw() -> void:
		var intro = owner_intro
		if intro == null:
			return
		var c : Vector2 = intro.dock_offset
		var locked : bool = intro._dock_locked
		var p_t : float = intro._purge_flash_t

		if locked:
			var pulse := 0.55 + 0.45 * sin(intro._playing_time * 18.0)
			var rail_col := Color(0.55, 0.92, 1.0, 0.55 + 0.35 * pulse)
			var clamp_col := Color(0.95, 0.34, 0.22, 0.85)
			# 左右のローンチレール（極細のSF建築ライン）
			for side : float in [-1.0, 1.0]:
				var x := c.x + side * 24.0
				draw_line(Vector2(x, c.y - 34.0), Vector2(x, c.y + 42.0), rail_col, 1.2, true)
				# クランプ鉤
				draw_line(Vector2(x, c.y - 10.0), Vector2(x - side * 8.0, c.y - 4.0), clamp_col, 1.6, true)
				draw_line(Vector2(x, c.y + 12.0), Vector2(x - side * 8.0, c.y + 6.0), clamp_col, 1.6, true)
			# 後方へ流れるローンチシェブロン（発艦シークエンス光）
			for i in 3:
				var y := c.y + 20.0 + float(i) * 10.0
				var phase := fmod(intro._playing_time * 6.0 - float(i) * 0.33, 1.0)
				if phase < 0.0:
					phase += 1.0
				var a := (1.0 - phase) * 0.7
				draw_polyline(PackedVector2Array([
					Vector2(c.x - 12.0, y - 4.0),
					Vector2(c.x, y + 3.0),
					Vector2(c.x + 12.0, y - 4.0)
				]), Color(0.75, 0.96, 1.0, a), 1.3, true)

		# パージ瞬間の電磁解放リング＆横一文字フラッシュ
		if p_t >= 0.0 and p_t < 1.0:
			var a := 1.0 - p_t
			var r := 18.0 + p_t * 68.0
			draw_arc(c, r, 0.0, TAU, 36, Color(0.85, 0.96, 1.0, a * 0.9), 2.0, true)
			draw_arc(c, r * 0.65, 0.0, TAU, 28, Color(0.96, 0.36, 0.22, a * 0.75), 1.3, true)
			var w_line := 26.0 + p_t * 110.0
			draw_line(c + Vector2(-w_line, 0.0), c + Vector2(w_line, 0.0), Color(1.0, 0.98, 0.94, a * 0.9), 1.6, true)
