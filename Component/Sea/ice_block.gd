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

## 氷漬けの軍団: 溶けると、中から出てくる敵(Payload Scene を Payload Count 体)。空なら、ただの氷塊
@export var payload_scene : PackedScene
@export var payload_count : int = 0
## 「雪解けの三つの核」の核か(ThawEvent が立てる)。中に、光る核が見える。三つ溶かすとボーナス
var thaw_core : bool = false
var melted : bool = false
var _fx : Node2D
var _flash : float = 0.0
var _sprite : Polygon2D
var _spark_wait : float = 0.0

func _ready() -> void:
	add_to_group("ice_block")
	if thaw_core:
		add_to_group("thaw_core")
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
	_fx = _IceFx.new()
	_fx.block = self
	add_child(_fx)

## 当たり判定の四角(ワールド)
func world_rect() -> Rect2:
	var size := REGION.size * pixel_scale * global_scale.x * hit_shrink
	return Rect2(global_position - size * 0.5, size)

func _physics_process(delta : float) -> void:
	# 画面の下へ流れきったら、消える(溶けていてもいなくても)
	if global_position.y > CameraView.visible_rect(self).end.y + 320.0:
		queue_free()
		return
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
			_flash = 1.0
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
	if thaw_core:
		remove_from_group("thaw_core")
	_release_payload()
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

func _process(delta : float) -> void:
	_flash = maxf(_flash - delta * 4.0, 0.0)

## 溶けたとき、氷漬けの軍団を、氷塊の位置から出す(自機を追いかけて飛んでくる)
func _release_payload() -> void:
	if payload_scene == null or payload_count <= 0:
		return
	for i in payload_count:
		var enemy := payload_scene.instantiate() as Enemy
		if enemy == null:
			continue
		get_tree().current_scene.add_child(enemy)
		var spread := (float(i) - (payload_count - 1) * 0.5) * 46.0
		enemy.global_position = global_position + Vector2(spread, randf_range(-20.0, 20.0))
		enemy.set_meta(&"from_ice", true)

## 氷塊の見た目の飾り: 青白い光のふち・きらめき・ひび。中に軍団がいるときは、黒い影が透けて見える
class _IceFx extends Node2D:
	var block : IceBlock
	var _t : float = randf() * 10.0
	func _ready() -> void:
		z_index = 1
	func _process(delta : float) -> void:
		_t += delta
		queue_redraw()
	func _ring(scale_x : float, scale_y : float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var half := IceBlock.REGION.size * 0.5 * block.pixel_scale
		for i in 29:
			var a := TAU * i / 28.0
			pts.append(Vector2(cos(a) * half.x * 0.97 * scale_x, sin(a) * half.y * 0.88 * scale_y))
		return pts
	func _draw() -> void:
		if block == null or block.melted:
			return
		var pulse := 0.5 + 0.5 * sin(_t * 2.6)
		var hit := block._flash
		# 外側の、青白い光(遠くからでも氷塊と分かるように)
		for i in 3:
			var g := 1.06 + i * 0.05
			var ring := _ring(g, g)
			draw_polyline(ring, Color(0.55, 0.9, 1.0, (0.2 + 0.12 * pulse + 0.4 * hit) * (1.0 - i * 0.28)), 5.0 - i * 1.4)
		# 白いふち
		draw_polyline(_ring(1.0, 1.0), Color(0.95, 1.0, 1.0, 0.95), 3.0)
		# 中に軍団がいるときは、黒い影(機体の形)が、うっすら透けて見える
		if block.payload_scene != null and block.payload_count > 0:
			var shadow := Color(0.05, 0.12, 0.2, 0.55)
			for i in block.payload_count:
				var x := (float(i) - (block.payload_count - 1) * 0.5) * 46.0
				draw_colored_polygon(PackedVector2Array([Vector2(x, -18), Vector2(x + 14, 10), Vector2(x + 5, 8), Vector2(x, 20), Vector2(x - 5, 8), Vector2(x - 14, 10)]), shadow)
			draw_polyline(_ring(0.78, 0.74), Color(0.4, 0.85, 1.0, 0.35 + 0.3 * pulse), 2.0) # 「中に何かいる」合図の、内側の輪
		if block.thaw_core:
			# 核: 氷の中心の、脈打つ金色の結晶と、まわりの青い輪(遠くからでも見える)
			var beat := 0.6 + 0.4 * sin(_t * 4.0)
			draw_circle(Vector2.ZERO, 26.0 + 6.0 * beat, Color(1.0, 0.9, 0.45, 0.28 * beat))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -22), Vector2(15, 0), Vector2(0, 22), Vector2(-15, 0)]), Color(1.0, 0.93, 0.55, 0.95))
			draw_polyline(PackedVector2Array([Vector2(0, -22), Vector2(15, 0), Vector2(0, 22), Vector2(-15, 0), Vector2(0, -22)]), Color(1.0, 1.0, 1.0, 1.0), 2.0)
			draw_arc(Vector2.ZERO, 40.0 + 4.0 * beat, _t * 1.5, _t * 1.5 + 4.2, 28, Color(0.5, 0.95, 1.0, 0.9), 3.0)
		# 斜めに走る、光の筋(きらめき)
		var sweep := fposmod(_t * 0.45, 1.6) - 0.3
		var half := IceBlock.REGION.size * 0.5 * block.pixel_scale
		var cx := lerpf(-half.x, half.x, sweep)
		draw_line(Vector2(cx - 18, half.y * 0.7), Vector2(cx + 30, -half.y * 0.7), Color(1.0, 1.0, 1.0, 0.28), 10.0)
		draw_line(Vector2(cx + 8, half.y * 0.7), Vector2(cx + 56, -half.y * 0.7), Color(1.0, 1.0, 1.0, 0.16), 5.0)
		# ひび割れ
		var crack := Color(0.55, 0.78, 0.9, 0.7)
		draw_polyline(PackedVector2Array([Vector2(-60, -30), Vector2(-30, -8), Vector2(-42, 18), Vector2(-14, 38)]), crack, 1.5)
		draw_polyline(PackedVector2Array([Vector2(48, -42), Vector2(26, -20), Vector2(40, 6), Vector2(22, 30)]), crack, 1.5)
		# 小さな氷の粒の光
		for i in 6:
			var a := _t * 0.9 + i * 1.7
			var p := Vector2(cos(a * 0.7 + i) * half.x * 0.7, sin(a * 0.9 + i * 2.0) * half.y * 0.6)
			draw_circle(p, 1.6 + 1.2 * sin(a * 3.0), Color(1.0, 1.0, 1.0, 0.55))
