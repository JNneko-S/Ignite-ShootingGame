extends CharacterBody2D
class_name Enemy
const _FireFx := preload("res://GameScene/Effect/fire_fx.gd")
## MovePattern に沿って動く敵。HPComponent と Hurtbox で被ダメージ・死亡を処理する。
##
## 必要な子ノード: HPComponent / Hurtbox (Hurtbox直下に CollisionShape2D と CoolDown という名前のTimer)
## 部品(任意): HitFlash(被弾で光る) / DeathExplosion(撃破の爆発) / ItemDrop(ドロップ、いくつでも) / ScoreReward(点数)

signal died(enemy : Enemy)
## 時間切れで帰った(倒されたのではない)
signal retreated(enemy : Enemy)

@export var pattern : MovePattern
## true にすると、パターンを左右反転して動く(同じパターンを逆側から出せる)
@export var mirror_x : bool = false
## 移動パターン全体(出現位置と、絶対座標の目標)を、この分だけずらす。
## スポナーが、同じパターンで隊列を組むときに使う
@export var path_offset : Vector2 = Vector2.ZERO
## 隊形の中での、この機体の位置(隊形の中心から)。StageRunner が、SpawnEvent の Formation から入れる。
## path_offset と違い、移動しながら広げたり回したりできる(MoveStep の Spread / Turn)
var formation_offset : Vector2 = Vector2.ZERO
## 隊形(SpawnEvent の Formation)で出てきたか。隊形の真ん中の機体は formation_offset が ZERO なので、別に持つ
var in_formation : bool = false
## true なら、mirror_x のとき、見た目と子ノードの位置も左右反転する(砲口が左右逆になる)
@export var mirror_visuals : bool = true
## 難易度 ANOTHER のときだけ、HP をさらにこの倍にする(ランクによる硬さのあとに掛ける。1 なら変えない)
@export var another_hp_scale : float = 1.0
@export_group("壊れたあと(残骸)")
## 設定すると、倒されても消えずに、Sprite2D の絵をこれに替えて残骸として残る(列車の車両など)。
## 残骸は当たり判定がなくなり、撃たず、"enemy" グループからも外れる。消すのは持ち主(Train など)に任せる
@export var wreck_texture : Texture2D
## 残骸の色(少し暗くするなど)
@export var wreck_modulate : Color = Color(0.85, 0.8, 0.78)
## オンなら、倒されても消えない(残骸として残る。絵は替えない)。WreckExit などの部品が、あとで消す
@export var keep_after_death : bool = false
@export_group("")

## 最後に当たったのが反射弾か(反射弾で倒すと点が増える)
var killed_by_reflect : bool = false
## 0 以上なら、ボスの時間ボーナスで点を決める。StageRunner が出現したときのステージの時間を入れる
var boss_reach_time : float = -1.0
## 出現してからの時間(秒)。ボス戦の時間に使う
var alive_time : float = 0.0
## 近づいて撃って倒したか(倒された瞬間に ScoreSystem が決める)。爆発が豪華になり、点が増える
var close_kill : bool = false
## イグナイトの発動中に倒されたか(倒された瞬間に ScoreSystem が決める)。爆発が大きめになり、点が増える
var ignite_kill : bool = false
## 中ボスか(StageRunner が、ボスのゲージを出すがボスの時間ボーナスのない敵に入れる)。大きいスコアアイテムを落とす
var is_midboss : bool = false
## 倒されずに画面の外へ帰った(時間切れで帰らせた・動きが終わって飛び去った)。中ボスなら、隠しステージの条件に数える
var escaped : bool = false
## 同じ出現イベントで出た何体目か(0 から)。StageRunner が入れる
var unit_index : int = 0
## 移動パターンの位置に足すずれ(SwayFollow が、背景の横揺れに合わせて入れる)。
## 移動パターンで動いている途中でも、このずれは保たれる
var sway_offset : Vector2 = Vector2.ZERO
## 今、位置に足してあるずれ
var _applied_sway : Vector2 = Vector2.ZERO
## 左右反転の軸(x)。NAN なら、そのときカメラに映っている範囲の中央。
## StageRunner が、カメラが横に動くステージで「最初の画面の中央」を入れる(Path Offset にカメラのずれが入るため)
var mirror_center_x : float = NAN

