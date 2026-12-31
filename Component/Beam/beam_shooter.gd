extends Node2D
class_name BeamShooter
## 回るビーム。敵(ボスなど)の子に置く。予告の細い線 → 太いビームになって、回りながら薙ぎ払う → 消える、をくり返す。
##   ・ビームは敵弾と同じ当たり判定(Hitbox、敵の弾のレイヤー)。自機が触れると被弾する。グレイズもできる
##   ・Clockwise がオンなら時計回り(画面で右回り)、オフなら反時計回り
##   ・ボスの段階(BossPhaseController)が Active From Phase 以上のときだけ撃つ
##   ・持ち主の部位(EnemyPart)が壊れたら、もう撃たない
##   ・列車(TrainBossMover)が撃つのを止めているあいだは撃たない(Fire While Moving がオフで、動いているとき)
## 見た目は _draw で描く(芯の白と、外側の色の光)。

## 撃ち始める向き(度。0 で右、90 で下)
@export var start_angle_deg : float = 90.0
## 1回で回る角度(度)
@export var sweep_deg : float = 180.0
## 0 より大きければ、この秒数で Sweep Deg を回りきり、残りの撃つ時間は、その向きで止まる(0 なら、撃つ時間いっぱいで回る)
@export var sweep_time : float = 0.0
## Random Max Deg が Random Min Deg より大きければ、撃つたびに、この範囲のランダムな向きに撃つ(自機は狙わない。乱数は Random Seed で決まり、リプレイでも同じ)
@export var random_min_deg : float = 0.0
@export var random_max_deg : float = 0.0
@export var random_seed : int = 1
## オンなら時計回り
@export var clockwise : bool = true
## 0 でなければ、撃つ向きに対して横へ、この px だけずらして撃つ(2本並べて十字にする、など)
@export var side_offset : float = 0.0
## オンなら、撃つたびに回る向きを逆にする
@export var alternate_direction : bool = false
## 長さ(px)と太さ(px)
@export var length : float = 900.0
@export var width : float = 22.0
## 予告の時間・撃つ時間・休む時間(秒)
@export var warn_time : float = 1.0
@export var fire_time : float = 3.0
@export var rest_time : float = 2.5
## 最初に撃つまでの時間(秒)
@export var start_delay : float = 2.0
## ボスのこの段階(0 から)以上のときだけ撃つ。-1 なら段階に関係なく撃つ
@export var active_from_phase : int = -1
## 0 より大きければ、撃っているあいだ、光線のそば(自機のグレイズの円が光線に重なる所)にいると、
## この間隔(秒)でくり返しグレイズになる(光線に沿ってかすり続けて、イグナイトをためる)。0 なら、1回だけ
@export var graze_interval : float = 0.0
## 光の色
@export var color : Color = Color(1.0, 0.35, 0.2)
## オフにすると、撃たない(ステートなどから start_beam() を呼ぶとき)
@export var autostart : bool = true
## このビームを撃つ部位(砲台)。ビームはこの砲台の位置から出て、壊れたら撃たない(空なら、親をたどって EnemyPart を探す)
@export var part : EnemyPart
## オンなら、撃ち始める向きを自機の方にする(Start Angle Deg は、自機の方からのずれ)。太くすれば極太の光線になる
@export var aim_at_player : bool = false
## 0 より大きければ、撃っているあいだ、ビームが自機の方へこの速さ(度/秒)で向きを変え続ける(Sweep Deg の薙ぎ払いの代わり)。
## 横の画面へ逃げても、ビームが追ってくる。遅いので、動き続ければ避けられる
@export var track_deg_per_sec : float = 0.0
## 追うときの慣性。Track Stiffness が大きいほど強く自機の方へ引かれ、Track Damping が小さいほど、自機を通り過ぎてからゆっくり戻ってくる(行き過ぎる)
@export var track_stiffness : float = 0.9
@export var track_damping : float = 0.5
## オンなら、二周目(RunConfig.loop が 2 以上)のときだけ撃つ
@export var loop2_only : bool = false
## 0 以上なら、ボスのこの段階より後では撃たない(Active From Phase〜この段階のあいだだけ撃つ)
@export var active_until_phase : int = -1
## 空でなければ、くり返しては撃たず、持ち主のボスの砲口が、この名前の弾幕(ファイル名。.tres は省く)を撃ち始めたときだけ、1回撃つ
## (光線を、決まった弾幕と組にする。ほかの弾幕と重ならない)
@export var sync_pattern : String = ""

