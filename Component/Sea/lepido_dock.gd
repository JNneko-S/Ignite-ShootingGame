extends Node
class_name LepidoDock
## レピドの登場と動き(Sea Ice Stage): 氷の基地の入り江(BossGarage)に収まって、水に埋まった姿で、背景と一緒に流れてくる。
##   1. 入り江が画面の上のほう(Hold Y)まで来たら、背景のスクロールを止める
##   2. 止まっているあいだに、水の中から浮かび上がる(LepidoBob)。当たり判定と攻撃は、まだない
##   3. Hold Time たったら、背景のスクロールが戻り、入り江が下へ流れていく。レピドは入り江から出て、攻撃を始める。
##      陸地(入り江・基地の氷)から完全に出るまでは、横へ動かない(氷にこすらないように)
##   4. 陸地から出たら、海の上を泳ぐ(LepidoWake の航跡と泡)。Dash Gap 秒ごとに、横へ素早く動いて、ぴたっと止まる(キビキビした動き)
## 入り江がないとき(デバッグなど)は、すぐ 4 から始まる。ボス(Enemy)の子に置く。Enemy の Pattern は空にしておく。

## 入り江が、画面の上の端からこの高さ(px)まで来たら、止める。戦うときも、この高さの近く
@export var hold_y : float = 125.0
## 止めているあいだの時間(秒)
@export var hold_time : float = 6.0
## 出てきたときに、姿が現れるまでの時間(秒)
@export var fade_in : float = 1.5
## 横へ動く幅(カメラの真ん中から、px)
@export var sway_x : float = 110.0
## 横へ素早く動く間隔(秒。最短・最長)と、止まるまでの切れ味(大きいほどキビキビ)
@export var dash_gap : Vector2 = Vector2(1.3, 2.4)
@export var dash_snap : float = 7.0
## 戦いが始まったら: スクロールの速さ(倍)と、暴風雨(見た目の濃さ・速さの倍率)。すごい速さで走りながら戦う
@export var battle_scroll : float = 4.0
@export var storm_alpha : float = 0.4
@export var storm_speed : float = 3.0
## true ならダライアス外伝 GREAT THING 風の「UI退避→疑似3D海面急浮上→着水＆出港→UI復帰」演出で登場する!
@export var use_great_thing_entry : bool = true

var _enemy : Enemy
var _garage : BossGarage
var _runner : StageRunner
var _great_thing : Node = null
var _state : int = 0 # -1 GREAT THING 3D急浮上中 / -2 出港クロスフェード静止中 / 0 近づく / 1 止めている / 2 陸地から出る / 3 泳いで戦う
var _age : float = 0.0
var _held : float = 0.0
var _free_age : float = 0.0
var _target_x : float = NAN
var _next_dash : float = 0.0

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	_garage = get_tree().get_first_node_in_group("boss_garage") as BossGarage
	_enemy.set_meta(&"wake", 0.0)
	_lock.call_deferred(true)
	if use_great_thing_entry:
		# 3D急浮上演出のあいだ実2Dレピドは完全非表示（重複スプライト0！）
		_state = -1
		_enemy.visible = false
		_enemy.modulate.a = 1.0
		_start_great_thing_entry.call_deferred()
		return
	_enemy.modulate.a = 0.0
	if _garage == null:
		_state = 3
		_battle_mood.call_deferred()

func _start_great_thing_entry() -> void:
	if not is_instance_valid(_enemy) or _enemy._is_dead:
		return
	# 背景の海を完全に開いた氷海にして、3D→2Dクロスフェード時の背景を完全一致させる!
	var sea := SeaIceGround.of(self)
	if sea:
		sea.open_water(0.8)
	# 2D入り江(BossGarage)は 3D氷海が intensity=1.0 へ完全に溶け込んだ後(0.52s)に裏で静かに隠す（ポップ消失ゼロ!）
	if is_instance_valid(_garage):
		var g := _garage
		get_tree().create_timer(0.52, false).timeout.connect(func() -> void:
			if is_instance_valid(g):
				g.visible = false)
	var camera := get_viewport().get_camera_2d() as StageCamera
	if camera:
		camera.change(StageCamera.Mode.LOCK, 1, 0.8)
	var script : GDScript = load("res://Component/Sea/lepido_great_thing.gd") as GDScript
	if script == null:
		_finish_great_thing_handoff(Vector2(CameraView.visible_rect(_enemy).get_center().x, CameraView.visible_rect(_enemy).position.y + hold_y))
		return
	var node : Node = script.new()
	node.set("hold_y", hold_y)
	node.set("hide_hud", true)
	var host := get_tree().current_scene if get_tree().current_scene else get_parent()
	host.add_child(node)
	_great_thing = node
	node.connect("sail_out_handoff", _finish_great_thing_handoff)
	node.call("start")

