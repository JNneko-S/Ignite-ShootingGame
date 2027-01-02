extends Player
class_name CompassPlayer
## 隠し機体 COMPASS:32(Extra ステージのボスを、撃墜されずに倒すと解禁)。
##   ショット: 一点に集中する機関砲
##   低速移動: 機関砲は止まり、衝撃波を溜める。低速をやめると、前方の扇に、貫通する衝撃波を撃つ(溜めるほど、数も威力も上がる)
##   子機: 移動している向きと逆へ、通常弾を撃つ。低速移動中は、弱いホーミングのミサイル
##   イグナイトの代わりにソナー:
##     単押し: 一定時間、敵弾を全部隠す(当たらない)。そのあいだ自機に触れた弾を、ソナーが切れたら全部はね返す(CompassSonar)
##     長押し(MAXイグナイト): 発動中は無敵で、画面の敵弾をずっと集め続けて、自機のまわりにバリアを作る。
##       50 個ごとに 1 回被弾を防ぐ(最大 200 個)。集めた数は、終わっても残る(CompassBarrier)

## ゲージの名前(IgniteUI に出る)
var gauge_name : String = "SONAR"

@export_group("COMPASS: 機関砲")
## 撃つ間隔(秒)と、1 発の威力・速さ
@export var vulcan_interval : float = 0.05
@export var vulcan_damage : float = 14.0
@export var vulcan_speed : float = 1150.0
## 砲口(x = 0 なら、まん中の 1 本)と、ばらつき(度)
@export var vulcan_muzzle : Vector2 = Vector2(0, -16)
@export var vulcan_jitter : float = 1.2
@export var vulcan_scale : Vector2 = Vector2(0.5, 0.75)
@export var vulcan_color : Color = Color(0.8, 1.0, 1.0, 0.85)

@export_group("COMPASS: 衝撃波(低速移動で溜める)")
## 溜めきるまでの秒数と、撃てるようになるまでの秒数
@export var wave_charge_time : float = 1.2
@export var wave_min_charge : float = 0.25
## 扇の広さ(度)と、弾の数(溜め始め → 溜めきり)
@export var wave_fan_deg : float = 70.0
@export var wave_counts : Vector2i = Vector2i(5, 9)
## 1 発の威力(溜め始め → 溜めきり)。敵を貫通する
@export var wave_damages : Vector2 = Vector2(30.0, 75.0)
@export var wave_speed : float = 720.0
## 届く時間(秒。速さ × 時間 が、届く距離)
@export var wave_life : float = 0.5
@export var wave_scale : Vector2 = Vector2(2.6, 0.8)
@export var wave_color : Color = Color(0.6, 1.4, 1.8, 0.95)
@export var wave_sound : AudioStream = preload("res://Assets/Sounds/Shot/AS_862365_衝撃が強そうな銃声音.mp3")

@export_group("COMPASS: ソナーの音")
## ソナー(単押し)を使うたびに鳴らす「ポーン」。元の音の高さを レ# とみなす
@export var sonar_sound : AudioStream = preload("res://Assets/Sounds/Ignite/AS_158975_ポーン（ソナー音、電子音）.mp3")
@export var sonar_volume_db : float = -4.0
## 使うたびに、この順で音の高さを変える(レ# からの半音の数)。最後まで行ったら最初に戻る。
##   レ# → ファ → ファ → ソ → ソ# → ラ# → ド(ファ〜ドは、レ# より下のオクターブ)
@export var sonar_notes : Array[int] = [0, -10, -10, -8, -7, -5, -3]
## 元の音は レ# より少し高い(+21 セント)ので、ちょうど レ# になるように直す
const SONAR_TUNE_CENTS : float = -21.0
## 次に鳴らす音の番号(残機が減って機体が作り直されても、続きから鳴らす)
static var _sonar_note : int = 0
var _sonar_player : AudioStreamPlayer

