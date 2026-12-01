extends Node2D
## 開発用: 敵のレーザー(シェーダー)の見た目を撮る
func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.1)
	bg.size = Vector2(480, 640)
	add_child(bg)
	var colors := [Color(1.0, 0.35, 0.2), Color(0.4, 0.7, 1.0), Color(0.8, 0.3, 1.0)]
	for i in 3:
		var beam := BeamShooter.new()
		beam.autostart = false
		beam.warn_time = 0.2
		beam.fire_time = 5.0
		beam.sweep_deg = 0.0
		beam.start_angle_deg = 75.0 + 15.0 * i
		beam.width = 14.0 + 10.0 * i
		beam.color = colors[i]
		add_child(beam)
		beam.position = Vector2(120 + 120 * i, 60)
		beam.start_beam()
	await get_tree().create_timer(0.9).timeout
	get_viewport().get_texture().get_image().save_png("C:/Users/himar/AppData/Local/Temp/claude/96bf22a87c28d864/8710082d-05e3-42ad-b1ea-fca87fb47462/scratchpad/beam_look.png")
	get_tree().quit()
