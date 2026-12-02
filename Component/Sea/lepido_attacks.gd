extends Node
class_name LepidoAttacks
## 巨大潜水艦 レピドの、ソナーと海のギミック弾幕(Sea Ice Stage)。ボス(Enemy)の子に置く。ふつうの弾幕(EnemyShooter の ShotPattern)とは別に動く。
##
## ◆ ソナー(形態が変わるときと、ふだんは定期的に)
##   ・円状360度に弾を出す。円は何重にも出て、偶数番目の円は時計回り、奇数番目の円は反時計回りに、円ごとまわりながら広がる
##   ・同時に、ソナーの波(波形の輪)を、速く広げる。波が自機に届くと、自機の近くにある弾が、一瞬だけ自機から遠ざかり、そのあとイージングで自機狙いに変わって飛んでくる
## ◆ 台風との連携(台風が出ているとき)
##   ・台風の中心へ向けて、まっすぐな弾の束を撃つ。台風に巻き込まれて、弾が大きく曲がり、渦を描いて自機のほうへ流れる
## ◆ 深海の水圧
##   ・自機を囲む、大きな輪の弾(すき間が2つ)が、ゆっくり狭まってくる。下からは、黒い泡が、ゆっくり浮かび上がる
## 難しさ(数・速さ)は、難易度で変わる(ANOTHER・BLACK はさらに濃い)。ふつうの弾幕は、レピドの EnemyShooter の ShotPattern(コンパス・荒波・台風・暴風雨など)。

const BLUE : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")
const PINK : PackedScene = preload("res://GameScene/Bullet/E_Pink_Medium.tscn")
const ORB : PackedScene = preload("res://GameScene/Bullet/E_Black_Orb.tscn")

var _enemy : Enemy
var _phase : int = 0
var _age : float = 0.0
var _next_sonar : float = 4.0
var _next_volley : float = 6.0
var _next_deep : float = 8.0
## 円の弾: 世界の中心 c・今の半径 r・角度 th・半径の増える速さ v・角速度 w(rad/秒)・弾
var _ring_bullets : Array[Dictionary] = []
## ソナーに当たって、遠ざかってから自機狙いになる弾
var _reactions : Array[Dictionary] = []
var _waves : Array = []
var _started_phase : int = -1

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	_connect.call_deferred()

func _connect() -> void:
	for child in _enemy.get_children():
		if child is BossPhaseController:
			child.phase_started.connect(_on_phase)

## 難しさの倍率(EASY 0.55 / NORMAL 0.8 / HARD 1.0 / ANOTHER 1.35 / BLACK 1.7)
func factor() -> float:
	var d := DifficultyTuning.chosen()
	var f : float = [0.55, 0.8, 1.0, 1.35][clampi(d, 0, 3)]
	if HazardRank.active and HazardRank.barrage_tier(true) == HazardRank.Tier.BLACK:
		f = 1.7
	return f

func _on_phase(index : int) -> void:
	_phase = index
	_started_phase = index
	# 形態が変わるときは、新しいギミック「ソナー」を、大きく見せる
	_big_sonar.call_deferred()

func _fighting() -> bool:
	if _enemy == null or not is_instance_valid(_enemy) or _enemy._is_dead:
		return false
	for child in _enemy.get_children():
		if child is CounterSpell and (child as CounterSpell).is_active():
			return false # 大技のあいだは、ソナーを止める
	return float(_enemy.get_meta(&"wake", 0.0)) > 0.9 # 入り江から出て、泳いで戦っているあいだだけ

func _process(delta : float) -> void:
	if _enemy == null or not is_instance_valid(_enemy):
		return
	if not _fighting():
		return
	_age += delta
	var f := factor()
	if _age >= _next_sonar:
		_sonar(SONAR_RINGS, roundi(16.0 * f))
	if _phase >= 1 and not _sonar_busy and _age >= _next_volley and _typhoon_active():
		_next_volley = _age + 7.0 / sqrt(f)
		_typhoon_volley(roundi(12.0 * f))
	if _phase >= 2 and not _sonar_busy and _age >= _next_deep:
		_next_deep = _age + 11.0 / sqrt(f)
		_deep_pressure(f)

func _physics_process(delta : float) -> void:
	_update_rings(delta)
	_update_waves()
	_update_reactions(delta)

# ---------------------------------------------------------------- ソナー

func _center() -> Vector2:
	return _enemy.global_position + Vector2(0.0, 130.0) # 船首のあたりから

## 形態が変わるときの、大きなソナー(円の数は、ふだんと同じく長い)
func _big_sonar() -> void:
	if not is_instance_valid(_enemy):
		return
	_sonar(SONAR_RINGS + (4 if factor() > 1.2 else 0), roundi(18.0 * factor()))

