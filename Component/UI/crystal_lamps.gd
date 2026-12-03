extends Control
class_name CrystalLamps
## 画面の左上(残機の下)に並ぶ、クリスタルのランプ。GameManager の UI に置く。
##   ・ノーミスランプ    : このステージでまだ死んでいなければ、澄んで光っている。中に自機の影が入っている。
##                        死ぬと、ひびが入って割れるように光ってから、くすんだ灰色になる
##   ・ノーダメージランプ: このステージでまだ一度も被弾していなければ、金色に光っている。中に星の印。
##                        被弾すると(死ななくても)、同じように割れて灰色になる
##   ・ANOTHER ランプ    : ANOTHER のときだけ出る。ハザードランクが上がるほど、クリスタルが段々と濁っていく
##                        (黒い弾幕・ANOTHER の弾幕に入るランクを越えると、ひと揺れして知らせる)
## 絵は全てコードで描く(六角形のクリスタル)。Horizontal なら横に並べる(UI の OLD STYLE)。

## 未設定なら、シーンのルート(GameManager)を使う
@export var game_manager : GameManager
## 自機の影に使う絵。機体選択を通って出撃したときは、選んだ機体の絵に変わる
@export var ship_icon : Texture2D = preload("res://Assets/PHOENIX.png")
## クリスタルの半径(px)と、ランプの間隔(px)
@export var radius : float = 8.0
@export var spacing : float = 21.0
## true なら横に並べる(false なら縦)
@export var horizontal : bool = false

const RIM := Color(0.08, 0.05, 0.05, 0.95)
const RED_RIM := Color(0.85, 0.16, 0.07)
## ノーミス: 澄んだクリスタル(上・下の色)
const CLEAR_TOP := Color(1.0, 0.97, 0.94)
const CLEAR_BOTTOM := Color(1.0, 0.45, 0.3)
## ノーダメージ: 金色のクリスタル
const GOLD_TOP := Color(1.0, 0.98, 0.84)
const GOLD_BOTTOM := Color(1.0, 0.7, 0.18)
## 逃したクリスタル
const DEAD_TOP := Color(0.42, 0.4, 0.4)
const DEAD_BOTTOM := Color(0.18, 0.16, 0.17)
## ANOTHER のランプ(澄んでいるとき → 濁りきったとき)
const ANOTHER_CLEAR_TOP := Color(0.92, 0.98, 1.0)
const ANOTHER_CLEAR_BOTTOM := Color(0.55, 0.75, 1.0)
const ANOTHER_MURKY_TOP := Color(0.32, 0.22, 0.36)
const ANOTHER_MURKY_BOTTOM := Color(0.06, 0.03, 0.08)

enum Emblem { SHIP, STAR }

var _time : float = 0.0
var _no_miss : bool = true
var _no_damage : bool = true
## 割れたときの光(1 → 0)
var _miss_flash : float = 0.0
var _damage_flash : float = 0.0
## ANOTHER: いま表示している濁り(0〜1。ランクの値に、ゆっくり追いつく)
var _murk : float = 0.0
var _rank_step : int = 0
var _pulse : float = 0.0
var _cracks : Array = []

func _enter_tree() -> void:
	add_to_group("hud")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if game_manager == null:
		game_manager = owner as GameManager
	if game_manager == null:
		game_manager = get_tree().current_scene as GameManager
	if RunConfig.has_selection and RunConfig.ship and RunConfig.ship.texture:
		ship_icon = RunConfig.ship.icon_texture()
	if HazardRank.active:
		_murk = _murk_target()
		_rank_step = _rank_stage()
	# ひびの形は、最初に1つ決めておく(割れるたびに変わらないように)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 4:
		var a := TAU * (float(i) / 4.0) + rng.randf_range(-0.4, 0.4)
		_cracks.append([a, rng.randf_range(0.55, 0.95), rng.randf_range(-0.5, 0.5)])

func _process(delta : float) -> void:
	_time += delta
	if is_instance_valid(game_manager):
		var alive := game_manager.death_count == 0
		if _no_miss and not alive:
			_miss_flash = 1.0
		_no_miss = alive
		var unhurt := game_manager.hit_count == 0 and alive
		if _no_damage and not unhurt:
			_damage_flash = 1.0
		_no_damage = unhurt
	_miss_flash = maxf(_miss_flash - delta * 1.6, 0.0)
	_damage_flash = maxf(_damage_flash - delta * 1.6, 0.0)
	if HazardRank.active:
		_murk = move_toward(_murk, _murk_target(), delta * 0.25)
		var step := _rank_stage()
		if step > _rank_step:
			_pulse = 1.0 # 弾幕が変わるランクを越えた
		_rank_step = step
	_pulse = maxf(_pulse - delta * 1.2, 0.0)
	queue_redraw()

