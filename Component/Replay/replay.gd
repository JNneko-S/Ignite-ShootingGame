extends Node
const _WebBuild := preload("res://Component/Settings/web_build.gd")
## リプレイ(自動読み込み: Replay)。出撃してからゲームが終わるまでの入力を、1フレームごとに記録して、同じ流れを再生する。
##
## 同じ結果になる仕組み:
##   - ゲーム全体を 60fps 固定(--fixed-fps 60)で動かす。どのフレームも delta が 1/60 になり、
##     _process・Tween・Timer も、毎回同じ動きになる(重い場面では、時間がずれる代わりに処理落ちする)
##   - ステージのシーンが始まるたびに(_ready より前に)、乱数の種(seed)とゲームの時計(GameClock)を、決まった値に合わせる。
##     シーンの読み込みにかかったフレーム数が、記録と再生で違っても、ずれない
##   - 乱数の種は、物理フレームごとにも決め直す(区切りの何フレーム目か、で決める)
##   - 入力は、物理フレームのいちばん最初に読む(記録)。再生では、前のフレームのいちばん最後に、
##     Input.parse_input_event() で流す(実際のキーと同じく、次のフレームの最初に Input に入る)。
##     再生中は Input Map からキーやボタンを外すので、プレイヤーの入力はゲームに届かない
##   - ポーズしているあいだも、入力を記録する。再生でもポーズのメニューが同じように開いて閉じる
##     (フレームの途中で止まる・動き出すところまで、記録と同じになる)。ゲームの時計(GameClock)は、ポーズ中は進めない
##
## 区切り(segment): ステージのシーン1つぶん。シーンが切り替わるたびに、新しい区切りになる。
## 記録が終わるとき: ゲームオーバーからコンティニューした・ポーズの RETRY・タイトルへ戻った・デバッグ機能を使ったとき
## (そこまでを1本のリプレイにする)。終わると user://replays/last.rpy に自動で保存し、タイトル画面で残すか聞く。

## リプレイを再生し終わった(タイトルへ戻る前)。ok は、照合の値が全部合ったか
signal playback_finished(ok : bool)

enum Mode { IDLE, RECORDING, PLAYING }

## 記録するボタン(押した・離したの 1 ビット)
const BUTTONS : Array[StringName] = [&"UI_Shoot", &"UI_Focus", &"UI_Ignite", &"UI_Pause", &"ui_accept",
	&"ui_up", &"ui_down", &"ui_cancel"] # 後ろの3つは、ポーズのメニューを動かす
## 記録する方向(0〜1 の強さを、そのまま記録する。スティックの倒し具合で移動の速さが変わるため)
const AXES : Array[StringName] = [&"UI_Left", &"UI_Right", &"UI_Forward", &"UI_Back",
	&"UI_StickLeft", &"UI_StickRight", &"UI_StickUp", &"UI_StickDown"]
## 1フレームぶんのバイト数(ボタン 1 バイト + 方向 4 バイト × 8)
const STRIDE : int = 1 + 4 * 8
## 何フレームごとに、照合の値(スコア・撃破数・自機の位置)を残すか
var CHECK_EVERY : int = 30
## 照合の値 1 回ぶんの数(フレーム・スコア・撃破数・自機の x・y・敵弾の数・敵の位置のまとめ)
const CHECK_SIZE : int = 7
## 早送りの速さ(倍)
const FAST_RATE : int = 4
## 左右で戻す・送る秒数
const SEEK_STEP : int = 10
## 固定するフレームレート
const FPS : int = 60
const TITLE_SCENE : String = "res://title.tscn"
## 区切りの入力が尽きたのに、次のシーンへ切り替わらないとき、これだけ待ったら(フレーム)あきらめる
const WAIT_LIMIT : int = 600

var mode : Mode = Mode.IDLE
## 記録が終わって、まだ残すか聞いていないリプレイ(タイトル画面が聞く)
var pending : Dictionary = {}

var _data : Dictionary = {}
var _segment : int = -1
## 記録: 今の区切りの入力
var _buf := PackedByteArray()
var _frames : int = 0
var _checks := PackedInt64Array()
var _scene_path : String = ""
## 記録: 区切りが始まってから、ステージのシーンかどうかをまだ見ていない
var _check_scene : bool = false
## 今の区切りが、二周目へ入る途中のタイトル(Another Round)か
var _another_round_scene : bool = false
var _debug_at_start : bool = false
var _invincible_at_start : bool = false
var _game_over_seen : bool = false
## 最後に見たスコア・撃破数(区切りが終わるときには、もうシーンが消えているので、毎フレーム覚えておく)
var _last_score : int = 0
var _last_kills : int = 0
## 今のステージのミスの数(区切りごとに残す)
var _last_deaths : int = 0
## 今の区切りが始まったときの周(ステージの途中で二周目に切り替わっても、始まったときの周で残す)
var _segment_loop : int = 1
var _kills_before : int = 0
var _score_node : Node = null
## 60fps 固定で動いていなかったフレームの数
var _unlocked_frames : int = 0
var _scale_at_frame_end : float = 1.0
var _scale_before : float = 1.0

