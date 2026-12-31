extends Hitbox
class_name Bullet

@export var animation_player : AnimationPlayer
## true なら、敵に当たっても消えずに貫通する
@export var pierce : bool = false

var direction : Vector2 = Vector2.UP
var speed : float = 600.0
var accel : float = 0.0
## 0 より大きければ、この秒数で消える(BASTION のショットガンなど、届く距離が短い弾)。最後は薄くなって消える
var life : float = 0.0
## true なら、敵の中心に近いほど威力が高い(VESPA のスナイパー)。中心から Center Full Ratio 以内は満点、判定の端で Center Edge Scale 倍
var center_aim : bool = false
const CENTER_FULL_RATIO : float = 0.2
const CENTER_EDGE_SCALE : float = 0.5
## 敵の中心に当たったとき(Center Aim の弾だけ)。位置は当たった所
signal center_hit(at : Vector2)

## 追いかける相手(ロックショット)。null ならまっすぐ飛ぶ
var homing_target : Node2D
## 追いかけるときに曲がる速さ(度/秒)
var homing_turn_rate : float = 720.0
## 台風で曲がらない弾(ロックショット・スナイパー・ショットガン)。Typhoon が見る
var storm_proof : bool = false
## 追いかけるときも、真上からこの角度(度)より横へは曲がらない(弾が横向きに飛んで、敵の弾と見まちがえないように)
const HOMING_MAX_ANGLE : float = 45.0

func _ready() -> void:
	add_to_group("player_shot") # 台風が、自機の弾を曲げるのに使う
	z_as_relative = false
	z_index = 12 # 列車・戦車・敵本体より確実に手前、イグナイト炎(34〜35)・敵弾(37)より奥
	if animation_player:
		animation_player.play("Shoot")
	if not pierce:
		damage_dealt.connect(_on_damage_dealt)
	var notifier := VisibleOnScreenNotifier2D.new()
	add_child(notifier)
	notifier.screen_exited.connect(queue_free)

## dmg は小数でもよい(四捨五入して、最低1にする。0.85 などが切り捨てで 0 にならないように)
func setup(dir : Vector2, spd : float, dmg : float, acc : float = 0.0) -> void:
	direction = dir.normalized()
	speed = spd
	damage = maxi(roundi(dmg), 1)
	accel = acc
	rotation = direction.angle() + PI / 2.0

## この当たり判定に当たったときの威力(小数)。Center Aim の弾は、弾の進む向きに対する、敵の中心からの横のずれで決まる
func damage_against(hurtbox : Area2D) -> float:
	if not center_aim:
		return float(damage)
	var shape_node : CollisionShape2D = null
	for child in hurtbox.get_children():
		if child is CollisionShape2D and not child.disabled:
			shape_node = child
			break
	if shape_node == null or shape_node.shape == null:
		return float(damage)
	var half := _half_width(shape_node)
	var side := absf((global_position - shape_node.global_position).dot(direction.orthogonal()))
	var ratio := clampf(side / maxf(half, 1.0), 0.0, 1.0)
	if ratio <= CENTER_FULL_RATIO:
		center_hit.emit(global_position)
		return float(damage)
	return damage * lerpf(1.0, CENTER_EDGE_SCALE, (ratio - CENTER_FULL_RATIO) / (1.0 - CENTER_FULL_RATIO))

## 当たり判定の、横の半分の幅(画面の px)
static func _half_width(shape_node : CollisionShape2D) -> float:
	var s := shape_node.global_transform.get_scale().abs()
	var shape := shape_node.shape
	if shape is CircleShape2D:
		return (shape as CircleShape2D).radius * maxf(s.x, s.y)
	if shape is CapsuleShape2D:
		return (shape as CapsuleShape2D).radius * s.x
	if shape is RectangleShape2D:
		return (shape as RectangleShape2D).size.x * 0.5 * s.x
	return 24.0

## 当たったら消える。同じフレームで重なっている別の敵には、もうダメージを与えない
func _on_damage_dealt(_hurtbox : Hurtbox) -> void:
	damage = 0
	collision_shape.set_deferred("disabled", true)
	hide()
	set_physics_process(false)
	queue_free()

const _FIRE_PIERCE_SHADER := preload("res://GameScene/Effect/fire_pierce.gdshader")
static var _fire_pierce_mat : ShaderMaterial

