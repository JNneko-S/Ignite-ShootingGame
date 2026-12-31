extends Player
class_name BastionPlayer
## 守り型の自機「BASTION」。シーン(GameScene/Player/bastion.tscn)で使う。Player の仕組みはそのまま使い、次のところだけ変える。
##
##   ショット : ショットガン。大きく広がり、すぐ消える(近づかないと倒しにくい)。イグナイト中は威力が上がり、弾も大きく明るくなる。
##              ゲージの Lv で強くなる: Lv3 で3連発、Lv4 で間隔が短く、Lv5 で5連発
##   子機     : 自機を中心に回り、外向きに 2way で撃つ
##   Shift    : 低速移動。子機がミサイルを撃つ。左に入力すると右上へ、右に入力すると左上へ(入力なしは左上・右上へ交互に)。
##              ミサイルは少し進んでから止まりかけ、そこから勢いよく加速して、発射した向きのまま飛ぶ(追いかけない)。ロックショットはない
##   被弾     : 無敵は短い(1.5秒)。被弾したとき、周りの弾が消える
##   ゲージ   : Lvによる威力・移動の速さの補正はない(ショットガンの連発は Lv で増える)。
##              補給アイテムは、被弾したときの進み具合を全部取り戻せ、Lv0〜1でも出る
##   イグナイト: 弾を焼いても延びない。跳ね返した弾の威力は Reflect Damage Scale 倍。
##              火力の目安は PHOENIX の約1.4倍(単押しも同じ)。MAXイグナイト Lv5 は、子機込みで 3100 を超えないようにする(tools/dps_table.md)。
##              長押し(全レベル消費)で発動すると、イグナイト中は、消費したレベルのショットガンを撃てる(Lv3 で発動なら Lv3 の撃ち方)
## 機体ごとの決まり(補正・効果時間)は、シーンの「機体ごとの決まり」の値で決める。

@export_group("BASTION: ショットガン")
## 1回に撃つ弾の数と、広がり(度。±この半分)
@export var pellet_count : int = 7
@export var pellet_spread : float = 60.0
## 弾の速さ(px/秒)と、消えるまでの時間(秒)。700 × 0.4 で約280px 届く
@export var pellet_speed : float = 700.0
@export var pellet_life : float = 0.4
## 1発の威力(Pellet Dps が空のときだけ使う)
@export var pellet_damage : float = 8.0
## ゲージの Lv(Lv0〜Lv5 の順)ごとの、1回に続けて撃つ回数(連発)と、撃つ間隔(秒)。
## Lv3 で3連発、Lv4 で間隔が短くなり、Lv5 で5連発
@export var pellet_bursts : Array[int] = [1, 1, 1, 3, 3, 5]
@export var pellet_intervals : Array[float] = [0.2, 0.2, 0.2, 0.2, 0.16, 0.16]
## 連発の1発ごとの間隔(秒)
@export var pellet_burst_gap : float = 0.04
## ゲージの Lv(Lv0〜Lv5 の順)ごとの、ショットガンが全部当たったときの毎秒の火力。
## 1発の威力は、これを「毎秒の弾の数」で割って決める(連発や間隔を変えても、火力はこの値のまま)。
## 空なら、どの Lv でも Pellet Damage を使う。
## 目安: PHOENIX の本体のショット(Lv0 390 〜 Lv5 570)より 500 高く
@export var pellet_dps : Array[float] = [890.0, 920.0, 980.0, 1010.0, 1040.0, 1070.0]
## 弾の大きさと濃さ(自機の弾が多いので、敵の弾が見えなくならないように、薄く小さくする)
@export var pellet_scale : float = 0.75
@export var pellet_alpha : float = 0.7

@export_group("BASTION: 子機")
## 子機は、ふだんは自機を中心に回り、外向きに 2way で撃つ。円の半径(px)と、回る速さ(度/秒)
@export var orbit_radius : float = 36.0
@export var orbit_speed : float = 150.0
## 2way の開き(度)
@export var option_way_spread : float = 14.0
## (今は使っていない)前の、左右に開く撃ち方のときの向き。選択画面のプレビューが読む
@export var option_angles : Array[float] = [-45.0, 45.0, -70.0, 70.0]
## 子機の撃つ間隔(秒)と、1回の威力(2way の2発に分ける)
@export var option_interval : float = 0.1
## 子機が回りながら外向きに撃つ弾の、1発の威力の倍率(Option Damage に掛ける。2way なので 0.5 で1発分)
@export var option_shot_power : float = 0.5
## MAXイグナイト中、子機が自機の前に並んで撃つ弾の、1発の威力の倍率(Option Damage に掛ける)
@export var max_option_shot_power : float = 0.5
@export var option_damage : float = 8.0

