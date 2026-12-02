@tool
extends SpawnEvent
class_name IceTurretEvent
## 凍った砲台など、地上の敵を、島の氷の上だけに出す(Sea Ice Stage)。使い方は SpawnEvent と同じ。
## Offset の x で「だいたいの横位置」(出現の真ん中の画面の x = 240 からのずれ)を決める。その位置が氷でなければ、左右にずらして、氷の上の位置を探す。
## 見つからなければ、出さない。Count 体は、Interval 秒おきに、それぞれ探す。

## 探す範囲(左右に、どこまでずらすか。px)
@export var search_range : float = 300.0

func execute(runner : StageRunner, unit_index : int) -> void:
	var ground := SeaIceGround.of(runner)
	if ground == null:
		super.execute(runner, unit_index)
		return
	var view := CameraView.visible_rect(ground)
	var world_x := 240.0 + offset.x + offset_step.x * unit_index
	var spot := ground.find_ice_spot(Vector2(world_x, view.position.y - 40.0), Vector2(64.0, 58.0), search_range, SeaIceGround.occupied_rects(runner.get_tree(), 14.0))
	if is_inf(spot.x):
		return
	ground.reserve(Rect2(spot - Vector2(64.0, 58.0), Vector2(128.0, 116.0))) # 同じイベントの次の敵が、重ならないように
	var saved_offset := offset
	var saved_step := offset_step
	offset = Vector2(spot.x - 240.0, offset.y)
	offset_step = Vector2.ZERO
	super.execute(runner, unit_index)
	offset = saved_offset
	offset_step = saved_step
