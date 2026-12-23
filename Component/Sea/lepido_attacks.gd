extends Node
class_name LepidoAttacks
## 全域対応型潜水艦 レピド・コンパスの攻撃(Sea Ice Stage)。ボス(Enemy)の子に置く。レピドは、この3つの攻撃を、1つずつ順番に撃つ
## (ほかの砲台・ShotPattern は撃たない。混ざらないように、1つの攻撃が終わってから、少し休んで、次の攻撃へ)。
##
## ◆ 攻撃1 ソナー
##   ・円状360度に弾を出す。円は何重にも出て、偶数番目の円は時計回り、奇数番目の円は反時計回りに、円ごとまわりながら広がる
##   ・同時に、ソナーの波(波形の輪)を、速く広げる。波が自機に届くと、ソナーの檻ができる:
##       自機のまわりの弾が離れて、自機を囲む円(直径は自機 3 つ分くらい)になる。そのあいだに近づいてきた弾も、円に加わる。
##       円は向かい合わせに 2 か所(縦・横・斜めのどれか)空いていて(ほかは、すき間が自機の当たり判定より狭い)、少しまわってから、中心へ一気に縮む。
##       空いている所から、円の外へ抜ければ、よけられる
## ◆ 攻撃2 台風との連携
##   ・台風を呼び、台風の回る向きと強さから、渦で曲がった弾が自機の今の位置を通る向きを計算して撃つ(渦の両側から挟むように回りこむ)。動けば、よけられる。終わると台風は去る
## ◆ 攻撃3 深海の水圧
##   ・自機を囲む、大きな輪の弾(すき間が2つ)が、ゆっくり狭まってくる。下からは、黒い泡が、ゆっくり浮かび上がる
## ◆ 攻撃4 氷魚雷(第二形態から)
##   ・大きな魚雷を扇に撃ち出す。魚雷はだんだん遅くなり、少しして雪の結晶の形に弾けて、弾をまき散らす
## ◆ 攻撃6 深海の闇(第三形態から。氷山と津波の代わり)
##   ・画面が真っ暗になり、自機のまわりだけ明るい。暗がりに、ゆっくり沈む弾(マリンスノー)を撒く
##   ・潜水艦がサーチライトを10秒くらい左右に振る。自機がライトに入ると、光の中の弾が自機へ集まる(ライトの振れる向きにも流される)。LepidoAbyss が描く
## ◆ 攻撃5 氷山と津波(第三形態から)(今は使っていない)
##   ・画面の上から氷山(IceBlock)が流れてくる。続けて、すき間が1つある弾の横一列(津波)が、何度も押し寄せる。
##     氷山の陰に隠れてもよいし、ショットで割って(氷砕)まわりの弾を消してもよい
## 形態が進むほど、攻撃の種類が増え、ソナーの円も増える(第一形態 1重 → 第二形態 2重 → 第三形態 3重)。
## 形態が変わると、大きなソナーから、やり直す。難しさ(数・速さ)は、難易度で変わる(ANOTHER・BLACK はさらに濃い)。
## 登場して泳ぎ始めるまで(入り江にいるあいだ)は、受けるダメージが 1 になる。

const BLUE : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")
const PINK : PackedScene = preload("res://GameScene/Bullet/E_Pink_Medium.tscn")
const ORB : PackedScene = preload("res://GameScene/Bullet/E_Black_Orb.tscn")

var _enemy : Enemy
var _phase : int = 0
## 円の弾: 世界の中心 c・今の半径 r・角度 th・半径の増える速さ v・角速度 w(rad/秒)・弾
var _ring_bullets : Array[Dictionary] = []
## ソナーに当たって、遠ざかってから自機狙いになる弾
## ソナーの檻(波が自機に届くとできる)。空なら、いまは無い
var _cage : Dictionary = {}
var _waves : Array = []

## 攻撃の順番(形態ごと。最後まで撃ったら、最初のソナーへ戻る)
enum Attack { SONAR, TYPHOON, DEEP, TORPEDO, ICEBERG, ABYSS }
const ORDERS : Array = [
	[Attack.SONAR, Attack.TYPHOON, Attack.DEEP],
	[Attack.SONAR, Attack.TORPEDO, Attack.TYPHOON, Attack.DEEP],
	[Attack.SONAR, Attack.ABYSS, Attack.TORPEDO, Attack.TYPHOON, Attack.DEEP],
]
## 登場の演出のあいだ(泳ぎ始めるまで)、受けるダメージを 1 にしているか
var _entrance_lock : bool = false
var _swam : bool = false
## 次に撃つ攻撃(ORDER の何番目か)。大技で止まっても、続きから
var _turn : int = 0
## 攻撃と攻撃のあいだに休む秒数(難しいほど短い)
const TURN_REST : float = 2.2
## 順番に撃っている流れの番号(形態が変わると増えて、前の流れは止まる)
var _cycle : int = 0
var _running : bool = false
## 次のソナーを、大きなソナーにする(形態が変わったとき)
var _big_next : bool = false

