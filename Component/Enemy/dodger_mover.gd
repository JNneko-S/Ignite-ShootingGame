extends "res://Component/Enemy/ace_mover.gd"
## ひらり: 自機の正面に来たがるが、正面に入られて少したつと、すっと横へ逃げる。逃げた直後は、しばらく動けない(撃ちどき)。
## 壁際へ追い込むと、自機の頭の上を越えて、反対側へ逃げる。

## 正面に入られてから逃げるまで / 逃げたあと動けない時間(秒)。EASY, NORMAL, HARD の順
@export var react_time : Array[float] = [0.45, 0.32, 0.22]
@export var tired_time : Array[float] = [1.7, 1.3, 1.05]
## 横のずれがこの幅(px)に入ったら「正面」
@export var front_width : float = 30.0
@export var dash_distance : float = 116.0
@export var dash_time : float = 0.36
## 正面へ寄ってくる速さ(px/秒)
@export var stalk_speed : float = 80.0

var _aligned : float = 0.0
var _tired : float = 0.4
var _dash : float = -1.0
var _dash_from : float = 0.0
var _dash_to : float = 0.0

func _think(delta : float) -> void:
	if _shooter:
		_shooter.suppressed = _tired <= 0.0 # 撃つのは、逃げたあとの動けないあいだだけ
	_pos.y = station.y + sin(_time * 2.6) * 7.0
	if _dash >= 0.0:
		_dash += delta / dash_time
		var t := clampf(_dash, 0.0, 1.0)
		_pos.x = lerpf(_dash_from, _dash_to, 1.0 - pow(2.0, -9.0 * t) * (1.0 - t)) # 出だしが一番速く、すっと止まる
		if t >= 1.0:
			_dash = -1.0
			_tired = tired_time[_level()]
			_aligned = 0.0
		return
	if _tired > 0.0:
		_tired -= delta
		return
	var gap := _player_pos().x - _pos.x
	if absf(gap) < front_width:
		_aligned += delta
		if _aligned >= react_time[_level()]:
			_start_dash(gap)
	else:
		_aligned = 0.0
		_pos.x = move_toward(_pos.x, _player_pos().x, stalk_speed * delta)

func _start_dash(gap : float) -> void:
	var width := _view().size.x
	var side := -signf(gap) if absf(gap) > 2.0 else (1.0 if _pos.x < width * 0.5 else -1.0)
	var to := _pos.x + side * dash_distance
	if to < 38.0 or to > width - 38.0:
		to = _pos.x - side * dash_distance * 1.5 # 壁際: 自機の上を越えて、反対へ
	_dash_from = _pos.x
	_dash_to = clampf(to, 38.0, width - 38.0)
	_dash = 0.0

func _can_leave() -> bool:
	return _dash < 0.0
