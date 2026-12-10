extends Node
## 「シンデレラアンバー」(ケツイ弾幕風の boss04_2.txt の stage2_3)の、下から迫る攻撃の移植。
## AfterburnerDive の子に置き、AfterburnerDive の Bottom Attack に入れる。体当たりで画面の下へ抜けたあとに run() が呼ばれる。
##   1. 画面の下の真ん中から、せり上がってくる
##   2. 子機を1つ、画面の上へ飛ばす。子機は、自機を狙う青い扇の弾を撃つ
##   3. 本体の左右から赤(ピンク)の弾を撃つ。弾は左右の壁に当たると少し下へ滑って、3発に増えてはね返る
##   4. 本体はゆっくり迫り上がる。子機を壊すか、時間が来たら終わって、上へ抜ける
## 迫り上がるあいだは、エンジンの炎を下へ噴き(触れるとやられる)、左右の翼の光線を下へ乱射する。
## 数値は元のまま(元の画面は 354×472、速さは 1フレームあたりの px)。難易度は元の Level 1 の値。
## 画面の大きさに合わせて、位置と速さを同じ倍率で広げる。

const SIDE_BULLET : PackedScene = preload("res://GameScene/Bullet/E_Pink_Medium.tscn")
const BIT_BULLET : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")
const BIT_TEXTURE : Texture2D = preload("res://Assets/EmeraldDoom/doom_big_bit.png")

## 元の画面の大きさ
const FRAME := Vector2(354.0, 472.0)
## 本体の左右の砲口の位置(本体の中心から)と、そこからの半径
const OPTION := Vector2(62.0, -72.0)
const SHOT_RADIUS : float = 20.0

## せり上がって定位置に着くまでのフレーム数と、定位置の高さ
@export var enter_frames : int = 100
@export var enter_y : float = 416.0
## 迫りきる高さと、そこまでのフレーム数(子機が生きているあいだ)
@export var rise_y : float = 152.0
@export var rise_frames : int = 720
## 子機の体力。これだけダメージを与えると壊れて、攻撃が早く終わる
@export var bit_hp : int = 900
## 左右の弾の速さと、はね返ったあとの横の速さ(px/フレーム)
@export var side_speed : float = 4.5
@export var bounce_speed : float = 7.648
## 子機の弾の数と速さ(px/フレーム)
@export var bit_way : int = 9
@export var bit_speed : float = 3.5
## 下へ乱射する光線(ボスの子の BeamShooter の名前)。交互に、ばらばらの向きへ撃ち続ける
@export var down_beams : Array[String] = ["WingLaserL", "WingLaserR"]
## 1本が撃ち直す間隔(フレーム)と、予告・撃っている時間(秒)。予告 + 撃つ時間は、間隔より短くする
@export var beam_interval_frames : int = 90
@export var beam_warn : float = 0.65
@export var beam_fire : float = 0.65
## 向きの範囲(真下から左右へ何度まで)と、撃ちながら振る角度の最大(度)
@export var beam_spread_deg : float = 50.0
@export var beam_swing_deg : float = 30.0
## エンジンの点火の予告が始まってから、炎が伸びきるまでのフレーム数
@export var flame_delay_frames : int = 60

signal _ticked

var _dive : AfterburnerDive
var _boss : Enemy
var _view : Rect2
var _scale : float = 1.0
## 本体の位置(元の画面の座標)
var _pos : Vector2
var _bit : Bit
var _bullets : BounceBullets
## 乱射の前の、光線の設定(終わったら戻す)
var _beam_saved : Dictionary = {}

func _physics_process(_delta : float) -> void:
	_ticked.emit()