func _ready() -> void:
	BulletServerHost.require_nodes(get_tree()) # 弾に触る仕掛けがいつも動くので、C++ の弾にしない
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
	# 形態が変わったら、いまの攻撃をやめて、大きなソナーからやり直す
	_cycle += 1
	_running = false
	_turn = 0
	_big_next = true
	_dismiss_typhoon()

func _fighting() -> bool:
	if _enemy == null or not is_instance_valid(_enemy) or _enemy._is_dead:
		return false
	for child in _enemy.get_children():
		if child is CounterSpell and (child as CounterSpell).is_active():
			return false # 大技のあいだは、ソナーを止める
	return float(_enemy.get_meta(&"wake", 0.0)) > 0.9 # 入り江から出て、泳いで戦っているあいだだけ

func _process(_delta : float) -> void:
	if _enemy == null or not is_instance_valid(_enemy):
		return
	_update_entrance_lock()
	if not _fighting():
		return
	if not _running:
		_run_cycle()

## 登場の演出(入り江から出て、泳ぎ始めるまで)は、受けるダメージを 1 にする。泳ぎ始めたら、ふつうに戻す
func _update_entrance_lock() -> void:
	if _swam:
		return
	var hp := _enemy.get_node_or_null("HPComponent") as HPComponent
	if hp == null:
		return
	if float(_enemy.get_meta(&"wake", 0.0)) > 0.9:
		_swam = true
		if _entrance_lock:
			hp.damage_lock = false
			_entrance_lock = false
	elif not hp.damage_lock:
		hp.damage_lock = true
		_entrance_lock = true

## 今の形態の、攻撃の順番
func _order() -> Array:
	return ORDERS[clampi(_phase, 0, ORDERS.size() - 1)]

## 攻撃を1つずつ、順番に撃つ(形態が変わる・大技が始まる・倒れると止まる)
func _run_cycle() -> void:
	_running = true
	var id := _cycle
	while _alive(id):
		var order := _order()
		var attack : int = order[_turn % order.size()]
		match attack:
			Attack.SONAR:
				await _sonar_turn(id)
			Attack.TYPHOON:
				await _typhoon_turn(id)
			Attack.DEEP:
				await _deep_turn(id)
			Attack.TORPEDO:
				await _torpedo_turn(id)
			Attack.ICEBERG:
				await _iceberg_turn(id)
			Attack.ABYSS:
				await _abyss_turn(id)
		if not _alive(id):
			break
		_turn = (_turn + 1) % order.size()
		await get_tree().create_timer(TURN_REST / sqrt(factor()), false).timeout
	if id == _cycle:
		_running = false

## この流れを、まだ続けてよいか
func _alive(id : int) -> bool:
	return id == _cycle and is_instance_valid(_enemy) and not _enemy._is_dead and _fighting()

func _physics_process(delta : float) -> void:
	_update_rings(delta)
	_update_waves()
	_update_cage(delta)

# ---------------------------------------------------------------- ソナー

## 弾幕を撃つ所: 主砲(画面の上に近い、いちばん大きな砲塔)の砲口。主砲がなければ、船首のあたり
func _center() -> Vector2:
	var main := _turret(&"MainTurret")
	return main.muzzle() if main else _enemy.global_position + Vector2(0.0, 130.0)

## 胴体に付いた砲塔・ハッチ
func _turret(node_name : StringName) -> LepidoTurret:
	return _enemy.get_node_or_null(NodePath("Sprite2D/" + node_name)) as LepidoTurret

## 主砲の砲口(LepidoEcho などからも使う)
func muzzle() -> Vector2:
	return _center()

## 主砲を撃ったときの反動(弾を出すたびに呼ばれるので、間を空ける)
var _last_kick_msec : int = 0
func _kick_main() -> void:
	var now := GameClock.msec()
	if now - _last_kick_msec < 140:
		return
	_last_kick_msec = now
	var main := _turret(&"MainTurret")
	if main:
		main.kick()

## ソナー: 偶数・奇数で回る向きが逆の円を、SONAR_RINGS 回くらい続けて出す。そのあいだ、WAVE_EVERY 個ごとに、ソナーの波形も出す
## (円をよけながら、波に当たると、まわりの弾が自機狙いに変わる)。形態が変わったときは、大きなソナー(円が多い・濃い)
const SONAR_RINGS : int = 30
const RING_GAP : float = 0.42
const WAVE_EVERY : int = 6