## 再生: 今の区切りの入力(圧縮をほどいたもの)と、読んでいる位置
var _play_buf := PackedByteArray()
var _play_frames : int = 0
var _play_checks := PackedInt64Array()
## 再生: 今の区切りで進んだ物理フレームの数と、入力を流したフレームの数(流すのは、進む1つ前のフレームの最後)
var _played : int = 0
var _injected_upto : int = 0
var _wait : int = 0
var _injected : Dictionary = {}
var _saved_events : Dictionary = {}
var _restore : Dictionary = {}
var _mismatch : String = ""
var _ending : bool = false
## 今の速さ(0 = ふつう・1 = 早送り・2 = シーク中の全速)
var _speed : int = 0
var _master_muted : bool = false
## 1フレームにかける実際の時間(マイクロ秒)。--fixed-fps を付けると Engine.max_fps が効かず、
## 画面のリフレッシュレート(240Hz なら 240fps)で回って、ゲームが速く進んでしまうので、ここで待つ。0 なら待たない
var _frame_usec : int = 1_000_000 / FPS
var _next_frame_usec : int = 0
var _fast_key : bool = false
var _overlay : _ReplayOverlay
var _vsync_mode : int = DisplayServer.VSYNC_ENABLED
## 記録: このフレームの入力を、まだ読んでいない
var _record_pending : bool = false
var _sampler : Node
## 再生: 今の区切りより前の区切りの、フレーム数の合計と、全部のフレーム数
var _frames_before : int = 0
var _total_frames : int = 0
## 再生: シーク先(出撃してから何フレーム目か)。-1 ならシークしていない
var _seek_target : int = -1
## 再生: 出撃からやり直して、最初のシーンが始まるのを待っている。巻き戻したい(シーンの切り替え中なら、終わってから)
var _starting : bool = false
var _restart_wanted : bool = false
## 再生: 左右・イグナイトを押しているか(押した瞬間だけ見る)
var _held : Dictionary = {}
## 再生: ウィンドウが選ばれていなくなったフレーム(押していたものが離された)。-1 ならなし
var _focus_lost_at : int = -1
## これだけたってもずれていなければ、フォーカスのことは忘れる
const FOCUS_WATCH : int = 1800

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100000 # ほかのどのノードよりも先に、入力を読む・差し替える
	process_priority = 100000 # どのノードよりも後に、次のフレームの入力を流す(実際のキーと同じく、次のフレームの最初から効く)
	_sampler = _Sampler.new()
	_sampler.name = "Sampler"
	add_child(_sampler)
	get_tree().node_added.connect(_on_node_added)
	_relaunch_if_needed()
	Engine.max_fps = FPS

# ---------------------------------------------------------------- 60fps 固定

## 書き出したゲームは、--fixed-fps 60 を付けて起動し直す(付いていないときだけ。エディタからの実行は
## project.godot の editor/run/main_run_args で付ける)
func _relaunch_if_needed() -> void:
	if not OS.has_feature("template") or OS.has_feature("web"):
		return
	var user_args := OS.get_cmdline_user_args()
	if "--frame-locked" in user_args or "--no-frame-lock" in user_args:
		return
	var args := OS.get_cmdline_args()
	args.append_array(["--fixed-fps", str(FPS), "--"])
	args.append_array(user_args)
	args.append("--frame-locked")
	if OS.create_instance(args) > 0:
		get_tree().quit()

## フレームの最後に、1/60 秒(早送りなら 1/240 秒)たつまで待つ。
## --fixed-fps 60 は、どのフレームも 1/60 秒進んだことにするだけで、速さは抑えない(Engine.max_fps も効かなくなる)。
## 待たないと、リフレッシュレートの高い画面では、ゲームがそのぶん速く進む
func _pace_frame() -> void:
	if _WebBuild.is_web():
		_next_frame_usec = 0
		return
	if _frame_usec <= 0 or not _fixed_fps_running():
		_next_frame_usec = 0
		return
	var now := Time.get_ticks_usec()
	if _next_frame_usec == 0 or now - _next_frame_usec > _frame_usec * 4:
		_next_frame_usec = now # 読み込みなどで大きく遅れたら、取り戻そうとせずに数え直す
	var wait := _next_frame_usec - now
	if wait > 0:
		OS.delay_usec(wait)
	_next_frame_usec += _frame_usec

## --fixed-fps で動いているか(delta がいつも 1/60 × ゲームの速さ)。付いていなければ Engine.max_fps が効くので、ここでは待たない
func _fixed_fps_running() -> bool:
	return is_frame_locked()

## 今のフレームが、60fps 固定で動いているか(delta が、ちょうど 1/60 × ゲームの速さ)。
## ゲームの速さを変えても、delta に効くのは少しあと(1〜2 フレーム)なので、前と、その前のフレームの終わりの速さとも比べる
func is_frame_locked() -> bool:
	var delta := get_process_delta_time()
	for scale in [Engine.time_scale, _scale_at_frame_end, _scale_before]:
		if absf(delta - scale / float(FPS)) < 0.000001:
			return true
	return false

## ウィンドウが選ばれていなくなった(Alt+Tab など)。Godot は、押しているものを全部離す(Input.release_pressed_events)。
## 再生中なら、流している入力を、すぐ押し直す(次のフレームの最初から、また押している)。
## ただ、押し直しは「押した瞬間」にも見えるので(出撃の演出をショットで飛ばす、など)、そのあとの照合でずれが見つかったら、
## 最初からやり直して、今の位置まで速く進め直す(_verify)
func _notification(what : int) -> void:
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		return
	if mode != Mode.PLAYING or _starting or _ending:
		return
	note_focus_lost()

## 押しているものが離されたあと(フォーカスが外れたとき。テストからも呼ぶ)
func note_focus_lost() -> void:
	_focus_lost_at = current_frame()
	for action in _injected:
		var value = _injected[action]
		if value is bool and value:
			_send(action, true, 1.0)
		elif value is float and value > 0.0:
			_send(action, true, value)

func is_playing() -> bool:
	return mode == Mode.PLAYING

func is_recording() -> bool:
	return mode == Mode.RECORDING

