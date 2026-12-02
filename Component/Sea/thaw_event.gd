@tool
extends StageEvent
class_name ThawEvent
## 三画面ぶんの横幅を使うギミック「雪解けの三つの核」(Sea Ice Stage)。
## 左・中央・右の、三つの画面に、それぞれ、光る核を抱えた大きな氷塊(氷結核)が、同時に流れてくる。
## イグナイト(単押し・長押し・フェニックスのレーザー)で、三つとも溶かすと、「THAW!」: 画面の弾が全部消えて、大量のスコアアイテムが降る。
## 画面の外の核は、画面の左右のふちの矢印(水色)で場所が分かる。一つでも溶かさずに流れてしまうと、ボーナスはなし。
## 左右の画面へは、自機が動くと、カメラがついていく。

## 三つの核の、ワールドの横位置(左・中央・右の画面の真ん中)
@export var xs : Array[float] = [-374.0, 250.0, 874.0]
## 氷塊の大きさの倍率
@export var block_scale : float = 0.85
## 溶かし切ったときの、アイテムの点の合計と数
@export var reward_points : int = 600000
@export var reward_items : int = 36

func unit_count() -> int:
	return 1

func execute(runner : StageRunner, _unit_index : int) -> void:
	var ground := SeaIceGround.of(runner)
	if ground == null or ground.ground_layer == null:
		return
	var view := CameraView.visible_rect(ground)
	var half := IceBlock.REGION.size * 2.0 * block_scale * 0.5
	var world_y := view.position.y - half.y - 30.0
	var cores : Array[IceBlock] = []
	for x in xs:
		var avoid := SeaIceGround.occupied_rects(ground.get_tree(), 14.0)
		var spot := ground.find_water_spot(Vector2(x, world_y), half, 14.0, avoid, 220.0)
		if is_inf(spot.x):
			continue
		ground.reserve(Rect2(spot - half, half * 2.0))
		var block := IceBlock.new()
		block.scale = Vector2.ONE * block_scale
		block.thaw_core = true
		ground.ground_layer.add_child(block)
		block.position = Vector2(spot.x, spot.y - ground.scrolled)
		cores.append(block)
	if cores.size() < 2:
		for c in cores:
			c.thaw_core = false # 三つ(または二つ)そろわなかったら、ただの氷塊にする
		return
	var trial := ThawTrial.new()
	trial.cores = cores
	trial.reward_points = reward_points
	trial.reward_items = reward_items
	runner.get_tree().current_scene.add_child(trial)
