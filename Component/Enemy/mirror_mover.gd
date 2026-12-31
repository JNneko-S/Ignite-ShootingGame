extends "res://Component/Enemy/ace_mover.gd"
## 鏡写し: 画面の真ん中をはさんで、いつも自機の反対側へ来る。真ん中に入ると、正面に来る。
## 真下へ弾の柱を撃っているあいだは、動きが鈍くなる(柱の形が崩れないように・踏みこむ隙ができるように)

## 反対側へ付いてくる速さ(px/秒)と、柱を撃っているあいだの速さ
@export var follow_speed : float = 300.0
@export var firing_speed : float = 46.0
## 追いつき方(大きいほどぴったり)
@export var sharpness : float = 7.0

var _since_shot : float = 9.0

func _begin() -> void:
	if _shooter:
		_shooter.fired.connect(func() -> void: _since_shot = 0.0)

func _think(delta : float) -> void:
	_since_shot += delta
	_pos.y = station.y + sin(_time * 1.8) * 6.0
	var width := _view().size.x
	var want := clampf(width - _player_pos().x, 36.0, width - 36.0)
	var speed := firing_speed if _since_shot < 0.3 else follow_speed
	var next := lerpf(_pos.x, want, 1.0 - exp(-sharpness * delta))
	_pos.x = move_toward(_pos.x, next, speed * delta)
