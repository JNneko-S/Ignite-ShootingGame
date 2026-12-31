extends Node2D
class_name BirdcageStrike
## ラスボス第1形態の初手『鳥籠拘束 -バードストライク-』。
## marker_only パターン("fb_p1_1_birdcage_strike")の発火に合わせて自動で動き、
##   1) 自機の現在位置を中心に、ピンク残留弾の格子＋紫大玉の支柱で360°鳥籠を即座に形成
##   2) 鳥籠の内部へ交差翼撃(紅蓮)・収束羽槍(桃赤)・青羽スラッシュの苛烈な3連波を叩き込む
##   3) 後半は鳥籠がジワジワ収縮＋V字の翼撃波が貫通!
##      イグナイトで檻の残留弾を3発以上焼き破って脱出すると "BIRD STRIKE!" が炸裂する!

const TEX_PINK : PackedScene = preload("res://GameScene/Bullet/E_Pink_Medium.tscn")
const TEX_PURPLE : PackedScene = preload("res://GameScene/Bullet/E_Purple_Revenge.tscn")
const TEX_FLAMY : PackedScene = preload("res://GameScene/Bullet/E_medium_flamy.tscn")
const TEX_MAGENTA : PackedScene = preload("res://GameScene/Bullet/E_Magenta_Aim.tscn")
const TEX_BLUE : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")

@export var trigger_keyword : String = "birdcage_strike"

var _boss : Enemy
var _main : EnemyShooter
var _phase_idx : int = 0
var _active : bool = false
var _t : float = 0.0
var _center : Vector2 = Vector2(240, 440)
var _radius_x : float = 108.0
var _radius_y : float = 96.0
var _cage_bars : Array[Dictionary] = [] # {"b": EnemyBullet, "ang": float, "post": bool, "broken": bool}
var _broken_count : int = 0
var _bird_strike_popped : bool = false
var _wave_done : int = 0

const TOTAL_DUR := 5.0
const LOCK_TIME := 0.70
const SHRINK_START := 2.90
const CAGE_ARM_TIME := 0.45 # ボスから飛来して鳥籠を組む間は当たり判定を遅らせて理不尽被弾を防ぐ

func _ready() -> void:
	_boss = get_parent() as Enemy
	top_level = true
	z_index = 35
	if _boss == null:
		return
	_main = _boss.get_node_or_null("EnemyShooterComponent") as EnemyShooter
	if _main:
		_main.pattern_started.connect(_on_pattern_started)
	for c in _boss.get_children():
		if c is BossPhaseController:
			(c as BossPhaseController).phase_started.connect(func(idx : int) -> void:
				_phase_idx = idx
				if idx > 0 and _active:
					_cleanup_cage(true))
			break
	# 初手(第1形態開幕)は EnemyShooter._ready() の方が先に走るため、登場演出明けで即1回目を起動!
	if not RunConfig.second_round():
		_trigger_after_hold.call_deferred()

func _trigger_after_hold() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	while is_inside_tree() and (EnemyShooter.is_holding_fire() or (_main != null and _main.suppressed)):
		await get_tree().process_frame
	if not is_inside_tree() or _phase_idx > 0 or _active or _boss == null or not is_instance_valid(_boss) or _boss._is_dead or bool(_boss.get_meta(&"counter_spell", false)):
		return
	_begin()

func _on_pattern_started(pat : ShotPattern) -> void:
	if pat == null or not pat.resource_path.contains(trigger_keyword):
		return
	_trigger_after_hold()

func _tier() -> int:
	return clampi(DifficultyTuning.chosen(), 0, 3)

