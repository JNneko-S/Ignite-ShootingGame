extends Node2D
class_name AttackFx
## ボスの発射の炎と火花(EnemyShooter が、ボス・中ボスの砲口のときだけ呼ぶ)。
##   muzzle(): 撃つたびに、撃つ向きへ一瞬だけ出るギザギザの炎(マズルフラッシュ。シェーダー)と、飛び散る火花(パーティクル)。
##             連射すると「ババババッ」と、撃つたびに形の違う炎が瞬く
##   charge(): (今は使っていない)弾幕を撃ち始める前の溜め
## 色は、その弾幕の弾の絵の色から決める(弾のシーンごとに一度だけ調べて覚える)。
## 弾がたくさん出るので、砲口ごとに間を空け、画面に出ている光の数にも上限をつける。

const SHADER := preload("res://GameScene/Effect/attack_fx.gdshader")
## 同じ砲口が、光を出す間隔(秒)
const MUZZLE_GAP_MSEC : int = 40
## 同時に出ている光の上限
const MAX_ALIVE : int = 48

static var _alive : int = 0
static var _colors : Dictionary = {}
static var _white_tex : ImageTexture

var _progress_time : float = 0.3
var _age : float = 0.0
var _mat : ShaderMaterial
var _follow : Node2D

static func _white() -> ImageTexture:
	if _white_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex

## 撃った瞬間の光と火花
static func muzzle(shooter : Node2D, pattern : ShotPattern, aim_angle : float) -> void:
	if not is_instance_valid(shooter) or not shooter.is_inside_tree() or _alive >= MAX_ALIVE:
		return
	var now := Time.get_ticks_msec()
	if now - int(shooter.get_meta(&"attack_fx_msec", -100000)) < MUZZLE_GAP_MSEC:
		return
	shooter.set_meta(&"attack_fx_msec", now)
	var color := color_of(pattern)
	var size := 26.0 + 1.5 * clampf(pattern.bullet_count, 1, 10)
	_spawn(shooter, 0, color, size, 0.06, null, aim_angle)
	_sparks(shooter, color, aim_angle, pattern)

## 弾幕を撃ち始める前の溜め(seconds 秒かけて、溜まっていく)
static func charge(shooter : Node2D, pattern : ShotPattern, seconds : float) -> void:
	if not is_instance_valid(shooter) or not shooter.is_inside_tree() or seconds < 0.25 or _alive >= MAX_ALIVE:
		return
	_spawn(shooter, 1, color_of(pattern), 70.0, minf(seconds, 1.2), shooter)

static func _spawn(shooter : Node2D, mode : int, color : Color, size : float, time : float, follow : Node2D, angle : float = 0.0) -> void:
	var fx := AttackFx.new()
	fx._progress_time = time
	fx._follow = follow
	var sprite := Sprite2D.new()
	sprite.texture = _white()
	# 2px の絵を、横 size × 1.3、縦 size px にする。左端(砲口)を中心に置き、撃つ向きへ回す
	sprite.centered = false
	sprite.offset = Vector2(0, -1)
	sprite.scale = Vector2(size * 0.65, size * 0.5)
	fx.rotation = angle
	fx._mat = ShaderMaterial.new()
	fx._mat.shader = SHADER
	fx._mat.set_shader_parameter("color", color)
	fx._mat.set_shader_parameter("seed", randf() * TAU)
	fx._mat.set_shader_parameter("progress", 0.0)
	sprite.material = fx._mat
	fx.add_child(sprite)
	fx.z_as_relative = false
	fx.z_index = 6
	shooter.get_tree().current_scene.add_child(fx)
	fx.global_position = shooter.global_position

## 撃った向きへ、火花が少し飛び散る
static func _sparks(shooter : Node2D, color : Color, aim_angle : float, pattern : ShotPattern) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 4 + mini(pattern.bullet_count, 4)
	p.lifetime = 0.25
	p.direction = Vector2.from_angle(aim_angle)
	p.spread = clampf(pattern.spread_angle * 0.5, 25.0, 180.0)
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 240.0
	p.damping_min = 200.0
	p.damping_max = 400.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	ramp.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = add
	p.z_as_relative = false
	p.z_index = 6
	shooter.get_tree().current_scene.add_child(p)
	p.global_position = shooter.global_position
	p.emitting = true
	p.finished.connect(p.queue_free)

## 弾幕の弾の色(弾のシーンの絵の、色のついた画素の平均。調べられなければ橙)
static func color_of(pattern : ShotPattern) -> Color:
	if pattern == null or pattern.bullet_scene == null:
		return Color(1.0, 0.6, 0.3)
	var key := pattern.bullet_scene.resource_path
	if _colors.has(key):
		return _colors[key]
	var color := Color(1.0, 0.6, 0.3)
	var node := pattern.bullet_scene.instantiate()
	var sprite : Sprite2D = null
	for child in node.find_children("*", "Sprite2D", true, false):
		sprite = child
		break
	if sprite and sprite.texture:
		var image := sprite.texture.get_image()
		if image:
			if image.is_compressed():
				image.decompress()
			var sum := Color(0, 0, 0, 0)
			var n := 0
			var step := maxi(image.get_width() / 12, 1)
			for y in range(0, image.get_height(), step):
				for x in range(0, image.get_width(), step):
					var c := image.get_pixel(x, y)
					if c.a > 0.5:
						sum += c
						n += 1
			if n > 0:
				var root_modulate : Color = (node as CanvasItem).modulate if node is CanvasItem else Color.WHITE
				color = Color(sum.r / n, sum.g / n, sum.b / n) * sprite.self_modulate * sprite.modulate * root_modulate
				# 光として見えるよう、明るさをそろえる
				var m := maxf(color.r, maxf(color.g, color.b))
				if m > 0.01:
					color = Color(color.r / m, color.g / m, color.b / m)
	node.free()
	_colors[key] = color
	return color

func _ready() -> void:
	_alive += 1

func _exit_tree() -> void:
	_alive -= 1

func _process(delta : float) -> void:
	_age += delta
	if is_instance_valid(_follow):
		global_position = _follow.global_position
	var t := _age / maxf(_progress_time, 0.01)
	_mat.set_shader_parameter("progress", t)
	if t >= 1.0:
		queue_free()