# ---------------------------------------------------------------- 記録

## 出撃した(機体選択の画面から)。RunConfig などを出撃の状態にしてから呼ぶ。stage_scene は最初のステージ
func begin_recording(stage_scene : String) -> void:
	if _WebBuild.is_web():
		mode = Mode.IDLE
		return
	if mode == Mode.PLAYING:
		return
	if DebugTools.pending_start_time > 0.0 or DebugTools.skip_intro_once or DebugTools.pending_ending:
		mode = Mode.IDLE # デバッグの指定が残っている出撃は、記録しない
		return
	TutorialProgress._load()
	_data = {
		"version": ReplayFile.VERSION,
		"date": int(Time.get_unix_time_from_system()),
		"seed": randi(),
		"stage_scene": stage_scene,
		"difficulty": RunConfig.difficulty,
		"legacy": RunConfig.legacy_difficulty, # 旧難易度(作り直す前の EASY / NORMAL / HARD)
		"assist": RunConfig.assist, # アシスト(二周目からスタート・子機フル・ゲージ MAX・無敵・フルパワー)
		"ship": RunConfig.ship.resource_path if RunConfig.ship else "",
		"slow_mode": GameSettings.slow_mode,
		"tutorial_intro_done": TutorialProgress._intro_done,
		"tutorial_ignite_used": TutorialProgress._ignite_used,
		"invincible": DebugTools.invincible, # デバッグの無敵(テスト用。出撃のあとで切り替えたら、そこで記録を終える)
		"frame_locked": true,
		"segments": [],
		"result": {},
	}
	mode = Mode.RECORDING
	_segment = -1
	_scene_path = ""
	_debug_at_start = DebugTools.used
	_invincible_at_start = DebugTools.invincible
	_game_over_seen = false
	_unlocked_frames = 0
	_last_score = 0
	_last_kills = 0
	_kills_before = 0
	# 記録の途中で始め直したとき(1面の RETRY)の、前の分を残さない
	_buf = PackedByteArray()
	_checks = PackedInt64Array()
	_frames = 0
	_last_deaths = 0

## ポーズの RETRY で記録を終える(RETRY に数えない1面で、出撃し直しにもしないとき)
func stop_for_retry() -> void:
	_finish_recording("RETRY")

## ゲームオーバーの画面が出た(ゲームが止まった)
func note_game_over() -> void:
	_game_over_seen = true

func _record_frame() -> void:
	if DebugTools.used != _debug_at_start or DebugTools.invincible != _invincible_at_start:
		_finish_recording("DEBUG")
		return
	if not is_frame_locked():
		_unlocked_frames += 1
	_sample_stats()
	var bits := 0
	for i in BUTTONS.size():
		if InputMap.has_action(BUTTONS[i]) and Input.is_action_pressed(BUTTONS[i]):
			bits |= 1 << i
	var offset := _buf.size()
	_buf.resize(offset + STRIDE)
	_buf.encode_u8(offset, bits)
	for i in AXES.size():
		var strength := Input.get_action_raw_strength(AXES[i]) if InputMap.has_action(AXES[i]) else 0.0
		_buf.encode_float(offset + 1 + i * 4, strength)
	if _frames % CHECK_EVERY == 0:
		_checks.append_array(_check_values(_frames))
	_frames += 1

## 今のスコア・撃破数を覚えておく(区切りが終わるときには、もうシーンが消えているので、毎フレーム)
func _sample_stats() -> void:
	if not is_instance_valid(_score_node):
		_score_node = get_tree().get_first_node_in_group(&"score_system")
	if _score_node:
		_last_score = int(_score_node.get(&"score"))
		_last_kills = int(_score_node.get(&"kill_count"))
	var gm := get_tree().current_scene as GameManager
	if gm:
		_last_deaths = gm.death_count

## 照合の値(フレーム・スコア・撃破数・自機の位置・敵弾の数・敵の位置のまとめ)。ずれたら、どこで何がずれたか分かるように
func _check_values(frame : int) -> PackedInt64Array:
	var pos := Vector2.ZERO
	for node in get_tree().get_nodes_in_group(&"player"):
		if node is Player:
			pos = (node as Player).global_position
			break
	var tree := get_tree()
	var enemies := 0
	for node in tree.get_nodes_in_group(&"enemy"):
		if node is Node2D:
			var p := (node as Node2D).global_position
			enemies += roundi(p.x * 10.0) * 7 + roundi(p.y * 10.0) * 13
	return PackedInt64Array([frame, _last_score, _last_kills, roundi(pos.x * 100.0), roundi(pos.y * 100.0),
		BulletServerHost.count_in(tree), enemies])

func _close_segment() -> void:
	if mode != Mode.RECORDING or _segment < 0:
		return
	var segments : Array = _data["segments"]
	segments.append({
		"scene": _scene_path,
		"frames": _frames,
		"size": _buf.size(),
		"data": _buf.compress(FileAccess.COMPRESSION_ZSTD),
		"checks": _checks,
		"score": _last_score,
		"kills": _last_kills,
		"deaths": _last_deaths,
		"loop": _segment_loop,
	})
	_last_deaths = 0
	_kills_before += _last_kills
	_buf = PackedByteArray()
	_checks = PackedInt64Array()
	_frames = 0

