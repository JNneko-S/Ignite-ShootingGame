extends Node
class_name LeaderLink
## 親分がいなくなったら、持ち主の敵(この部品の親)も、撃つのをやめて消える。
## ブラッドスワンが呼ぶ翼のブラックスワンズのように、親分のそばでだけ働く敵に付ける。
## 親分は Leader Group のグループに入れておく(倒されても、画面の外へ去っても、いなくなったら消える)

## 親分のグループ
@export var leader_group : StringName = &"blood_swan"
## 出てから、親分を探し始めるまでの時間(秒)
@export var grace : float = 1.5
## 消えるまでの時間(秒。薄くなって消える)
@export var fade_time : float = 0.7

var _age : float = 0.0
var _check_in : float = 0.0
var _leaving : bool = false
## 二周目の親分(ブラッドスワン)と息を合わせている: 体当たりで撃つのをやめているか
var _holding : bool = false

func _physics_process(delta : float) -> void:
	if _leaving:
		return
	_age += delta
	if _age >= grace and RunConfig.loop >= 2:
		_keep_time_with_leader()
		if _leaving:
			return
	_check_in -= delta
	if _age < grace or _check_in > 0.0:
		return
	_check_in = 0.3
	for node in get_tree().get_nodes_in_group(leader_group):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			return
	_leave()

## 二周目: 親分が体当たりしているあいだは撃たず、戻ったら2機そろって撃ち直す。親分が暴走(RAMPAGE)したら、画面の外へ退避する
func _keep_time_with_leader() -> void:
	var owner_enemy := get_parent() as Enemy
	var leader := get_tree().get_first_node_in_group(leader_group)
	if owner_enemy == null or leader == null:
		return
	var diving := false
	for child in leader.get_children():
		if child is BossRampage and child.is_active():
			_leaving = true
			owner_enemy.retreat()
			return
		if child is AfterburnerDive and child.is_diving():
			diving = true
	if diving == _holding:
		return
	_holding = diving
	for node in owner_enemy.find_children("*", "", true, false):
		if node is EnemyShooter:
			var shooter := node as EnemyShooter
			shooter.suppressed = diving
			if diving:
				shooter.stop()
			else:
				shooter.set_patterns(shooter.patterns, shooter.sequence)

## 撃つのをやめて、薄くなって消える(倒した扱いにはしない)
func _leave() -> void:
	_leaving = true
	var owner_enemy := get_parent() as Node2D
	if owner_enemy == null:
		return
	for node in owner_enemy.find_children("*", "", true, false):
		if node is EnemyShooter:
			(node as EnemyShooter).enabled = false
	var tween := owner_enemy.create_tween()
	tween.tween_property(owner_enemy, "modulate:a", 0.0, fade_time)
	tween.tween_callback(owner_enemy.queue_free)
