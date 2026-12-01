extends Node
class_name SwanResupply
## 補給: きっかけ(ボスの段階、または HP の割合)で、画面の上から補給機が飛んできて、ボスの背中にくっつく →
## 給油の光が走り、壊れた砲台(EnemyPart)が直って強くなる(HP が増え、金色に光る) → 補給機が離れて、上へ飛び去る。
## ボス(Enemy)の子に置く。演出は VFX だけ(文字は出さない)。

## この段階(0 から)に入ったら補給する。-1 なら段階では見ない
@export var trigger_phase : int = 2
## 0 より大きければ、HP の割合がこれ以下になったら補給する(段階のないボス用)
@export_range(0.0, 1.0, 0.01) var trigger_hp_ratio : float = 0.0
## 補給機の絵(前が下を向いた絵)。何枚か入れると、順にくり返す(エンジンの瞬き)
@export var frames : Array[Texture2D] = []
@export var frame_time : float = 0.08
@export var plane_scale : float = 1.6
## くっつく位置(ボスから見たずれ。- が上 = 背中)
@export var dock_offset : Vector2 = Vector2(0, -78)
## 飛んでくる時間・くっついている時間・飛び去る時間(秒)
@export var fly_in_time : float = 1.1
@export var dock_time : float = 1.8
@export var fly_out_time : float = 1.0
## 補給で、砲台の HP を何倍にするか(強化)
@export var part_hp_scale : float = 1.5
## 強化した砲台の色(ずっとこの色になる)
@export var powered_color : Color = Color(1.25, 1.1, 0.8)

var _enemy : Enemy
var _done : bool = false

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	_connect.call_deferred()

func _connect() -> void:
	if trigger_phase >= 0:
		for child in _enemy.get_children():
			if child is BossPhaseController:
				child.phase_started.connect(func(index : int) -> void:
					if index == trigger_phase:
						_run())
	if trigger_hp_ratio > 0.0 and _enemy.hp_component:
		_enemy.hp_component.hp_changed.connect(func() -> void:
			var hp := _enemy.hp_component
			if hp.max_hp > 0 and hp.hp > 0 and float(hp.hp) / hp.max_hp <= trigger_hp_ratio:
				_run())

func _alive() -> bool:
	return is_inside_tree() and is_instance_valid(_enemy) and not _enemy._is_dead

func _run() -> void:
	if _done or frames.is_empty() or not _alive():
		return
	_done = true
	var tree := get_tree()
	var plane := Sprite2D.new()
	plane.texture = frames[0]
	plane.scale = Vector2.ONE * plane_scale
	plane.z_index = 4
	tree.current_scene.add_child(plane)
	var view := CameraView.visible_rect(_enemy)
	plane.global_position = Vector2(_enemy.global_position.x, view.position.y - 80.0)
	var age := 0.0
	# 1. 飛んでくる(ボスが動いても、背中へ追いつく)
	var t := 0.0
	var from := plane.global_position
	while t < fly_in_time:
		await tree.process_frame
		if not _alive() or not is_instance_valid(plane):
			_drop(plane)
			return
		var step := get_process_delta_time()
		t += step
		age += step
		_animate(plane, age)
		var k := ease(clampf(t / fly_in_time, 0.0, 1.0), 0.35) # はじめ速く、最後にそっと
		plane.global_position = from.lerp(_dock_point(), k)
	# 2. くっつく: 給油の光が走り、砲台が直って強くなる
	var line := Line2D.new()
	line.width = 4.0
	line.default_color = Color(1.0, 0.85, 0.35, 0.9)
	line.z_index = 3
	tree.current_scene.add_child(line)
	var camera := StageCamera.of(_enemy)
	if camera:
		camera.shake(3.0, 0.25)
	t = 0.0
	var powered := false
	while t < dock_time:
		await tree.process_frame
		if not _alive() or not is_instance_valid(plane):
			line.queue_free()
			_drop(plane)
			return
		var step := get_process_delta_time()
		t += step
		age += step
		_animate(plane, age)
		plane.global_position = _dock_point()
		line.points = PackedVector2Array([plane.global_position + Vector2(0, 18), _enemy.global_position])
		line.default_color.a = 0.45 + 0.45 * absf(sin(age * 18.0)) # 脈打つ給油の光
		if not powered and t >= dock_time * 0.45:
			powered = true
			_power_up()
	line.queue_free()
	# 3. 離れて、くるりと上を向き、飛び去る
	var leave := plane.create_tween()
	leave.tween_property(plane, "rotation", PI, 0.3).set_trans(Tween.TRANS_SINE)
	leave.parallel().tween_property(plane, "global_position:y", plane.global_position.y - 30.0, 0.3)
	leave.tween_property(plane, "global_position:y", view.position.y - 200.0, fly_out_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	leave.tween_callback(plane.queue_free)

## 砲台を直して強くする(HP を増やし、金色に光らせる)。ボスも一瞬光る
func _power_up() -> void:
	for node in _enemy.find_children("*", "", true, false):
		if node is EnemyPart:
			var part := node as EnemyPart
			part.max_hp = maxi(roundi(part.max_hp * part_hp_scale), 1)
			if part.is_destroyed():
				part.revive()
			part.hp = part.max_hp
			Explosion.spawn(get_tree(), Explosion.WAVE, part.global_position, 1.2)
			var tween := part.create_tween()
			part.modulate = Color(2.4, 2.0, 1.0)
			tween.tween_property(part, "modulate", powered_color, 0.6)
	var glow := _enemy.create_tween()
	var base := _enemy.modulate
	glow.tween_property(_enemy, "modulate", Color(1.8, 1.6, 1.1), 0.08)
	glow.tween_property(_enemy, "modulate", base, 0.5)

func _dock_point() -> Vector2:
	return _enemy.global_position + dock_offset

func _animate(plane : Sprite2D, age : float) -> void:
	if frames.size() > 1:
		plane.texture = frames[int(age / maxf(frame_time, 0.01)) % frames.size()]

## ボスが倒れた・消えた: 補給機は、そのまま上へ逃げる
func _drop(plane : Sprite2D) -> void:
	if not is_instance_valid(plane):
		return
	var tween := plane.create_tween()
	tween.tween_property(plane, "global_position:y", plane.global_position.y - 700.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(plane.queue_free)
