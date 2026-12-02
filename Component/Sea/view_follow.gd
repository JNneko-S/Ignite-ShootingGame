extends Node
class_name ViewFollow
## 横に広いステージ(左右にも画面がある Sea Ice Stage)で、敵(ボス・中ボス)が、カメラの横の動きについていく部品。敵(Enemy)の子に置く。
## 自機の動きでカメラが左右へ動いても、敵は画面から外れずに、移動パターンどおりの位置(カメラから見た位置)にいる。
## 出てきたときのカメラの真ん中を基準にして、そこからのずれを Enemy の Sway Offset に入れる。
## Follow Ratio を 1 より小さくすると、カメラに遅れてついていく(完全には追わない)。

@export_range(0.0, 1.0, 0.05) var follow_ratio : float = 1.0

var _enemy : Enemy
var _origin_x : float = NAN

func _ready() -> void:
	_enemy = get_parent() as Enemy

func _physics_process(_delta : float) -> void:
	if _enemy == null or not is_instance_valid(_enemy):
		return
	var view := CameraView.visible_rect(_enemy)
	var center_x := view.get_center().x
	if is_nan(_origin_x):
		_origin_x = center_x
	_enemy.sway_offset.x = (center_x - _origin_x) * follow_ratio