@export_group("COMPASS: 子機")
## 置く位置(1 機目から順に)
@export var option_positions : Array[Vector2] = [Vector2(-22, 10), Vector2(22, 10), Vector2(-40, 20), Vector2(40, 20)]
## ショット・機体選択のプレビュー用の向き(Lv ごと。COMPASS は移動の逆へ撃つので、使わない)
@export var inner_angles : Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
@export var outer_angles : Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## 通常弾: 間隔・威力・速さ。向きが変わる速さ(度/秒)
@export var option_interval : float = 0.1
@export var option_damage : float = 7.0
@export var option_speed : float = 900.0
@export var option_turn_speed : float = 720.0
## 低速移動中のミサイル: 間隔・威力・曲がる速さ(度/秒。弱めのホーミング)
@export var missile_interval : float = 0.3
@export var missile_damage : float = 16.0
@export var missile_speed : float = 520.0
@export var missile_turn_rate : float = 170.0
@export var missile_color : Color = Color(1.0, 0.75, 0.4, 1.0)

@export_group("COMPASS: ソナーとバリア")
## はね返した弾の威力の倍率
@export var reflect_damage_scale : float = 1.5
## バリアで被弾を防いだあとの無敵(秒)と、まわりの弾を消す半径(px)
@export var barrier_guard_time : float = 1.0
@export var barrier_clear_radius : float = 60.0

var _vulcan_wait : float = 0.0
var _option_wait : float = 0.0
var _charge : float = 0.0
var _was_focusing : bool = false
## 子機が撃つ向き(移動の逆。止まっているときは、最後の向きのまま)
var _option_dir : Vector2 = Vector2.UP
var _sonar : CompassSonar
var _barrier : CompassBarrier
var _wave_player : AudioStreamPlayer
## MAXイグナイト(長押し)を出すまでの時間。ほかの機体より短い(ステージ側の設定より優先する)
const MAX_IGNITE_HOLD_TIME : float = 0.4

func _ready() -> void:
	super._ready()
	lock_shot_enabled = false # ロックショットはない(低速移動は衝撃波を溜める)
	ignite_hold_time = MAX_IGNITE_HOLD_TIME
	_sonar = CompassSonar.new()
	_sonar.player = self
	add_child(_sonar)
	_barrier = CompassBarrier.new()
	_barrier.player = self
	add_child(_barrier)
	if sonar_sound:
		_sonar_player = AudioStreamPlayer.new()
		_sonar_player.stream = sonar_sound
		_sonar_player.volume_db = sonar_volume_db
		_sonar_player.bus = &"SFX"
		add_child(_sonar_player)
	if wave_sound:
		_wave_player = AudioStreamPlayer.new()
		_wave_player.stream = wave_sound
		_wave_player.volume_db = -6.0
		if shot_sound:
			_wave_player.bus = shot_sound.bus
		add_child(_wave_player)
	# はね返した弾の威力: 反射弾の設定を、この機体用に写して強くする(PHOENIX の設定は変えない)
	if ignite_aura and ignite_aura.params:
		ignite_aura.params = ignite_aura.params.duplicate()
		ignite_aura.params.base_damage *= reflect_damage_scale

func _physics_process(delta : float) -> void:
	super._physics_process(delta)
	_vulcan_wait = maxf(_vulcan_wait - delta, -0.05) if Input.is_action_pressed("UI_Shoot") and not is_focusing else 0.0
	_option_wait = maxf(_option_wait - delta, 0.0)
	# 子機の向き: 動いている向きの逆へ、なめらかに回す
	var move := move_input()
	if move.length() > 0.2:
		var want := -move.normalized()
		var turn := deg_to_rad(option_turn_speed) * delta
		_option_dir = _option_dir.rotated(clampf(_option_dir.angle_to(want), -turn, turn))
	_update_wave(delta)

# ---------------------------------------------------------------- ショット

func _shoot(_delta : float) -> void:
	if not Input.is_action_pressed("UI_Shoot") or not _is_alive or bullet_scene == null:
		return
	if not is_focusing and _vulcan_wait <= 0.0:
		# 端数を次に持ち越す(間隔の倍率が、そのまま効く)
		_vulcan_wait += vulcan_interval / boost_rate_scale()
		SoundManager.play_on_channel(&"player_shot", shot_sound, 1.35, -6.0)
		var dir := Vector2.UP.rotated(deg_to_rad(randf_range(-vulcan_jitter, vulcan_jitter)))
		var bullet := _make_bullet(global_position + vulcan_muzzle, dir, vulcan_speed, vulcan_damage * _power())
		bullet.scale = vulcan_scale
		bullet.modulate = vulcan_color
		style_max_bullet(bullet)
	if _option_wait <= 0.0 and not options.is_empty():
		_option_wait = (missile_interval if is_focusing else option_interval) / boost_rate_scale()
		_fire_options_compass()