func _begin() -> void:
	_cleanup_cage(false)
	_active = true
	_t = 0.0
	_wave_done = 0
	_broken_count = 0
	_bird_strike_popped = false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var view := CameraView.visible_rect(_boss)
	var ppos := player.global_position if player else Vector2(240.0, 460.0)
	# 鳥籠が画面内に綺麗に収まる範囲へクランプしつつ、自機を確実に中心へ丸め込む!
	_center = Vector2(
		clampf(ppos.x, view.position.x + 116.0, view.end.x - 116.0),
		clampf(ppos.y - 16.0, view.position.y + 230.0, view.end.y - 108.0)
	)
	_radius_x = [128.0, 118.0, 108.0, 100.0][_tier()]
	_radius_y = [112.0, 104.0, 96.0, 88.0][_tier()]

func _physics_process(delta : float) -> void:
	if not _active:
		return
	if _boss == null or not is_instance_valid(_boss) or _boss._is_dead or bool(_boss.get_meta(&"counter_spell", false)):
		_cleanup_cage(true)
		return

	_t += delta

	# 0.70s: 鳥籠のピンク残留格子＋紫大玉の支柱をボス本体から展開!
	if _wave_done == 0 and _t >= LOCK_TIME:
		_wave_done = 1
		_build_birdcage()
		var cam := StageCamera.of(_boss)
		if cam:
			cam.shake(4.5, 0.22)

	# 1.25s: 第1波 — 左右肩から鳥籠をX字に切り裂く紅蓮の交差翼撃!
	if _wave_done == 1 and _t >= 1.25:
		_wave_done = 2
		_fire_cross_feathers()

	# 2.20s: 第2波 — 鳥籠内部へ叩き込む収束羽槍(桃赤)＋青羽スラッシュ!
	if _wave_done == 2 and _t >= 2.20:
		_wave_done = 3
		_fire_cage_lances()

	# 3.15s: 第3波 — 鳥籠収縮開始＋V字バードストライク翼撃波(イグナイトで籠を破って抜けろ!)
	if _wave_done == 3 and _t >= 3.15:
		_wave_done = 4
		_fire_birdstrike_dive()

	# 鳥籠の弾の位置を保持(後半はジワジワ収縮! イグナイトで反射・焼却された弾は即解放＆突破カウント!)
	var shrink := 1.0
	if _t > SHRINK_START:
		var u := clampf((_t - SHRINK_START) / (TOTAL_DUR - SHRINK_START), 0.0, 1.0)
		shrink = lerpf(1.0, 0.68, u)

	for d in _cage_bars:
		if bool(d["broken"]):
			continue
		var b_v : Variant = d["b"]
		if not is_instance_valid(b_v):
			d["broken"] = true
			_note_bar_broken()
			continue
		var b := b_v as EnemyBullet
		if not b.is_normal():
			# イグナイトで焼かれた or 鏡反射された! 制御を手放してボスへ飛ばさせる!
			d["broken"] = true
			_note_bar_broken()
			continue
		if not bool(d["armed"]):
			var arm_u := clampf((_t - LOCK_TIME) / CAGE_ARM_TIME, 0.0, 1.0)
			b.modulate.a = lerpf(0.35, 1.0, arm_u)
			if arm_u >= 1.0:
				d["armed"] = true
				b.monitoring = true
				b.monitorable = true
				b.modulate.a = 1.0
		var ang : float = float(d["ang"])
		var target := _center + Vector2(cos(ang) * _radius_x * shrink, sin(ang) * _radius_y * shrink)
		b.global_position = b.global_position.lerp(target, 1.0 - exp(-9.5 * delta))

	if _t >= TOTAL_DUR:
		_release_cage()
		_active = false
	queue_redraw()

func _note_bar_broken() -> void:
	_broken_count += 1
	if not _bird_strike_popped and _broken_count >= 3:
		_bird_strike_popped = true
		ScreenFlash.play(get_tree(), 0.25)

