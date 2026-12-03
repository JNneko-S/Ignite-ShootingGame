@tool
extends SpawnEvent
class_name IceTurretEvent
## 凍った砲台など、地上の敵を、島の氷の上だけに出す(Sea Ice Stage)。使い方は SpawnEvent と同じ。
## Offset の x で「だいたいの横位置」(出現の真ん中の画面の x = 240 からのずれ)を決める。その位置が氷でなければ、左右にずらして、氷の上の位置を探す。
## 見つからなければ、出さない。Count 体は、Interval 秒おきに、それぞれ探す。

## 探す範囲(左右に、どこまでずらすか。px)
@export var search_range : float = 300.0
## 敵 1 体ぶんの場所の大きさの半分(px。重ならないように、この四角を取っておく)
@export var half_size : Vector2 = Vector2(64.0, 58.0)
## その高さに氷がなければ、画面の上の外の、もっと上(これだけずつ上へ)でも探す回数
@export var rows_above : int = 0
@export var row_step : float = 70.0

func execute(runner : StageRunner, unit_index : int) -> void:
	var ground := SeaIceGround.of(runner)
	if ground == null:
		super.execute(runner, unit_index)
		return
	var view := CameraView.visible_rect(ground)
	var world_x := 240.0 + offset.x + offset_step.x * unit_index
	var avoid := SeaIceGround.occupied_rects(runner.get_tree(), 14.0)
	var spot := Vector2(INF, INF)
	var found_row := 0
	for row in rows_above + 1:
		found_row = row
		spot = ground.find_ice_spot(Vector2(world_x, view.position.y - 40.0 - row_step * row), half_size, search_range, avoid)
		if not is_inf(spot.x):
			break
	if is_inf(spot.x):
		return
	ground.reserve(Rect2(spot - half_size, half_size * 2.0)) # 同じイベントの次の敵が、重ならないように
	var saved_offset := offset
	var saved_step := offset_step
	offset = Vector2(spot.x - 240.0, offset.y - row_step * found_row) # 上の段で見つけたら、そのぶん上から出す
	offset_step = Vector2.ZERO
	super.execute(runner, unit_index)
	offset = saved_offset
	offset_step = saved_step