func _sonar_turn(id : int) -> void:
	var f := factor()
	var rings := SONAR_RINGS
	var per_ring := roundi(16.0 * f)
	if _big_next:
		_big_next = false
		rings += 4 if f > 1.2 else 0
		per_ring = roundi(18.0 * f)
	# 形態が進むほど、1回に出る円が増える(内側の円は少し遅く、弾の位置もずらす)。1つの円の弾は、少し減らす
	var layers := clampi(_phase + 1, 1, 3)
	var per_layer := maxi(roundi(per_ring * [1.0, 0.8, 0.7][layers - 1]), 10)
	var speed := 120.0 * (1.0 + 0.12 * (f - 1.0))
	for k in rings:
		if not _alive(id):
			return
		if k % WAVE_EVERY == 0:
			_spawn_wave(_center())
		for layer in layers:
			_spawn_ring(_center(), k + layer, per_layer, speed * (1.0 - 0.17 * layer), TAU * 0.33 * layer / per_layer)
		await get_tree().create_timer(RING_GAP / sqrt(f), false).timeout

## k 番目の円: 全方位に、円の形で出す。偶数番は時計回り、奇数番は反時計回りに、円ごとまわる
func _spawn_ring(center : Vector2, k : int, count : int, speed : float, shift : float = 0.0) -> void:
	var w := deg_to_rad(38.0) * (1.0 if k % 2 == 0 else -1.0)
	var offset := TAU * 0.5 / count * (k % 2) + shift # となりの円と、弾の位置をずらす
	for i in count:
		var bullet := _make_bullet(PINK if k % 2 == 0 else BLUE, center)
		if bullet == null:
			return
		_ring_bullets.append({"b": bullet, "c": center, "r": 24.0, "th": TAU * i / count + offset, "v": speed, "w": w})

func _make_bullet(scene : PackedScene, at : Vector2, kick : bool = true) -> EnemyBullet:
	var bullet := scene.instantiate() as EnemyBullet
	if bullet == null:
		return null
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = at
	bullet.setup(Vector2.DOWN, 0.0, 1.0) # 速さ 0: 動きは、こちらで決める
	if kick:
		_kick_main()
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

## 波が自機に届いたとき(1回だけ)、自機のまわりに、ソナーの檻を作る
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

# ---------------------------------------------------------------- ソナーの檻

## 檻の半径(px。直径は自機 3 つ分くらい)。波が当たったとき、この距離までの弾が檻になる。形を作るあいだは、JOIN までに近づいた弾も加わる
## (広めに集めて、檻の外を空ける。空いている所から抜けた先に、弾が残らないように)
const CAGE_RADIUS : float = 80.0
const CAGE_CATCH : float = 270.0
const CAGE_JOIN : float = 240.0
## 弾が檻の形へ集まる速さ(px/秒。CATCH の端からでも、CAGE_FORM のうちに届く)
const CAGE_GATHER_SPEED : float = 380.0
## 抜けた先の通り道: 空いている所の先、檻の縁からこの距離までに入ってきた弾は、檻がまわっているあいだ、はじけて消える
const CAGE_EXIT_CLEAR : float = 170.0
## 檻ができるまで・できてからまわっている時間(秒)。そのあと中心へ縮む
const CAGE_FORM : float = 0.8
const CAGE_HOLD : float = 0.5
## 檻の弾の間隔(px。弾の当たり判定の直径 10 + 自機の当たり判定の直径 6 より狭いと、抜けられない)
const CAGE_SLOT : float = 14.0
## 空いている所の広さ(度)と、檻がまわる速さ(度/秒)
const CAGE_GAP_DEG : float = 44.0
const CAGE_SPIN_DEG : float = 28.0
## 縮むときの、はじめの速さと加速(中心を通り過ぎて、そのまま飛んでいく)
const CAGE_CLOSE_SPEED : float = 60.0
const CAGE_CLOSE_ACCEL : float = 300.0

func _sonar_hit(player_pos : Vector2) -> void:
	if not _cage.is_empty():
		return # 檻は 1 つずつ
	var fx := CageFx.new()
	fx.global_position = player_pos
	fx.radius = CAGE_RADIUS
	fx.gap_half = deg_to_rad(CAGE_GAP_DEG) * 0.5
	get_tree().current_scene.add_child(fx)
	_cage = {"c": player_pos, "t": 0.0, "gap": _pick_gap(player_pos), "spin": deg_to_rad(CAGE_SPIN_DEG) * (1.0 if randf() < 0.5 else -1.0),
		"items": [], "snapped": false, "fx": fx}
	fx.gap = float(_cage["gap"])
	_cage_catch(CAGE_CATCH)