## 記録を終えて、last に保存し、残すか聞くために取っておく
func _finish_recording(reason : String) -> void:
	if mode != Mode.RECORDING:
		return
	_close_segment()
	mode = Mode.IDLE
	var segments : Array = _data["segments"]
	# 最後の、入力のない区切り(タイトルなど、記録を終えたシーン)は残さない
	while not segments.is_empty() and int(segments.back()["frames"]) == 0:
		segments.pop_back()
	if segments.is_empty():
		_data = {}
		return
	var stage := ""
	var cleared := false
	for segment in segments:
		var scene : String = segment["scene"]
		if scene.get_file().begins_with("stage"):
			stage = scene.get_file().get_basename().to_upper()
		if scene.contains("Ending") or scene.contains("staff_roll"):
			cleared = true
	var end := reason
	if _game_over_seen:
		end = "GAME OVER"
	elif cleared:
		end = "ALL CLEAR"
	_data["frame_locked"] = _unlocked_frames == 0
	_data["result"] = {
		"score": _last_score,
		"kills": _kills_before,
		"stage": stage,
		"end": end,
		"hidden_boss": RunConfig.hidden_boss_defeated,
	}
	ReplayFile.save(ReplayFile.LAST, _data)
	pending = _data
	print("[Replay] 記録しました: %d 区切り, score=%d kills=%d end=%s locked=%s" % [
		segments.size(), _last_score, _kills_before, end, str(_data["frame_locked"])])
	_data = {}

# ---------------------------------------------------------------- シーンの切り替え(区切り)

func _on_node_added(node : Node) -> void:
	if mode == Mode.IDLE:
		return
	var tree := get_tree()
	if node.get_parent() != tree.root or node != tree.current_scene:
		return
	if mode == Mode.RECORDING:
		_close_segment()
		# コンティニュー・RETRY をしたら、そこまでで終わり(状態が変わって、出撃からの流れでは再現できない)
		if RunConfig.continues_used > 0:
			_finish_recording("CONTINUE")
			return
		if RunConfig.retry_used:
			_finish_recording("RETRY")
			return
	elif _segment >= 0:
		_kills_before += _last_kills
	_last_kills = 0
	_segment += 1
	_scene_path = node.scene_file_path
	_segment_loop = RunConfig.loop
	seed(hash([int(_data["seed"]), _segment]))
	GameClock.start_segment(_segment)
	_check_scene = true
	_another_round_scene = TitleScreen.another_round_pending # タイトルは _ready で戻すので、ここで覚える
	_score_node = null
	if mode == Mode.PLAYING:
		_load_play_segment()

## ステージのシーン(スコアを数えるもの)でなければ、記録を終える(タイトルや、スタッフロールのあと)。
## 二周目へ入る途中(タイトルに Another Round が出る)は、まだ続ける
func _is_run_scene() -> bool:
	if get_tree().get_first_node_in_group(&"score_system") != null:
		return true
	if _another_round_scene:
		return true
	return _scene_path.contains("Ending") or _scene_path.contains("staff_roll")

# ---------------------------------------------------------------- 毎フレーム

## 物理フレームのいちばん最初: 時計を進めて、記録する(再生なら、照合する)
func _physics_process(_delta : float) -> void:
	if not get_tree().paused:
		GameClock.tick() # ゲームの時計は、ポーズ中は止まる
	if mode != Mode.IDLE and _segment >= 0:
		# 乱数の種を、毎フレーム決め直す(区切りの何フレーム目か。ポーズ中のフレームも数える)
		var frame := _frames if mode == Mode.RECORDING else _played
		seed(hash([int(_data["seed"]), _segment, frame]))
	# 物理エンジンが知らせた当たりを、決まった順番で処理する(どのノードの _physics_process よりも前)
	HitOrder.flush()
	match mode:
		Mode.RECORDING:
			if _check_scene:
				_check_scene = false
				if not _is_run_scene():
					_finish_recording("QUIT")
					return
			_record_pending = _segment >= 0 # 読むのは _Sampler(ポーズのメニューが、ショットを離したことにしたあと)
		Mode.PLAYING:
			_check_scene = false
			if not _starting and not _restart_wanted:
				_play_frame()

## フレームのいちばん最後: 再生なら、次のフレームの入力を流す
func _process(_delta : float) -> void:
	_scale_before = _scale_at_frame_end
	_scale_at_frame_end = Engine.time_scale
	_pace_frame()
	if mode != Mode.PLAYING:
		return
	if _restart_wanted and not SceneSwitcher._busy:
		_restart()
	_apply_speed()
	if _overlay:
		_overlay.refresh()
	if not _ending and not _starting and not _restart_wanted and _injected_upto == _played:
		_inject_next()

# ---------------------------------------------------------------- 再生

## data のリプレイを再生する(タイトル画面から)
func play(data : Dictionary) -> void:
	if data.is_empty() or mode != Mode.IDLE:
		return
	if not ReplayFile.is_valid(data):
		push_warning("[Replay] 不正なリプレイデータのため再生を中止しました")
		return
	_data = data
	_restore = {
		"has_selection": RunConfig.has_selection,
		"difficulty": RunConfig.difficulty,
		"legacy": RunConfig.legacy_difficulty,
		"ship": RunConfig.ship,
		"slow_mode": GameSettings.slow_mode,
		"debug_used": DebugTools.used,
		"tutorial_loaded": TutorialProgress._loaded,
		"intro_done": TutorialProgress._intro_done,
		"ignite_used": TutorialProgress._ignite_used,
		"invincible": DebugTools.invincible,
	}
	# デバッグ機能を使ったことにして、実績・スコア・進み具合を保存しないようにする
	DebugTools.used = true
	_take_input()
	mode = Mode.PLAYING
	_ending = false
	_fast_key = false
	_seek_target = -1
	_total_frames = 0
	_mismatch = "" # 巻き戻しても消さない(最初にずれたところを残す)
	_focus_lost_at = -1
	for segment in data["segments"]:
		_total_frames += int(segment["frames"])
	_make_overlay()
	_start_run()

