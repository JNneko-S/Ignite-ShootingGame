extends Node2D
## 開発用: リザルト画面を、ためしのデータで出す
func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.6, 0.75)
	bg.size = Vector2(600, 800)
	add_child(bg)
	var screen := ResultScreen.show_result(get_tree(), {
		"score": 12345670, "hi_score": 9876540,
		"lines": [["NO MISS", 1000000], ["GRAZE 1873", 187300], ["GAUGE Lv3.4", 340000], ["IGNITE x12", 120000], ["TIME", "4:12.3"], ["TOTAL TIME", "21:48.0"]],
		"bonus": 1647300, "kills": 1834, "misses": 0, "ignites": 12, "grade": "S",
		"difficulty": "HARD", "ship": "PHOENIX", "banner": "NORMAL ROUND CLEAR!"})
	screen.finished.connect(func() -> void: print("RESULT FINISHED"))
