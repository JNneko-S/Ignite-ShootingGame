extends Node
class_name ThawTrial
## 「雪解けの三つの核」の見届け役(ThawEvent が作る)。核(IceBlock)が全部溶けたら、ごほうび。
## 溶けないまま、画面の下へ流れて消えた核があれば、そこで終わり(ボーナスなし)。

var cores : Array[IceBlock] = []
var reward_points : int = 600000
var reward_items : int = 36
## 核ごとに、最後に見たときに溶けていたか
var _melted : Dictionary = {}

func _process(_delta : float) -> void:
	var all_melted := true
	for core in cores:
		var id := core.get_instance_id() if is_instance_valid(core) else 0
		if is_instance_valid(core):
			_melted[core] = core.melted
			if not core.melted:
				all_melted = false
		else:
			# 消えていた核: 溶けてから消えたのならよい。溶けずに流れて消えたなら、失敗
			if not bool(_melted.get(core, false)):
				queue_free()
				return
	if all_melted and not cores.is_empty():
		_reward()
		queue_free()

func _reward() -> void:
	var tree := get_tree()
	var player := tree.get_first_node_in_group("player") as Node2D
	var at := player.global_position if player else Vector2.ZERO
	EnemyBullet.vanish_all(tree, at, 0.35, true)
	ScreenFlash.play(tree, 0.35)
	FloatingText.spawn(tree, at + Vector2(0, -50), "THAW!", Color(0.7, 0.95, 1.0), 22)
	var score_system := tree.get_first_node_in_group("score_system") as ScoreSystem
	if score_system:
		score_system.spawn_items(at + Vector2(0, -160), reward_points, reward_items, 2.6)
	var camera := tree.get_viewport().get_camera_2d() as StageCamera
	if camera:
		camera.shake(6.0, 0.5)
