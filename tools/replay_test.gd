extends Node
## 開発用: リプレイの記録→再生で、同じ結果(スコア・撃破数・照合の値)になるか確かめる。
##   godot --path . --fixed-fps 60 res://tools/replay_test.tscn -- --keep-window [ステージ] [難易度] [機体] [秒] [画像の保存先] [inv] [区切り]
## inv なら無敵(デバッグ)で遊ぶ。区切りを指定すると、その番目のシーン(0 から。1 なら次のステージ)に入って 10 秒で記録を終える
## 1. 簡単なボット(決まった動きで、撃ちながら左右に動き、ときどき低速・イグナイト)が、出撃から 秒 だけ遊ぶ(記録)
##    ゲームオーバーになったら、そこで終わる
## 2. タイトルへ戻して記録を終え、同じリプレイを 2 回再生する(2 回目は早送り)
## 3. 記録と再生のスコア・撃破数と、照合の値のずれを出して終わる
## ユーザーのセーブ(user:// の .cfg と last.rpy)は、始める前に写しておき、終わったら戻す。

var keeper : bool = false
var _stage : String = "res://stage1.tscn"
var _difficulty : int = 1
var _ship : String = "phoenix"
var _seconds : float = 40.0
var _shots : String = ""
## 無敵(デバッグ)で遊ぶか。ステージをまたいで確かめるとき用
var _invincible : bool = false
## この数のステージ(区切り)に入って 10 秒たったら、記録を終える(0 なら、秒だけで決める)
var _stop_segment : int = 0

var _phase : String = "record"
var _frames : int = 0
var _paused_frames : int = 0
var _rng := RandomNumberGenerator.new()
var _dir : Vector2 = Vector2.ZERO
var _focus : bool = false
var _ignite_left : int = 0
var _backup : Dictionary = {}
var _recorded : Dictionary = {}
var _results : Array = []
var _shot_taken : bool = false
## ボットが押しているアクション
var _held : Dictionary = {}
## ポーズの確かめ: 0 = まだ・1 = ポーズした・2 = 再開を押した・3 = 終わった
var _pause_step : int = 0
## 再生を途中で抜けられたか
var _exit_ok : bool = false

const BACKUP_FILES : Array[String] = ["achievements.cfg", "scores.cfg", "score.cfg", "practice.cfg", "progress.cfg",
	"replays/last.rpy"]

func _ready() -> void:
	if keeper:
		return
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.name = "ReplayTest"
	if a.size() > 0: w.set("_stage", str(a[0]))
	if a.size() > 1: w.set("_difficulty", int(a[1]))
	if a.size() > 2: w.set("_ship", str(a[2]))
	if a.size() > 3: w.set("_seconds", float(a[3]))
	if a.size() > 4: w.set("_shots", str(a[4]))
	if a.size() > 5: w.set("_invincible", str(a[5]) == "inv")
	if a.size() > 6: w.set("_stop_segment", int(a[6]))
	get_tree().root.add_child.call_deferred(w)
	w.ready.connect(w._begin)

func _begin() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("REPLAY_DUMP") != "":
		var dump := Node.new()
		dump.set_script(load("res://tools/replay_dump.gd"))
		dump.set("path", OS.get_environment("REPLAY_DUMP"))
		dump.set("limit", int(OS.get_environment("REPLAY_DUMP_LIMIT")))
		add_child(dump)
	if _stage.begins_with("play:"):
		# 記録はせず、保存してあるリプレイを再生だけする(別のプロセスで、最初の再生も同じになるか)
		_save_backup()
		DebugTools.used = true
		var file := FileAccess.open(_stage.substr(5), FileAccess.READ)
		_recorded = file.get_var() if file else {}
		Replay.playback_finished.connect(_on_playback_finished)
		_phase = "saved"
		print("[ReplayTest] 保存してあるリプレイを再生します: %s" % _stage.substr(5))
		_play_next()
		return
	# どのノードよりも後に押す(実際のキーと同じく、次のフレームの最初から効く。先に押すと、このフレームの _process に見えてしまう)
	process_priority = 1000000
	_save_backup()
	DebugTools.used = true # 実績・スコアを保存しない(ゲームの動きは変わらない)
	DebugTools.invincible = _invincible
	_rng.seed = 12345
	if OS.is_stdout_verbose():
		Replay.CHECK_EVERY = 1
	RunState.begin_sortie(_difficulty, load("res://Resources/Ships/%s.tres" % _ship) as ShipData)
	Replay.begin_recording(_stage)
	print("[ReplayTest] 記録を始めます: %s 難易度 %d 機体 %s %.0f 秒" % [_stage, _difficulty, _ship, _seconds])
	SceneSwitcher.change(_stage)
	Replay.playback_finished.connect(_on_playback_finished)