func _build_birdcage() -> void:
	var tier := _tier()
	var bar_count : int = [16, 20, 24, 28][tier]
	var post_step : int = maxi(bar_count / 6, 3)
	for i in bar_count:
		var ang := TAU * float(i) / float(bar_count) - PI * 0.5
		var is_post : bool = (i % post_step == 0)
		# 真上(i==1,2)の2本だけ通常ショットでも割れる「弱点バー」にして詰み防止＆戦略性アップ!
		var is_weak : bool = (i == 1 or i == bar_count - 1)
		var scene := TEX_PURPLE if is_post else TEX_PINK
		var b := _spawn_bullet(scene, _boss.global_position, Vector2.from_angle(ang), 0.0, 1.3 if is_post else 1.0)
		if b == null:
			continue
		# いきなり自機の周囲に湧かず、ボス本体から鳥籠位置へ飛来しながら展開する(飛来中は当たり判定オフ＆半透明!)
		b.global_position = _boss.global_position + Vector2(cos(ang) * 28.0, sin(ang) * 20.0)
		b.monitoring = false
		b.monitorable = false
		b.modulate.a = 0.35
		if is_weak and b.has_method("make_breakable"):
			b.make_breakable([16, 24, 30, 38][tier])
		_cage_bars.append({"b": b, "ang": ang, "post": is_post, "broken": false, "armed": false})

## 第1波: ボスの左右翼から鳥籠をX字に切り裂く紅蓮の交差翼撃!
func _fire_cross_feathers() -> void:
	var tier := _tier()
	var ways : int = [3, 4, 5, 6][tier]
	var spd : float = [145.0, 165.0, 185.0, 210.0][tier]
	for side : float in [-1.0, 1.0]:
		var origin := _boss.global_position + Vector2(88.0 * side, 22.0)
		var base := (_center - origin).angle()
		for i in ways:
			var frac := (float(i) / maxf(float(ways - 1), 1.0)) - 0.5
			var ang := base + deg_to_rad(frac * 46.0)
			_spawn_bullet(TEX_FLAMY, origin, Vector2.from_angle(ang), spd, 1.0)

## 第2波: 鳥籠の中へ叩き込む自機狙い羽槍＋左右側面からの青羽スラッシュ!
func _fire_cage_lances() -> void:
	var tier := _tier()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var aim_pos := player.global_position if player else _center
	var origin := _boss.global_position + Vector2(0.0, 32.0)
	var base := (aim_pos - origin).angle()
	var ways : int = [3, 3, 5, 5][tier]
	var spd : float = [165.0, 190.0, 215.0, 240.0][tier]
	for layer in 2:
		for i in ways:
			var frac := (float(i) / maxf(float(ways - 1), 1.0)) - 0.5
			var ang := base + deg_to_rad(frac * 40.0)
			_spawn_bullet(TEX_MAGENTA, origin, Vector2.from_angle(ang), spd * (0.86 + 0.14 * layer), 1.0)
	# 左右から鳥籠を横切る青羽(グレイズ源にもなる!)
	var b_cnt : int = [3, 4, 5, 6][tier]
	for side : float in [-1.0, 1.0]:
		var side_orig := _boss.global_position + Vector2(140.0 * side, 48.0)
		var s_base := (_center - side_orig).angle()
		for i in b_cnt:
			var frac := (float(i) / maxf(float(b_cnt - 1), 1.0)) - 0.5
			_spawn_bullet(TEX_BLUE, side_orig, Vector2.from_angle(s_base + deg_to_rad(frac * 54.0)), 130.0 + 15.0 * tier, 1.0)

## 第3波: 翼を広げた鳥が突き抜けるV字フォーメーション波(バードストライク!)
func _fire_birdstrike_dive() -> void:
	var tier := _tier()
	var origin := _boss.global_position + Vector2(0.0, 26.0)
	var base := (_center - origin).angle()
	var wings : int = [4, 5, 6, 7][tier]
	var spd : float = [205.0, 232.0, 260.0, 290.0][tier]
	for i in range(-wings, wings + 1):
		var dist := absf(float(i))
		var ang := base + deg_to_rad(float(i) * 5.2)
		var layer_spd := spd * (1.14 - 0.055 * dist) # 先頭が速いV字の鳥シルエット!
		_spawn_bullet(TEX_FLAMY if dist <= 2.0 else TEX_MAGENTA, origin, Vector2.from_angle(ang), layer_spd, 1.0)

