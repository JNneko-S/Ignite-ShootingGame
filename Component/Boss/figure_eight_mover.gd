extends Node
## ボスを、横に寝かせた8の字(∞)を描くように動かし続ける。ボス(Enemy)の子に置く。
## 登場の移動が終わってから、そのときの位置を8の字の中心にして動き始める(移動パターンは、最後の区間で長く待たせておく)。
## 時間は物理フレームで数える(リプレイで同じ動きになる)。

## 出現してから動き始めるまでの時間(秒)。登場の移動が終わる時間より少し後にする
@export var start_after : float = 3.0
## 8の字の大きさ(px)。x = 左右の端まで、y = 上下の端まで
@export var size : Vector2 = Vector2(104, 30)
## 8の字を1周する時間(秒)。ボスの段階の順に並べる(足りなければ最後の値)
@export var periods : Array[float] = [10.0, 9.0, 8.0]
## 動き始めてから、この時間(秒)をかけて、少しずつ大きく速くなる(急に飛び出さないように)
@export var ease_in_time : float = 2.0

var _center : Vector2
var _angle : float = 0.0
var _time : float = -1.0
var _controller : BossPhaseController

func _physics_process(delta : float) -> void:
	var boss := get_parent() as Enemy
	if boss == null or boss._is_dead or boss.alive_time < start_after:
		return
	if _time < 0.0:
		_time = 0.0
		_center = boss.global_position
		for child in boss.get_children():
			if child is BossPhaseController:
				_controller = child
	_time += delta
	var ramp := smoothstep(0.0, 1.0, _time / maxf(ease_in_time, 0.001))
	var phase := _controller.current_phase() if _controller else 0
	var period := periods[clampi(phase, 0, periods.size() - 1)] if not periods.is_empty() else 10.0
	# 角度を積み上げるので、段階で速さが変わっても、位置は飛ばない
	_angle = fmod(_angle + TAU / maxf(period, 0.1) * ramp * delta, TAU)
	boss.global_position = _center + Vector2(sin(_angle) * size.x, sin(_angle * 2.0) * size.y)
