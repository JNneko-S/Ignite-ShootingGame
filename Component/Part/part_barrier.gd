extends Node2D
class_name PartBarrier
## 部位を包むバリアの見た目(当たり判定はない。弾を止めるのは PartsDefeat の装甲や、EnemyPart の Breakable From Phase)。
## 膜は張ってから数秒で消えていく(守りは続く)。弾を受け止めたとき・剥がれるときは、一瞬また光る
##   ・張るとき: 中心から六角形の光の膜が広がり、白く光ってから、水色の薄い膜に落ち着く
##   ・張っているあいだ: 膜がゆっくり脈打ち、六角形の網目が流れる。弾を受け止めると光る(ripple)
##   ・Layers が 2 枚以上: 膜を重ねて張る。peel_layer() で外の1枚が剥がれ落ちる(板がはがれて、回りながら下へ落ちていく)
##   ・解けるとき: 砕け散る(break_apart)/ 全部が剥がれ落ちる(peel_off)

const COLOR := Color(0.45, 0.9, 1.0)
const LAYER_GAP := 0.16
const SHADER := preload("res://Component/Part/part_barrier.gdshader")

var radius : float = 30.0
var layers : int = 1
## 何のバリアか("armor" = 援護がいるあいだの装甲 / "phase" = 段階を待っているあいだ、壊せない)
var role : String = "armor"
## 張ってから、この秒数で膜が消えていく(見えなくなっても、守りはそのまま。弾を受け止めたとき・剥がれるときは、一瞬また光る)
const SHOW_TIME := 3.0
const FADE_TIME := 1.4
var _age : float = 0.0
var _t : float = 0.0
## 0 → 1 で広がる
var _grow : float = 0.0
## 白い光(張った直後・受け止めたとき)
var _flash : float = 1.0
var _breaking : bool = false
## 飛んでいく・落ちていくかけら(p 位置, v 速さ, a 濃さ, r 向き, w 回る速さ, g 重さ, s 大きさ)
var _shards : Array = []

static func attach(part : Node2D, part_radius : float, layer_count : int = 1, barrier_role : String = "armor") -> PartBarrier:
	var barrier := PartBarrier.new()
	barrier.radius = part_radius
	barrier.layers = maxi(layer_count, 1)
	barrier.role = barrier_role
	barrier.z_index = 3
	part.add_child(barrier)
	return barrier

