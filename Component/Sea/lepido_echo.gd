extends Node
class_name LepidoEcho
## レピドのカウンター大技「深海のエコー」。ボス(Enemy)の子に置き、同じボスの CounterSpell が始まると動く。
## 緑の波動(エコー)の輪が通ると、画面の敵弾すべて(カウンター弾も)が、海に潜ったり、海から出てきたりする:
##   奇数番目のエコー … 海に潜る(暗い影になって、当たり判定もグレイズもなくなる)
##   偶数番目のエコー … 海から出てくる(当たり判定が戻る)
## 流れ(CYCLE 秒で 1 回。FIELDS 回 = 約 15 秒):
##   1. 潜るエコーと一緒に、画面いっぱいに、間よけできない格子の弾幕(すき間は自機の当たり判定より狭い)が、影で浮かんでくる。
##      格子には、ところどころに穴(安置)がある。前の格子は、エコーが通ると沈んで消える
##   2. 影のあいだに、影をすり抜けて安置へ入る
##   3. 浮かぶエコーが通ると、格子が海から出てくる。安置の中で、左右に揺れる格子についていく
##      (格子は、横は世界に固定。自機を追って横に動くカメラには、ついていかない)
##   4. 次の潜るエコーで、次の格子の安置へ … をくり返す
## 後半: 主砲と副砲の両方から、360度の円(2 列が逆に回って交差する)を撃ち続ける。撃った弾も、エコーで潜ったり浮かんだりする。
## 後半: 格子が沈み、ボスが弾幕(回る円 / 雪の結晶 / 六角形の結晶。エコーのたびに変わる)を撃ち続ける。
##   緑のエコーで潜る・浮かぶを RING_ECHOES 回(11〜15 回のランダム)くり返す。撃たれた弾は、その時のエコーの状態で出てくる
##   (潜るエコーのあとなら影で、浮かぶエコーのあとなら当たり判定ありで)
## 最後: 撃つのをやめて、大きなエコー。通ると、すべての弾が海から出てきて(当たり判定あり)、
##   AIM_TIME 秒だけ自機の方へ向き直り、そのあとはまっすぐ飛ぶ(向き直りが終わってから動けば、よけられる)。

const BLUE : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")
const GREEN : PackedScene = preload("res://GameScene/Bullet/E_Green_Curve.tscn")
## 画面を埋める格子の弾は、黒い弾(イグナイトで焼けない・返せない。BASTION のバリアだけは返せる)
const BLACK : PackedScene = preload("res://GameScene/Bullet/E_Black_Orb.tscn")
## 黒い弾の当たり判定は少し大きい(半径 5.5)ので、ほかの格子の弾(5)と同じになるように小さくする
const BLACK_SCALE : float = 5.0 / 5.5

## 1 回の流れの長さ(秒)・潜ってから浮かぶエコーを出すまで(秒)・くり返す回数
const CYCLE : float = 2.6
const SURFACE_AFTER : float = 1.3
const FIELDS : int = 6
## ふつうのエコーの広がる速さ(px/秒。画面の下まで、0.6 秒くらい)
const ECHO_SPEED : float = 700.0
## 格子の弾の大きさ(倍率。当たり判定の半径 5 → 11)と、HARD 以上での弾の間隔(px)。
## 自機の当たり判定は半径 3 なので、すき間(間隔 - 22)が 6 より狭いと、通れない
const FIELD_BULLET_SCALE : float = 2.2
const FIELD_SPACING : float = 27.0
## 安置(穴)の半径(px。この内側に、格子の弾を置かない)と、数
const POCKET_RADIUS : float = 42.0
const POCKET_COUNT : int = 3
## 安置を置く、自機からの距離(px。近すぎると動かなくてよくなり、遠すぎると届かない)
const POCKET_DIST : Vector2 = Vector2(70.0, 160.0)
## 格子が左右に揺れる幅(px)と周期(秒)
const SWAY_AMP : float = 16.0
const SWAY_PERIOD : float = 2.4
## 後半: 格子が沈んだあと、2 つの向きに回る弾の円を撃ち続け、緑のエコーで潜る・浮かぶを RING_ECHOES 回くり返す。
## エコーの間隔(秒)と広がる速さ(ゆっくり広がって、潜った所と浮かんだ所が、画面に同時にできる)
## 後半のエコーの回数(この間で、毎回ランダム)
const RING_ECHOES : Vector2i = Vector2i(11, 15)
const RING_ECHO_GAP : float = 1.3
const RING_ECHO_SPEED : float = 300.0
## 弾の円を撃つ間隔(秒)・1つの円の弾の数・速さ(難しさの倍率 f で変わる)・1発ごとに円を回す角度(度。2 つの円が逆に回る)
const FIRE_GAP : float = 0.45
const RING_BASE : int = 12
const RING_PER_F : int = 8
const RING_SPEED : float = 90.0
const RING_TURN : float = 9.0
## 後半の弾幕の形(エコーのたびに変わる): 回る円 / 雪の結晶(6 本の枝) / 広がる六角形の結晶
enum Shape { RING, SNOWFLAKE, CRYSTAL }
## 雪の結晶: 1つの枝の弾の速さ(倍率)と、枝分かれ(どの弾から、横へどれだけ)、撃つ間隔(秒)
const FLAKE_ARM : Array[float] = [0.5, 0.66, 0.82, 1.0]
const FLAKE_BRANCH : Array[float] = [0.66, 0.82]
const FLAKE_BRANCH_SIDE : float = 0.2
const FLAKE_GAP : float = 0.85
const FLAKE_TURN : float = 11.0
## 結晶: 六角形の 1 辺の弾の数(外側・内側)、内側の速さ(倍率)、撃つ間隔(秒)
const CRYSTAL_EDGE : int = 4
const CRYSTAL_INNER_EDGE : int = 2
const CRYSTAL_INNER_SPEED : float = 0.6
const CRYSTAL_GAP : float = 0.6
## 撃つのをやめてから、大きなエコーまで(秒)と、大きなエコーの広がる速さ
const QUIET_BEFORE_BIG : float = 0.25
const BIG_ECHO_SPEED : float = 320.0
## 大きなエコーが通った弾: いったん止まりかけ(BRAKE_TIME)、AIM_TIME 秒だけ自機へ向き直り、そのあと加速してまっすぐ飛ぶ
const BRAKE_TIME : float = 0.2
const AIM_TIME : float = 0.8
const AIM_SPEED : Vector2 = Vector2(30.0, 130.0)
const FLY_ACCEL : float = 260.0
## 自機のすぐそばの弾は、向き直らせない(目の前で急に曲がる、理不尽な弾をなくす)
const MERCY_RADIUS : float = 60.0

