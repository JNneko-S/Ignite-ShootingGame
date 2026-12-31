extends Node
class_name MidStageRaidCue
## ステージ進行中の指定時刻に、自機操作を止めず「戦闘中の疑似3D敵飛来」演出を発火する汎用キュー。
## 実敵の出現（StageRunnerのタイムライン）とは独立して、奥行きパースの視覚演出だけを重ねる。

const _Pseudo3DDirector := preload("res://Component/Stage/pseudo3d_director.gd")

@export var trigger_time : float = 11.5
@export var duration : float = 4.2

var _fired : bool = false
var _runner : StageRunner

func _process(_delta : float) -> void:
	if _fired:
		return
	if _runner == null:
		_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
		if _runner == null:
			return
	if not _runner._running:
		return
	if _runner.stage_time >= trigger_time:
		_fired = true
		var dir = _Pseudo3DDirector.new()
		get_parent().add_child(dir)
		dir.finished.connect(dir.queue_free)
		dir.play_mid_stage_raid(duration)
		set_process(false)
