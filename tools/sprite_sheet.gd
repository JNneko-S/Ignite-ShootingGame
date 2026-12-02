extends Node2D
## 開発用: 敵の絵を並べて、向き(上向きか下向きか)を見る(窓つき)
func _ready() -> void:
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	var names : Array = str(a[1]).split(",")
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.3, 0.35)
	bg.size = Vector2(448, 400)
	add_child(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(224, 200)
	add_child(cam)
	for i in names.size():
		var s := Sprite2D.new()
		s.texture = load("res://Assets/Full Shmup Asset Pack/Medium tiny enemies Asset pack/%s.png" % names[i])
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2(2.4, 2.4)
		s.position = Vector2(50 + (i % 6) * 70, 60 + (i / 6) * 100)
		add_child(s)
		var l := Label.new()
		l.text = names[i]
		l.position = s.position + Vector2(-24, 40)
		l.add_theme_font_size_override("font_size", 9)
		add_child(l)
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png(str(a[0]))
	get_tree().quit()