## 空いている所の向き: 縦・横・斜めの 8 方向から、ランダム。反対側(+180 度)も空く。
## 両方とも抜けた先が画面の外になる向きは、なるべく避ける(行き止まりにならないように)
func _pick_gap(c : Vector2) -> float:
	var view := CameraView.visible_rect(get_viewport().get_camera_2d()).grow(-26.0)
	var ok : Array[float] = []
	for i in 4:
		var a := PI * 0.25 * i
		for side in [a, a + PI]:
			if view.has_point(c + Vector2.from_angle(side) * (CAGE_RADIUS + 60.0)):
				ok.append(a)
				break
	var a2 : float = ok.pick_random() if not ok.is_empty() else PI * 0.25 * randi_range(0, 3)
	return a2 + (PI if randf() < 0.5 else 0.0)

## ang が空いている所(gap と、その反対側)に入っていれば、近い方の端へ寄せる
func _cage_out_of_gap(ang : float, gap : float, half : float) -> float:
	for g in [gap, gap + PI]:
		var diff := angle_difference(g, ang)
		if absf(diff) < half:
			return g + half * (1.0 if diff >= 0.0 else -1.0)
	return ang

## 檻の中心から radius までの弾を、檻に入れる(檻の弾は、こちらで動かす)
func _cage_catch(radius : float) -> void:
	var c : Vector2 = _cage["c"]
	var gap : float = _cage["gap"]
	var half := deg_to_rad(CAGE_GAP_DEG) * 0.5
	var caught := false
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal() or bullet.counter_hp_ratio > 0.0:
			continue
		if bullet.has_meta(&"caged") or bullet.has_meta(&"echo_dived"):
			continue
		var offset := bullet.global_position - c
		if offset.length() > radius:
			continue
		# 円の弾なら、円の動きから外す。ふつうの弾は、動きを止めて、こちらで動かす
		for item in _ring_bullets:
			if item["b"] == bullet:
				item["dead"] = true
				caught = true
		bullet.speed = 0.0
		bullet.accel = 0.0
		bullet._motion.clear()
		bullet._split_in = -1.0
		bullet.set_meta(&"caged", true)
		var ang := offset.angle() if offset.length() > 1.0 else randf() * TAU
		# 空いている所に来る弾は、空いている所の端へ寄せる
		ang = _cage_out_of_gap(ang, gap, half)
		(_cage["items"] as Array).append({"b": bullet, "ang": ang})
	if caught:
		_ring_bullets = _ring_bullets.filter(func(it : Dictionary) -> bool: return not it.has("dead"))

func _update_cage(delta : float) -> void:
	if _cage.is_empty():
		return
	_cage["t"] = float(_cage["t"]) + delta
	var t : float = _cage["t"]
	var c : Vector2 = _cage["c"]
	var items : Array = _cage["items"]
	var fx := _cage["fx"] as CageFx
	items = items.filter(func(it : Dictionary) -> bool: return is_instance_valid(it["b"]) and (it["b"] as EnemyBullet).is_normal())
	_cage["items"] = items
	if t < CAGE_FORM:
		# 1. 離れて、円になる(近づいてきた弾も加わる)
		_cage_catch(CAGE_JOIN)
		items = _cage["items"]
		for item in items:
			var bullet := item["b"] as EnemyBullet
			var target := c + Vector2.from_angle(float(item["ang"])) * CAGE_RADIUS
			bullet.global_position = bullet.global_position.move_toward(target, CAGE_GATHER_SPEED * delta)
		if is_instance_valid(fx):
			fx.alpha = clampf(t / 0.3, 0.0, 1.0)
		return
	if not bool(_cage["snapped"]):
		_cage["snapped"] = true
		_cage_snap()
		items = _cage["items"]
	var spin_t := t - CAGE_FORM
	var turn := float(_cage["spin"]) * spin_t
	if is_instance_valid(fx):
		fx.gap = float(_cage["gap"]) + turn
	if t < CAGE_FORM + CAGE_HOLD:
		# 2. 円になって、まわる(空いている所も一緒にまわる)
		_clear_exits(c, float(_cage["gap"]) + turn)
		var k := clampf(spin_t / 0.15, 0.0, 1.0)
		for item in items:
			var bullet := item["b"] as EnemyBullet
			var target := c + Vector2.from_angle(float(item["ang"]) + turn) * CAGE_RADIUS
			bullet.global_position = bullet.global_position.lerp(target, k)
		return
	# 3. 中心へ一気に縮む(そのまま中心を通り過ぎて、飛んでいく)
	for item in items:
		var bullet := item["b"] as EnemyBullet
		var dir := (c - bullet.global_position).normalized()
		bullet.direction = dir
		bullet.rotation = dir.angle() + PI / 2.0
		bullet.speed = CAGE_CLOSE_SPEED
		bullet.accel = CAGE_CLOSE_ACCEL
		bullet.remove_meta(&"caged")
	if is_instance_valid(fx):
		fx.fade_out()
	_cage = {}

