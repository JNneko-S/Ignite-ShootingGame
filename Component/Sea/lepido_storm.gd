extends Node
class_name LepidoStorm
## レピドの第二形態に入ると、台風が出てくる(第三形態に入ると消える)。ボスが倒れたときも消す。ボス(Enemy)の子に置く。
## ステージの "typhoon_on" / "typhoon_off" シグナルを、StageRunner から出す(Typhoon が受ける)。
@export var typhoon_id : String = "A"
## 台風を出す形態(0 から数える)と、消す形態
@export var on_phase : int = 1
@export var off_phase : int = 2

var _runner : StageRunner

func _ready() -> void:
	var enemy := get_parent() as Enemy
	if enemy == null:
		return
	_connect.call_deferred(enemy)

func _connect(enemy : Enemy) -> void:
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	for child in enemy.get_children():
		if child is BossPhaseController:
			child.phase_started.connect(_on_phase)
	enemy.died.connect(func(_e : Enemy) -> void: _send("typhoon_off", ""))

func _on_phase(index : int) -> void:
	if index == on_phase:
		_send("typhoon_on", typhoon_id)
	elif index == off_phase:
		_send("typhoon_off", typhoon_id)

func _send(signal_name : String, text : String) -> void:
	if is_instance_valid(_runner):
		_runner.emit_stage_signal(signal_name, text)
