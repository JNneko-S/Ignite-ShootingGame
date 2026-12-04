extends Node2D
class_name CompassBarrier
## COMPASS:32 の弾のバリア(イグナイトの長押しの代わり)。自機(CompassPlayer)の子に置く。
##   ・MAXイグナイトのあいだ、範囲の敵弾を、自機のまわりへ引き寄せ続けて、輪(バリア)にする(そのあいだ自機は無敵)
##   ・範囲は使ったレベルで決まる: Lv1 は自機のすぐまわりだけ(極小)、Lv5 は画面の弾を全部
##   ・集めた弾 PER_LAYER(50)個ごとに、輪が1重になり、1回だけ被弾を防ぐ(最大 MAX_BULLETS(200)個 = 4重)
##   ・集めた弾は、緑のソナーのノイズをまとって小さくなり、そのまま輪になって回る
##   ・被弾すると、外側の輪から1重ずつ、はじけて消える
##   ・集めた数は、MAXイグナイトが終わっても残る(1重に足りない端数も、次に集めた分に足される)


const PER_LAYER : int = 50
const MAX_BULLETS : int = 200
const DOT_COLORS : Array[Color] = [Color(0.55, 0.95, 1.0), Color(0.9, 1.0, 1.0)]

## 弾を集める範囲の半径(px)。MAXイグナイトで使ったレベル(Lv1〜Lv5)の順。Lv1 は自機のすぐまわりだけ。-1 なら画面の弾を全部
@export var radius_by_level : Array[float] = [28.0, 80.0, 150.0, 240.0, -1.0]
## 今の MAXイグナイトで集める範囲(px)。0 未満なら画面全部
var _radius : float = -1.0
## 集まるのにかかる時間(秒)
@export var gather_time : float = 0.4
## いちばん内側の輪の半径と、輪の間隔(px)・回る速さ(度/秒)
@export var ring_radius : float = 28.0
@export var ring_step : float = 8.0
@export var spin_speed : float = 90.0

var player : Player
## 集めた弾の数(0〜MAX_BULLETS)。PER_LAYER 個ごとに1重。端数も残り、次に集めた分に足される
var _stored : int = 0
## MAXイグナイト中で、弾を集め続けているか
var _absorbing : bool = false
## 今のバリアの重ね数(あと何回、被弾を防げるか)
var layers : int:
	get:
		return _stored / PER_LAYER
var _gathering : Array = [] # {"b": 弾, "from": 集め始めの位置, "slot": 輪の中の番号(-1 なら端数)}
## 輪になった弾(輪の中の番号 → 弾)。弾そのものが、自機のまわりを回る
var _ring : Dictionary = {}
## バリアになる弾の見た目: COMPASS の機体と同じ、緑のソナーのノイズ
const SKIN : Material = preload("res://GameScene/Player/compass_sonar_skin.tres")
## 輪になった弾の大きさ(元の弾に対する倍率)
@export var ring_bullet_scale : float = 0.55
var _spin : float = 0.0
var _flash : float = 0.0
var _reach : float = 0.0
## 集める範囲を知らせる、ソナーの波(レピド・コンパスのソナーと同じ、ぎざぎざの波形の輪)。範囲の端まで広がって消える
const WAVE_SPEED : float = 620.0
## 集めた数の表示(「62/100」: 次の1重まで、あと何個か)。ソナー画面風の小さな窓で、自機の右上に出る
const READOUT_FONT : Font = preload("res://Assets/Fonts/DIGITEK.TTF")
const READOUT_OFFSET : Vector2 = Vector2(22.0, -50.0)
const READOUT_SIZE : Vector2 = Vector2(64.0, 26.0)
var _readout_a : float = 0.0
var _readout_hold : float = 0.0
var _readout_flash : float = 0.0
var _readout_hurt : bool = false
var _wave_r : float = 0.0
var _wave_a : float = 0.0
var _wave_t : float = 0.0

func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 7

