extends Node
class_name SwanSpareTurrets
## ブラックスワンの予備砲台。ボス(Enemy)の子に置く。
## 翼の砲台(WingTurretL/R)を壊すと、少しして、その場所に小さな予備の砲台がせり出す:
##   ・ふだん … 壊れた側の大砲が、弱くなったワインダーをまた撃てる(CrossFireState が、"spare" の目印を見て弱くする)
##   ・カウンター大技(サンドストーム)のあいだ … 予備の砲台が「シンデレラアンバー」風の攻撃をする:
##       1. 左右の壁で滑って、3発に増えてはね返る赤い弾(外へ向かって、少しずつ上へ開く)
##       2. 自機を狙う青い扇の弾
##     壊した砲台の側だけが撃つ。
## 砲台が直ったら(補給機など)、予備の砲台は引っ込む。

const AMBER := preload("res://Component/Boss/amber_bottom_attack.gd")
const SIDE_BULLET : PackedScene = preload("res://GameScene/Bullet/E_Pink_Medium.tscn")
const FAN_BULLET : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")
const TEXTURE : Texture2D = preload("res://Assets/EmeraldDoom/doom_big_bit.png")

## 砲台を壊してから、予備がせり出すまで(秒)
@export var deploy_delay : float = 2.0
## アンバー風の攻撃の1周(秒): はね返る弾 → 青い扇 → 休み
@export var cycle : float = 4.6
## はね返る弾の速さと、はね返ったあとの横の速さ(元の画面の px/フレーム)
@export var side_speed : float = 3.2
@export var bounce_speed : float = 5.4
## 青い扇の弾の速さ(px/秒)
@export var fan_speed : float = 150.0

## 難易度ごと(EASY / NORMAL / HARD / ANOTHER): はね返る弾を撃つ間隔(フレーム)と、扇の弾の数
const SIDE_EVERY : Array[int] = [16, 12, 9, 7]
const FAN_WAY : Array[int] = [5, 7, 7, 9]

var _enemy : Enemy
var _spell : CounterSpell
## 砲台ごと: {"part": EnemyPart, "gun": EnemyShooter, "side": -1/1, "wait": 秒, "node": Sprite2D}
var _slots : Array[Dictionary] = []
var _frame : int = 0
var _side_shot : int = 0
var _bullets : Node

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy:
		_setup.call_deferred()

func _setup() -> void:
	for child in _enemy.get_children():
		if child is CounterSpell:
			_spell = child
	for node in _enemy.find_children("WingTurret*Part", "", true, false):
		var part := node as EnemyPart
		if part and not part.shooters.is_empty():
			_slots.append({"part": part, "gun": part.shooters[0], "side": signf(part.position.x), "wait": 0.0, "node": null})

func _physics_process(delta : float) -> void:
	if _enemy == null or _enemy._is_dead:
		return
	for slot in _slots:
		var part := slot["part"] as EnemyPart
		if part.is_destroyed():
			if slot["node"] == null:
				slot["wait"] += delta
				if slot["wait"] >= deploy_delay:
					_deploy(slot)
		elif slot["node"] != null or slot["wait"] > 0.0:
			_retract(slot)
	if _spell and _spell.is_active():
		_attack()
		_frame += 1
	else:
		_frame = 0
		_side_shot = 0
		if _bullets:
			_bullets.closed = true
			_bullets = null

func _deploy(slot : Dictionary) -> void:
	var part := slot["part"] as EnemyPart
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 3
	part.get_parent().add_child(sprite)
	sprite.position = part.position
	var full := Vector2.ONE * 0.3
	sprite.scale = Vector2.ZERO
	sprite.create_tween().tween_property(sprite, "scale", full, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slot["node"] = sprite
	var gun := slot["gun"] as EnemyShooter
	gun.enabled = true
	gun.set_meta(&"spare", true)
	Explosion.spawn(get_tree(), Explosion.WAVE, sprite.global_position, 0.9)

func _retract(slot : Dictionary) -> void:
	if slot["node"] != null:
		(slot["node"] as Node).queue_free()
		slot["node"] = null
		(slot["gun"] as EnemyShooter).remove_meta(&"spare")
	slot["wait"] = 0.0

func _attack() -> void:
	if EnemyShooter.is_holding_fire():
		return
	var up := _slots.filter(func(s : Dictionary) -> bool: return s["node"] != null)
	if up.is_empty():
		return
	var tier := clampi(DifficultyTuning.chosen(), 0, 3)
	var t := fposmod(_frame / 60.0, cycle)
	if t < 1.6:
		if _frame % SIDE_EVERY[tier] == 0:
			_fire_sides(up)
	else:
		_side_shot = 0
		if t >= 2.2 and t < 3.4 and _frame % 24 == 0:
			_fire_fans(up, tier)

## 壁で滑ってはね返る弾。斜め下(45度)から、撃つごとに横の少し上(112度)まで開く
func _fire_sides(up : Array) -> void:
	var view := CameraView.visible_rect(_enemy)
	var frame_scale : float = view.size.x / AMBER.FRAME.x
	if _bullets == null:
		_bullets = AMBER.BounceBullets.new()
		_bullets.origin = view.position
		_bullets.scale_factor = frame_scale
		_bullets.bounce_speed = bounce_speed
		get_tree().current_scene.add_child(_bullets)
	_bullets.origin = view.position
	var spread := 45.0 + 67.0 * minf(_side_shot, 9.0) / 9.0
	_side_shot += 1
	for slot in up:
		var from := (slot["node"] as Sprite2D).global_position
		var angle : float = 90.0 - float(slot["side"]) * spread # 左(-1)は左下、右(+1)は右下へ
		var bullet := _spawn(SIDE_BULLET, from, angle, 0.0)
		_bullets.add_straight(bullet, (from - view.position) / frame_scale, angle, side_speed)

## 自機を狙う青い扇。左右が交互に撃つ
func _fire_fans(up : Array, tier : int) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var slot : Dictionary = up[(_frame / 24) % up.size()]
	var from := (slot["node"] as Sprite2D).global_position
	var aim := rad_to_deg((player.global_position - from).angle())
	var way := FAN_WAY[tier]
	for i in way:
		_spawn(FAN_BULLET, from, aim - 45.0 + 90.0 * i / maxi(way - 1, 1), fan_speed)

func _spawn(scene : PackedScene, at : Vector2, angle_deg : float, speed : float) -> EnemyBullet:
	var bullet := scene.instantiate() as EnemyBullet
	get_tree().current_scene.add_child(bullet)
	bullet.source_id = _enemy.get_instance_id()
	bullet.global_position = at
	bullet.setup(Vector2.from_angle(deg_to_rad(angle_deg)), speed, 1.0)
	return bullet