## 攻撃を1回する。from_y は、始めるときの本体の高さ(画面の座標。画面の下の外)
func run(dive : AfterburnerDive, from_y : float) -> void:
	_dive = dive
	_boss = dive.get_parent() as Enemy
	_view = CameraView.visible_rect(_boss)
	_scale = _view.size.x / FRAME.x
	_pos = Vector2(FRAME.x * 0.5, (from_y - _view.position.y) / _scale)
	_apply()
	_bullets = BounceBullets.new()
	_bullets.origin = _view.position
	_bullets.scale_factor = _scale
	_bullets.bounce_speed = bounce_speed
	get_tree().current_scene.add_child(_bullets)
	_set_beams(true)
	await _attack()
	if is_instance_valid(_bit):
		_bit.break_up(false)
	if is_instance_valid(_bullets):
		_bullets.closed = true # 残った弾が全部消えたら、自分も消える
	_stop_down_beams()
	_flames_out()
	_set_beams(false)

func _attack() -> void:
	# 1. 画面の下からせり上がる
	var from := _pos.y
	for f in enter_frames:
		if not await _tick():
			return
		var k := float(f + 1) / enter_frames
		_pos.y = lerpf(from, enter_y, sin(k * PI * 0.5))
		_apply()
	# 2. 子機を飛ばす
	_bit = Bit.new()
	_bit.hp = bit_hp
	_bit.texture = BIT_TEXTURE
	get_tree().current_scene.add_child(_bit)
	var bit_pos := _pos
	var bit_move := 2.0 * (30.0 - bit_pos.y) / (1.3 * 70.0) # 最初の21フレームは一定、残りで減速して、上の端の近くで止まる
	var bit_step := bit_move
	_bit.global_position = _to_world(bit_pos)
	# 3・4. 撃ちながら迫り上がる
	var rise := (rise_y - _pos.y) / rise_frames
	var shot := 0
	_dive._ignite() # 点火の予告(炎がちらつく。まだ当たらない)
	for f in rise_frames:
		if not await _tick():
			return
		if not is_instance_valid(_bit) or _bit.broken:
			break
		_pos.y += rise
		_apply()
		if f == flame_delay_frames:
			_boss.create_tween().tween_method(_dive._set_power, 0.45, 1.0, 0.25)
		for i in down_beams.size():
			if f % beam_interval_frames == i * beam_interval_frames / down_beams.size():
				_fire_down_beam(down_beams[i])
		if f < 70:
			bit_pos.y += bit_step
			if f >= 21:
				bit_step -= bit_move / 49.0
			_bit.global_position = _to_world(bit_pos)
		elif f == 70:
			_bit.arm()
		if f % 7 == 0:
			_fire_sides(shot)
			shot += 1
		if f >= 70 and (f - 70) % 10 == 0:
			_fire_bit(bit_pos, f - 70)
	if is_instance_valid(_bit):
		_bit.break_up(_bit.broken)
	# 上へ抜けて、ひと呼吸おく
	var to := 110.0 + randf_range(-10.0, 10.0)
	var speed := (to - _pos.y) * 1.13 / 80.0
	for f in 80:
		if not await _tick():
			return
		_pos.y += speed if f < 70 else speed * (79 - f) / 10.0
		_apply()
	for f in 36:
		if not await _tick():
			return

## 1フレーム進むのを待つ。ボスが倒されたら false
func _tick() -> bool:
	await _ticked
	return _dive._alive()

func _apply() -> void:
	_dive._set_pos(_to_world(_pos))

func _to_world(p : Vector2) -> Vector2:
	return _view.position + p * _scale

## 本体の左右から1発ずつ。向きは、斜め下(45度)から、12回かけて横の少し上(112度)まで開く
func _fire_sides(shot : int) -> void:
	if EnemyShooter.is_holding_fire():
		return
	var spread := 45.0 + (112.0 - 45.0) * minf(shot, 12.0) / 12.0
	if shot > 11:
		spread = 112.0
	for side in [-1.0, 1.0]: # -1 = 左、1 = 右
		var angle : float = 90.0 - side * spread
		var from := _pos + Vector2(side * OPTION.x, OPTION.y) \
			+ Vector2(cos(deg_to_rad(angle)), sin(deg_to_rad(90.0 + spread))) * SHOT_RADIUS
		_bullets.add_straight(_spawn(SIDE_BULLET, from, angle, 0.0), from, angle, side_speed)

