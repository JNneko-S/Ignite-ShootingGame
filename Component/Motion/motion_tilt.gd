extends Node
class_name MotionTilt
## 動きに合わせて機体の絵を傾ける部品。敵(や、動く Node2D)の子に置く。
##   向き: 進む方向へ機首(絵の下側)を向ける。Face Mode で「少し傾ける」か「進む向きへ完全に向く」を選ぶ
##           止まって撃っているあいだは、撃つ方向へ機首を向ける(Face Shots)
##   ロール: 曲がるときや横へ流れるときに、bank_tilt シェーダーで機体を斜めに倒して見せる
##           (曲がる内側の翼が奥へ沈み、暗くなる)
## 絵は機首が下向きの前提(ロールだけなら、機首が上の自機でも使える: Face Mode を NONE、Bank Per Turn を 0 に)。
## Target の Material が空なら、シェーダーを自動で付ける。
## 親が CharacterBody2D(自機など)なら、物理フレームで動きを測る(画面のフレームと物理フレームの差でガタつかないように)。

enum FaceMode { NONE, LEAN, FULL }

## 傾ける絵。空なら、親の "Sprite2D"
@export var target : Node2D
## 向きの変え方
##   NONE: 向きは変えない(ロールだけ)
##   LEAN: 進む向きへ少しだけ傾ける(最大 Lean Max Deg まで)。止まるとまっすぐに戻る。編隊のザコ向け
##   FULL: 進む向きへ機首を完全に向ける。突撃してくる敵や、ぐるっと回り込む敵向け
@export var face_mode : FaceMode = FaceMode.LEAN
## LEAN のときの、最大の傾き(度)
@export var lean_max_deg : float = 35.0
## 向きが追いつく速さ(大きいほどキビキビ)
@export var turn_sharpness : float = 9.0
## この速さ(px/秒)より遅いときは、止まっているとみなす
@export var min_speed : float = 25.0
## オンなら(LEAN のとき)、止まって撃っているあいだ、撃つ方向へ機首を向ける(自機を狙う弾幕なら自機の方、
## 横へ撃つ弾幕なら真横)。輪のように向きのない弾幕や、弾を撃たない敵は、今まで通り真下を向く
@export var face_shots : bool = true

@export_group("ロール")
## 最大のロール(度)。0 ならロールしない。80 を超えると絵が細くなりすぎる
@export var bank_max_deg : float = 55.0
## 曲がる速さ 1 ラジアン/秒あたりのロール(度)。旋回で倒れる量
@export var bank_per_turn : float = 22.0
## 横へ流れるときのロール(度)。Bank Side Speed で横へ動いたときに、この角度まで倒れる
@export var bank_per_side : float = 35.0
@export var bank_side_speed : float = 250.0
## ロールが追いつく速さ
@export var bank_sharpness : float = 7.0
## 遠近感の強さ(px)。小さいほど立体的(シェーダーの focal)
@export var perspective : float = 140.0
## 0 より大きければ、遠近感の強さを「絵(Texture)の横幅 × この値」にする(Perspective の代わり)。
## 絵の大きさが違っても、同じくらいの立体感になる(自機 PHOENIX は 99px で 220 なので、約 2.2)。
## アニメーションで絵が差し替わっても、その絵の幅に合わせ直す
@export var perspective_per_width : float = 0.0
## オンなら、親の直下にある Sprite2D をすべて(Target と一緒に)同じロールで傾ける。
## 何枚も重ねて1機を作っているボス向け。別の Material を持っている絵は傾けない
@export var all_sprites : bool = false

const SHADER := preload("res://Component/Motion/bank_tilt.gdshader")

var _owner2d : Node2D
var _material : ShaderMaterial
var _base_rotation : float = 0.0
var _started : bool = false
var _last_pos : Vector2
var _velocity : Vector2 = Vector2.ZERO
var _heading : float = 0.0 # 進む向きの角度(ラジアン)。旋回の速さを測る
var _turn_rate : float = 0.0
var _face : float = 0.0 # 絵に足している回転
var _roll : float = 0.0
## 撃つ方向を聞く砲口(親の直下の EnemyShooter)。なければ null
var _shooter : EnemyShooter
## 親が物理フレームで動く(CharacterBody2D)か
var _physics_owner : bool = false
## 遠近感の強さを決めたときの、絵の1コマの幅
var _focal_width : float = -1.0
## All Sprites で足した絵のマテリアル
var _extra_materials : Array[ShaderMaterial] = []

func _ready() -> void:
	_owner2d = get_parent() as Node2D
	if target == null and _owner2d:
		target = _owner2d.get_node_or_null("Sprite2D") as Node2D
	if target == null:
		set_process(false)
		set_physics_process(false)
		return
	_physics_owner = _owner2d is CharacterBody2D
	if face_shots and face_mode == FaceMode.LEAN and _owner2d is Enemy:
		for child in _owner2d.get_children():
			if child is EnemyShooter:
				_shooter = child
				break
	set_process(not _physics_owner)
	set_physics_process(_physics_owner)
	_setup_material()