@onready var hp_component : HPComponent = $HPComponent
@onready var hurtbox : Hurtbox = $Hurtbox
@onready var _hit_flash : HitFlash = _find_hit_flash()

var _tween : Tween
var _is_dead : bool = false
## 今の進む向き(CHASE の区間で使う)
var _heading : Vector2 = Vector2.DOWN
var _chase_step : MoveStep
var _chase_elapsed : float = 0.0

signal _chase_finished

## 今の隊形の広がりと回転(ラジアン)
var _form_spread : float = 1.0
var _form_turn : float = 0.0
## なめらかな道(PATH)を飛んでいる途中か。機首を進む向きへ完全に向ける(MotionTilt が見る)
var nose_follows : bool = false

## 今の隊形での、中心からのずれ
func _form_now() -> Vector2:
	return formation_offset.rotated(-_form_turn if mirror_x else _form_turn) * _form_spread

## 0 より大きければ、雑魚は移動パターンが終わっても(画面の下へ抜けても)すぐ消えず、画面のこの枚数ぶん離れてから消える。
## GameManager がステージごとに入れる(2面)
static var linger_screens : float = 0.0
## 移動パターンのあと、まっすぐ去っている途中の速さ(px/秒)。0 なら去っていない
var _leave_speed : float = 0.0
var _leave_target : float = 0.0
var _gone : bool = false

## この敵は、離れてから消えるか(ボス・中ボスは、今までどおり)
func lingers() -> bool:
	return linger_screens > 0.0 and boss_reach_time < 0.0 and not is_midboss

## 画面の外に出た去り際の敵: 「残っている敵」に数えず、撃たなくする(見た目と移動はそのまま)
func mark_gone() -> void:
	if _gone:
		return
	_gone = true
	escaped = true
	for group in get_groups():
		if not str(group).begins_with("_"):
			remove_from_group(group)
	for node in find_children("*", "", true, false):
		if node is EnemyShooter:
			node.enabled = false

## 画面(の linger_screens 枚ぶん外)より遠いか
func is_far_gone() -> bool:
	var view := CameraView.visible_rect(self)
	return not view.grow_individual(view.size.x * linger_screens, view.size.y * linger_screens,
		view.size.x * linger_screens, view.size.y * linger_screens).has_point(global_position)

func _update_leaving(delta : float) -> void:
	_leave_speed = move_toward(_leave_speed, _leave_target, 500.0 * delta)
	global_position += _heading * _leave_speed * delta
	if not _gone and not CameraView.visible_rect(self).grow(80.0).has_point(global_position):
		mark_gone()
	if is_far_gone():
		queue_free()

func _ready() -> void:
	add_to_group("enemy") # 反射弾の追尾先
	hp_component.is_dead.connect(_die)
	hurtbox.recieved_damage.connect(_on_hurtbox_damage)
	# Hurtbox の area_entered がエディタで未接続なら、ここで接続する
	if not hurtbox.area_entered.is_connected(hurtbox._on_area_entered):
		hurtbox.area_entered.connect(hurtbox._on_area_entered)
	if mirror_x and mirror_visuals:
		_mirror_children()
	if pattern:
		_run_pattern()
	SpriteAutoAnim.apply(self) # 連番の画像の敵は、コマを送ってアニメーションさせる

## 子ノードの位置を左右反転して、Sprite2D は反転表示にする
func _mirror_children() -> void:
	for child in get_children():
		if child is Node2D:
			child.position.x = -child.position.x
		if child is Sprite2D:
			child.flip_h = not child.flip_h