@export_group("BASTION: 低速移動のミサイル")
## 斜めの角度(度。真上から左右へ)。左に入力すると右上へ、右に入力すると左上へ撃つ
@export var missile_angle : float = 40.0
## 撃つ間隔(秒)。威力は、子機の弾の毎秒の火力(Option Damage ÷ Option Interval)に Missile Power を掛けて、1発に分ける
@export var missile_interval : float = 0.24
@export var missile_power : float = 1.15
## 撃ち出す速さ(Shot Speed に対する割合)。そこから Missile Coast Time 秒かけて Missile Coast Speed(px/秒)まで落ちて、
## そのあと Missile Accel(px/秒²)で勢いよく加速する
@export var missile_start_speed : float = 0.35
@export var missile_coast_time : float = 0.14
@export var missile_coast_speed : float = 40.0
@export var missile_accel : float = 3600.0
## ミサイルの見た目: 絵(横2コマ)・大きさ・色(絵にそのまま掛ける。白なら絵の色のまま)
@export var missile_texture : Texture2D = preload("res://Assets/Full Shmup Asset Pack/Bullet Pack/Player Bullets/New_P1Bullet_Cian_lvl2_strip2.png")
@export var missile_scale : Vector2 = Vector2(1.0, 1.0)
@export var missile_color : Color = Color(1.0, 1.0, 1.0, 0.95)

## ミサイルの発射音と、その音量(dB)。ショットガンの音とは別に鳴らす(打ち消し合わない)
@export var missile_sound : AudioStream = preload("res://Assets/Sounds/Shot/AS_1540495_高速移動～通過音・SF・アクション_2.mp3")
@export var missile_sound_volume_db : float = -8.0

@export_group("BASTION: イグナイト中")
## イグナイト中の、ショットガンが全部当たったときの毎秒の火力(Lv0〜Lv5 の順。Pellet Dps の代わりに使う)
@export var ignite_pellet_dps : Array[float] = [655.0, 850.0, 1045.0, 1240.0, 1830.0, 2420.0]
## イグナイト中の子機の威力の倍率(子機4機で、毎秒の火力の合計が約680になる。最大Lvのイグナイトで、散弾と合わせて約3100)
@export var ignite_option_scale : float = 2.46
## イグナイト中の弾の大きさの倍率
@export var ignite_pellet_size : float = 1.4
## イグナイトで跳ね返した弾(反射弾)の威力の倍率(PHOENIX の反射弾に対して)
@export var reflect_damage_scale : float = 2.0

@export_group("BASTION: MAXイグナイト")
## MAXイグナイト中の、ショットガンの届く距離の倍率(威力は変わらない)
@export var max_ignite_range_scale : float = 1.5

@export_group("BASTION: イグナイトのあと")
## イグナイトが終わったあとの無敵が切れてから、その無敵と同じ秒数のあいだ、グレイズで入るゲージがこの倍になる。
## 無敵中はグレイズしないので、危ないところでグレイズしたときだけ得をする。そのあいだ、機体が水色に脈打つ
@export var after_ignite_graze_scale : float = 2.0
@export var after_ignite_tint : Color = Color(0.6, 0.95, 1.4)

@export_group("BASTION: 被弾")
## 被弾したときに、自機のこの半径(px)の中の敵弾を消す
@export var hit_clear_radius : float = 40.0

## 最後に動いた向き(Shift 中の子機の向き)。最初は真上
var _aim_dir : Vector2 = Vector2.UP
## イグナイトが終わった物理フレーム(その直後の無敵だけを数える)と、その無敵の秒数
var _ignite_end_frame : int = -1
var _after_ignite_time : float = 0.0
## グレイズで入るゲージが多い残り時間(秒)
var _boost_left : float = 0.0
var _pellet_wait : float = 0.0
## ミサイルを撃つ側(子機ごとに、左右を交互に)
var _missile_flip : bool = false
const _MissileTail := preload("res://GameScene/Player/bastion_missile_tail.gd")
var _missile_sound_player : AudioStreamPlayer

func _ready() -> void:
	super._ready()
	lock_shot_enabled = false # ロックショットはない(Shift は子機の向きを変える)
	ignite_toggled.connect(func(on : bool) -> void:
		if not on:
			_ignite_end_frame = Engine.get_physics_frames())
	invincibility.ended.connect(_on_invincibility_ended)
	if missile_sound:
		_missile_sound_player = AudioStreamPlayer.new()
		_missile_sound_player.name = "MissileSound"
		_missile_sound_player.stream = missile_sound
		_missile_sound_player.volume_db = missile_sound_volume_db
		if shot_sound:
			_missile_sound_player.bus = shot_sound.bus
		add_child(_missile_sound_player)
	# 跳ね返した弾の威力: 反射弾の設定(IgniteParams)を、この機体用に写して倍にする(PHOENIX の設定は変えない)
	if ignite_aura and ignite_aura.params:
		ignite_aura.params = ignite_aura.params.duplicate()
		ignite_aura.params.base_damage *= reflect_damage_scale

