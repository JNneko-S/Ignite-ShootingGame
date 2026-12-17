extends Node
## ブラッドスワンと翼の子機の連携攻撃。ブラッドスワン(Enemy)の子に置く。子機は、この部品の指示でだけ撃つ。
##   1. ワインダー … 親分のいつもの弾幕と、子機の細いワインダー(道)を重ねる
##   2. 子機の番   … 親分は手を止めて、子機が左右交互に自機狙いの扇を撃つ
##   3. 休み
## 子機がいないあいだは、親分はいつもどおり撃つ。

const WINDER : Array[ShotPattern] = [
	preload("res://Resources/ShotPatterns/Stage4/BloodSwan/bs_wing_winder.tres"),
	preload("res://Resources/ShotPatterns/Stage4/BloodSwan/bs_wing_winder_another.tres"),
]
const FAN : ShotPattern = preload("res://Resources/ShotPatterns/Stage4/BloodSwan/bs_wing_fan.tres")

## 子機が出てから、始めるまで / ワインダーの時間 / 親分が手を止めてから子機が撃つまで / 子機の番の時間 / 休み(秒)
@export var first_delay : float = 1.0
@export var winder_time : float = 5.5
@export var turn_gap : float = 0.8
@export var fan_time : float = 2.6
@export var rest_time : float = 1.8
## 右の子機の扇を、左より遅らせる時間(秒)
@export var fan_offset : float = 0.28

var _boss : Enemy
var _main : EnemyShooter
var _time : float = 0.0
## 今の場面(-1 = 子機がいない、0 = ワインダー、1 = 手を止める、2 = 子機の扇、3 = 休み)
var _act : int = -1

func _ready() -> void:
	_boss = get_parent() as Enemy
	if _boss:
		_main = _boss.get_node_or_null("EnemyShooterComponent") as EnemyShooter

func _physics_process(delta : float) -> void:
	if _main == null:
		return
	var wings := _wings()
	if wings.is_empty() or _boss._is_dead or _boss_busy():
		_release(wings)
		return
	_time += delta
	var lengths : Array[float] = [winder_time, turn_gap, fan_time, rest_time]
	if _act < 0:
		if _time >= first_delay:
			_enter(0, wings)
	elif _time >= lengths[_act]:
		_enter((_act + 1) % 4, wings)

func _enter(act : int, wings : Array[EnemyShooter]) -> void:
	_act = act
	_time = 0.0
	_main.suppressed = act == 1 or act == 2
	for i in wings.size():
		match act:
			0:
				wings[i].set_patterns(WINDER)
			2:
				var fan := FAN.duplicate() as ShotPattern
				fan.start_delay += fan_offset * i
				wings[i].set_patterns([fan])
			_:
				wings[i].set_patterns([])

## 子機がいなくなった・親分が突進や暴走をしている: 子機を黙らせて、親分を元に戻す
func _release(wings : Array[EnemyShooter]) -> void:
	_time = 0.0
	if _act < 0:
		return
	_act = -1
	_main.suppressed = false
	for shooter in wings:
		shooter.set_patterns([])

## 左の子機から順に並べた砲口
func _wings() -> Array[EnemyShooter]:
	var nodes := get_tree().get_nodes_in_group(&"blood_swan_wing")
	nodes.sort_custom(func(a : Node2D, b : Node2D) -> bool: return a.global_position.x < b.global_position.x)
	var out : Array[EnemyShooter] = []
	for node in nodes:
		var shooter := node.get_node_or_null("EnemyShooterComponent") as EnemyShooter
		if shooter and not node.is_queued_for_deletion() and not (node as Enemy)._is_dead:
			out.append(shooter)
	return out

func _boss_busy() -> bool:
	for child in _boss.get_children():
		if child is BossRampage and child.is_active():
			return true
		if child is AfterburnerDive and child.is_diving():
			return true
	return false
