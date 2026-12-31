extends Node2D
class_name IgniteLaser
## PHOENIX の MAXイグナイトの「イグナイトレーザー」(フレアのような、燃えさかる極太の光線)。Player が子として作る。
##   ・MAXイグナイトのあいだ、撃つボタンを押していると、砲口から画面の上の端まで、まっすぐ上へ伸びる
##   ・太さは使ったレベルで決まる(Lv1 は細く、Lv5 はかなり太い)
##   ・触れた敵に、続けてダメージを与える(敵の当たり判定(部位も)ごと。貫通する)
##   ・触れた敵弾は、燃えて消える
##   ・敵のレーザー(BeamShooter)とぶつかると、そこで止める("beam_blocker" グループ)
## 見た目はシェーダー(ignite_laser.gdshader)。砲口の光・火の粉は _draw で描く。

const SHADER := preload("res://GameScene/Player/ignite_laser.gdshader")
## 敵の当たり判定のレイヤー(自機の弾が当たるもの)
const ENEMY_MASK : int = 64
## ダメージを与える間隔(秒)
const TICK : float = 0.05

## レベル(1〜5)ごとの、半分の太さ(px)と、毎秒の威力
const HALF_WIDTHS : Array[float] = [5.0, 7.0, 10.5, 14.0, 18.0, 23.0]
const DPS : Array[float] = [0.0, 650.0, 800.0, 950.0, 1100.0, 1300.0]
## 重なりを調べるときに受け取る最大の数。足りないと、どれが返るかが実行ごとに変わる(リプレイがずれる)ので、十分大きくする
const MAX_HITS : int = 512

var player : Player
var muzzle_offset : Vector2 = Vector2(0, -16)

var _level : int = 1
var _active : bool = false
var _alpha : float = 0.0
var _half_width : float = 0.0
var _length : float = 600.0
var _time : float = 0.0
var _tick_wait : float = 0.0
var _beam : Polygon2D
var _mat : ShaderMaterial
var _query := PhysicsShapeQueryParameters2D.new()
var _query_shape := RectangleShape2D.new()
## 火の粉(p 位置(砲口から), v 速さ, life 残り, max)
var _embers : Array = []
var _hit_points : Array[Vector2] = []
var _spark_wait : float = 0.0
## この MAXイグナイトで、敵のレーザーを打ち消したか(実績「焔の一閃」)
var blocked_beam : bool = false

func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 4 # 敵の絵(〜3)より手前、敵の弾(5〜6)より奥(太いレーザーで敵弾が隠れないように)
	add_to_group("beam_blocker")
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_beam = Polygon2D.new()
	_beam.material = _mat
	_beam.texture = _white()
	add_child(_beam)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add # 砲口の光・火の粉も、光として重ねる
	_query.shape = _query_shape
	_query.collision_mask = ENEMY_MASK
	_query.collide_with_areas = true
	_query.collide_with_bodies = false
	visible = false

## 撃ち始める(level = MAXイグナイトで使ったレベル)
func start(level : int) -> void:
	_level = clampi(level, 1, 5)
	_active = true
	blocked_beam = false
	visible = true
	_tick_wait = 0.0
	var camera := StageCamera.of(self)
	if camera:
		camera.shake(3.0 + _level, 0.35)

func stop() -> void:
	_active = false

func is_firing() -> bool:
	return _active and _alpha > 0.05

static var _white_tex : ImageTexture
static func _white() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex

func _muzzle() -> Vector2:
	return player.global_position + muzzle_offset

func _physics_process(delta : float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	_time += delta
	# 撃つボタンを押しているあいだだけ撃つ(被弾のあとの点滅で消えないように、見えているかは見ない)
	var firing := _active and player._is_alive and Input.is_action_pressed("UI_Shoot")
	_alpha = move_toward(_alpha, 1.0 if firing else 0.0, delta * (8.0 if firing else 4.0))
	var target_width : float = HALF_WIDTHS[_level] if firing else HALF_WIDTHS[_level] * 0.4
	_half_width = lerpf(_half_width, target_width, 1.0 - exp(-14.0 * delta))
	if _alpha <= 0.001 and not _active:
		visible = false
		_embers.clear()
		return
	visible = true
	var muzzle := _muzzle()
	global_position = muzzle
	global_rotation = 0.0
	var view := CameraView.visible_rect(self)
	_length = maxf(muzzle.y - view.position.y + 40.0, 10.0)
	_update_shape()
	_update_embers(delta)
	if firing:
		_burn_bullets(muzzle, view)
		_tick_wait -= delta
		if _tick_wait <= 0.0:
			_tick_wait += TICK
			_damage_enemies(muzzle)
	queue_redraw()

## 光線の形: 芯の太さの 1.9 倍の幅(外の光の分)で、砲口から上へ
func _update_shape() -> void:
	var w := _half_width * 1.9
	var flare := 1.0 + 0.08 * sin(_time * 31.0) + 0.05 * sin(_time * 13.0)
	w *= flare
	_beam.polygon = PackedVector2Array([Vector2(-w, -_length), Vector2(w, -_length), Vector2(w, 6.0), Vector2(-w, 6.0)])
	var size := Vector2(_white().get_size())
	_beam.uv = PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), size, Vector2(0, size.y)])
	_mat.set_shader_parameter("intensity", _alpha * (1.0 + 0.15 * float(_level >= 4)))