## 出撃したところから始める(最初に再生するときと、巻き戻すとき)
func _start_run() -> void:
	# 記録したときの設定に合わせる
	GameSettings.slow_mode = bool(_data.get("slow_mode", false))
	DebugTools.invincible = bool(_data.get("invincible", false))
	TutorialProgress._load()
	TutorialProgress._intro_done = bool(_data.get("tutorial_intro_done", true))
	TutorialProgress._ignite_used = bool(_data.get("tutorial_ignite_used", true))
	var ship_path : String = str(_data.get("ship", ""))
	var ship : ShipData = ReplayFile.load_ship(ship_path) as ShipData
	var stage_scene : String = str(_data.get("stage_scene", ""))
	if not ReplayFile.is_allowed_stage_scene(stage_scene):
		push_warning("[Replay] 許可されていないステージシーンです: %s" % stage_scene)
		stop_playback()
		return
	# 難易度を作り直す前に記録したリプレイ("legacy" がない)は、旧難易度で流す
	RunState.begin_sortie(int(_data.get("difficulty", 1)), ship, bool(_data.get("legacy", true)), int(_data.get("assist", 0)))
	_segment = -1
	_last_score = 0
	_last_kills = 0
	_kills_before = 0
	_played = 0
	_injected_upto = 0
	_play_frames = 0
	_frames_before = 0
	_starting = true
	SceneSwitcher.change(stage_scene)

## 巻き戻す: 出撃したところからやり直して、シーク先まで速く進める(入力しか残していないので、途中からは始められない)
func _restart() -> void:
	_restart_wanted = false
	# 押したままの入力を離す(前のフレームの最後に流したものより後に届くように、イベントで流す)
	for action in BUTTONS + AXES:
		if InputMap.has_action(action):
			_send(action, false, 0.0)
	_injected.clear()
	var tree := get_tree()
	tree.paused = false
	HitStop.reset()
	Engine.time_scale = 1.0
	for child in tree.root.get_children():
		if child is GameOverScreen:
			child.queue_free()
	_start_run()

## 再生中の位置(出撃してから、何フレーム目か。ポーズ中のフレームも数える)
func current_frame() -> int:
	return _frames_before + mini(_played, _play_frames)

func total_frames() -> int:
	return _total_frames

## frame(出撃してから何フレーム目か)へ飛ぶ。前なら最初からやり直し、どちらも音を消して全速で進める
func seek_to(frame : int) -> void:
	if mode != Mode.PLAYING or _ending or _total_frames <= 0:
		return
	frame = clampi(frame, 0, _total_frames - 1)
	var now := current_frame()
	if frame == now and not _starting:
		_seek_target = -1
	else:
		_seek_target = frame
		if frame < now:
			_restart_wanted = true
	_apply_speed()

func is_seeking() -> bool:
	return _seek_target >= 0

## プレイヤーの入力が、ゲームに届かないようにする(記録したアクションから、キーやボタンを外す)
func _take_input() -> void:
	_saved_events.clear()
	_injected.clear()
	for action in BUTTONS + AXES:
		if not InputMap.has_action(action):
			continue
		_saved_events[action] = InputMap.action_get_events(action)
		InputMap.action_erase_events(action)
		Input.action_release(action)

func _give_back_input() -> void:
	for action in _saved_events:
		Input.action_release(action)
		InputMap.action_erase_events(action)
		for event in _saved_events[action]:
			InputMap.action_add_event(action, event)
	_saved_events.clear()
	_injected.clear()

func _is_last_segment() -> bool:
	return _segment >= (_data["segments"] as Array).size() - 1

## 区切りが始まった(シーンが切り替わった直後、最初の物理フレームの前): 入力を読み込んで、最初のフレームの入力を流す
func _load_play_segment() -> void:
	var segments : Array = _data["segments"]
	_played = 0
	_injected_upto = 0
	_wait = 0
	_starting = false
	_frames_before = 0
	for i in mini(_segment, segments.size()):
		_frames_before += int(segments[i]["frames"])
	if _segment >= segments.size():
		_play_buf = PackedByteArray()
		_play_frames = 0
		_play_checks = PackedInt64Array()
		return
	var segment : Dictionary = segments[_segment]
	var recorded_scene := str(segment.get("scene", ""))
	if recorded_scene != _scene_path and _mismatch == "":
		_mismatch = "区切り %d のシーンが違う(%s / 記録 %s)" % [_segment, _scene_path, recorded_scene]
		push_warning("[Replay] " + _mismatch)
	var frames := int(segment.get("frames", 0))
	var expected_size := int(segment.get("size", 0))
	var raw = segment.get("data", null)
	if frames < 0 or frames > ReplayFile.MAX_SEGMENT_FRAMES or expected_size != frames * STRIDE or not (raw is PackedByteArray):
		_play_buf = PackedByteArray()
		_play_frames = 0
		_play_checks = PackedInt64Array()
		_mismatch = "区切り %d の入力データが不正です" % _segment
		push_warning("[Replay] " + _mismatch)
		_end_playback()
		return
	var decompressed := PackedByteArray()
	if expected_size > 0:
		decompressed = (raw as PackedByteArray).decompress(expected_size, FileAccess.COMPRESSION_ZSTD)
	if decompressed.size() != expected_size:
		_play_buf = PackedByteArray()
		_play_frames = 0
		_play_checks = PackedInt64Array()
		_mismatch = "区切り %d の入力データを展開できません" % _segment
		push_warning("[Replay] " + _mismatch)
		_end_playback()
		return
	_play_buf = decompressed
	_play_frames = frames
	_play_checks = segment.get("checks", PackedInt64Array())
	_inject_next()

