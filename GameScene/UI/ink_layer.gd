extends Control
class_name InkLayer
## 墨の滲み(タイトル画面の背景にある、黒い丸の墨)をコードで描く。ゲームオーバーの画面が使う。
##   grow  : 0 → 1 で、四隅に墨が落ちて広がる
##   flood : 0 → 1 で、墨が大きく広がって、画面を塗りつぶす

@export var grow : float = 0.0:
	set(value):
		grow = value
		queue_redraw()
@export var flood : float = 0.0:
	set(value):
		flood = value
		queue_redraw()

## [中心(画面の割合), 半径(px), 落ちる順(0〜1), 濃さ]
const BLOBS : Array = [
	[Vector2(0.02, 0.05), 34.0, 0.0, 1.0],
	[Vector2(0.17, 0.02), 30.0, 0.15, 1.0],
	[Vector2(0.33, 0.04), 26.0, 0.3, 0.95],
	[Vector2(0.48, 0.0), 22.0, 0.45, 0.9],
	[Vector2(0.06, 0.14), 22.0, 0.25, 0.85],
	[Vector2(0.22, 0.11), 18.0, 0.5, 0.6],
	[Vector2(0.0, 0.2), 16.0, 0.6, 0.35],
	[Vector2(0.98, 0.95), 36.0, 0.05, 1.0],
	[Vector2(0.83, 0.99), 30.0, 0.2, 1.0],
	[Vector2(0.66, 0.97), 26.0, 0.35, 0.95],
	[Vector2(0.5, 1.0), 22.0, 0.5, 0.9],
	[Vector2(0.93, 0.86), 22.0, 0.3, 0.85],
	[Vector2(0.77, 0.9), 18.0, 0.55, 0.6],
	[Vector2(1.0, 0.79), 16.0, 0.65, 0.35],
]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var cover := size.length() # 塗りつぶしきる半径
	for blob in BLOBS:
		var delay : float = blob[2]
		var t := clampf((grow - delay * 0.5) / 0.5, 0.0, 1.0)
		var radius : float = blob[1] * t + cover * flood
		if radius <= 0.0:
			continue
		var alpha : float = lerpf(blob[3], 1.0, flood)
		draw_circle(Vector2(blob[0].x * size.x, blob[0].y * size.y), radius, Color(0.02, 0.02, 0.02, alpha))
	if flood > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.02, clampf((flood - 0.6) / 0.4, 0.0, 1.0)))
