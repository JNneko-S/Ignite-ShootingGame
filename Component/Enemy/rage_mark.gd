extends Node2D
class_name RageMark
## 雑魚が「怒った」印(作り直した EASY / NORMAL)。放っておいた雑魚の撃つ間が詰まり始めたら、EnemyShooter が敵の子に付ける。
## 赤い輪が脈打ちながら縮み続けるので、「この敵から先に倒す」が一目で分かる。

## 輪の大きさ(px)と色
@export var radius : float = 15.0
@export var color : Color = Color(1.0, 0.18, 0.12)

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
	# 付いた瞬間は大きく光って、注意を引く
	var pop := maxf(0.0, 1.0 - _age * 3.0)
	var pulse := 0.5 + 0.5 * sin(_age * TAU * 3.0)
	var r := radius * (1.0 + pop * 1.2) + pulse * 2.0
	var c := color
	c.a = 0.45 + 0.4 * pulse + pop * 0.5
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, c, 1.5)
	# 内側に向いた4つのくさび(ロックオンのような印)
	for i in 4:
		var a := TAU * i / 4.0 + _age * 2.0
		var dir := Vector2.from_angle(a)
		var side := dir.orthogonal() * 2.5
		var tip := dir * (r - 5.0)
		var base := dir * (r + 1.0)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), c)
