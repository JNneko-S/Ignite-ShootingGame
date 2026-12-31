extends Node
## 自機を見て動く、難しい動きの雑魚(ひらり・鏡写し・一閃)の土台。敵の子に置く。敵の Pattern は空にしておく。
##   上から入る → とどまって、派生クラスの _think で動く → Stay Time たったら、上へ帰って消える
## 位置は「今カメラに映っている画面」を基準にするので、画面が横に動く面(2面)でも、いつも画面の中にいる。
## 体当たりの当たり判定は付けない。決めた時間で必ず帰るので、ステージの進行を止めない。

## 入ってきて止まる場所(画面の左上から)。SpawnEvent の Offset が足される
@export var station : Vector2 = Vector2(224, 118)
@export var enter_time : float = 0.8
## とどまる時間(秒)
@export var stay_time : float = 9.0
@export var leave_time : float = 0.8

enum AceState { ENTER, ACT, LEAVE }

var _enemy : Enemy
var _shooter : EnemyShooter
var _state : AceState = AceState.ENTER
var _time : float = 0.0
var _from : Vector2
## 今の画面での位置(画面の左上から)。毎フレーム、カメラの位置を足して敵に入れる
var _pos : Vector2

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		set_physics_process(false)
		return
	for child in _enemy.get_children():
		if child is EnemyShooter:
			_shooter = child
	# 2面のように、レーンのぶんのずれが入っていても、画面の中の位置として使う
	station.x = clampf(station.x + fposmod(_enemy.path_offset.x + 312.0, 624.0) - 312.0, 40.0, 408.0)
	station.y += _enemy.path_offset.y
	_from = Vector2(station.x, -50.0)
	_pos = _from
	_place()

func _view() -> Rect2:
	return CameraView.visible_rect(_enemy)

func _place() -> void:
	_enemy.global_position = _view().position + _pos

## 自機の位置(画面の左上から)。いなければ画面の下の真ん中
func _player_pos() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var view := _view()
	return player.global_position - view.position if player else Vector2(view.size.x * 0.5, view.size.y * 0.85)

func _level() -> int:
	return clampi(DifficultyTuning.chosen(), 0, 2)

func _physics_process(delta : float) -> void:
	if _enemy._is_dead:
		set_physics_process(false)
		return
	_time += delta
	match _state:
		AceState.ENTER:
			var t := clampf(_time / enter_time, 0.0, 1.0)
			_pos = _from.lerp(station, 1.0 - pow(1.0 - t, 4.0)) # 急に入って、ふわっと止まる
			if t >= 1.0:
				_state = AceState.ACT
				_time = 0.0
				_begin()
		AceState.ACT:
			_think(delta)
			if _time >= stay_time and _can_leave():
				_state = AceState.LEAVE
				_time = 0.0
				_from = _pos
				_end()
		AceState.LEAVE:
			var t := clampf(_time / leave_time, 0.0, 1.0)
			_pos = _from + Vector2(0.0, -(_from.y + 90.0) * t * t * t) # ためてから、上へ一気に
			if t >= 1.0:
				_enemy.escaped = true
				_enemy.queue_free()
				return
	_place()

## 派生クラスが書く: 動き始めるとき / 毎フレーム / 帰ってもよいか / 帰り始めるとき
func _begin() -> void:
	pass

func _think(_delta : float) -> void:
	pass

func _can_leave() -> bool:
	return true

func _end() -> void:
	if _shooter:
		_shooter.enabled = false
