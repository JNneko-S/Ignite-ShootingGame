extends Node2D
## 開発用: 台風が弾の向きを曲げるかを調べる(頭なしで動く)
func _ready() -> void:
	var cam := Camera2D.new()
	cam.position = Vector2(224, 300)
	add_child(cam)
	var ty := Typhoon.new()
	ty.start_active = true
	ty.roam = Vector2.ZERO
	add_child(ty)
	var inside : EnemyBullet = load("res://GameScene/Bullet/E_Red_Normal.tscn").instantiate()
	var outside : EnemyBullet = load("res://GameScene/Bullet/E_Red_Normal.tscn").instantiate()
	add_child(inside)
	add_child(outside)
	await get_tree().physics_frame
	inside.global_position = Vector2(224 - 60, 300)
	inside.setup(Vector2.DOWN, 0.0, 1.0) # その場に止めて、向きの変化だけ見る
	outside.global_position = Vector2(224 + 400, 300)
	outside.setup(Vector2.DOWN, 0.0, 1.0)
	var before_in := inside.direction.angle()
	var before_out := outside.direction.angle()
	await get_tree().create_timer(1.0).timeout
	print("[typhoon] pos=", ty.global_position, " intensity=", ty.intensity, " strength=", ty.strength_at(inside.global_position), " inside_valid=", is_instance_valid(inside), " normal=", inside.is_normal())
	print("[typhoon] inside turned %.1f deg, outside turned %.1f deg" % [rad_to_deg(inside.direction.angle() - before_in), rad_to_deg(outside.direction.angle() - before_out)])
	get_tree().quit()
