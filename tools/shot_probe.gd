extends Node
## 開発用: ステージを途中から遊んで(自機は無敵)、決めた時刻のあいだ、1秒ごとにスクリーンショットを撮る
##   godot --path . res://tools/shot_probe.tscn -- --keep-window ステージ 始める秒 撮り始める秒 撮り終える秒 [間隔] [出力の接頭辞] [難易度]
var keeper := false
var _from := 0.0
var _to := 0.0
var _step := 1.0
var _next := 0.0
var _prefix := "shot"
var _clock := -1.0
## ボスへの操作(「hp:割合:秒,break:秒」。秒はボスが出てから)
var _actions : Array = []
var _boss_age := -1.0
var _template : Array = []
var _boss_seen : Enemy
func _ready() -> void:
	if keeper:
		return
	var args := Array(OS.get_cmdline_user_args()).filter(func(a) -> bool: return a != "--keep-window")
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = int(args[6]) if args.size() > 6 else 1
	DebugTools.pending_start_time = float(args[1])
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_from", float(args[2]))
	w.set("_to", float(args[3]))
	w.set("_step", float(args[4]) if args.size() > 4 else 1.0)
	w.set("_prefix", str(args[5]) if args.size() > 5 else "shot")
	w.set("_next", float(args[2]))
	if args.size() > 7:
		w.set("_actions", Array(str(args[7]).split(",")))
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred(str(args[0]))
func _physics_process(_d : float) -> void:
	if not keeper:
		return
	var r := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if r == null:
		return
	var p := get_tree().get_first_node_in_group("player")
	if p:
		p.start_invincibility(1.0)
	_boss_actions()
	if _clock < 0.0 and r.stage_time >= _from:
		_clock = _from
	elif _clock >= 0.0:
		_clock += _d
	if _clock >= _next and _clock <= _to + 0.01:
		get_viewport().get_texture().get_image().save_png("C:/Users/himar/AppData/Local/Temp/claude/96bf22a87c28d864/8710082d-05e3-42ad-b1ea-fca87fb47462/scratchpad/%s_%05.1f.png" % [_prefix, _clock])
		print("shot t=%.1f" % _clock)
		_next += _step
	if _clock > _to + 0.5:
		get_tree().quit()

func _boss_actions() -> void:
	if _actions.is_empty():
		return
	var boss : Enemy = null
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and (e.boss_reach_time >= 0.0 or e.is_midboss) and not e._is_dead:
			boss = e
	if boss == null:
		return
	if boss != _boss_seen:
		_boss_seen = boss
		_boss_age = -1.0
		if _template.is_empty():
			_template = _actions.duplicate()
		_actions = _template.duplicate()
	if _boss_age < 0.0:
		_boss_age = 0.0
	_boss_age += get_physics_process_delta_time()
	for i in _actions.size():
		var a : String = _actions[i]
		if a == "":
			continue
		var parts := a.split(":")
		var at := float(parts[parts.size() - 1])
		if _boss_age < at:
			continue
		_actions[i] = ""
		if parts[0] == "hp":
			boss.hp_component.hp = floori(boss.hp_component.max_hp * float(parts[1]))
			print("boss hp -> %s at %.1f" % [parts[1], _boss_age])
		elif parts[0] == "break":
			for n in boss.find_children("*", "", true, false):
				if n is EnemyPart and not n.is_destroyed():
					n._destroy()
					print("broke ", n.name)
					break
