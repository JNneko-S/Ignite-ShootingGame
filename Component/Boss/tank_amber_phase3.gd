extends Node
class_name TankAmberPhase3
## 1面戦車ボス 第3形態限定ギミック（ケツイ・シンデレラアンバー stage2_3 準拠アレンジ）:
##   1. 第3形態突入と同時に戦車が画面最下部付近まで一気に降下
##   2. 砲塔を上へ向け、破壊可能な「親ビット」を画面最上部へ射出
##   3. 親ビットが上から青扇弾を降らせる中、戦車本体は以下の攻撃をしながらだんだん上へせり上がる:
##      ・左右の壁へ「跳ね返せない黒弾(E_Black_Orb)」を連射 → 壁で3発に分裂・水平減速しながら落下
##      ・左右のサイド砲から下〜左右へ大きく散らす予告線付きレーザー(BeamShooter)を乱射
##   4. 親ビットを撃破(または最大時間経過)すると、戦車が上の定位置へ戻り、砲塔が下を向いて通常戦闘へ復帰!

const BLACK_BULLET_SCENE : PackedScene = preload("res://GameScene/Bullet/E_Black_Orb.tscn")
const BLUE_BULLET_SCENE : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")
const HURTBOX_SCENE : PackedScene = preload("res://Component/Hurtbox/hurtbox.tscn")

## 発動する形態番号(0=第1, 1=第2, 2=第3形態)
@export var trigger_phase : int = 2
## 画面下端からどれだけ上に最下点を置くか(px)
@export var bottom_margin : float = 72.0
## 降下時間(秒) / せり上がり最大時間(秒) / 定位置への帰還時間(秒)
@export var descend_time : float = 2.1
@export var rise_duration : float = 12.0
@export var return_time : float = 1.25
## 親ビットのHP(難易度順: EASY / NORMAL / HARD / ANOTHER)
@export var bit_hp_by_diff : Array[int] = [3200, 4500, 5800, 7200]
## 親ビット撃破時のスコアボーナス
@export var bit_break_score : int = 25000

var _boss : Enemy
var _mover : TankMover
var _cannon : Node2D
var _anim : AnimationPlayer
var _home_y : float = 0.0
var _active : bool = false
var _triggered : bool = false
var _bit : Node2D
var _side_beams : Array[BeamShooter] = []
var _wall_seeds : Array[Dictionary] = []
var _bound_orbs : Array[Dictionary] = []

func _ready() -> void:
	_boss = get_parent() as Enemy
	if _boss == null:
		return
	_mover = _boss.get_node_or_null("TankMover") as TankMover
	_cannon = _boss.get_node_or_null("VisualRoot/Cannon") as Node2D
	_anim = _boss.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var ctrl := _boss.get_node_or_null("BossPhaseController") as BossPhaseController
	if ctrl:
		ctrl.phase_started.connect(_on_phase_started)
	_boss.died.connect(_on_boss_died)

func _on_phase_started(index : int) -> void:
	if index == trigger_phase and not _triggered and _alive():
		_triggered = true
		_run_sequence.call_deferred()

func _on_boss_died(_e : Enemy) -> void:
	_cleanup_sequence()

func _alive() -> bool:
	return is_instance_valid(_boss) and not _boss._is_dead and _boss.is_inside_tree()

func _set_shooters_blocked(blocked : bool) -> void:
	if not is_instance_valid(_boss):
		return
	for node in _boss.find_children("*", "EnemyShooter", true, false):
		(node as EnemyShooter).blocked = blocked

func _set_turret_auto(enabled : bool) -> void:
	if is_instance_valid(_cannon):
		_cannon.set_process(enabled)
		_cannon.set_physics_process(enabled)