## 潜った弾の色
const DIVED_COLOR : Color = Color(0.25, 0.95, 0.6, 0.26)
## 潜った黒い弾の色(黒は薄くすると見えなくなるので、赤いふちが分かる濃さにする)
const DIVED_BLACK : Color = Color(1.3, 1.3, 1.3, 0.45)

var _enemy : Enemy
var _spell : CounterSpell
var _attacks : Node
var _run : int = 0
## 今、潜るエコーのあと(新しい弾は、影で出てくる)か
var _submerged : bool = false
## 広がっているエコー
var _echoes : Array[EchoRing] = []
## 大きなエコーで、自機の方へ向き直っている弾: {"b": 弾, "t": 秒, "dir": はじめの向き, "v": はじめの速さ}
var _homing : Array[Dictionary] = []
## 格子の弾: {"b": 弾, "p": 格子の中の位置, "f": 格子の番号}。
## 格子ごとの動き: 番号 → {"amp" 揺れ幅, "w" 角速度, "ph" 始まり, "ox" 出した時の画面の左端(世界), "wp" 横の 1 周, "m" 両端の余り}
var _field : Array[Dictionary] = []
var _sway : Dictionary = {}
var _field_no : int = 0
## この番号より前の格子は、潜るエコーが通ると沈んで消える
var _sink_below : int = 0
var _time : float = 0.0
## いまの格子の安置(画面の中の位置。揺れる前)と、格子の番号(テストで使う)
var last_pockets : Array[Vector2] = []

func _ready() -> void:
	BulletServerHost.require_nodes(get_tree()) # 弾に触る仕掛けがいつも動くので、C++ の弾にしない
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	for child in _enemy.get_children():
		if child is CounterSpell:
			_spell = child
		elif child.get_script() and str(child.get_script().resource_path).ends_with("lepido_attacks.gd"):
			_attacks = child
	if _spell:
		_spell.started.connect(_on_started)
		_spell.finished.connect(_on_finished)

func _factor() -> float:
	return float(_attacks.call("factor")) if _attacks else 1.0

func _alive(id : int) -> bool:
	return id == _run and is_instance_valid(_enemy) and not _enemy._is_dead and _spell.is_active()

func _wait(seconds : float) -> void:
	await get_tree().create_timer(seconds, false).timeout

## 撃つ所・エコーを出す所: 主砲の砲口(LepidoAttacks と同じ)
func _center() -> Vector2:
	return _attacks.call("muzzle") if _attacks else _enemy.global_position + Vector2(0.0, 130.0)

func _view() -> Rect2:
	return CameraView.visible_rect(get_viewport().get_camera_2d())

# ---------------------------------------------------------------- 流れ

func _on_started() -> void:
	_run += 1
	var id := _run
	_submerged = false
	await _wait(_spell.start_delay)
	# 耐久のあいだ、ひと通りの流れをくり返す
	while _alive(id):
		await _sequence(id)
		await _wait(3.6)