func _physics_process(delta : float) -> void:
	super._physics_process(delta)
	if velocity.length_squared() > 100.0:
		_aim_dir = velocity.normalized()
	if _pellet_wait > 0.0:
		_pellet_wait -= delta
	_update_boost(delta)

## ショット: 子機は Option Interval ごと、ショットガンは Pellet Interval ごとに撃つ
func _shoot(_delta : float) -> void:
	if not Input.is_action_pressed("UI_Shoot") or not _is_alive:
		return
	if shoot_timer.time_left <= 0.0:
		shoot_timer.start((missile_interval if is_focusing else option_interval) / boost_rate_scale())
		_fire_options()
	# ショットガンは、子機とは別の間隔で撃つ(Lv で間隔が変わる)
	if _pellet_wait <= 0.0 and bullet_scene:
		var level := shot_level()
		_pellet_wait += _at(pellet_intervals, level, 0.2) / boost_rate_scale()
		if _pellet_wait < 0.0:
			_pellet_wait = 0.0
		SoundManager.play_on_channel(&"player_shot", shot_sound)
		var volley := _volley_damage(level)
		_fire_shotgun(volley)
		# 連発: 同じショットガンを、少しずつ遅らせて撃つ
		for i in range(1, int(_at(pellet_bursts, level, 1))):
			var wait := create_tween()
			wait.tween_interval(pellet_burst_gap * i)
			wait.tween_callback(func() -> void:
				if _is_alive:
					_fire_shotgun(volley))

## ショットガンの撃ち方のレベル(0〜5)。長押しで発動したイグナイトの間は、消費したレベル(今のゲージの Lv より高ければ)
func shot_level() -> int:
	var level := shot_look_level
	if is_igniting:
		level = maxi(level, ignite_shot_level)
	return clampi(level, 0, 5)

## ショットガン1回(弾 Pellet Count 発)の威力の合計。Lv の毎秒の火力 ÷ 1秒に撃つ回数
func _volley_damage(level : int) -> float:
	if pellet_dps.is_empty():
		return pellet_damage * pellet_count
	var per_second := _at(pellet_bursts, level, 1) / maxf(_at(pellet_intervals, level, 0.2), 0.01)
	# MAXイグナイト中は、出したレベルの Ignite Pellet Dps。単押しのイグナイトは、ふつうの火力に Ignite Tap Power Scale が掛かる
	var dps := _at(ignite_pellet_dps, level, 950.0) if is_max_ignite() and not ignite_pellet_dps.is_empty() else _at(pellet_dps, level, 280.0)
	return dps / maxf(per_second, 0.01)

func _at(values : Array, index : int, fallback : float) -> float:
	if values.is_empty():
		return fallback
	return float(values[clampi(index, 0, values.size() - 1)])

## 子機の威力の倍率(MAXイグナイト中は Ignite Option Scale 倍。単押しのイグナイト中は Ignite Tap Power Scale 倍)
func _power() -> float:
	return (ignite_option_scale if is_max_ignite() else 1.0) * boost_power_scale() * max_ignite_level_scale() * normal_shot_scale()

func _fire_shotgun(volley_damage : float) -> void:
	var size := pellet_scale * (ignite_pellet_size if is_igniting else 1.0)
	# 合計を弾に分ける(割り切れない分は、はじめの弾に1ずつ足す)。イグナイト中は Ignite Pellet Dps の火力
	var total := maxi(roundi(volley_damage * boost_power_scale() * max_ignite_level_scale() * normal_shot_scale()), pellet_count) # MAXイグナイトのレベルによる倍率も掛ける
	for i in pellet_count:
		var each : int = total / pellet_count + (1 if i < total % pellet_count else 0)
		var t := 0.5 if pellet_count <= 1 else float(i) / (pellet_count - 1)
		var angle := lerpf(-pellet_spread * 0.5, pellet_spread * 0.5, t) + randf_range(-2.0, 2.0)
		var bullet : Bullet = bullet_scene.instantiate()
		get_tree().current_scene.add_child(bullet)
		bullet.global_position = global_position + muzzle_offset
		bullet.setup(Vector2.UP.rotated(deg_to_rad(angle)), pellet_speed * randf_range(0.92, 1.05), each, 0)
		bullet.life = pellet_life * (max_ignite_range_scale if is_max_ignite() else 1.0) # MAXイグナイト中は、遠くまで届く
		bullet.scale = Vector2.ONE * size
		bullet.modulate = Color(1.4, 1.25, 1.1, 1.0) if is_igniting else Color(1.0, 1.0, 1.0, pellet_alpha)
		if is_max_ignite():
			_missile_look(bullet)