func _ready() -> void:
	for layer in layers:
		_add_shell(layer)
	var tween := create_tween()
	tween.tween_property(self, "_grow", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 膜1枚(シェーダーで描く六角形の板)。外の膜ほど薄く、網目が細かい
func _add_shell(layer : int) -> void:
	var shell := Polygon2D.new()
	var pts := _hex(1.0)
	pts.resize(6)
	shell.polygon = pts
	var uvs := PackedVector2Array()
	for v in pts:
		uvs.append((v * 0.5 + Vector2(0.5, 0.5)) * Vector2(_white().get_size())) # Polygon2D の UV は、テクスチャの px
	shell.uv = uvs
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("tint", COLOR)
	mat.set_shader_parameter("cells", 3.6 + layer * 1.2)
	mat.set_shader_parameter("seed", randf() * 10.0)
	mat.set_shader_parameter("alpha", 1.0 if layer == 0 else 0.85)
	if layer > 0:
		mat.set_shader_parameter("hollow", (1.0 + LAYER_GAP * (layer - 1)) / (1.0 + LAYER_GAP * layer))
	shell.material = mat
	shell.texture = _white()
	shell.set_meta(&"layer", layer)
	add_child(shell)

static var _white_tex : ImageTexture
static func _white() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex

## 膜の大きさと光り方を、今の状態に合わせる
func _update_shells() -> void:
	for child in get_children():
		if not child is Polygon2D:
			continue
		var layer : int = child.get_meta(&"layer", 0)
		if _breaking or layer >= layers:
			child.queue_free()
			continue
		var r := radius * _grow * (1.0 + LAYER_GAP * layer)
		child.scale = Vector2.ONE * maxf(r, 0.01)
		var outer := layer == layers - 1
		(child.material as ShaderMaterial).set_shader_parameter("flash", _flash if outer else _flash * 0.3)
		# 張ってから SHOW_TIME 秒たったら消えていく。弾を受け止めたとき・剥がれるときだけ、一瞬また見える。
		# 段階バリア("phase")は、壊せない部位だと一目で分かるよう、薄い六角の輪郭を少し残す
		var fade := 1.0 - clampf((_age - SHOW_TIME) / FADE_TIME, 0.0, 1.0)
		var min_alpha := 0.22 if role == "phase" else 0.002
		child.modulate.a = maxf(maxf(fade * fade, _flash * 0.9), min_alpha)

func _process(delta : float) -> void:
	_t += delta
	_age += delta
	_flash = maxf(_flash - delta * 2.5, 0.0)
	var alive := false
	for s in _shards:
		s["v"] += Vector2(0, s["g"]) * delta
		s["p"] += s["v"] * delta
		s["a"] -= delta * (0.9 if s["g"] > 0.0 else 2.2)
		s["r"] += s["w"] * delta
		if s["a"] > 0.0:
			alive = true
	_update_shells()
	if _breaking and not alive:
		queue_free()
		return
	if not alive:
		_shards.clear()
	queue_redraw()

## 弾を受け止めた: 膜が一瞬光る
func ripple() -> void:
	_flash = maxf(_flash, 0.6)

## 装甲が外れた: 砕け散って消える
func break_apart() -> void:
	if _breaking:
		return
	_breaking = true
	_spawn_shards(_outer_radius(), false)
	layers = 0

## 外の1枚が剥がれ落ちる。最後の1枚なら、全部なくなって消える
func peel_layer() -> void:
	if _breaking or layers <= 0:
		return
	_spawn_shards(_outer_radius(), true)
	layers -= 1
	_flash = 1.0
	if layers <= 0:
		_breaking = true

## 残っている膜が、全部剥がれ落ちる
func peel_off() -> void:
	while layers > 0 and not _breaking:
		peel_layer()

func _outer_radius() -> float:
	return radius * (1.0 + LAYER_GAP * (layers - 1))

## 六角形の辺を、板(かけら)にして飛ばす。fall なら、はがれて回りながら下へ落ちる
func _spawn_shards(r : float, fall : bool) -> void:
	for i in 6:
		for half in 2:
			var a := TAU * (i + 0.25 + half * 0.5) / 6.0 + PI / 6.0
			var mid := Vector2.from_angle(a) * r * 0.92
			var v := mid.normalized() * (randf_range(40.0, 90.0) if fall else randf_range(90.0, 150.0))
			if fall:
				v.y -= randf_range(20.0, 60.0) # 少し浮いてから落ちる
			_shards.append({"p": mid, "v": v, "a": 1.0, "r": a + PI / 2.0, "w": randf_range(-7.0, 7.0),
				"g": randf_range(260.0, 380.0) if fall else 0.0, "s": r * 0.3})

func _hex(r : float, rot : float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(Vector2.from_angle(TAU * i / 6.0 + PI / 6.0 + rot) * r)
	return pts

func _draw() -> void:
	for s in _shards:
		if s["a"] <= 0.0:
			continue
		var c := COLOR.lerp(Color.WHITE, 0.3)
		c.a = 0.95 * s["a"]
		var dir : Vector2 = Vector2.from_angle(s["r"]) * s["s"]
		var thick : Vector2 = Vector2.from_angle(s["r"] + PI / 2.0) * 2.5
		if s["g"] > 0.0:
			# 剥がれた板: 細長い四角
			draw_colored_polygon(PackedVector2Array([s["p"] - dir - thick, s["p"] + dir - thick, s["p"] + dir + thick, s["p"] - dir + thick]), c)
		else:
			draw_line(s["p"] - dir, s["p"] + dir, c, 2.0)
	# 膜そのものは、子の Polygon2D がシェーダーで描く
