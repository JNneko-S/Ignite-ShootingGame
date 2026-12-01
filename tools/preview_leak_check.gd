extends Node
## 開発用: プラクティスの下見で、弾のエフェクトが小さな画面の外(プラクティスの画面)に出ていないかを撮る(ウィンドウありで動かす)
##   godot --path . res://tools/preview_leak_check.tscn -- <出力フォルダ>
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
var keeper := false
var _t := 0.0
var _step := 0
var _out := ""

func _ready() -> void:
	if keeper:
		return
	DebugTools.unlocked = true # 全部のミッションを、一時的に選べるようにする(記録はしない)
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	var args := Array(OS.get_cmdline_user_args())
	w.set("_out", args[0] if not args.is_empty() else "user://")
	get_tree().root.add_child.call_deferred(w)
	get_tree().change_scene_to_file.call_deferred("res://GameScene/Practice/practice_menu.tscn")

func _process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	var m := get_tree().current_scene
	match _step:
		0:
			if m and m.scene_file_path.contains("practice_menu") and _t > 1.0:
				for k in m._modes.size():
					if m.MODES[m._modes[k]][0] == 3 and m.MODES[m._modes[k]][1] == 1:
						m._mode = k
				m._stage = 3
				m._refresh()
				m._cursor = 0
				for i in m._entries.size():
					if m._entries[i]["kind"] == "union" and str(m._entries[i].get("spell", "")) == "" and m._cursor < 1:
						m._cursor = i + 1
				m._update_cursor()
				m._open_options()
				_step = 1
				_t = 0.0
		1:
			if _t > 7.0:
				var leaked := 0
				for n in m.get_children():
					if n is Node2D:
						leaked += 1
				print("LEAKED NODE2D UNDER MENU: %d  duration=%s" % [leaked, m._duration_text()])
				get_viewport().get_texture().get_image().save_png(_out + "/preview_leak.png")
				get_tree().quit()