func _sequence(id : int) -> void:
	var ring_echoes := randi_range(RING_ECHOES.x, RING_ECHOES.y)
	var n := 1
	for i in FIELDS:
		if not _alive(id):
			return
		_sink_below = _field_no + 1 # いまある格子は、このエコーで沈む
		_spawn_field(_emit_echo(n))
		n += 1
		await _wait(SURFACE_AFTER)
		if not _alive(id):
			return
		_emit_echo(n)
		n += 1
		await _wait(CYCLE - SURFACE_AFTER)
	if not _alive(id):
		return
	# 後半: 格子を沈めて、ボスの弾幕(円・雪の結晶・結晶)。緑のエコーで潜る・浮かぶを ring_echoes 回。形はエコーのたびに変わる
	_sink_below = _field_no + 1
	_emit_echo(n)
	n += 1
	# 後半の弾幕は、主砲と副砲の両方から撃つ360度の円(雪の結晶などの形の弾幕は、ここでは撃たない)
	_core_loop(id)
	_shape = randi() % Shape.size()
	for i in ring_echoes:
		await _wait(RING_ECHO_GAP)
		if not _alive(id):
			return
		_emit_echo(n).speed = RING_ECHO_SPEED
		n += 1
		_shape = (_shape + 1 + randi() % (Shape.size() - 1)) % Shape.size() # 前と違う形
	await _wait(RING_ECHO_GAP * 0.5)
	# 最後: 撃つのをやめて、大きなエコーで、すべての弾を浮かばせて自機狙いにする
	_firing = false
	await _wait(QUIET_BEFORE_BIG)
	if not _alive(id):
		return
	_core_firing = false # 360度の円も、ここで撃つのをやめる
	_emit_echo(0)

var _firing : bool = false
var _shape : int = Shape.RING

## 後半の弾幕を撃ち続ける(形は _shape)。撃った弾は、いまのエコーの状態(潜っている / 浮かんでいる)で出てくる
func _fire_loop(id : int) -> void:
	_firing = true
	var k := 0
	var turn_a := randf() * TAU
	var turn_b := turn_a
	var f := _half_factor()
	var speed := RING_SPEED * sqrt(f)
	while _alive(id) and _firing:
		var a_side := k % 2 == 0
		var gap := FIRE_GAP
		match _shape:
			Shape.RING:
				turn_a += deg_to_rad(RING_TURN) if a_side else 0.0
				turn_b -= 0.0 if a_side else deg_to_rad(RING_TURN)
				_shoot_ring(turn_a if a_side else turn_b, RING_BASE + roundi(RING_PER_F * f), speed, BLUE if a_side else GREEN)
			Shape.SNOWFLAKE:
				turn_a += deg_to_rad(FLAKE_TURN) * (1.0 if a_side else -1.0)
				_shoot_snowflake(turn_a + (0.0 if a_side else PI / 6.0), speed * 1.1)
				gap = FLAKE_GAP
			Shape.CRYSTAL:
				turn_a += deg_to_rad(RING_TURN)
				_shoot_crystal(turn_a * (1.0 if a_side else -1.0), speed * 1.05)
				gap = CRYSTAL_GAP
		k += 1
		await _wait(gap / sqrt(f))

## 撃つ: 船首から dir の向きへ、speed で
func _shoot(scene : PackedScene, dir : Vector2, speed : float) -> void:
	var bullet := _make_bullet(scene, _center() + dir.normalized() * 20.0, false)
	bullet.setup(dir, speed, 1.0)

## 回る円
func _shoot_ring(base : float, count : int, speed : float, scene : PackedScene) -> void:
	for i in count:
		_shoot(scene, Vector2.from_angle(base + TAU * i / count), speed)

## 雪の結晶: 6 本の枝(速さの違う弾が 1 列に並ぶ)と、枝の途中から横へ開く小枝。広がると、雪の結晶の形になる
func _shoot_snowflake(base : float, speed : float) -> void:
	for arm in 6:
		var dir := Vector2.from_angle(base + TAU * arm / 6.0)
		var side := dir.orthogonal()
		for v in FLAKE_ARM:
			_shoot(BLUE, dir, speed * v)
		for v in FLAKE_BRANCH:
			for sgn in [-1.0, 1.0]:
				var vel : Vector2 = dir * speed * v + side * speed * FLAKE_BRANCH_SIDE * sgn
				_shoot(GREEN, vel.normalized(), vel.length())

## 結晶: 六角形の形のまま広がる(外側)と、30 度ずれた小さな六角形(内側)
func _shoot_crystal(base : float, speed : float) -> void:
	for layer in 2:
		var edge := CRYSTAL_EDGE if layer == 0 else CRYSTAL_INNER_EDGE
		var rot := base + (0.0 if layer == 0 else PI / 6.0)
		var v := speed * (1.0 if layer == 0 else CRYSTAL_INNER_SPEED)
		for i in 6:
			var a := Vector2.from_angle(rot + TAU * i / 6.0)
			var b := Vector2.from_angle(rot + TAU * (i + 1) / 6.0)
			for j in edge:
				var vel := a.lerp(b, float(j) / edge) * v
				_shoot(GREEN if layer == 0 else BLUE, vel.normalized(), vel.length())

func _on_finished() -> void:
	_run += 1
	_submerged = false
	_firing = false
	for echo in _echoes:
		if is_instance_valid(echo):
			echo.fade_out()
	_echoes.clear()
	_field.clear()
	_core_firing = false
	# 潜ったままの弾は、もう浮かばない: 消す
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet and bullet.has_meta(&"echo_dived"):
			bullet.vanish(randf() * 0.3, true)


# ---------------------------------------------------------------- 後半の、360度の弾幕