## 檻の形を決める: 空いている所以外を、CAGE_SLOT の間隔の席に分け、弾を近い席へ。余った弾は消し、空いた席には弾を足す
## (弾が少なくても、檻は空いている所以外、抜けられない)
func _cage_snap() -> void:
	var c : Vector2 = _cage["c"]
	var gap : float = _cage["gap"]
	var half := deg_to_rad(CAGE_GAP_DEG) * 0.5
	# 空いている所は 2 つ(gap と反対側)。そのあいだの 2 本の弧に、席を並べる
	var arc := PI - half * 2.0
	var per := maxi(int(arc * CAGE_RADIUS / CAGE_SLOT), 4)
	var count := per * 2
	var slots : Array[float] = []
	for k in 2:
		for i in per:
			slots.append(gap + PI * k + half + arc * (i + 0.5) / per)
	var taken : Array[bool] = []
	taken.resize(count)
	taken.fill(false)
	var kept : Array = []
	for item in _cage["items"]:
		var ang : float = item["ang"]
		var best := -1
		var best_d := INF
		for i in count:
			if taken[i]:
				continue
			var d := absf(angle_difference(ang, slots[i]))
			if d < best_d:
				best_d = d
				best = i
		if best < 0 or best_d > deg_to_rad(40.0):
			(item["b"] as EnemyBullet).vanish() # 余った弾
			continue
		taken[best] = true
		item["ang"] = slots[best]
		kept.append(item)
	# 空いた席に、弾を足す(自機のすぐそばには、出さない)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for i in count:
		if taken[i]:
			continue
		var at := c + Vector2.from_angle(slots[i]) * CAGE_RADIUS
		if player and at.distance_to(player.global_position) < 16.0:
			continue
		var bullet := _make_bullet(PINK if i % 2 == 0 else BLUE, at, false)
		if bullet == null:
			continue
		bullet.set_meta(&"caged", true)
		bullet.modulate = Color(1.6, 1.6, 2.0, 0.0)
		bullet.create_tween().tween_property(bullet, "modulate", Color.WHITE, 0.15)
		kept.append({"b": bullet, "ang": slots[i]})
	_cage["items"] = kept

# ---------------------------------------------------------------- 台風との連携

const TYPHOON_ID : String = "A"
## 台風が入ってくる秒数と、待つ長さの上限
const TYPHOON_APPROACH : float = 2.4
const TYPHOON_WAIT_MAX : float = 4.0

func _typhoon() -> Typhoon:
	for node in get_tree().get_nodes_in_group("typhoon"):
		if node is Typhoon and (node as Typhoon).typhoon_id == TYPHOON_ID:
			return node as Typhoon
	return null

func _dismiss_typhoon() -> void:
	var t := _typhoon()
	if t:
		t.dismiss()

## 台風を呼んで、入ってきたら、渦で曲がって自機へ向かう弾を何度か撃つ。終わったら台風は去る
func _typhoon_turn(id : int) -> void:
	var t := _typhoon()
	if t:
		t.call_in(TYPHOON_APPROACH, _enemy.global_position.x + randf_range(-90.0, 90.0)) # レピドの近くに呼ぶ(自機は追いかけない)
		var waited := 0.0
		while waited < TYPHOON_WAIT_MAX and not t.is_ready():
			if not _alive(id):
				return
			await get_tree().create_timer(0.1, false).timeout
			waited += 0.1
	var f := factor()
	var volleys := 4 + (1 if f > 1.2 else 0)
	for v in volleys:
		if not _alive(id):
			break
		await _typhoon_volley(id, roundi(12.0 * f))
		await get_tree().create_timer(1.5 / sqrt(f), false).timeout
	# 撃った弾が渦に巻かれ終わるまで、少し残してから去る
	if _alive(id):
		await get_tree().create_timer(1.5, false).timeout
	if id == _cycle:
		_dismiss_typhoon()

