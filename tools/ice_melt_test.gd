extends Node2D
## 開発用: 氷塊と、凍った砲台が溶ける様子を見る(窓つきで動かす)
##   godot --path . res://tools/ice_melt_test.tscn -- --keep-window 出力の接頭辞(絶対パス)
func _ready() -> void:
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	var prefix := str(a[0]) if a.size() > 0 else ""
	DebugTools.used = true
	var cam := Camera2D.new()
	cam.position = Vector2(224, 300)
	add_child(cam)
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.3, 0.33)
	bg.size = Vector2(448, 600)
	bg.z_index = -10
	add_child(bg)
	var block := IceBlock.new()
	add_child(block)
	block.global_position = Vector2(140, 200)
	var turret : Enemy = load("res://GameScene/Enemy/Sea/frozen_turret.tscn").instantiate()
	add_child(turret)
	turret.global_position = Vector2(330, 200)
	var bullet : EnemyBullet = load("res://GameScene/Bullet/E_Red_Normal.tscn").instantiate()
	add_child(bullet)
	bullet.global_position = Vector2(140, 150)
	bullet.setup(Vector2.DOWN, 20.0, 1.0)
	await get_tree().create_timer(1.0).timeout
	print("[ice] bullet absorbed by ice: ", not is_instance_valid(bullet) or bullet.is_queued_for_deletion())
	_shot(prefix + "_a.png")
	block.melt()
	turret.get_node("FrozenShell").melt()
	await get_tree().create_timer(0.45).timeout
	_shot(prefix + "_b.png")
	await get_tree().create_timer(1.5).timeout
	_shot(prefix + "_c.png")
	print("[ice] block freed: ", not is_instance_valid(block), " turret frozen: ", turret.get_node("FrozenShell").frozen)
	get_tree().quit()
func _shot(path : String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
