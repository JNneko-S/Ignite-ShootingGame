extends Node
## ネクサニア・ディザスター(EMERALD DOOM 第2版)の台本: 3つの形態の攻撃と本体の動きを、フレーム単位(60F = 1秒)で進める。ボス(Enemy)の子に置く。
## 形態は BossPhaseController の段階に合わせる。弾の役割: 針 = 線・壁 / 玉と楕円 = ばらまき・リング / 米 = 螺旋・雨。
## 乱数は自前の種つきで、時間は物理の delta を積むので、同じ操作なら同じ弾幕になる。
## 数と速さは ANOTHER が基準(元の弾幕そのまま)。HARD は少しゆるく、NORMAL / EASY は HARD をもとに、way 数と速さを減らして間隔をあける。
## 開幕はまばらで、Ramp Time かけて本来の密度になる。
## アレンジ(下の「アレンジ」の節): 怒首領蜂の火蜂の回転弾幕(洗濯機)・ウィップ弾(鞭のようにしなる弾の列)・
## Calamity の Exo Mech 風の予告つきレーザーとプラズマ弾。

## 第1形態で使う玉の大きさ(1.0 は第3形態の大玉)
const SMALL_BALL := 0.72
const _DIR := "res://GameScene/Bullet/EmeraldDoom/"
const NEEDLE := preload(_DIR + "needle_blue.tscn")
const OVAL := preload(_DIR + "oval_blue.tscn")
const OVAL_PINK := preload(_DIR + "oval_pink.tscn")
const OVAL_SMALL := preload(_DIR + "oval_small.tscn")
const RICE := preload(_DIR + "rice_red.tscn")
const RICE_BLUE := preload(_DIR + "rice_blue.tscn")
const BALL_RED := preload(_DIR + "ball_red.tscn")
const BALL_BLUE := preload(_DIR + "ball_blue.tscn")
const _DoomWave := preload("res://Component/Boss/doom_wave.gd")
const FIRE := preload("res://GameScene/Bullet/E_medium_flamy.tscn")
const CLONE := preload("res://GameScene/Enemy/EmeraldDoom/doom_clone.tscn")
## 大きいビットを1機撃ち出す間隔(F)と、軌道に乗るまでの時間(F)
const LAUNCH_EVERY := 5
const LAUNCH_TIME := 55

## 戦闘曲で、各形態に入る時刻(秒)
const FORM_TIMES : Array[float] = [0.0, 46.0, 67.0]
## 難易度(EASY / NORMAL / HARD / ANOTHER)ごとの、way 数・速さ・間隔の倍率
const WAYS : Array[float] = [0.5, 0.7, 0.88, 1.0]
const SPEEDS : Array[float] = [0.7, 0.82, 0.93, 1.0]
const GAPS : Array[float] = [1.75, 1.4, 1.15, 1.0]
## 第3形態(速さの倍率を使わない弾幕)の弾の速さと、第2形態の大きいビットの青楕円の、1列の発数の倍率
const FORM3_SLOW : Array[float] = [0.82, 0.9, 0.95, 1.0]
const BIT_LINE : Array[float] = [0.55, 0.7, 0.85, 1.0]

## 最初の攻撃と同時に頭から流す戦闘曲(空なら、ステージの曲のまま)。継ぎ目なくループする。
## 体力は、始まって 0:46 で第2形態、1:07 で第3形態になる量にしてある(登場してから曲が始まるまでは、体力は減らない)
@export var battle_music : AudioStream = preload("res://Assets/Sounds/Music/BGM/Stage4Round2Boss - Ketsui Original Soundtrack_ NO REMORSE TrueLastBoss.mp3")
## 戦闘曲の追加音量補正(dB)。StageBGM.TRACK_VOLUME_DB で補正済みなので通常は 0.0
@export var battle_music_volume_db : float = 0.0
## 戦いが始まってから、この秒数で自爆する。その前の Fade Out Time 秒で、曲をフェードアウトする
@export var self_destruct_time : float = 233.0
@export var fade_out_time : float = 5.0
## 登場の移動が終わって撃ち始めるまでの時間(秒)
@export var start_after : float = 3.0
## 開幕の薄い密度から、本来の密度になるまでの時間(秒)と、開幕の密度
@export var ramp_time : float = 30.0
@export var ramp_from : float = 0.65
## 本体が撃ち出す大きいビットの数
@export var clone_count : int = 16
## 第2形態の大きいビットが回る楕円の半径(px)。横は画面より広く、左右の外まで回る
@export var orbit_radius : Vector2 = Vector2(410, 278)
## 大きいビットがこの距離(px)より自機に近いときは撃たない
@export var safe_distance : float = 80.0
## 弾の速さの倍率(全形態)。止まる位置や曲がり方(軌道の形)は変えずに、速くする
@export var bullet_speed_scale : float = 1.35
## 第1形態だけの追加の倍率: 弾の速さと、撃つ間隔(小さいほど詰まる)
@export var form1_speed_scale : float = 1.2
@export var form1_interval_scale : float = 0.7
## 1-3(青楕円の輪)だけの弾の速さの追加倍率。撃つ間隔も、この倍率ぶん詰めてある
@export var ring_speed_scale : float = 1.8
## 1-3 の輪で、奇数番の弾がばらつく角度(±度)
@export var ring_jitter_deg : float = 5.0
## 1-2 の青針の、セットとセットの間の休み(F)。小さいほど、前の列と次の列がつながって見える
@export var needle_set_pause : int = 6
## 1-1 のピンク弾を、1回に何発ばらまくか
@export var pink_per_shot : int = 3
## 第2形態の本体の高さ(画面の上端 0 〜 下端 1)
@export var form2_height : float = 0.27
## 第2形態で、中央にいてから上へ移り始めるまで(F)。ビットを撃ち出し終わる頃
@export var form2_rise_after : int = 160
## 1-1 のピンク弾の速さの追加倍率
@export var pink_speed_scale : float = 1.5
## 1-1 のピンク弾をばらまく角度(自機の向きから ±度)
@export var pink_spread_deg : float = 70.0
## 1-1 のピンク弾: 撃ち出してから Slow After 秒までは今の速さ、そのあと Slow To 倍まで落とす
@export var pink_slow_after : float = 0.35
@export var pink_slow_to : float = 0.8
## 第2形態: 大きいビットの青楕円の列が、縦から傾く角度(度)と、赤の 3way の開き(度)
@export var bit_line_tilt : float = 0.0
## 大きいビットの青楕円: 1列の発数と、1発ごとの間隔(F)
@export var bit_line_count : int = 7
@export var bit_line_every : int = 6
@export var bit_fan_spread : float = 22.0

var _rng := RandomNumberGenerator.new()
var _boss : Enemy
var _controller : BossPhaseController
var _level : int = 3
## 戦闘曲を流し始めてからの時間(秒)と、フェードアウトを始めたか
var _music_time : float = 0.0
var _fading : bool = false
var _form : int = -1
## 形態の中の何番目の攻撃か・その攻撃が始まってからのフレーム・形態が始まってからのフレーム
var _attack : int = 0
var _frame : int = 0
var _form_frame : int = 0
var _acc : float = 0.0
var _elapsed : float = 0.0
## 本体の向かう先と、追いかける強さ
var _target : Vector2
var _follow : float = 0.06
## 1-4 の回転の向き
var _spin_sign : float = 1.0
var _spin_angle : float = 0.0
## 第2形態の大きいビット: {node, index}
var _clones : Array[Dictionary] = []
var _orbit : float = 0.0
var _orbit_speed : float = 0.0
var _orbit_goal : float = 30.0
var _orbit_change : int = 0
## 第3形態: 3-1 の撃っている波、3-2 の回る発射点、米を撒きながら飛ぶ玉、本体の揺れ
var _waves : Array[Dictionary] = []
var _arms : Array[Dictionary] = []
var _carriers : Array[Dictionary] = []
var _sway : Array[Dictionary] = []
var _gear_sign : float = 1.0
var _arm_sign : float = 1.0
var _shield : Node2D
var _guarding : bool = false

func _ready() -> void:
	_rng.seed = 20261208
	_boss = get_parent() as Enemy
	if _boss:
		_boss.set_meta(&"reflect_damage_scale", 1.0)
	_level = 3 if HazardRank.active else clampi(DifficultyTuning.chosen_level, 0, 2)

