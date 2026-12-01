extends Node
## 開発用: リザルト画面(DAMAGE MISS)と、プラクティスの HARD の Union の枠を撮る(ウィンドウありで動かす)
##   godot --path . res://tools/rank_visual_check.tscn -- <出力フォルダ>
var keeper := false
var _t := 0.0
var _step := 0
var _out := ""

func _ready() -> void:
	if keeper:
		return
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	var args := Array(OS.get_cmdline_user_args())
	w.set("_out", args[0] if not args.is_empty() else "user://")
	get_tree().root.add_child.call_deferred(w)

func _process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	match _step:
		0:
			if _t > 0.3:
				var stage := {"misses": 0, "hits": 3, "grazes": 60, "ignites": 1}
				ResultScreen.show_result(get_tree(), {"title": "STAGE 1 CLEAR", "score": 1234567, "hi_score": 9876540,
					"lines": [["NO MISS", 1000000], ["GRAZE 60", 6000], ["IGNITE x1", 10000]], "bonus": 1016000, "kills": 321,
					"misses": stage["hits"], "ignites": stage["ignites"], "grade": ScoreBoard.stage_grade(stage, 0),
					"difficulty": "EASY", "ship": "BASTION", "banner": "NORMAL ROUND"})
				_step = 1
				_t = 0.0
		1:
			if _t > 5.0:
				get_viewport().get_texture().get_image().save_png(_out + "/result.png")
				get_tree().change_scene_to_file("res://GameScene/Practice/practice_menu.tscn")
				_step = 2
				_t = 0.0
		2:
			var m := get_tree().current_scene
			if m and m.scene_file_path.contains("practice_menu") and _t > 1.0:
				for k in m._modes.size():
					if m.MODES[m._modes[k]][0] == 2 and m.MODES[m._modes[k]][1] == 1:
						m._mode = k
				m._stage = 3
				m._refresh()
				for i in m._entries.size():
					if m._entries[i]["kind"] == "union_card":
						m._cursor = i + 1
				m._update_cursor()
				_step = 3
				_t = 0.0
		3:
			if _t > 0.3:
				var m := get_tree().current_scene
				m._scroll.scroll_vertical = 100000 # いちばん下(Union の枠)まで
			if _t > 0.6:
				get_viewport().get_texture().get_image().save_png(_out + "/union_hard.png")
				print("RANK VISUAL DONE")
				get_tree().quit()
