extends Node
class_name DeathReturnFire
## 打ち返し弾(ご褒美): 敵の子に置く。ショットで倒されたときだけ、弾が爆発の位置からぱっと飛び散り、
## 丸い塊になって一瞬止まり、そのとき一度だけ自機へ狙いを定めて、塊のまま飛んでいく。
## 塊は周りの弾幕より速い。狙いは一度きりなので、動けば避けられ、かすれる。
## ケツイ風: 放すときは1発ずつ約0.03秒の時間差(しなる)、3層の速さ(1.0 / 1.14 / 1.28倍)で、塊が進みながら細長く伸びる。
## イグナイト(焼く・返した弾)で倒したときは、打ち返さない。

@export var bullet_scene : PackedScene = preload("res://GameScene/Bullet/E_Magenta_Aim.tscn")
## 塊の弾の数と、塊の半径(px。この範囲に飛び散る)
@export var count : int = 12
@export var radius_min : float = 8.0
@export var radius_max : float = 26.0
## 飛び散って止まるまでの時間と、止まったまま狙う前の間(秒)
@export var scatter_time : float = 0.35
@export var hold_time : float = 0.3
## 狙ってからの弾の速さ。周りの弾幕(120〜150)より速く
@export var speed : float = 235.0
@export var damage : float = 1.0

func _ready() -> void:
	var enemy := get_parent() as Enemy
	if enemy:
		enemy.died.connect(_on_died)

func _on_died(enemy : Enemy) -> void:
	if DifficultyTuning.chosen() < DifficultyTuning.HARD:
		return # 打ち返し弾は、HARD 以上だけ(EASY / NORMAL では出ない)
	if enemy.ignite_kill or enemy.killed_by_reflect:
		return
	if get_tree().get_first_node_in_group("player") == null or bullet_scene == null:
		return
	var parent := get_tree().current_scene
	var clump := Clump.new()
	clump.hold_frames = int(round((scatter_time + hold_time) * 60.0))
	clump.speed = speed
	parent.add_child(clump)
	var phase := randf() * TAU
	for i in count:
		var bullet := bullet_scene.instantiate() as EnemyBullet
		parent.add_child(bullet)
		bullet.global_position = enemy.global_position
		var ang := phase + TAU * i / count
		var r := lerpf(radius_min, radius_max, float(i % 3) / 2.0) # 3段の半径で、丸い塊にする
		var v := 2.0 * r / scatter_time # 一定の減速で、ちょうど r で止まる
		bullet.setup(Vector2.from_angle(ang), v, damage, -v / scatter_time)
		clump.bullets.append(bullet)

## 塊をまとめて、時間が来たら一度だけ自機へ向ける(フレーム数で数える: リプレイでずれない)
class Clump extends Node:
	## 塊の弾を、順番に1発ずつ時間差で動かす(ケツイのしなる弾)。狙う向きは、最初の1発を放すときの一度だけ決める
	const RELEASE_GAP_FRAMES : int = 2
	## 弾の層ごとの速さの増え方(重ね撃ち: 層の差で、塊が細長い列に伸びる)
	const LAYERS : int = 3
	const LAYER_SPEED_STEP : float = 0.14
	var bullets : Array[EnemyBullet] = []
	var hold_frames : int = 40
	var speed : float = 235.0
	var _frames : int = 0
	var _aim := Vector2.ZERO
	var _released : int = 0

	func _physics_process(_delta : float) -> void:
		_frames += 1
		if _frames < hold_frames:
			return
		if _aim == Vector2.ZERO:
			var player := get_tree().get_first_node_in_group("player") as Node2D
			var center := Vector2.ZERO
			var n := 0
			for b in bullets:
				if is_instance_valid(b):
					center += b.global_position
					n += 1
			if n == 0 or player == null:
				queue_free()
				return
			_aim = (center / n).direction_to(player.global_position)
		# 1フレームおきに1発ずつ放す(同じ向き、層ごとに速さを変える)
		while _released < bullets.size() and (_frames - hold_frames) >= _released * RELEASE_GAP_FRAMES:
			var b := bullets[_released]
			if is_instance_valid(b):
				b.direction = _aim
				b.speed = speed * (1.0 + LAYER_SPEED_STEP * (_released % LAYERS))
				b.accel = 0.0
				b.rotation = _aim.angle() + PI / 2.0
			_released += 1
		if _released >= bullets.size():
			queue_free()