## 潜水艦の2つの砲台(主砲と副砲)に、エコーの核が光る。CORE_CHARGE 秒ためてから、両方の砲台から360度に円の弾を撃ち続ける
## (最後の大きなエコーまで)。すき間のない、ふつうの円(2 列が逆に回って、弾と弾のあいだを通り抜けてよける)。
## 撃った弾は、ほかの弾と同じく、緑のエコーで潜ったり浮かんだりする
const CORE_CHARGE : float = 1.3
## 円を撃つ間隔(秒)・弾の速さ・自機のあたりに届いたときの、1 列の弾どうしの間(px。HARD)
const CORE_GAP : float = 0.7
const CORE_SPEED : float = 95.0
const CORE_SPACING : float = 22.0
## 二列: 1 つの円は 2 列。1 列目は時計回り、2 列目は反時計回りに、円ごと回りながら広がる(離れた弾どうしが交差する)。
## 1 列の弾どうしの間は CORE_SPACING の CORE_ROW_SPREAD 倍(2 列あわせると、少し濃くなる)。回る速さ(度/秒)
const CORE_ROW_SPREAD : float = 2.4
const CORE_SPIN_DEG : float = 16.0
## 回りながら広がる弾: {"b": 弾, "o": 出た所, "th": 角度, "t": 秒, "s": 回る向き(+1 / -1), "v": 速さ, "w": 角速度}
var _core_items : Array[Dictionary] = []

## この大技の後半の難しさ。EASY と NORMAL は、どちらも EASY と NORMAL の間くらい。HARD はそのまま。ANOTHER は少し強い
func _half_factor() -> float:
	var f := _factor()
	if f < 1.0:
		return 0.68
	if f > 1.0:
		return 1.15 if f < 1.5 else 1.3 # ANOTHER / BLACK
	return 1.0

## 撃っているか(最後の大きなエコーの前に、やめる)
var _core_firing : bool = false

## 撃つ砲台(主砲と副砲)の砲口。砲台がなければ、船首
func _core_muzzles() -> Array[Vector2]:
	var list : Array[Vector2] = []
	for name in [&"MainTurret", &"SubTurret"]:
		var turret := _enemy.get_node_or_null(NodePath("Sprite2D/" + name)) as LepidoTurret
		if turret:
			list.append(turret.muzzle())
	if list.is_empty():
		list.append(_center())
	return list

func _core_loop(id : int) -> void:
	_core_firing = true
	var fxs : Array[CoreFx] = []
	for at in _core_muzzles():
		var fx := CoreFx.new()
		fx.global_position = at
		get_tree().current_scene.add_child(fx)
		fxs.append(fx)
	await _wait(CORE_CHARGE)
	var g := _half_factor()
	var speed := CORE_SPEED * sqrt(g)
	# 1 列の弾どうしの間は、自機のあたりに届いたときの幅で決める(EASY・NORMAL は広く、ANOTHER は少し狭く)
	var spacing := CORE_SPACING * CORE_ROW_SPREAD / g
	var spin := deg_to_rad(CORE_SPIN_DEG) * sqrt(g)
	while _alive(id) and _core_firing:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		var muzzles := _core_muzzles()
		for m in muzzles.size():
			var from : Vector2 = muzzles[m]
			if m < fxs.size():
				fxs[m].global_position = from
				fxs[m].pulse()
			var dist := maxf(from.distance_to(player.global_position) if player else 300.0, 160.0)
			var count := clampi(roundi(TAU * dist / spacing), 16, 120)
			var base := randf() * TAU
			for row in 2:
				var sgn := 1.0 if row == 0 else -1.0
				for i in count:
					var th := base + TAU * (i + 0.5 * row) / count
					var dir := Vector2.from_angle(th)
					var bullet := _make_bullet(BLUE if row == 0 else GREEN, from + dir * 20.0, false) # 潜っている時なら、影で出る
					bullet.set_meta(&"echo_core", true)
					bullet.setup(dir, 0.0, 1.0)
					bullet.rotation = dir.angle() + PI / 2.0
					_core_items.append({"b": bullet, "o": from, "th": th, "t": 0.0, "s": sgn, "v": speed, "w": spin})
		await _wait(CORE_GAP / sqrt(g))
	for fx in fxs:
		if is_instance_valid(fx):
			fx.fade()

## 二列の弾を動かす: 外へ広がりながら、1 列目は時計回り・2 列目は反時計回りに、円ごと回る。
## 逆に回る 2 つの円が重なるので、弾は、となりではない、離れた弾と次々に交差していく(編み目のような模様)
func _update_core(delta : float) -> void:
	for item in _core_items:
		var obj : Variant = item["b"]
		if not is_instance_valid(obj):
			item["dead"] = true
			continue
		var bullet := obj as EnemyBullet
		if not bullet.is_normal() or bullet.has_meta(&"echo_aiming"):
			item["dead"] = true
			continue
		item["t"] = float(item["t"]) + delta
		var t : float = item["t"]
		var r := 20.0 + float(item["v"]) * t
		var th := float(item["th"]) + float(item["s"]) * float(item["w"]) * t
		var prev := bullet.global_position
		bullet.global_position = (item["o"] as Vector2) + Vector2.from_angle(th) * r
		var moved := bullet.global_position - prev
		if moved.length() > 0.01:
			bullet.direction = moved.normalized()
			bullet.rotation = moved.angle() + PI / 2.0
		bullet.set_meta(&"core_speed", float(item["v"]))
	_core_items = _core_items.filter(func(it : Dictionary) -> bool: return not it.has("dead"))

