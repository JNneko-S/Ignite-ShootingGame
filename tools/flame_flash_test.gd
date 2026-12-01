extends Node2D
## 開発用: 実績「焔の一閃」の判定を見る。敵のレーザーをイグナイトレーザーで止めてから、レーザーでボスにとどめを刺す
##   godot --path . res://tools/flame_flash_test.tscn -- --keep-window
const PHOENIX := preload("res://player.tscn")
const BOSS := preload("res://GameScene/Enemy/Zako/midboss_big_enm.tscn")

func _ready() -> void:
	DebugTools.used = true # 実績は解除しない(条件を満たしたらログが出る)
	var player : Player = PHOENIX.instantiate()
	add_child(player)
	player.global_position = Vector2(224, 500)
	var boss : Enemy = BOSS.instantiate()
	boss.get_node("MapAnchor").queue_free()
	add_child(boss)
	boss.global_position = Vector2(224, 200)
	boss.boss_reach_time = 0.0 # ボスとして扱う
	var laser := IgniteLaser.new()
	laser.player = player
	add_child(laser)
	await get_tree().physics_frame
	laser.start(5)
	laser._alpha = 1.0
	laser._half_width = 20.0
	laser._length = 480.0
	# 横から来る敵のレーザーを、イグナイトレーザーで止める
	var beam := BeamShooter.new()
	beam.autostart = false
	beam.length = 900.0
	add_child(beam)
	beam.global_position = Vector2(0, 300)
	beam.state = BeamShooter.BeamState.FIRE
	beam._angle = 0.0
	beam._update_cut()
	print("beam cut=%.1f blocked=%s" % [beam.cut_length, laser.blocked_beam])
	# レーザーでとどめ
	boss.hp_component.hp = 1
	laser._damage_enemies(laser._muzzle())
	print("boss dead=%s" % boss._is_dead)
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