## 台風の回る向きと強さを読んで、渦に巻かれて曲がった弾が、自機の今の位置を通るように撃つ。
## 渦の右と左の両側から回りこむ向きが見つかれば、両側から挟むように撃つ(自機が動けば、よけられる)。台風がいなければ、自機へ
const SWIRL_SPEED : float = 170.0
const SWIRL_WAVES : int = 7
## 速さの違う流れ(倍率)。速さが違うと曲がり方も違うので、それぞれで向きを計算する(2 本の違う弧で、自機へ回りこむ)
const SWIRL_LAYERS : Array[float] = [1.0, 0.78]
const SWIRL_WAVE_GAP : float = 0.28
## 1つの向きに撃つ扇の、弾どうしの角度(度)
const SWIRL_FAN_STEP : float = 3.5
func _typhoon_volley(id : int, _count : int) -> void:
	var f := factor()
	var speed := SWIRL_SPEED * sqrt(f)
	var fan := 3 + roundi(3.0 * f)
	for wave in SWIRL_WAVES:
		if not _alive(id):
			return
		var player := get_tree().get_first_node_in_group("player") as Node2D
		var target := player.global_position if player else _center() + Vector2.DOWN * 300.0
		var from := _center()
		for layer in SWIRL_LAYERS.size():
			var v := speed * SWIRL_LAYERS[layer]
			for angle in _swirl_aims(from, v, target):
				for i in fan:
					var a : float = angle + deg_to_rad(SWIRL_FAN_STEP) * (i - (fan - 1) * 0.5)
					var bullet := _make_bullet(BLUE if layer == 0 else PINK, from)
					if bullet == null:
						return
					var dir := Vector2.from_angle(a)
					bullet.setup(dir, v, 1.0)
					bullet.rotation = dir.angle() + PI / 2.0
		await get_tree().create_timer(SWIRL_WAVE_GAP, false).timeout

## 渦に巻かれたあと target を通る、撃つ向き(ラジアン)。よい向きを 2 つまで(渦の両側から)。見つからなければ、まっすぐ自機へ
func _swirl_aims(from : Vector2, speed : float, target : Vector2) -> Array[float]:
	var direct := (target - from).angle()
	var t := _typhoon()
	if t == null or not t.is_active() or t.intensity < 0.2:
		return [direct]
	# 自機へ向く向きの左右 100 度を、3 度ずつ調べて、外れる距離が小さくなる所(谷)を探す
	var step := deg_to_rad(3.0)
	var angles : Array[float] = []
	var misses : Array[float] = []
	var a := direct - deg_to_rad(100.0)
	while a <= direct + deg_to_rad(100.0):
		angles.append(a)
		misses.append(_swirl_miss(t, from, a, speed, target))
		a += step
	var found : Array[Dictionary] = []
	for i in range(1, angles.size() - 1):
		if misses[i] <= misses[i - 1] and misses[i] <= misses[i + 1]:
			# 谷のまわりを 0.5 度ずつ調べて、細かく合わせる
			var best := angles[i]
			var best_miss := misses[i]
			for k in range(-6, 7):
				var b := angles[i] + deg_to_rad(0.5 * k)
				var m := _swirl_miss(t, from, b, speed, target)
				if m < best_miss:
					best = b
					best_miss = m
			if best_miss < 20.0:
				found.append({"a": best, "m": best_miss})
	found.sort_custom(func(x : Dictionary, y : Dictionary) -> bool: return float(x["m"]) < float(y["m"]))
	var out : Array[float] = []
	for item in found:
		var ok := true
		for other in out:
			if absf(angle_difference(other, float(item["a"]))) < deg_to_rad(12.0):
				ok = false
		if ok:
			out.append(float(item["a"]))
		if out.size() >= 2:
			break
	if out.is_empty():
		out.append(direct)
	return out

## angle の向きに speed で撃った弾が、台風 t の渦で曲がりながら飛んだとき、target にいちばん近づく距離(px)
## (台風の _physics_process と同じ曲げ方を、先に計算する。台風は今の位置にいるものとする)
func _swirl_miss(t : Typhoon, from : Vector2, angle : float, speed : float, target : Vector2) -> float:
	var pos := from
	var dir := Vector2.from_angle(angle)
	var turn := deg_to_rad(t.swirl_deg) * t.spin_direction()
	var dt := 1.0 / 30.0
	var best := INF
	for i in 120:
		var d := pos.distance_to(t.global_position)
		if d < t.radius:
			dir = dir.rotated(turn * (1.0 - d / t.radius) * t.intensity * dt)
		pos += dir * speed * dt
		best = minf(best, pos.distance_to(target))
		if pos.y > target.y + 80.0:
			break # 自機より下まで行った
	return best

# ---------------------------------------------------------------- 深海の水圧

## 水圧の輪を、何度か続けて出す(輪が狭まりきるまで待ってから、次へ)
func _deep_turn(id : int) -> void:
	var f := factor()
	var times := 3 + (1 if f > 1.2 else 0)
	for i in times:
		if not _alive(id):
			return
		_deep_pressure(f)
		await get_tree().create_timer(3.4 / sqrt(f), false).timeout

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

# ---------------------------------------------------------------- 氷魚雷(第二形態から)

