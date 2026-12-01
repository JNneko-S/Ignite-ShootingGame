extends Node
## 開発用: ステージの背景の、上の端(マップの終わり)が画面のどこにあるかを、時刻ごとに出す
##   godot --headless --path . --fixed-fps 60 res://tools/scroll_probe.tscn -- --keep-window ステージ 始める秒 終わる秒
var keeper := false
var _until := 140.0
func _ready() -> void:
	if keeper:
		return
	var args := Array(OS.get_cmdline_user_args()).filter(func(a) -> bool: return a != "--keep-window")
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = 1
	DebugTools.pending_start_time = float(args[1])
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_until", float(args[2]))
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred(str(args[0]))
func _physics_process(_d : float) -> void:
	if not keeper:
		return
	var r := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	var s := get_tree().get_first_node_in_group("background_scroller")
	if r == null or s == null or not s._initialized:
		return
	if Engine.get_physics_frames() % 30 == 0:
		var view := CameraView.visible_rect(s)
		var top_world : float = s.global_position.y + s._end_y * 0.0 + (s._content_bounds().x if not s._looping else s._loop_bottom)
		print("t=%.1f top_screen_y=%.0f looping=%s mult=%.2f wreck_y=%.0f" % [r.stage_time, top_world - view.position.y, s._looping, r.scroll_multiplier, s.global_position.y - 5499.0 - view.position.y])
	var p := get_tree().get_first_node_in_group("player")
	if p:
		p.start_invincibility(1.0)
	if r.stage_time > _until:
		get_tree().quit()