## エコーの核の見た目(光る輪。撃つたびに、ふくらむ)
class CoreFx extends Node2D:
	var _t : float = 0.0
	var _kick : float = 0.0
	var _alpha : float = 0.0
	var _fading : bool = false
	func _ready() -> void:
		z_as_relative = false
		z_index = 4
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add
	func pulse() -> void:
		_kick = 1.0
	func fade() -> void:
		_fading = true
	func _process(delta : float) -> void:
		_t += delta
		_kick = maxf(_kick - delta * 4.0, 0.0)
		_alpha = move_toward(_alpha, 0.0 if _fading else 1.0, delta * 2.5)
		if _fading and _alpha <= 0.0:
			queue_free()
			return
		queue_redraw()
	func _draw() -> void:
		var r := 10.0 + 3.0 * sin(_t * 9.0) + 10.0 * _kick
		draw_circle(Vector2.ZERO, r * 2.2, Color(0.3, 1.0, 0.7, 0.12 * _alpha))
		draw_circle(Vector2.ZERO, r, Color(0.6, 1.0, 0.9, 0.5 * _alpha))
		draw_arc(Vector2.ZERO, r * 1.6 + 6.0 * _kick, 0.0, TAU, 32, Color(0.7, 1.0, 0.9, 0.7 * _alpha), 2.0)

# ---------------------------------------------------------------- 格子の弾幕

## 弾を 1 つ出す(速さ 0。動きは、こちらで決める)。潜っている時なら、影で出す
func _make_bullet(scene : PackedScene, at : Vector2, big : bool) -> EnemyBullet:
	var bullet := scene.instantiate() as EnemyBullet
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = at
	bullet.setup(Vector2.DOWN, 0.0, 1.0)
	if big:
		bullet.scale = Vector2.ONE * FIELD_BULLET_SCALE
		# ANOTHER で小さくなった当たり判定を、元に戻す(格子のすき間が、どの難しさでも通れないように)
		if HazardRank.active or HazardRank.small_bullet_hitbox:
			for child in bullet.get_children():
				if child is CollisionShape2D or child is CollisionPolygon2D:
					child.scale /= HazardRank.BULLET_HITBOX_SCALE
		# 揺れて画面の端から出ても、消えないように(格子は、こちらで消す)
		for child in bullet.get_children():
			if child is VisibleOnScreenNotifier2D and child.screen_exited.is_connected(bullet.queue_free):
				child.screen_exited.disconnect(bullet.queue_free)
	if _submerged:
		_dive(bullet, false)
	return bullet

## 間よけできない格子を、影で出す(安置の穴をあけて)。弾は、潜るエコー(echo)の輪が届いたところから浮かんでくる
## (前の格子が沈むのと入れかわりに。古い格子と新しい格子が、画面に重ならない)
func _spawn_field(echo : EchoRing) -> void:
	var view := _view()
	var f := _factor()
	# EASY・NORMAL は、少しだけ間隔を広げる(ぎりぎり間よけできる)。HARD 以上は通れない
	var spacing := FIELD_SPACING / pow(minf(f, 1.0), 0.6)
	var amp := SWAY_AMP * clampf(f, 0.6, 1.5)
	var margin := amp + spacing
	# 格子の横の 1 周ぶん(画面の幅 + 両端の余り。間隔の倍数にして、折り返してもつなぎ目が出ないように)
	var columns := ceili((view.size.x + margin * 2.0) / spacing)
	var period := columns * spacing
	_field_no += 1
	_sway[_field_no] = {"amp": amp, "w": TAU / SWAY_PERIOD * (1.0 if _field_no % 2 == 0 else -1.0), "ph": _time,
		"ox": view.position.x, "wp": period, "m": margin}
	var pockets := _pick_pockets(view)
	last_pockets = pockets
	var row_h := spacing * 0.866
	var rows := int(view.size.y / row_h) + 2
	var shift := randf() * spacing # 毎回、格子の位置を少しずらす
	for r in rows:
		var y := r * row_h + 4.0
		for c in columns:
			var x := -margin + shift + (spacing * 0.5 if r % 2 == 1 else 0.0) + c * spacing
			var p := Vector2(x, y)
			var open := false
			for pocket in pockets:
				var dx := fposmod(p.x - pocket.x + period * 0.5, period) - period * 0.5 # 折り返しも考えた、横の距離
				if Vector2(dx, p.y - pocket.y).length() < POCKET_RADIUS:
					open = true
					break
			if not open:
				echo.pending.append({"p": p, "s": BLACK, "f": _field_no})
	# エコーの中心から遠い順(うしろから取り出すと、近い順)
	var c := echo.global_position - view.position
	echo.pending.sort_custom(func(a : Dictionary, b : Dictionary) -> bool:
		return (a["p"] as Vector2).distance_squared_to(c) > (b["p"] as Vector2).distance_squared_to(c))

