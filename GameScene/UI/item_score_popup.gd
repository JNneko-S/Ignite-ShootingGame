extends Node2D
class_name ItemScorePopup
## スコアアイテムを拾ったとき、入った点数を自機のすぐ横に出す(ScoreSystem が置く)。
##   ・続けて拾っているあいだは、点数を足していく(「+12,340」が増えていく)。拾うたびに少し弾む
##   ・最後に拾ってから Hold Time 秒たったら、上へ浮かびながら消える
##   ・弾を隠さないように、小さく、少し透かして、自機の右上に出す(画面の右の端では左上)

const FONT := preload("res://Assets/Fonts/micronian.ttf")

## 自機からのずれ(px)
@export var offset : Vector2 = Vector2(12.0, -20.0)
## 最後に拾ってから、消え始めるまでの時間(秒)と、消える時間(秒)
@export var hold_time : float = 0.9
@export var fade_time : float = 0.35
@export var font_size : int = 8
@export var color : Color = Color(1.0, 0.88, 0.45)

var player : Node2D
var _total : int = 0
var _left : float = 0.0
var _fade : float = 0.0
var _label : Label
var _bounce : float = 0.0

func _ready() -> void:
	z_as_relative = false
	z_index = 6
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_label = Label.new()
	_label.add_theme_font_override("font", FONT)
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.0, 0.9))
	_label.add_theme_constant_override("outline_size", 3)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false

## 拾った点数を足す
func add(amount : int) -> void:
	if amount <= 0:
		return
	if _left <= 0.0 and _fade <= 0.0:
		_total = 0
	_total += amount
	_left = hold_time
	_fade = 0.0
	_bounce = 1.0
	_label.text = "+" + _group(_total)
	_label.reset_size()
	visible = true
	modulate.a = 0.9

func _process(delta : float) -> void:
	if not visible:
		return
	if not is_instance_valid(player):
		visible = false
		return
	_bounce = move_toward(_bounce, 0.0, delta * 6.0)
	var rise := 0.0
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_fade = fade_time
	elif _fade > 0.0:
		_fade -= delta
		modulate.a = 0.9 * clampf(_fade / fade_time, 0.0, 1.0)
		rise = (1.0 - _fade / fade_time) * 8.0
		if _fade <= 0.0:
			visible = false
	# 画面の右の端に近ければ、左側に出す
	var view := CameraView.visible_rect(self)
	var at := player.global_position + offset
	if at.x + _label.size.x > view.end.x - 2.0:
		at.x = player.global_position.x - offset.x - _label.size.x
	at.y -= rise + _bounce * 3.0
	global_position = at.round()
	scale = Vector2.ONE * (1.0 + _bounce * 0.15)

## 3 けたごとにカンマを入れる
static func _group(n : int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
