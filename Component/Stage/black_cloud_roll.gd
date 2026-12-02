extends Node
class_name BlackCloudRoll
## ANOTHER だけの演出: 中ボス戦のあいだ、黒い雲が画面に立ちこめる(遊びを邪魔しない薄さ)。中ボス(Enemy)の子に置く。
## 雲は敵より手前・弾より奥に描くので、弾は暗くならない。中ボスが倒れる(消える)と、雲は晴れていく。
const _CloudOverlay := preload("res://Component/Stage/cloud_overlay.gd")

## 立ちこめる量(0〜1)と、湧く・晴れるまでの時間(秒)
@export_range(0.0, 1.0, 0.01) var amount : float = 0.32
@export var fade_in : float = 4.0
@export var fade_out : float = 3.0

var _cloud : Node2D
var _left : bool = false

func _ready() -> void:
	if not HazardRank.active:
		queue_free()
		return
	var enemy := get_parent() as Enemy
	if enemy == null:
		return
	_cloud = _CloudOverlay.new()
	_cloud.cloud_z_index = 3
	_cloud.haze_scale = 0.35
	get_tree().current_scene.add_child(_cloud)
	_cloud.roll_to(amount, fade_in)
	enemy.died.connect(func(_e : Enemy) -> void: _leave())
	enemy.tree_exiting.connect(_leave)

func _leave() -> void:
	if _left:
		return
	_left = true
	if is_instance_valid(_cloud):
		_cloud.roll_to(0.0, fade_out, true)
