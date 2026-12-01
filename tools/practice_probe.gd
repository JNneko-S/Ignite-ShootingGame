extends Node
## 開発用: プラクティスのミッションを遊んで(自機は無敵)、HUD とボスの砲口の撃ち始めを出す。
##   godot --headless --path . --fixed-fps 60 res://tools/practice_probe.tscn -- --keep-window 難易度 周回 ステージ 題名の一部 [秒]
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
const _Records := preload("res://Component/Practice/practice_records.gd")
const _Run := preload("res://Component/Practice/practice_run.gd")
var keeper := false
var _t := 0.0
var _queue : Array = []
var _cur : Dictionary = {}
var _limit := 40.0
var _last_hud := ""
var _fired := {}
var _break := false
var _broke := false
var _shots := false
var _shot_at := 0.0
var _shot_n := 0
func _ready() -> void:
	if keeper:
		return
	DebugTools.used = true
	_Records.path_override = "user://practice_test.cfg"
	var args := Array(OS.get_cmdline_user_args()).filter(func(a) -> bool: return a != "--keep-window")
	var d := int(args[0]); var l := int(args[1]); var s := int(args[2]); var filt : String = args[3]
	if args.size() > 5:
		_break = args[5] == "break"
		_shots = args[5] == "shot"
	if args.size() > 4:
		_limit = float(args[4])
	for m in _Catalog.build(d, l)[s - 1]["missions"]:
		print("  mission: ", m["title"], "  [", m["kind"], "] ", m["key"])
		if m["title"].contains(filt) or filt == "*":
			_queue.append(m)
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_queue", _queue)
	w.set("_limit", _limit)
	w.set("_break", _break)
	w.set("_shots", _shots)
	get_tree().root.add_child.call_deferred(w)
func _physics_process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	var scene := get_tree().current_scene
	var on_menu := scene != null and scene.scene_file_path.contains("practice_menu")
	if _cur.is_empty() or _t > _limit or (on_menu and _t > 3.0):
		if not _cur.is_empty():
			print("END %s at t=%.1f menu=%s clear=%s" % [_cur["title"], _t, on_menu, _Records.clear_of(_cur["key"])])
		if _queue.is_empty():
			print("DONE")
			get_tree().quit()
			return
		_cur = _queue.pop_front()
		_Records.unlock(_cur["key"])
		_Records._cfg().set_value("unlocked", _cur["key"], true)
		_t = 0.0
		_fired.clear()
		_broke = false
		print("START ", _cur["title"])
		EnemyShooter.debug_pattern_started = func(sh : EnemyShooter, pat : ShotPattern) -> void:
			var e := sh._owner_enemy()
			if e and (e.is_midboss or e.boss_reach_time >= 0.0 or e.scene_file_path == str(_cur.get("boss_scene", ""))) and _t > 0.0:
				var k := sh.name + ":" + pat.resource_path.get_file()
				_fired[k] = _fired.get(k, 0) + 1
				if _fired[k] <= 2:
					print("  t=%.1f %s fired %s" % [_t, sh.name, pat.resource_path.get_file()])
		_Run.begin(get_tree(), _cur, 0, false, null, 20.0)
		return
	for d in get_tree().root.find_children("*", "Label", true, false):
		pass
	var dir := get_tree().root.find_child("PracticeDirector", true, false)
	if dir and dir.get("_hud") and dir._hud.text != _last_hud:
		_last_hud = dir._hud.text
		if not _last_hud.begins_with("生き残れ") or _last_hud.ends_with("0.0 秒") or int(_t * 60) % 300 == 0:
			print("  t=%.1f HUD %s" % [_t, _last_hud])
	if int(_t * 60) % 120 == 0:
		var boss := get_tree().root.find_child("PracticeDirector", true, false)
		var b = boss.get("_boss") if boss else null
		print("  t=%.0f ghold=%s sup=%d bullets=%d hold=%s enabled=%s pos=%s hp=%s" % [_t, EnemyShooter.is_holding_fire(), get_tree().get_nodes_in_group("stage_support").size(), get_tree().get_nodes_in_group("enemy_bullet").size(), str(b.get_meta("train_hold_fire", "-")) if is_instance_valid(b) else "-", str(_enabled(b)), str(b.global_position.round()) if is_instance_valid(b) else "-", str(b.hp_component.hp) if is_instance_valid(b) else "-"])
	if _break and _t > 12.0 and not _broke:
		var dirn := get_tree().root.find_child("PracticeDirector", true, false)
		var bb = dirn.get("_boss") if dirn else null
		if is_instance_valid(bb):
			_broke = true
			for n in bb.find_children("*", "", true, false):
				if n is EnemyPart and not n.is_destroyed():
					n._destroy()
			print("  t=%.1f all parts destroyed" % _t)
	if _shots and _last_hud.contains("大技") and _t - _shot_at > 1.5 and _shot_n < 10:
		_shot_at = _t
		_shot_n += 1
		get_viewport().get_texture().get_image().save_png("C:/Users/himar/AppData/Local/Temp/claude/96bf22a87c28d864/8710082d-05e3-42ad-b1ea-fca87fb47462/scratchpad/spell_%02d.png" % _shot_n)
		print("  t=%.1f shot %d bullets=%d" % [_t, _shot_n, get_tree().get_nodes_in_group("enemy_bullet").size()])
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.start_invincibility(1.0)
func _enabled(b) -> String:
	if not is_instance_valid(b):
		return "-"
	var on := 0
	var all := 0
	for n in b.find_children("*", "", true, false):
		if n is EnemyShooter:
			all += 1
			if n.enabled and not n.suppressed:
				on += 1
	return "%d/%d" % [on, all]