enum BeamState { IDLE, WARN, FIRE }
var state : BeamState = BeamState.IDLE

var _hitbox : Hitbox
var _shape : CollisionShape2D
var _angle : float = 0.0
var _time : float = 0.0
var _serial : int = 0
var _ang_vel : float = 0.0 # 追っているときの、ビームの回る速さ(ラジアン/秒)
var _rng := RandomNumberGenerator.new()
var _muzzle : Node2D # 砲台の砲口(Muzzle)。あれば、ビームは砲口の先から出る

func _ready() -> void:
	_rng.seed = random_seed
	# 敵のレーザーは、列車や敵の絵より手前に描く(弾と同じ高さ)。外から Z を決めてあるときは、それに従う
	if z_index == 0 and z_as_relative:
		z_as_relative = false
		z_index = 36
	_make_body()
	if sync_pattern != "":
		autostart = false
		_connect_sync.call_deferred()
	_build_hitbox()
	_set_hit(false)
	if autostart:
		_loop()

func _build_hitbox() -> void:
	_hitbox = Hitbox.new()
	_hitbox.collision_layer = 32 # 敵の弾と同じ
	_hitbox.collision_mask = 0
	_hitbox.damage = 1
	_hitbox.damage_source_type = Hitbox.DamageSourceType.Enemy
	_shape = CollisionShape2D.new()
	_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(length, width * 0.6) # 見た目より少し細く
	_shape.shape = rect
	_shape.position = Vector2(length * 0.5, 0.0)
	_hitbox.add_child(_shape)
	add_child(_hitbox)

func _set_hit(on : bool) -> void:
	if _shape:
		_shape.set_deferred("disabled", not on)

## くり返し撃つ
func _loop() -> void:
	_serial += 1
	var serial := _serial
	await _wait(start_delay)
	while serial == _serial and is_inside_tree():
		if _can_fire():
			await _fire_once(serial)
		else:
			await _wait(0.5)
			continue
		await _wait(rest_time * (DifficultyTuning.beam_rest_scale() if track_deg_per_sec > 0.0 else 1.0))

## 持ち主のボスの砲口が、組の弾幕を撃ち始めたら、1回撃つ
func _connect_sync() -> void:
	var enemy := _owner_enemy()
	if enemy == null:
		return
	for node in enemy.find_children("*", "", true, false):
		if node is EnemyShooter:
			node.pattern_started.connect(_on_pattern_started)

func _on_pattern_started(pattern : ShotPattern) -> void:
	if pattern == null or pattern.resource_path.get_file().get_basename() != sync_pattern:
		return
	# 援護のあとで撃つのに戻るときは、弾幕を撃ち始めてから、光線の「黙る」が解ける。1フレーム待ってから決める
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if _can_fire():
		start_beam()

## 1回だけ撃つ(ステートなどから呼ぶ)
func start_beam() -> void:
	_serial += 1
	await _fire_once(_serial)

## ボスが雑魚を呼んでいるあいだなど、外から黙らせる(true)・撃つのに戻す(false。Autostart なら、くり返しを始め直す)
func set_silenced(on : bool) -> void:
	if on == _silenced:
		return
	_silenced = on
	if on:
		stop_beam()
	elif autostart and is_inside_tree():
		_loop()

var _silenced : bool = false

## 消えるときに細くなっていく時間(秒)
const VANISH_TIME : float = 0.25

