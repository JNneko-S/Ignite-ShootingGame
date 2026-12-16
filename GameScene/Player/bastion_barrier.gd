extends Node2D
class_name BastionBarrier
## BASTION の MAXイグナイトのバリア。自機の前に押し出され、横へ広がる三日月の盾。
##   ・触れた敵弾は、黒い弾もふくめて全部はね返す(イグナイトの反射弾になって、敵へ向かう)
##   ・敵のレーザー(BeamShooter)は、ここで押し返す("beam_blocker" グループ)
##   ・自機の前(Front Distance)について動く。横幅は画面の Width Ratio(半分)
## 見た目はシェーダー(bastion_barrier.gdshader)。

const SHADER := preload("res://GameScene/Player/bastion_barrier.gdshader")

## 自機から前へ、どれだけ離して張るか(px)と、両端が自機の方へ曲がる大きさ(px)
@export var front_distance : float = 140.0
@export var bend : float = 24.0
## 帯の厚さ(px。当たり判定にも使う)
@export var thickness : float = 14.0
## 広がりきったときの横幅(画面の幅に対する割合)
@export var width_ratio : float = 0.5
## 押し出して広がるまでの時間(秒)
@export var deploy_time : float = 0.4
## はね返した弾が、続けてほかの弾を返せる時間(ミリ秒)
@export var chain_window_msec : int = 300

var player : Player
var _deploy : float = 0.0
var _closing : bool = false
var _half_width : float = 30.0
var _center : Vector2
var _flash : float = 1.0
var _shell : Polygon2D
var _mat : ShaderMaterial
## このバリアではね返した弾の数(実績「鏡の城」)
var reflected_count : int = 0
const MIRROR_CASTLE_COUNT : int = 100

func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 6
	add_to_group("beam_blocker")
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_shell = Polygon2D.new()
	_shell.material = _mat
	_shell.texture = _white()
	add_child(_shell)
	if is_instance_valid(player):
		_center = player.global_position
	var camera := StageCamera.of(self)
	if camera:
		camera.shake(5.0, 0.35)

static var _white_tex : ImageTexture
static func _white() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex

## 消える(縮んで、自機の方へ戻りながら薄くなる)
func close() -> void:
	_closing = true

func _physics_process(delta : float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	_deploy = move_toward(_deploy, 0.0 if _closing else 1.0, delta / maxf(deploy_time, 0.01))
	if _closing and _deploy <= 0.0:
		queue_free()
		return
	_flash = maxf(_flash - delta * 2.0, 0.0)
	var view := CameraView.visible_rect(self)
	var k := _ease(_deploy)
	# 自機の前へ押し出されながら、横へ広がる(自機について動く)
	_center = player.global_position + Vector2(0.0, -front_distance * k)
	_half_width = lerpf(24.0, view.size.x * width_ratio * 0.5, k)
	global_position = _center
	global_rotation = 0.0
	_update_shell()
	if not _closing and player._is_alive:
		_reflect_bullets()

func _ease(t : float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)

func _update_shell() -> void:
	var h := bend + thickness * 6.0
	var size := Vector2(_half_width * 2.0, h * 2.0)
	_shell.polygon = PackedVector2Array([Vector2(-size.x * 0.5, -h), Vector2(size.x * 0.5, -h), Vector2(size.x * 0.5, h), Vector2(-size.x * 0.5, h)])
	var tex := Vector2(_white().get_size())
	_shell.uv = PackedVector2Array([Vector2.ZERO, Vector2(tex.x, 0), tex, Vector2(0, tex.y)])
	_mat.set_shader_parameter("size", size)
	_mat.set_shader_parameter("half_width", _half_width)
	_mat.set_shader_parameter("bend", bend * _ease(_deploy))
	_mat.set_shader_parameter("thickness", thickness)
	_mat.set_shader_parameter("intensity", clampf(_deploy * 1.4, 0.0, 1.0))
	_mat.set_shader_parameter("flash", _flash)

## 盾の帯の、横の位置 x(この盾から見た)での、縦の位置
func _curve_y(local_x : float) -> float:
	var u := clampf(absf(local_x) / maxf(_half_width, 1.0), 0.0, 1.0)
	return bend * _ease(_deploy) * u * u

## 帯に触れた敵弾を、全部はね返す
func _reflect_bullets() -> void:
	var params : IgniteParams = player.ignite_aura.params if player.ignite_aura else null
	if params == null:
		return
	var until := GameClock.msec() + chain_window_msec
	var reach := thickness + 6.0
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal():
			continue
		var local := bullet.global_position - _center
		if absf(local.x) > _half_width:
			continue
		var d := local.y - _curve_y(local.x)
		if d > -reach and d < reach and bullet.barrier_reflect(params, until):
			_flash = maxf(_flash, 0.35)
			reflected_count += 1
			if reflected_count == MIRROR_CASTLE_COUNT:
				Achievements.unlock("mirror_castle")

## 敵のレーザーが、この盾に当たるまでの距離(当たらなければ INF)。盾の帯を、折れ線にして調べる
func block_distance(origin : Vector2, dir : Vector2, max_len : float) -> float:
	if _closing or _deploy < 0.3:
		return INF
	var best := INF
	var steps := 12
	var prev := _center + Vector2(-_half_width, _curve_y(-_half_width))
	for i in range(1, steps + 1):
		var x := lerpf(-_half_width, _half_width, float(i) / steps)
		var point := _center + Vector2(x, _curve_y(x))
		var hit : Variant = Geometry2D.segment_intersects_segment(origin, origin + dir * max_len, prev, point)
		if hit != null:
			best = minf(best, origin.distance_to(hit as Vector2))
		prev = point
	return best