## MAXイグナイト(長押し)が始まった: ソナーの波を出して、発動中ずっと、範囲の敵弾を集め続ける(end_absorb まで)。
## 範囲は使ったレベル(levels)で決まる(Lv1 は極小、Lv5 は画面全部)
func begin_absorb(levels : int = 5) -> void:
	if player == null:
		return
	_radius = radius_by_level[clampi(levels - 1, 0, radius_by_level.size() - 1)] if not radius_by_level.is_empty() else -1.0
	# ソナーの波は、範囲の端まで広がる(画面全部なら、画面のいちばん遠い角まで)
	var view := CameraView.visible_rect(self)
	_reach = 0.0
	for corner in [view.position, Vector2(view.end.x, view.position.y), view.end, Vector2(view.position.x, view.end.y)]:
		_reach = maxf(_reach, player.global_position.distance_to(corner))
	if _radius >= 0.0:
		_reach = minf(_reach, _radius)
	_wave_r = 16.0
	_wave_a = 1.0
	_absorbing = true
	_readout_hurt = false
	_absorb(true)
	_show_readout()

## MAXイグナイトが終わった: 集めるのをやめる(集めた数は、そのまま残る)
func end_absorb() -> void:
	_absorbing = false

## 集め続けているか(MAXイグナイト中)
func is_absorbing() -> bool:
	return _absorbing

## 範囲(画面の中で、自機から _radius 以内。_radius が負なら画面全部)の敵弾を集める。first なら、ソナーの波が届いてから集まり始める(遠い弾ほど遅れる)。
## 集めた数は、バリアの重ね数の進み具合として残る(端数も、次に集めたときに足される)。MAX_BULLETS より多い弾は消す
func _absorb(first : bool) -> void:
	var center := player.global_position
	var view := CameraView.visible_rect(self).grow(16.0)
	var found : Array = []
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet and bullet.is_normal() and view.has_point(bullet.global_position) \
				and (_radius < 0.0 or bullet.global_position.distance_to(center) <= _radius):
			found.append(bullet)
	if found.is_empty():
		return
	# 近い順(同じ距離なら位置の順。リプレイで、毎回同じ順番になるように)
	found.sort_custom(func(a : EnemyBullet, b : EnemyBullet) -> bool:
		var da := a.global_position.distance_squared_to(center)
		var db := b.global_position.distance_squared_to(center)
		if da != db:
			return da < db
		if a.global_position.x != b.global_position.x:
			return a.global_position.x < b.global_position.x
		return a.global_position.y < b.global_position.y)
	for bullet in found:
		if _stored >= MAX_BULLETS:
			bullet.vanish(0.1) # バリアに入りきらない弾は、消す
			continue
		# 弾を、こちらで動かす(自分では動かず、自機にも当たらない)
		bullet.remove_from_group("enemy_bullet")
		bullet.set_deferred("monitorable", false)
		bullet.set_deferred("monitoring", false)
		bullet.set_physics_process(false)
		_apply_skin(bullet)
		# 波が届いてから、集まり始める(t が 0 になるまで、その場で止まって待つ)。あとから出た弾は、すぐ集まる
		var wait := maxf(bullet.global_position.distance_to(center) - 16.0, 0.0) / WAVE_SPEED if first else 0.0
		_gathering.append({"b": bullet, "from": bullet.global_position, "slot": _stored, "t": -wait / maxf(gather_time, 0.05)})
		_stored += 1 # 守りは、すぐに効く

## 被弾を1回防ぐ。防げたら true。集めた数が PER_LAYER 減る(端数は、そのまま残る)
func take_hit() -> bool:
	if layers <= 0:
		return false
	_stored -= PER_LAYER
	_flash = 1.0
	_readout_hurt = true
	_show_readout()
	# 外側の輪が、はじけて消える(輪の弾も、消える)
	var r := ring_radius + ring_step * layers
	for k in 10:
		var at := global_position + Vector2.from_angle(TAU * k / 10.0) * r
		VanishPuff.spawn(get_tree(), at, DOT_COLORS[0])
	for slot in _ring.keys():
		if int(slot) >= _stored:
			_free_ring_bullet(slot)
	for item in _gathering:
		if int(item["slot"]) >= _stored and is_instance_valid(item["b"]):
			(item["b"] as Node).queue_free() # 集まる途中の弾も、減った分は消える
	return true

