extends Node
class_name TankRushEntry
const _TankCrushProps := preload("res://Component/Boss/tank_crush_props.gd")
## ボスの戦車の登場: 画面の下から、ドリフトしながら勢いよく突っ込んでくる → 画面の上で、車体を振り回すように回転して止まる
## (画面が揺れる) → 正面(下)を向いて、撃ち始める。ボス(Enemy)の子に置く。
## 道すじは移動パターンにまかせる(画面の下の外から上へ、Charge Time 秒。横は終わりぎわに大きく振れる = 後ろが流れる)。
## ここでは、車体の向き(進む向き + ドリフトの角度)・回転・揺れ・撃たない間を受け持つ。
## 出てくる前は、ステージの地面に止まった姿(ParkedBossDecoy)を見せておく。

## 移動パターンの突撃にかかる時間(秒)。これが過ぎたら、止まったとみなす
@export var charge_time : float = 1.4
## ドリフトの角度(度)。横へ流れる速さが大きいほど、この角度まで車体が外を向く
@export var drift_angle : float = 50.0
## 最後の回転: 何回転ぶん余分に回るか(0.5 なら半回転を足す)と、かける時間(秒)
@export var spin_turns : float = 1.0
@export var spin_time : float = 0.9
## 止まったときの画面の揺れ
@export var shake_strength : float = 9.0
@export var shake_time : float = 0.7
## 止まったときの音(シーンに置いた AudioStreamPlayer。空なら鳴らさない)
@export var sound : AudioStreamPlayer

## 登場のあいだ、撃たせずに止めているか(プラクティスで、登場を秒数に数えないため)
var holding : bool = true

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var boss := get_parent() as Enemy
	if boss == null:
		holding = false
		return
	var tree := get_tree()
	var shooters : Array[EnemyShooter] = []
	for node in boss.find_children("*", "", true, false):
		if node is EnemyShooter:
			shooters.append(node)
			node.stop()
	boss.rotation = PI # 前(絵の下)を、進む向き(上)へ
	var anim := boss.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim and anim.has_animation(&"Move"):
		anim.play(&"Move")
	# 1面ボス戦車：画面下から突っ込みながら地上構造物（バリケード・コンテナ・トーチカ）を粉々に踏み砕く演出と連動!
	var crush_fx := _TankCrushProps.find_or_create(tree)
	if is_instance_valid(crush_fx):
		crush_fx.notify_boss_charge_started(boss)
	# 突っ込む: 車体は進む向きを向き、横へ流れるほど、後ろが外へ振れる(ドリフト)
	var last := boss.global_position
	var t := 0.0
	var spin_dir := 1.0
	while t < charge_time:
		await tree.physics_frame
		if not _alive(boss):
			return
		var step := get_physics_process_delta_time()
		t += step
		var velocity := (boss.global_position - last) / maxf(step, 0.0001)
		last = boss.global_position
		if velocity.length() < 5.0:
			continue
		var heading := velocity.angle() - PI / 2.0 # 前が +Y の絵なので
		var slide := clampf(absf(velocity.x) / maxf(velocity.length(), 1.0), 0.0, 1.0)
		spin_dir = signf(velocity.x) if absf(velocity.x) > 1.0 else spin_dir
		var target := heading + deg_to_rad(drift_angle) * slide * spin_dir
		boss.rotation = lerp_angle(boss.rotation, target, clampf(step * 10.0, 0.0, 1.0))
	if not _alive(boss):
		return
	# 止まる: 流れた勢いのまま、車体を振り回して回転し、正面を向いて止まる
	if is_instance_valid(crush_fx):
		crush_fx.notify_boss_spin_started(boss)
	var camera := StageCamera.of(boss)
	if camera:
		camera.shake(shake_strength, shake_time)
	if sound:
		SoundManager.play(sound)
	var from := wrapf(boss.rotation, -PI, PI)
	boss.rotation = from
	var to := -TAU * spin_turns * spin_dir if spin_turns > 0.0 else 0.0
	# 回る向きにそろえて、最後に正面(0 = 下向き)で止まる
	if spin_dir > 0.0 and to < from:
		to += TAU * ceilf((from - to) / TAU)
	elif spin_dir < 0.0 and to > from:
		to -= TAU * ceilf((to - from) / TAU)
	var spin := boss.create_tween()
	spin.tween_property(boss, "rotation", to, spin_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await spin.finished
	if not _alive(boss):
		return
	boss.rotation = 0.0
	if anim and anim.has_animation(&"Idle"):
		anim.play(&"Idle")
	if is_instance_valid(crush_fx):
		crush_fx.notify_boss_entry_finished()
	holding = false
	var controller : BossPhaseController = null
	for child in boss.get_children():
		if child is BossPhaseController:
			controller = child
	for shooter in shooters:
		if not is_instance_valid(shooter) or not shooter.enabled:
			continue
		if shooter.has_phases():
			shooter.set_phase(controller.current_phase() if controller else 0)
		else:
			shooter.set_patterns(shooter.patterns, shooter.sequence)

func _alive(boss : Enemy) -> bool:
	return is_inside_tree() and is_instance_valid(boss) and not boss._is_dead
