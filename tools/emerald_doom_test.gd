extends Node
## 開発用: ボス EMERALD DOOM と単独で戦うテスト。エディタでこのシーンを開いて F6、またはコマンドで:
## 前の版(ウィップ弾の版)は res://tools/emerald_doom_classic_test.tscn
##   godot --path . --fixed-fps 60 res://tools/emerald_doom_test.tscn -- --keep-window [phase=1〜3] [difficulty=0〜2] [god] [shots=出力先の接頭辞] [every=撮る間隔の秒] [sec=秒]
## 戦っているあいだのキー: 1 / 2 / 3 = その形態からやり直す、0 = 無敵の切り替え
## ウィップ弾(しなり)は HARD の設定(EASY / NORMAL では、ゲームの決まりでしなりが外れる)

## キーでやり直すときの形態(0 なら引数のまま)
static var _jump : int = 0

var _phase : int = 1
var _shots : String = ""
var _seconds : float = 0.0
var _time : float = 0.0
var _next_shot : float = 0.5
var _every : float = 0.2
var _phase_done : bool = false
var _peak : int = 0
var _last_report : float = 0.0

func _enter_tree() -> void:
	DebugTools.used = true # テストのプレイは、実績もスコアも保存しない
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	for arg in OS.get_cmdline_user_args():
		if arg == "god":
			DebugTools.invincible = true
		elif arg.begins_with("phase="):
			_phase = int(arg.trim_prefix("phase="))
		elif arg.begins_with("difficulty="):
			get_parent().set("difficulty", clampi(int(arg.trim_prefix("difficulty=")), 0, 2))
		elif arg.begins_with("shots="):
			_shots = arg.trim_prefix("shots=")
		elif arg.begins_with("every="):
			_every = maxf(float(arg.trim_prefix("every=")), 1.0 / 60.0)
		elif arg.begins_with("sec="):
			_seconds = float(arg.trim_prefix("sec="))
	if _jump > 0:
		_phase = _jump

func _boss() -> Enemy:
	for node in get_tree().get_nodes_in_group("enemy"):
		if node is Enemy and node.scene_file_path.get_file().begins_with("emerald_doom"):
			return node
	return null

func _physics_process(delta : float) -> void:
	_time += delta
	var boss := _boss()
	# 指定の形態から始める: 登場したら、HPをその形態の入り口まで減らす
	if not _phase_done and boss and boss.alive_time > 0.5:
		_phase_done = true
		if _phase > 1:
			var ratio := 1.0
			for child in boss.get_children():
				if child is BossPhaseController:
					ratio = child.phases[clampi(_phase - 1, 0, child.phases.size() - 1)].hp_ratio - 0.005
			boss.hp_component.hp = int(boss.hp_component.max_hp * ratio)
	var bullets := get_tree().get_nodes_in_group("enemy_bullet").size()
	_peak = maxi(_peak, bullets)
	if _seconds > 0.0 and _time - _last_report >= 5.0:
		_last_report = _time
		print("[emerald] t=%.0f bullets=%d peak=%d hp=%s" % [_time, bullets, _peak,
				str(boss.hp_component.hp) if boss else "-"])
	if _shots != "" and _time >= _next_shot:
		_next_shot += _every
		_save_shot()
	if _seconds > 0.0 and _time >= _seconds:
		print("[emerald] done peak=%d" % _peak)
		get_tree().quit()

func _save_shot() -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image() # ゲームの画面だけを保存する
	if image:
		image.save_jpg("%s_%05d.jpg" % [_shots, roundi(_time * 100.0)], 0.82)

func _unhandled_key_input(event : InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_3:
		_jump = key.keycode - KEY_1 + 1
		get_tree().reload_current_scene()
	elif key.keycode == KEY_0:
		DebugTools.invincible = not DebugTools.invincible