## 格子の弾の、いまの位置(世界)。縦は画面と一緒に流れ(スクロール)、横は世界に固定(自機を追うカメラには、ついていかない)。
## 左右に揺れ、画面の外(両端の余り)で、反対側へ折り返す
func _field_pos(p : Vector2, field : int, view : Rect2) -> Vector2:
	var s : Dictionary = _sway[field]
	var dx := float(s["amp"]) * sin((_time - float(s["ph"])) * float(s["w"]))
	var left := view.position.x - float(s["m"])
	var x := left + fposmod(float(s["ox"]) + p.x + dx - left, float(s["wp"]))
	return Vector2(x, view.position.y + p.y)

## いまの格子の安置の位置(世界。テストで使う)
func pocket_positions() -> Array[Vector2]:
	var out : Array[Vector2] = []
	if not _sway.has(_field_no):
		return out
	var view := _view()
	for p in last_pockets:
		out.append(_field_pos(p, _field_no, view))
	return out

## エコーの輪が届いた所に、格子の弾を出す
func _reveal_pending(echo : EchoRing) -> void:
	var view := _view()
	while not echo.pending.is_empty():
		var item : Dictionary = echo.pending.back()
		var at := _field_pos(item["p"], item["f"], view)
		if at.distance_to(echo.global_position) > echo.radius and is_instance_valid(echo) and not echo.done:
			return
		echo.pending.pop_back()
		var bullet := _make_bullet(item["s"], at, true)
		bullet.scale *= BLACK_SCALE
		bullet.force_clash = true
		bullet.set_meta(&"no_clash", true) # 格子が動かすので、火とは押し合わない(すり抜ける)
		bullet.set_meta(&"barrier_ok", true)
		_dive(bullet, false)
		bullet.modulate = DIVED_BLACK # (出した時点の影の色は、黒い弾と分かる前に決まるので、塗り直す)
		_field.append({"b": bullet, "p": item["p"], "f": item["f"]})

## 安置の位置(画面の中)を選ぶ: 自機から近すぎず遠すぎず、画面の下のほう、安置どうしは離す
func _pick_pockets(view : Rect2) -> Array[Vector2]:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var me := (player.global_position - view.position) if player else Vector2(view.size.x * 0.5, view.size.y * 0.8)
	var pockets : Array[Vector2] = []
	var tries := 0
	while pockets.size() < POCKET_COUNT and tries < 80:
		tries += 1
		var p := me + Vector2.from_angle(randf() * TAU) * randf_range(POCKET_DIST.x, POCKET_DIST.y)
		if p.x < 40.0 or p.x > view.size.x - 40.0 or p.y < view.size.y * 0.35 or p.y > view.size.y - 34.0:
			continue
		var ok := true
		for other in pockets:
			if other.distance_to(p) < 100.0:
				ok = false
		if ok:
			pockets.append(p)
	if pockets.is_empty():
		pockets.append(Vector2(clampf(me.x + 90.0 * (1.0 if me.x < view.size.x * 0.5 else -1.0), 40.0, view.size.x - 40.0), clampf(me.y, view.size.y * 0.4, view.size.y - 34.0)))
	return pockets

## 格子の、いまの揺れ(px)
func field_sway() -> float:
	if not _sway.has(_field_no):
		return 0.0
	var s : Dictionary = _sway[_field_no]
	return float(s["amp"]) * sin((_time - float(s["ph"])) * float(s["w"]))

## 格子を動かす(縦は画面と一緒に流れ、横は世界に固定して左右に揺れる)
func _update_field() -> void:
	var view := _view()
	for item in _field:
		var obj : Variant = item["b"]
		if not is_instance_valid(obj) or not (obj as EnemyBullet).is_normal():
			item["dead"] = true
			continue
		(obj as EnemyBullet).global_position = _field_pos(item["p"], item["f"], view)
	_field = _field.filter(func(it : Dictionary) -> bool: return not it.has("dead"))

# ---------------------------------------------------------------- エコー

## n 番目のエコーを出す(奇数: 潜る / 偶数: 浮かぶ / 0: 大きなエコー)
func _emit_echo(n : int) -> EchoRing:
	var echo := EchoRing.new()
	echo.number = n
	echo.speed = BIG_ECHO_SPEED if n == 0 else ECHO_SPEED
	echo.mode = EchoRing.Mode.BIG if n == 0 else (EchoRing.Mode.DIVE if n % 2 == 1 else EchoRing.Mode.SURFACE)
	echo.global_position = _center()
	get_tree().current_scene.add_child(echo)
	_echoes.append(echo)
	_submerged = n % 2 == 1 # これから出る弾は、このエコーと同じ状態で出てくる(大きなエコーのあとは、浮かんだまま)
	var label := "ECHO ・ FINAL" if n == 0 else ("ECHO %d ・ DIVE" % n if n % 2 == 1 else "ECHO %d ・ SURFACE" % n)
	var color := Color(0.6, 1.0, 0.7) if n != 0 else Color(0.85, 1.0, 0.6)
	FloatingText.spawn(get_tree(), _enemy.global_position + Vector2(0, 60), label, color, 12)
	if n == 0:
		ScreenFlash.play(get_tree(), 0.25)
	return echo

