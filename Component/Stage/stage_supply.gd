extends Node
## ボス戦の前の補給。タイムラインの StageSignalEvent(signal_name)で、アイテムを画面の上のほうに出す。
## アイテムは自機へ吸い寄せられる。

@export var signal_name : String = "supply"
## 出すアイテム。回復(イグナイトのレベルが 3 より低ければ 3 まで戻す)と、子機2つ
@export var items : Array[PackedScene] = [
	preload("res://GameScene/Item/power_up_heal.tscn"),
	preload("res://GameScene/Item/power_up_option_pair.tscn"),
]
## 出す高さ(画面の高さに対する割合。上が 0)
@export var height_ratio : float = 0.3

func _ready() -> void:
	_connect_runner.call_deferred()

func _connect_runner() -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner:
		runner.stage_signal.connect(_on_stage_signal)

func _on_stage_signal(name_ : String, _text : String) -> void:
	if name_ != signal_name:
		return
	var view := CameraView.visible_rect(get_parent() as CanvasItem)
	var at := Vector2(view.get_center().x, view.position.y + view.size.y * height_ratio)
	for i in items.size():
		if items[i] == null:
			continue
		var item := items[i].instantiate() as Node2D
		get_tree().current_scene.add_child.call_deferred(item)
		item.set_deferred(&"global_position", at + Vector2((i - (items.size() - 1) * 0.5) * 48.0, 0.0))