## 子機: ふだんは自機のまわりを回り、外向き(自機から子機の向き)に 2way で撃つ。
## Shift 中は、自機の横に並んで、斜め上へミサイルを1発ずつ撃つ(左入力で右上、右入力で左上。ロックはしない)
func _fire_options() -> void:
	if options.is_empty() or bullet_scene == null:
		return
	if options_in_max_formation():
		# MAXイグナイト中: 子機は自機の前に並び、まっすぐ前へ 2way で撃つ
		for option in options:
			for side in [-0.5, 0.5]:
				var dir := Vector2.UP.rotated(deg_to_rad(option_way_spread * 0.5 * side))
				_style_option_bullet(option.fire(bullet_scene, shot_speed, option_damage * max_option_shot_power * _power(), null, 0.0, dir))
		return
	if is_focusing:
		_fire_missiles()
		return
	for option in options:
		var out := Vector2.from_angle(option.orbit_angle())
		for side in [-0.5, 0.5]:
			var dir := out.rotated(deg_to_rad(option_way_spread * side))
			_style_option_bullet(option.fire(bullet_scene, shot_speed, option_damage * option_shot_power * _power(), null, 0.0, dir))

func _fire_missiles() -> void:
	_missile_flip = not _missile_flip
	var damage := option_damage * missile_interval / maxf(option_interval, 0.01) * missile_power * _power()
	SoundManager.play_on_channel(&"bastion_missile", _missile_sound_player, randf_range(0.95, 1.05))
	var x := move_input().x
	for i in options.size():
		var side := -1.0 if (i % 2 == 0) == _missile_flip else 1.0 # 入力なし: 左上・右上へ交互に
		if x < -0.2:
			side = 1.0 # 左に入力 → 右上へ
		elif x > 0.2:
			side = -1.0 # 右に入力 → 左上へ
		var dir := Vector2.UP.rotated(deg_to_rad(missile_angle * side))
		var bullet := options[i].fire(bullet_scene, shot_speed * missile_start_speed, damage, null, 0.0, dir)
		if bullet == null:
			continue
		# 少し進んで止まりかけてから、勢いよく飛んでいく
		bullet.accel = 0.0
		var boost := bullet.create_tween()
		boost.tween_property(bullet, "speed", missile_coast_speed, missile_coast_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		boost.tween_callback(func() -> void: bullet.accel = missile_accel)
		_focus_missile_look(bullet)

## 低速移動のミサイルの見た目: 水色の弾の絵(2コマ)を交互に送り、後ろに噴射炎を付ける
func _focus_missile_look(bullet : Bullet) -> void:
	var sprite := bullet.get_node_or_null("Sprite2D") as Sprite2D
	if sprite and missile_texture:
		if bullet.animation_player:
			bullet.animation_player.stop()
		sprite.texture = missile_texture
		sprite.hframes = 2
		sprite.vframes = 1
		sprite.frame = randi() % 2
		var cycle := Node.new()
		cycle.set_script(_TextureCycle)
		cycle.set("fps", 14.0)
		sprite.add_child(cycle)
	bullet.scale = missile_scale * (ignite_pellet_size if is_igniting else 1.0)
	bullet.modulate = Color(1.3, 1.2, 1.1, 1.0) if is_igniting else missile_color
	var tail := Node2D.new()
	tail.set_script(_MissileTail)
	bullet.add_child(tail)

func _style_option_bullet(bullet : Bullet) -> void:
	if bullet == null:
		return
	bullet.modulate = Color(1.0, 1.0, 1.0, pellet_alpha)
	if is_igniting:
		bullet.scale = Vector2.ONE * ignite_pellet_size

func add_option() -> bool:
	if not super.add_option():
		return false
	# 子機を、自機のまわりを回る形にする(威力は Option Damage をそのまま使う)
	var option := options.back() as PlayerOption
	option.orbit_radius = orbit_radius
	option.orbit_speed = orbit_speed
	option.damage_scale = 1.0
	return true

func _is_lock_shooting() -> bool:
	return false

## ショットの段階は使わない(散弾の撃ち方は、イグナイトのレベルで変わる)
func uses_shot_stage() -> bool:
	return false

func _on_hurtbox_recieved_damage(damage : int) -> void:
	var will_hit := not (is_igniting or is_invincible() or Player.no_damage())
	super._on_hurtbox_recieved_damage(damage)
	if will_hit and _is_alive and not _kurai_pending: # 喰らいイグナイトの受付中は、まだ被弾していない
		_clear_nearby_bullets()

## 被弾した瞬間に、自機の周りの敵弾を消す(続けて当たりにくくする)
func _clear_nearby_bullets() -> void:
	BulletServerHost.hatch_all_in(get_tree())
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet and bullet.global_position.distance_to(global_position) <= hit_clear_radius:
			bullet.vanish(0.0)

# ---------------------------------------------------------------- イグナイトのあとの、溜まりやすい時間

## イグナイトが終わった直後に付く無敵だけ、秒数を覚えておく(復活などの無敵では起きない)
func start_invincibility(seconds : float) -> void:
	if _ignite_end_frame == Engine.get_physics_frames() and _is_alive:
		_after_ignite_time = seconds
	super.start_invincibility(seconds)

## 無敵が切れた: イグナイトのあとの無敵なら、同じ秒数だけ溜まりやすくなる
func _on_invincibility_ended() -> void:
	if _after_ignite_time > 0.0 and _is_alive:
		_boost_left = _after_ignite_time
	_after_ignite_time = 0.0

func _update_boost(delta : float) -> void:
	var sprite := get_node_or_null("Sprite2D") as CanvasItem
	if _boost_left > 0.0:
		_boost_left = maxf(_boost_left - delta, 0.0)
		if sprite:
			var pulse := 0.5 + 0.5 * sin(GameClock.msec() * 0.02)
			var tint := Color.WHITE.lerp(after_ignite_tint, pulse)
			sprite.self_modulate = Color(tint.r, tint.g, tint.b, 1.0) if _boost_left > 0.0 else Color.WHITE
	elif sprite and sprite.self_modulate != Color.WHITE:
		sprite.self_modulate = Color.WHITE

func graze_gain_scale() -> float:
	return after_ignite_graze_scale if _boost_left > 0.0 else 1.0

# ---------------------------------------------------------------- MAXイグナイト

var _barrier : BastionBarrier

## MAXイグナイト: 前にバリアを押し出して、画面いっぱいに張る(終わったら、たたむ)
func _on_max_ignite(level : int) -> void:
	if level > 0:
		if is_instance_valid(_barrier):
			_barrier.queue_free()
		_barrier = BastionBarrier.new()
		_barrier.player = self
		add_child(_barrier)
	elif is_instance_valid(_barrier):
		_barrier.close()
		_barrier = null

## 子機を、自機の前に並べる形にするか(MAXイグナイト中。並ぶ前に、自機のまわりをぐるぐる回る)
func options_in_max_formation() -> bool:
	return is_max_ignite()

# ---------------------------------------------------------------- MAXイグナイトのミサイル弾

const _MISSILE_TEX := preload("res://Assets/Full Shmup Asset Pack/Bullet Pack/Update/Missiles/Missile6_strip5.png")
const _TextureCycle := preload("res://Component/Motion/texture_cycle.gd")
## 当たったときの大爆発の間隔(ミリ秒。弾が多いので、出しすぎないように)
const MISSILE_BLAST_GAP_MSEC : int = 45
static var _last_blast_msec : int = 0

## MAXイグナイト中のショットガンの弾: ミサイルの絵(噴射が瞬く)にして、敵に当たると大爆発する(見た目だけ)
func _missile_look(bullet : Bullet) -> void:
	var sprite := bullet.get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		if bullet.animation_player:
			bullet.animation_player.stop()
		sprite.texture = _MISSILE_TEX
		sprite.hframes = 5
		sprite.vframes = 1
		sprite.frame = randi() % 5
		var cycle := Node.new()
		cycle.set_script(_TextureCycle)
		cycle.set("fps", 18.0)
		sprite.add_child(cycle)
	bullet.modulate = Color(1.2, 1.1, 1.0, 1.0)
	bullet.scale = Vector2.ONE * 1.1
	bullet.damage_dealt.connect(func(_hurtbox) -> void:
		var now := GameClock.msec()
		if now - _last_blast_msec < MISSILE_BLAST_GAP_MSEC or not is_instance_valid(bullet):
			return
		_last_blast_msec = now
		var at := bullet.global_position
		Explosion.spawn(get_tree(), Explosion.EXPLOSIVE, at, randf_range(1.6, 2.2))
		Explosion.spawn(get_tree(), Explosion.WAVE, at, 1.2))
