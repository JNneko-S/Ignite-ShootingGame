extends Node
## 開発用: プラクティスの「生存時間」の表示(ボスは はじめ 2 分・Union は 3 分固定)と、始めたときの秒数を確かめる
##   godot --headless --path . res://tools/duration_check.tscn
const _Run := preload("res://Component/Practice/practice_run.gd")
var keeper := false
var _t := 0.0
func _ready() -> void:
	if keeper:
		return
	DebugTools.unlocked = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	get_tree().root.add_child.call_deferred(w)
	get_tree().change_scene_to_file.call_deferred("res://GameScene/Practice/practice_menu.tscn")
func _process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	var m := get_tree().current_scene
	if _t > 1.0 and m and m.scene_file_path.contains("practice_menu"):
		for k in m._modes.size():
			if m.MODES[m._modes[k]][0] == 2 and m.MODES[m._modes[k]][1] == 1:
				m._mode = k
		m._stage = 3
		m._refresh()
		var ok := true
		for kind in ["boss", "midboss", "union"]:
			for i in m._entries.size():
				var e : Dictionary = m._entries[i]
				if e["kind"] == kind and str(e.get("spell", "")) == "":
					m._cursor = i + 1
					m._open_options()
					var text : String = m._duration_text()
					print("DURATION %s: %s (fixed=%.0f)" % [kind, text, _Run.fixed_duration(e)])
					if kind == "union":
						ok = ok and _Run.fixed_duration(e) == 180.0 and text.contains("3分")
					else:
						ok = ok and text.contains("2分")
					m._close_options()
					break
		print("DURATION TEST %s" % ("OK" if ok else "NG"))
		get_tree().quit()