## 子機の青い扇の弾。自機を狙い、狙いが少しぶれる
func _fire_bit(at : Vector2, frame : int) -> void:
	if EnemyShooter.is_holding_fire():
		return
	var player := _find_player()
	if player == null:
		return
	var aim := rad_to_deg((player.global_position - _to_world(at)).angle())
	aim += 5.0 * sin(TAU * frame / 55.0) * randf_range(0.5, 1.0)
	for i in bit_way:
		var angle := aim - 70.0 + 140.0 * i / maxi(bit_way - 1, 1)
		_spawn(BIT_BULLET, at, angle, bit_speed * 60.0 * _scale)

func _spawn(scene : PackedScene, at : Vector2, angle_deg : float, speed : float) -> EnemyBullet:
	var bullet := scene.instantiate() as EnemyBullet
	get_tree().current_scene.add_child(bullet)
	bullet.source_id = _boss.get_instance_id()
	bullet.z_index = 5
	bullet.global_position = _to_world(at)
	bullet.setup(Vector2.from_angle(deg_to_rad(angle_deg)), speed, 1.0)
	return bullet

## 光線を1本、下のばらばらの向きへ撃つ(段階に関係なく撃つ)
func _fire_down_beam(beam_name : String) -> void:
	if EnemyShooter.is_holding_fire():
		return
	var beam := _boss.get_node_or_null(beam_name) as BeamShooter
	if beam == null:
		return
	if not _beam_saved.has(beam_name):
		_beam_saved[beam_name] = [beam.start_angle_deg, beam.sweep_deg, beam.clockwise, beam.warn_time, beam.fire_time]
	beam.start_angle_deg = 90.0 + randf_range(-beam_spread_deg, beam_spread_deg) # 90 度が真下
	beam.sweep_deg = randf_range(0.0, beam_swing_deg)
	beam.clockwise = randf() < 0.5
	beam.warn_time = beam_warn
	beam.fire_time = beam_fire
	beam.start_beam()

## 乱射をやめて、光線の設定を元に戻す
func _stop_down_beams() -> void:
	if not is_instance_valid(_boss):
		return
	for beam_name in _beam_saved:
		var beam := _boss.get_node_or_null(beam_name) as BeamShooter
		if beam:
			beam.stop_beam()
			var saved : Array = _beam_saved[beam_name]
			beam.start_angle_deg = saved[0]
			beam.sweep_deg = saved[1]
			beam.clockwise = saved[2]
			beam.warn_time = saved[3]
			beam.fire_time = saved[4]
	_beam_saved.clear()

## エンジンの炎を消す
func _flames_out() -> void:
	if is_instance_valid(_boss) and _dive._alive():
		_boss.create_tween().tween_method(_dive._set_power, 1.0, 0.0, _dive.flame_out_time)

## この攻撃のあいだは、ボスの光線が勝手に撃つのを止める(下へ撃つのは、この攻撃が決める)
func _set_beams(silent : bool) -> void:
	if not is_instance_valid(_boss):
		return
	for node in _boss.find_children("*", "", true, false):
		if node is BeamShooter:
			node.set_silenced(silent)

## 自機("player" グループには自機の子のノードも入っているので、型で選ぶ)
func _find_player() -> Player:
	for node in get_tree().get_nodes_in_group("player"):
		if node is Player:
			return node
	return null