## 撃っていたビームの見た目だけを残して、細くしながら消す(当たり判定はない)。撃った敵ごと消えても残る
func _leave_vanishing() -> void:
	if state != BeamState.FIRE or _body == null or not _body.visible:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var ghost := Polygon2D.new()
	ghost.polygon = _body.polygon
	ghost.uv = _body.uv
	ghost.texture = _body.texture
	ghost.material = _body_mat.duplicate()
	ghost.z_as_relative = false
	ghost.z_index = z_index
	var at := _body.global_transform
	ghost.ready.connect(func() -> void:
		ghost.global_transform = at
		var tween := ghost.create_tween()
		tween.tween_property(ghost, "scale:y", 0.0, VANISH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(ghost.queue_free))
	scene.add_child.call_deferred(ghost)

func _exit_tree() -> void:
	var enemy := _owner_enemy()
	if (enemy and enemy.is_queued_for_deletion()) or is_queued_for_deletion():
		_leave_vanishing() # 撃った敵が倒された

## 撃つのをやめる
func stop_beam() -> void:
	_leave_vanishing()
	_aim_turret(false)
	_serial += 1
	state = BeamState.IDLE
	if _body:
		_body.visible = false
	_set_hit(false)
	queue_redraw()

func _fire_once(serial : int) -> void:
	_angle = deg_to_rad(start_angle_deg)
	_ang_vel = 0.0
	if random_max_deg > random_min_deg:
		_angle = deg_to_rad(_rng.randf_range(random_min_deg, random_max_deg))
	if aim_at_player:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player:
			_angle = (player.global_position - global_position).angle() + deg_to_rad(start_angle_deg)
	rotation = 0.0
	state = BeamState.WARN
	if side_offset != 0.0 and part == null:
		position = Vector2.from_angle(_angle).orthogonal() * side_offset
	_time = 0.0
	LaserTip.notify(self) # 初めてのレーザー: 跳ね返せないが、相殺はできることを小さく知らせる
	await _wait(warn_time)
	if serial != _serial:
		return
	state = BeamState.FIRE
	_time = 0.0
	_set_hit(true)
	await _wait(fire_time * (DifficultyTuning.beam_fire_scale() if track_deg_per_sec > 0.0 else 1.0))
	if serial != _serial:
		return
	_leave_vanishing()
	state = BeamState.IDLE
	_set_hit(false)
	queue_redraw()
	if alternate_direction:
		clockwise = not clockwise

func _can_fire() -> bool:
	if loop2_only and RunConfig.loop < 2:
		return false
	if _silenced or _part_destroyed():
		return false
	var enemy := _owner_enemy()
	if enemy and enemy.hp_component.hp <= 0:
		return false
	if TrainBossMover.holds_fire(enemy) or EnemyShooter.is_holding_fire():
		return false # 列車が撃つのを止めているとき・敵がみんな撃つのを止めているとき(演出のあいだ)は撃たない
	if not _in_view_height():
		return false # 画面の上下の外からは撃たない(左右の外からは撃つ)
	if TrainBossMover.is_behind_player(enemy, global_position):
		return false # 列車が動いていて、自機より後ろ(下)にあるときは、撃ち始めない
	if active_from_phase < 0 or enemy == null:
		return true
	for child in enemy.get_children():
		if child is BossPhaseController:
			var phase : int = child.current_phase()
			return phase >= active_from_phase and (active_until_phase < 0 or phase <= active_until_phase)
	return true

func _process(delta : float) -> void:
	# 撃つ位置は、砲台(Part)の位置に合わせる(列車が動いても、砲台から出る)
	if part and is_instance_valid(part):
		if _muzzle == null or not is_instance_valid(_muzzle):
			_muzzle = part.find_child("Muzzle", true, false) as Node2D
		global_position = _muzzle.global_position if _muzzle else part.global_position
	if state == BeamState.IDLE:
		if _body and _body.visible:
			_body.visible = false
		_aim_turret(false)
		return
	_time += delta
	if _part_destroyed() or (_owner_enemy() and _owner_enemy().hp_component.hp <= 0) or TrainBossMover.holds_fire(_owner_enemy()) or EnemyShooter.is_holding_fire() or not _in_view_height():
		stop_beam() # 予告の途中でも、撃っている途中でも止める
		if autostart:
			_loop()
		return
	if state == BeamState.FIRE:
		if track_deg_per_sec > 0.0:
			var player := get_tree().get_first_node_in_group("player") as Node2D
			if player:
				var diff := angle_difference(_angle, (player.global_position - global_position).angle())
				_ang_vel += (track_stiffness * diff - track_damping * _ang_vel) * delta
				var cap := deg_to_rad(track_deg_per_sec * DifficultyTuning.beam_track_scale())
				_ang_vel = clampf(_ang_vel, -cap, cap)
				_angle += _ang_vel * delta
		else:
			var duration := sweep_time if sweep_time > 0.0 else fire_time
			var speed := deg_to_rad(sweep_deg) / maxf(duration, 0.01)
			var step := clampf(duration - (_time - delta), 0.0, delta) # 回りきったあとは止まる
			_angle += speed * step * (1.0 if clockwise else -1.0) # 画面は y が下なので、角度が増えると時計回り
	if side_offset != 0.0 and part == null:
		position = Vector2.from_angle(_angle).orthogonal() * side_offset
	_hitbox.global_rotation = _angle
	_update_graze(delta)
	_aim_turret(true)
	_update_cut()
	_update_body()
	queue_redraw()

func _draw() -> void:
	if state == BeamState.IDLE:
		return
	var dir := Vector2.from_angle(_angle - global_rotation)
	var end := dir * (minf(cut_length, length) if state == BeamState.FIRE else length)
	if state == BeamState.WARN:
		# 予告: 実際のビーム幅を示す薄い危険帯＋外側か中央へ収束するロックオン線＋画面外砲台の端マーカー
		var progress := clampf(_time / maxf(warn_time, 0.01), 0.0, 1.0)
		var blink := 0.38 + 0.38 * absf(sin(_time * (18.0 + 10.0 * progress)))
		var perp := Vector2(-dir.y, dir.x)
		var band_half := width * 0.52
		var band_poly := PackedVector2Array([
			perp * band_half,
			end + perp * band_half,
			end - perp * band_half,
			-perp * band_half,
		])
		draw_colored_polygon(band_poly, Color(color.r, color.g, color.b, 0.09 + 0.13 * progress))
		# 発射直前にビーム幅へ締まる2本のエッジライン
		var rail_half := lerpf(width * 0.92, width * 0.48, progress)
		var rail_col := color.lerp(Color.WHITE, progress * 0.45)
		rail_col.a = 0.32 + 0.48 * progress
		draw_line(perp * rail_half, end + perp * rail_half, rail_col, 1.5)
		draw_line(-perp * rail_half, end - perp * rail_half, rail_col, 1.5)
		# 中央の芯ライン(発射直前は白く光る)
		var core_col := color.lerp(Color.WHITE, clampf((progress - 0.55) / 0.45, 0.0, 0.85))
		core_col.a = blink
		draw_line(Vector2.ZERO, end, core_col, 2.2)
		# 砲台が画面の左右外にあるとき(2面横スクロール列車など)、画面端に警告シェブロンを出す
		_draw_offscreen_edge_marker(dir, progress, blink)
		return
	# ビームの本体は、シェーダーの板(_body)が描く。ここでは、撃つところの光の玉だけ
	var wobble := 1.0 + 0.12 * sin(_time * 40.0)
	var grow := clampf(_time / 0.12, 0.0, 1.0)
	var w := width * wobble * grow
	draw_circle(Vector2.ZERO, w * 0.9, Color(1.0, 0.9, 0.8, 0.9))
	if cut_length < length - 0.5:
		# 自機のレーザー・バリアとぶつかって、止められているところ: 光がはじける
		var flick := 0.8 + 0.4 * sin(_time * 60.0)
		draw_circle(end, w * 1.4 * flick, Color(color, 0.45))
		draw_circle(end, w * 0.8 * flick, Color(1.0, 0.95, 0.85, 0.9))

## 砲台がカメラの左右外にあるとき、画面端のビーム進入位置に警告マーカーを描く(2面列車レーザー等の事故防止)
func _draw_offscreen_edge_marker(dir_local : Vector2, progress : float, blink : float) -> void:
	var view := CameraView.visible_rect(self)
	if view.size.x <= 0.0:
		return
	var origin := global_position
	var edge_x : float
	if origin.x < view.position.x:
		edge_x = view.position.x + 14.0
	elif origin.x > view.end.x:
		edge_x = view.end.x - 14.0
	else:
		return
	var world_dir := Vector2.from_angle(_angle)
	if absf(world_dir.x) < 0.05:
		return
	var t := (edge_x - origin.x) / world_dir.x
	if t <= 0.0 or t > length:
		return
	var hit_world := origin + world_dir * t
	if hit_world.y < view.position.y + 8.0 or hit_world.y > view.end.y - 8.0:
		return
	var p := to_local(hit_world)
	var fwd := dir_local.normalized()
	var perp := Vector2(-fwd.y, fwd.x)
	var s := 10.0 + 3.0 * progress
	var tri := PackedVector2Array([
		p + fwd * (s * 0.9),
		p - fwd * (s * 0.65) + perp * (s * 0.72),
		p - fwd * (s * 0.65) - perp * (s * 0.72),
	])
	var fill := Color(1.0, 0.22, 0.16, 0.45 + 0.50 * blink)
	draw_colored_polygon(tri, fill)
	var outline := Color(1.0, 0.95, 0.7, 0.65 + 0.35 * blink)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), outline, 2.0)