func _murk_target() -> float:
	return clampf(float(HazardRank.rank) / float(HazardRank.MAX_RANK), 0.0, 1.0)

func _rank_stage() -> int:
	if HazardRank.rank >= HazardRank.ANOTHER_BARRAGE_RANK:
		return 2
	if HazardRank.rank >= HazardRank.BLACK_BARRAGE_RANK:
		return 1
	return 0

func _draw() -> void:
	var at := Vector2(radius + 2.0, radius + 2.0)
	var step := Vector2(spacing, 0.0) if horizontal else Vector2(0.0, spacing)
	_draw_badge(at, _no_miss, _miss_flash, CLEAR_TOP, CLEAR_BOTTOM, Color(1.0, 0.4, 0.2), Emblem.SHIP)
	_draw_badge(at + step, _no_damage, _damage_flash, GOLD_TOP, GOLD_BOTTOM, Color(1.0, 0.8, 0.3), Emblem.STAR)
	if HazardRank.active:
		_draw_another(at + step * 2.0)

# ---------------------------------------------------------------- ノーミス・ノーダメージ

## 保っていれば澄んで光り、逃すと割れて灰色になるランプ
func _draw_badge(at : Vector2, kept : bool, flash : float, top : Color, bottom : Color, glow_color : Color, emblem : Emblem) -> void:
	if flash > 0.0:
		at += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 2.0 * flash
	var glow := 0.5 + 0.5 * sin(_time * 2.2 + (1.3 if emblem == Emblem.STAR else 0.0))
	if kept:
		var c := glow_color
		c.a = 0.18 + 0.12 * glow
		_draw_glow(at, c)
		_draw_crystal(at, top, bottom, 1.0)
	else:
		_draw_crystal(at, DEAD_TOP, DEAD_BOTTOM, 0.35)
	match emblem:
		Emblem.SHIP:
			if ship_icon:
				var s := radius * 1.25
				var shadow := Color(0.12, 0.04, 0.03, 0.85) if kept else Color(0.05, 0.05, 0.05, 0.7)
				draw_texture_rect(ship_icon, Rect2(at - Vector2(s, s) * 0.5 + Vector2(0.0, 0.5), Vector2(s, s)), false, shadow)
		Emblem.STAR:
			_draw_star(at, radius * 0.6, Color(0.45, 0.22, 0.02, 0.85) if kept else Color(0.05, 0.05, 0.05, 0.7))
	if not kept:
		_draw_cracks(at)
	if flash > 0.0:
		var r := radius * (1.0 + 1.2 * (1.0 - flash))
		draw_arc(at, r, 0.0, TAU, 20, Color(1.0, 0.85, 0.7, flash), 1.5)
		_draw_hexagon_fill(at, radius, Color(1.0, 0.9, 0.8, flash * 0.8))
	_draw_shine(at, 1.0 if kept else 0.25)
	_draw_rim(at)