## 大きな魚雷を扇に撃ち出す。だんだん遅くなって、少しして雪の結晶の形に弾ける。何度か続ける
func _torpedo_turn(id : int) -> void:
	var f := factor()
	var salvos := 3 + (1 if f > 1.2 else 0)
	# 魚雷は、胴体の後ろのハッチを開けて、そこから撃つ
	var hatches : Array[LepidoTurret] = []
	for hatch_name in [&"HatchFront", &"HatchRear"]:
		var hatch := _turret(hatch_name)
		if hatch:
			hatch.open()
			hatches.append(hatch)
	await get_tree().create_timer(0.45, false).timeout
	for salvo in salvos:
		if not _alive(id):
			break
		var count := 3 + roundi(2.0 * f) + (1 if _phase >= 2 else 0)
		var player := get_tree().get_first_node_in_group("player") as Node2D
		var from := hatches[salvo % hatches.size()].global_position if not hatches.is_empty() else _center()
		var base := (player.global_position - from).angle() if player else PI / 2.0
		for i in count:
			var spread := (float(i) / maxf(count - 1, 1) - 0.5) * deg_to_rad(80.0)
			var torpedo := _make_bullet(ORB, from)
			if torpedo == null:
				return
			torpedo.scale = Vector2.ONE * 1.5
			var dir := Vector2.from_angle(base + spread + randf_range(-0.05, 0.05))
			torpedo.setup(dir, 150.0, 1.0, -95.0) # だんだん遅くなる
			_burst_later(torpedo, 1.35 + 0.08 * i, f)
		await get_tree().create_timer(2.3 / sqrt(f), false).timeout
	for hatch in hatches:
		if is_instance_valid(hatch):
			hatch.close()

## 魚雷が、少しして雪の結晶の形に弾ける(6方向の枝に、2つずつ)
func _burst_later(torpedo : EnemyBullet, delay : float, f : float) -> void:
	await get_tree().create_timer(delay, false).timeout
	if not is_instance_valid(torpedo) or not torpedo.is_normal():
		return
	var at := torpedo.global_position
	var turn := randf() * TAU
	torpedo.queue_free()
	SparkBurst.spawn(get_tree().current_scene, at, 6, Color(0.8, 0.95, 1.0))
	for arm in 6:
		var ang := turn + TAU * arm / 6.0
		for j in 2:
			var bullet := _make_bullet(BLUE if j == 0 else PINK, at)
			if bullet == null:
				return
			var dir := Vector2.from_angle(ang + (0.0 if j == 0 else 0.18))
			bullet.setup(dir, (95.0 + 35.0 * j) * (0.85 + 0.15 * f), 1.0)
			bullet.rotation = dir.angle() + PI / 2.0

# ---------------------------------------------------------------- 氷山と津波(第三形態から)

## 氷山(IceBlock)を、画面の上から流す。続けて、すき間が1つある弾の横一列(津波)を、何度も押し寄せさせる
func _iceberg_turn(id : int) -> void:
	var f := factor()
	var view := CameraView.visible_rect(_enemy)
	var lanes := [0.2, 0.5, 0.8]
	lanes.shuffle()
	for i in 2:
		var block := IceBlock.new()
		block.scale = Vector2.ONE * 0.62
		block.screen_drift = Vector2(0.0, 52.0)
		get_tree().current_scene.add_child(block)
		block.place_on_screen(Vector2(view.size.x * float(lanes[i]) + randf_range(-20.0, 20.0), -70.0 - 90.0 * i))
	await get_tree().create_timer(1.6, false).timeout
	var walls := 4 + (1 if f > 1.2 else 0)
	var gap_x := view.size.x * randf_range(0.3, 0.7)
	for w in walls:
		if not _alive(id):
			return
		view = CameraView.visible_rect(_enemy)
		gap_x = clampf(gap_x + randf_range(-110.0, 110.0), 50.0, view.size.x - 50.0)
		_tide_wall(view, gap_x, f)
		await get_tree().create_timer(1.5 / sqrt(f), false).timeout

## 津波: 画面の上の端から、横一列の弾が押し寄せる(gap_x のまわりだけ、すき間)
func _tide_wall(view : Rect2, gap_x : float, f : float) -> void:
	var step := 20.0 / clampf(sqrt(f), 0.8, 1.3)
	var gap := 62.0
	var x := 8.0
	while x < view.size.x:
		if absf(x - gap_x) > gap * 0.5:
			var bullet := _make_bullet(BLUE, Vector2(view.position.x + x, view.position.y - 8.0))
			if bullet == null:
				return
			bullet.setup(Vector2.DOWN, 105.0 * (0.85 + 0.15 * f), 1.0)
			bullet.rotation = 0.0
		x += step


