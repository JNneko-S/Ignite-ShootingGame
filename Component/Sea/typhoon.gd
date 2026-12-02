extends Node2D
class_name Typhoon
## 台風(Sea Ice Stage)。画面の中をゆっくり動き回る、渦。
##   ・渦に入った敵の弾は、渦の向きに沿って曲がっていく(中心に近いほど強く)。弾の速さは変わらない
##   ・自機と自機の弾は、曲がらない
##   ・見た目は、回る雲の腕(渦巻き)と、風の筋。強さ(Intensity)で、濃さと曲がり方が変わる
## ステージの "typhoon_on" / "typhoon_off" シグナル(StageSignalEvent)で、湧く・消える。最初から出しておくなら Start Active
## 動き: カメラの真ん中を中心に、Roam X / Roam Y の幅で、ゆっくり回るように動く(リサージュ)

## 渦の半径(px)
@export var radius : float = 150.0
## 曲がる強さ(中心での、弾が1秒に曲がる角度。度/秒。+ が時計回り)
@export var swirl_deg : float = 110.0
## 動き回る幅(px)と、動く速さ
@export var roam : Vector2 = Vector2(150.0, 120.0)
@export var roam_speed : Vector2 = Vector2(0.23, 0.17)
## 最初から出しておくか
@export var start_active : bool = false
## 見た目の濃さ
@export_range(0.0, 1.0, 0.05) var opacity : float = 0.5

## 強さ(0 = 消えている、1 = 全開)。シグナルで、時間をかけて変わる
var intensity : float = 0.0
var _target : float = 0.0
var _time : float = 0.0
var _spin : float = 0.0
var _center : Vector2 = Vector2.ZERO
var _runner : StageRunner
## 渦のまわりを巻いて飛ぶ、風の粒(角度 a・半径 r・角速度 w・大きさ・長さ)
var _specks : Array[Dictionary] = []
## 湧いたときに、画面の外から入ってくる(1 → 0)
var _approach : float = 0.0
const SPECK_MAX : int = 110

func _ready() -> void:
	add_to_group("typhoon")
	z_as_relative = false
	z_index = -4 # 地面より手前、敵や弾より奥
	if start_active:
		intensity = 1.0
		_target = 1.0
	_connect.call_deferred()

func _connect() -> void:
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if _runner:
		_runner.stage_signal.connect(_on_signal)

func _on_signal(signal_name : String, _text : String) -> void:
	if signal_name == "typhoon_on":
		_target = 1.0
		_approach = 1.0 # 画面の外から、風を巻きながら入ってくる
	elif signal_name == "typhoon_off":
		_target = 0.0

## ワールドの位置 p が、渦の中でどのくらい強く効くか(0〜1)
func strength_at(p : Vector2) -> float:
	var d := p.distance_to(global_position)
	if d >= radius:
		return 0.0
	return (1.0 - d / radius) * intensity

func _physics_process(delta : float) -> void:
	_time += delta
	intensity = move_toward(intensity, _target, delta / 2.5)
	var view := CameraView.visible_rect(self)
	_center = view.get_center()
	_approach = move_toward(_approach, 0.0, delta / 7.0)
	var coming := Vector2(620.0, -340.0) * (_approach * _approach) # 湧いたときは、右上の外から入ってくる
	global_position = _center + Vector2(sin(_time * roam_speed.x * TAU) * roam.x, cos(_time * roam_speed.y * TAU) * roam.y) + coming
	if intensity <= 0.001:
		return
	_spin += delta * 1.1
	var turn := deg_to_rad(swirl_deg) * delta
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal():
			continue
		var k := strength_at(bullet.global_position)
		if k <= 0.0:
			continue
		bullet.direction = bullet.direction.rotated(turn * k)
		bullet.rotation = bullet.direction.angle() + PI / 2.0

func _process(delta : float) -> void:
	_update_specks(delta)
	queue_redraw()

## 渦のまわりを巻く風の粒を、増やして・動かす(強さと、画面に入った度合いで、数が変わる)
func _update_specks(delta : float) -> void:
	if intensity > 0.01 and _specks.size() < SPECK_MAX:
		var spawn_n := int(round(SPECK_MAX * 0.9 * delta * intensity)) + (1 if randf() < 0.6 * intensity else 0)
		for i in spawn_n:
			_specks.append({"a": randf() * TAU, "r": radius * randf_range(0.8, 1.35), "w": randf_range(2.0, 3.4), "s": randf_range(1.4, 3.2), "tail": randf_range(0.10, 0.22)})
	for sp in _specks:
		var inner : float = 1.0 - clampf(float(sp["r"]) / radius, 0.0, 1.0)
		sp["a"] = float(sp["a"]) + float(sp["w"]) * (1.0 + inner * 2.4) * delta # 中心ほど速く回る
		sp["r"] = float(sp["r"]) - radius * (0.16 + 0.1 * inner) * delta # だんだん巻き込まれる
	_specks = _specks.filter(func(sp : Dictionary) -> bool: return float(sp["r"]) > radius * 0.07)

func _draw() -> void:
	if intensity <= 0.001:
		return
	var a := opacity * intensity
	# 渦巻きの腕: 外から中心へ巻き込む、白い雲の筋
	for arm in 4:
		var points := PackedVector2Array()
		var start := _spin + TAU * arm / 4.0
		for i in 28:
			var t := float(i) / 27.0
			var r := radius * (1.0 - t * 0.92)
			var ang := start + t * 3.4
			points.append(Vector2(cos(ang), sin(ang)) * r)
		for i in range(1, points.size()):
			var k := float(i) / points.size()
			draw_line(points[i - 1], points[i], Color(0.1, 0.25, 0.33, a * 0.35 * (0.3 + k)), 4.0 + 8.0 * k) # 白い腕の下に、暗い影(氷の上でも見えるように)
			draw_line(points[i - 1], points[i], Color(0.92, 0.97, 1.0, a * (0.15 + 0.7 * k)), 2.0 + 7.0 * k)
	# 風の粒: 渦に巻き込まれて飛ぶ、白い筋(雪や氷のかけらも混じる)
	for sp in _specks:
		var r : float = sp["r"]
		var ang : float = sp["a"]
		var head := Vector2(cos(ang), sin(ang)) * r
		var tail_ang : float = ang - float(sp["tail"]) * (1.0 + (1.0 - r / radius) * 1.4)
		var tail := Vector2(cos(tail_ang), sin(tail_ang)) * (r + radius * 0.03)
		var fade : float = clampf((1.0 - r / radius) * 2.2, 0.0, 1.0) * clampf((radius * 1.35 - r) / (radius * 0.35), 0.0, 1.0)
		draw_line(tail, head, Color(0.95, 0.98, 1.0, a * (0.2 + 0.7 * fade)), float(sp["s"]))
		if int(ang * 10.0) % 3 == 0:
			draw_rect(Rect2(head, Vector2(2.0, 2.0)), Color(1.0, 1.0, 1.0, a * fade))
	# 目: 中心の薄い穴
	draw_circle(Vector2.ZERO, radius * 0.1, Color(0.05, 0.12, 0.16, a * 0.9))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.85, 0.95, 1.0, a * 0.25), 1.5)
