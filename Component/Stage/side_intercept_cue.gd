extends Node
class_name SideInterceptCue
## ステージ3中ボス（ブラックスワンズ）WARNING のタイミングで、
## 「横視点から敵が飛来 → トップダウンへカメラ旋回してバトル突入」疑似3D演出を自動発火するキュー。

const _Pseudo3DDirector := preload("res://Component/Stage/pseudo3d_director.gd")
const _SWANS_TEX := preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/makebead-256x256.png")

@export var trigger_signal : String = "warning"
@export var sky_theme : int = 0
@export var duration : float = 2.15
@export var enemy_count : int = 2
@export var enemy_scale : float = 0.58
@export var enemy_faces_up : bool = true

var _fired : bool = false
var _director : Node = null

func _ready() -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner == null and get_parent():
		runner = get_parent().get_node_or_null("StageRunner") as StageRunner
	if runner:
		runner.stage_signal.connect(_on_stage_signal)

func _on_stage_signal(sig_name : String, _text : String) -> void:
	if _fired or sig_name != trigger_signal:
		return
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	# ステージ3の中ボス「ブラックスワンズ」WARNING (t ≈ 49.0s) のみ反応（終盤ボスWARNINGとは干渉しない）
	if runner and runner.stage_time > 75.0:
		return
	_fired = true
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		return
	_director = _Pseudo3DDirector.new()
	get_parent().add_child(_director)
	_director.play_side_intercept(player, _SWANS_TEX, enemy_count, sky_theme, duration, enemy_scale, enemy_faces_up)
	_director.finished.connect(func() -> void:
		if is_instance_valid(_director):
			_director.queue_free()
			_director = null)
