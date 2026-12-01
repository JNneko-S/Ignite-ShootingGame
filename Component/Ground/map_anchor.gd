extends Node
class_name MapAnchor
## 敵を、背景の決まった場所(地面に描かれた残骸の上など)に置いて、背景と一緒に流す部品。敵(Enemy)の子に置く。
##   ・敵は、背景(BackgroundScroller)から見た Anchor の位置に、いつもいる(背景が流れれば一緒に流れてくる)
##   ・画面の Hold Screen Y まで流れてきたら、背景のスクロールをゆっくり止める(戦うあいだ、その場にとどまる)
##   ・倒されたら、スクロールを Resume Multiplier 倍に戻す
## 敵の Pattern(移動パターン)は空にする。

## 背景(BackgroundScroller)から見た位置
@export var anchor : Vector2 = Vector2.ZERO
## この画面の高さ(画面の上の端から px)まで来たら、スクロールを止める。マイナスなら止めない
@export var hold_screen_y : float = 190.0
## 止める・戻すのにかける時間(秒)と、倒されたあとのスクロールの倍率
@export var hold_time : float = 0.8
@export var resume_multiplier : float = 1.6
@export var resume_time : float = 1.2

var _enemy : Enemy
var _scroller : Node2D
var _runner : StageRunner
var _holding : bool = false

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	_scroller = get_tree().get_first_node_in_group("background_scroller") as Node2D
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	_enemy.died.connect(_on_died)
	_follow()

func _physics_process(_delta : float) -> void:
	_follow()

func _follow() -> void:
	if _scroller == null or not is_instance_valid(_enemy):
		return
	_enemy.global_position = _scroller.global_position + anchor
	if _holding or hold_screen_y < 0.0 or _runner == null or _enemy._is_dead:
		return
	var view := CameraView.visible_rect(_enemy)
	if _enemy.global_position.y - view.position.y >= hold_screen_y:
		_holding = true
		_runner.set_scroll_speed(0.0, hold_time)

## とどまっているか(撃ち始めの合図などに使える)
func is_holding() -> bool:
	return _holding

func _on_died(_e : Enemy) -> void:
	if _holding and is_instance_valid(_runner):
		_runner.set_scroll_speed(resume_multiplier, resume_time)
