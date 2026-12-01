extends Node2D
class_name CounterMarker
## カウンター弾(イグナイトで返すと、ボスを大きく削れる弾)の目印。弾(EnemyBullet)の子に置く。
##   ・金色の輪が脈打ち、外側を4つの「くの字」の印が回る(ほかの弾と色・形で見分けられるように)
##   ・ときどき白い波紋が外へ広がる
## 弾が回っても、印は回らない(画面に対してまっすぐ)。描き直すのは2フレームに1回(弾が多い場面でも軽く)

## 輪の半径(px。弾の大きさで、弾の Sprite2D の絵から決める。決められなければこの値)
@export var radius : float = 14.0
@export var color : Color = Color(1.0, 0.82, 0.2)

var _time : float = 0.0
var _frame : int = 0

func _ready() -> void:
	z_index = 2
	var sprite := get_parent().get_node_or_null("Sprite2D") as Sprite2D
	if sprite and sprite.texture:
		var frame_size := sprite.texture.get_size() / Vector2(maxi(sprite.hframes, 1), maxi(sprite.vframes, 1))
		radius = maxf(frame_size.x, frame_size.y) * 0.5 * sprite.scale.x + 6.0
	_time = randf() * 2.0

func _process(delta : float) -> void:
	_time += delta
	global_rotation = 0.0
	_frame += 1
	if _frame % 2 == 0:
		queue_redraw()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 7.0)
	var r := radius * (1.0 + 0.08 * pulse)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(color, 0.55 + 0.4 * pulse), 2.0, true)
	# 回る「くの字」の印(4つ)
	for i in 4:
		var a := _time * 2.4 + TAU * i / 4.0
		var dir := Vector2.from_angle(a)
		var tip := dir * (r + 7.0)
		var side := dir.orthogonal() * 3.5
		draw_polyline(PackedVector2Array([tip - dir * 4.0 + side, tip, tip - dir * 4.0 - side]), Color(1, 1, 1, 0.9), 2.0, true)
	# 波紋(1.2秒ごと)
	var wave := fmod(_time, 1.2) / 1.2
	draw_arc(Vector2.ZERO, r + wave * 14.0, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.5 * (1.0 - wave)), 1.5, true)
