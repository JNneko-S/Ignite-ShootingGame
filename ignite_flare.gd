extends Area2D
class_name IgniteFlare
## イグナイト中に、自機が通った跡に残る火。life 秒かけて縮んで消える。
## 触れた敵弾を反射弾にする。横に動けば、横一列の火の壁になる。
## IgniteAura が生成するので、シーンに置く必要はない。

var _params : IgniteParams
var _mask : int = 0
var _radius : float = 20.0
var _life : float = 3.5
## 寿命のうち、最後のこの割合が「鎮火」の間(その前は、火も鏡の判定も弱らない)
const EXTINGUISH_RATIO : float = 0.3
var _chain_window_msec : int = 2000
## 鏡として弾を返したとき(位置は弾のいた所)
signal reflected(at : Vector2)
## この火が置かれたときの、自機の進んだ向き(長さ 1)。鏡の面は、この向きに沿った線。ZERO なら、まだ鏡にならない
var tangent : Vector2 = Vector2.ZERO
## 返した弾の狙いの補正の角度(度)。イグナイトのレベルが低いほど広い(IgniteAura が入れる)
var assist_deg : float = 0.0
## 置かれた時刻(ミリ秒)。置いた直後は、自機のショットを曲げない
var born_msec : int = 0
## 縦に伸ばした跡で、自機が寄った方向(左右。ZERO なら寄っていない)。ZERO でなければ、弾はどちら側から当たっても、この向きへ返る
var lean_dir : Vector2 = Vector2.ZERO
## 鎮火が始まった火(半透明)。消えるまでは弾を返せる。HARD・ANOTHER では、返した弾の飛ぶ速さが半分になる
var _weak : bool = false
## 薄れきって見えなくなった火。もう弾を返せない
var _gone : bool = false
## HARD・ANOTHER で、半透明の火が返した弾の速さの倍率
const WEAK_HARD_SPEED : float = 0.5
var _flame : IgniteFlame
var _flash_tween : Tween

func setup(params : IgniteParams, mask : int, radius : float, life : float, chain_window : float) -> void:
	_params = params
	_mask = mask
	_radius = radius
	_life = life
	_chain_window_msec = int(chain_window * 1000.0)

func _ready() -> void:
	collision_layer = 0
	collision_mask = _mask
	# イグナイトの発動は、当たり判定の処理の途中(弾に触れた合図など)から始まることがあるので、判定の設定は遅らせて行う
	set_deferred(&"monitorable", false)

	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = _radius
	shape_node.shape = circle
	add_child.call_deferred(shape_node)
	area_entered.connect(_on_area_entered)
	add_to_group("beam_blocker") # 跡の火は、敵のレーザーも止める(BeamShooter が block_distance で長さを切る)
	add_to_group("ignite_flare") # イグナイトの軌跡が残っているか判定する用(ディザスター第3形態バリア等)

	# 見た目: 機体の色の、小さな焔のかたまり + 進行方向に沿う鏡面ライン
	_flame = IgniteFlame.new()
	_flame.set_style(_radius * 0.45, 0.85, 1.3, 7, 1.0)
	_flame.set_radius(_radius * 0.75)
	if tangent != Vector2.ZERO:
		_flame.set_mirror(tangent, 1.0)
	add_child(_flame)
	# 鎮火: 寿命の前半はふつうに燃え続け(鏡の判定も保つ)、最後の短い間に、熾火の色になって薄れ、炎の粉になって舞い散る
	var burn := _life * (1.0 - EXTINGUISH_RATIO)
	var out := _life * EXTINGUISH_RATIO
	create_tween().tween_callback(_extinguish.bind(out)).set_delay(burn)

## 鎮火の動き: 形は崩さずに、火が熾火の色になって薄れ、炎の粉(塵)になって舞い散る
func _extinguish(out : float) -> void:
	remove_from_group("beam_blocker") # 鎮火が始まった火は、もうレーザーを止めない
	_weak = true
	if _flame and tangent != Vector2.ZERO:
		_flame.set_mirror(tangent, 0.35) # 鎮火中は鏡面の光沢を落として見分ける
	_scatter_embers()
	var dust := CPUParticles2D.new()
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 0.55
	dust.amount = maxi(6, roundi(22.0 * MirrorFx.light_scale())) # 光の出どころが多いほど、粉を減らす(眩しさ対策)
	dust.lifetime = out * 1.2
	dust.local_coords = false
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = _radius * 0.7
	dust.direction = Vector2.UP
	dust.spread = 110.0
	dust.gravity = Vector2(0.0, -40.0) # 熱で、粉が上へ舞う
	dust.initial_velocity_min = 14.0
	dust.initial_velocity_max = 55.0
	dust.damping_min = 20.0
	dust.damping_max = 40.0
	dust.texture = MirrorFx.glow_texture() # 丸い粉(四角にならないように)
	dust.scale_amount_min = 0.05
	dust.scale_amount_max = 0.12
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.5, 1.0))
	ramp.set_color(1, Color(0.6, 0.12, 0.04, 0.0))
	dust.color_ramp = ramp
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	dust.material = mat
	add_child(dust)
	dust.emitting = true
	var fade := create_tween().set_parallel(true)
	fade.tween_property(self, "modulate", Color(0.9, 0.35, 0.13, 0.0), out)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_property(self, "scale", Vector2(0.8, 0.8), out) # 縮みすぎず、ぐにゃっと潰れない
	fade.chain().tween_callback(func() -> void: _gone = true)
	await get_tree().create_timer(out * 1.2, false).timeout
	if is_inside_tree():
		queue_free()