## 物理フレーム 1 つぶん、記録した入力で進んだ(照合する)
func _play_frame() -> void:
	if _ending:
		return
	if _played >= _play_frames:
		if _is_last_segment():
			_end_playback()
			return
		_wait += 1 # 次のシーンへ切り替わるのを待つ
		if _wait > WAIT_LIMIT:
			if _mismatch == "":
				_mismatch = "区切り %d のあと、次のシーンへ進まない" % _segment
			_end_playback()
		return
	_sample_stats()
	if _played % CHECK_EVERY == 0:
		_verify(_played)
	_played += 1
	if _focus_lost_at >= 0 and current_frame() - _focus_lost_at > FOCUS_WATCH:
		_focus_lost_at = -1
	if _seek_target >= 0 and current_frame() >= _seek_target:
		_seek_target = -1 # シーク先に着いた(_process で、ふつうの速さに戻す)

## 次の物理フレーム(_injected_upto 番目)の入力を流す。区切りの入力が尽きていたら、何も押していないことにする
func _inject_next() -> void:
	var axes := PackedFloat32Array()
	axes.resize(AXES.size())
	var bits := 0
	if _injected_upto < _play_frames:
		var offset := _injected_upto * STRIDE
		if offset + STRIDE <= _play_buf.size():
			bits = _play_buf.decode_u8(offset)
			for i in AXES.size():
				axes[i] = _play_buf.decode_float(offset + 1 + i * 4)
	_inject(bits, axes)
	_injected_upto += 1

## 記録した照合の値と、今の値を比べる(最初に違ったところだけ覚えて、出力する)
func _verify(frame : int) -> void:
	var index := (frame / CHECK_EVERY) * CHECK_SIZE
	if index + CHECK_SIZE > _play_checks.size():
		return
	var now := _check_values(frame)
	for i in CHECK_SIZE:
		if now[i] != _play_checks[index + i]:
			if _focus_lost_at >= 0:
				_resync()
				return
			if _mismatch == "":
				_mismatch = "区切り %d のフレーム %d でずれた(記録 %s / 再生 %s)" % [
					_segment, frame, str(_play_checks.slice(index, index + CHECK_SIZE)), str(now)]
				push_warning("[Replay] " + _mismatch)
			return

## フォーカスが外れたあと、ずれが見つかった: 最初からやり直して、今の位置まで速く進め直す(照合のずれとしては残さない)
func _resync() -> void:
	var target := current_frame()
	print("[Replay] ウィンドウの切り替えでずれたので、最初から合わせ直します(%d フレーム)" % target)
	_focus_lost_at = -1
	_seek_target = target
	_restart_wanted = true
	_apply_speed()

## 入力を差し替える。実際のキーやボタンと同じく、Input.parse_input_event() でイベントとして流す
## (次のフレームの最初に、まとめて Input に入り、_input にも届く。物理でも _process でも、押した瞬間が同じフレームに見える)。
## Input.action_press() は使わない: 物理フレーム中に呼ぶと、押した瞬間が1フレームずれる
## 前に流した値だけでなく、今の Input の状態とも比べる: ウィンドウが選ばれていなくなると(Alt+Tab など)、Godot は押しているものを全部離すので、
## 変わったときだけ流すと、離されたままになって再生がずれる
func _inject(bits : int, axes : PackedFloat32Array) -> void:
	for i in BUTTONS.size():
		var action := BUTTONS[i]
		var on := (bits & (1 << i)) != 0
		if on != bool(_injected.get(action, false)) or on != Input.is_action_pressed(action):
			_injected[action] = on
			_send(action, on, 1.0 if on else 0.0)
	for i in AXES.size():
		var action := AXES[i]
		var strength : float = axes[i]
		if strength == float(_injected.get(action, 0.0)) and strength == Input.get_action_raw_strength(action):
			continue
		_injected[action] = strength
		_send(action, strength > 0.0, strength)

func _send(action : StringName, pressed : bool, strength : float) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = strength
	Input.parse_input_event(event)

## 再生し終わった: 結果を少し見せてから、タイトルへ戻る
func _end_playback() -> void:
	if _ending:
		return
	_ending = true
	_seek_target = -1
	_fast_key = false
	_apply_speed()
	var ok := _mismatch == ""
	var result : Dictionary = _data.get("result", {})
	print("[Replay] 再生し終わりました: score=%d kills=%d (記録 score=%d kills=%d) %s" % [
		_last_score, _kills_before + _last_kills, int(result.get("score", 0)), int(result.get("kills", 0)),
		"一致" if ok else "ずれ: " + _mismatch])
	playback_finished.emit(ok)
	await get_tree().create_timer(2.0, true).timeout
	stop_playback()

## 再生をやめて、タイトルへ戻る(途中で抜けるときも)
func stop_playback() -> void:
	if mode != Mode.PLAYING:
		return
	mode = Mode.IDLE
	_seek_target = -1
	_restart_wanted = false
	_starting = false
	_fast_key = false
	_apply_speed()
	_give_back_input()
	GameSettings.slow_mode = _restore.get("slow_mode", GameSettings.slow_mode)
	DebugTools.used = _restore.get("debug_used", false)
	DebugTools.invincible = _restore.get("invincible", false)
	TutorialProgress._loaded = _restore.get("tutorial_loaded", false)
	TutorialProgress._intro_done = _restore.get("intro_done", false)
	TutorialProgress._ignite_used = _restore.get("ignite_used", false)
	RunConfig.has_selection = _restore.get("has_selection", RunConfig.has_selection)
	RunConfig.difficulty = _restore.get("difficulty", RunConfig.difficulty)
	RunConfig.legacy_difficulty = _restore.get("legacy", RunConfig.legacy_difficulty)
	RunConfig.ship = _restore.get("ship", RunConfig.ship)
	_data = {}
	if _overlay:
		_overlay.queue_free()
		_overlay = null
	var tree := get_tree()
	tree.paused = false
	HitStop.reset()
	Engine.time_scale = 1.0
	# ゲームオーバーの画面などは、ステージの外(ルート)にいることがあるので、消してから戻る
	for child in tree.root.get_children():
		if child is GameOverScreen:
			child.queue_free()
	SceneSwitcher.change(TITLE_SCENE)