## 砲台の砲身を、ビームの向きへ回す(撃っていないときは離す)
func _aim_turret(on : bool) -> void:
	if part == null or not is_instance_valid(part):
		return
	var turret := part.find_child("Turret", true, false) as Turret
	if turret == null:
		return
	if on:
		turret.follow_beam(_angle)
	else:
		turret.release_beam()

var _graze_wait : float = 0.0

## かすり続け(Graze Interval): 自機がそばにいれば、もう一度グレイズにする
func _update_graze(delta : float) -> void:
	if graze_interval <= 0.0 or state != BeamState.FIRE:
		_graze_wait = 0.0
		return
	_graze_wait -= delta
	if _graze_wait > 0.0:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.graze_area == null or not player.graze_area.overlaps_area(_hitbox):
		return
	_graze_wait = graze_interval
	_hitbox.remove_meta(GrazeDetector.GRAZED_META)
	player.graze_area._on_area_entered(_hitbox)

## 撃つ位置の高さが、画面の中か(画面の上下の外にいるときは撃たない)
func _in_view_height() -> bool:
	var view := CameraView.visible_rect(self)
	return global_position.y >= view.position.y and global_position.y <= view.end.y

func _part_destroyed() -> bool:
	if part:
		return part.is_destroyed()
	var node := get_parent()
	while node and not node is Enemy:
		if node is EnemyPart:
			return node.is_destroyed()
		node = node.get_parent()
	return false