## ステージのBGMのプレイヤーで、戦闘曲を頭から流す(すでに EndingSequence 側で同じ曲が鳴っていれば被せずそのまま続行!)
func _play_battle_music() -> void:
	# デバッグなどで途中の形態から始めたときは、時間もそこから数える
	var form := _controller.current_phase() if _controller else 0
	_music_time = FORM_TIMES[clampi(form, 0, 2)]
	if battle_music == null or not is_inside_tree():
		return
	var players := _bgm_players()
	if players.is_empty():
		return
	var primary := players[0]
	for i in range(1, players.size()):
		players[i]._kill_fade()
		players[i].stop()
	if primary.playing and primary.stream != null and primary.stream.resource_path == battle_music.resource_path:
		return # 登場時にすでに NO REMORSE が鳴っているので頭からやり直したり被せたりしない!
	primary.play_special_music(battle_music)
	if not is_zero_approx(battle_music_volume_db):
		primary.volume_db += battle_music_volume_db

func _bgm_players() -> Array[StageBGM]:
	var list : Array[StageBGM] = []
	for node in get_tree().current_scene.find_children("*", "", true, false):
		if node is StageBGM:
			list.append(node)
	return list

## 時間を数えて、自爆の少し前から曲をフェードアウトする
func _run_clock(delta : float) -> void:
	_music_time += delta
	if not _fading and _music_time >= self_destruct_time - fade_out_time:
		_fading = true
		for bgm in _bgm_players():
			bgm._kill_fade()
			bgm._fade = bgm.create_tween()
			bgm._fade.tween_property(bgm, "volume_db", -60.0, fade_out_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			bgm._fade.tween_callback(bgm.stop)
	if _music_time >= self_destruct_time:
		_self_destruct()

## 時間切れ: 自爆する(倒したことにはならないので、点は入らない)
func _self_destruct() -> void:
	_boss.set_meta(&"self_destruct", true)
	_boss.hp_component.damage_lock = false
	_boss.hp_component.hp_floor = 0
	_boss.hp_component.apply_damage(_boss.hp_component.hp)

func _exit_tree() -> void:
	_remove_clones()

func _physics_process(delta : float) -> void:
	if _boss == null:
		return
	if _boss._is_dead:
		_remove_clones()
		_carriers.clear()
		_set_guard(false)
		_clear_arrange()
		return
	# 曲が始まるまで(登場の間)は、削れないようにする
	if _form < 0 and _boss.alive_time < start_after:
		_boss.hp_component.damage_lock = true
	if _boss.alive_time < start_after:
		return
	if _form < 0:
		for child in _boss.get_children():
			if child is BossPhaseController:
				_controller = child
		_target = _boss.global_position
		_boss.hp_component.damage_lock = false
		_play_battle_music()
	_run_clock(delta)
	if _boss._is_dead:
		return
	_acc += delta * 60.0
	while _acc >= 0.999:
		_acc -= 1.0
		_tick()

func _tick() -> void:
	_elapsed += 1.0 / 60.0
	var form := _controller.current_phase() if _controller else 0
	if form != _form:
		_enter_form(form)
	_form_frame += 1
	_set_guard(_should_guard_form3())
	# 形態が変わった直後は、少し間をあける(最初の形態は、曲の頭からすぐ撃つ)
	if _form_frame > (60 if _form > 0 else 0):
		_frame += 1
		match _form:
			0: _run_form1()
			1: _run_form2()
			_: _run_form3()
	_run_whips()
	_run_beams()
	_boss.global_position = _boss.global_position.lerp(_target, _follow)

func _enter_form(form : int) -> void:
	_form = form
	_form_frame = 0
	_carriers.clear()
	_remove_clones()
	_clear_arrange()
	_next_attack(0)
	# 第2形態はイグナイトによる反射弾ダメージを5割カット
	if _boss:
		_boss.set_meta(&"reflect_damage_scale", 0.5 if form == 1 else 1.0)
	var view := CameraView.visible_rect(_boss)
	_follow = 0.05
	match form:
		0: _target = Vector2(view.get_center().x, 150)
		1:
			_target = view.get_center()
			_spawn_clones()
		_:
			_DoomWave.spawn(_boss) # 第3形態: 波動が出て、画面が一瞬揺れて歪む
			_start_form3()

## 第3形態のバリア条件: イグナイト中、またはイグナイトの軌跡(IgniteFlare)が全て消えるまで張り続ける
func _should_guard_form3() -> bool:
	if _form != 2:
		return false
	var p := _player()
	if p != null:
		if p.get("is_igniting") == true:
			return true
		var aura := p.get("ignite_aura") as IgniteAura
		if aura and aura.has_active_trails():
			return true
	for node in get_tree().get_nodes_in_group("ignite_flare"):
		if node is IgniteFlare and not (node as IgniteFlare)._gone:
			return true
	return false

func _next_attack(index : int) -> void:
	_attack = index
	_frame = 0

# ---------------------------------------------------------------- 道具

func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D

func _aim(from : Vector2) -> float:
	var player := _player()
	return (player.global_position - from).angle() if player else PI / 2.0

func _density() -> float:
	return lerpf(ramp_from, 1.0, clampf(_elapsed / maxf(ramp_time, 0.1), 0.0, 1.0))

func _ways(count : int) -> int:
	return maxi(roundi(count * WAYS[_level]), 1)

## 撃つ間隔(F)。難易度と、開幕の薄さで広がる
func _gap(frames : int) -> int:
	var rate := form1_interval_scale if _form == 0 else 1.0
	return maxi(roundi(frames * rate * GAPS[_level] / _density()), 1)

func _every(frames : int, offset : int = 0) -> bool:
	return (_frame - offset) % frames == 0 and _frame >= offset

## 動きの1区間。speed が負なら速さを変えない
func _step(duration : float, speed : float, trans := Tween.TRANS_QUAD, ease := Tween.EASE_OUT,
		turn := BulletStep.TurnMode.KEEP, angle := 0.0) -> BulletStep:
	var step := BulletStep.new()
	step.duration = duration
	step.change_speed = speed >= 0.0
	step.target_speed = maxf(speed, 0.0) * SPEEDS[_level]
	step.speed_trans = trans
	step.speed_ease = ease
	step.turn_mode = turn
	step.turn_angle = angle
	return step

## angle(ラジアン)の向きに撃つ弾幕を作る。count と spread(度)で扇や輪、lines と ratio で速さ違いの層
func _pattern(scene : PackedScene, speed : float, count := 1, spread := 0.0, lines := 1, ratio := 0.12) -> ShotPattern:
	var p := ShotPattern.new()
	p.bullet_scene = scene
	p.bullet_speed = speed * SPEEDS[_level]
	p.bullet_count = count
	p.spread_angle = spread
	p.line_count = lines
	p.line_speed_ratio = ratio
	p.aim_at_player = true # 渡す角度を、そのまま基準の向きにする
	return p

func _shoot(p : ShotPattern, angle : float, from : Vector2) -> void:
	if EnemyShooter.is_holding_fire():
		return
	var k := bullet_speed_scale * (form1_speed_scale if _form == 0 else 1.0)
	if _form == 0 and _attack == 2:
		k *= ring_speed_scale
	if _form == 2:
		k *= FORM3_SLOW[_level]
	_quicken(p, maxf(k, 0.1))
	EnemyShooter.force_nodes = true # 出した弾のノードを、あとで受け取って動かすことがある(C++ の弾にしない)
	EnemyShooter.spawn_bullets(DifficultyTuning.calibrated_copy(p), 0, angle, from, get_tree().current_scene, p.bullet_scene)
	EnemyShooter.force_nodes = false

## 弾幕を k 倍速にする: 速さは k 倍、加速は k² 倍、時間は 1/k 倍(同じ軌道を速くたどる)。作ったばかりの弾幕に1回だけかける
func _quicken(p : ShotPattern, k : float) -> void:
	p.bullet_speed *= k
	p.bullet_accel *= k * k
	for i in p.motion.size():
		var step := p.motion[i]
		# 止まったまま待つ区間(1-2 の 6F など)は、長さを変えない
		var waiting := i > 0 and step.change_speed and step.target_speed == 0.0 and p.motion[i - 1].target_speed == 0.0
		if not waiting:
			step.duration /= k
			step.angular_velocity *= k
		step.target_speed *= k
	if p.split_pattern:
		p.split_time /= k
		_quicken(p.split_pattern, k)

## 全方位の輪。偶数番の弾はそのままの角度、奇数番の弾は ±ring_jitter_deg 度の間でばらつかせる
func _ring_jitter(scene : PackedScene, speed : float, count : int, base : float, from : Vector2) -> void:
	for i in count:
		var angle := base + TAU * i / count
		if i % 2 == 1:
			angle += deg_to_rad(_rng.randf_range(-ring_jitter_deg, ring_jitter_deg))
		_shoot(_pattern(scene, speed), angle, from)

## 1-1 のピンク弾: 勢いよく出て今の速さで飛び、途中から遅くなる
func _pink(speed : float) -> ShotPattern:
	# _shoot で k 倍速にするので、秒数は先に k 倍しておく
	var k := bullet_speed_scale * form1_speed_scale
	# Motion を持つ弾には撃ち出しの勢いが付かないので、ここで同じ形を作る
	var boost := EnemyBullet.LAUNCH_BOOST if EnemyBullet.launch_easing else 1.0
	var p := _pattern(OVAL_PINK, speed * boost)
	var motion : Array[BulletStep] = [
		_step(EnemyBullet.LAUNCH_TIME * k, speed),
		_step(maxf(pink_slow_after - EnemyBullet.LAUNCH_TIME, 0.0) * k, -1.0),
		_step(0.3 * k, speed * pink_slow_to, Tween.TRANS_SINE, Tween.EASE_IN_OUT)]
	p.motion = motion
	return p

# ---------------------------------------------------------------- 第1形態

func _run_form1() -> void:
	var at := _boss.global_position
	var center_x := CameraView.visible_rect(_boss).get_center().x
	match _attack:
		0: # 1-1(470F): ランダムに揺れながら、狙いのばらまき + 止まってから青針を撃つ弾
			_follow = 0.045
			if _every(40, 1):
				_target = Vector2(center_x + _rng.randf_range(-95, 95), _rng.randf_range(115, 195))
			if _every(_gap(4)):
				for i in _ways(pink_per_shot):
					_shoot(_pink(_rng.randf_range(135, 290) * pink_speed_scale), _aim(at) + deg_to_rad(_rng.randf_range(-pink_spread_deg, pink_spread_deg)), at)
			if _every(_gap(46), 20):
				for i in _ways(6):
					var seed_shot := _pattern(BALL_BLUE, _rng.randf_range(560, 850))
					var motion : Array[BulletStep] = [_step(0.75, 0.0, Tween.TRANS_CUBIC)]
					seed_shot.bullet_scale = SMALL_BALL
					seed_shot.motion = motion
					seed_shot.split_time = 1.0
					var needle := _pattern(NEEDLE, 270.0, 1, 0.0, _rng.randi_range(2, 4), 0.14)
					seed_shot.split_pattern = needle
					_shoot(seed_shot, _rng.randf() * TAU, at)
			if _every(_gap(120), 70): # 左右の翼から交互に、鞭
				var side := 1.0 if (_frame / _gap(120)) % 2 == 0 else -1.0
				_crack_whip(Vector2(side * 105.0, 5.0), side)
			if _frame >= 470:
				_next_attack(1)
		1: # 1-2: 高速の円運動 + 自機中心の5way青針を2F間隔で連射(減速して停止 → 6F → 再加速)。5セット
			_follow = 0.2
			var turn := TAU * _frame / 84.0
			_target = Vector2(center_x, 165) + Vector2(sin(turn) * 105.0, -cos(turn) * 52.0 + 10.0)
			var set_length := 24 + maxi(roundi(needle_set_pause * GAPS[_level]), 2)
			var inside := (_frame - 1) % set_length
			if inside < 24 and inside % 2 == 0:
				var needle := _pattern(NEEDLE, 400.0, _ways(5), 52.0)
				var motion : Array[BulletStep] = [_step(0.4, 0.0), _step(0.1, 0.0), _step(0.5, 420.0, Tween.TRANS_CUBIC, Tween.EASE_IN)]
				needle.motion = motion
				_shoot(needle, _aim(at) + deg_to_rad(_rng.randf_range(-3, 3)), at)
			if _frame >= set_length * 5:
				_next_attack(4)
		2: # 1-3(280F): 青楕円の16way 2層(半ピッチずらした壁)→ 32way の小楕円リング
			_follow = 0.07
			_target = Vector2(center_x, 150)
			var base := PI / 2.0
			for wave in 13:
				var start := 12 + wave * 10
				var pitch := TAU / _ways(16)
				if _frame == start:
					base = _aim(at) + _rng.randf_range(-0.1, 0.1)
					_ring_jitter(OVAL, 175.0, _ways(16), base, at)
					_ring_jitter(OVAL, 175.0, _ways(16), base + pitch * 0.5, at)
				elif _frame == start + 2:
					_ring_jitter(OVAL, 175.0, _ways(16), _aim(at) + pitch * 0.25, at)
			if _frame >= 140 and _frame < 270 and _every(_gap(6), 140):
				var n := _ways(32)
				var half := TAU / n * 0.5 * ((_frame - 140) / _gap(6) % 2)
				_ring_jitter(OVAL_SMALL, 160.0, n, PI / 2.0 + half, at)
			if _frame >= 280:
				_next_attack(3)
		3: # 1-4(320F): 4方向対称の3種類。波(80F)ごとに回る向きを入れ替える
			var inside := (_frame - 1) % 80
			if inside == 0:
				_spin_sign = -_spin_sign
			_spin_angle += deg_to_rad(1.6) * _spin_sign
			if inside < 64:
				if inside % _gap(4) == 0: # 赤米の回転螺旋
					_shoot(_pattern(RICE, 190.0, 4, 360.0), _spin_angle * 1.7, at)
				if inside % _gap(12) == 3 % _gap(12): # 横に曲がる赤玉
					var curve := _pattern(BALL_RED, 140.0, 4, 360.0)
					var bend := _step(1.4, -1.0)
					bend.angular_velocity = 58.0 * _spin_sign
					var motion : Array[BulletStep] = [bend]
					curve.motion = motion
					curve.bullet_scale = SMALL_BALL
					_shoot(curve, -_spin_angle + PI / 4.0, at)
				if inside % _gap(11) == 6 % _gap(11): # 2速度の赤玉の、8腕の風車
					var mill := _pattern(BALL_RED, 128.0, 8, 360.0, 2, 0.45)
					mill.bullet_scale = SMALL_BALL
					_shoot(mill, _spin_angle * 0.55 + PI / 8.0, at)
			if _frame >= 320:
				_next_attack(0)
		4: # 1-5(360F): Exo Mech の砲腕。4つの砲口が順に照準レーザー → 最後は4本で檻。合間にはじけるプラズマ
			_follow = 0.06
			_target = Vector2(center_x, 140)
			_run_cannons(_frame, at)
			if _frame >= 360:
				_next_attack(5)
		5: # 1-6(670F): ビット4機。左右の2機は上下に往復しながら、十字レーザー(+ と × が交互)。残り2機は左右に往復して上下へ撃つ
			_follow = 0.06
			_target = Vector2(center_x, 140)
			_run_cross(_frame, at)
			if _frame >= CROSS_LENGTH:
				_clear_cross()
				_next_attack(2)

# ---------------------------------------------------------------- 第2形態

func _spawn_clones() -> void:
	var parent := _boss.get_parent()
	for i in clone_count:
		var clone := CLONE.instantiate() as Enemy
		clone.visible = false
		clone.set_meta(&"no_rage", true)
		parent.add_child.call_deferred(clone)
		clone.global_position = _boss.global_position
		_clones.append({"node": clone, "index": i})
	_orbit = 0.0
	_orbit_speed = 0.0
	_orbit_goal = 32.0
	_orbit_change = 170

func _remove_clones() -> void:
	for entry in _clones:
		var clone = entry["node"]
		if is_instance_valid(clone) and not clone._is_dead:
			clone.queue_free()
	_clones.clear()

func _run_form2() -> void:
	var view := CameraView.visible_rect(_boss)
	var center := view.get_center()
	# 本体はまず画面の中央へ行ってビットを撃ち出し、そのあと上へ移る(その先はほとんど動かない)
	_follow = 0.03
	var height := view.position.y + view.size.y * form2_height if _frame >= form2_rise_after else center.y
	_target = Vector2(center.x + sin(_frame / 150.0) * 14.0, height)
	# 周回の速さは変わり、止まったり逆回転したりする
	_orbit_change -= 1
	if _orbit_change <= 0:
		_orbit_change = _rng.randi_range(110, 220)
		var goals : Array[float] = [34.0, 58.0, 0.0, -42.0, -26.0, 22.0]
		_orbit_goal = goals[_rng.randi() % goals.size()]
	_orbit_speed = move_toward(_orbit_speed, _orbit_goal, 0.9)
	_orbit += deg_to_rad(_orbit_speed) / 60.0
	var player := _player()
	var period := _gap(46)
	for entry in _clones:
		var clone = entry["node"]
		if not is_instance_valid(clone) or not clone.is_inside_tree() or clone._is_dead:
			continue
		var i : int = entry["index"]
		var angle := _orbit + TAU * i / clone_count
		var spot := center + Vector2(cos(angle) * orbit_radius.x, sin(angle) * orbit_radius.y)
		# 本体が1機ずつ撃ち出して、回りながら軌道に乗る
		var launch := clampf((_frame - i * LAUNCH_EVERY) / float(LAUNCH_TIME), 0.0, 1.0)
		var out := 1.0 - pow(1.0 - launch, 3.0)
		clone.visible = launch > 0.0
		clone.hurtbox.monitoring = launch >= 1.0
		clone.hurtbox.monitorable = launch >= 1.0
		clone.global_position = _boss.global_position.lerp(spot, out)
		# 下側では砲口が上、上側では下を向く
		var below := spot.y > center.y
		var sprite : Sprite2D = clone.get_node("Sprite2D")
		if launch < 1.0:
			sprite.rotation = (spot - _boss.global_position).angle() + PI / 2.0 + (1.0 - out) * TAU * 2.0
		else:
			sprite.rotation = rotate_toward(sprite.rotation, 0.0 if below else PI, 0.14)
		if launch < 1.0:
			continue
		var dir := -PI / 2.0 if below else PI / 2.0
		var from : Vector2 = clone.global_position + Vector2.from_angle(dir) * 36.0
		# 画面の外にいる間と、自機のすぐそばでは撃たない
		var blocked : bool = not view.grow(-6.0).has_point(from) \
				or (player != null and player.global_position.distance_to(from) < safe_distance)
		# 青楕円の列と、赤米の 3way を交互に
		if (_frame + i * 7) % period == 0:
			if ((_frame + i * 7) / period + i) % 2 == 0:
				entry["line_left"] = maxi(roundi(bit_line_count * BIT_LINE[_level]), 2)
				entry["line_wait"] = 0
			elif not blocked:
				_shoot(_pattern(RICE, 145.0, 3, bit_fan_spread), dir, from)
		# 青楕円は1発ずつ撃つ。ビットが回りながら撃つので、動いているぶん列がずれて並ぶ
		if entry.get("line_left", 0) > 0:
			if entry["line_wait"] <= 0:
				entry["line_left"] -= 1
				entry["line_wait"] = bit_line_every
				if not blocked:
					_shoot(_pattern(OVAL, 170.0), dir + deg_to_rad(bit_line_tilt), from)
			entry["line_wait"] -= 1
	# 双子(Exo Twins): 向かい合う2機のビットが、予告のあと自機を挟んで撃つ
	if _frame >= 300 and _every(_gap(250), 300):
		_twin_lasers(view)
	# 本体は、左右同時の鞭
	if _frame >= 420 and _every(_gap(170), 420):
		for side : float in [-1.0, 1.0]:
			_crack_whip(Vector2(side * 105.0, 5.0), side)
	# 約10秒後から: 本体の、左右対称の「止まってから自機狙い」になる赤火弾
	if _frame >= 600 and _every(_gap(100), 600):
		var offset := deg_to_rad(_rng.randf_range(-6, 6))
		var turn := _rng.randf_range(-7, 7)
		for k in range(1, _ways(6) + 1):
			for side : float in [-1.0, 1.0]:
				var fire := _pattern(FIRE, 470.0, 1, 0.0, 2, 0.22)
				fire.bullet_scale = 1.25
				var motion : Array[BulletStep] = [_step(0.7, 0.0), _step(0.35, 0.0),
						_step(0.55, 290.0, Tween.TRANS_CUBIC, Tween.EASE_IN, BulletStep.TurnMode.AIM_PLAYER, turn * side)]
				fire.motion = motion
				_shoot(fire, PI / 2.0 + side * (deg_to_rad(17.0 * k - 6.0) + offset), _boss.global_position)

# ---------------------------------------------------------------- 第3形態
# 参考スクリプト(東方弾幕風の「ドゥーム」第3段階)の数値を、この画面に直して使う。
# 向こうの遊ぶ範囲は 354x472px で、こちらと同じ縦横比。長さは 1.2655 倍、速さは px/F → px/s、加速は px/F² → px/s²。

const SRC_SCALE := 448.0 / 354.0
const SRC_SPEED := SRC_SCALE * 60.0
const SRC_ACCEL := SRC_SCALE * 3600.0
## 難易度(EASY / NORMAL / HARD / ANOTHER)に対応する、参考側の難易度(0 EASY / 1 NORMAL / 2 HARD / 3 LUNATIC)
const SRC_LEVEL : Array[int] = [0, 1, 2, 3]
## 3-1: 5波を撃ち始める時刻(間隔 93 → 67 → 41 → 39F)、各波の連射数、連射の間隔(F)
const GEAR_WAVES : Array[int] = [0, 93, 160, 201, 240]
const GEAR_VOLLEYS : Array[int] = [18, 12, 6, 6, 6]
const GEAR_VOLLEY_EVERY := 4
const GEAR_LENGTH := 360
## 3-2: 回転が逆になるのにかける時間(F)と、赤が撃ち始めるまでの遅れ(F)
const REVERSE_TIME := 208
const RED_DELAY := 80

func _src() -> int:
	return SRC_LEVEL[_level]

## 参考側の数値のまま撃つ弾幕(難易度の倍率はかけない)。速さと加速は px/s、px/s²
func _exact(scene : PackedScene, speed : float, accel := 0.0) -> ShotPattern:
	var p := _pattern(scene, speed / SPEEDS[_level])
	# 0 だと撃ち出しの勢いがついて軌道がずれるので、ごく小さい値を入れておく
	p.bullet_accel = accel if accel != 0.0 else 0.01
	return p

func _start_form3() -> void:
	_waves.clear()
	_arms.clear()
	_cycle = 0
	_rage = -1
	_since_rage = RAGE_EVERY - RAGE_FIRST
	_sway = [_new_sway(5.0, 6.0, 1.0, 1.8), _new_sway(7.0, 8.0, 0.8, 1.2)]

## 本体の小刻みな揺れ(1軸ぶん)
func _new_sway(turn_min : float, turn_max : float, speed_min : float, speed_max : float) -> Dictionary:
	return {"phase": _rng.randf() * TAU, "turn": deg_to_rad(_rng.randf_range(turn_min, turn_max)),
			"speed": _rng.randf_range(speed_min, speed_max), "min": speed_min, "max": speed_max, "change": 150}

func _sway_step(sway : Dictionary, offset : float, limit : float) -> float:
	sway["change"] -= 1
	if sway["change"] <= 0:
		sway["change"] = _rng.randi_range(120, 200)
		sway["speed"] = _rng.randf_range(sway["min"], sway["max"])
		sway["turn"] = absf(sway["turn"]) * (1.0 if _rng.randf() < 0.5 else -1.0)
	sway["phase"] += sway["turn"]
	var move : float = sway["speed"] * sin(sway["phase"]) * SRC_SCALE
	# 端まで来たら、中央へ戻る
	if absf(offset) > limit:
		move -= signf(offset) * 1.4
	return move

func _run_form3() -> void:
	var view := CameraView.visible_rect(_boss)
	var home := Vector2(view.get_center().x, view.position.y + 100.0 * SRC_SCALE + 30.0)
	if _frame < 60:
		_follow = 0.07
		_target = home
		return
	var at := _boss.global_position
	_follow = 1.0
	_target = at + Vector2(_sway_step(_sway[0], at.x - home.x, 50.0 * SRC_SCALE),
			_sway_step(_sway[1], at.y - home.y, 34.0))
	if _rage >= 0:
		_run_rage(_rage, at, view)
		_rage += 1
		if _rage >= RAGE_LENGTH:
			_rage = -1
			_since_rage = 0
		return
	# 歯車(3-1) → 火蜂の洗濯機 → レーザー格子 → 櫛の螺旋(3-2) をくり返す。攻撃の切れ目で、ときどき発狂(壁の針)が割り込む
	var time := _cycle % (GEAR_LENGTH + BEE_LENGTH + GRID_LENGTH + COMB_LENGTH)
	if _since_rage >= RAGE_EVERY and time in [0, GEAR_LENGTH, GEAR_LENGTH + BEE_LENGTH, GEAR_LENGTH + BEE_LENGTH + GRID_LENGTH]:
		_rage = 0
		return
	_cycle += 1
	_since_rage += 1
	if time < GEAR_LENGTH:
		if time == 0:
			_waves.clear()
			_arms.clear()
			_carriers.clear()
		_run_gear(time, at)
		return
	time -= GEAR_LENGTH
	if time < BEE_LENGTH:
		_run_bee(time, at)
		return
	time -= BEE_LENGTH
	if time < GRID_LENGTH:
		_run_grid(time, view)
		return
	_run_comb(time - GRID_LENGTH, at, view)

## 3-1: 玉の輪を連射する波が5つ。弾は 40F で止まり、40°曲がって加速する(波ごとに曲がる向きが逆)
func _run_gear(time : int, at : Vector2) -> void:
	var src := _src()
	var wave := GEAR_WAVES.find(time)
	if wave >= 0:
		if wave == 0:
			_gear_sign = 1.0 if _rng.randf() < 0.5 else -1.0
		var v_min : float = [5.0, 6.0, 6.5, 7.0][src] * 0.9
		_waves.append({"age": 0, "left": GEAR_VOLLEYS[wave], "sign": _gear_sign, "angle": _rng.randf() * TAU,
				"speed": _rng.randf_range(v_min, v_min + 0.45), "scene": BALL_BLUE if wave % 2 == 0 else BALL_RED})
		_gear_sign = -_gear_sign
	var way : int = [8, 10, 12, 14][src]
	var accel : float = [0.08, 0.16, 0.18, 0.20][src] * SRC_ACCEL
	for w in _waves:
		if w["left"] <= 0:
			continue
		if w["age"] % GEAR_VOLLEY_EVERY == 0:
			w["left"] -= 1
			for k in way:
				var angle : float = w["angle"]
				var ball := _exact(w["scene"], w["speed"] * SRC_SPEED)
				var stop := _step(40.0 / 60.0, 0.0, Tween.TRANS_LINEAR)
				var go := _step(1.2, 0.0, Tween.TRANS_LINEAR, Tween.EASE_IN, BulletStep.TurnMode.ADD, 40.0 * w["sign"])
				go.target_speed = accel * 1.2
				var motion : Array[BulletStep] = [stop, go]
				ball.motion = motion
				_shoot(ball, angle, at + Vector2.from_angle(angle) * 25.0 * SRC_SCALE)
				w["angle"] += TAU / way
			w["angle"] -= TAU / way * 0.333 * w["sign"]
		w["age"] += 1

## 3-2: 青と赤の2組の回る発射点から玉を撃ち、玉は進みながら直角に米を撒き続ける(櫛のような螺旋)
func _new_arm(blue : bool, sign_ : float) -> Dictionary:
	return {"blue": blue, "angle": _rng.randf() * TAU, "count": 0, "time": 0,
			"turn": deg_to_rad(5.7 if blue else -9.789) * sign_,
			"shed_angle": (-PI / 2.0 if blue else PI / 2.0) * sign_,
			"wait": _reverse_wait(), "reversing": 0, "turn_add": 0.0, "shed_add": 0.0}

func _reverse_wait() -> int:
	return 1050 + 200 * _rng.randi_range(0, 3)

func _run_comb(time : int, at : Vector2, view : Rect2) -> void:
	var src := _src()
	if time == 0:
		_arm_sign = 1.0 if _rng.randf() < 0.5 else -1.0
		_arms.append(_new_arm(true, _arm_sign))
	elif time == RED_DELAY:
		_arms.append(_new_arm(false, _arm_sign))
	var every : int = [26, 13, 13, 13][src]
	for arm in _arms:
		# ときどき、208F かけて回転が逆になる
		if arm["reversing"] > 0:
			arm["reversing"] -= 1
			arm["turn"] += arm["turn_add"]
			arm["shed_angle"] += arm["shed_add"]
			if arm["reversing"] == 0:
				arm["wait"] = _reverse_wait()
		else:
			arm["wait"] -= 1
			if arm["wait"] <= 0:
				arm["reversing"] = REVERSE_TIME
				arm["turn_add"] = -2.0 * arm["turn"] / REVERSE_TIME
				arm["shed_add"] = -2.0 * arm["shed_angle"] / REVERSE_TIME
		if arm["time"] % every == 0:
			# 最初の13発は1方向、そのあとは向かい合う2方向
			for k in (1 if arm["count"] < 13 else 2):
				_shoot_carrier(arm, arm["angle"] + PI * k, at)
			arm["count"] += 1
			arm["angle"] += arm["turn"]
		arm["time"] += 1
	_run_carriers(view)

func _shoot_carrier(arm : Dictionary, angle : float, at : Vector2) -> void:
	var src := _src()
	var blue : bool = arm["blue"]
	var speed : float = ([4.1, 6.2, 6.2, 6.2] if blue else [3.5, 5.3, 5.3, 5.3])[src]
	var from := at + Vector2.from_angle(angle) * 27.0 * SRC_SCALE + Vector2(0, 11.0 * SRC_SCALE)
	var before := get_tree().get_node_count_in_group("enemy_bullet")
	_shoot(_exact(BALL_BLUE if blue else BALL_RED, speed * SRC_SPEED), angle, from)
	var bullets := get_tree().get_nodes_in_group("enemy_bullet")
	if bullets.size() > before:
		var shed : int = ([13, 6, 5, 3] if blue else [15, 8, 6, 4])[src]
		_carriers.append({"node": bullets[bullets.size() - 1], "angle": angle + arm["shed_angle"], "age": 0,
				"every": maxi(roundi(shed / bullet_speed_scale), 2), "blue": blue})

func _run_carriers(view : Rect2) -> void:
	var accel : float = [0.07, 0.09469, 0.09469, 0.09469][_src()] * SRC_ACCEL
	for i in range(_carriers.size() - 1, -1, -1):
		var carrier := _carriers[i]
		var bullet = carrier["node"]
		# 画面の外へ出た・焼かれた・返された玉は、もう撒かない
		if not is_instance_valid(bullet) or bullet.is_queued_for_deletion() or bullet.get("_state") != 0 \
				or not view.has_point(bullet.global_position):
			_carriers.remove_at(i)
			continue
		if carrier["age"] % carrier["every"] == 0:
			var rice : PackedScene = RICE_BLUE if carrier["blue"] else RICE
			_shoot(_exact(rice, 1.45679 * SRC_SPEED, accel), carrier["angle"], bullet.global_position)
		carrier["age"] += 1

# ---------------------------------------------------------------- アレンジ: ウィップ弾・火蜂・Exo Mech

## 第3形態の、足した攻撃の長さ(F)
const BEE_LENGTH := 540
const GRID_LENGTH := 330
const COMB_LENGTH := 900
## 鞭1本の弾の数(難易度で減る)と、振り始めの角度(自機の向きから。度)
const WHIP_BULLETS := 20
const WHIP_SWING := 52.0
const LASER_RED := Color(1.0, 0.28, 0.18)
const LASER_GREEN := Color(0.3, 1.0, 0.65)

## 撃っている途中の鞭と、出しているレーザー({node, left(F)})
var _whips : Array[Dictionary] = []
var _beams : Array[Dictionary] = []
var _bee_angle : float = 0.0

## 足した攻撃の弾は、書いた速さのまま撃つ(形態ごとの速さの倍率をかけない)
## nodes: オフなら、軽い C++ の弾にしてよい(出した弾を、あとで動かさないとき)
func _shoot_raw(p : ShotPattern, angle : float, from : Vector2, nodes := true) -> void:
	if EnemyShooter.is_holding_fire():
		return
	EnemyShooter.force_nodes = nodes # 出した弾のノードを、あとで受け取って動かすことがある(C++ の弾にしない)
	EnemyShooter.spawn_bullets(DifficultyTuning.calibrated_copy(p), 0, angle, from, get_tree().current_scene, p.bullet_scene)
	EnemyShooter.force_nodes = false

## ウィップ弾: 本体から offset の位置から、side の側に振りかぶって、自機へ振り下ろす
func _crack_whip(offset : Vector2, side : float) -> void:
	_whips.append({"offset": offset, "side": side, "i": 0, "wait": 0, "aim": _aim(_boss.global_position + offset),
			"count": maxi(roundi(WHIP_BULLETS * WAYS[_level]), 9)})

func _run_whips() -> void:
	for n in range(_whips.size() - 1, -1, -1):
		var whip := _whips[n]
		if whip["wait"] > 0:
			whip["wait"] -= 1
			continue
		whip["wait"] = 1
		var count : int = whip["count"]
		var t : float = whip["i"] / float(count - 1)
		var from : Vector2 = _boss.global_position + whip["offset"]
		# 後の弾ほど速く、向きは自機へ寄っていくので、列がしなって先端が追い越してくる
		var angle : float = whip["aim"] + whip["side"] * deg_to_rad(lerpf(WHIP_SWING, -4.0, 1.0 - pow(1.0 - t, 2.0)))
		_shoot_raw(_pattern(NEEDLE, lerpf(150.0, 500.0, t)), angle, from)
		whip["i"] += 1
		if whip["i"] >= count:
			var tip := _pattern(BALL_RED, 520.0, 3, 9.0) # 鞭の先
			tip.bullet_scale = SMALL_BALL
			_shoot_raw(tip, angle, from)
			_whips.remove_at(n)

## 火蜂の「洗濯機」: 左右の発射点が逆向きに回り、回る向きがゆっくり入れ替わって、弾の列が網のように重なる
func _run_bee(time : int, at : Vector2) -> void:
	if time == 0:
		_bee_angle = 0.0
	if time >= BEE_LENGTH - 110:
		return # 弾が抜けるのを待つ
	_bee_angle += deg_to_rad(4.6) * cos(TAU * time / 260.0)
	if time % _gap(6) == 0:
		var ways := _ways(7)
		for side : float in [-1.0, 1.0]:
			var from := at + Vector2(side * 62.0, 18.0)
			var scene : PackedScene = OVAL_PINK if side < 0.0 else OVAL
			for k in ways:
				_shoot_raw(_pattern(scene, 175.0), PI / 2.0 + side * _bee_angle + TAU * k / ways, from)
	# 上に、遅い大玉の輪を重ねる
	if time % _gap(52) == 26 % _gap(52):
		var ring := _pattern(BALL_RED, 105.0, _ways(18), 360.0)
		ring.bullet_scale = SMALL_BALL
		_shoot_raw(ring, _aim(at), at)
	if time >= 150 and time % 120 == 30:
		var side := 1.0 if (time / 120) % 2 == 0 else -1.0
		_crack_whip(Vector2(side * 130.0, -10.0), side)

## 予告の線のあとに撃つレーザー。angle はラジアン。sweep(度)があれば、撃ちながら回る(正で時計回り)
func _laser(from : Vector2, angle : float, warn : float, fire : float, width : float, color : Color, sweep := 0.0) -> void:
	if EnemyShooter.is_holding_fire():
		return
	var beam := BeamShooter.new()
	beam.autostart = false
	beam.top_level = true
	beam.start_angle_deg = rad_to_deg(angle)
	beam.sweep_deg = absf(sweep)
	beam.clockwise = sweep >= 0.0
	beam.length = 1000.0
	beam.width = width
	beam.warn_time = warn
	beam.fire_time = fire
	beam.color = color
	_boss.add_child(beam)
	beam.global_position = from
	beam.start_beam()
	_beams.append({"node": beam, "left": ceili((warn + fire) * 60.0) + 8})

func _run_beams() -> void:
	for n in range(_beams.size() - 1, -1, -1):
		_beams[n]["left"] -= 1
		if _beams[n]["left"] <= 0:
			if is_instance_valid(_beams[n]["node"]):
				_beams[n]["node"].queue_free()
			_beams.remove_at(n)

func _clear_arrange() -> void:
	_whips.clear()
	_clear_cross()
	for entry in _beams:
		if is_instance_valid(entry["node"]):
			entry["node"].stop_beam()
			entry["node"].queue_free()
	_beams.clear()

## 砲腕の位置(本体から)
const CANNONS : Array[Vector2] = [Vector2(-140, -5), Vector2(140, -5), Vector2(-72, 58), Vector2(72, 58)]

func _run_cannons(frame : int, at : Vector2) -> void:
	var warn : float = [1.05, 0.95, 0.85, 0.75][_level]
	# 順に1本ずつ、そのときの自機を狙う
	for i in 4:
		if frame == 20 + i * 36:
			var from := at + CANNONS[i]
			_laser(from, _aim(from), warn, 0.3, 15.0, LASER_RED if i < 2 else LASER_GREEN)
	# 4本同時: 自機の左右を塞ぐ檻(狙われた所に留まれば当たらない)
	if frame == 230:
		var offsets : Array[float] = [-9.0, 9.0, 20.0, -20.0]
		var aim := _aim(at)
		for i in 4:
			var from := at + CANNONS[i]
			var to := at + Vector2.from_angle(aim) * 480.0
			_laser(from, (to - from).angle() + deg_to_rad(offsets[i]), warn + 0.2, 0.8, 17.0, LASER_RED if i < 2 else LASER_GREEN)
	# プラズマ: 飛んで、ゆるんで、輪にはじける
	if frame % _gap(40) == 10 % _gap(40) and frame < 300:
		var from := at + CANNONS[(frame / _gap(40)) % 4]
		var plasma := _pattern(BALL_BLUE, 230.0)
		var motion : Array[BulletStep] = [_step(0.85, 40.0)]
		plasma.motion = motion
		plasma.split_time = 0.95
		plasma.split_pattern = _pattern(RICE_BLUE, 130.0, _ways(12), 360.0)
		_shoot_raw(plasma, _aim(from) + deg_to_rad(_rng.randf_range(-28.0, 28.0)), from)

## 双子: 画面の中の、左端と右端にいるビット2機から、自機を挟むようにレーザー
func _twin_lasers(view : Rect2) -> void:
	var left : Node2D = null
	var right : Node2D = null
	var player := _player()
	for entry in _clones:
		var clone = entry["node"]
		if not is_instance_valid(clone) or not clone.visible or not view.grow(-12.0).has_point(clone.global_position):
			continue
		if player and player.global_position.distance_to(clone.global_position) < 160.0:
			continue # 近すぎるビットからは撃たない
		if left == null or clone.global_position.x < left.global_position.x:
			left = clone
		if right == null or clone.global_position.x > right.global_position.x:
			right = clone
	var warn : float = [1.2, 1.05, 0.95, 0.85][_level]
	if left:
		_laser(left.global_position, _aim(left.global_position) + deg_to_rad(5.0), warn, 0.35, 15.0, LASER_RED)
	if right and right != left:
		_laser(right.global_position, _aim(right.global_position) - deg_to_rad(5.0), warn, 0.35, 15.0, LASER_GREEN)

## レーザー格子: 縦の列を2回(2回目は半分ずらす)→ 両端から内へ閉じる2本。合間に鞭
func _run_grid(time : int, view : Rect2) -> void:
	var warn : float = [1.25, 1.1, 1.0, 0.9][_level]
	var columns : int = [3, 4, 5, 5][_level]
	var pitch := view.size.x / columns
	for round_i in 2:
		if time == 10 + round_i * 90:
			for k in columns + round_i:
				var x := view.position.x + pitch * (k + 0.5 - 0.5 * round_i)
				x = clampf(x, view.position.x + 6.0, view.end.x - 6.0)
				_laser(Vector2(x, view.position.y + 4.0), PI / 2.0, warn, 0.4, 16.0, LASER_RED if round_i == 0 else LASER_GREEN)
	if time == 190:
		var y := view.position.y + 4.0
		_laser(Vector2(view.position.x + 6.0, y), PI / 2.0, warn, 1.3, 20.0, LASER_GREEN, -14.0)
		_laser(Vector2(view.end.x - 6.0, y), PI / 2.0, warn, 1.3, 20.0, LASER_RED, 14.0)
	if time == 70 or time == 160 or time == 270:
		var side := 1.0 if time == 160 else -1.0
		_crack_whip(Vector2(side * 105.0, 5.0), side)

# ---------------------------------------------------------------- 第3形態の発狂: 壁の針

## 左右の壁から針の列が何段も伸び、本体から青い棒の扇と桃の散弾が降る(怒首領蜂大復活のザツザ風。元は tools/gen/cave_dfk.py の side_walls)。
## 最初の発狂までと、発狂が終わってから次までの、ほかの攻撃を撃った時間(F)。次の攻撃の切れ目で始まる
const RAGE_FIRST := 700
const RAGE_EVERY := 1500
## 予告(波動と、壁ぎわの赤い帯) → 撃つ → 弾が抜けるのを待つ(F)
const RAGE_WARN := 70
const RAGE_FIRE := 450
const RAGE_LENGTH := RAGE_WARN + RAGE_FIRE + 90
const RAGE_NEEDLE := preload("res://GameScene/Bullet/E_Indigo_Slow.tscn")
const RAGE_BAR := preload("res://GameScene/Bullet/E_Blue_Cian.tscn")
const RAGE_PINK := preload("res://GameScene/Bullet/E_Magenta_Aim.tscn")
## 難易度の配列は EASY / NORMAL / HARD / ANOTHER の順。速さの倍率、壁の段の数・1列の弾の数・撃つ間隔(F)
const RAGE_SPEED : Array[float] = [0.6, 0.75, 0.85, 0.95]
const RAGE_LANES : Array[int] = [5, 7, 9, 11]
const RAGE_LINE : Array[int] = [3, 4, 5, 5]
const RAGE_WALL_EVERY : Array[int] = [110, 84, 72, 64]
## 青い棒の扇: 棒の本数・1本の弾の数・間隔(F)。桃の散弾: 1回の弾の数・間隔(F)
const RAGE_BARS : Array[int] = [4, 6, 7, 8]
const RAGE_BAR_BULLETS : Array[int] = [3, 4, 5, 5]
const RAGE_BAR_EVERY : Array[int] = [30, 20, 16, 13]
const RAGE_PINK_COUNT : Array[int] = [1, 2, 2, 3]
const RAGE_PINK_EVERY : Array[int] = [14, 9, 7, 5]
## 自機がこの距離(px)より近い壁の段は、針を出さない(目の前に湧いて当たらないように)
const RAGE_SAFE := 45.0

## 第3形態の攻撃の進み・発狂の進み(-1 なら発狂していない)・前の発狂からの時間(F)
var _cycle : int = 0
var _rage : int = -1
var _since_rage : int = 0

## 発狂の弾。speed は難易度の倍率をかける前の速さ(px/秒)
func _rage_shot(scene : PackedScene, speed : float) -> ShotPattern:
	return _pattern(scene, speed * RAGE_SPEED[_level] / SPEEDS[_level])

func _run_rage(time : int, at : Vector2, view : Rect2) -> void:
	if time == 0:
		_waves.clear()
		_arms.clear()
		_carriers.clear()
		_whips.clear()
		EnemyBullet.vanish_all(get_tree(), at, 0.35, true)
		_DoomWave.spawn(_boss)
		for x : float in [view.position.x + 20.0, view.end.x - 20.0]:
			LaneWarning.spawn(_boss, x, 40.0, false, RAGE_WARN / 60.0)
		return
	var fire := time - RAGE_WARN
	if fire < 0 or fire >= RAGE_FIRE:
		return
	# 左右の壁の針: 右は半拍遅れて、互い違いに伸びる
	var every := RAGE_WALL_EVERY[_level]
	var player := _player()
	for side : float in [-1.0, 1.0]:
		var wall_time := fire - (27 if side > 0.0 else 0)
		if wall_time < 0 or wall_time % every != 0 or wall_time / every >= 6:
			continue
		var x := view.position.x + 2.0 if side < 0.0 else view.end.x - 2.0
		for k in RAGE_LANES[_level]:
			var from := Vector2(x, view.position.y + view.size.y * lerpf(0.06, 0.98, k / float(RAGE_LANES[_level] - 1)))
			if player and player.global_position.distance_to(from) < RAGE_SAFE:
				continue
			var needle := _rage_shot(RAGE_NEEDLE, 302.0)
			needle.line_count = RAGE_LINE[_level]
			needle.line_speed_ratio = 0.05
			_shoot_raw(needle, PI / 2.0 + side * deg_to_rad(84.0), from, false)
	if fire % RAGE_BAR_EVERY[_level] == 0:
		var swing := 9.0 * sin(TAU * (fire / RAGE_BAR_EVERY[_level]) / 18.0)
		for k in RAGE_BARS[_level]:
			var bar := _rage_shot(RAGE_BAR, 308.0)
			bar.bullet_count = RAGE_BAR_BULLETS[_level]
			bar.parallel_spacing = 11.0
			_shoot_raw(bar, PI / 2.0 + deg_to_rad(lerpf(-70.0, 70.0, k / float(RAGE_BARS[_level] - 1)) + swing), at, false)
	if fire % RAGE_PINK_EVERY[_level] == 0:
		for i in RAGE_PINK_COUNT[_level]:
			var pink := _rage_shot(RAGE_PINK, 269.0 * _rng.randf_range(0.85, 1.15))
			_shoot_raw(pink, PI / 2.0 + deg_to_rad(_rng.randf_range(-47.0, 47.0)), at, false)

# ---------------------------------------------------------------- 十字レーザーのビット

## 動きは「シンデレラアンバー」第1形態の、十字に青弾を撃つビットのまま。十字の弾をレーザーにしたもの。
## 撃っているあいだ向きは変わらず、撃つたびに縦横(+)と斜め(×)が入れ替わる。左右のビットは、いつも違う形。
## 難易度の配列は EASY / NORMAL / HARD / ANOTHER の順。EASY は左右のビットが1機ずつ交代で撃つ
const CROSS_LENGTH := 670
## 予告の時間・撃つ時間(秒)、レーザーの太さ、ビットの速さの倍率
const CROSS_WARN : Array[float] = [1.3, 1.1, 0.9, 0.75]
const CROSS_FIRE : Array[float] = [0.9, 1.1, 1.3, 1.45]
const CROSS_WIDTH : Array[float] = [10.0, 11.5, 13.0, 15.0]
const CROSS_PACE : Array[float] = [0.65, 0.8, 1.0, 1.2]
## HARD 以上の追加。レーザーが出た瞬間にビットから広がる輪の弾の数と、本体の自機狙いの扇の間隔(F)・弾の数(0 なら撃たない)
const CROSS_RING : Array[int] = [0, 0, 14, 18]
const CROSS_AIM_EVERY : Array[int] = [0, 0, 46, 36]
const CROSS_AIM_WAYS : Array[int] = [0, 0, 5, 7]
const CROSS_DEPLOY := 40
## 十字レーザーを撃ち始めるフレーム(予告 → 撃つ → 消える、を4回)
const CROSS_PULSES : Array[int] = [60, 210, 360, 510]
## ビットの絵は、本体(蝶の機体)の翼の部品で組む
const _BUTTERFLY := "res://Assets/EmeraldDoom/butterfly/"
const BIT_WINGS : Array[Texture2D] = [preload(_BUTTERFLY + "wing_up_l.png"), preload(_BUTTERFLY + "wing_up_r.png"),
		preload(_BUTTERFLY + "wing_low_l.png"), preload(_BUTTERFLY + "wing_low_r.png")]
## 上の翼の絵(400×400)の中の、付け根の位置
const BIT_WING_ROOT := Vector2(132.0, 138.0)
## ビットの速さ(元の画面 354 の幅で、1フレームあたりの px)。左・右の順。レーザーは弾より避けにくいので、元より遅くしてある
const CROSS_SPEEDS : Array[float] = [1.4, 1.65]
const CROSS_GUN_SPEED := 1.84

## {node, side(-1 左 / 1 右), dir(進む向き), speed, home(飛び出す先), beams(十字の4本。撃つだけのビットは空)}
var _cross_bits : Array[Dictionary] = []

func _spawn_cross_bits(at : Vector2, view : Rect2) -> void:
	_clear_cross()
	var unit := view.size.x / 354.0
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var beams : Array[BeamShooter] = []
		var node := _new_cross_bit(at)
		for k in 4:
			var beam := BeamShooter.new()
			beam.autostart = false
			beam.sweep_deg = 0.0
			beam.length = 1000.0
			beam.width = CROSS_WIDTH[_level]
			beam.warn_time = CROSS_WARN[_level]
			beam.fire_time = CROSS_FIRE[_level]
			beam.color = LASER_GREEN if i == 0 else LASER_RED
			node.add_child(beam)
			beams.append(beam)
		_cross_bits.append({"node": node, "side": side, "dir": -side, "speed": CROSS_SPEEDS[i] * CROSS_PACE[_level] * unit, "beams": beams,
				"home": Vector2(view.get_center().x + side * 130.0 * unit, view.position.y + view.size.y * (0.38 if i == 0 else 0.55))})
	for side : float in [-1.0, 1.0]:
		var none : Array[BeamShooter] = []
		_cross_bits.append({"node": _new_gun_bit(at), "side": side, "dir": side, "speed": CROSS_GUN_SPEED * CROSS_PACE[_level] * unit,
				"beams": none, "home": Vector2(view.get_center().x + side * 60.0 * unit, at.y + 45.0)})

## 十字のビット: 本体の上の翼4枚を、付け根を中心に放射状に並べて、真ん中に六角の炉心を置く。
## 翼の先が、次に撃つレーザーの向きを指す
func _new_cross_bit(at : Vector2) -> Node2D:
	var node := _new_bit_node(at)
	var blades := Node2D.new()
	blades.name = "Blades"
	node.add_child(blades)
	for flip : Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var wing := Sprite2D.new()
		wing.texture = BIT_WINGS[0]
		wing.centered = false
		wing.offset = -BIT_WING_ROOT
		wing.scale = flip * 0.25
		wing.position = flip * -3.0
		blades.add_child(wing)
	_add_core(node, 6, Vector2.ONE)
	return node

## 撃つだけのビット: 翼の刃を上下に1本ずつ立てた紡錘形の砲台。刃の先が、弾を撃つ向き(上下)。
## 真ん中は、本体の胸と同じ、ひし形の炉心
func _new_gun_bit(at : Vector2) -> Node2D:
	var node := _new_bit_node(at)
	for up : float in [1.0, -1.0]:
		for side : float in [1.0, -1.0]:
			# 斜めを向いた翼の絵を 45 度回して立て、横を細く絞る。左右を重ねて、1本の刃にする
			var blade := Node2D.new()
			blade.scale = Vector2(side * 0.52, up)
			var wing := Sprite2D.new()
			wing.texture = BIT_WINGS[0]
			wing.centered = false
			wing.offset = -BIT_WING_ROOT
			wing.rotation = PI / 4.0
			wing.scale = Vector2.ONE * 0.21
			blade.position = Vector2(side * 2.0, up * -5.0)
			blade.add_child(wing)
			node.add_child(blade)
	_add_core(node, 4, Vector2(0.8, 1.35))
	return node

## ビットの炉心: 暗い縁とオレンジの光を重ねた多角形(corners 角形を、stretch で縦横に伸ばす)
func _add_core(node : Node2D, corners : int, stretch : Vector2) -> void:
	for layer : Array in [[15.0, Color(0.13, 0.1, 0.13)], [12.0, Color(1.0, 0.45, 0.08)], [8.5, Color(0.2, 0.12, 0.14)], [6.0, Color(1.0, 0.72, 0.22)], [2.8, Color(1.0, 0.97, 0.85)]]:
		var core := Polygon2D.new()
		var points := PackedVector2Array()
		for k in corners:
			points.append(Vector2.from_angle(TAU * k / corners) * layer[0] * stretch)
		core.polygon = points
		core.color = layer[1]
		node.add_child(core)

func _new_bit_node(at : Vector2) -> Node2D:
	var node := Node2D.new()
	node.top_level = true
	node.z_as_relative = false
	node.z_index = 4
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_boss.add_child(node)
	node.global_position = at
	return node

func _run_cross(frame : int, at : Vector2) -> void:
	var view := CameraView.visible_rect(_boss)
	if frame == 1:
		_spawn_cross_bits(at, view)
	var unit := view.size.x / 354.0
	var pulse := CROSS_PULSES.find(frame) # このフレームで撃ち始めるなら、何回目か(違えば -1)
	for bit in _cross_bits:
		var node : Node2D = bit["node"]
		var beams : Array[BeamShooter] = bit["beams"]
		if frame <= CROSS_DEPLOY:
			node.global_position = at.lerp(bit["home"], sin(float(frame) / CROSS_DEPLOY * PI * 0.5))
		elif not beams.is_empty(): # 左右の2機: 上下に往復
			node.global_position.y += bit["dir"] * bit["speed"]
			if node.global_position.y < view.position.y + view.size.y * 0.12:
				bit["dir"] = 1.0
			elif node.global_position.y > view.position.y + view.size.y * 0.84:
				bit["dir"] = -1.0
		else: # 残りの2機: 左右に往復
			node.global_position.x += bit["dir"] * bit["speed"]
			if node.global_position.x > view.get_center().x + 165.0 * unit:
				bit["dir"] = -1.0
			elif node.global_position.x < view.get_center().x - 165.0 * unit:
				bit["dir"] = 1.0
		if not beams.is_empty():
			# 翼を、撃っている(次に撃つ)レーザーの向きに合わせて回す。翼の絵は斜めを向いているので、+ のときは 45 度ひねる
			var next := 0
			while next < CROSS_PULSES.size() - 1 and frame >= CROSS_PULSES[next] + roundi((CROSS_WARN[_level] + CROSS_FIRE[_level]) * 60.0):
				next += 1
			var slanted : bool = (next + (1 if bit["side"] > 0.0 else 0)) % 2 == 1
			var blades : Node2D = node.get_node("Blades")
			blades.rotation = rotate_toward(blades.rotation, 0.0 if slanted else PI / 4.0, 0.07)
		# レーザーが出た瞬間に、ビットから赤い輪の弾。線を避けた先でも、じっとしていられない
		if CROSS_RING[_level] > 0 and not beams.is_empty() and (frame - roundi(CROSS_WARN[_level] * 60.0)) in CROSS_PULSES:
			var ring := _pattern(BALL_RED, 125.0, CROSS_RING[_level], 360.0)
			ring.bullet_scale = SMALL_BALL
			_shoot_raw(ring, _aim(node.global_position), node.global_position)
		var my_turn : bool = _level > 0 or (pulse % 2 == 0) == (bit["side"] < 0.0)
		if pulse >= 0 and my_turn and not EnemyShooter.is_holding_fire():
			var tilt := 45.0 if (pulse + (1 if bit["side"] > 0.0 else 0)) % 2 == 1 else 0.0
			for k in beams.size():
				beams[k].start_angle_deg = tilt + 90.0 * k
				beams[k].start_beam()
		# 撃つだけのビット: 上下へ4連射(EASY は下だけ)
		if beams.is_empty() and frame > CROSS_DEPLOY and frame < CROSS_LENGTH - 60:
			var inside := frame % _gap(34)
			if inside < 16 and inside % 4 == 0:
				for up : float in ([1.0] if _level == 0 else [-1.0, 1.0]):
					_shoot_raw(_pattern(OVAL, 230.0), up * PI / 2.0, node.global_position + Vector2(0.0, up * 12.0))
	# 本体の、自機狙いの扇(HARD 以上)。レーザーのすき間の中で、細かく避けさせる
	var every := CROSS_AIM_EVERY[_level]
	if every > 0 and frame > CROSS_PULSES[0] and frame < CROSS_LENGTH - 60 and frame % every == 0:
		_shoot_raw(_pattern(RICE, 185.0, CROSS_AIM_WAYS[_level], 8.0 * (CROSS_AIM_WAYS[_level] - 1)), _aim(at), at)

func _clear_cross() -> void:
	for bit in _cross_bits:
		var node = bit["node"]
		if is_instance_valid(node):
			for beam in bit["beams"]:
				beam.stop_beam()
			node.queue_free()
	_cross_bits.clear()

# ---------------------------------------------------------------- 第3形態の守り

## ボム(このゲームではイグナイト)の発動中は、本体が無敵になる
func _set_guard(on : bool) -> void:
	if on == _guarding:
		return
	_guarding = on
	_boss.hurtbox.set_deferred("monitoring", not on)
	_boss.hurtbox.set_deferred("monitorable", not on)
	_boss.hp_component.damage_lock = on
	if _shield == null:
		_shield = Node2D.new()
		_shield.z_index = 4
		_shield.draw.connect(func() -> void:
			_shield.draw_circle(Vector2.ZERO, 95.0, Color(0.3, 1.0, 0.8, 0.14))
			_shield.draw_arc(Vector2.ZERO, 95.0, 0.0, TAU, 64, Color(0.7, 1.0, 0.9, 0.85), 2.5))
		_boss.add_child(_shield)
	_shield.visible = on