func _physics_process(delta : float) -> void:
	_time += delta
	if not _field.is_empty():
		_update_field()
	if not _echoes.is_empty():
		_update_echoes()
	if not _homing.is_empty():
		_update_homing(delta)
	if not _core_items.is_empty():
		_update_core(delta)

## エコーの輪が通った弾を、潜らせる・浮かばせる・自機狙いにする(1つのエコーは、1つの弾に 1 回だけ)
func _update_echoes() -> void:
	for echo in _echoes:
		if is_instance_valid(echo) and not echo.pending.is_empty():
			_reveal_pending(echo)
	_echoes = _echoes.filter(func(e) -> bool: return is_instance_valid(e) and not e.done)
	if _echoes.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var field_of := {}
	for item in _field:
		if is_instance_valid(item["b"]):
			field_of[(item["b"] as Object).get_instance_id()] = item["f"]
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal():
			continue
		var key := bullet.get_instance_id()
		for echo in _echoes: # 古いエコーから順に(新しいエコーの結果が、あとに残る)
			if echo.seen.has(key):
				continue
			if bullet._born_msec > echo.born_msec:
				echo.seen[key] = true # このエコーより後に撃たれた弾には、効かない(撃たれた時のエコーの状態のまま)
				continue
			if bullet.global_position.distance_to(echo.global_position) > echo.radius:
				continue
			echo.seen[key] = true
			match echo.mode:
				EchoRing.Mode.DIVE:
					if int(field_of.get(key, _sink_below)) < _sink_below:
						_sink(bullet) # 前の格子: 沈んで消える
					else:
						_dive(bullet, true)
				EchoRing.Mode.SURFACE:
					_surface(bullet)
				EchoRing.Mode.BIG:
					_surface(bullet)
					if player == null or bullet.global_position.distance_to(player.global_position) > MERCY_RADIUS:
						if bullet.has_meta(&"echo_core") and not bullet.has_meta(&"echo_aiming"):
							bullet.set_meta(&"echo_aiming", true) # 揺れるのをやめて、向き直る
							bullet.speed = float(bullet.get_meta(&"core_speed", 95.0))
						_homing.append({"b": bullet, "t": 0.0, "dir": bullet.direction, "v": bullet.speed})

## 海に潜る: 暗い影になって、自機に当たらず、グレイズもできない(動きは、そのまま)
func _dive(bullet : EnemyBullet, animate : bool) -> void:
	if bullet.has_meta(&"echo_dived"):
		return
	bullet.set_meta(&"echo_dived", true)
	bullet.set_deferred("monitorable", false)
	var dim := DIVED_BLACK if bullet.force_clash else DIVED_COLOR
	if animate:
		var tween := bullet.create_tween()
		tween.tween_property(bullet, "modulate", Color(0.6, 1.6, 1.0, 1.0), 0.06)
		tween.tween_property(bullet, "modulate", dim, 0.22)
	else:
		bullet.modulate = dim

## 前の格子の弾: 潜って、そのまま沈んで消える
func _sink(bullet : EnemyBullet) -> void:
	bullet.set_meta(&"echo_dived", true)
	bullet.remove_from_group("enemy_bullet")
	bullet.set_deferred("monitorable", false)
	var tween := bullet.create_tween()
	tween.tween_property(bullet, "modulate", DIVED_COLOR, 0.12)
	tween.tween_property(bullet, "modulate", Color(DIVED_COLOR, 0.0), 0.3)
	tween.tween_callback(bullet.queue_free)

## 海から出てくる: しぶきのように光って、当たり判定が戻る
func _surface(bullet : EnemyBullet) -> void:
	if not bullet.has_meta(&"echo_dived"):
		return
	bullet.remove_meta(&"echo_dived")
	bullet.set_deferred("monitorable", true)
	var tween := bullet.create_tween()
	tween.tween_property(bullet, "modulate", Color(1.8, 2.2, 1.8, 1.0), 0.05)
	tween.tween_property(bullet, "modulate", Color.WHITE, 0.2)

