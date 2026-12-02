extends Node2D
class_name IceBlock
## 氷塊(Sea Ice Stage)。海に浮かぶ大きな氷で、地面と一緒に流れる。
##   ・敵の弾は、氷塊に当たると消える(氷塊の陰に隠れられる)。敵のレーザーも止まる("beam_blocker")
##   ・イグナイトの焼却範囲(単押し・長押しとも)や、フェニックスのイグナイトレーザーに触れると、溶けて消える
##   ・溶けると、弾が通るようになる(隠れていた場所があらわになる)
## SeaIceGround の GroundLayer の子に置く(IceEvent が置く)。

const TEX : Texture2D = preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Sea Ice Stage/BG/Stage_Base_strip3.png")
## 絵の中の、氷塊(丸い島)の範囲(テクスチャの px)
const REGION := Rect2(83, 1216, 124, 90)

## 絵の拡大率。当たり判定は、絵の四角を少し縮めたもの
@export var pixel_scale : float = 2.0
@export var hit_shrink : float = 0.84

var melted : bool = false
var _sprite : Polygon2D
var _spark_wait : float = 0.0

func _ready() -> void:
	add_to_group("ice_block")
	add_to_group("beam_blocker")
	z_as_relative = false
	z_index = -2 # 地面・地上の敵より手前、空中の敵・弾より奥
	# 氷の部分だけを、丸く切り抜いて描く(まわりの海の色が四角く残らないように)
	_sprite = Polygon2D.new()
	_sprite.texture = TEX
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var half := REGION.size * 0.5
	for i in 28:
		var a := TAU * i / 28.0
		var p := Vector2(cos(a) * half.x * 0.97, sin(a) * half.y * 0.88)
		points.append(p)
		uvs.append(REGION.position + half + p)
	_sprite.polygon = points
	_sprite.uv = uvs
	_sprite.scale = Vector2(pixel_scale, pixel_scale)
	add_child(_sprite)

## 当たり判定の四角(ワールド)
func world_rect() -> Rect2:
	var size := REGION.size * pixel_scale * global_scale.x * hit_shrink
	return Rect2(global_position - size * 0.5, size)

func _physics_process(delta : float) -> void:
	if melted:
		return
	_spark_wait -= delta
	var rect := world_rect()
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal():
			continue
		if rect.has_point(bullet.global_position):
			bullet.queue_free() # 氷に当たって消える
			if _spark_wait <= 0.0:
				_spark_wait = 0.06
				SparkBurst.spawn(get_tree().current_scene, bullet.global_position, 3, Color(0.8, 0.95, 1.0))
	if _is_burned(rect):
		melt()

## イグナイトの焼却範囲か、イグナイトレーザーが、四角に触れているか
func _is_burned(rect : Rect2) -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		var aura = player.get("ignite_aura")
		if aura != null and aura.is_active() and _circle_hits_rect(aura.global_position, aura.current_radius(), rect):
			return true
	for node in get_tree().get_nodes_in_group("beam_blocker"):
		if node is IgniteLaser and rect.intersects((node as IgniteLaser).beam_rect()):
			return true
	return false

static func _circle_hits_rect(center : Vector2, radius : float, rect : Rect2) -> bool:
	var nearest := Vector2(clampf(center.x, rect.position.x, rect.end.x), clampf(center.y, rect.position.y, rect.end.y))
	return nearest.distance_to(center) <= radius

## 溶ける: 小さくなって、水しぶきと氷のかけらを散らして消える
func melt() -> void:
	if melted:
		return
	melted = true
	remove_from_group("beam_blocker")
	remove_from_group("ice_block")
	var tree := get_tree()
	Explosion.spawn(tree, Explosion.WAVE, global_position, 1.6)
	for i in 5:
		SparkBurst.spawn(tree.current_scene, global_position + Vector2(randf_range(-50, 50), randf_range(-35, 35)), 5, Color(0.85, 0.97, 1.0))
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_sprite, "scale", _sprite.scale * 0.55, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(_sprite, "modulate", Color(0.6, 0.85, 1.0, 0.0), 0.9)
	tween.chain().tween_callback(queue_free)

## 敵のレーザーが、氷塊に当たるまでの距離(当たらなければ INF)
func block_distance(origin : Vector2, dir : Vector2, max_len : float) -> float:
	if melted:
		return INF
	var rect := world_rect()
	if rect.has_point(origin):
		return 0.0
	var t_min := 0.0
	var t_max := max_len
	for axis in 2:
		var o := origin[axis]
		var d := dir[axis]
		var lo := rect.position[axis]
		var hi := rect.end[axis]
		if absf(d) < 0.00001:
			if o < lo or o > hi:
				return INF
			continue
		var t1 := (lo - o) / d
		var t2 := (hi - o) / d
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		t_min = maxf(t_min, t1)
		t_max = minf(t_max, t2)
		if t_min > t_max:
			return INF
	return t_min
