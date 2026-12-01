extends Node
## 開発用: 4面の途中で、エンディングのリザルト画面だけを出して撮る
var keeper := false
var _t := 0.0
var _shown := false
func _ready() -> void:
	if keeper:
		return
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = 2
	DebugTools.pending_start_time = 120.0
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred("res://stage4.tscn")
func _process(delta : float) -> void:
	if not keeper:
		return
	var ending := get_tree().root.find_child("EndingSequence", true, false)
	if ending == null:
		return
	_t += delta
	if not _shown and _t > 3.0:
		_shown = true
		ending._show_result(0.2)
		print("result shown")
	if _shown and absf(_t - 8.0) < delta:
		get_viewport().get_texture().get_image().save_png("C:/Users/himar/AppData/Local/Temp/claude/96bf22a87c28d864/8710082d-05e3-42ad-b1ea-fca87fb47462/scratchpad/ending_result.png")
	if _t > 9.0:
		get_tree().quit()