## 大きなエコーが通った弾: 止まりかけてから、AIM_TIME 秒だけ自機の方へ向き直り、そのあとは加速して、まっすぐ飛ぶ
func _update_homing(delta : float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for item in _homing:
		var obj : Variant = item["b"]
		if not is_instance_valid(obj) or not (obj as EnemyBullet).is_normal():
			item["dead"] = true
			continue
		var bullet := obj as EnemyBullet
		# 格子の弾なら、格子の動きから外す
		for f in _field:
			if f["b"] == bullet:
				f["dead"] = true
		if bullet.has_meta(&"barrier_ok"):
			bullet.remove_meta(&"no_clash") # 格子を離れたら、ふつうの黒い弾(火と押し合う)
		item["t"] = float(item["t"]) + delta
		var t : float = item["t"]
		var start_dir : Vector2 = item["dir"]
		if t < BRAKE_TIME:
			bullet.speed = lerpf(float(item["v"]), AIM_SPEED.x, t / BRAKE_TIME)
			continue
		var k := clampf((t - BRAKE_TIME) / AIM_TIME, 0.0, 1.0)
		if k < 1.0:
			var e := k * k * (3.0 - 2.0 * k)
			var to_player := (player.global_position - bullet.global_position).normalized() if player else start_dir
			var dir := start_dir.slerp(to_player, e) if start_dir.length() > 0.0 and to_player.length() > 0.0 else to_player
			bullet.direction = dir
			bullet.rotation = dir.angle() + PI / 2.0
			bullet.speed = lerpf(AIM_SPEED.x, AIM_SPEED.y, e)
		else:
			# 向きは、もう変えない。まっすぐ加速して飛んでいく
			bullet.accel = FLY_ACCEL
			item["dead"] = true
	_homing = _homing.filter(func(it : Dictionary) -> bool: return not it.has("dead"))

# ---------------------------------------------------------------- エコーの見た目

class EchoRing extends Node2D:
	enum Mode { DIVE, SURFACE, BIG }
	var mode : int = Mode.DIVE
	var number : int = 1
	var radius : float = 10.0
	var speed : float = 240.0
	var done : bool = false
	## もう通った弾(instance id)
	var seen : Dictionary = {}
	## 出した時刻(これより後に生まれた弾には、効かない)
	var born_msec : int = GameClock.msec()
	## これから出す格子の弾(輪が届いたら出す)
	var pending : Array[Dictionary] = []
	var _t : float = 0.0
	var _fade : float = 1.0
	var _fading : bool = false

	func _ready() -> void:
		z_as_relative = false
		z_index = 2

	func fade_out() -> void:
		_fading = true
		done = true

	func _process(delta : float) -> void:
		_t += delta
		radius += speed * delta
		if _fading:
			_fade -= delta * 3.0
			if _fade <= 0.0:
				queue_free()
				return
		if radius > 1500.0:
			done = true
			queue_free()
			return
		queue_redraw()

	## 波打つ輪の点(r: 半径、amp: 揺れの大きさ、waves: 一周の山の数)
	func _wave_points(r : float, amp : float, waves : float, phase : float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 129:
			var a := TAU * i / 128.0
			pts.append(Vector2.from_angle(a) * (r + amp * sin(a * waves + phase)))
		return pts

	## 雪の白い背景でも、暗い海でも見えるように、暗い縁取りの上に、緑の線を引く
	func _line(pts : PackedVector2Array, color : Color, width : float) -> void:
		draw_polyline(pts, Color(0.0, 0.12, 0.08, color.a * 0.55), width + 3.0)
		draw_polyline(pts, color, width)

	func _draw() -> void:
		var fade := clampf(1.0 - (radius - 900.0) / 500.0, 0.0, 1.0) * _fade
		match mode:
			Mode.DIVE:
				# 潜るエコー: 暗めの緑。通ったあとが、うっすら暗くなる(海に沈んだところ)。点線の輪が、内側へ沈んでいく
				draw_arc(Vector2.ZERO, maxf(radius - 22.0, 1.0), 0.0, TAU, 96, Color(0.0, 0.25, 0.18, 0.22 * fade), 40.0)
				for layer in 3:
					var r := radius - layer * 18.0
					if r < 4.0:
						continue
					var segs := 40
					for i in segs:
						if i % 2 == 1:
							continue
						var a0 := TAU * i / segs + _t * 0.5 * (1.0 if layer % 2 == 0 else -1.0)
						var col := Color(0.25, 0.85, 0.5, (0.95 - layer * 0.28) * fade)
						draw_arc(Vector2.ZERO, r, a0, a0 + TAU / segs, 6, Color(0.0, 0.12, 0.08, col.a * 0.55), 7.0 - layer * 1.5)
						draw_arc(Vector2.ZERO, r, a0, a0 + TAU / segs, 6, col, 4.0 - layer * 1.0)
			Mode.SURFACE:
				# 浮かぶエコー: 明るい緑の、波打つ輪(しぶきが立つように)
				draw_arc(Vector2.ZERO, maxf(radius - 18.0, 1.0), 0.0, TAU, 96, Color(0.5, 1.0, 0.6, 0.16 * fade), 32.0)
				for layer in 3:
					var r := radius - layer * 13.0
					if r < 4.0:
						continue
					_line(_wave_points(r, 7.0 - layer * 2.0, 14.0, -_t * 22.0 + layer), Color(0.45, 1.0, 0.55, (1.0 - layer * 0.3) * fade), 4.0 - layer * 1.0)
			Mode.BIG:
				# 大きなエコー: 太く、何重にも鳴りひびく輪
				draw_arc(Vector2.ZERO, maxf(radius - 30.0, 1.0), 0.0, TAU, 128, Color(0.7, 1.0, 0.5, 0.2 * fade), 56.0)
				for layer in 4:
					var r := radius - layer * 20.0
					if r < 4.0:
						continue
					_line(_wave_points(r, 11.0 - layer * 2.0, 20.0, _t * 30.0 - layer * 0.8), Color(0.65, 1.0, 0.45, (1.0 - layer * 0.2) * fade), 6.0 - layer * 1.2)
				_line(_wave_points(radius + 10.0, 0.0, 1.0, 0.0), Color(1.0, 1.0, 0.75, 0.8 * fade), 2.5)
