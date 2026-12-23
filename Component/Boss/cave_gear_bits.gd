extends Node2D
class_name CaveGearBits
## 大往生4面ボス風の「歯車ビット」。ボスのまわりを輪になって回りながら、全部のビットが同時に針を撃つ。
## Main Shooter が Main Pattern を撃っているあいだだけ広がって撃ち、ほかの弾幕のときは本体に戻って消える。
## 時間は物理フレームで数える(リプレイで同じ動きになる)。

@export var main_shooter : EnemyShooter
## この弾幕を撃っているあいだだけ、ビットを出す
@export var main_pattern : ShotPattern
## ビット1機ぶんの弾幕。向き0が、輪の外向き
@export var bit_pattern : ShotPattern
@export var bit_texture : Texture2D
@export var bit_scale : float = 0.6
@export var bit_count : int = 8
## 輪の半径(px)
@export var radius : float = 109.0
## 回る速さ(度/秒)
@export var spin : float = 66.0
## 広がる・戻るのにかかる秒数
@export var open_time : float = 0.8

const _SHOOTER := preload("res://Component/Shooter/enemy_shooter_component.tscn")

var _shooters : Array[EnemyShooter] = []
var _angle : float = 0.0
var _open : float = 0.0
var _active : bool = false
var _firing : bool = false

func _ready() -> void:
	for i in bit_count:
		var shooter := _SHOOTER.instantiate() as EnemyShooter
		shooter.autostart = false
		var sprite := Sprite2D.new()
		sprite.texture = bit_texture
		sprite.scale = Vector2.ONE * bit_scale
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shooter.add_child(sprite)
		add_child(shooter)
		_shooters.append(shooter)
	if main_shooter:
		main_shooter.pattern_started.connect(_on_pattern_started)
	_place()

func _on_pattern_started(pattern : ShotPattern) -> void:
	if pattern in main_shooter.sequence: # 一緒に撃つ弾幕(With Patterns)では切り替えない
		_active = pattern == main_pattern

func _physics_process(delta : float) -> void:
	_open = move_toward(_open, 1.0 if _active else 0.0, delta / maxf(open_time, 0.01))
	_angle = fposmod(_angle + spin * delta, 360.0)
	_place()
	# 広がり切ってから撃つ。輪が回っているあいだは、広がりながら撃たない(予備動作)
	var fire := _active and _open >= 1.0
	if fire != _firing:
		_firing = fire
		var patterns : Array[ShotPattern] = []
		if fire:
			patterns.append(bit_pattern)
		for shooter in _shooters:
			shooter.set_patterns(patterns)

func _place() -> void:
	visible = _open > 0.0
	for i in _shooters.size():
		var a := _angle + 360.0 * i / _shooters.size()
		_shooters[i].position = Vector2.from_angle(deg_to_rad(a)) * radius * smoothstep(0.0, 1.0, _open)
		_shooters[i].turn_degrees = a - 90.0 # 弾幕の向き0は下。輪の外向きに直す
