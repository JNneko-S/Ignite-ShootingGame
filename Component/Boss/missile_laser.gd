extends Node2D
class_name MissileLaser
## ミサイルレーザー(ラスボスの攻撃)。大きなミサイルが、不安定に蛇のようにうねりながら、自機の方へ向きを直しつつ、ぐるぐる回って飛ぶ。
## だんだん遅くなり、途中で爆発すると、そこから自機の方向へレーザー(BeamShooter)が伸びる。
##   ・ミサイル本体にも当たり判定がある(敵の弾と同じ。グレイズはしない)
##   ・爆発の少し前から、赤く点滅する(合図)
##   ・撃ったボスが倒れたら、その場で小さく爆発して消える(レーザーは出さない)
## MissileLaserLauncher が、ボスの砲口が決まった弾幕を撃ち始めたときに出す。

const TEX := preload("res://Assets/Full Shmup Asset Pack/Bullet Pack/Update/Missiles/Massive_Missile_strip17.png")
const FRAMES := 17

## 最初の速さ・最後の速さ(px/秒)と、爆発するまでの時間(秒)
var start_speed : float = 240.0
var end_speed : float = 45.0
var life : float = 2.4
## 自機の方へ向きを直す速さ(度/秒)・蛇のうねりの強さ(度/秒)と速さ(回/秒)・ぐるぐる回る強さ(度/秒。+ で時計回り)
var turn_rate : float = 120.0
var wobble : float = 260.0
var wobble_freq : float = 2.6
var spin : float = 110.0
## レーザー: 予告の時間・撃つ時間(秒)・太さ(px)・色
var beam_warn : float = 0.45
var beam_time : float = 0.75
var beam_width : float = 15.0
var beam_color : Color = Color(1.0, 0.4, 0.15)

var owner_enemy : Enemy
var _heading : float = PI / 2.0
var _age : float = 0.0
var _phase : float = 0.0
var _sprite : Sprite2D
var _hitbox : Hitbox
var _trail : Array[Vector2] = []
var _done : bool = false

## from から、dir の向きへ撃ち出す
static func launch(tree : SceneTree, from : Vector2, dir : Vector2, enemy : Enemy, spin_sign : float = 1.0) -> MissileLaser:
	var m := MissileLaser.new()
	m.owner_enemy = enemy
	m._heading = dir.angle()
	m.spin *= spin_sign
	m.life *= randf_range(0.85, 1.15)
	tree.current_scene.add_child(m)
	m.global_position = from
	return m

func _ready() -> void:
	z_as_relative = false
	z_index = 36
	_phase = randf() * TAU
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.hframes = FRAMES
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2.ONE * 0.85
	add_child(_sprite)
	# 当たり判定(敵の弾と同じ)
	_hitbox = Hitbox.new()
	_hitbox.collision_layer = 32
	_hitbox.collision_mask = 0
	_hitbox.damage = 1
	_hitbox.damage_source_type = Hitbox.DamageSourceType.Enemy
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	_hitbox.add_child(shape)
	add_child(_hitbox)

func _physics_process(delta : float) -> void:
	if _done:
		return
	if not is_instance_valid(owner_enemy) or owner_enemy._is_dead:
		_fizzle()
		return
	_age += delta
	var t := clampf(_age / life, 0.0, 1.0)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		var wanted := angle_difference(_heading, (player.global_position - global_position).angle())
		_heading += clampf(wanted, -1.0, 1.0) * deg_to_rad(turn_rate) * delta
	# 蛇のうねり(不安定に揺れる) + ぐるぐる回る
	_heading += deg_to_rad(wobble * sin(_age * TAU * wobble_freq + _phase) + spin * (1.0 - t)) * delta
	var speed := lerpf(start_speed, end_speed, t * t * (3.0 - 2.0 * t))
	global_position += Vector2.from_angle(_heading) * speed * delta
	_sprite.rotation = _heading - PI / 2.0 # 絵は下向き
	_sprite.frame = int(_age * 22.0) % FRAMES
	# 爆発の前: 赤く点滅する
	if life - _age < 0.45:
		_sprite.modulate = Color(2.2, 0.6, 0.5) if int(_age * 16.0) % 2 == 0 else Color.WHITE
	_trail.append(global_position)
	if _trail.size() > 14:
		_trail.remove_at(0)
	queue_redraw()
	if _age >= life:
		_explode()

## 爆発して、自機の方へレーザーを伸ばす
func _explode() -> void:
	_done = true
	var tree := get_tree()
	_in_front(Explosion.spawn(tree, Explosion.EXPLOSIVE, global_position, 1.5))
	_in_front(Explosion.spawn(tree, Explosion.WAVE, global_position, 1.0))
	var beam := BeamShooter.new()
	beam.autostart = false
	beam.aim_at_player = true
	beam.start_angle_deg = 0.0
	beam.sweep_deg = 0.0
	beam.warn_time = beam_warn
	beam.fire_time = beam_time
	beam.width = beam_width
	beam.length = 900.0
	beam.color = beam_color
	tree.current_scene.add_child(beam)
	beam.global_position = global_position
	beam.start_beam()
	tree.create_timer(beam_warn + beam_time + 0.3, false).timeout.connect(func() -> void:
		if is_instance_valid(beam):
			beam.queue_free())
	queue_free()

## 撃ったボスがいなくなった: 小さく爆発して消える
func _fizzle() -> void:
	_done = true
	_in_front(Explosion.spawn(get_tree(), Explosion.ZAKO, global_position, 1.0))
	queue_free()

## ミサイルの爆発は、ミサイルと同じ高さに出す(ふつうの爆発だと、ボスの機体の下に隠れる)
func _in_front(effect : Node2D) -> void:
	if effect:
		effect.z_as_relative = false
		effect.z_index = z_index

func _draw() -> void:
	# 噴射の光(ミサイルの後ろ)。弾の中でも見分けやすいように
	if not _done:
		var back := -Vector2.from_angle(_heading) * 22.0
		var flick := 0.8 + 0.3 * sin(_age * 50.0)
		draw_circle(back, 11.0 * flick, Color(1.0, 0.45, 0.1, 0.45))
		draw_circle(back, 6.0 * flick, Color(1.0, 0.9, 0.5, 0.85))
	# 煙の尾
	for i in range(1, _trail.size()):
		var k := float(i) / _trail.size()
		draw_line(_trail[i - 1] - global_position, _trail[i] - global_position, Color(1.0, 0.6, 0.3, 0.35 * k), 2.0 + 4.0 * k)
