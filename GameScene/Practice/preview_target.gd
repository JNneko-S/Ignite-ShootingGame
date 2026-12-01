extends Node2D
## プラクティスの下見(MissionPreview)の、自機の代わりの的。下のほうで左右にゆっくり動き、"player" のグループに入る
## (狙ってくる弾が、ここへ向かう)。当たり判定はない。

var _time : float = 0.0
var _home : Vector2

func _ready() -> void:
	add_to_group("player")
	_home = position

func _process(delta : float) -> void:
	_time += delta
	position = _home + Vector2(sin(_time * 0.7) * 90.0, 0.0)
	queue_redraw()

func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(0, -12), Vector2(9, 9), Vector2(0, 4), Vector2(-9, 9)]), Color(1.0, 0.55, 0.3, 0.9))
	draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1))