## 消す(自機がやられたとき)
func clear() -> void:
	_stored = 0
	_absorbing = false
	for item in _gathering:
		if is_instance_valid(item["b"]):
			(item["b"] as Node).queue_free()
	_gathering.clear()
	_readout_a = 0.0
	_readout_hold = 0.0
	for slot in _ring.keys():
		_free_ring_bullet(slot)
	queue_redraw()

func _free_ring_bullet(slot : int) -> void:
	var node : Variant = _ring.get(slot)
	if is_instance_valid(node):
		(node as Node).queue_free()
	_ring.erase(slot)

## バリアの弾の濃さ(半透明にして、まわりの弾や自機を見やすくする)
@export_range(0.0, 1.0, 0.05) var bullet_alpha : float = 0.45
## バリアの弾の見た目: 機体のノイズより、ずっと強い緑のノイズ(ほぼ緑一色、ざらつきと乱れも強い)
var _skin : ShaderMaterial

func _barrier_skin() -> ShaderMaterial:
	if _skin == null:
		_skin = (SKIN as ShaderMaterial).duplicate() as ShaderMaterial
		_skin.set_shader_parameter("tint", 1.0)
		_skin.set_shader_parameter("noise_amount", 0.8)
		_skin.set_shader_parameter("noise_cells", Vector2(48.0, 48.0))
		_skin.set_shader_parameter("glitch", 1.0)
		_skin.set_shader_parameter("glitch_shift", 0.06)
		_skin.set_shader_parameter("sweep_period", 0.8)
	return _skin

## 弾の絵に、強い緑のソナーのノイズをかけて、半透明にする(弾の中の絵、全部)
func _apply_skin(bullet : Node2D) -> void:
	for child in bullet.find_children("*", "CanvasItem", true, false):
		(child as CanvasItem).material = _barrier_skin()
		(child as CanvasItem).use_parent_material = false
	bullet.modulate = Color(1.0, 1.0, 1.0, bullet_alpha)

func _physics_process(delta : float) -> void:
	if player == null or not is_instance_valid(player):
		return
	global_position = player.global_position
	_spin += deg_to_rad(spin_speed) * delta
	_flash = maxf(_flash - delta * 3.0, 0.0)
	_wave_t += delta
	if _absorbing:
		_absorb(false) # MAXイグナイト中は、出てきた弾も、ずっと集め続ける
	if _wave_a > 0.0:
		_wave_r = minf(_wave_r + WAVE_SPEED * delta, _reach)
		if _wave_r >= _reach:
			_wave_a = maxf(_wave_a - delta * 3.0, 0.0) # 範囲の端で、消える
	# 集めている弾: 輪の位置へ飛んでいき、着いたら輪の点になる
	var shown_before := _readout_count()
	for item in _gathering:
		if not is_instance_valid(item["b"]): # 先に確かめる(消えた弾を型変換すると、エラーになる)
			continue
		var bullet := item["b"] as Node2D
		item["t"] = minf(float(item["t"]) + delta / maxf(gather_time, 0.05), 1.0)
		var t : float = item["t"]
		var slot : int = item["slot"]
		var target := global_position + _slot_offset(slot)
		var s := maxf(t, 0.0) # 波が届くまでは、その場(0)
		var k := 1.0 - (1.0 - s) * (1.0 - s) # 速く飛び出して、ゆっくり収まる
		bullet.global_position = (item["from"] as Vector2).lerp(target, k)
		if not item.has("scale"):
			item["scale"] = bullet.scale
		bullet.scale = (item["scale"] as Vector2).lerp(item["scale"] * ring_bullet_scale, k)
		if t >= 1.0:
			if slot >= _stored:
				VanishPuff.spawn(get_tree(), bullet.global_position, DOT_COLORS[0]) # 集まる途中で被弾して、減った分
				bullet.queue_free()
			else:
				_free_ring_bullet(slot)
				_ring[slot] = bullet # 輪の弾になる
	_gathering = _gathering.filter(func(it : Dictionary) -> bool: return is_instance_valid(it["b"]) and float(it["t"]) < 1.0 and not it["b"].is_queued_for_deletion())
	if _readout_count() / PER_LAYER > shown_before / PER_LAYER:
		_readout_flash = 1.0 # 1重ぶん、たまった
	# 輪の弾: 自機のまわりを回る
	for slot in _ring.keys():
		var node : Variant = _ring[slot]
		if not is_instance_valid(node):
			_ring.erase(slot)
			continue
		(node as Node2D).global_position = global_position + _slot_offset(int(slot))
		(node as Node2D).rotation += delta * 3.0
	_update_readout(delta)
	queue_redraw()