# ---------------------------------------------------------------- 再生中の操作(早送り・シーク・表示・抜ける)

## 再生中は、Input Map から外したキーやボタンを、ここで直接見る
##   ショット(押しているあいだ): 早送り    左右: 10 秒戻す・送る    イグナイト: 再生の表示を消す・出す
##   ポーズ・キャンセル: やめてタイトルへ    マウス: シークバーをクリック・ドラッグして飛ぶ
func _input(event : InputEvent) -> void:
	if mode != Mode.PLAYING or event is InputEventAction or event.is_echo():
		return
	if _matches(&"UI_Pause", event) or _matches(&"ui_cancel", event):
		if event.is_pressed() and not _ending:
			stop_playback()
		return
	if _matches(&"UI_Shoot", event):
		_fast_key = event.is_pressed()
		return
	if _edge(&"left", event, [&"UI_Left", &"UI_StickLeft"]):
		seek_to(current_frame() - SEEK_STEP * FPS) # 今見ている位置から
	elif _edge(&"right", event, [&"UI_Right", &"UI_StickRight"]):
		seek_to(current_frame() + SEEK_STEP * FPS)
	elif _edge(&"ignite", event, [&"UI_Ignite"]):
		if _overlay:
			_overlay.visible = not _overlay.visible

## actions のどれかに合うイベントで、離していた状態から押したときだけ true(スティックは倒しているあいだも届くので)
func _edge(key : StringName, event : InputEvent, actions : Array) -> bool:
	for action in actions:
		if not _matches(action, event):
			continue
		var pressed := event.is_pressed()
		var was : bool = _held.get(key, false)
		_held[key] = pressed
		return pressed and not was
	return false

func _matches(action : StringName, event : InputEvent) -> bool:
	for saved in _saved_events.get(action, []):
		if (saved as InputEvent).is_match(event, false):
			return true
	return false

## 速さ: シーク中は全速(音を消す)・早送りのボタンで FAST_RATE 倍・ふだんは 60fps
func _apply_speed() -> void:
	var want := 0
	if mode == Mode.PLAYING and not _ending:
		if _seek_target >= 0:
			want = 2
		elif _fast_key:
			want = 1
	if want == _speed:
		return
	if _speed == 0:
		_vsync_mode = DisplayServer.window_get_vsync_mode()
	if _speed == 2:
		AudioServer.set_bus_mute(0, _master_muted)
	if want == 2:
		_master_muted = AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, true)
	_speed = want
	match want:
		0:
			DisplayServer.window_set_vsync_mode(_vsync_mode)
			Engine.max_fps = FPS
			_frame_usec = 1_000_000 / FPS
			AudioServer.playback_speed_scale = 1.0
		1:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = FPS * FAST_RATE
			_frame_usec = 1_000_000 / (FPS * FAST_RATE)
			AudioServer.playback_speed_scale = float(FAST_RATE)
		2:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			_frame_usec = 0 # シーク中は待たない
			AudioServer.playback_speed_scale = 1.0

## 再生の表示(上の REPLAY と、下のシークバー・時間・操作の説明)
func _make_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
	_overlay = _ReplayOverlay.new()
	_overlay.seek_requested.connect(func(ratio : float) -> void: seek_to(roundi(ratio * float(_total_frames))))
	add_child(_overlay)

## 再生の表示に出すもの
func overlay_state() -> Dictionary:
	var title := "REPLAY"
	if _ending:
		title = "REPLAY END"
	elif _seek_target >= 0:
		title = "REPLAY  SEEK ▶▶"
	elif _speed == 1:
		title = "REPLAY  ▶▶ x%d" % FAST_RATE
	var marks : Array[float] = []
	var sum := 0
	var segments : Array = _data.get("segments", [])
	for i in segments.size() - 1:
		sum += int(segments[i]["frames"])
		marks.append(float(sum) / float(maxi(_total_frames, 1)))
	return {
		"title": title,
		"frame": current_frame(),
		"total": _total_frames,
		"target": _seek_target,
		"marks": marks,
		"fps": FPS,
	}

# ---------------------------------------------------------------- 記録で入力を読むところ

## 記録の入力は、ほかのノードより先、ただしポーズのメニュー(process_physics_priority = -1000)より後に読む。
## ポーズを閉じた直後、メニューは「決定に使ったショットのボタンは、押し直すまで離したことにする」ので、
## 自機が見るのと同じ入力を記録する(再生でも、メニューが同じように離したことにする)
class _Sampler extends Node:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_physics_priority = -999

	func _physics_process(_delta : float) -> void:
		var replay := get_parent()
		if replay._record_pending and replay.mode == replay.Mode.RECORDING:
			replay._record_pending = false
			replay._record_frame()

# ---------------------------------------------------------------- 再生の表示