## 敵ごとに別のロールにするので、マテリアルは1体ずつ持つ
func _setup_material() -> void:
	if bank_max_deg <= 0.0:
		return
	var current := target.material as ShaderMaterial
	if current and current.shader == SHADER:
		_material = current.duplicate()
	elif target.material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	else:
		push_warning("MotionTilt: %s には別の Material があるので、ロールは使いません" % target.get_path())
		return
	_material.set_shader_parameter("focal", perspective)
	target.material = _material
	if all_sprites and _owner2d:
		for child in _owner2d.get_children():
			var sprite := child as Sprite2D
			if sprite and sprite != target and sprite.material == null:
				# 絵ごとに別のマテリアルにする(1つを共有すると、まとめて描かれて頂点がずれ、部品がばらばらになる)。
				# 傾き・遠近は、毎フレーム同じ値を入れる
				var copy := _material.duplicate() as ShaderMaterial
				sprite.material = copy
				_extra_materials.append(copy)
	_update_focal()

## マテリアル全部(Target と、All Sprites で足した絵)に、同じ値を入れる
func _set_all(param : StringName, value : Variant) -> void:
	_material.set_shader_parameter(param, value)
	for extra in _extra_materials:
		extra.set_shader_parameter(param, value)

## Perspective Per Width のとき、今の絵の幅から、遠近感の強さを決め直す
func _update_focal() -> void:
	if _material == null or perspective_per_width <= 0.0:
		return
	var sprite := target as Sprite2D
	if sprite == null or sprite.texture == null:
		return
	# コマの幅ではなく、絵全体の幅で決める(hframes で横に並んだ絵は、シェーダーの中の座標が絵全体の大きさになる。
	# コマの幅で決めると遠近が強くなりすぎて、重ねた部品がばらばらにずれる)
	var width := float(sprite.texture.get_width())
	if sprite.region_enabled:
		width = sprite.region_rect.size.x
	if absf(width - _focal_width) > 0.5:
		_focal_width = width
		_set_all(&"focal", width * perspective_per_width)

func _process(delta : float) -> void:
	_step(delta)

func _physics_process(delta : float) -> void:
	_step(delta)

func _step(delta : float) -> void:
	if delta <= 0.0 or not is_instance_valid(_owner2d):
		return
	var pos := _owner2d.global_position
	if not _started:
		# 最初のフレームで、元の回転を覚える(左右反転などが済んだあと)
		_started = true
		_last_pos = pos
		_base_rotation = target.rotation
		return
	var velocity_now := (pos - _last_pos) / delta
	_last_pos = pos
	_velocity = _velocity.lerp(velocity_now, 1.0 - exp(-14.0 * delta))
	var speed := _velocity.length()
	var moving := speed > min_speed

	# 旋回の速さ(ラジアン/秒)
	var turn_now := 0.0
	if moving:
		var heading_now := _velocity.angle()
		turn_now = angle_difference(_heading, heading_now) / delta
		_heading = heading_now
	_turn_rate = lerpf(_turn_rate, turn_now, 1.0 - exp(-10.0 * delta))

	# 向き
	var face_target := _face
	var mode := face_mode
	if mode == FaceMode.LEAN and _owner2d is Enemy and (_owner2d as Enemy).nose_follows:
		mode = FaceMode.FULL # 宙返りや折り返しの途中は、進む向きへ完全に向く
	match mode:
		FaceMode.NONE:
			face_target = 0.0
		FaceMode.LEAN:
			face_target = 0.0
			if moving:
				# 機首は下のまま、横へ傾く(上へ戻るときも機首は下)
				var dir := Vector2(_velocity.x, absf(_velocity.y))
				var limit := deg_to_rad(lean_max_deg)
				face_target = clampf(dir.angle() - PI * 0.5, -limit, limit)
			var shot := _shot_facing(moving)
			if not is_nan(shot):
				face_target = shot
		FaceMode.FULL:
			if moving:
				face_target = _velocity.angle() - PI * 0.5 # 絵の機首は下(+y)
	_face = lerp_angle(_face, face_target, 1.0 - exp(-turn_sharpness * delta))
	target.rotation = _base_rotation + _face

	# ロール: 曲がる内側へ倒れる + 横へ流れる向きへ倒れる
	if _material:
		_update_focal() # アニメーションで絵が差し替わったとき
		var side_axis := Vector2.RIGHT.rotated(target.global_rotation) # 絵の +x の向き(画面上)
		var side := 0.0
		if moving:
			side = clampf(_velocity.dot(side_axis) / maxf(bank_side_speed, 1.0), -1.0, 1.0)
		var wanted := -_turn_rate * deg_to_rad(bank_per_turn) + side * deg_to_rad(bank_per_side)
		var limit_roll := deg_to_rad(bank_max_deg)
		wanted = clampf(wanted, -limit_roll, limit_roll)
		_roll = lerpf(_roll, wanted, 1.0 - exp(-bank_sharpness * delta))
		_set_all(&"roll", _roll)

## 撃つ方向へ機首を向けるときの、絵の回転(ラジアン)。向けないときは NAN。
## 自機を狙う弾幕は、止まっているあいだだけ(動いているあいだは、進む向きへの傾きのまま)。
## 横など決まった向きへ撃つ弾幕は、出てくるときから向けておく(どちらへ撃つ敵かが、撃つ前に分かるように)
func _shot_facing(moving : bool) -> float:
	if _shooter == null or not is_instance_valid(_shooter) or not _shooter.enabled or not _shooter.is_inside_tree():
		return NAN
	var angle := _shooter.facing_angle()
	if is_nan(angle):
		return NAN
	var turn := wrapf(angle - PI * 0.5, -PI, PI) # 絵の機首は下(+y)
	if moving and not (_shooter.faces_fixed_direction() and absf(turn) > deg_to_rad(lean_max_deg)):
		return NAN
	return turn
