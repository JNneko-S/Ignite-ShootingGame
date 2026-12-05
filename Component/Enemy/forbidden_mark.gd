extends Node2D
class_name ForbiddenMark
## 「倒してはいけない敵」の印(作り直した EASY / NORMAL)。敵の子に置く。
## 斜線の入った輪(進入禁止の形)が、ゆっくり回りながら明滅する。撃つと、ばらけた弾が1秒間自機を追ってくる(RevengeShooter)。

@export var radius : float = 17.0
@export var color : Color = Color(0.45, 0.95, 1.0)

var _age : float = 0.0

func _ready() -> void:
	z_index = 20
	z_as_relative = false
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive

func _process(delta : float) -> void:
	_age += delta
	queue_redraw()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_age * TAU * 1.5)
	var c := color
	c.a = 0.35 + 0.45 * pulse
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, c, 2.0)
	# 斜線(進入禁止)
	var dir := Vector2.from_angle(deg_to_rad(-45.0) + sin(_age * 1.2) * 0.15)
	draw_line(-dir * (radius - 1.0), dir * (radius - 1.0), c, 2.0)
	# 外側の点線の輪が回る(遠くからでも目に付くように)
	for i in 8:
		var a := TAU * i / 8.0 + _age * 1.4
		draw_arc(Vector2.ZERO, radius + 5.0, a, a + 0.32, 4, Color(c, c.a * 0.7), 1.5)