## 4つの尖りの星(ノーダメージの印)
func _draw_star(at : Vector2, r : float, color : Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var length := r if i % 2 == 0 else r * 0.32
		points.append(at + Vector2.from_angle(-PI / 2.0 + TAU * i / 8.0) * length)
	draw_colored_polygon(points, color)

func _draw_cracks(at : Vector2) -> void:
	for crack in _cracks:
		var dir := Vector2.from_angle(crack[0])
		var mid := at + dir * radius * 0.45 + dir.orthogonal() * float(crack[2]) * 2.0
		var end := at + dir * radius * float(crack[1])
		draw_polyline(PackedVector2Array([at, mid, end]), Color(0.9, 0.88, 0.85, 0.75), 1.0)

# ---------------------------------------------------------------- ANOTHER

func _draw_another(at : Vector2) -> void:
	var top := ANOTHER_CLEAR_TOP.lerp(ANOTHER_MURKY_TOP, _murk)
	var bottom := ANOTHER_CLEAR_BOTTOM.lerp(ANOTHER_MURKY_BOTTOM, _murk)
	var glow := 0.5 + 0.5 * sin(_time * 1.7 + 1.0)
	var glow_color := Color(0.6, 0.8, 1.0).lerp(Color(0.55, 0.1, 0.5), _murk)
	glow_color.a = (0.16 + 0.1 * glow) * (1.0 - _murk * 0.5) + 0.5 * _pulse
	_draw_glow(at, glow_color)
	var offset := Vector2.ZERO
	if _pulse > 0.0:
		offset = Vector2(randf_range(-1.0, 1.0), 0.0) * 1.5 * _pulse
	_draw_crystal(at + offset, top, bottom, 1.0 - _murk * 0.6)
	# 濁り: 中にもやが渦を巻いて、段々と増えていく
	var clouds := int(ceil(_murk * 6.0))
	for i in clouds:
		var a := _time * (0.6 + 0.15 * i) + TAU * float(i) / 6.0
		var p := at + offset + Vector2.from_angle(a) * radius * (0.25 + 0.08 * (i % 3))
		var alpha := clampf(_murk * 6.0 - float(i), 0.0, 1.0) * 0.55
		draw_circle(p, radius * (0.28 + 0.06 * (i % 2)), Color(0.12, 0.05, 0.14, alpha))
	_draw_shine(at + offset, 1.0 - _murk * 0.8)
	_draw_rim(at + offset)

# ---------------------------------------------------------------- クリスタル

## 尖った頂点が上下にある六角形の頂点
func _hexagon(at : Vector2, r : float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 6:
		points.append(at + Vector2.from_angle(-PI / 2.0 + TAU * i / 6.0) * r)
	return points

func _draw_hexagon_fill(at : Vector2, r : float, color : Color) -> void:
	draw_colored_polygon(_hexagon(at, r), color)

## 上が明るく、下が濃いクリスタル。面ごとに明るさを変えて、カットされた宝石に見せる
func _draw_crystal(at : Vector2, top : Color, bottom : Color, light : float) -> void:
	var points := _hexagon(at, radius)
	for i in 6:
		var a := points[i]
		var b := points[(i + 1) % 6]
		var mid_y := ((a.y + b.y) * 0.5 - (at.y - radius)) / (radius * 2.0)
		var face := top.lerp(bottom, clampf(mid_y, 0.0, 1.0))
		# 左上の面ほど明るく、右下の面ほど暗く
		var facing := Vector2.from_angle(-PI / 2.0 + TAU * (i + 0.5) / 6.0).dot(Vector2(-0.6, -0.8))
		face = face.lightened(maxf(facing, 0.0) * 0.25 * light).darkened(maxf(-facing, 0.0) * 0.3)
		draw_colored_polygon(PackedVector2Array([at, a, b]), face)
	# 内側の小さな六角形(テーブル面)
	var inner := _hexagon(at, radius * 0.5)
	var table := top.lerp(bottom, 0.35).lightened(0.15 * light)
	table.a = 0.55
	draw_colored_polygon(inner, table)
	for i in 6:
		draw_line(inner[i], points[i], Color(1.0, 1.0, 1.0, 0.18 * light), 1.0)

## 光の筋が、ときどきクリスタルの上を横切る
func _draw_shine(at : Vector2, strength : float) -> void:
	if strength <= 0.0:
		return
	var t := fmod(_time * 0.45, 1.6)
	if t > 1.0:
		return
	var x := lerpf(-radius, radius, t)
	var p1 := at + Vector2(x - 2.0, -radius * 0.8)
	var p2 := at + Vector2(x - 5.0, radius * 0.8)
	draw_line(p1, p2, Color(1.0, 1.0, 1.0, 0.55 * strength * sin(t * PI)), 1.5)

func _draw_glow(at : Vector2, color : Color) -> void:
	for i in 3:
		var c := color
		c.a *= 1.0 - i / 3.0
		draw_circle(at, radius + 2.0 + i * 2.0, c)

## 縁取り: 黒い縁の内側に、タイトルと同じ赤の細い線
func _draw_rim(at : Vector2) -> void:
	var points := _hexagon(at, radius)
	points.append(points[0])
	draw_polyline(points, RIM, 2.0)
	var inner := _hexagon(at, radius - 1.0)
	inner.append(inner[0])
	draw_polyline(inner, Color(RED_RIM, 0.7), 1.0)