# ---------------------------------------------------------------- 深海の闇(第三形態から)

## 画面を暗くして、サーチライトを LIGHT_TIME 秒振る。そのあいだ、ゆっくり沈む弾(マリンスノー)を、扇に撒き続ける
const ABYSS_LIGHT_TIME : float = 10.0
func _abyss_turn(id : int) -> void:
	var abyss := _enemy.get_node_or_null("LepidoAbyss") as LepidoAbyss
	if abyss == null:
		return
	var f := factor()
	abyss.begin()
	await get_tree().create_timer(1.3, false).timeout
	if not _alive(id):
		abyss.finish()
		return
	abyss.set_light(true)
	var t := 0.0
	var gap := 0.5 / sqrt(f)
	var k := 0
	while t < ABYSS_LIGHT_TIME:
		if not _alive(id):
			abyss.finish()
			return
		_marine_snow(f, k)
		k += 1
		await get_tree().create_timer(gap, false).timeout
		t += gap
	abyss.set_light(false)
	await get_tree().create_timer(1.0, false).timeout
	abyss.finish()
	await get_tree().create_timer(0.7, false).timeout

## マリンスノー: 主砲から、下向きの広い扇に、ゆっくり沈む青い弾を撒く(毎回、扇の向きを少しずつずらす)
func _marine_snow(f : float, k : int) -> void:
	var count := roundi(6.0 * f) + 1
	var spread := deg_to_rad(150.0)
	var base := PI / 2.0 + sin(k * 0.7) * deg_to_rad(18.0)
	for i in count:
		var a := base - spread * 0.5 + spread * (float(i) + randf_range(0.2, 0.8)) / count
		var bullet := _make_bullet(BLUE, _center())
		if bullet == null:
			return
		var dir := Vector2.from_angle(a)
		bullet.setup(dir, randf_range(78.0, 104.0) * (0.85 + 0.15 * f), 1.0)
		bullet.rotation = dir.angle() + PI / 2.0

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

# ---------------------------------------------------------------- ソナーの檻の見た目(輪の線と、空いている所の目印)

class CageFx extends Node2D:
	var radius : float = 66.0
	var gap : float = 0.0
	var gap_half : float = 0.4
	var alpha : float = 0.0
	var _fading : bool = false
	var _t : float = 0.0
	func _ready() -> void:
		z_as_relative = false
		z_index = 2
	func fade_out() -> void:
		_fading = true
	func _process(delta : float) -> void:
		_t += delta
		if _fading:
			alpha -= delta * 4.0
			if alpha <= 0.0:
				queue_free()
				return
		queue_redraw()
	func _draw() -> void:
		if alpha <= 0.0:
			return
		# 檻の輪(点線)
		var segs := 18
		var arc := PI - gap_half * 2.0
		for k in 2:
			for i in segs:
				var a0 := gap + PI * k + gap_half + arc * i / segs
				var a1 := a0 + arc / segs * 0.55
				draw_arc(Vector2.ZERO, radius, a0, a1, 3, Color(0.45, 0.95, 1.0, 0.45 * alpha), 1.5)
		# 空いている所(2 つ、向かい合わせ): 明るい弧と、外へ向かう矢印(点滅)
		var blink := 0.6 + 0.4 * sin(_t * 18.0)
		for k in 2:
			var g := gap + PI * k
			draw_arc(Vector2.ZERO, radius, g - gap_half, g + gap_half, 10, Color(1.0, 1.0, 0.7, 0.8 * alpha * blink), 2.5)
			var dir := Vector2.from_angle(g)
			var side := dir.orthogonal()
			var tip := dir * (radius + 22.0)
			var back := dir * (radius + 8.0)
			draw_colored_polygon(PackedVector2Array([tip, back + side * 7.0, back - side * 7.0]), Color(1.0, 1.0, 0.7, 0.75 * alpha * blink))

## 檻の空いている所(gap と反対側)から抜けた先の通り道に入ってきた弾を、消す(抜けた先で、いきなり弾に当たらないように)
func _clear_exits(c : Vector2, gap : float) -> void:
	var half := deg_to_rad(CAGE_GAP_DEG) * 0.5 + deg_to_rad(12.0)
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal() or bullet.has_meta(&"caged") or bullet.counter_hp_ratio > 0.0:
			continue
		var offset := bullet.global_position - c
		var d := offset.length()
		if d < CAGE_RADIUS - 10.0 or d > CAGE_RADIUS + CAGE_EXIT_CLEAR:
			continue
		var ang := offset.angle()
		if absf(angle_difference(ang, gap)) < half or absf(angle_difference(ang, gap + PI)) < half:
			bullet.vanish()
