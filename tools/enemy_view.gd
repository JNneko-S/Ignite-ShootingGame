extends Node2D
## 開発用: 敵のシーンを1体だけ置いて、見た目を撮る(窓つき)
##   godot --path . res://tools/enemy_view.tscn -- --keep-window 敵のシーン 出力のファイル(絶対パス)
func _ready() -> void:
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	DebugTools.used = true
	var cam := Camera2D.new()
	cam.position = Vector2(224, 300)
	add_child(cam)
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.3, 0.33)
	bg.size = Vector2(448, 600)
	bg.z_index = -10
	add_child(bg)
	var enemy : Enemy = load(str(a[0])).instantiate()
	enemy.pattern = null
	add_child(enemy)
	enemy.global_position = Vector2(224, 300)
	for node in enemy.find_children("*", "EnemyShooter", true, false):
		(node as EnemyShooter).suppressed = true
	await get_tree().create_timer(1.5).timeout
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(str(a[1]))
	print("[view] sprite visible=", enemy.get_node("Sprite2D").visible, " texture=", enemy.get_node("Sprite2D").texture)
	get_tree().quit()
