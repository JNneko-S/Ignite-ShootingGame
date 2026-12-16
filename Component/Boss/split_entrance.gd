extends Node
class_name SplitEntrance
## 「分離砲台」の登場(二周目1面の中ボス)。ボス(Enemy)の子に置く。
##   1. 左右に分かれた機体が、画面の両側の外から飛んでくる
##   2. 少し手前で一度ためて、真ん中で一気に合体する(閃光・衝撃波・画面の揺れ)
##   3. 合体してから撃ち始める(合体するまで、弾は撃たず、こちらの弾も当たらない)
## 移動パターンは、出現する位置と、最初の降下だけを差し替えて使う(待って、帰るところは同じ)。

## 合体する高さ(画面の上の端から px)
@export var arrive_y : float = 140.0
## 飛んでくる時間・ためる時間・合体の時間(秒)
@export var fly_time : float = 1.0
@export var hold_time : float = 0.35
@export var dock_time : float = 0.18
## ためる位置の、左右の開き(px)
@export var gap : float = 56.0

var _enemy : Enemy
var _hidden : Array[CanvasItem] = []
var _areas : Array[Area2D] = []
var _shooters : Array[EnemyShooter] = []
var _halves : Array[Node2D] = []

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null or _enemy.pattern == null:
		return
	# 親の _ready より先に呼ばれる: 移動パターンを、最初から合体の位置にいる形へ差し替える
	var pattern := _enemy.pattern.duplicate(true) as MovePattern
	if not pattern.steps.is_empty():
		var first := pattern.steps[0]
		pattern.override_start_position = true
		pattern.start_position = Vector2(first.target.x, arrive_y)
		first.target = pattern.start_position
		first.duration = 0.05
	_enemy.pattern = pattern
	_run.call_deferred()

func _run() -> void:
	if not is_instance_valid(_enemy):
		return
	_set_present(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(_enemy):
		return
	var view := CameraView.visible_rect(_enemy)
	for side in [-1.0, 1.0]:
		var half := _make_half(side)
		get_tree().current_scene.add_child(half)
		half.global_position = Vector2(view.get_center().x + side * (view.size.x * 0.5 + 120.0), _enemy.global_position.y - 70.0)
		_halves.append(half)
		var tween := half.create_tween()
		tween.tween_property(half, "global_position", _enemy.global_position + Vector2(side * gap, 0.0), fly_time)\
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tween.tween_interval(hold_time)
		tween.tween_property(half, "global_position", _enemy.global_position, dock_time)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(fly_time + hold_time + dock_time, false).timeout
	for half in _halves:
		half.queue_free()
	_halves.clear()
	if not is_instance_valid(_enemy):
		return
	_set_present(true)
	Explosion.spawn(get_tree(), Explosion.WAVE, _enemy.global_position, 2.0)
	SpriteShake.shake(_enemy, 6.0)
	var camera := StageCamera.of(_enemy)
	if camera:
		camera.shake(8.0, 0.35)

## ボスの本体を、出す(true)・隠して当たらず撃たない状態にする(false)
func _set_present(on : bool) -> void:
	if not on:
		for child in _enemy.get_children():
			if child is CanvasItem and child.visible:
				_hidden.append(child)
		for node in _enemy.find_children("*", "Area2D", true, false):
			var area := node as Area2D
			if area.monitoring or area.monitorable:
				_areas.append(area)
		for node in _enemy.find_children("*", "", true, false):
			if node is EnemyShooter and not node.suppressed:
				_shooters.append(node)
	for item in _hidden:
		if is_instance_valid(item):
			item.visible = on
	for area in _areas:
		if is_instance_valid(area):
			area.set_deferred("monitoring", on)
			area.set_deferred("monitorable", on)
	for shooter in _shooters:
		if is_instance_valid(shooter):
			shooter.suppressed = not on

## ボスの絵の、左(-1)か右(1)の半分
func _make_half(side : float) -> Node2D:
	var root := Node2D.new()
	root.z_index = 2
	for child in _enemy.get_children():
		var sprite := child as Sprite2D
		if sprite == null or sprite.texture == null:
			continue
		var size := sprite.texture.get_size() / Vector2(maxi(sprite.hframes, 1), maxi(sprite.vframes, 1))
		var half := Sprite2D.new()
		half.texture = sprite.texture
		half.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		half.modulate = sprite.modulate
		half.region_enabled = true
		half.region_rect = Rect2(Vector2(0.0 if side < 0.0 else size.x * 0.5, 0.0), Vector2(size.x * 0.5, size.y))
		half.scale = sprite.scale
		half.position = sprite.position + Vector2(side * size.x * 0.25 * sprite.scale.x, 0.0)
		root.add_child(half)
	return root

func _exit_tree() -> void:
	for half in _halves:
		if is_instance_valid(half):
			half.queue_free()