## イグナイトの跡(鏡)を通った: 当たっても消えずに、貫通する火の弾になる
func become_fire_pierce() -> void:
	if pierce or has_meta(&"fire_pierce"):
		return
	set_meta(&"fire_pierce", true)
	pierce = true
	if damage_dealt.is_connected(_on_damage_dealt):
		damage_dealt.disconnect(_on_damage_dealt)
	if damage_dealt.is_connected(_on_homing_hit):
		damage_dealt.disconnect(_on_homing_hit)
	# Lv4〜5 ビーム用の見えない弾が跡をくぐったときは、炎の槍として可視化する
	var sprite := get_node_or_null("Sprite2D") as CanvasItem
	if sprite:
		sprite.visible = true
		if _fire_pierce_mat == null:
			_fire_pierce_mat = ShaderMaterial.new()
			_fire_pierce_mat.shader = _FIRE_PIERCE_SHADER
		sprite.material = _fire_pierce_mat
	scale = Vector2(scale.x * 1.1, scale.y * 1.35) # 鋭く長い貫通槍シルエット
	z_as_relative = false
	z_index = 36 # 炎(34〜35)より手前、敵弾(37)より奥
	modulate = Color(1.7, 0.95, 0.45) # 火の色
	damage_dealt.connect(func(_h : Hurtbox) -> void: MirrorFx.melt(get_tree(), global_position)) # 当たった所が融ける
	_start_fire_trail()
	MirrorFx.heat_up(self) # 加熱されて、白熱 → 火の色へ。火の粉が散る
	MirrorFx.pierce(get_tree(), global_position, direction)

## ロックショットにする。相手を追いかけて曲がり、当たったら消える(通り抜けて何度も当たらないように)
func set_homing(target : Node2D, turn_rate : float) -> void:
	homing_target = target
	storm_proof = true
	homing_turn_rate = turn_rate
	if not damage_dealt.is_connected(_on_homing_hit):
		damage_dealt.connect(_on_homing_hit)

func _on_homing_hit(_hurtbox : Hurtbox) -> void:
	queue_free()

func _physics_process(delta : float) -> void:
	_update_fire_trail()
	if life > 0.0:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		if life < 0.08:
			modulate.a = minf(modulate.a, life / 0.08)
	speed = maxf(speed + accel * delta, 0.0)
	if homing_target:
		if is_instance_valid(homing_target) and homing_target.is_inside_tree():
			var max_turn := deg_to_rad(homing_turn_rate) * delta
			var wanted := direction.angle_to(global_position.direction_to(homing_target.global_position))
			direction = direction.rotated(clampf(wanted, -max_turn, max_turn))
			var from_up := clampf(Vector2.UP.angle_to(direction), -deg_to_rad(HOMING_MAX_ANGLE), deg_to_rad(HOMING_MAX_ANGLE))
			direction = Vector2.UP.rotated(from_up)
			rotation = direction.angle() + PI / 2.0
		else:
			homing_target = null # 相手が倒れたら、そのまままっすぐ飛ぶ
	global_position += direction * speed * delta

## 貫通する火の弾の尾(外側の炎 + 内側の白熱コア)。炎や敵より手前に出して一目で分かるように
const FIRE_TRAIL_POINTS : int = 9
var _fire_trail : Line2D
var _fire_core_trail : Line2D

func _start_fire_trail() -> void:
	_fire_trail = Line2D.new()
	_fire_trail.top_level = true # 弾と一緒に動かさず、通った所に残す
	_fire_trail.z_as_relative = false
	_fire_trail.z_index = 36
	_fire_trail.width = 11.0
	_fire_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	var fade := Gradient.new()
	fade.set_color(0, Color(0.95, 0.22, 0.04, 0.0))
	fade.add_point(0.55, Color(1.0, 0.55, 0.1, 0.65))
	fade.set_color(1, Color(1.0, 0.88, 0.4, 0.92))
	_fire_trail.gradient = fade
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 0.1))
	taper.add_point(Vector2(1.0, 1.0))
	_fire_trail.width_curve = taper
	add_child(_fire_trail)

	_fire_core_trail = Line2D.new()
	_fire_core_trail.top_level = true
	_fire_core_trail.z_as_relative = false
	_fire_core_trail.z_index = 36
	_fire_core_trail.width = 3.5
	_fire_core_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	var core_fade := Gradient.new()
	core_fade.set_color(0, Color(1.0, 0.95, 0.75, 0.0))
	core_fade.set_color(1, Color(1.0, 1.0, 0.92, 0.95))
	_fire_core_trail.gradient = core_fade
	_fire_core_trail.width_curve = taper
	add_child(_fire_core_trail)

	var embers := MirrorFx.make_embers(false)
	if embers != null:
		add_child(embers)
	add_child(MirrorFx.make_halo(36.0, 0.7))

func _update_fire_trail() -> void:
	if _fire_trail == null:
		return
	_fire_trail.add_point(global_position)
	while _fire_trail.get_point_count() > FIRE_TRAIL_POINTS:
		_fire_trail.remove_point(0)
	if _fire_core_trail:
		_fire_core_trail.add_point(global_position)
		while _fire_core_trail.get_point_count() > FIRE_TRAIL_POINTS:
			_fire_core_trail.remove_point(0)
