extends Node
## 開発用: ステージの BGM と、ボスの様子を 0.5 秒ごとに出す(ボスの前の「音が止まる・ボスが何もしない」空白を見る)
##   godot --path . res://tools/bgm_probe.tscn -- --keep-window ステージ 始める秒 遊ぶ秒 難易度 倍速
var keeper := false
var _t := 0.0
var _dur := 30.0
var _next := 0.0
var _scale := 4.0
var _inited := false
func _ready() -> void:
	if keeper:
		return
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = int(a[3]) if a.size() > 3 else 2
	RunConfig.loop = int(a[5]) if a.size() > 5 else 1
	RunConfig.ship = load("res://Resources/Ships/phoenix.tres")
	DebugTools.pending_start_time = float(a[1])
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_dur", float(a[2]))
	w.set("_scale", float(a[4]) if a.size() > 4 else 4.0)
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred(str(a[0]))
func _physics_process(delta : float) -> void:
	if not keeper:
		return
	var gm := get_tree().current_scene as GameManager
	if gm == null or not is_instance_valid(gm.player):
		return
	if not _inited:
		_inited = true
		Engine.time_scale = _scale
	_t += delta
	gm.player.start_invincibility(1.0)
	if _t >= _next:
		_next += 0.5
		var bgm : StageBGM = null
		for n in get_tree().current_scene.find_children("*", "StageBGM", true, false):
			bgm = n
		var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
		var info := ""
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Enemy and (e.is_midboss or e.boss_reach_time >= 0.0):
				info += " %s(hp%.2f,y%.0f)" % [e.scene_file_path.get_file().get_basename(), float(e.hp_component.hp) / maxf(e.hp_component.max_hp, 1.0), e.global_position.y]
		print("t=%5.1f stage=%5.1f bgm=%s vol=%.0f bullets=%d%s" % [_t, runner.stage_time if runner else -1.0, ("PLAY " + str(bgm.stream.resource_path.get_file()).left(18)) if bgm and bgm.playing else "STOP", bgm.volume_db if bgm else 0.0, get_tree().get_nodes_in_group("enemy_bullet").size(), info])
	if _t >= _dur:
		get_tree().quit()
