extends Node
class_name LepidoBob
## 全域対応型潜水艦 レピド・コンパスの、浮き沈み(Sea Ice Stage)。ボス(Enemy)の子に置く。
## 水のエフェクト(SubMarine_WatterEffect)を船の上に重ねて、水に埋まっているように見せる。
##   ・出てきたときは、ほぼ水の中(Start Depth)。しばらくして浮かび上がり、そのあとは、ゆっくり浮き沈みをくり返す
##   ・深く沈んだときは、船の色が青く沈んで、水のエフェクトが濃くなる。浮いたときは、ほとんど水が切れる
##   ・沈んでいるあいだも、当たり判定と攻撃は、そのまま
## 敵シーンの Sprite2D(船)の子に、水のエフェクトの Sprite2D("Water")を置いておく。

## 出てきたときの深さ(0 = 浮いている、1 = 水の中)
@export_range(0.0, 1.0, 0.05) var start_depth : float = 1.0
## 浮かび上がるのにかける時間(秒)
@export var rise_time : float = 4.5
## そのあとの、浮き沈みの深さの範囲(0〜1)と、1往復の時間(秒)
@export var bob_min : float = 0.12
@export var bob_max : float = 0.62
@export var bob_period : float = 7.0

var _enemy : Enemy
var _body : Sprite2D
var _water : Sprite2D
var _age : float = 0.0
## 今の深さ(0〜1)
var depth : float = 1.0

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	_body = _enemy.get_node_or_null("Sprite2D") as Sprite2D
	if _body:
		_water = _body.get_node_or_null("Water") as Sprite2D
	depth = start_depth

func _process(delta : float) -> void:
	if _body == null or not is_instance_valid(_enemy):
		return
	_age += delta
	var mid := (bob_min + bob_max) * 0.5
	var amp := (bob_max - bob_min) * 0.5
	if _age < rise_time:
		# 水の中から、浮き沈みの真ん中まで、なめらかに浮かび上がる
		var k := _age / rise_time
		depth = lerpf(start_depth, mid, k * k * (3.0 - 2.0 * k))
	else:
		depth = mid + amp * sin((_age - rise_time) / bob_period * TAU)
	# 沈むほど、青く暗くなり(水の中)、水のエフェクトが濃くなる
	var base := _body.get_meta(&"base_modulate", Color.WHITE) as Color
	_body.modulate = base.lerp(Color(0.42, 0.62, 0.7, 1.0), depth * 0.85)
	if _water:
		_water.modulate = Color(0.7, 0.73, 0.78, clampf(0.25 + depth * 0.9, 0.0, 1.0)) # 水の色を、海の色に合わせる(四角いふちが目立たないように)
	_body.scale = Vector2.ONE * 1.15 * (1.0 - depth * 0.04) # 沈むと、ほんの少し小さく見える