func _process(_delta : float) -> void:
	if not keeper:
		return
	match _phase:
		"record":
			_drive()
		"saved":
			pass

## ボットの入力。実際のキーと同じく、フレームのいちばん最後に Input.parse_input_event() で流す
## (次のフレームの最初に Input に入り、_input にも届く)。
## 15 秒たったら、ポーズのボタンでポーズして、1 秒後にもう一度押して再開する(ポーズをはさんでも、ずれないか)
func _drive() -> void:
	var tree := get_tree()
	if tree.current_scene == null or tree.get_first_node_in_group(&"score_system") == null:
		return
	if tree.paused:
		_paused_frames += 1
		if _pause_step == 1 or _pause_step == 2:
			_release_all()
			if _paused_frames == 60:
				_press(&"UI_Pause", true) # 再開(カウントダウンのあと、動き出す)
				_pause_step = 2
			return
		_release_all()
		if _paused_frames > 120:
			_end_recording("ゲームオーバー")
		return
	if _pause_step == 2:
		_pause_step = 3
		print("[ReplayTest] ポーズから再開しました(%d フレーム止まっていた)" % _paused_frames)
	_paused_frames = 0
	_frames += 1
	if _frames == 900 and _pause_step == 0:
		_release_all()
		_press(&"UI_Pause", true) # ポーズ
		_pause_step = 1
		return
	_press(&"UI_Pause", false)
	if _frames % 20 == 0:
		_dir = Vector2([-1.0, 0.0, 1.0][_rng.randi_range(0, 2)], [-1.0, 0.0, 0.0, 1.0][_rng.randi_range(0, 3)])
		_focus = _rng.randf() < 0.3
	if _frames % 300 == 150:
		_ignite_left = 1 # 単押し
	elif _frames % 900 == 600:
		_ignite_left = 110 # 長押し
	_press(&"UI_Shoot", true)
	_press(&"UI_Focus", _focus)
	_press(&"UI_Ignite", _ignite_left > 0)
	_ignite_left = maxi(_ignite_left - 1, 0)
	_axis(&"UI_Left", &"UI_Right", _dir.x)
	_axis(&"UI_Forward", &"UI_Back", _dir.y)
	if _frames == 600 and _shots != "":
		_capture("record")
	if _frames >= int(_seconds * 60.0):
		_end_recording("時間")
	elif _stop_segment > 0 and Replay._segment >= _stop_segment and Replay._frames >= 600:
		_end_recording("区切り %d に入った" % _stop_segment)

func _press(action : StringName, on : bool) -> void:
	if on == bool(_held.get(action, false)):
		return
	_held[action] = on
	var event := InputEventAction.new()
	event.action = action
	event.pressed = on
	event.strength = 1.0 if on else 0.0
	Input.parse_input_event(event)

func _axis(neg : StringName, pos : StringName, v : float) -> void:
	_press(neg, v < 0.0)
	_press(pos, v > 0.0)

func _release_all() -> void:
	for action in Replay.BUTTONS + Replay.AXES:
		_press(action, false)

