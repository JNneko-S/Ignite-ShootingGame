extends Node2D
class_name VespaChargeOrb
## VESPA のスナイパーのチャージの見た目。自機の砲口に置く(自機の子)。
##   ・溜めるほど、光の玉が大きくなり、まわりの輪が速く回る
##   ・段階が上がる瞬間(set_stage): まわりから光の筋が玉へ吸い込まれ、白く光ってから、その段階の色に変わる
##   色: 1段階 = ふつう(スナイパーの色) / 2段階 = 青 / 3段階 = 赤

const STAGE_COLORS : Array[Color] = [Color(0.7, 0.55, 1.0), Color(0.85, 0.55, 1.6), Color(0.35, 0.7, 1.9), Color(1.9, 0.3, 0.25)]

var ratio : float = 0.0
var stage : int = 0
var _color : Color = STAGE_COLORS[0]
var _flash : float = 0.0
var _time : float = 0.0
## 吸い込まれる光の筋(向き, 残り時間)
var _streaks : Array = []
## ついていく自機と、砲口の位置(自機の点滅に巻き込まれないように、自機の子にはしない)
var follow : Node2D
var offset : Vector2 = Vector2.ZERO

func _ready() -> void:
	z_as_relative = false
	z_index = 7
	top_level = true
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add

func set_stage(value : int) -> void:
	if value == stage:
		return
	stage = value
	_flash = 1.0
	for i in 14:
		_streaks.append({"a": randf() * TAU, "t": 0.0, "max": randf_range(0.18, 0.3), "r": randf_range(34.0, 56.0)})

func _process(delta : float) -> void:
	_time += delta
	_flash = maxf(_flash - delta * 3.0, 0.0)
	var target : Color = STAGE_COLORS[clampi(stage, 0, STAGE_COLORS.size() - 1)]
	_color = _color.lerp(target, 1.0 - exp(-10.0 * delta))
	for s in _streaks:
		s["t"] += delta
	_streaks = _streaks.filter(func(s) -> bool: return s["t"] < s["max"])
	if is_instance_valid(follow):
		global_position = follow.global_position + offset
	global_rotation = 0.0
	queue_redraw()

func _draw() -> void:
	var r := 3.0 + 9.0 * ratio + 2.0 * stage
	var pulse := 1.0 + 0.12 * sin(_time * (18.0 + stage * 8.0))
	var c := _color
	draw_circle(Vector2.ZERO, r * 2.2 * pulse, Color(c.r, c.g, c.b, 0.18))
	draw_circle(Vector2.ZERO, r * 1.3 * pulse, Color(c.r, c.g, c.b, 0.55))
	draw_circle(Vector2.ZERO, r * 0.6, Color(1.0, 1.0, 1.0, 0.9))
	# まわりを回る輪(段階が上がるほど、多く・速く)
	for k in stage + 1:
		var spin := _time * (3.0 + stage * 2.0) * (1.0 if k % 2 == 0 else -1.0) + k
		var rr := r * (1.7 + 0.45 * k)
		draw_arc(Vector2.ZERO, rr, spin, spin + PI * 1.3, 24, Color(c.r, c.g, c.b, 0.7), 1.5)
	# 吸い込まれる光の筋
	for s in _streaks:
		var k2 : float = s["t"] / s["max"]
		var dir := Vector2.from_angle(s["a"])
		var outer : float = s["r"] * (1.0 - k2)
		var inner := maxf(outer - 14.0, r * 0.5)
		draw_line(dir * outer, dir * inner, Color(1.0, 1.0, 1.0, 0.9 * (1.0 - k2 * 0.5)), 2.0)
	if _flash > 0.0:
		draw_circle(Vector2.ZERO, r * (2.0 + 2.0 * (1.0 - _flash)), Color(1.0, 1.0, 1.0, 0.6 * _flash))


## チャージショットの「波動」: 弾の通った跡に光の軌跡を残し、軌跡のまわりに輪を広げていく
class WaveTrail extends Node2D:
	var bullet : Node2D
	var color : Color = Color.WHITE
	var ring_gap : float = 26.0
	var _points : Array[Vector2] = []
	var _rings : Array = []
	var _since_ring : float = 0.0
	var _last : Vector2
	var _fade : float = 1.0

	func _ready() -> void:
		top_level = true
		z_as_relative = false
		z_index = 5
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add
		if is_instance_valid(bullet):
			_last = bullet.global_position
			_points.append(_last)

	func _process(delta : float) -> void:
		global_position = Vector2.ZERO
		global_rotation = 0.0
		if is_instance_valid(bullet) and bullet.is_inside_tree():
			var now := bullet.global_position
			_since_ring += now.distance_to(_last)
			_last = now
			_points.append(now)
			if _points.size() > 26:
				_points.remove_at(0)
			while _since_ring >= ring_gap:
				_since_ring -= ring_gap
				_rings.append({"p": now, "t": 0.0})
		else:
			_fade = maxf(_fade - delta * 3.0, 0.0)
			if not _points.is_empty():
				_points.remove_at(0)
		for r in _rings:
			r["t"] += delta
		_rings = _rings.filter(func(r) -> bool: return r["t"] < 0.5)
		if _fade <= 0.0 and _rings.is_empty() and _points.is_empty():
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		# 軌跡: 先ほど太く明るい
		for i in range(1, _points.size()):
			var k := float(i) / _points.size()
			draw_line(_points[i - 1], _points[i], Color(color.r, color.g, color.b, 0.6 * k * _fade), 2.0 + 7.0 * k)
			draw_line(_points[i - 1], _points[i], Color(1.0, 1.0, 1.0, 0.7 * k * _fade), 1.0 + 2.0 * k)
		# 輪: 軌跡のまわりに、横に広い輪が広がって消える
		for r in _rings:
			var t : float = r["t"] / 0.5
			var radius := 6.0 + 26.0 * (1.0 - pow(1.0 - t, 2.0))
			var points := PackedVector2Array()
			for j in 25:
				var a := TAU * j / 24.0
				points.append(r["p"] + Vector2(cos(a) * radius, sin(a) * radius * 0.35))
			draw_polyline(points, Color(color.r, color.g, color.b, 0.85 * (1.0 - t)), 2.0)
