extends Node
## 開発用: 機体を選んでステージを途中から遊び(自機は無敵)、決めた時刻に MAXイグナイトを出して、スクリーンショットを撮る
##   godot --path . res://tools/max_ignite_probe.tscn -- --keep-window ステージ 始める秒 機体(phoenix/bastion/vespa) レベル 何秒後に出すか 撮る秒数 間隔 出力の接頭辞 [focus|shoot|charge:秒]
var keeper := false
var _t := 0.0
var _at := 2.0
var _dur := 6.0
var _step := 0.25
var _next := 0.0
var _level := 5
var _prefix := "max"
var _input := ""
var _fired := false
var _hp_done := false
func _ready() -> void:
	if keeper:
		return
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = 1
	RunConfig.ship = load("res://Resources/Ships/%s.tres" % a[2])
	DebugTools.pending_start_time = float(a[1])
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_level", int(a[3]))
	w.set("_at", float(a[4]))
	w.set("_dur", float(a[5]))
	w.set("_step", float(a[6]))
	w.set("_prefix", str(a[7]))
	w.set("_input", str(a[8]) if a.size() > 8 else "")
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred(str(a[0]))
func _physics_process(delta : float) -> void:
	if not keeper:
		return
	var gm := get_tree().current_scene as GameManager
	if gm == null or not is_instance_valid(gm.player):
		return
	_t += delta
	var p := gm.player
	p.start_invincibility(1.0)
	if _input.contains("shoot") or _input.contains("focus") or _input.begins_with("charge"):
		Input.action_press("UI_Shoot")
	if (_input.contains("focus") or _input.begins_with("charge")) and not _input.contains("nofocus"):
		Input.action_press("UI_Focus")
	if _input.begins_with("charge"):
		var release := float(_input.split(":")[1])
		if _t >= _at + release and _t < _at + release + 0.1:
			Input.action_release("UI_Shoot")
	if _input.contains("hp=") and not _hp_done:
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Enemy and e.boss_reach_time >= 0.0 and e.get_children().all(func(c) -> bool: return not c is TrainBossMover or c.entered):
				_hp_done = true
				e.hp_component.hp = floori(e.hp_component.max_hp * float(_input.split("hp=")[1].split(",")[0]))
				print("boss hp set at %.1f" % _t)
	if not _fired and _t >= _at:
		_fired = true
		gm.refill_ignite(_level)
		gm._on_ignite_requested(true)
		print("MAX ignite at %.1f lv=%d igniting=%s max=%d" % [_t, _level, p.is_igniting, p.max_ignite_level])
		_next = _t
	if _fired and _t >= _next and _t <= _at + _dur:
		get_viewport().get_texture().get_image().save_png("C:/Users/himar/AppData/Local/Temp/claude/96bf22a87c28d864/8710082d-05e3-42ad-b1ea-fca87fb47462/scratchpad/%s_%05.2f.png" % [_prefix, _t - _at])
		_next += _step
	if _fired and int(_t * 60) % 30 == 0 and _t <= _at + _dur:
		print("  t=%.1f igniting=%s max=%d bullets=%d" % [_t - _at, p.is_igniting, p.max_ignite_level, get_tree().get_nodes_in_group("enemy_bullet").size()])
	if _t > _at + _dur + 0.5:
		get_tree().quit()