func _run_pattern() -> void:
	if pattern.override_start_position:
		_form_spread = pattern.start_spread
		_form_turn = deg_to_rad(pattern.start_turn)
		global_position = _convert_absolute(pattern.start_position) + _applied_sway + _form_now()
	for step in pattern.steps:
		await _run_step(step)
		if _is_dead:
			return
	# ボスなど: 決めたステップから、倒されるまで繰り返す(消えない)
	var from := pattern.loop_from_step
	if from >= 0 and from < pattern.steps.size():
		while not _is_dead and is_inside_tree():
			for i in range(from, pattern.steps.size()):
				await _run_step(pattern.steps[i])
				if _is_dead or not is_inside_tree():
					return
		return
	# 全ステップが終わったら(画面外に出ている想定)消す
	if lingers():
		# すぐには消さず、そのままの向きで去っていく
		var last : MoveStep = pattern.steps.back() if not pattern.steps.is_empty() else null
		_leave_target = 220.0
		if last and last.mode == MoveStep.Mode.CHASE:
			_leave_target = maxf(last.chase_speed, 150.0)
		_leave_speed = 1.0
		return
	escaped = true
	queue_free()

func _run_step(step : MoveStep) -> void:
	if step.mode == MoveStep.Mode.CHASE:
		await _run_chase(step)
		return
	if step.mode == MoveStep.Mode.PATH:
		await _run_path(step)
		return
	var start := global_position - _applied_sway - _form_now() # 移動パターンの上の位置(横揺れと、隊形の中のずれを除く)
	var target : Vector2
	if step.relative:
		target = start + _convert_relative(step.target)
	else:
		target = _convert_absolute(step.target)

	# XとYを同時に、別々のイージングで動かす → カーブになる。横揺れのずれは、毎フレーム足し直す
	_tween = create_tween().set_parallel(true)
	_tween_form(step)
	_tween.tween_method(func(x : float) -> void: global_position.x = x + _applied_sway.x + _form_now().x, start.x, target.x, step.duration)\
		.set_trans(step.x_trans).set_ease(step.x_ease)
	_tween.tween_method(func(y : float) -> void: global_position.y = y + _applied_sway.y + _form_now().y, start.y, target.y, step.duration)\
		.set_trans(step.y_trans).set_ease(step.y_ease)
	await _tween.finished
	if target != start:
		_heading = (target - start).normalized()
	await _wait_after(step)

## 隊形を、この区間の Spread / Turn まで変える(隊形を使っていない敵は、何もしない)
func _tween_form(step : MoveStep) -> void:
	if formation_offset == Vector2.ZERO:
		return
	_tween.tween_property(self, "_form_spread", step.spread, step.duration).set_trans(step.form_trans).set_ease(step.form_ease)
	_tween.tween_property(self, "_form_turn", deg_to_rad(step.turn), step.duration).set_trans(step.form_trans).set_ease(step.form_ease)

## PATH: 点をなめらかに結んだ道を、緩急を付けて飛ぶ
func _run_path(step : MoveStep) -> void:
	var points := PackedVector2Array([global_position - _applied_sway - _form_now()])
	for point in step.path:
		points.append(_convert_absolute(point))
	var curve := MoveStep.smooth_curve(points)
	var length := curve.get_baked_length()
	if points.size() < 2 or length <= 0.0:
		return
	nose_follows = true
	_tween = create_tween().set_parallel(true)
	_tween_form(step)
	_tween.tween_method(func(t : float) -> void: global_position = curve.sample_baked(step.pulsed(t) * length, true) + _applied_sway + _form_now(),
		0.0, 1.0, step.duration).set_trans(step.path_trans).set_ease(step.path_ease)
	await _tween.finished
	nose_follows = false
	_heading = curve.sample_baked(length - 4.0).direction_to(curve.sample_baked(length))
	await _wait_after(step)

## CHASE: 毎フレーム、自機の方へ少しずつ曲がりながら進む(StagePreview と同じ計算)。
## 動かすのは _physics_process。終わったら _chase_finished が出る(自分のシグナルなので、倒されても安全)
func _run_chase(step : MoveStep) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if step.chase_face_player and player:
		_heading = global_position.direction_to(player.global_position)
	_chase_step = step
	_chase_elapsed = 0.0
	await _chase_finished
	await _wait_after(step)

