extends Sprite2D
class_name LepidoTurret
## レピド(全域対応型潜水艦)の砲塔・ハッチの絵。胴体の Sprite2D の子に置き、胴体の穴(砲塔の台座)に合わせる。
##   AIM   … 自機の方へ、ゆっくり向く(絵の砲身は下向きが前提)。kick() で撃ったときの反動(フレーム 1→最後→0)
##   HATCH … ふだんは閉じている(フレーム 0)。open() で最後のフレームまで開き、close() で閉じる
## 主砲(Main)は、LepidoAttacks が muzzle() の位置から弾幕を撃つ。

enum Kind { AIM, HATCH }

@export var kind : Kind = Kind.AIM
## 向ける角度の上限(度。真下から左右へ)と、向きの追いつく速さ
@export var aim_limit_deg : float = 75.0
@export var turn_speed : float = 3.0
## 砲口までの距離(絵の中心から、砲身の向きへ。絵の px)
@export var muzzle_length : float = 20.0
## アニメーションの 1 フレームの秒数
@export var frame_time : float = 0.05

var _target_frame : int = 0
var _anim_left : float = 0.0
var _kicking : bool = false

func _ready() -> void:
	frame = 0

## 砲口の位置(世界)
func muzzle() -> Vector2:
	return to_global(Vector2(0.0, muzzle_length))

## 砲身の向き(世界の角度)
func aim_direction() -> Vector2:
	return (to_global(Vector2(0.0, muzzle_length)) - global_position).normalized()

## 撃ったときの反動
func kick() -> void:
	if kind != Kind.AIM or hframes <= 1:
		return
	_kicking = true
	frame = 1
	_anim_left = frame_time

## ハッチを開く・閉じる
func open() -> void:
	_target_frame = hframes - 1

func close() -> void:
	_target_frame = 0

func _process(delta : float) -> void:
	if kind == Kind.AIM:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player:
			# 親(胴体)の回転を引いて、自分の回転を決める(砲身は、絵の下向き = +y)
			var want : float = (player.global_position - global_position).angle() - PI * 0.5 - get_parent().global_rotation if get_parent() is Node2D else 0.0
			want = clampf(wrapf(want, -PI, PI), -deg_to_rad(aim_limit_deg), deg_to_rad(aim_limit_deg))
			rotation = lerp_angle(rotation, want, 1.0 - exp(-turn_speed * delta))
		if _kicking:
			_anim_left -= delta
			if _anim_left <= 0.0:
				_anim_left = frame_time
				frame = frame + 1 if frame + 1 < hframes else 0
				if frame == 0:
					_kicking = false
	elif frame != _target_frame:
		_anim_left -= delta
		if _anim_left <= 0.0:
			_anim_left = frame_time * 1.6
			frame += signi(_target_frame - frame)