## ショットの威力の倍率(ゲージのレベル・ブースト・ソナー中)
func _power() -> float:
	return level_power_scale * ignite_power_scale()

func _make_bullet(at : Vector2, dir : Vector2, speed : float, damage : float) -> Bullet:
	var bullet : Bullet = bullet_scene.instantiate()
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = at
	bullet.setup(dir, speed, damage, 0)
	return bullet

func _fire_options_compass() -> void:
	var target := _nearest_enemy() if is_focusing else null
	for option in options:
		if not is_instance_valid(option) or not option.visible:
			continue
		if is_focusing:
			# 弱いホーミングのミサイル(前へ撃ち出して、ゆっくり敵へ曲がる)
			var missile := option.fire(bullet_scene, missile_speed, missile_damage * _power(), target, missile_turn_rate, Vector2.UP)
			if missile:
				missile.scale = Vector2(0.7, 1.3)
				missile.modulate = missile_color
		else:
			var shot := option.fire(bullet_scene, option_speed, option_damage * _power(), null, 0.0, _option_dir)
			if shot:
				shot.scale = Vector2.ONE * 0.6
				shot.modulate = Color(0.7, 1.0, 1.0, 0.8)

## 近い敵(画面の中)
func _nearest_enemy() -> Node2D:
	var view := CameraView.visible_rect(self)
	var best : Node2D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node2D
		if enemy == null or not view.has_point(enemy.global_position):
			continue
		if enemy is Enemy and (enemy as Enemy)._is_dead:
			continue
		var d := enemy.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = enemy
	return best

func add_option() -> bool:
	if not super.add_option():
		return false
	var option : PlayerOption = options.back()
	var index := options.size() - 1
	if index < option_positions.size():
		var pos := option_positions[index]
		option.slots[index] = pos
		option.focus_slots[index] = pos * Vector2(0.7, 0.6)
		option.lock_slots[index] = pos * Vector2(0.7, 0.6)
	option.damage_scale = 1.0
	return true

## ショットの段階は使わない
func uses_shot_stage() -> bool:
	return false

# ---------------------------------------------------------------- 衝撃波

## 低速移動のあいだに溜めて、低速をやめた瞬間に撃つ
func _update_wave(delta : float) -> void:
	if is_focusing and _is_alive:
		_charge = minf(_charge + delta, wave_charge_time)
	elif _was_focusing:
		if _charge >= wave_min_charge and _is_alive and not ignite_blocked():
			_fire_wave(clampf((_charge - wave_min_charge) / maxf(wave_charge_time - wave_min_charge, 0.01), 0.0, 1.0))
		_charge = 0.0
	_was_focusing = is_focusing
	queue_redraw()

func _fire_wave(power : float) -> void:
	var count := roundi(lerpf(float(wave_counts.x), float(wave_counts.y), power))
	var damage := lerpf(wave_damages.x, wave_damages.y, power) * _power()
	for i in count:
		var t := 0.5 if count <= 1 else float(i) / float(count - 1)
		var dir := Vector2.UP.rotated(deg_to_rad(lerpf(-wave_fan_deg, wave_fan_deg, t) * 0.5))
		var bullet : Bullet = bullet_scene.instantiate()
		bullet.pierce = true # 貫通する
		get_tree().current_scene.add_child(bullet)
		bullet.global_position = global_position + dir * 18.0
		bullet.setup(dir, wave_speed, damage, -wave_speed * 0.6 / maxf(wave_life, 0.05))
		bullet.life = wave_life
		bullet.storm_proof = true
		bullet.scale = wave_scale * (1.0 + 0.4 * power)
		bullet.modulate = wave_color
	if _wave_player:
		SoundManager.play(_wave_player, 0.75 + 0.2 * power)

