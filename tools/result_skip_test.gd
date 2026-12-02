extends Node2D
## 開発用: リザルト画面の Space が、1回目で全部表示・2回目で終わるかを確かめる
func _ready() -> void:
	var screen := ResultScreen.show_result(get_tree(), {
		"score": 12345670, "hi_score": 9876540,
		"lines": [["NO MISS", 1000000], ["GRAZE 1873", 187300]],
		"bonus": 1187300, "kills": 1834, "misses": 0, "ignites": 12, "grade": "S",
		"difficulty": "HARD", "ship": "PHOENIX", "banner": "NORMAL ROUND CLEAR!"})
	var finished := [false]
	screen.finished.connect(func() -> void: finished[0] = true)
	await get_tree().create_timer(1.0).timeout
	print("before: anim_running=%s done=%s" % [screen._anim.is_running(), screen._done])
	_press()
	await get_tree().process_frame
	print("1st press: anim_running=%s done=%s age=%.1f" % [screen._anim.is_running(), screen._done, screen._age])
	await get_tree().create_timer(0.3).timeout
	_press()
	await get_tree().create_timer(1.0).timeout
	print("2nd press: done=%s finished_signal=%s" % [screen._done, finished[0]])
	get_tree().quit()
func _press() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = true
	Input.parse_input_event(e)
