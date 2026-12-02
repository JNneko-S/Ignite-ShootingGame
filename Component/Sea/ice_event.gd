@tool
extends StageEvent
class_name IceEvent
## 氷塊(IceBlock)を、画面の上の端のすぐ外に出す(Sea Ice Stage)。SeaIceGround の地面と一緒に流れる。
## 背景の島(氷の台地)や、ほかの氷塊に重ならないよう、海の部分を調べて、x を左右にずらして置く(置けなければ出さない)。
## x は、ワールドの横位置(真ん中の画面の真ん中が 250 くらい。3画面なら左の画面は -200、右の画面は 700 くらい)。
## count を 2 以上にすると、spacing ずつ右へずらして、横に並べる。

@export var x : float = 250.0
@export var count : int = 1
@export var spacing : float = 260.0
## 氷塊の大きさの倍率(1 が標準)
@export var block_scale : float = 0.7
## ほかのものとの間を空ける距離(px)
@export var margin : float = 14.0
## 氷漬けの軍団: 溶けると、中から出てくる敵と、その数(空なら、ただの氷塊)
@export var payload_scene : PackedScene
@export var payload_count : int = 0

func unit_count() -> int:
	return 1

func execute(runner : StageRunner, _unit_index : int) -> void:
	var ground := SeaIceGround.of(runner)
	if ground == null or ground.ground_layer == null:
		return
	var view := CameraView.visible_rect(ground)
	var half := IceBlock.REGION.size * 2.0 * block_scale * 0.5
	var world_y := view.position.y - half.y - 20.0
	for i in count:
		var avoid := SeaIceGround.occupied_rects(ground.get_tree(), margin)
		var spot := ground.find_water_spot(Vector2(x + i * spacing, world_y), half, margin, avoid)
		if is_inf(spot.x):
			continue # 重ならない場所がなければ、出さない
		ground.reserve(Rect2(spot - half, half * 2.0))
		var block := IceBlock.new()
		block.scale = Vector2.ONE * block_scale
		block.payload_scene = payload_scene
		block.payload_count = payload_count
		ground.ground_layer.add_child(block)
		# GroundLayer は、流れた距離だけ下へずれているので、そのぶんを引いて置く
		block.position = Vector2(spot.x, spot.y - ground.scrolled)