func _draw() -> void:
	super._draw()
	if _charge <= 0.0 or not is_focusing:
		return
	# 溜めている衝撃波の扇(溜まるほど、濃く・遠く)
	var k := clampf(_charge / maxf(wave_charge_time, 0.01), 0.0, 1.0)
	var ready := _charge >= wave_min_charge
	var color := Color(0.6, 1.0, 1.0, (0.25 + 0.4 * k) if ready else 0.15)
	var half := deg_to_rad(wave_fan_deg) * 0.5
	var r := 30.0 + 26.0 * k
	draw_arc(Vector2.ZERO, r, -PI / 2.0 - half, -PI / 2.0 + half, 24, color, 2.0 + 2.0 * k)
	if k >= 1.0:
		var pulse := 0.5 + 0.5 * sin(GameClock.msec() / 1000.0 * 14.0)
		draw_arc(Vector2.ZERO, r + 6.0, -PI / 2.0 - half, -PI / 2.0 + half, 24, Color(1.0, 1.0, 1.0, 0.3 + 0.4 * pulse), 1.5)

# ---------------------------------------------------------------- ソナー(イグナイトの代わり)

## GameManager が、イグナイトの代わりに呼ぶ。full(長押し)ならバリア、単押しならソナー
func start_sonar(levels : int, _duration : float, full : bool) -> void:
	if full:
		_barrier.begin_absorb(levels) # 使ったレベルで、集める範囲が変わる(Lv1 は極小、Lv5 は画面全部)
	else:
		_sonar.start()
		_play_sonar_note()

## ソナーの「ポーン」を、決まった音の順番で鳴らす
func _play_sonar_note() -> void:
	if _sonar_player == null or sonar_notes.is_empty():
		return
	var semitones := float(sonar_notes[_sonar_note % sonar_notes.size()]) + SONAR_TUNE_CENTS / 100.0
	_sonar_note = (_sonar_note + 1) % sonar_notes.size()
	SoundManager.play(_sonar_player, pow(2.0, semitones / 12.0))

func set_igniting(on : bool) -> void:
	super.set_igniting(on)
	if not on and _sonar:
		_sonar.finish()
	if not on and _barrier:
		_barrier.end_absorb() # MAXイグナイトが終わった(集めた数は残る)

## ソナー(エコー)を使っている間は、移動の速さが2倍
const SONAR_MOVE_SCALE : float = 2.0
## バリアをまとっている間(集めた弾が50個以上)は、グレイズで貯まるゲージが1.5倍
const BARRIER_GRAZE_SCALE : float = 1.5

func move_speed_scale() -> float:
	return SONAR_MOVE_SCALE if is_sonar_active() else 1.0

func graze_gain_scale() -> float:
	return BARRIER_GRAZE_SCALE if barrier_layers() >= 1 else 1.0

## ソナー中か(隠れた弾がある)
func is_sonar_active() -> bool:
	return _sonar != null and _sonar.is_active()

## バリアの重ね数(あと何回、被弾を防げるか)
func barrier_layers() -> int:
	return _barrier.layers if _barrier else 0

func _on_hurtbox_recieved_damage(damage : int) -> void:
	if _is_lethal_contact_hit():
		super._on_hurtbox_recieved_damage(damage)
		return
	if _is_alive and not (is_invincible() or Player.no_damage()) and _barrier and _barrier.take_hit():
		# バリアが防いだ: 被弾にならない。少しのあいだ無敵になり、まわりの弾を消す
		HitStop.play(get_tree(), 0.06)
		Rumble.play(Rumble.PLAYER_HIT)
		start_invincibility(barrier_guard_time)
		BulletServerHost.hatch_all_in(get_tree())
		for node in get_tree().get_nodes_in_group("enemy_bullet"):
			var bullet := node as EnemyBullet
			if bullet and bullet.global_position.distance_to(global_position) <= barrier_clear_radius:
				bullet.vanish(0.0)
		return
	super._on_hurtbox_recieved_damage(damage)

func die() -> void:
	if _barrier:
		_barrier.clear()
	super.die()

## MAXイグナイト(長押しのバリア)のあいだは、無敵(弾を集め続けている)
func is_invincible() -> bool:
	return super.is_invincible() or (is_max_ignite() and _barrier != null and _barrier.is_absorbing())