func _physics_process(delta : float) -> void:
	if not _is_dead:
		alive_time += delta
	# 横揺れのずれが変わった分だけ、位置をずらす(移動パターンの途中でも、待っている間でも)
	if sway_offset != _applied_sway:
		global_position += sway_offset - _applied_sway
		_applied_sway = sway_offset
	if _leave_speed > 0.0 and not _is_dead:
		_update_leaving(delta)
		return
	if _chase_step == null or _is_dead:
		return
	var step := _chase_step
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and step.chase_turn_rate > 0.0:
		var max_turn := deg_to_rad(step.chase_turn_rate) * delta
		var wanted := _heading.angle_to(global_position.direction_to(player.global_position))
		_heading = _heading.rotated(clampf(wanted, -max_turn, max_turn))
	global_position += _heading * step.chase_speed * delta
	_chase_elapsed += delta
	if _chase_elapsed >= step.duration - 0.0001:
		_chase_step = null
		_chase_finished.emit()

func _wait_after(step : MoveStep) -> void:
	if step.wait_after > 0.0 and not _is_dead:
		_tween = create_tween()
		_tween.tween_interval(step.wait_after)
		await _tween.finished

func _convert_absolute(pos : Vector2) -> Vector2:
	if mirror_x:
		pos.x = mirror_axis() * 2.0 - pos.x
	return pos + path_offset

## 左右反転の軸(x)。Mirror Center X がなければ、Camera2D に映っている範囲の左右の中央
func mirror_axis() -> float:
	if not is_nan(mirror_center_x):
		return mirror_center_x
	return CameraView.visible_rect(self).get_center().x

func _convert_relative(offset : Vector2) -> Vector2:
	if mirror_x:
		offset.x = -offset.x
	return offset

