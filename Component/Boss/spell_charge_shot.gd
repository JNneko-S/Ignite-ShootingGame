extends Node2D
## カウンター大技の「溜め撃ち」。ボス(Enemy)の子に置く。
## 大技のあいだ、何秒かごとに: ボスの前にエネルギーを集めて、大きな紫玉を溜め → 自機へ向けて、どーんと撃つ。
## 紫玉はカウンター弾(金色の輪): イグナイトの軌跡で返してボスに当てると、COUNTER BREAK。
## 狙いは撃つ少し前に決まって、細い線で予告される(そこから動けば当たらない)。

const BULLET : PackedScene = preload("res://GameScene/Bullet/E_Massive_Light_Green.tscn")

## 大技が始まってから最初の溜めまで / 撃ってから次の溜めまで / 溜めの長さ / 狙いを決めるのは撃つ何秒前か(秒)
@export var first_delay : float = 3.0
@export var rest_time : float = 5.0
@export var charge_time : float = 1.6
@export var lock_time : float = 0.45
## ボスから見た砲口の位置
@export var muzzle : Vector2 = Vector2(0, 62)
## カウンター弾として返したときの割合(削る量は、CounterSpell の Break Share が優先)と、玉の大きさ
@export var counter_ratio : float = 0.05
@export var orb_scale : float = 2.8
## 撃つ直前の狙い予告線を描くか
@export var show_aim_line : bool = true

## 難易度ごと(EASY / NORMAL / HARD / ANOTHER): 弾の速さと、左右に添える小さめの玉の角度(0 なら、添えない)
const SPEED : Array[float] = [220.0, 260.0, 300.0, 340.0]
const SIDE_DEG : Array[float] = [0.0, 0.0, 28.0, 24.0]

var _enemy : Enemy
var _spell : CounterSpell
## 大技が始まってからの時間。次の溜めが始まる時間
var _time : float = 0.0
var _next : float = 0.0
## 溜めている時間(溜めていなければ -1)
var _charge : float = -1.0
var _aim : float = PI * 0.5

func _ready() -> void:
	_enemy = get_parent() as Enemy
	z_index = 4
	top_level = true
	_find_spell.call_deferred()

func _find_spell() -> void:
	if _enemy:
		for child in _enemy.get_children():
			if child is CounterSpell:
				_spell = child

func _physics_process(delta : float) -> void:
	if _spell == null or not _spell.is_active() or _enemy._is_dead:
		_time = 0.0
		_next = first_delay
		if _charge >= 0.0:
			_charge = -1.0
			queue_redraw()
		return
	_time += delta
	global_position = _enemy.global_position + muzzle
	if _charge < 0.0:
		if _time >= _next and not EnemyShooter.is_holding_fire():
			_charge = 0.0
		return
	var before := _charge
	_charge += delta
	var lock_at := charge_time - lock_time
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and before < lock_at:
		_aim = (player.global_position - global_position).angle()
	if _charge >= charge_time:
		_fire()
		_charge = -1.0
		_next = _time + rest_time
	queue_redraw()

func _fire() -> void:
	var tier := clampi(DifficultyTuning.chosen(), 0, 3)
	_spawn(_aim, SPEED[tier], orb_scale)
	if SIDE_DEG[tier] > 0.0:
		for side in [-1.0, 1.0]:
			_spawn(_aim + deg_to_rad(SIDE_DEG[tier]) * side, SPEED[tier] * 0.75, orb_scale * 0.65)
	ScreenFlash.play(get_tree(), 0.45)
	Explosion.spawn(get_tree(), Explosion.WAVE, global_position, 1.6)
	var camera := get_viewport().get_camera_2d()
	if camera and camera.has_method("shake"):
		camera.shake(6.0, 0.3)

func _spawn(angle : float, speed : float, size : float) -> void:
	var bullet := BULLET.instantiate() as EnemyBullet
	bullet.scale *= size
	get_tree().current_scene.add_child(bullet)
	bullet.source_id = _enemy.get_instance_id()
	bullet.global_position = global_position
	bullet.counter_hp_ratio = counter_ratio
	bullet.add_child(CounterMarker.new())
	bullet.setup(Vector2.from_angle(angle), speed, 1.0)

func _draw() -> void:
	if _charge < 0.0:
		return
	var k := _charge / charge_time
	# 吸い込まれる光の筋
	for i in 14:
		var phase := fposmod(_charge * 2.2 + i * 0.37, 1.0)
		var out := Vector2.from_angle(i * TAU / 14.0 + floorf(_charge * 2.2 + i * 0.37) * 1.7)
		var far := lerpf(70.0, 8.0, phase)
		draw_line(out * far, out * (far + 14.0 * (1.0 - phase) + 3.0), Color(0.85, 0.55, 1.0, phase), 2.0)
	# 縮んでくる輪
	var ring := fposmod(_charge * 2.5, 1.0)
	draw_arc(Vector2.ZERO, lerpf(52.0, 10.0, ring), 0.0, TAU, 32, Color(1.0, 0.82, 0.3, ring), 2.0)
	# ふくらむ玉
	var r := lerpf(3.0, 22.0, ease(k, 0.6)) * (1.0 + 0.08 * sin(_charge * 45.0))
	draw_circle(Vector2.ZERO, r * 1.5, Color(0.6, 0.15, 0.9, 0.35))
	draw_circle(Vector2.ZERO, r, Color(0.8, 0.3, 1.0, 0.9))
	draw_circle(Vector2.ZERO, r * 0.5, Color(1.0, 0.95, 0.7))
	# 狙いの予告線
	if show_aim_line and _charge >= charge_time - lock_time:
		var flicker := 0.35 + 0.35 * float(int(_charge * 20.0) % 2)
		draw_line(Vector2.from_angle(_aim) * 24.0, Vector2.from_angle(_aim) * 520.0, Color(1.0, 0.4, 0.9, flicker), 2.0)