func _run_sequence() -> void:
	if not _alive():
		return
	_active = true
	var tree := get_tree()
	var view := CameraView.visible_rect(_boss)
	_home_y = _boss.global_position.y
	var home_x := _mover.home_x() if _mover else view.get_center().x
	if _mover:
		_mover.paused = true
	_set_shooters_blocked(true)
	_set_turret_auto(false)
	if _anim and _anim.has_animation(&"Move"):
		_anim.play(&"Move")

	# 1. 画面最下部付近まで一気に降下しながら砲塔を真上(PI)へ回す
	var bottom_y := view.end.y - bottom_margin
	var cam := StageCamera.of(_boss)
	if cam:
		cam.shake(4.5, 0.4)
	var down_tw := _boss.create_tween().set_parallel(true)
	down_tw.tween_property(_boss, "global_position", Vector2(home_x, bottom_y), descend_time)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	down_tw.tween_property(_boss, "rotation", 0.0, minf(0.45, descend_time))
	if is_instance_valid(_cannon):
		down_tw.tween_property(_cannon, "rotation", PI, minf(0.65, descend_time)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await down_tw.finished
	if not _alive() or not _active:
		_cleanup_sequence()
		return

	# 2. 親ビットを上へ射出 + サイドレーザー開始 + 壁反射黒弾を撃ちながらだんだん上へせり上がる
	if cam:
		cam.shake(5.5, 0.35)
	var level := _diff_level()
	_spawn_parent_bit(view, level)
	_start_side_lasers(level)

	var rise_target_y := view.position.y + view.size.y * 0.42
	var elapsed := 0.0
	var wall_step := 0
	var wall_timer := 0.0
	var wall_interval : float = [0.18, 0.13, 0.12, 0.10][level]

	while _alive() and _active and elapsed < rise_duration:
		if not is_instance_valid(_bit):
			break # 親ビットを撃破したら即終了!
		var delta := get_physics_process_delta_time()
		elapsed += delta
		var u := clampf(elapsed / maxf(rise_duration, 0.1), 0.0, 1.0)
		_boss.global_position.y = lerpf(bottom_y, rise_target_y, u)
		# 左右の壁へ跳ね返せない黒弾(CAShot1)を連射(角度 45°→112° へ拡大)
		wall_timer -= delta
		if wall_timer <= 0.0:
			wall_timer = wall_interval
			var ang_deg := lerpf(45.0, 112.0, minf(float(wall_step) / 12.0, 1.0))
			_fire_wall_black_pair(ang_deg, level)
			wall_step += 1
		await tree.physics_frame

	# 3. サイドレーザー＆親ビット停止 → 上の定位置へ戻り、砲塔を下(0.0)へ向ける!
	_stop_side_lasers()
	_wall_seeds.clear()
	if is_instance_valid(_bit):
		Explosion.spawn(tree, Explosion.EXPLOSIVE, _bit.global_position, 1.6)
		_bit.queue_free()
		_bit = null
	if not _alive():
		_cleanup_sequence()
		return

	var ret_tw := _boss.create_tween().set_parallel(true)
	ret_tw.tween_property(_boss, "global_position", Vector2(home_x, _home_y), return_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_instance_valid(_cannon):
		ret_tw.tween_property(_cannon, "rotation", 0.0, minf(0.55, return_time)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await ret_tw.finished
	if not _alive():
		_cleanup_sequence()
		return

	_active = false
	_set_turret_auto(true)
	_set_shooters_blocked(false)
	if _mover:
		_mover.sync_position()
		_mover.paused = false

func _physics_process(delta : float) -> void:
	if _wall_seeds.is_empty() and _bound_orbs.is_empty():
		return
	var view := CameraView.visible_rect(_boss) if is_instance_valid(_boss) else Rect2(0, 0, 448, 597)
	var left_x := view.position.x + 12.0
	var right_x := view.end.x - 12.0
	# 1. 壁へ向かう黒シード弾の更新 → 壁到達で3発の水平減速黒弾に分裂!
	for i in range(_wall_seeds.size() - 1, -1, -1):
		var s : Dictionary = _wall_seeds[i]
		var raw = s.get("bullet")
		if not is_instance_valid(raw):
			_wall_seeds.remove_at(i)
			continue
		var b := raw as EnemyBullet
		if b == null or not b.is_normal():
			_wall_seeds.remove_at(i)
			continue
		if not s["sliding"]:
			var side : float = s["side"]
			if (side < 0.0 and b.global_position.x <= left_x) or (side > 0.0 and b.global_position.x >= right_x):
				b.global_position.x = left_x if side < 0.0 else right_x
				b.speed = 0.0
				b.direction = Vector2.DOWN
				s["sliding"] = true
				s["timer"] = 0.0
				s["emitted"] = 0
		else:
			b.global_position.y += 310.0 * delta
			s["timer"] = float(s["timer"]) - delta
			if float(s["timer"]) <= 0.0:
				_spawn_bound_black_orb(b.global_position, float(s["ang"]), float(s["side"]), int(s["level"]))
				s["emitted"] = int(s["emitted"]) + 1
				if int(s["emitted"]) >= 3:
					b.queue_free()
					_wall_seeds.remove_at(i)
				else:
					s["timer"] = 0.085
	# 2. 壁反射した黒弾(BoundShotCA)の水平減速カーブ更新
	for i in range(_bound_orbs.size() - 1, -1, -1):
		var d : Dictionary = _bound_orbs[i]
		var raw = d.get("bullet")
		if not is_instance_valid(raw):
			_bound_orbs.remove_at(i)
			continue
		var b := raw as EnemyBullet
		if b == null or not b.is_normal() or b.is_clashing():
			_bound_orbs.remove_at(i)
			continue
		var vx : float = float(d["vx"]) + float(d["ax"]) * delta
		d["vx"] = vx
		var vel := Vector2(vx, float(d["vy"]))
		b.direction = vel.normalized()
		b.speed = vel.length()
		b.rotation = b.direction.angle() + PI / 2.0

func _fire_wall_black_pair(ang_deg : float, level : int) -> void:
	if not _alive():
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var spd : float = [225.0, 245.0, 270.0, 295.0][level]
	for side : float in [-1.0, 1.0]:
		var deg : float = 90.0 - side * ang_deg
		var dir := Vector2.from_angle(deg_to_rad(deg))
		var b := BLACK_BULLET_SCENE.instantiate() as EnemyBullet
		if b == null:
			continue
		b.clash_with_ignite = true # 跳ね返し不可の黒弾!
		b.scale = Vector2(1.15, 1.15)
		scene.add_child(b)
		b.global_position = _boss.global_position + Vector2(side * 58.0, -44.0) + dir * 16.0
		b.setup(dir, spd, 1.0, 0.0)
		_wall_seeds.append({
			"bullet": b,
			"side": side,
			"ang": ang_deg,
			"level": level,
			"sliding": false,
			"timer": 0.0,
			"emitted": 0,
		})

func _spawn_bound_black_orb(at : Vector2, ang_deg : float, side : float, level : int) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var b := BLACK_BULLET_SCENE.instantiate() as EnemyBullet
	if b == null:
		return
	b.clash_with_ignite = true # 跳ね返し不可の黒弾!
	b.scale = Vector2(1.05, 1.05)
	scene.add_child(b)
	b.global_position = at
	var vx_base : float = [360.0, 415.0, 465.0, 515.0][level]
	var vxrate := 1.0 - (112.0 - absf(ang_deg)) * 0.01 / 67.0
	var vx := -side * vxrate * vx_base
	var vy := 125.0 + (absf(ang_deg) - 45.0) * 0.16
	var ax := 315.0 * side # 壁から飛び出して水平減速しながら弧を描いて落下
	var vel := Vector2(vx, vy)
	b.setup(vel.normalized(), vel.length(), 1.0, 0.0)
	_bound_orbs.append({"bullet": b, "vx": vx, "vy": vy, "ax": ax})

func _start_side_lasers(level : int) -> void:
	_stop_side_lasers()
	var rest : float = [0.75, 0.55, 0.42, 0.30][level]
	var fire : float = [0.55, 0.52, 0.48, 0.45][level]
	# 左サイド砲(98°〜164°へ大きく散らす) & 右サイド砲(16°〜82°へ大きく散らす)
	for spec in [
		[Vector2(-66.0, 18.0), 98.0, 164.0, true, 0.25, 11],
		[Vector2(66.0, 18.0), 16.0, 82.0, false, 0.45, 29],
	]:
		var beam := BeamShooter.new()
		beam.position = spec[0]
		beam.random_min_deg = spec[1]
		beam.random_max_deg = spec[2]
		beam.clockwise = spec[3]
		beam.sweep_deg = 22.0
		beam.width = 16.0
		beam.warn_time = 0.45
		beam.fire_time = fire
		beam.rest_time = rest
		beam.start_delay = spec[4]
		beam.random_seed = spec[5]
		beam.color = Color(1.0, 0.36, 0.14)
		beam.autostart = true
		_boss.add_child(beam)
		_side_beams.append(beam)

func _stop_side_lasers() -> void:
	for b in _side_beams:
		if is_instance_valid(b):
			b.queue_free()
	_side_beams.clear()

func _spawn_parent_bit(view : Rect2, level : int) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var hp_val := bit_hp_by_diff[clampi(level, 0, bit_hp_by_diff.size() - 1)]
	var bit := AmberParentBit.new()
	bit.max_hp = hp_val
	bit.level = level
	bit.break_score = bit_break_score
	bit.target_pos = Vector2(view.get_center().x, view.position.y + 52.0)
	scene.add_child(bit)
	bit.global_position = _boss.global_position + Vector2(0.0, -48.0)
	_bit = bit

func _diff_level() -> int:
	if HazardRank.active:
		return 3
	return clampi(DifficultyTuning.chosen(), 0, 3)

func _cleanup_sequence() -> void:
	_active = false
	_stop_side_lasers()
	_wall_seeds.clear()
	_bound_orbs.clear()
	if is_instance_valid(_bit):
		_bit.queue_free()
		_bit = null
	_set_turret_auto(true)
	_set_shooters_blocked(false)
	if _mover:
		_mover.paused = false

## 画面最上部へ飛んで陣取り、青い扇弾を降らせる破壊可能な「親ビット」(boss04_2 T_Bit2_3)
class AmberParentBit extends Node2D:
	const _HURTBOX_SCENE : PackedScene = preload("res://Component/Hurtbox/hurtbox.tscn")
	const _BLUE_BULLET_SCENE : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")
	var max_hp : int = 4500
	var hp : int = 4500
	var level : int = 1
	var break_score : int = 25000
	var target_pos : Vector2 = Vector2.ZERO
	var _age : float = 0.0
	var _arrived : bool = false
	var _shot_timer : float = 0.0
	var _clock : float = 0.0
	var _flash : float = 0.0

	func _ready() -> void:
		hp = max_hp
		z_as_relative = false
		z_index = 20
		add_to_group("enemy")
		var hurt := _HURTBOX_SCENE.instantiate() as Hurtbox
		if hurt:
			hurt.collision_layer = 64
			hurt.collision_mask = 8
			var shape := hurt.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if shape:
				var c := CircleShape2D.new()
				c.radius = 28.0
				shape.shape = c
			hurt.recieved_damage.connect(_on_damage)
			add_child(hurt)
		var tw := create_tween()
		tw.tween_property(self, "global_position", target_pos, 1.15)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void: _arrived = true)

	func _on_damage(dmg : int) -> void:
		if hp <= 0 or not is_inside_tree():
			return
		hp -= maxi(dmg, 1)
		_flash = 1.0
		if hp <= 0:
			_die()

	func _die() -> void:
		var tree := get_tree()
		Explosion.spawn(tree, Explosion.EXPLOSIVE, global_position, 2.2)
		var cam := StageCamera.of(self)
		if cam:
			cam.shake(6.0, 0.3)
		var ss := tree.get_first_node_in_group("score_system") as ScoreSystem
		if ss:
			ss.add_points(break_score, global_position)
			ss.spawn_items(global_position, break_score, 8, 1.5, ScoreItem.Kind.MEDIUM)
		FloatingText.spawn(tree, global_position + Vector2(0, -18), "BIT BREAK! +%d" % break_score, Color(0.55, 0.92, 1.0), 15)
		queue_free()

	func _physics_process(delta : float) -> void:
		_age += delta
		_flash = maxf(_flash - delta * 8.0, 0.0)
		queue_redraw()
		if not _arrived:
			return
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_shot_timer = 0.19
			_clock += 10.0
			_fire_blue_fan()

	func _fire_blue_fan() -> void:
		if not is_inside_tree():
			return
		var scene := get_tree().current_scene
		if scene == null:
			return
		var player := get_tree().get_first_node_in_group("player") as Node2D
		var aim_deg := 90.0
		if is_instance_valid(player):
			aim_deg = rad_to_deg((player.global_position - global_position).angle())
		var wobble_max := 6.0 if level >= 2 else 5.0
		var center := aim_deg + wobble_max * sin(deg_to_rad(360.0 * _clock / 55.0)) * randf_range(0.5, 1.0)
		var spd : float = [175.0, 195.0, 220.0, 245.0][level]
		if level <= 1:
			var ways := 5 if level == 0 else 9
			_spawn_wide(scene, center, 136.0, ways, spd)
		else:
			_spawn_wide(scene, center + 43.75, 52.5, 4, spd)
			_spawn_wide(scene, center - 43.75, 52.5, 4, spd)
			_spawn_wide(scene, center, 10.5, 2, spd)

	func _spawn_wide(scene : Node, center_deg : float, wide_deg : float, ways : int, spd : float) -> void:
		for i in ways:
			var off := 0.0 if ways <= 1 else (-wide_deg * 0.5 + wide_deg * float(i) / float(ways - 1))
			var dir := Vector2.from_angle(deg_to_rad(center_deg + off))
			var b := _BLUE_BULLET_SCENE.instantiate() as EnemyBullet
			if b == null:
				continue
			scene.add_child(b)
			b.global_position = global_position
			b.setup(dir, spd, 1.0, 0.0)

	func _draw() -> void:
		var glow := Color(0.35, 0.85, 1.0, 0.32).lerp(Color.WHITE, _flash)
		draw_circle(Vector2.ZERO, 28.0, glow)
		var rot1 := _age * 4.5
		var rot2 := -_age * 3.2
		_draw_diamond(16.0, rot1, Color(0.6, 0.94, 1.0, 0.95).lerp(Color.WHITE, _flash), 2.5)
		_draw_diamond(12.0, rot2, Color(1.0, 1.0, 1.0, 0.95), 2.0)
		draw_circle(Vector2.ZERO, 6.5, Color(1.0, 1.0, 1.0, 0.95))
		# HPゲージ
		var ratio := clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
		draw_rect(Rect2(-26, -36, 52, 5), Color(0.05, 0.07, 0.12, 0.75))
		draw_rect(Rect2(-26, -36, 52.0 * ratio, 5), Color(0.35, 0.9, 1.0, 0.95))

	func _draw_diamond(r : float, rot : float, col : Color, w : float) -> void:
		var pts := PackedVector2Array()
		for k in 5:
			pts.append(Vector2.from_angle(rot + float(k) * PI * 0.5) * r)
		draw_polyline(pts, col, w, true)