## ソナー: 偶数・奇数で回る向きが逆の円を、SONAR_RINGS 回くらい続けて出す。そのあいだ、WAVE_EVERY 個ごとに、ソナーの波形も出す
## (円をよけながら、波に当たると、まわりの弾が自機狙いに変わる)。終わってから SONAR_REST 秒休んで、次のソナー
const SONAR_RINGS : int = 30
const RING_GAP : float = 0.42
const WAVE_EVERY : int = 6
const SONAR_REST : float = 4.5
var _sonar_busy : bool = false
var _sonar_run : int = 0

func _sonar(rings : int, per_ring : int) -> void:
	if not is_instance_valid(_enemy):
		return
	_sonar_run += 1
	var run := _sonar_run # 形態が変わって新しいソナーが始まったら、前のソナーは止める
	_sonar_busy = true
	_next_sonar = 99999.0
	var f := factor()
	for k in rings:
		if run != _sonar_run or not is_instance_valid(_enemy) or _enemy._is_dead or not _fighting():
			break
		if k % WAVE_EVERY == 0:
			_spawn_wave(_center())
		_spawn_ring(_center(), k, maxi(per_ring, 10), 120.0 * (1.0 + 0.12 * (f - 1.0)))
		await get_tree().create_timer(RING_GAP / sqrt(f), false).timeout
	if run == _sonar_run:
		_sonar_busy = false
		_next_sonar = _age + SONAR_REST / sqrt(f)

## k 番目の円: 全方位に、円の形で出す。偶数番は時計回り、奇数番は反時計回りに、円ごとまわる
func _spawn_ring(center : Vector2, k : int, count : int, speed : float) -> void:
	var w := deg_to_rad(38.0) * (1.0 if k % 2 == 0 else -1.0)
	var offset := TAU * 0.5 / count * (k % 2) # となりの円と、弾の位置をずらす
	for i in count:
		var bullet := _make_bullet(PINK if k % 2 == 0 else BLUE, center)
		if bullet == null:
			return
		_ring_bullets.append({"b": bullet, "c": center, "r": 24.0, "th": TAU * i / count + offset, "v": speed, "w": w})

func _make_bullet(scene : PackedScene, at : Vector2) -> EnemyBullet:
	var bullet := scene.instantiate() as EnemyBullet
	if bullet == null:
		return null
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = at
	bullet.setup(Vector2.DOWN, 0.0, 1.0) # 速さ 0: 動きは、こちらで決める
	return bullet

func _update_rings(delta : float) -> void:
	if _ring_bullets.is_empty():
		return
	var view := CameraView.visible_rect(get_viewport().get_camera_2d()).grow(260.0)
	for item in _ring_bullets:
		var obj : Variant = item["b"]
		if not is_instance_valid(obj):
			item["dead"] = true
			continue
		var bullet := obj as EnemyBullet
		item["r"] = float(item["r"]) + float(item["v"]) * delta
		item["th"] = float(item["th"]) + float(item["w"]) * delta
		var pos : Vector2 = (item["c"] as Vector2) + Vector2.from_angle(float(item["th"])) * float(item["r"])
		bullet.global_position = pos
		if not view.has_point(pos):
			bullet.queue_free()
			item["dead"] = true
	_ring_bullets = _ring_bullets.filter(func(it : Dictionary) -> bool: return not it.has("dead"))

# ---------------------------------------------------------------- ソナーの波

func _spawn_wave(center : Vector2) -> void:
	var wave := SonarWave.new()
	wave.global_position = center
	get_tree().current_scene.add_child(wave)
	_waves.append(wave)

## 波が自機に届いたとき(1回だけ)、自機の近くの弾が、遠ざかってから、自機狙いに変わる
func _update_waves() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_waves = _waves.filter(func(w) -> bool: return is_instance_valid(w))
	if player == null:
		return
	for wave in _waves:
		if wave.hit_player:
			continue
		var d : float = wave.global_position.distance_to(player.global_position)
		if absf(wave.radius - d) < 20.0:
			wave.hit_player = true
			_sonar_hit(player.global_position)

func _sonar_hit(player_pos : Vector2) -> void:
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal():
			continue
		var offset := bullet.global_position - player_pos
		if offset.length() > 150.0 or offset.length() < 1.0:
			continue
		# 円の弾なら、円の動きから外す。ふつうの弾は、動きを止めて、こちらで動かす
		for item in _ring_bullets:
			if item["b"] == bullet:
				item["dead"] = true
		bullet.speed = 0.0
		bullet.accel = 0.0
		bullet._motion.clear()
		bullet._split_in = -1.0
		_reactions.append({"b": bullet, "t": 0.0, "away": offset.normalized()})
	_ring_bullets = _ring_bullets.filter(func(it : Dictionary) -> bool: return not it.has("dead"))

