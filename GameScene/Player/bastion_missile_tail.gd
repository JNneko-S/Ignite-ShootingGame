extends Node2D
## BASTION のミサイルの噴射炎(弾の子。弾の後ろに、ちらつく炎を描く)。
## 弾は進む向きが上(-Y)になるよう回っているので、炎は下(+Y)に出す。描き直しは数フレームに1回だけ(軽くするため)

var _frame : int = 0

func _ready() -> void:
	z_index = -1
	show_behind_parent = true

func _process(_delta : float) -> void:
	_frame += 1
	if _frame % 3 == 0:
		queue_redraw()

func _draw() -> void:
	var length := randf_range(10.0, 16.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-2.5, 10.0), Vector2(2.5, 10.0), Vector2(0.0, 10.0 + length)]),
		Color(0.35, 0.85, 1.0, 0.7))
	draw_colored_polygon(PackedVector2Array([Vector2(-1.2, 10.0), Vector2(1.2, 10.0), Vector2(0.0, 10.0 + length * 0.55)]),
		Color(0.85, 1.0, 1.0, 0.9))
