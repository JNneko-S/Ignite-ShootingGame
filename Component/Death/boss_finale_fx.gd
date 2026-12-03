extends Node2D
class_name BossFinaleFx
## ボスの最期の演出で出す絵(DeathExplosion の Finale が使う)。
##   beams      : 中心から光線が1本ずつ増えながら伸びる(内部から光が漏れ出す)
##   release    : 内部の光エネルギーが一気に放たれる(白い光の円が広がって消える)
##   white_rect : 中心から白い矩形が広がって、消える(2面の列車)
## ゲームの時間で進む(スロー再生・ヒットストップ中はゆっくりになる)。ポーズ中は止まる。

enum Kind { BEAMS, RELEASE, WHITE_RECT }

var kind : Kind = Kind.BEAMS
var life : float = 1.0
var radius : float = 100.0
var rect_size : Vector2 = Vector2(200, 200)
var color : Color = Color(1.0, 0.95, 0.75)

var _time : float = 0.0
## 光線: [角度, 太さ, 出る時刻, 長さ, ちらつきのずれ]
var _rays : Array = []
var _phase : float = 0.0

## 中心 at から、duration 秒かけて光線が増えていく(長さ length)
static func beams(tree : SceneTree, at : Vector2, duration : float, length : float = 240.0, count : int = 16) -> BossFinaleFx:
	var fx := BossFinaleFx.new()
	fx.kind = Kind.BEAMS
	fx.life = duration
	fx.radius = length
	for i in count:
		# 出る時刻は、はじめはまばらに、終わりに近いほど詰まる
		var born := duration * sqrt(float(i) / float(count)) * 0.92
		fx._rays.append([randf() * TAU, randf_range(5.0, 15.0), born, length * randf_range(0.6, 1.25), randf() * TAU])
	return _add(tree, at, fx, true)

## 光が一気に放たれる: 白い円が radius まで広がって消える
static func release(tree : SceneTree, at : Vector2, radius : float, life : float = 0.75) -> BossFinaleFx:
	var fx := BossFinaleFx.new()
	fx.kind = Kind.RELEASE
	fx.life = life
	fx.radius = radius
	return _add(tree, at, fx, true)

## 中心から白い矩形が size まで広がり、白く光ったあと消える
## follow を渡すと、その子になって一緒に動く(壊れて止まった列車など)
static func white_rect(tree : SceneTree, at : Vector2, size : Vector2, life : float = 1.0, follow : Node2D = null) -> BossFinaleFx:
	var fx := BossFinaleFx.new()
	fx.kind = Kind.WHITE_RECT
	fx.life = life
	fx.rect_size = size
	return _add(tree, at, fx, false, follow)

static func _add(tree : SceneTree, at : Vector2, fx : BossFinaleFx, additive : bool, follow : Node2D = null) -> BossFinaleFx:
	if tree == null or tree.current_scene == null:
		return fx
	fx.z_as_relative = false
	fx.z_index = 40
	fx._phase = randf() * TAU
	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		fx.material = mat
	if follow and is_instance_valid(follow):
		follow.add_child(fx)
	else:
		tree.current_scene.add_child(fx)
	fx.global_position = at
	return fx

func _process(delta : float) -> void:
	_time += delta
	if _time >= life:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	match kind:
		Kind.BEAMS:
			_draw_beams()
		Kind.RELEASE:
			_draw_release()
		Kind.WHITE_RECT:
			_draw_white_rect()

func _draw_beams() -> void:
	var k := _time / life
	# 中心の光(だんだん強く、大きく)
	draw_circle(Vector2.ZERO, 10.0 + 30.0 * k, Color(color, 0.25 + 0.4 * k))
	draw_circle(Vector2.ZERO, 5.0 + 14.0 * k, Color(1, 1, 1, 0.5 + 0.5 * k))
	for ray in _rays:
		var age : float = _time - float(ray[2])
		if age <= 0.0:
			continue
		var grow := clampf(age / 0.22, 0.0, 1.0)
		var length : float = float(ray[3]) * (1.0 - pow(1.0 - grow, 3.0))
		var flicker := 0.75 + 0.25 * sin(_time * 40.0 + float(ray[4]))
		var dir := Vector2.from_angle(float(ray[0]))
		var normal := dir.orthogonal()
		var w : float = float(ray[1]) * (0.6 + 0.6 * k)
		# 中心で細く、先へ行くほど広がる光の筋(外側の淡い光 + 内側の白い芯)
		draw_colored_polygon(PackedVector2Array([normal * 1.5, dir * length + normal * w, dir * length - normal * w, -normal * 1.5]),
			Color(color, 0.35 * flicker))
		draw_colored_polygon(PackedVector2Array([normal * 0.6, dir * length + normal * w * 0.35, dir * length - normal * w * 0.35, -normal * 0.6]),
			Color(1, 1, 1, 0.85 * flicker))

func _draw_release() -> void:
	var k := _time / life
	# 画面の隅まで届く大きさまで広げる(縁が画面の中に残って見えないように)
	var reach := maxf(radius, 760.0)
	var r := reach * (1.0 - pow(1.0 - k, 3.0))
	var a := 1.0 - k
	# 縁のない光: 外側ほど薄くなる輪を重ねる(はっきりした線は描かない)
	const STEPS := 14
	for i in STEPS:
		var t := float(STEPS - i) / STEPS # 1(外)→ 小さい(内)
		draw_circle(Vector2.ZERO, r * t, Color(color, 0.11 * a * (1.0 - t * 0.85)))
	draw_circle(Vector2.ZERO, r * 0.3, Color(1, 1, 1, 0.5 * a))

func _draw_white_rect() -> void:
	var k := _time / life
	var open := clampf(k / 0.3, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - open, 3.0)
	# 横にさっと広がってから、縦に広がる
	var w := rect_size.x * clampf(e * 1.6, 0.04, 1.0)
	var h := rect_size.y * clampf((e - 0.25) / 0.75, 0.01, 1.0)
	var a := 1.0 if k < 0.55 else 1.0 - (k - 0.55) / 0.45
	draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(1, 1, 1, a))
	draw_rect(Rect2(-w * 0.5 - 6.0, -h * 0.5 - 6.0, w + 12.0, h + 12.0), Color(1, 1, 1, 0.3 * a), false, 3.0)