## 上の真ん中に REPLAY(早送り・シーク中)、下にシークバー・今の時間 / 全部の時間・操作の説明。
## シークバーはマウスでクリック・ドラッグすると、離したところへ飛ぶ。区切り(ステージ)の境目に印を付ける
class _ReplayOverlay extends CanvasLayer:
	signal seek_requested(ratio : float)

	const ACCENT := Color(1.0, 0.35, 0.25)
	const BAR_HEIGHT : float = 14.0

	var _title : Label
	var _time : Label
	var _bar : Control
	var _track : ColorRect
	var _fill : ColorRect
	var _target : ColorRect
	var _preview : ColorRect
	var _marks : Array[ColorRect] = []
	## ドラッグしている位置(0〜1)。ドラッグしていなければ -1
	var _drag : float = -1.0

	func _ready() -> void:
		layer = 127
		process_mode = Node.PROCESS_MODE_ALWAYS
		var view := get_viewport().get_visible_rect().size
		# 上: REPLAY(左上の残機・右上のスコアと重ならない)
		_title = _label("REPLAY", 10, ACCENT, Vector2(0.0, 4.0), Vector2(view.x, 14.0), HORIZONTAL_ALIGNMENT_CENTER)
		# 下: 帯・シークバー・時間・説明
		var panel_top := view.y - 64.0 # 下の端にあるゲームの表示(イグナイトのレベル・ゲージ)と重ならないように、その上
		var panel := ColorRect.new()
		panel.color = Color(0.0, 0.0, 0.0, 0.6)
		panel.position = Vector2(0.0, panel_top)
		panel.size = Vector2(view.x, 40.0)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panel)
		_bar = Control.new()
		_bar.position = Vector2(10.0, panel_top + 2.0)
		_bar.size = Vector2(view.x - 20.0, BAR_HEIGHT)
		_bar.mouse_filter = Control.MOUSE_FILTER_STOP
		_bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_bar.gui_input.connect(_on_bar_input)
		add_child(_bar)
		_track = _rect(Color(1.0, 1.0, 1.0, 0.22), Vector2(0.0, 5.0), Vector2(_bar.size.x, 4.0))
		_fill = _rect(ACCENT, Vector2(0.0, 5.0), Vector2(0.0, 4.0))
		_target = _rect(Color(1.0, 0.9, 0.3), Vector2(0.0, 2.0), Vector2(1.0, 10.0))
		_preview = _rect(Color(1.0, 1.0, 1.0, 0.9), Vector2(0.0, 1.0), Vector2(1.0, 12.0))
		_time = _label("", 9, Color.WHITE, Vector2(10.0, panel_top + 16.0), Vector2(view.x - 20.0, 11.0), HORIZONTAL_ALIGNMENT_LEFT)
		_label("SHOT 早送り   ←→ %d秒   IGNITE 表示   PAUSE 終了" % SEEK_STEP, 8, Color(1.0, 1.0, 1.0, 0.7),
			Vector2(0.0, panel_top + 28.0), Vector2(view.x, 10.0), HORIZONTAL_ALIGNMENT_CENTER)

	func _label(text : String, font_size : int, color : Color, at : Vector2, area : Vector2, align : HorizontalAlignment) -> Label:
		var label := Label.new()
		label.text = text
		label.position = at
		label.size = area
		label.horizontal_alignment = align
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", color)
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
		label.add_theme_constant_override("outline_size", 3)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		return label

	func _rect(color : Color, at : Vector2, area : Vector2) -> ColorRect:
		var rect := ColorRect.new()
		rect.color = color
		rect.position = at
		rect.size = area
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(rect)
		return rect

	func _on_bar_input(event : InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_drag = _ratio(button.position.x)
			elif _drag >= 0.0:
				seek_requested.emit(_drag)
				_drag = -1.0
			_bar.accept_event()
		elif event is InputEventMouseMotion and _drag >= 0.0:
			_drag = _ratio((event as InputEventMouseMotion).position.x)
			_bar.accept_event()

	func _ratio(x : float) -> float:
		return clampf(x / maxf(_bar.size.x, 1.0), 0.0, 1.0)

	## Replay が毎フレーム呼ぶ
	func refresh() -> void:
		var state : Dictionary = get_parent().overlay_state()
		_title.text = state["title"]
		var total := maxi(int(state["total"]), 1)
		var fps := int(state["fps"])
		var frame := int(state["frame"])
		var width := _track.size.x
		_fill.size.x = width * clampf(float(frame) / float(total), 0.0, 1.0)
		var marks : Array = state["marks"]
		if _marks.size() != marks.size():
			for mark in _marks:
				mark.queue_free()
			_marks.clear()
			for i in marks.size():
				_marks.append(_rect(Color(1.0, 1.0, 1.0, 0.65), Vector2.ZERO, Vector2(1.0, 8.0)))
		for i in marks.size():
			_marks[i].position = Vector2(roundf(width * float(marks[i])), 3.0)
		var target := int(state["target"])
		_target.visible = target >= 0
		if target >= 0:
			_target.position.x = roundf(width * float(target) / float(total))
		_preview.visible = _drag >= 0.0
		if _drag >= 0.0:
			_preview.position.x = roundf(width * _drag)
			_time.text = "%s / %s" % [_clock(roundi(_drag * total), fps), _clock(total, fps)]
		elif target >= 0:
			_time.text = "%s → %s / %s" % [_clock(frame, fps), _clock(target, fps), _clock(total, fps)]
		else:
			_time.text = "%s / %s" % [_clock(frame, fps), _clock(total, fps)]

	static func _clock(frames : int, fps : int) -> String:
		var seconds := frames / maxi(fps, 1)
		return "%02d:%02d" % [seconds / 60, seconds % 60]
