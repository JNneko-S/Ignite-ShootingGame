extends Node2D
class_name IgniteFlame
## イグナイトの焔の見た目(ignite_flame.gdshader)。半径 radius の円の縁から、外へ焔が立ちのぼる。
## IgniteVisual(イグナイトの円)と IgniteFlare(通った跡の火)が子に作る。色は機体ごと(ShipData の ignite_color)。

const SHADER : Shader = preload("res://GameScene/Player/ignite_flame.gdshader")
## 色が決まっていないとき(機体が分からないとき)の色(PHOENIX)
const DEFAULT_COLOR := Color(1.0, 0.32, 0.06)
const DEFAULT_HOT := Color(1.0, 0.88, 0.45)

var _rect : ColorRect
var _material : ShaderMaterial
var _radius : float = 1.0
var _flame_len : float = 18.0

func _init() -> void:
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("seed", randf() * 10.0)
	_rect.material = _material
	add_child(_rect)
	set_colors(current_color(), current_hot_color())

## 今の機体の焔の色(出撃した機体の ShipData から。分からなければ PHOENIX の色)
static func current_color() -> Color:
	if RunConfig.ship and RunConfig.ship.ignite_color.a > 0.0:
		return RunConfig.ship.ignite_color
	return DEFAULT_COLOR

static func current_hot_color() -> Color:
	if RunConfig.ship and RunConfig.ship.ignite_hot_color.a > 0.0:
		return RunConfig.ship.ignite_hot_color
	return DEFAULT_HOT

func set_colors(base : Color, hot : Color) -> void:
	_material.set_shader_parameter("base_color", base)
	_material.set_shader_parameter("hot_color", hot)

## 焔の強さ: 焔の長さ(px)・明るさ・ゆらめく速さ・舌の数
func set_style(flame_len : float, intensity : float, speed : float = 1.0, tongues : int = 14, fill : float = 0.0) -> void:
	_flame_len = flame_len
	_material.set_shader_parameter("flame_len", flame_len)
	_material.set_shader_parameter("intensity", intensity)
	_material.set_shader_parameter("speed", speed)
	_material.set_shader_parameter("tongues", float(tongues))
	_material.set_shader_parameter("fill", fill)
	_layout()

func set_radius(r : float) -> void:
	_radius = maxf(r, 1.0)
	_layout()

## 鏡の面(跡の向き)と強さを設定する(IgniteFlare 用)
func set_mirror(axis : Vector2, strength : float) -> void:
	if axis.length_squared() > 0.0001:
		_material.set_shader_parameter("mirror_axis", axis.normalized())
	_material.set_shader_parameter("mirror_strength", clampf(strength, 0.0, 1.0))

## 反射・着火の瞬間に鏡面をキラッと光らせる(0〜1)
func set_mirror_flash(amount : float) -> void:
	_material.set_shader_parameter("mirror_flash", clampf(amount, 0.0, 1.0))

## 焔の先まで入る四角を、円の中心に合わせて置く
func _layout() -> void:
	var half := _radius + _flame_len * 2.0 + 4.0
	_rect.position = Vector2(-half, -half)
	_rect.size = Vector2(half, half) * 2.0
	_material.set_shader_parameter("rect_size", _rect.size)
	_material.set_shader_parameter("radius", _radius)