func _end_recording(why : String) -> void:
	_phase = "saved"
	_release_all()
	print("[ReplayTest] 記録を終えます(%s): %d フレーム" % [why, _frames])
	# ゲームを動かす・タイトルへ戻す前に、記録を終える(テストがポーズを解いたフレームまで記録すると、
	# 再生ではゲームオーバーで止まったままなので、最後のフレームだけずれる)
	Replay._finish_recording("QUIT")
	get_tree().paused = false
	HitStop.reset()
	Engine.time_scale = 1.0
	for child in get_tree().root.get_children():
		if child is GameOverScreen:
			child.queue_free()
	SceneSwitcher.change("res://title.tscn")
	while Replay.pending.is_empty():
		await get_tree().process_frame
		if Replay.is_recording():
			continue
		if Replay.pending.is_empty():
			print("[ReplayTest] 記録が残りませんでした")
			_finish()
			return
	_recorded = Replay.pending # (タイトルの「残すか聞く」画面も、そのまま出す)
	await get_tree().create_timer(1.5).timeout
	if _shots != "":
		_capture("title_save")
	_play_next()

func _play_next() -> void:
	await get_tree().create_timer(0.5).timeout
	var n := _results.size()
	print("[ReplayTest] 再生 %d 回目%s" % [n + 1, "(早送り)" if n == 1 else ""])
	_phase = "play%d" % n
	# 1 回目はふつうに再生、2 回目は早送りで再生
	Replay.play(_recorded)
	if n == 1 or OS.get_environment("REPLAY_FAST") != "":
		Replay._fast_key = true
	if n == 0 and OS.get_environment("REPLAY_FOCUS") != "":
		_exercise_focus_loss()
	if n == 0 and OS.get_environment("REPLAY_SEEK") != "":
		_exercise_seek()
		return
	if _shots != "" and n == 0:
		await get_tree().create_timer(12.0).timeout
		_capture("playback")

func _on_playback_finished(ok : bool) -> void:
	Replay._fast_key = false
	_results.append({"ok": ok, "score": Replay._last_score, "kills": Replay._kills_before + Replay._last_kills,
		"mismatch": Replay._mismatch})
	if _results.size() < 2:
		await get_tree().create_timer(3.0).timeout
		_play_next()
		return
	await get_tree().create_timer(3.0).timeout
	await _try_exit()
	_finish()

func _finish() -> void:
	var result : Dictionary = _recorded.get("result", {})
	print("[ReplayTest] ==== 結果 ====")
	print("[ReplayTest] 記録: score=%s kills=%s end=%s 区切り=%d 60fps固定=%s" % [
		str(result.get("score")), str(result.get("kills")), str(result.get("end")),
		(_recorded.get("segments", []) as Array).size(), str(_recorded.get("frame_locked"))])
	var all_ok := not _results.is_empty()
	for i in _results.size():
		var r : Dictionary = _results[i]
		var same : bool = r["ok"] and int(r["score"]) == int(result.get("score", -1)) and int(r["kills"]) == int(result.get("kills", -1))
		all_ok = all_ok and same
		print("[ReplayTest] 再生%d: score=%d kills=%d 照合=%s %s" % [i + 1, r["score"], r["kills"],
			"OK" if r["ok"] else "NG", "" if r["mismatch"] == "" else r["mismatch"]])
	all_ok = all_ok and _exit_ok
	print("[ReplayTest] %s" % ("PASS: 記録と再生が一致しました" if all_ok else "FAIL: 一致しませんでした"))
	if _shots != "" and not _stage.begins_with("play:") and not _recorded.is_empty():
		var out := FileAccess.open(_shots + "/recorded.rpy", FileAccess.WRITE)
		out.store_var(_recorded)
	DebugTools.invincible = false
	_restore_backup()
	get_tree().quit()

## 3 回目の再生: 5 秒たったら、ポーズのキー(実際のキーのイベント)を押して、途中で抜ける。
## タイトルに戻り、キー設定(Input Map)が元に戻っているかを見る
func _try_exit() -> void:
	var before := {}
	for action in Replay.BUTTONS + Replay.AXES:
		before[action] = InputMap.action_get_events(action).size()
	var key : InputEventKey = null
	for event in InputMap.action_get_events(&"UI_Pause"):
		if event is InputEventKey:
			key = event
	if key == null:
		print("[ReplayTest] UI_Pause にキーがないので、途中で抜けるのは確かめない")
		_exit_ok = true
		return
	Replay.play(_recorded)
	await get_tree().create_timer(5.0).timeout
	var press := key.duplicate() as InputEventKey
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().create_timer(0.1).timeout
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().create_timer(2.0).timeout
	var restored := true
	for action in before:
		if InputMap.action_get_events(action).size() != before[action]:
			restored = false
	var scene := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	_exit_ok = Replay.mode == Replay.Mode.IDLE and restored and scene == "res://title.tscn"
	print("[ReplayTest] 途中で抜ける: mode=%d キー設定=%s シーン=%s → %s" % [Replay.mode, "元どおり" if restored else "違う", scene, "OK" if _exit_ok else "NG"])