## 壁ではね返る弾を、1フレームずつ動かす。ボスが倒されても弾が止まらないように、ステージに直接置く
class BounceBullets extends Node:
	var origin : Vector2
	var scale_factor : float = 1.0
	var bounce_speed : float = 7.648
	## もう新しい弾は来ない
	var closed : bool = false
	var _list : Array[Dictionary] = []

	## まっすぐ飛んで、左右の壁に当たったらはね返る弾
	func add_straight(bullet : EnemyBullet, at : Vector2, angle_deg : float, speed : float) -> void:
		_list.append({"ref": weakref(bullet), "pos": at, "vel": Vector2.from_angle(deg_to_rad(angle_deg)) * speed,
			"angle": angle_deg, "side": -1.0 if angle_deg > 90.0 else 1.0, "slide": -1, "accel": 0.0, "bounced": false})

	func _physics_process(_delta : float) -> void:
		var added : Array[Dictionary] = []
		for i in range(_list.size() - 1, -1, -1):
			var b : Dictionary = _list[i]
			var bullet : EnemyBullet = b["ref"].get_ref()
			# 消えた・跳ね返された・焼かれた弾は、もう動かさない
			if bullet == null or bullet.is_queued_for_deletion() or not bullet.is_normal():
				_list.remove_at(i)
				continue
			var pos : Vector2 = b["pos"]
			var side : float = b["side"]
			if b["slide"] >= 0:
				# 壁を下へ滑りながら、5フレームごとに1発ずつ、内側へはね返る弾を出す(全部で3発)
				var t : int = b["slide"]
				if t % 5 == 0:
					added.append(_bounce(bullet, pos, b["angle"], side))
				if t >= 10:
					bullet.queue_free()
					_list.remove_at(i)
					continue
				pos.y += 5.754
				b["slide"] = t + 1
			else:
				var vel : Vector2 = b["vel"]
				pos += vel
				vel.x += b["accel"]
				b["vel"] = vel
				var half := FRAME.x * 0.5
				if not b["bounced"] and absf(pos.x - half) >= half - 13.0:
					pos.x = half + (half - 13.0) * side
					b["slide"] = 0
			b["pos"] = pos
			bullet.global_position = origin + pos * scale_factor
		_list.append_array(added)
		if closed and _list.is_empty():
			queue_free()

	## 内側へ勢いよくはね返って、だんだん壁の側へ戻りながら落ちる弾
	func _bounce(source : EnemyBullet, at : Vector2, angle_deg : float, side : float) -> Dictionary:
		var open := absf(angle_deg - 90.0)
		var rate := 1.0 - (112.0 - open) * 0.01 / 67.0
		var bullet := SIDE_BULLET.instantiate() as EnemyBullet
		get_tree().current_scene.add_child(bullet)
		bullet.source_id = source.source_id
		bullet.z_index = 5
		bullet.global_position = origin + at * scale_factor
		bullet.setup(Vector2.DOWN, 0.0, 1.0)
		return {"ref": weakref(bullet), "pos": at, "vel": Vector2(-side * rate * bounce_speed, 2.23 + (open - 45.0) * 0.002877),
			"angle": angle_deg, "side": side, "slide": -1, "accel": 0.10198 * side, "bounced": true}

## 画面の上に残る子機。自機のショットで壊せる
class Bit extends Node2D:
	var hp : int = 900
	var texture : Texture2D
	var broken : bool = false
	var _sprite : Sprite2D
	var _hurtbox : Hurtbox
	var _time : float = 0.0

	func _ready() -> void:
		z_as_relative = false
		z_index = 4
		_sprite = Sprite2D.new()
		_sprite.texture = texture
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.scale = Vector2.ONE * 0.5
		add_child(_sprite)

	## 当たり判定を付ける(定位置に着いてから)
	func arm() -> void:
		_hurtbox = (load("res://Component/Hurtbox/hurtbox.tscn") as PackedScene).instantiate() as Hurtbox
		_hurtbox.collision_layer = 64 # 敵の当たり(自機の弾が当たる)
		_hurtbox.collision_mask = 8
		var shape := CircleShape2D.new()
		shape.radius = 24.0
		(_hurtbox.get_node("CollisionShape2D") as CollisionShape2D).shape = shape
		add_child(_hurtbox)
		_hurtbox.recieved_damage.connect(_on_damage)

	func _on_damage(amount : int) -> void:
		if broken:
			return
		hp -= amount
		_sprite.modulate = Color(2.0, 2.0, 2.0)
		_sprite.create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.08)
		if hp <= 0:
			broken = true

	func _process(delta : float) -> void:
		_time += delta
		_sprite.position.y = sin(_time * 4.0) * 3.0

	## 消える。destroyed なら、爆発する
	func break_up(destroyed : bool) -> void:
		Explosion.spawn(get_tree(), Explosion.EXPLOSIVE if destroyed else Explosion.ZAKO, global_position, 1.6 if destroyed else 0.8)
		queue_free()
