extends Node2D
class_name ParkedBossDecoy
## ボスが出てくる前から、ステージの地面に止まって見えている、ボスの姿(飾り。当たらない・撃たない)。ステージのシーンに置く。
## 背景(BackgroundScroller)の上の端 = 繰り返しの絵とのつなぎ目 から、Offset From Top だけずらした地面に乗って、背景と一緒に流れる。
## ボスが出てきたら(StageRunner の boss_spawned)、消える。画面の下へ流れて見えなくなったときも消える。

## 姿を借りるボスのシーン(その VisualRoot だけを、当たり判定や動きを外して使う)
@export var boss_scene : PackedScene
## つなぎ目からのずれ(px。+ が下)
@export var offset_from_top : Vector2 = Vector2(0, 170)
## オンなら、つなぎ目ではなく、背景(BackgroundScroller)から見た Anchor Y の高さに置く(横は Offset From Top の x)
@export var use_anchor_y : bool = false
@export var anchor_y : float = 0.0
## 止まっているときの色(少し暗くして、地面になじませる)
@export var tint : Color = Color(0.82, 0.82, 0.82)

var _scroller : Node2D
var _join_y : float = NAN

func _ready() -> void:
	add_to_group("parked_boss_decoy")
	modulate = tint
	_build()
	_setup.call_deferred()

func _build() -> void:
	if boss_scene == null:
		return
	var boss := boss_scene.instantiate()
	var visual := boss.get_node_or_null("VisualRoot") as Node2D
	if visual == null:
		boss.free()
		return
	boss.remove_child(visual)
	visual.owner = null
	boss.free()
	# 当たり判定・砲台の動き・部位の仕組みは外して、絵だけにする
	for node in visual.find_children("*", "", true, false):
		if not is_instance_valid(node):
			continue # 親と一緒に、もう消えた
		if node is CollisionObject2D or node is CollisionShape2D or node is Timer:
			node.get_parent().remove_child(node)
			node.free()
	for node in visual.find_children("*", "", true, false):
		if node.get_script() != null:
			node.set_script(null)
	z_index = 0
	add_child(visual)
	# 地上の敵(戦車)は、この姿をよけて走る。下に入ってしまったら、横へ抜け出す(くぐらせない)
	for node in visual.find_children("*", "Sprite2D", true, false):
		node.add_to_group(GroundObstacles.GROUP)
		node.add_to_group(GroundObstacles.SOLID_GROUP)

func _setup() -> void:
	_scroller = get_tree().get_first_node_in_group("background_scroller") as Node2D
	if _scroller == null:
		queue_free()
		return
	var loop : Sprite2D = _scroller.get("loop_sprite")
	if loop == null or loop.texture == null:
		queue_free()
		return
	# つなぎ目(繰り返しの絵の下の端)。繰り返しが始まっても、この位置は動かない
	_join_y = loop.position.y + loop.get_rect().end.y * loop.scale.y
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner:
		# 姿を借りたボスが出てきたときだけ消える(ほかのボス・中ボスでは消えない)
		runner.boss_spawned.connect(func(enemy, _n, _t) -> void:
			if is_instance_valid(enemy) and boss_scene and enemy.scene_file_path == boss_scene.resource_path:
				_vanish())
	_follow()

func _process(_delta : float) -> void:
	_follow()

func _follow() -> void:
	if _scroller == null or is_nan(_join_y):
		return
	var view := CameraView.visible_rect(self)
	var local_y := anchor_y if use_anchor_y else _join_y + offset_from_top.y
	# 横は地面の絵に合わせる(カメラの横移動・背景の横揺れと一緒に動き、地面に乗って見える)
	global_position = Vector2(_ground_x() + offset_from_top.x, _scroller.global_position.y + local_y)
	if global_position.y > view.end.y + 400.0:
		queue_free() # 画面の下へ流れて、見えなくなった

## 地面の絵("ground" グループ)の横の中心。なければ、最初に地面があった位置(カメラの真ん中)
var _fallback_x : float = NAN
func _ground_x() -> float:
	var ground := get_tree().get_first_node_in_group("ground") as Node2D
	if ground and _scroller.is_ancestor_of(ground):
		return ground.global_position.x
	if is_nan(_fallback_x):
		_fallback_x = CameraView.visible_rect(self).get_center().x
	return _fallback_x

func _vanish() -> void:
	if not is_inside_tree():
		return
	var view := CameraView.visible_rect(self)
	if global_position.y - 200.0 > view.end.y:
		queue_free()
		return
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.3)
	fade.tween_callback(queue_free)
