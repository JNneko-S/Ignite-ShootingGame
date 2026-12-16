extends Node
## ヌクレオの第二形態に入ったときのレーザー雑魚。まず真ん中に6本、続けて左右が埋まる12本。
## 終わったら(全部帰るか、倒されたら) finished を出す。ボスが倒されたら、雑魚もすぐ消える。

signal finished

const CENTER : PackedScene = preload("res://GameScene/Enemy/Laser/drone_nucleo_center.tscn")
const LEFT : PackedScene = preload("res://GameScene/Enemy/Laser/drone_nucleo_left.tscn")
const RIGHT : PackedScene = preload("res://GameScene/Enemy/Laser/drone_nucleo_right.tscn")
## 真ん中の6本を出してから、左右を出すまで(秒)。真ん中が撃ち終わるころに、左右の予告が出る
const SIDE_DELAY : float = 2.2

var boss : Enemy
var _drones : Array[Node] = []

func _ready() -> void:
	_run()

func _run() -> void:
	_spawn(CENTER, 6)
	await get_tree().create_timer(SIDE_DELAY, false).timeout
	if not is_inside_tree():
		return
	_spawn(LEFT, 6)
	_spawn(RIGHT, 6)
	while is_inside_tree() and _drones.any(func(d) -> bool: return is_instance_valid(d)):
		await get_tree().create_timer(0.2, false).timeout
	if is_inside_tree():
		finished.emit()

func _spawn(scene : PackedScene, count : int) -> void:
	for i in count:
		var drone := scene.instantiate() as Enemy
		drone.unit_index = i
		get_tree().current_scene.add_child(drone)
		_drones.append(drone)

func _process(_delta : float) -> void:
	if boss == null or not is_instance_valid(boss) or boss.hp_component.hp <= 0:
		cancel()

## やめる(ボスが倒された・次の段階に入った)
func cancel() -> void:
	for drone in _drones:
		if is_instance_valid(drone):
			drone.queue_free()
	_drones.clear()
	queue_free()