func _on_area_entered(area : Area2D) -> void:
	if HitOrder.defer(_on_area_entered, self, area):
		return # 同じフレームの当たりは、まとめて決まった順番で処理する(リプレイがずれないように)
	if _gone:
		return # 見えなくなった火は、もう弾を返せない
	if not (area is EnemyBullet and area.is_normal()) or area.is_unreflectable() or tangent == Vector2.ZERO:
		return
	# 鏡: 弾のいる側を向いた面の向きへ、垂直に跳ね返す。鏡から離れていく弾は、そのまま通す
	var normal := tangent.orthogonal()
	if lean_dir != Vector2.ZERO:
		normal = lean_dir # 縦の跡で自機が寄った方向へ返す(どちら側の弾も)
	else:
		if (area.global_position - global_position).dot(normal) < 0.0:
			normal = -normal
		if area.direction.dot(normal) >= 0.0:
			return
	var speed_scale := WEAK_HARD_SPEED if _weak and DifficultyTuning.chosen() >= DifficultyTuning.HARD else 1.0
	var scorch := MirrorFx.reflect(get_tree(), area.global_position, normal, tangent) # 鏡で返した演出 + 連鎖音階 + 焼赫弾判定
	area.mirror_reflect(_params, normal, assist_deg, speed_scale, scorch)
	pulse_mirror()
	reflected.emit(area.global_position)

## 弾を返した・自機ショットが通過して着火した瞬間に、鏡面を一瞬キラッと光らせる
func pulse_mirror() -> void:
	if _flame == null or _gone:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flame.set_mirror_flash(1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_flame.set_mirror_flash, 1.0, 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## 黒い弾と鍔迫り合いする半径(px)
func clash_radius() -> float:
	return _radius * 0.8 * scale.x

## 弱って弾を返せなくなった瞬間: 火の粉がぱっと舞い散る(外へ飛んで、熱で上へ流れ、暗い赤になって消える)
func _scatter_embers() -> void:
	var embers := CPUParticles2D.new()
	embers.emitting = false
	embers.one_shot = true
	embers.explosiveness = 0.95
	embers.amount = maxi(5, roundi(16.0 * MirrorFx.light_scale()))
	embers.lifetime = 0.8
	embers.local_coords = false
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = _radius * 0.5
	embers.direction = Vector2.UP
	embers.spread = 180.0
	embers.gravity = Vector2(0.0, -70.0)
	embers.initial_velocity_min = 50.0
	embers.initial_velocity_max = 150.0
	embers.damping_min = 60.0
	embers.damping_max = 110.0
	embers.texture = MirrorFx.glow_texture()
	embers.scale_amount_min = 0.05
	embers.scale_amount_max = 0.11
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.65, 0.65))
	ramp.add_point(0.35, Color(1.0, 0.55, 0.15, 0.6))
	ramp.set_color(1, Color(0.55, 0.1, 0.03, 0.0))
	embers.color_ramp = ramp
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	embers.material = mat
	add_child(embers)
	embers.emitting = true

## 敵のレーザー(BeamShooter)を止める: 始点 origin から向き dir へ伸びる光線が、この火(円)に当たるまでの距離。当たらなければ INF
func block_distance(origin : Vector2, dir : Vector2, max_len : float) -> float:
	if tangent == Vector2.ZERO:
		return INF # まだ鏡にならない火(置いた直後)は止めない
	var r := _radius * 0.8 * scale.x + 4.0 # 火の大きさ(光線の太さの分を少し足す)
	var to_center := global_position - origin
	var along := to_center.dot(dir)
	var perp_sq := to_center.length_squared() - along * along
	if perp_sq > r * r:
		return INF
	if to_center.length_squared() <= r * r:
		return 0.0
	var t := along - sqrt(r * r - perp_sq)
	if t < 0.0 or t > max_len:
		return INF
	return t

## 自機のショットなど、向きを持つ物を鏡で曲げる。曲げたら true。from_side は物のいる位置、direction は今の向き
func bend(from_side : Vector2, direction : Vector2) -> Vector2:
	var normal := tangent.orthogonal()
	if (from_side - global_position).dot(normal) < 0.0:
		normal = -normal
	if direction.dot(normal) >= 0.0:
		return direction
	return (direction - 2.0 * direction.dot(normal) * normal).normalized()