func _update_reactions(delta : float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for item in _reactions:
		var obj : Variant = item["b"]
		if not is_instance_valid(obj):
			item["dead"] = true
			continue
		var bullet := obj as EnemyBullet
		item["t"] = float(item["t"]) + delta
		var t : float = item["t"]
		var away : Vector2 = item["away"]
		var dir := away
		var speed := 0.0
		if t < 0.3:
			speed = lerpf(320.0, 60.0, t / 0.3) # 一瞬だけ、強く遠ざかる
		else:
			var k := clampf((t - 0.3) / 0.75, 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k) # イージング
			var to_player := (player.global_position - bullet.global_position).normalized() if player else away
			dir = away.slerp(to_player, e) if away.length() > 0.0 and to_player.length() > 0.0 else to_player
			speed = lerpf(60.0, 380.0, e * e)
		bullet.direction = dir
		bullet.rotation = dir.angle() + PI / 2.0
		bullet.global_position += dir * speed * delta
		if t > 4.5:
			bullet.speed = 380.0 # そのまま、まっすぐ飛んでいく
			item["dead"] = true
	_reactions = _reactions.filter(func(it : Dictionary) -> bool: return not it.has("dead"))

# ---------------------------------------------------------------- 台風との連携

func _typhoon_active() -> bool:
	for node in get_tree().get_nodes_in_group("typhoon"):
		if node is Typhoon and (node as Typhoon).is_active():
			return true
	return false

## 台風の中心へ向けて、まっすぐな弾の束を撃つ(台風が、弾を渦に巻き込んで曲げる)
func _typhoon_volley(count : int) -> void:
	var targets : Array[Vector2] = []
	for node in get_tree().get_nodes_in_group("typhoon"):
		if node is Typhoon and (node as Typhoon).is_active():
			targets.append((node as Typhoon).global_position)
	for target in targets:
		for wave in 3:
			if not is_instance_valid(_enemy) or _enemy._is_dead:
				return
			var base := (target - _center()).angle()
			for i in count:
				var spread := (float(i) / maxf(count - 1, 1) - 0.5) * 0.5
				var bullet := _make_bullet(BLUE, _center())
				if bullet == null:
					return
				var dir := Vector2.from_angle(base + spread)
				bullet.setup(dir, 190.0, 1.0)
				bullet.rotation = dir.angle() + PI / 2.0
			await get_tree().create_timer(0.35, false).timeout

# ---------------------------------------------------------------- 深海の水圧

func _deep_pressure(f : float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var center := player.global_position
	var count := roundi(34.0 * f)
	var gap_a := randf() * TAU
	for i in count:
		var th := TAU * i / count
		# すき間が2つ(向かい合う位置)
		if absf(angle_difference(th, gap_a)) < 0.34 or absf(angle_difference(th, gap_a + PI)) < 0.34:
			continue
		var bullet := _make_bullet(ORB, center + Vector2.from_angle(th) * 300.0)
		if bullet == null:
			return
		bullet.scale = Vector2.ONE * 1.3
		_ring_bullets.append({"b": bullet, "c": center, "r": 300.0, "th": th, "v": -62.0 * (0.9 + 0.2 * f), "w": deg_to_rad(10.0)})
	# 下から、黒い泡が、ゆっくり浮かび上がる
	var view := CameraView.visible_rect(_enemy)
	for i in roundi(5.0 * f):
		var bullet := _make_bullet(ORB, Vector2(view.position.x + randf() * view.size.x, view.end.y + 14.0))
		if bullet == null:
			return
		bullet.scale = Vector2.ONE * 1.8
		bullet.setup(Vector2.UP, randf_range(55.0, 85.0), 1.0)

# ---------------------------------------------------------------- ソナーの波(見た目と、広がり)

class SonarWave extends Node2D:
	var radius : float = 16.0
	var speed : float = 560.0
	var hit_player : bool = false
	var _t : float = 0.0
	func _ready() -> void:
		z_as_relative = false
		z_index = 2
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add
	func _process(delta : float) -> void:
		_t += delta
		radius += speed * delta
		if radius > 1500.0:
			queue_free()
			return
		queue_redraw()
	func _draw() -> void:
		var fade := clampf(1.0 - radius / 1400.0, 0.0, 1.0)
		# 波形の輪(ピンッと鳴る音の波のように、ぎざぎざの波形が、輪になっている)
		for layer in 3:
			var pts := PackedVector2Array()
			var r := radius - layer * 14.0
			if r < 4.0:
				continue
			for i in 97:
				var a := TAU * i / 96.0
				var amp := (8.0 - layer * 2.5) * sin(a * 18.0 + _t * 26.0 - layer)
				pts.append(Vector2.from_angle(a) * (r + amp))
			draw_polyline(pts, Color(0.45, 0.95, 1.0, (0.55 - layer * 0.15) * fade), 3.0 - layer * 0.7)
		draw_arc(Vector2.ZERO, radius + 6.0, 0.0, TAU, 72, Color(0.9, 1.0, 1.0, 0.25 * fade), 1.5)
