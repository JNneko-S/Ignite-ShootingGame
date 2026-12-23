extends Node
class_name LepidoAbyss
## レピド第三形態の攻撃「深海」の、暗さとサーチライト(Sea Ice Stage)。ボス(Enemy)の子に置く。LepidoAttacks が begin() / set_light() / finish() で動かす。
##   ・画面が深海のように真っ暗になる。自機のまわりだけ、ぼんやり明るい(暗がりの弾は、うっすらとしか見えない)
##   ・潜水艦が船首のサーチライトを点けて、左右に振る。光の中は明るく見える
##   ・自機がライトに入ると、光の中の弾が自機のほうへ集まってくる。ただし、ライトの振れる向き(左右)にも引きずられて流れる
## 暗さは、ゲームの世界の中(敵・弾・自機より手前の Z。HUD は別の CanvasLayer なので暗くならない)に、画面を覆う四角をシェーダーで描く。
## 大技・形態の変わり目・ボスが倒れたときは、ひとりでに明るく戻る。

const SHADER : Shader = preload("res://Component/Sea/lepido_abyss.gdshader")
## 自機のまわりの明るい円の半径(px)
@export var player_radius : float = 95.0
## ライトの開き(片側の角度)・長さ・左右に振る角度・1往復の秒数
@export var cone_half_deg : float = 13.0
@export var cone_length : float = 1000.0
@export var sweep_deg : float = 55.0
@export var sweep_period : float = 7.2
## ライトに入ったとき、光の中の弾が自機へ向く速さ(度/秒)と、ライトの振れる向きに流される強さ(px/秒)
@export var gather_turn_deg : float = 190.0
@export var drag_speed : float = 70.0

var _enemy : Enemy
var _layer : Node2D
var _rect : ColorRect
var _mat : ShaderMaterial
var _want_dark : bool = false
var _want_light : bool = false
var _dark : float = 0.0 # 暗さ(0〜1)
var _light : float = 0.0 # ライトの強さ(0〜1)
var _sweep_t : float = 0.0
var _caught : float = 0.0 # 自機がライトに入っている強さ(見た目用)
var _phase_at_begin : int = -1

func _ready() -> void:
	BulletServerHost.require_nodes(get_tree()) # 弾に触る仕掛けがいつも動くので、C++ の弾にしない
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	_enemy.tree_exiting.connect(_remove_layer)
	_connect.call_deferred()

func _connect() -> void:
	for child in _enemy.get_children():
		if child is BossPhaseController:
			child.phase_started.connect(func(_i : int) -> void: finish())

## 暗くする(暗くなりきるまで、およそ 1.2 秒)
func begin() -> void:
	_make_layer()
	_want_dark = true
	_want_light = false
	_sweep_t = 0.0

## サーチライトを点ける・消す
func set_light(on : bool) -> void:
	_want_light = on and _want_dark
	if on:
		_sweep_t = randf() * sweep_period # 振り始める向きは、毎回ちがう

## 明るく戻す
func finish() -> void:
	_want_dark = false
	_want_light = false

## 自機が今ライトに入っているか
func is_caught() -> bool:
	return _caught > 0.5

## ライトの出る位置(主砲の砲口。なければ船首)
func origin() -> Vector2:
	var attacks := _enemy.get_node_or_null("LepidoAttacks")
	if attacks and attacks.has_method("muzzle"):
		return attacks.muzzle()
	return _enemy.global_position + Vector2(0.0, 150.0)

func _make_layer() -> void:
	if _layer:
		return
	_layer = Node2D.new()
	_layer.z_as_relative = false
	_layer.z_index = 40 # 弾(36〜39)より手前
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	_layer.add_child(_rect)
	var scene := get_tree().current_scene
	scene.add_child(_layer)

func _remove_layer() -> void:
	if _layer and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null

func _fighting() -> bool:
	if _enemy == null or not is_instance_valid(_enemy) or _enemy._is_dead:
		return false
	for child in _enemy.get_children():
		if child is CounterSpell and (child as CounterSpell).is_active():
			return false
	return true

func _physics_process(delta : float) -> void:
	if _layer == null:
		return
	if not _fighting():
		finish()
	_dark = move_toward(_dark, 1.0 if _want_dark else 0.0, delta / (1.2 if _want_dark else 0.7))
	_light = move_toward(_light, 1.0 if _want_light else 0.0, delta / 0.45)
	if _light > 0.0:
		_sweep_t += delta
	if _dark <= 0.0 and not _want_dark:
		_remove_layer()
		return
	var from := origin()
	var angle := _cone_angle()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var caught := false
	if player and _light > 0.6 and _in_cone(player.global_position, from, angle):
		caught = true
		_gather(player.global_position, from, angle, delta)
	_caught = move_toward(_caught, 1.0 if caught else 0.0, delta / 0.25)
	_update_shader(player, from, angle)

## ライトの向き(真下から、左右に振る)
func _cone_angle() -> float:
	return PI / 2.0 + sin(_sweep_t * TAU / sweep_period) * deg_to_rad(sweep_deg)

## ライトが今どちらへ振れているか(+1 = 画面の右へ、-1 = 左へ)
func _sweep_sign() -> float:
	# 角度が増える(真下から時計回り)= 画面の左へ振れている
	return -signf(cos(_sweep_t * TAU / sweep_period))

func _in_cone(p : Vector2, from : Vector2, angle : float) -> bool:
	var to := p - from
	if to.length() > cone_length:
		return false
	return absf(angle_difference(to.angle(), angle)) <= deg_to_rad(cone_half_deg) + 0.05

## 自機がライトに入った: 光の中の弾が、自機へ向かって集まる。ライトの振れる向きにも引きずられる
func _gather(player_pos : Vector2, from : Vector2, angle : float, delta : float) -> void:
	var turn := deg_to_rad(gather_turn_deg) * delta
	var side := Vector2.from_angle(angle).orthogonal() # ライトに直角(真下を向いているときは画面の右)
	var drag := side * _sweep_sign() * drag_speed * delta
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal():
			continue
		if not _in_cone(bullet.global_position, from, angle):
			continue
		var want := bullet.direction.angle_to(player_pos - bullet.global_position)
		bullet.direction = bullet.direction.rotated(clampf(want, -turn, turn))
		bullet.rotation = bullet.direction.angle() + PI / 2.0
		bullet.global_position += drag

func _update_shader(player : Node2D, from : Vector2, angle : float) -> void:
	# 四角を、いま見えている範囲に合わせる(シェーダーの座標は、四角の左上からの、世界の px)
	var view := CameraView.visible_rect(_enemy).grow(24.0)
	_layer.global_position = view.position
	_rect.size = view.size
	var xf := Transform2D(0.0, -view.position)
	var zoom := 1.0
	_mat.set_shader_parameter("rect_size", _rect.size)
	_mat.set_shader_parameter("darkness", _dark)
	_mat.set_shader_parameter("light", _light)
	_mat.set_shader_parameter("caught", _caught)
	_mat.set_shader_parameter("player_pos", xf * player.global_position if player else Vector2(-9999, -9999))
	_mat.set_shader_parameter("player_radius", player_radius * zoom)
	_mat.set_shader_parameter("cone_origin", xf * from)
	_mat.set_shader_parameter("cone_angle", angle)
	_mat.set_shader_parameter("cone_half", deg_to_rad(cone_half_deg))
	_mat.set_shader_parameter("cone_length", cone_length * zoom)
	_mat.set_shader_parameter("time", GameClock.msec() / 1000.0)
