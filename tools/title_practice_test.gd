extends Node
## 開発用: タイトルで PRACTICE を押すと、すぐにロード画面が出て、プラクティスの画面に入るかを見る。
##   godot --headless --path . res://tools/title_practice_test.tscn
var keeper := false
var _t := 0.0
var _pressed := false
var _seen_loading := -1.0

func _ready() -> void:
	if keeper:
		return
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	get_tree().root.add_child.call_deferred(w)
	get_tree().change_scene_to_file.call_deferred("res://title.tscn")

func _process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	var scene := get_tree().current_scene
	if not _pressed and scene and scene.scene_file_path.contains("title") and _t > 1.0:
		_pressed = true
		_t = 0.0
		scene._go_practice()
	if _pressed and _seen_loading < 0.0:
		for n in get_tree().root.get_children():
			if n is LoadingOverlay:
				_seen_loading = _t
	if _pressed and scene and scene.scene_file_path.contains("practice_menu"):
		print("TITLE->PRACTICE: loading shown at %.2fs, menu at %.2fs" % [_seen_loading, _t])
		print("TITLE PRACTICE TEST %s" % ("OK" if _seen_loading >= 0.0 and _seen_loading < 0.1 else "NG"))
		get_tree().quit()
	if _t > 30.0:
		print("TITLE PRACTICE TEST TIMEOUT")
		get_tree().quit()
