extends Node
## 開発用: 敵のレーザー(BeamShooter)が、自機のバリアで止まるかを確かめる(頭なしで動く)
func _ready() -> void:
	var beam := BeamShooter.new()
	beam.autostart = false
	beam.length = 900.0
	add_child(beam)
	beam.global_position = Vector2(240, 0)
	var barrier := BastionBarrier.new()
	add_child(barrier)
	barrier.set_physics_process(false)
	barrier._center = Vector2(240, 400)
	barrier._half_width = 120.0
	barrier._deploy = 1.0
	await get_tree().process_frame
	beam.state = BeamShooter.BeamState.FIRE
	beam._angle = PI / 2.0 # 真下
	beam._update_cut()
	print("straight down: cut=%.1f (expect ~400)" % beam.cut_length)
	beam._angle = deg_to_rad(10.0) # ほぼ右へ: 当たらない
	beam._update_cut()
	print("sideways: cut=%.1f (expect 900)" % beam.cut_length)
	barrier._deploy = 0.1 # 広がる途中は止めない
	beam._angle = PI / 2.0
	beam._update_cut()
	print("not deployed: cut=%.1f (expect 900)" % beam.cut_length)
	barrier.queue_free()
	var p := load("res://player.tscn").instantiate() as Player
	add_child(p)
	p.global_position = Vector2(240, 600)
	var laser := IgniteLaser.new()
	laser.player = p
	add_child(laser)
	laser.set_physics_process(false)
	laser._active = true
	laser._alpha = 1.0
	laser._half_width = 20.0
	laser._length = 500.0
	await get_tree().process_frame
	beam._update_cut()
	print("laser from above: cut=%.1f (expect 84)" % beam.cut_length)
	beam.global_position = Vector2(0, 300)
	beam._angle = 0.0
	beam._update_cut()
	print("laser from side: cut=%.1f (expect 220)" % beam.cut_length)
	get_tree().quit()
