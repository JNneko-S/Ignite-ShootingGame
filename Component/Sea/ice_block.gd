extends Node2D
class_name IceBlock
## 氷塊(Sea Ice Stage)。海に浮かぶ大きな氷で、地面と一緒に流れる。
##   ・敵の弾は、氷塊に当たると消える(氷塊の陰に隠れられる)。敵のレーザーも止まる("beam_blocker")
##   ・ショットを当てると、ひびが入って、Shot HP 分で割れる(ショットは氷に吸われる)
##   ・イグナイトの焼却範囲(単押し・長押しとも)や、フェニックスのイグナイトレーザーに触れると、溶けて消える
##   ・割れる・溶けるとき「氷砕」: まわりの敵弾が凍って砕け散る(弾消し)。消した数に応じて、スコアアイテムが出る。
##     イグナイトで溶かしたときは、範囲が広い(使ったイグナイトのぶん、まとめて弾を消せる)
##   ・弾の多いところでは、氷塊の陰に隠れながら進み、弾が集まったところで割って、一気に消す
## SeaIceGround の GroundLayer の子に置く(IceEvent が置く)。

const TEX : Texture2D = preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Sea Ice Stage/BG/Stage_Base_strip3.png")
## 絵の中の、氷塊(丸い島)の範囲(テクスチャの px)
const REGION := Rect2(83, 1216, 124, 90)

## 絵の拡大率。当たり判定は、絵の四角を少し縮めたもの
@export var pixel_scale : float = 2.0
@export var hit_shrink : float = 0.84

## ショットで割れるまでの硬さ(氷塊の大きさ 1 あたり。氷塊が小さいほど、もろい)
@export var shot_hp : float = 900.0
## 氷砕で弾を消す半径(氷塊の大きさ 1 あたり)。ショットで割ったとき / イグナイトで溶かしたとき
@export var shatter_radius : float = 210.0
@export var ignite_shatter_radius : float = 330.0
## 消した弾 1 発あたりの点
@export var points_per_bullet : int = 1500
## 「雪解けの三つの核」の核か(ThawEvent が立てる)。中に、光る核が見える。三つ溶かすとボーナス
var thaw_core : bool = false
var melted : bool = false
## 残りの硬さ(0 で割れる)
var _hp : float = -1.0
## 0 でなければ、画面に対して、この速さ(px/秒)で流れる(レピドが出す氷山。地面と一緒には流れない)
var screen_drift : Vector2 = Vector2.ZERO
var _screen_pos : Vector2 = Vector2.ZERO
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

## 画面の中の位置(左上が 0,0)に置く。Screen Drift で流すときに使う
func place_on_screen(at : Vector2) -> void:
	_screen_pos = at
	global_position = CameraView.visible_rect(self).position + at

func _physics_process(delta : float) -> void:
	if screen_drift != Vector2.ZERO:
		_screen_pos += screen_drift * delta
		global_position = CameraView.visible_rect(self).position + _screen_pos
	# 画面の下へ流れきったら、消える(溶けていてもいなくても)
	if global_position.y > CameraView.visible_rect(self).end.y + 320.0:
		queue_free()
		return
	if melted:
		return
	_spark_wait -= delta
	var rect := world_rect()
	if _hp < 0.0:
		_hp = shot_hp * scale.x
	_take_shots(rect)
	if melted:
		return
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
		melt(true)

## 自機のショットが、氷に当たった: 吸い込んで、ひびが入る(雪解けの核は、イグナイトでしか溶けない)
func _take_shots(rect : Rect2) -> void:
	if thaw_core:
		return
	for node in get_tree().get_nodes_in_group("player_shot"):
		var shot := node as Bullet
		if shot == null or not is_instance_valid(shot) or shot.is_queued_for_deletion():
			continue
		if not rect.has_point(shot.global_position):
			continue
		_hp -= maxf(float(shot.damage), 1.0)
		shot.queue_free()
		_flash = maxf(_flash, 0.6)
		if _hp <= 0.0:
			melt(false)
			return

## ひびの入り具合(0 = 無傷 〜 1 = 割れる寸前)
func crack_ratio() -> float:
	if _hp < 0.0:
		return 0.0
	return clampf(1.0 - _hp / maxf(shot_hp * scale.x, 1.0), 0.0, 1.0)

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