func _finish_great_thing_handoff(boss_world_pos : Vector2) -> void:
	if not is_instance_valid(_enemy) or _enemy._is_dead:
		return
	if is_instance_valid(_garage):
		_garage.queue_free()
		_garage = null
	# 0.44秒間は同一座標へ静止したまま alpha 0→1 で3D艦と滑らかにクロスフェードし、直後に戦闘＆泳ぎ開始!
	_state = -2
	_enemy.global_position = boss_world_pos
	_enemy.modulate.a = 0.0
	_enemy.visible = true
	var tw := _enemy.create_tween()
	tw.tween_property(_enemy, "modulate:a", 1.0, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(_enemy) or _enemy._is_dead:
			return
		_enemy.modulate.a = 1.0
		_enemy.set_meta(&"wake", 1.0)
		_state = 3
		_target_x = _enemy.global_position.x
		_next_dash = 0.85
		var camera := get_viewport().get_camera_2d() as StageCamera
		if camera:
			camera.change(StageCamera.Mode.FOLLOW)
		_battle_mood()
		_lock(false))

func _lock(on : bool) -> void:
	if not is_instance_valid(_enemy):
		return
	_enemy.hurtbox.set_deferred("monitorable", not on)
	for node in _enemy.find_children("*", "EnemyShooter", true, false):
		var shooter := node as EnemyShooter
		if on:
			shooter.suppressed = true
			shooter.stop()
		else:
			shooter.suppressed = false
			if shooter.has_phases():
				shooter.set_phase(0, true)

func _physics_process(delta : float) -> void:
	if _enemy == null or not is_instance_valid(_enemy) or _enemy._is_dead:
		return
	if _state == -1:
		# GREAT THING 3D急浮上演出中：実2Dレピドは完全非表示・静止で待機（重複ゼロ!）
		_enemy.visible = false
		return
	if _state == -2:
		# 真上クロスフェード中：3D艦と完全同一座標に静止して溶け込む（ブレ・飛びゼロ!）
		return
	_age += delta
	if not use_great_thing_entry:
		_enemy.modulate.a = clampf(_age / fade_in, 0.0, 1.0)
	var view := CameraView.visible_rect(_enemy)
	var hold_world_y := view.position.y + hold_y
	match _state:
		0:
			if not is_instance_valid(_garage):
				_start_leaving()
				return
			_enemy.global_position = _garage.dock_point()
			if _enemy.global_position.y >= hold_world_y:
				_state = 1
				if _runner:
					_runner.set_scroll_speed(0.0, 1.0)
		1:
			if is_instance_valid(_garage):
				_enemy.global_position = _garage.dock_point()
			_held += delta
			if _held >= hold_time:
				_start_leaving()
		2:
			# 入り江から出ていく: 横へは動かない。少し前(上)へ出て、陸地から離れる。陸地から出きったら、泳いで戦う
			_enemy.global_position.y = lerpf(_enemy.global_position.y, hold_world_y, 1.0 - exp(-2.0 * delta))
			if _clear_of_land():
				_state = 3
				_target_x = _enemy.global_position.x
				_next_dash = 0.6
		3:
			_free_age += delta
			_enemy.set_meta(&"wake", 1.0)
			_next_dash -= delta
			if _next_dash <= 0.0:
				_next_dash = randf_range(dash_gap.x, dash_gap.y)
				var center := view.get_center().x
				# いまの位置から、はっきり離れた位置へ(同じような場所で、うろうろしない)
				var pick := center + randf_range(-sway_x, sway_x)
				if absf(pick - _enemy.global_position.x) < sway_x * 0.5:
					pick = center + (sway_x if _enemy.global_position.x < center else -sway_x) * randf_range(0.6, 1.0)
				_target_x = pick
			var pos := _enemy.global_position
			pos.x = lerpf(pos.x, _target_x, 1.0 - exp(-dash_snap * delta)) # 素早く動き出して、ぴたっと止まる
			pos.y = lerpf(pos.y, hold_world_y + sin(_free_age * 0.9) * 10.0, 1.0 - exp(-4.0 * delta))
			_enemy.global_position = pos

## 入り江(基地の氷)から、船が完全に出たか。船首(下の端)が、入り江の上の端より上に出ていれば出た
func _clear_of_land() -> bool:
	if not is_instance_valid(_garage):
		return true
	var bow_y := _enemy.global_position.y + 190.0
	return _garage.global_position.y >= bow_y + 20.0

## 入り江から出て、戦い始める(スクロールを戻す)
func _start_leaving() -> void:
	if _state >= 2:
		return
	_state = 2
	var camera := get_viewport().get_camera_2d() as StageCamera
	if camera:
		camera.change(StageCamera.Mode.FOLLOW) # 出港したら、そのまま三画面に戻す
	_battle_mood()
	_lock(false)

## 戦いの始まり: スクロールを速くして(すごい速さで走りながら戦う)、暴風雨にする
func _battle_mood() -> void:
	if _runner:
		_runner.set_scroll_speed(battle_scroll, 2.5)
	var weather := get_tree().get_first_node_in_group("sea_weather") as SeaWeather
	if weather:
		weather.storm(storm_alpha, storm_speed)