## 輪の中の番号 slot の点の、自機からの位置(内側の輪から順に。輪ごとに逆向きに回る)
func _slot_offset(slot : int) -> Vector2:
	var ring := slot / PER_LAYER
	var index := slot % PER_LAYER
	var turn := _spin * (1.0 if ring % 2 == 0 else -1.0)
	return Vector2.from_angle(TAU * index / PER_LAYER + turn) * (ring_radius + ring_step * ring)

func _draw() -> void:
	if _wave_a > 0.0:
		_draw_wave()
	if _readout_a > 0.0:
		_draw_readout()
	# 輪: 弾そのものが回っている。弾がなくなった所(ステージの切り替えで消えたなど)だけ、点を描く
	var arriving := {}
	for item in _gathering:
		arriving[int(item["slot"])] = true
	for slot in _stored:
		if arriving.has(slot) or _ring.has(slot):
			continue
		var color : Color = DOT_COLORS[slot % 2]
		color.a = 0.85
		if _flash > 0.0:
			color = color.lerp(Color(2.0, 2.0, 2.0), _flash * 0.6)
		draw_circle(_slot_offset(slot), 2.4, color)
	if layers > 0:
		draw_arc(Vector2.ZERO, ring_radius + ring_step * (layers - 1) + 5.0, 0.0, TAU, 64, Color(DOT_COLORS[0], 0.18 + 0.4 * _flash), 2.0)

## ソナーの波(レピド・コンパスのソナーと同じ形): ぎざぎざの波形の輪が 3 重。広がりきった所(集める範囲の端)で消える
func _draw_wave() -> void:
	for layer in 3:
		var r := _wave_r - layer * 14.0
		if r < 4.0:
			continue
		var pts := PackedVector2Array()
		for i in 97:
			var a := TAU * i / 96.0
			var amp := (8.0 - layer * 2.5) * sin(a * 18.0 + _wave_t * 26.0 - layer)
			pts.append(Vector2.from_angle(a) * (r + amp))
		draw_polyline(pts, Color(0.45, 0.95, 1.0, (0.55 - layer * 0.15) * _wave_a), 3.0 - layer * 0.7)
	draw_arc(Vector2.ZERO, _wave_r + 6.0, 0.0, TAU, 72, Color(0.9, 1.0, 1.0, 0.25 * _wave_a), 1.5)
	# 範囲の端(波がそこで止まる)を、うっすら
	draw_arc(Vector2.ZERO, _reach, 0.0, TAU, 96, Color(0.45, 0.95, 1.0, 0.18 * _wave_a), 2.0)

# ---------------------------------------------------------------- 集めた数の表示

## 今の数(輪になった弾の数)
func _readout_count() -> int:
	return clampi(_stored - _gathering.size(), 0, MAX_BULLETS) # 集まる途中の弾は、着いてから数える

## 次の1重までの数(50, 100, 150, 200)。MAX なら 200
func _readout_goal(count : int) -> int:
	return mini((count / PER_LAYER + 1) * PER_LAYER, MAX_BULLETS)

