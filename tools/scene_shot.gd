extends Node
## 開発用: シーンを開いて、決めた秒数ごとにスクリーンショットを撮る
##   godot --path . res://tools/scene_shot.tscn -- --keep-window シーン 出力の接頭辞(絶対パス) 秒,秒,...
var keeper := false
var _times : Array = []
var _prefix := ""
var _t := 0.0
func _ready() -> void:
	if keeper:
		return
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_prefix", str(a[1]))
	w.set("_times", Array(str(a[2]).split(",")).map(func(s) -> float: return float(s)))
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(w)
	(func() -> void: get_tree().change_scene_to_file(str(a[0]))).call_deferred()
func _process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	if not _times.is_empty() and _t >= float(_times[0]):
		get_viewport().get_texture().get_image().save_png("%s_%05.2f.png" % [_prefix, float(_times[0])])
		_times.remove_at(0)
	if _times.is_empty():
		get_tree().quit()