func _on_hurtbox_damage(damage : float, _knockback_dir : Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	killed_by_reflect = is_instance_valid(hurtbox.current_area) and hurtbox.current_area is EnemyBullet # 反射弾は EnemyBullet のまま当たる
	hp_component.apply_damage(ceili(damage))
	if not _is_dead and _hit_flash:
		_hit_flash.flash()

## 倒された: 点数(ScoreSystem)・ドロップ(ItemDrop)・爆発(DeathExplosion)は、子の部品が受け持つ
func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	if _tween:
		_tween.kill()
	_chase_step = null
	if _hit_flash:
		_hit_flash.stop()
	var score_system := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score_system:
		close_kill = score_system.is_close_kill(self)
		ignite_kill = score_system.is_ignite_kill()
	died.emit(self)
	if is_midboss and boss_reach_time < 0.0:
		_take_down_nearby_zako()
	HazardRank.on_enemy_killed(self) # ANOTHER: 撃破数・中ボスで、ランクが上がる
	get_tree().call_group("score_system", "on_enemy_killed", self)
	# イグナイト中に雑魚・小ボスを倒した: その敵が撃った弾が、スコアアイテムになる(ボス・中ボスは撃破の演出で弾が消える)
	if ignite_kill and boss_reach_time < 0.0 and not is_midboss:
		var manager := get_tree().current_scene as GameManager
		if manager:
			manager.cancel_bullets_of(self)
	# イグナイトで倒した(発動中・返した弾): 回復アイテムを落とす
	if ignite_kill or killed_by_reflect:
		var rewarder := get_tree().current_scene as GameManager
		if rewarder:
			var train := get_parent() as Train
			if train:
				train.hold_ignite_reward(self) # 雑魚列車: 全車両を壊したときに、まとめて落とす
			else:
				rewarder.drop_ignite_reward(self)
	ItemDrop.drop_all(self, global_position)
	var death := DeathExplosion.of(self)
	var stay := wreck_texture != null or keep_after_death
	var burning := ignite_kill or killed_by_reflect # イグナイトで倒された: 炎上しながら爆発する
	if stay:
		_become_wreck() # 爆発の前に当たり判定を消す(爆発のあいだも撃たれ続けないように)
	if burning and not stay:
		_become_wreck() # 燃えているあいだは、当たらず撃たない
		await _FireFx.burn_body(self, 0.4, _FireFx.body_radius(self))
		if not is_inside_tree():
			return
	elif burning:
		_FireFx.burn_body(self, 2.0, _FireFx.body_radius(self)) # ボスなど: 大爆発のあいだ、全身から炎を噴く
	if death:
		await death.play()
	if stay:
		return
	queue_free()

## 中ボスが倒されたとき、周りにいる雑魚も道連れに倒れる(それぞれ、ふつうに倒したときと同じにスコアアイテムを落とす)。
## 中心から遠いものほど、少し遅れて倒れる(連鎖して見える)。ボス・中ボスと、時間切れで帰る敵は対象外
const MIDBOSS_CHAIN_RADIUS : float = 260.0
func _take_down_nearby_zako() -> void:
	for node in get_tree().get_nodes_in_group("enemy"):
		var other := node as Enemy
		if other == null or other == self or other._is_dead or other.is_midboss or other.boss_reach_time >= 0.0:
			continue
		if other.has_meta(&"retreating") or other.has_meta(&"self_destruct"):
			continue
		var distance := global_position.distance_to(other.global_position)
		if distance > MIDBOSS_CHAIN_RADIUS:
			continue
		get_tree().create_timer(distance / 1500.0, false).timeout.connect(func() -> void:
			if is_instance_valid(other) and not other._is_dead and other.hp_component:
				other.hp_component.apply_damage(maxi(other.hp_component.hp, 1)))

## 残骸になる: 絵を替え、当たり判定と砲口を止め、敵や待機の印から外れる
func _become_wreck() -> void:
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if sprite and wreck_texture:
		for child in sprite.get_children():
			if child is TextureCycle:
				child.queue_free() # コマ送りを止める(残骸の絵が、上書きされないように)
		sprite.texture = wreck_texture
		sprite.modulate = wreck_modulate
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	for node in find_children("*", "", true, false):
		if node is EnemyShooter:
			node.stop()
	for group in get_groups():
		if group == &"enemy" or String(group).begins_with("stage_"):
			remove_from_group(group)
	add_to_group("wreck")

## 時間切れで帰る: 倒されたことにはしない(点・ドロップ・爆発なし)。撃つのをやめて、画面の上へ飛び去って消える
func retreat() -> void:
	if _is_dead or has_meta(&"retreating"):
		return
	set_meta(&"retreating", true)
	escaped = true
	retreated.emit(self)
	for node in find_children("*", "", true, false):
		if node is EnemyShooter:
			node.suppressed = true
			node.stop()
		elif node is BeamShooter:
			node.set_silenced(true)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	for group in get_groups():
		if group == &"enemy" or String(group).begins_with("stage_"):
			remove_from_group(group)
	for child in get_children():
		if child is Node and not child is CanvasItem and not child is AudioStreamPlayer and not child is AudioStreamPlayer2D:
			child.process_mode = Node.PROCESS_MODE_DISABLED # 動きや攻撃の部品を止める
	if _tween:
		_tween.kill()
	if is_in_group("black_swans"):
		_retreat_swan()
		return
	var away := create_tween().set_parallel(true)
	away.tween_property(self, "global_position:y", global_position.y - 900.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	away.tween_property(self, "modulate:a", 0.0, 1.8).set_delay(0.6)
	away.chain().tween_callback(queue_free)

## ブラックスワンズの退場: 2機なら左右に分かれる。3機なら、左右の機は左右へ、真ん中の機は上へ。そのあと画面の外でフェードアウト
func _retreat_swan() -> void:
	var mates : Array[Node2D] = []
	for node in get_tree().get_nodes_in_group("black_swans"):
		if node is Enemy and not node._is_dead:
			mates.append(node)
	mates.sort_custom(func(a : Node2D, b : Node2D) -> bool: return a.global_position.x < b.global_position.x)
	var index := mates.find(self)
	var dir := Vector2.UP
	if mates.size() == 2:
		dir = Vector2.LEFT if index == 0 else Vector2.RIGHT
	elif mates.size() >= 3 and index != mates.size() / 2:
		dir = Vector2.LEFT if index < mates.size() / 2 else Vector2.RIGHT
	var area := CameraView.visible_rect(self)
	var target := global_position + dir * (maxf(area.size.x, area.size.y) + 160.0)
	var away := create_tween()
	away.tween_property(self, "global_position", target, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	away.tween_property(self, "modulate:a", 0.0, 0.5) # 画面の外で消える
	away.tween_callback(queue_free)

## 残骸になっているか
func is_wreck() -> bool:
	return _is_dead and (wreck_texture != null or keep_after_death)

func _find_hit_flash() -> HitFlash:
	for child in get_children():
		if child is HitFlash:
			return child
	return null