func _show_readout() -> void:
	_readout_a = 1.0
	_readout_hold = 1.4

## 集めている間は出したまま。集め終わったら、少し残って、消える
func _update_readout(delta : float) -> void:
	_readout_flash = maxf(_readout_flash - delta * 3.0, 0.0)
	if _readout_a <= 0.0:
		return
	if not _gathering.is_empty() or _absorbing:
		_readout_hold = 1.4
	elif _readout_hold > 0.0:
		_readout_hold -= delta
	else:
		_readout_a = maxf(_readout_a - delta * 2.5, 0.0)

## ソナー画面風の小さな窓: 暗い緑の地、角の目盛り、走査線、横に流れる光。
## 「62/100」(今の数 / 次の1重まで)と、その下に、重ねた数の目盛り「■■□□」
func _draw_readout() -> void:
	var a := _readout_a
	var green := Color(0.3, 1.0, 0.5)
	var bright := Color(0.8, 1.0, 0.85)
	if _readout_hurt:
		green = green.lerp(Color(1.0, 0.4, 0.35), _flash) # 被弾で1重減ったときは、赤く光る
	var rect := Rect2(READOUT_OFFSET, READOUT_SIZE)
	# 自機から窓へ、細い線
	draw_line(Vector2(8.0, -8.0), rect.position + Vector2(0.0, rect.size.y), Color(green, 0.45 * a), 1.0)
	draw_rect(rect, Color(0.0, 0.08, 0.04, 0.82 * a))
	draw_rect(rect, Color(green, (0.45 + 0.5 * _readout_flash) * a), false, 1.0)
	# 角の目盛り
	var c := Color(bright, 0.9 * a)
	for corner in [rect.position, rect.position + Vector2(rect.size.x, 0.0), rect.end, rect.position + Vector2(0.0, rect.size.y)]:
		var sx := 1.0 if (corner as Vector2).x <= rect.position.x else -1.0
		var sy := 1.0 if (corner as Vector2).y <= rect.position.y else -1.0
		draw_line(corner, corner + Vector2(5.0 * sx, 0.0), c, 1.0)
		draw_line(corner, corner + Vector2(0.0, 5.0 * sy), c, 1.0)
	# 数: 「62」は明るく、「/100」は暗め
	var count := _readout_count()
	var num := str(count)
	var goal := "/%d" % _readout_goal(count)
	var size := 11
	var num_w := READOUT_FONT.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var goal_w := READOUT_FONT.get_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var x := rect.position.x + (rect.size.x - num_w - goal_w) / 2.0
	var base_y := rect.position.y + 14.0
	draw_string(READOUT_FONT, Vector2(x, base_y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(green.lerp(bright, 0.4 + 0.6 * _readout_flash), a))
	draw_string(READOUT_FONT, Vector2(x + num_w + 1.0, base_y), goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(green, 0.65 * a))
	# 重ねた数の目盛り(4マス)
	var pips := MAX_BULLETS / PER_LAYER
	var pw := 10.0
	var px := rect.position.x + (rect.size.x - pips * pw - (pips - 1) * 3.0) / 2.0
	for i in pips:
		var pr := Rect2(Vector2(px + i * (pw + 3.0), rect.position.y + 18.0), Vector2(pw, 3.0))
		if i < count / PER_LAYER:
			draw_rect(pr, Color(green, a))
		else:
			draw_rect(pr, Color(green, 0.4 * a), false, 1.0)
	# 走査線と、横に流れる光
	var y := rect.position.y + 1.0
	while y < rect.end.y:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(0.0, 0.0, 0.0, 0.2 * a), 1.0)
		y += 2.0
	var sweep := rect.position.x + fmod(_wave_t * 70.0, rect.size.x)
	draw_line(Vector2(sweep, rect.position.y + 1.0), Vector2(sweep, rect.end.y - 1.0), Color(bright, 0.3 * a), 1.0)