func _owner_enemy() -> Enemy:
	var node := get_parent()
	while node:
		if node is Enemy:
			return node
		node = node.get_parent()
	return null

func _wait(seconds : float) -> void:
	if seconds <= 0.0:
		return
	await get_tree().create_timer(seconds, false).timeout

# ---------------------------------------------------------------- 自機のレーザー・バリアとの相殺

## 自機のレーザーやバリア("beam_blocker" グループ。block_distance(始点, 向き, 長さ) で、当たるまでの距離を返す)に
## ぶつかったところまでの長さ。当たり判定も、そこまでにする
var cut_length : float = INF
var _clash_wait : float = 0.0

func _update_cut() -> void:
	var cut := length
	if state == BeamState.FIRE:
		var origin := global_position
		var dir := Vector2.from_angle(_angle)
		for node in get_tree().get_nodes_in_group("beam_blocker"):
			if is_instance_valid(node) and node.has_method("block_distance"):
				cut = minf(cut, float(node.block_distance(origin, dir, length)))
	cut_length = cut
	if _shape and _shape.shape is RectangleShape2D:
		var rect := _shape.shape as RectangleShape2D
		# 当たり判定の太さは、見た目の光が太くなるのに合わせる(予告の細い線のあいだは、判定なし)
		var grow := clampf(_time / 0.12, 0.0, 1.0) if state == BeamState.FIRE else 0.0
		rect.size.y = maxf(width * 1.2 * grow, 1.0)
		rect.size.x = maxf(cut, 1.0)
		_shape.position = Vector2(cut * 0.5, 0.0)
	if cut < length - 0.5:
		_clash_wait -= get_process_delta_time()
		if _clash_wait <= 0.0:
			_clash_wait = 0.06
			var at := global_position + Vector2.from_angle(_angle) * cut
			SparkBurst.spawn(get_tree().current_scene, at, 4, color.lerp(Color.WHITE, 0.4))

# ---------------------------------------------------------------- 見た目(シェーダー)

const _BEAM_SHADER := preload("res://Component/Beam/enemy_beam.gdshader")
var _body : Polygon2D
var _body_mat : ShaderMaterial

## ビームの本体を描く板(シェーダー)
func _make_body() -> void:
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = _BEAM_SHADER
	_body = Polygon2D.new()
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_body.texture = ImageTexture.create_from_image(img)
	_body.material = _body_mat
	_body.show_behind_parent = true # 撃つところの光の玉は、ビームの上に描く
	_body.visible = false
	add_child(_body)

## 撃っているあいだ、ビームの向き・長さ(止められていれば、そこまで)・太さに合わせる
func _update_body() -> void:
	if _body == null:
		return
	if state != BeamState.FIRE:
		_body.visible = false
		return
	_body.visible = true
	var wobble := 1.0 + 0.12 * sin(_time * 40.0)
	var grow := clampf(_time / 0.12, 0.0, 1.0)
	var half := width * wobble * grow * 1.1
	var len := maxf(minf(cut_length, length), 1.0)
	_body.polygon = PackedVector2Array([Vector2(0, -half), Vector2(len, -half), Vector2(len, half), Vector2(0, half)])
	_body.uv = PackedVector2Array([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)])
	_body.rotation = _angle - global_rotation
	_body_mat.set_shader_parameter("color", color)
	_body_mat.set_shader_parameter("length_px", len)