func _capture(tag : String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image:
		image.save_png("%s/replay_%s.png" % [_shots, tag])

func _save_backup() -> void:
	for name in BACKUP_FILES:
		var path := "user://" + name
		_backup[name] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null

func _restore_backup() -> void:
	for name in _backup:
		var path : String = "user://" + name
		if _backup[name] == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(_backup[name])
	print("[ReplayTest] セーブを元に戻しました")


## REPLAY_SEEK があるとき、1 回目の再生で: 10 秒進んだら 25 秒へ飛び、着いたら 5 秒へ戻る(最初からやり直して速く進める)。
## そのあと最後まで再生して、照合の値が合うか(巻き戻しても、同じ流れになるか)を見る
func _exercise_seek() -> void:
	var tree := get_tree()
	while Replay.is_playing() and Replay.current_frame() < 600:
		await tree.process_frame
	if _shots != "":
		_capture("overlay")
	print("[ReplayTest] シーク: %d → 1500" % Replay.current_frame())
	Replay.seek_to(1500)
	var start := Time.get_ticks_msec()
	while Replay.is_playing() and Replay.is_seeking():
		await tree.process_frame
	print("[ReplayTest] 着いた: %d (%d ms)" % [Replay.current_frame(), Time.get_ticks_msec() - start])
	if _shots != "":
		_capture("after_seek")
	print("[ReplayTest] 巻き戻し: %d → 300" % Replay.current_frame())
	Replay.seek_to(300)
	start = Time.get_ticks_msec()
	while Replay.is_playing() and Replay.is_seeking():
		await tree.process_frame
	print("[ReplayTest] 着いた: %d (%d ms)" % [Replay.current_frame(), Time.get_ticks_msec() - start])
	await tree.create_timer(1.0).timeout
	if _shots != "":
		_capture("after_rewind")
	# 実際のキー(→・←)を押して、今の位置から 10 秒進む・戻るか
	for step in [[&"UI_Right", 1], [&"UI_Left", -1]]:
		var events : Array = Replay._saved_events.get(step[0], [])
		var key : InputEvent = null
		for e in events:
			if e is InputEventKey:
				key = e
				break
		if key == null:
			print("[ReplayTest] %s にキーがないので確かめない" % step[0])
			continue
		var before := Replay.current_frame()
		var down := key.duplicate() as InputEventKey
		down.pressed = true
		Input.parse_input_event(down)
		await tree.process_frame
		await tree.process_frame
		var up := key.duplicate() as InputEventKey
		up.pressed = false
		Input.parse_input_event(up)
		while Replay.is_playing() and Replay.is_seeking():
			await tree.process_frame
		var moved := Replay.current_frame() - before
		var ok := absi(moved - step[1] * Replay.SEEK_STEP * Replay.FPS) <= 10
		print("[ReplayTest] %s キー: %d → %d (%+d フレーム) %s" % [step[0], before, Replay.current_frame(), moved, "OK" if ok else "NG"])
		if not ok:
			_exit_ok = false
		await tree.create_timer(0.5).timeout

## REPLAY_FOCUS があるとき、1 回目の再生の 150 フレーム目で、ウィンドウが選ばれていなくなったときと同じことをする
## (Godot は押しているものを全部離す)。押し直しと、ずれたときの合わせ直しで、最後まで一致するか
func _exercise_focus_loss() -> void:
	var tree := get_tree()
	while Replay.is_playing() and Replay.current_frame() < 150:
		await tree.physics_frame
	await tree.process_frame # フレームとフレームのあいだ(実際のフォーカスの知らせと同じところ)
	for action in Replay.BUTTONS + Replay.AXES:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)
	print("[ReplayTest] フォーカスが外れたことにした: %d フレーム" % Replay.current_frame())
	Replay.note_focus_lost()
