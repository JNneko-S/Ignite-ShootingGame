extends Control
class_name RateBadge
## レートの表示(プラクティスレート・ゲームレートで共通)。枠の中に「見出し  12.34」と段階の名前を描く。
##   色は PracticeRating の段階(緑〜虹)。銅〜プラチナは光が流れ、虹は色が回る。
##   crowned(最大の 16 に届いた)なら、枠が二重の金の飾り枠になり、右に王冠が付く。
## 文字は draw_string で描く(Label を重ねない)。毎フレーム描き直すのは、光る段階だけ。

const _Rating := preload("res://Component/Practice/practice_rating.gd")

## 見出し(PRACTICE RATE / GAME RATE など)
@export var title : String = "RATE"
@export var font : Font
@export var font_size : int = 10
@export var paper : Color = Color(1.0, 0.99, 0.97, 0.9)

var rate : float = 0.0:
	set(value):
		rate = value
		queue_redraw()
var crowned : bool = false:
	set(value):
		crowned = value
		queue_redraw()

var _time : float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font == null:
		font = ThemeDB.fallback_font

func _process(delta : float) -> void:
	_time += delta
	if crowned or _Rating.tier_of(rate) >= 3:
		queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var color := _Rating.color_of(rate, _time + 0.001)
	draw_rect(rect, paper)
	if crowned:
		# 豪華な枠: 金の二重線と、外側に虹の光
		var glow := Color.from_hsv(fmod(_time * 0.25, 1.0), 0.6, 1.0, 0.55 + 0.25 * sin(_time * 3.0))
		draw_rect(rect.grow(2.0), glow, false, 2.0)
		draw_rect(rect, Color(0.85, 0.65, 0.12), false, 2.0)
		draw_rect(rect.grow(-3.0), Color(0.95, 0.8, 0.3), false, 1.0)
		for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			draw_circle(corner, 2.5, Color(0.95, 0.8, 0.3))
	else:
		draw_rect(rect, color, false, 2.0 if _Rating.tier_of(rate) >= 3 else 1.0)
	var pad := 6.0
	var base_y := size.y * 0.5 + font_size * 0.35
	draw_string(font, Vector2(pad, base_y - 4.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(font_size - 3, 6), Color(0.35, 0.3, 0.3))
	draw_string(font, Vector2(pad, base_y + font_size * 0.55), _Rating.tier_name(rate), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(font_size - 3, 6), color)
	var number := "%.2f" % rate
	var right := size.x - pad - (18.0 if crowned else 0.0)
	# 見出し・段階の名前と重ならないように、入りきらなければ数字を小さくする
	var small := maxi(font_size - 3, 6)
	var left_w := maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x,
		font.get_string_size(_Rating.tier_name(rate), HORIZONTAL_ALIGNMENT_LEFT, -1, small).x)
	var room := right - (pad + left_w + 6.0)
	var number_size := font_size + 6
	while number_size > 8 and font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x > room:
		number_size -= 1
	draw_string(font, Vector2(right - 120.0, base_y + 1.0), number, HORIZONTAL_ALIGNMENT_RIGHT, 120.0, number_size, color)
	if crowned:
		_draw_crown(Vector2(size.x - pad - 8.0, size.y * 0.5))

## 王冠(👑 は字体によって出ないので、形で描く)
func _draw_crown(center : Vector2) -> void:
	var w := 14.0
	var h := 10.0
	var gold := Color(0.98, 0.78, 0.15)
	var top := center.y - h * 0.5
	var bottom := center.y + h * 0.5
	var points := PackedVector2Array([
		Vector2(center.x - w * 0.5, bottom), Vector2(center.x - w * 0.5, top + 2.0),
		Vector2(center.x - w * 0.25, top + h * 0.45), Vector2(center.x, top),
		Vector2(center.x + w * 0.25, top + h * 0.45), Vector2(center.x + w * 0.5, top + 2.0),
		Vector2(center.x + w * 0.5, bottom)])
	draw_colored_polygon(points, gold)
	draw_polyline(points + PackedVector2Array([points[0]]), Color(0.55, 0.35, 0.05), 1.0)
	for x in [-0.5, 0.0, 0.5]:
		draw_circle(Vector2(center.x + w * x, top + (2.0 if x != 0.0 else 0.0)), 1.6, Color(0.9, 0.15, 0.2) if x == 0.0 else Color(1, 1, 1))
	var sparkle := 0.5 + 0.5 * sin(_time * 5.0)
	draw_circle(center + Vector2(w * 0.6, -h * 0.6), 1.2 * sparkle, Color(1, 1, 0.8, sparkle))