## 光線に触れた敵弾は、燃えて消える（PHOENIX でもオーラ焼却と同じく払い戻し＆スコアアイテム対象にする）
func _burn_bullets(muzzle : Vector2, view : Rect2) -> void:
	var reach := _half_width + 5.0
	var aura : IgniteAura = player.ignite_aura if is_instance_valid(player) else null
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null:
			continue
		var p := bullet.global_position
		if absf(p.x - muzzle.x) <= reach and p.y <= muzzle.y + 4.0 and p.y >= view.position.y - 20.0:
			if bullet.burn() and is_instance_valid(aura):
				aura.burned.emit(p)

## 光線に重なっている敵の当たり判定(部位も)ごとに、ダメージを与える
func _damage_enemies(muzzle : Vector2) -> void:
	_hit_points.clear()
	_query_shape.size = Vector2(_half_width * 2.0, _length)
	_query.transform = Transform2D(0.0, muzzle + Vector2(0, -_length * 0.5))
	var hits := get_world_2d().direct_space_state.intersect_shape(_query, MAX_HITS)
	var damage := DPS[mini(_level, player.power_level_cap)] * TICK * player.boost_power_scale() * player.max_ignite_level_scale()
	var amount := maxi(roundi(damage), 1)
	# 当たった順番は、実行するたびに変わる(敵を倒す順番で結果が変わらないように、位置の順に並べる)
	var colliders := hits.map(func(hit : Dictionary): return hit.get("collider")).filter(func(node): return node != null)
	for collider in HitOrder.sorted(colliders):
		var area := collider as Hurtbox
		if area == null or not area.monitorable:
			continue
		var enemy := area._owner_enemy()
		var was_alive := is_instance_valid(enemy) and not enemy._is_dead
		area.current_area = null # 弾ではなく、レーザーで受けたダメージ
		area.recieved_damage.emit(amount)
		# 敵のレーザーを打ち消しながら、このレーザーでボスにとどめを刺した
		if blocked_beam and was_alive and is_instance_valid(enemy) and enemy._is_dead and enemy.boss_reach_time >= 0.0:
			Achievements.unlock("flame_flash")
		_hit_points.append(Vector2(muzzle.x + clampf(area.global_position.x - muzzle.x, -_half_width, _half_width), area.global_position.y))
	_spark_wait -= TICK
	if not _hit_points.is_empty() and _spark_wait <= 0.0:
		_spark_wait = 0.08
		for at in _hit_points:
			SparkBurst.spawn(get_tree().current_scene, at, 4, Color(1.0, 0.7, 0.25))

## この光線の範囲(ワールドの四角)。撃っていなければ空の四角(氷を溶かす仕掛けなどが使う)
func beam_rect() -> Rect2:
	if not is_firing():
		return Rect2()
	var muzzle := _muzzle()
	return Rect2(muzzle.x - _half_width, muzzle.y - _length, _half_width * 2.0, _length)

## 敵のレーザーが、この光線(縦の長方形)に当たるまでの距離(当たらなければ INF)
func block_distance(origin : Vector2, dir : Vector2, max_len : float) -> float:
	var d := _block_distance(origin, dir, max_len)
	if d < max_len:
		blocked_beam = true
	return d

func _block_distance(origin : Vector2, dir : Vector2, max_len : float) -> float:
	if not is_firing():
		return INF
	var muzzle := _muzzle()
	var rect := Rect2(muzzle.x - _half_width, muzzle.y - _length, _half_width * 2.0, _length)
	if rect.has_point(origin):
		return 0.0
	# 長方形と半直線の交わり(スラブ法)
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

## 火の粉: 光線のふちから、外へ飛び散りながら昇っていく
func _update_embers(delta : float) -> void:
	if _active:
		var count := 1 + _level
		for i in count:
			if randf() < 0.6:
				var side := -1.0 if randf() < 0.5 else 1.0
				var y := -randf() * minf(_length, 520.0)
				_embers.append({"p": Vector2(side * _half_width * randf_range(0.6, 1.1), y),
					"v": Vector2(side * randf_range(30.0, 110.0), -randf_range(120.0, 320.0)), "life": 0.0, "max": randf_range(0.25, 0.55)})
	for e in _embers:
		e["life"] += delta
		e["p"] += e["v"] * delta
		e["v"] *= 0.97
	_embers = _embers.filter(func(e) -> bool: return e["life"] < e["max"])

func _draw() -> void:
	if _alpha <= 0.001:
		return
	# 砲口の光: 脈打つ光の玉と、横に伸びる光の筋
	var pulse := 1.0 + 0.15 * sin(_time * 37.0)
	var r := (_half_width * 1.5 + 8.0) * pulse
	draw_circle(Vector2.ZERO, r * 1.6, Color(1.0, 0.35, 0.08, 0.35 * _alpha))
	draw_circle(Vector2.ZERO, r, Color(1.0, 0.7, 0.25, 0.7 * _alpha))
	draw_circle(Vector2.ZERO, r * 0.55, Color(1.0, 0.97, 0.85, 0.95 * _alpha))
	var streak := r * 2.6
	draw_line(Vector2(-streak, 0), Vector2(streak, 0), Color(1.0, 0.85, 0.5, 0.6 * _alpha), 2.0)
	# 火の粉
	for e in _embers:
		var k : float = 1.0 - e["life"] / e["max"]
		var p : Vector2 = e["p"]
		var v : Vector2 = e["v"]
		draw_line(p, p - v * 0.03, Color(1.0, 0.55 + 0.4 * k, 0.2, k * _alpha), 2.0)
	# 敵に当たっているところの光
	for at in _hit_points:
		var local := at - global_position
		draw_circle(local, _half_width * 0.9 * pulse, Color(1.0, 0.8, 0.4, 0.5 * _alpha))
