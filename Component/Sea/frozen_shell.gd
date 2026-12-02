extends Node
class_name FrozenShell
## 氷に閉じこめられた敵(Sea Ice Stage)。敵(Enemy)の子に置く。
##   ・凍っているあいだは、自機の弾が当たらず、撃ってもこない(氷のドームに閉じこもっている)
##   ・イグナイトの焼却範囲(単押し・長押しとも)や、フェニックスのイグナイトレーザーに触れると、氷が溶けてドームが開き、動き出す
##   ・絵は、氷のドームが開いていく連続のコマ(Ice Cannon)。Sprite2D の hframes を使う
## 敵シーンの Sprite2D(Ice Cannon_strip11)を使う。

## 氷が溶ける範囲に入るための、焼却範囲との距離(敵の位置から、px)
@export var melt_radius : float = 34.0
## ドームが開くまでの時間(秒)
@export var open_time : float = 0.9

var _enemy : Enemy
var _sprite : Sprite2D
var frozen : bool = true

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	_sprite = _enemy.get_node_or_null("Sprite2D") as Sprite2D
	if _sprite:
		_sprite.frame = 0
	_enemy.add_to_group("frozen_enemy")
	_freeze.call_deferred()

func _freeze() -> void:
	if not is_instance_valid(_enemy):
		return
	_enemy.hurtbox.set_deferred("monitorable", false)
	for node in _enemy.find_children("*", "EnemyShooter", true, false):
		(node as EnemyShooter).suppressed = true
		(node as EnemyShooter).stop()

func _physics_process(_delta : float) -> void:
	if not frozen or not is_instance_valid(_enemy) or _enemy._is_dead:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		var aura = player.get("ignite_aura")
		if aura != null and aura.is_active() and aura.global_position.distance_to(_enemy.global_position) <= aura.current_radius() + melt_radius:
			melt()
			return
	for node in get_tree().get_nodes_in_group("beam_blocker"):
		if node is IgniteLaser:
			var rect : Rect2 = (node as IgniteLaser).beam_rect()
			if rect.size != Vector2.ZERO and rect.grow(melt_radius).has_point(_enemy.global_position):
				melt()
				return

## 氷が溶けて、ドームが開く。開ききったら、当たるようになり、撃ち始める
func melt() -> void:
	if not frozen:
		return
	frozen = false
	Explosion.spawn(get_tree(), Explosion.WAVE, _enemy.global_position, 0.9)
	SparkBurst.spawn(get_tree().current_scene, _enemy.global_position, 6, Color(0.85, 0.97, 1.0))
	if _sprite:
		var frames := maxi(_sprite.hframes - 1, 1)
		var tween := create_tween()
		tween.tween_method(func(t : float) -> void: _sprite.frame = clampi(roundi(t * frames), 0, frames), 0.0, 1.0, open_time)
		await tween.finished
	if not is_instance_valid(_enemy) or _enemy._is_dead:
		return
	_enemy.hurtbox.set_deferred("monitorable", true)
	for node in _enemy.find_children("*", "EnemyShooter", true, false):
		var shooter := node as EnemyShooter
		shooter.suppressed = false
		shooter.set_patterns(shooter.patterns)
