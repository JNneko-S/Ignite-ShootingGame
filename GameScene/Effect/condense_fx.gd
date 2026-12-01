extends Node2D
## 超巨大弾が割れる直前の「凝縮」の演出。弾の親(弾と同じ場所)に置き、弾の位置へついていく。
##   ・まわりから光の粒が、弾の中心へ吸い込まれていく(だんだん速く)
##   ・中心の白い光が、だんだん強くなる
## time 秒で消える(そのあと弾が破裂する)。描くのは2フレームに1回

var target : Node2D
var time : float = 0.45
var radius : float = 90.0
var color : Color = Color(1.0, 0.55, 0.25)

var _t : float = 0.0
var _frame : int = 0
## 粒: [角度, 出てくる早さ(0〜1), 太さ]
var _sparks : Array = []

func _ready() -> void:
	z_index = 3
	for i in 22:
		_sparks.append([randf() * TAU, randf() * 0.55, randf_range(1.5, 3.0)])

func _process(delta : float) -> void:
	_t += delta
	if is_instance_valid(target):
		global_position = target.global_position
	if _t >= time:
		queue_free()
		return
	_frame += 1
	if _frame % 2 == 0:
		queue_redraw()

func _draw() -> void:
	var k := clampf(_t / time, 0.0, 1.0)
	for s in _sparks:
		var start : float = s[1]
		if k < start:
			continue
		var p := clampf((k - start) / (1.0 - start), 0.0, 1.0)
		var dist := radius * (1.0 - p * p)
		var dir := Vector2.from_angle(s[0] + p * 0.6)
		var a := dir * dist
		var b := dir * maxf(dist - 10.0 - 30.0 * p, 0.0)
		draw_line(a, b, Color(color.lerp(Color.WHITE, p), 0.4 + 0.6 * p), s[2], true)
	draw_circle(Vector2.ZERO, 6.0 + 18.0 * k * k, Color(1.0, 0.95, 0.85, 0.25 + 0.6 * k))
	draw_arc(Vector2.ZERO, radius * (1.0 - k) + 8.0, 0.0, TAU, 40, Color(color, 0.5 * (1.0 - k)), 2.0, true)