func _release_cage() -> void:
	# 拘束終了: 残った鳥籠の弾を外側へゆっくり解放して消える
	for d in _cage_bars:
		if bool(d["broken"]):
			continue
		var b_v : Variant = d["b"]
		if is_instance_valid(b_v):
			var b := b_v as EnemyBullet
			if b.is_normal():
				var out := (b.global_position - _center).normalized()
				if out.length_squared() < 0.01:
					out = Vector2.DOWN
				b.setup(out, 115.0, 1.0)
	_cage_bars.clear()

func _cleanup_cage(vanish_bars : bool) -> void:
	if vanish_bars:
		for d in _cage_bars:
			var b_v : Variant = d["b"]
			if is_instance_valid(b_v) and (b_v as EnemyBullet).is_normal():
				(b_v as EnemyBullet).vanish()
	_cage_bars.clear()
	_active = false
	queue_redraw()

func _spawn_bullet(scene : PackedScene, at : Vector2, dir : Vector2, speed : float, sc : float) -> EnemyBullet:
	var root := get_tree().current_scene
	if root == null or _boss == null:
		return null
	var b := scene.instantiate() as EnemyBullet
	if sc != 1.0:
		b.scale *= sc
	root.add_child(b)
	b.source_id = _boss.get_instance_id()
	b.global_position = at
	b.setup(dir, speed, 1.0)
	return b

func _draw() -> void:
	if not _active:
		return
	var shrink := 1.0
	if _t < LOCK_TIME:
		# ロックオン予告: 鳥籠のシルエットが外側から自機へ一気に締まる!
		var u := clampf(_t / LOCK_TIME, 0.0, 1.0)
		var rx := lerpf(_radius_x * 1.75, _radius_x, u)
		var ry := lerpf(_radius_y * 1.75, _radius_y, u)
		_draw_cage_wire(_center, rx, ry, Color(1.0, 0.32, 0.65, 0.25 + 0.65 * u), 2.5)
		return

	if _t > SHRINK_START:
		var u := clampf((_t - SHRINK_START) / (TOTAL_DUR - SHRINK_START), 0.0, 1.0)
		shrink = lerpf(1.0, 0.68, u)
	var pulse := 0.5 + 0.5 * sin(_t * 14.0)
	var col := Color(1.0, 0.28, 0.42, 0.55 + 0.30 * pulse) if _t > SHRINK_START else Color(0.92, 0.35, 0.95, 0.38)
	_draw_cage_wire(_center, _radius_x * shrink, _radius_y * shrink, col, 2.0)

## 鳥籠のドーム輪郭＋縦の鉄格子ラインを描く(視覚的に一目で「鳥籠に閉じ込められた!」とわかる!)
func _draw_cage_wire(c : Vector2, rx : float, ry : float, col : Color, w : float) -> void:
	var pts := PackedVector2Array()
	var segs := 36
	for i in segs + 1:
		var a := TAU * float(i) / float(segs)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, w, true)
	# 鳥籠の縦格子(内側のカーブした檻バー6本)
	var bar_col := Color(col.r, col.g, col.b, col.a * 0.55)
	for k : float in [-0.72, -0.42, -0.14, 0.14, 0.42, 0.72]:
		var x_off : float = k * rx
		var y_span : float = ry * sqrt(maxf(1.0 - k * k, 0.05))
		draw_line(c + Vector2(x_off, -y_span), c + Vector2(x_off, y_span), bar_col, 1.5, true)
	# 上部の吊り輪(鳥籠らしさの象徴!)
	draw_arc(c + Vector2(0.0, -ry - 10.0), 10.0, 0.0, TAU, 18, col, 2.0, true)