## 割れる・溶ける: まわりの敵弾を凍らせて砕く(氷砕)。小さくなって、水しぶきと氷のかけらを散らして消える。
## by_ignite: イグナイトで溶かしたとき(範囲が広い)
func melt(by_ignite : bool = true) -> void:
	if melted:
		return
	melted = true
	remove_from_group("beam_blocker")
	remove_from_group("ice_block")
	if thaw_core:
		remove_from_group("thaw_core")
	_shatter((ignite_shatter_radius if by_ignite else shatter_radius) * scale.x)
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

## 氷砕: 半径 radius の中の敵弾が、近いものから順に凍って砕け散る。消した数に応じて、スコアアイテムが出る
func _shatter(radius : float) -> void:
	var tree := get_tree()
	var count := 0
	for node in tree.get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal():
			continue
		var d := bullet.global_position.distance_to(global_position)
		if d > radius:
			continue
		if bullet.vanish(d / radius * 0.3):
			count += 1
	var ring := _ShatterRing.new()
	ring.max_radius = radius
	tree.current_scene.add_child(ring)
	ring.global_position = global_position
	if count > 0:
		var score_system := tree.get_first_node_in_group("score_system") as ScoreSystem
		if score_system:
			score_system.spawn_items(global_position, count * points_per_bullet, clampi(count / 4 + 1, 1, 14), 1.2)
		FloatingText.spawn(tree, global_position + Vector2(0, -30), "SHATTER %d" % count, Color(0.75, 0.97, 1.0), 14)
	var camera := get_viewport().get_camera_2d() as StageCamera
	if camera:
		camera.shake(3.0, 0.25)

## 氷砕の見た目: 白く光る輪が、氷のかけらを散らしながら、すばやく広がって消える
class _ShatterRing extends Node2D:
	var max_radius : float = 200.0
	var _t : float = 0.0
	const LIFE : float = 0.35
	func _ready() -> void:
		z_as_relative = false
		z_index = 6
	func _process(delta : float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
			return
		queue_redraw()
	func _draw() -> void:
		var k := _t / LIFE
		var r := max_radius * (1.0 - pow(1.0 - k, 3.0))
		var a := 1.0 - k
		draw_circle(Vector2.ZERO, r, Color(0.7, 0.95, 1.0, 0.12 * a))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(0.85, 1.0, 1.0, 0.85 * a), 4.0 * a + 1.0)
		draw_arc(Vector2.ZERO, r * 0.9, 0.0, TAU, 64, Color(0.5, 0.85, 1.0, 0.5 * a), 2.0)
		# 氷のかけら(ひし形)が、輪に乗って飛ぶ
		for i in 16:
			var ang := TAU * i / 16.0 + 0.2
			var p := Vector2.from_angle(ang) * r * (0.9 + 0.1 * sin(i * 3.0))
			var s := 5.0 * a + 1.0
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.6, 0), p + Vector2(0, s), p + Vector2(-s * 0.6, 0)]), Color(0.9, 1.0, 1.0, a))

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
		# ショットで入ったひび(硬さが減るほど、増えて、明るく光る)
		var crack_k := block.crack_ratio()
		if crack_k > 0.0:
			var glow := Color(0.85, 1.0, 1.0, 0.5 + 0.5 * crack_k)
			var lines : Array = [
				[Vector2(0, 0), Vector2(-34, -20), Vector2(-58, -12)],
				[Vector2(0, 0), Vector2(30, -26), Vector2(44, -48)],
				[Vector2(0, 0), Vector2(18, 28), Vector2(52, 30)],
				[Vector2(0, 0), Vector2(-20, 30), Vector2(-30, 50)],
				[Vector2(0, 0), Vector2(46, 4), Vector2(70, -6)],
				[Vector2(0, 0), Vector2(-50, 10), Vector2(-74, 26)],
			]
			var shown := ceili(crack_k * lines.size())
			for i in shown:
				draw_polyline(PackedVector2Array(lines[i]), glow, 1.5 + 1.5 * crack_k)
			draw_circle(Vector2.ZERO, 4.0 + 8.0 * crack_k, Color(1.0, 1.0, 1.0, 0.4 * crack_k))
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
