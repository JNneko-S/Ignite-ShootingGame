extends Node2D
class_name BlackSwan3DStage
## ブラックスワン戦専用の「高俯角トップダウン3D（上空 → 雲の中 → 海上）」＋「海上墜落（じゃぼーん…どっかーーん!!）→ 雲上へ上昇」演出。
##   - トップダウンの機体・弾幕と構図を完全一致させるため、全段階で真上寄りの高俯角（78° → 70° → 62°）を維持し、正面地平線は映さない!
##   - 出現時（雲上→上空）は本編の夕暮れ雲に包まれた状態から、高度を下げながら雲がじわじわ晴れて遠景の海塔が現れる。
##   - 段階遷移（上空→雲の中→海上）は緩やかなS字カーブ（約3秒）で雲が濃くなり→徐々に薄れて海面が開けるリアル遷移。
##   - 撃破時は雲の上へ戻らず、海上のまま機体が海へ墜落 → 白波の水柱＆波紋（じゃぼーん…）→ 一瞬の静寂のあと海中から巨大な爆炎・水蒸気柱（どっかーーん!!）→ ゆっくり上昇して雲に包まれながら本編の雲上へ自然復帰する!

const _Pixel3DBackdrop := preload("res://Component/Stage/pixel_3d_backdrop.gd")
const _CLOUD_SHADER := preload("res://Shaders/sky_clouds.gdshader")

## テスト・CinemaLab用：0=上空 / 1=雲の中 / 2=海上（-1 なら親ボスのHP/フェーズに自動連動）
@export var forced_stage : int = -1
## 高度切替の速さ（約 4.1 秒かけてドット絵雲が少しずつ現れ・段々薄れていく緩やかな遷移!）
@export var transition_speed : float = 0.24

enum FinalePhase { NONE, PLUMMET, SPLASH_HUSH, DETONATE, ASCEND_CLOUDS, FLYAWAY_EXIT }

var _backdrop : Node = null
var _cloud_rect : ColorRect = null
var _cloud_mat : ShaderMaterial = null
var _cloud_rect_hi : ColorRect = null
var _cloud_mat_hi : ShaderMaterial = null
var _splash_fx : Node2D = null
var _enemy : Enemy = null
var _phase_ctrl : BossPhaseController = null
var _cloud_scroll : float = 0.0
var _cloud_scroll_hi : float = 0.0
var _cloud_drift : float = 0.0
## -0.35=雲上の厚い雲 → 0.0=上空(3D海塔くっきり!) → 1.0=雲の中 → 2.0=海上
var _altitude : float = 0.0
var _target_alt : float = 0.0
var _veil_alpha : float = 1.0       # 3D背景全体の透明度（出現時・離脱時の滑らか切替用）
var _player_yaw : float = 0.0
var _plunge_burst : float = 0.0
var _last_stage_idx : int = 0

var _finale : FinalePhase = FinalePhase.NONE
var _finale_t : float = 0.0
var _splash_pos : Vector2 = Vector2.ZERO
var _detonated : bool = false
var _manual_finale : bool = false

func _ready() -> void:
	z_as_relative = false
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_enemy = get_parent() as Enemy
	if _enemy:
		for c in _enemy.get_children():
			if c is BossPhaseController:
				_phase_ctrl = c
		_enemy.died.connect(_on_enemy_died)

	var host : Node = get_tree().current_scene if get_tree() and get_tree().current_scene else self
	_backdrop = _Pixel3DBackdrop.new()
	_backdrop.set_show_sky(true)
	host.add_child(_backdrop)
	_backdrop.z_as_relative = false
	_backdrop.z_index = -5 # 3D背景は常に最背面（自機・ボス・弾より確実に奥!）
	_backdrop.visible = true
	_backdrop.intensity = 1.0
	_backdrop.auto_sway = false
	_backdrop.set_style(_Pixel3DBackdrop.Style.SKY_TOWERS)
	_backdrop.set_hero_tower(false, 0.0)

	# 16bitドット絵セル塗り雲レイヤー（下層中景 z=-3 ＋ 上層近景パララックス z=-2）
	_cloud_rect = _make_pixel_cloud_rect(host, -3, 1.55, 9.5)
	_cloud_mat = _cloud_rect.material as ShaderMaterial
	_cloud_rect_hi = _make_pixel_cloud_rect(host, -2, 2.05, 11.5)
	_cloud_mat_hi = _cloud_rect_hi.material as ShaderMaterial

	# 海上着水（じゃぼーん…）＆海中大爆発柱（どっかーーん!!）専用レイヤー（海面の直上 z_index = -1）
	_splash_fx = _OceanSplashFX.new()
	_splash_fx.owner_stage = self
	_splash_fx.z_as_relative = false
	_splash_fx.z_index = -1
	host.add_child(_splash_fx)

	if forced_stage >= 0:
		set_forced_stage(forced_stage, true)
	else:
		# 上空3D(alt=0.0: 眼下に3D海上タワー＆海面がくっきり見える!)へ1.8秒かけて滑らかに溶け込む!
		_altitude = 0.0
		_target_alt = 0.0
		_veil_alpha = 0.0
		_apply_altitude(_altitude, 0.0)
		var fade_in := create_tween()
		fade_in.tween_property(self, "_veil_alpha", 1.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _make_pixel_cloud_rect(host : Node, z_ord : int, c_scale : float, p_dens : float) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_as_relative = false
	r.z_index = z_ord
	var m := ShaderMaterial.new()
	m.shader = _CLOUD_SHADER
	m.set_shader_parameter("sky_color", Color(0.46, 0.56, 0.72, 1.0))
	m.set_shader_parameter("sky_alpha", 0.0)
	m.set_shader_parameter("cloud_scale", c_scale)
	m.set_shader_parameter("puff_density", p_dens)
	m.set_shader_parameter("pixel_size", 2.0)
	r.material = m
	host.add_child(r)
	return r

func _exit_tree() -> void:
	# 撃破フィナーレ中／離脱雲フェード中（current_scene へ退避済み）でなければ片付ける
	if _finale == FinalePhase.NONE:
		_cleanup_layers()

func _cleanup_layers() -> void:
	if is_instance_valid(_backdrop):
		_backdrop.queue_free()
		_backdrop = null
	if is_instance_valid(_cloud_rect):
		_cloud_rect.queue_free()
		_cloud_rect = null
		_cloud_mat = null
	if is_instance_valid(_cloud_rect_hi):
		_cloud_rect_hi.queue_free()
		_cloud_rect_hi = null
		_cloud_mat_hi = null
	if is_instance_valid(_splash_fx):
		_splash_fx.queue_free()
		_splash_fx = null

## 3面冒頭ブラックスワン顔見せ機が飛び去る瞬間：急に3D背景を消さず、ドット絵雲を段々と濃くしながら SkyBackground へ溶け込む!
func start_flyaway_cloud_exit() -> void:
	if _finale != FinalePhase.NONE:
		return
	var scene : Node = get_tree().current_scene if get_tree() else null
	if scene and get_parent() != scene:
		reparent.call_deferred(scene)
	_finale = FinalePhase.FLYAWAY_EXIT
	_finale_t = 0.0

## ボス撃破：雲の上へ戻さず、そのまま海上に居座って「墜落→じゃぼーん…→どっかーーん!!→雲上へゆっくり上昇」を完遂する!
func _on_enemy_died(e) -> void:
	if _finale != FinalePhase.NONE:
		return
	var pos : Vector2 = e.global_position if is_instance_valid(e) else CameraView.visible_rect(self).get_center()
	# 親ボスが DeathExplosion 後に queue_free されても海上＆雲上昇を完遂できるよう current_scene へ安全退避!
	var scene : Node = get_tree().current_scene if get_tree() else null
	if scene and get_parent() != scene:
		reparent.call_deferred(scene)
	start_ocean_splashdown(pos)

## 海上墜落フィナーレを開始（実戦撃破・CinemaLab・検証テスト共通）
func start_ocean_splashdown(at : Vector2) -> void:
	_finale = FinalePhase.PLUMMET
	_finale_t = 0.0
	_detonated = false
	_splash_pos = at
	# どの高度で倒しても墜落しながら海上へフォーカスを合わせる
	_target_alt = 2.0
	queue_redraw()
	if is_instance_valid(_splash_fx):
		_splash_fx.queue_redraw()

## テスト用：指定フィナーレ時刻へ即座にシーク（t=1.60=じゃぼーん / t=2.45=どっかーーん / t=4.40=雲上へ上昇中）
func seek_finale_for_test(t_sec : float, at : Vector2) -> void:
	_manual_finale = true
	_splash_pos = at
	_finale_t = maxf(t_sec, 0.0)
	_veil_alpha = 1.0
	if _finale_t < 1.35:
		_finale = FinalePhase.PLUMMET
		_altitude = 2.0
	elif _finale_t < 2.05:
		_finale = FinalePhase.SPLASH_HUSH
		_altitude = 2.0
	elif _finale_t < 3.40:
		_finale = FinalePhase.DETONATE
		_altitude = 2.0
	else:
		_finale = FinalePhase.ASCEND_CLOUDS
		var au := clampf((_finale_t - 3.40) / 2.60, 0.0, 1.0)
		_altitude = lerpf(2.0, -0.30, _smoothstep(au))
	_apply_altitude(_altitude, 0.016)
	queue_redraw()
	if is_instance_valid(_splash_fx):
		_splash_fx.queue_redraw()

## テスト・CinemaLab用：指定段階（0=上空 / 1=雲の中 / 2=海上）へ切替
func set_forced_stage(stage_idx : int, instant : bool = false) -> void:
	_finale = FinalePhase.NONE
	_manual_finale = false
	forced_stage = clampi(stage_idx, -1, 2)
	if forced_stage >= 0:
		_target_alt = float(forced_stage)
		if instant:
			_altitude = _target_alt
			_veil_alpha = 1.0
			_last_stage_idx = forced_stage
			_apply_altitude(_altitude, 0.016)
			queue_redraw()

func get_current_stage_index() -> int:
	return int(roundf(clampf(_target_alt, 0.0, 2.0)))

func _compute_target_stage() -> int:
	if forced_stage >= 0:
		return forced_stage
	if is_instance_valid(_phase_ctrl):
		return clampi(_phase_ctrl.current_phase(), 0, 2)
	if is_instance_valid(_enemy) and _enemy.hp_component and _enemy.hp_component.max_hp > 0:
		var ratio := float(_enemy.hp_component.hp) / float(_enemy.hp_component.max_hp)
		if ratio > 0.66:
			return 0
		elif ratio > 0.33:
			return 1
		return 2
	return 0

static func _smoothstep(u : float) -> float:
	var x := clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _process(delta : float) -> void:
	if _manual_finale:
		return
	if not is_instance_valid(_backdrop) or not is_instance_valid(_cloud_rect):
		return

	if _finale != FinalePhase.NONE:
		_step_finale(delta)
		return

	var st_idx := _compute_target_stage()
	if st_idx != _last_stage_idx:
		_last_stage_idx = st_idx
		_plunge_burst = 1.0
	_target_alt = float(st_idx)
	# 出現直後(-0.35 → 0.0)も段階切替も緩やかなリアル高度遷移!
	var spd := 0.22 if _altitude < 0.0 else transition_speed
	_altitude = move_toward(_altitude, _target_alt, delta * spd)
	_plunge_burst = maxf(_plunge_burst - delta * 0.55, 0.0)

	# 控えめな自機横連動（真上トップダウンの整合性を崩さない ±6.5° 以内!）
	var target_yaw := 0.0
	var view := CameraView.visible_rect(self)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(player) and view.size.x > 1.0:
		var nx := clampf((player.global_position.x - view.get_center().x) / (view.size.x * 0.5), -1.0, 1.0)
		target_yaw = nx * 6.5
	_player_yaw = lerpf(_player_yaw, target_yaw, clampf(delta * 3.5, 0.0, 1.0))

	_apply_altitude(_altitude, delta)
	queue_redraw()

## 撃破フィナーレ＆冒頭離脱進行
func _step_finale(delta : float) -> void:
	_finale_t += delta
	_player_yaw = lerpf(_player_yaw, 0.0, clampf(delta * 2.5, 0.0, 1.0))

	if _finale == FinalePhase.FLYAWAY_EXIT:
		# 0..2.3s: ドット絵雲が段々と濃くなり3D海塔を包み込む → 2.3..3.8s: 本編 SkyBackground へ極自然に溶け込む!
		if _finale_t < 2.30:
			var au := _smoothstep(_finale_t / 2.30)
			_altitude = lerpf(0.0, -0.35, au)
			_veil_alpha = 1.0
		elif _finale_t < 3.80:
			_altitude = -0.35
			_veil_alpha = clampf(1.0 - (_finale_t - 2.30) / 1.50, 0.0, 1.0)
		else:
			_cleanup_layers()
			queue_free()
			return
		_apply_altitude(_altitude, delta)
		queue_redraw()
		return

	if _finale_t < 1.35:
		_finale = FinalePhase.PLUMMET
		_altitude = move_toward(_altitude, 2.0, delta * 0.95)
		# 墜落中のボスを追尾して着水点を更新（ボスが縮みながら海面へ吸い込まれる）
		if is_instance_valid(_enemy):
			_splash_pos = _enemy.global_position
			var pu := clampf(_finale_t / 1.35, 0.0, 1.0)
			var sc := lerpf(1.0, 0.30, pu * pu)
			_enemy.scale = Vector2(sc, sc)
	elif _finale_t < 2.05:
		# じゃぼーん…（水柱＋波紋＋一瞬の静寂＋海中からの紅蓮の膨張光）
		if _finale != FinalePhase.SPLASH_HUSH:
			_finale = FinalePhase.SPLASH_HUSH
			var cam := StageCamera.of(self)
			if cam:
				cam.shake(5.0, 0.35)
			if is_instance_valid(_enemy):
				var hide_tw := _enemy.create_tween()
				hide_tw.tween_property(_enemy, "modulate:a", 0.0, 0.16)
		_altitude = move_toward(_altitude, 2.0, delta * 0.6)
	elif _finale_t < 3.40:
		# どっかーーん!!（海中から巨大な爆炎＆水蒸気柱が噴き上がる!）
		if not _detonated:
			_detonated = true
			_finale = FinalePhase.DETONATE
			var cam := StageCamera.of(self)
			if cam:
				cam.shake(18.0, 1.05)
			ScreenFlash.play(get_tree(), 0.48)
			Explosion.spawn(get_tree(), Explosion.EXPLOSIVE, _splash_pos, 5.2)
			Explosion.spawn(get_tree(), Explosion.WAVE, _splash_pos, 3.6)
			for i in 8:
				var a := TAU * float(i) / 8.0
				Explosion.spawn(get_tree(), Explosion.EXPLOSIVE, _splash_pos + Vector2.from_angle(a) * 52.0, 2.2)
	elif _finale_t < 6.40:
		# 海上からゆっくり上昇し、段々と雲海が下から押し寄せて海を覆い隠す!
		_finale = FinalePhase.ASCEND_CLOUDS
		var au := clampf((_finale_t - 3.40) / 2.60, 0.0, 1.0)
		_altitude = lerpf(2.0, -0.35, _smoothstep(au))
		if _finale_t > 5.70:
			# 雲が完全に海を隠したあとで、本編の雲上背景(SkyBackground)へ極自然に溶け込む!
			_veil_alpha = clampf(1.0 - (_finale_t - 5.70) / 0.70, 0.0, 1.0)
	else:
		if forced_stage >= 0:
			# CinemaLab 用：終わったら海上待機へ戻す
			_finale = FinalePhase.NONE
			_veil_alpha = 1.0
			set_forced_stage(2, true)
			return
		_cleanup_layers()
		queue_free()
		return

	_apply_altitude(_altitude, delta)
	queue_redraw()
	if is_instance_valid(_splash_fx):
		_splash_fx.queue_redraw()

## 全段階「高俯角トップダウン3D（82° → 76° → 68° → 60°）」で描画！正面地平線は一切映さない！
func _apply_altitude(alt : float, delta : float) -> void:
	var a := clampf(alt, -0.35, 2.0)
	var pitch : float
	var radius : float
	var scroll_3d : float
	var bg_col : Color
	var fog_col : Color
	var hor_col : Color
	var fog_begin : float
	var fog_end : float
	var cloud_cov : float
	var cloud_op : float
	var cloud_sky_a : float
	var cloud_spd : float
	var cloud_col : Color
	var shadow_col : Color

	if a < 0.0:
		# -0.35(厚いドット雲幕) ⇄ 0.0(上空3D：眼下に3D海上タワー群と海面がくっきり見渡せる!)
		var u := _smoothstep((a + 0.35) / 0.35)
		pitch = lerpf(78.0, 68.0, u)
		radius = lerpf(46.0, 34.0, u)
		scroll_3d = lerpf(12.0, 18.0, u)
		bg_col = Color(0.38, 0.46, 0.66).lerp(Color(0.28, 0.36, 0.54), u)
		fog_col = Color(0.56, 0.52, 0.64).lerp(Color(0.46, 0.46, 0.62), u)
		hor_col = fog_col
		fog_begin = lerpf(22.0, 32.0, u)
		fog_end = lerpf(76.0, 132.0, u)
		cloud_cov = lerpf(0.92, 0.32, u)
		cloud_op = lerpf(0.95, 0.55, u)
		cloud_sky_a = lerpf(0.75, 0.0, u)
		cloud_spd = lerpf(0.22, 0.32, u)
		cloud_col = Color(0.96, 0.65, 0.51)
		shadow_col = Color(0.55, 0.34, 0.42)
	elif a <= 1.0:
		# 0.0(上空：高俯角68°・距離34mで3D海塔群＆白波海面をくっきり見下ろす!) ⇄ 1.0(雲の中：16bitドット雲海へ突入!)
		var u := _smoothstep(a)
		pitch = lerpf(68.0, 63.0, u)
		radius = lerpf(34.0, 27.5, u)
		scroll_3d = lerpf(18.0, 26.0, u)
		bg_col = Color(0.28, 0.36, 0.54).lerp(Color(0.48, 0.36, 0.48), u)
		fog_col = Color(0.46, 0.46, 0.62).lerp(Color(0.68, 0.48, 0.48), u)
		hor_col = fog_col
		fog_begin = lerpf(32.0, 24.0, u)
		fog_end = lerpf(132.0, 92.0, u)
		cloud_cov = lerpf(0.32, 0.68, u)
		cloud_op = lerpf(0.55, 0.72, u)
		cloud_sky_a = lerpf(0.0, 0.08, u)
		cloud_spd = lerpf(0.32, 0.68, u)
		cloud_col = Color(0.96, 0.65, 0.51)
		shadow_col = Color(0.55, 0.34, 0.42)
	else:
		# 1.0(雲の中) ⇄ 2.0(海上：高俯角58°・距離20.5mで海面・白波・鉄橋・ビル屋上が猛速で流れる!)
		var u := _smoothstep(a - 1.0)
		pitch = lerpf(63.0, 58.0, u)
		radius = lerpf(27.5, 20.5, u)
		scroll_3d = lerpf(26.0, 38.0, u)
		bg_col = Color(0.48, 0.36, 0.48).lerp(Color(0.22, 0.30, 0.44), u)
		fog_col = Color(0.68, 0.48, 0.48).lerp(Color(0.42, 0.42, 0.54), u)
		hor_col = fog_col
		fog_begin = lerpf(24.0, 36.0, u)
		fog_end = lerpf(92.0, 134.0, u)
		# 雲が段々薄れながら千切れて海上へ抜ける!
		cloud_cov = lerpf(0.68, 0.14, _smoothstep(u))
		cloud_op = lerpf(0.72, 0.0, _smoothstep(clampf((u - 0.15) / 0.85, 0.0, 1.0)))
		cloud_sky_a = lerpf(0.08, 0.0, _smoothstep(clampf(u * 1.4, 0.0, 1.0)))
		cloud_spd = lerpf(0.68, 1.05, u)
		cloud_col = Color(0.96, 0.65, 0.51)
		shadow_col = Color(0.55, 0.34, 0.42)

	var roll := -_player_yaw * 0.25
	_backdrop.visible = _veil_alpha > 0.01
	_backdrop.intensity = _veil_alpha
	# 撃破フィナーレ（着水・大爆発中）は海面スクロールをぐっと落として爆炎の余韻を見せる!
	var spd_mul := 0.22 if (_finale == FinalePhase.SPLASH_HUSH or _finale == FinalePhase.DETONATE) else 1.0
	_backdrop.scroll_speed = (scroll_3d + _plunge_burst * 10.0) * spd_mul
	_backdrop.set_atmosphere(bg_col, fog_col, hor_col, fog_begin, fog_end)
	_backdrop.set_camera_orbit(_player_yaw, pitch, roll, radius, 0.0)

	var view := CameraView.visible_rect(self)
	var padded := view.grow(64.0)
	_cloud_scroll += (cloud_spd + _plunge_burst * 0.6) * delta
	_cloud_scroll_hi += (cloud_spd * 1.75 + _plunge_burst * 1.0) * delta
	_cloud_drift += (_player_yaw * 0.012) * delta
	var asp := padded.size.x / maxf(padded.size.y, 1.0)

	# 下層ドット絵雲 (z=-3)
	_cloud_rect.global_position = padded.position
	_cloud_rect.size = padded.size
	_cloud_rect.visible = _veil_alpha > 0.01 and cloud_op > 0.004
	_cloud_mat.set_shader_parameter("aspect", asp)
	_cloud_mat.set_shader_parameter("rect_size", padded.size)
	_cloud_mat.set_shader_parameter("scroll", _cloud_scroll)
	_cloud_mat.set_shader_parameter("drift", _cloud_drift)
	_cloud_mat.set_shader_parameter("coverage", cloud_cov)
	_cloud_mat.set_shader_parameter("sky_alpha", cloud_sky_a)
	_cloud_mat.set_shader_parameter("opacity", cloud_op * _veil_alpha)
	_cloud_mat.set_shader_parameter("cloud_color", cloud_col)
	_cloud_mat.set_shader_parameter("shadow_color", shadow_col)

	# 上層高速パララックス・ドット絵ちぎれ雲 (z=-2)
	if is_instance_valid(_cloud_rect_hi) and _cloud_mat_hi:
		var hi_op := cloud_op * 0.55 * _veil_alpha
		_cloud_rect_hi.global_position = padded.position
		_cloud_rect_hi.size = padded.size
		_cloud_rect_hi.visible = hi_op > 0.004
		_cloud_mat_hi.set_shader_parameter("aspect", asp)
		_cloud_mat_hi.set_shader_parameter("rect_size", padded.size)
		_cloud_mat_hi.set_shader_parameter("scroll", _cloud_scroll_hi)
		_cloud_mat_hi.set_shader_parameter("drift", _cloud_drift * 1.6 + 0.37)
		_cloud_mat_hi.set_shader_parameter("coverage", clampf(cloud_cov * 0.62, 0.0, 1.0))
		_cloud_mat_hi.set_shader_parameter("sky_alpha", 0.0)
		_cloud_mat_hi.set_shader_parameter("opacity", hi_op)
		_cloud_mat_hi.set_shader_parameter("cloud_color", cloud_col)
		_cloud_mat_hi.set_shader_parameter("shadow_color", shadow_col)

func _draw() -> void:
	if _veil_alpha <= 0.02:
		return
	var view := CameraView.visible_rect(self)
	var inv := get_global_transform().affine_inverse()
	var tl := inv * view.position
	var sz := (inv * view.end) - tl
	# 弾幕視認性を保つための控えめなダークビネット（z_index = -3）
	draw_rect(Rect2(tl, sz), Color(0.05, 0.06, 0.12, 0.12 * _veil_alpha))

## 沢山のドット絵夕焼け雲が3層パララックスで流れ、高度に応じて1塊ずつ段々濃く・段々薄れて消える雲バンク
class _CloudBankFX extends Node2D:
	var owner_stage
	var _clouds : Array[Dictionary] = []
	var _alt : float = 0.0
	var _veil : float = 1.0
	var _yaw : float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# 3層 × 14塊 = 42個の雲を均等に配置し、個別に「現れ始め／薄れ切り」の閾値をずらす!
		# これにより「突然出て突然消える」ことが絶対になく、沢山の雲が少しずつ増えて段々薄れていく!
		for i in 42:
			var layer : int = i % 3 # 0=遠景の細かな薄雲, 1=中景の夕焼け雲塊, 2=近景の流れるちぎれ雲
			var u_rank : float = float(i) / 41.0 # 0..1 で雲ごとの消滅順序を分散
			_clouds.append({
				"x_frac": fposmod(float(i) * 0.371 + float(layer) * 0.19, 1.18) - 0.09,
				"y_frac": fposmod(float(i) * 0.247 + 0.07, 1.24) - 0.12,
				"layer": layer,
				"w": lerpf(58.0, 128.0, float(layer) * 0.45 + fposmod(float(i) * 0.618, 0.35)),
				"h": lerpf(24.0, 56.0, float(layer) * 0.42 + fposmod(float(i) * 0.413, 0.35)),
				"speed": [0.16, 0.31, 0.56][layer] * lerpf(0.85, 1.20, fposmod(float(i) * 0.29, 1.0)),
				"rank": u_rank,
				"seed": float(i) * 1.73,
			})

	func step_clouds(delta : float, alt : float, veil : float, yaw : float) -> void:
		_alt = alt
		_veil = veil
		_yaw = yaw
		var spd_boost := lerpf(0.65, 1.45, clampf((alt + 0.35) / 2.35, 0.0, 1.0))
		for c in _clouds:
			var yf : float = float(c["y_frac"]) + float(c["speed"]) * spd_boost * delta
			if yf > 1.18:
				yf -= 1.34
				c["x_frac"] = fposmod(float(c["x_frac"]) + 0.27, 1.18) - 0.09
			c["y_frac"] = yf
		queue_redraw()

	func _draw_puff(center : Vector2, rx : float, ry : float, col : Color) -> void:
		var cx := roundf(center.x * 0.5) * 2.0
		var cy := roundf(center.y * 0.5) * 2.0
		var wx := maxf(roundf(rx * 0.5) * 2.0, 2.0)
		var wy := maxf(roundf(ry * 0.5) * 2.0, 2.0)
		draw_rect(Rect2(cx - wx * 0.88, cy - wy * 0.55, wx * 1.76, wy * 1.10), col)
		draw_rect(Rect2(cx - wx * 0.56, cy - wy * 0.88, wx * 1.12, wy * 1.76), col)

	func _draw() -> void:
		if _veil <= 0.01:
			return
		var view := CameraView.visible_rect(self)
		if view.size.x <= 1.0:
			return
		var inv := get_global_transform().affine_inverse()

		# 高度 alt (-0.35..2.0) から「雲ごとの滑らかな濃さ」を計算：
		#   - 上空(0.0): 遠景・中景の雲がほどよく漂う
		#   - 雲の中(1.0): 42個すべてがふんわり重なって夕焼け雲海を形成
		#   - 雲→海上(1.0..2.0): rank の小さい雲から順番に、かつ透明度も極緩やかに段々薄れていき、
		#     1.85..1.98 まで細い名残雲が少しずつ透けながら流れ去る!
		var base_lit := Color(0.98, 0.70, 0.56)
		var base_mid := Color(0.84, 0.54, 0.54)
		var base_shd := Color(0.50, 0.36, 0.48)

		for layer_pass in 3:
			for c in _clouds:
				if int(c["layer"]) != layer_pass:
					continue
				var rank : float = float(c["rank"])
				var a : float
				if _alt <= 0.0:
					# -0.35(厚雲) → 0.0(上空のまばらな雲)
					var u := clampf((_alt + 0.35) / 0.35, 0.0, 1.0)
					a = lerpf(0.76, 0.24 + rank * 0.30, u)
				elif _alt <= 1.0:
					# 0.0(上空) → 1.0(雲の中)：沢山の雲が少しずつ増えて濃くなる!
					var enter_start := rank * 0.45
					var u := clampf((_alt - enter_start) / maxf(0.58, 0.1), 0.0, 1.0)
					u = u * u * (3.0 - 2.0 * u)
					var base_hi := 0.22 + rank * 0.24
					a = lerpf(base_hi, 0.62 if layer_pass < 2 else 0.46, u)
				else:
					# 1.0(雲の中) → 2.0(海上)：1塊ごとに開始時刻をずらしながら、段々薄れて消える!
					var fade_start := 1.0 + rank * 0.38
					var fade_end := 1.56 + rank * 0.43 # 最大 1.99 まで名残雲が薄れ続ける!
					var u := clampf((_alt - fade_start) / maxf(fade_end - fade_start, 0.15), 0.0, 1.0)
					u = u * u * (3.0 - 2.0 * u)
					var peak := 0.62 if layer_pass < 2 else 0.46
					a = peak * (1.0 - u)
				a *= _veil
				if a <= 0.015:
					continue

				var px := view.position.x + float(c["x_frac"]) * view.size.x - _yaw * float(layer_pass + 1) * 1.4
				var py := view.position.y + float(c["y_frac"]) * view.size.y
				var p := inv * Vector2(px, py)
				var rw : float = float(c["w"]) * 0.5
				var rh : float = float(c["h"]) * 0.5
				var sd : float = float(c["seed"])
				# 3つの重なり合うドット絵パフで自然な1塊の夕焼け雲を描く
				_draw_puff(p + Vector2(0.0, 4.0), rw * 0.96, rh * 0.85, Color(base_shd, a * 0.72))
				_draw_puff(p + Vector2(-rw * 0.36, 1.0), rw * 0.62, rh * 0.72, Color(base_mid, a * 0.82))
				_draw_puff(p + Vector2(rw * 0.34, 2.0), rw * 0.58, rh * 0.68, Color(base_mid, a * 0.78))
				_draw_puff(p + Vector2(sin(sd) * 6.0, -3.0), rw * 0.72, rh * 0.64, Color(base_lit, a * 0.86))

## 海上着水（じゃぼーん…）＆海中大爆発柱（どっかーーん!!）のドット絵風FXレイヤー（z_index = -1）
class _OceanSplashFX extends Node2D:
	var owner_stage

	## ドット絵グリッド(2px単位)にスナップした有機的な泡・爆炎パフを描く
	func _draw_pixel_puff(center : Vector2, rad : float, col : Color) -> void:
		var r := maxf(roundf(rad * 0.5) * 2.0, 2.0)
		var cx := roundf(center.x * 0.5) * 2.0
		var cy := roundf(center.y * 0.5) * 2.0
		# 3段の十字重ね矩形でドット絵らしい丸みのある雲・水しぶき塊を作る（滑らか円より圧倒的にドット感が出る!）
		draw_rect(Rect2(cx - r * 0.85, cy - r * 0.55, r * 1.70, r * 1.10), col)
		draw_rect(Rect2(cx - r * 0.55, cy - r * 0.85, r * 1.10, r * 1.70), col)
		draw_rect(Rect2(cx - r * 0.70, cy - r * 0.70, r * 1.40, r * 1.40), col)

	func _draw() -> void:
		var st = owner_stage
		if st == null or st._finale == st.FinalePhase.NONE:
			return
		var t : float = st._finale_t
		if t < 1.28 or t > 4.60:
			return
		var inv := get_global_transform().affine_inverse()
		var p : Vector2 = inv * st._splash_pos

		# 1) じゃぼーん…（t = 1.32..2.20s）：海面着水の白い波紋リング＋有機的な水柱クラウン＆放物線飛沫!
		if t >= 1.32 and t < 3.60:
			var su := clampf((t - 1.32) / 1.40, 0.0, 1.0)
			var fade := 1.0 - clampf((t - 2.40) / 1.15, 0.0, 1.0)
			# 広がる3重の白波波紋楕円（高俯角トップダウンに合わせて縦0.74比!）
			for k in 3:
				var ru := clampf(su - float(k) * 0.14, 0.0, 1.0)
				if ru <= 0.01:
					continue
				var rx := 20.0 + ru * (126.0 + float(k) * 30.0)
				var ry := rx * 0.74
				var ra := (1.0 - ru) * 0.92 * fade
				var pts := PackedVector2Array()
				pts.resize(37)
				for s in 37:
					var a0 := TAU * float(s) / 36.0
					var wob := 1.0 + sin(a0 * 7.0 + float(k) * 2.0) * 0.03
					pts[s] = p + Vector2(cos(a0) * rx * wob, sin(a0) * ry * wob)
				draw_polyline(pts, Color(0.58, 0.78, 0.92, 0.45 * ra), 5.0, false)
				draw_polyline(pts, Color(0.95, 0.99, 1.0, ra), 2.2, false)

			# 着水直後の有機的なドット絵水柱＆飛び散る泡しぶき（t = 1.32..2.15s）
			if t < 2.15:
				var cu := clampf((t - 1.32) / 0.78, 0.0, 1.0)
				var arch := sin(cu * PI)
				var plume_h := arch * 78.0
				var ca := clampf(arch * 1.15, 0.0, 1.0)
				if plume_h > 2.0:
					# 根元の白波泡クラウン（扇状に広がる水しぶき塊）
					for b in 7:
						var frac := (float(b) / 6.0) * 2.0 - 1.0
						var bx := p.x + frac * (16.0 + cu * 24.0)
						var by := p.y - (1.0 - absf(frac)) * plume_h * 0.32 + absf(frac) * 6.0
						var brad := (11.0 - absf(frac) * 3.5) * (0.7 + 0.5 * arch)
						_draw_pixel_puff(Vector2(bx, by + 3.0), brad, Color(0.56, 0.76, 0.90, 0.75 * ca))
						_draw_pixel_puff(Vector2(bx, by), brad * 0.82, Color(0.94, 0.99, 1.0, 0.92 * ca))
					# 噴き上がるテーパー水柱（下は広く、先端ほど細く泡立つ多段パフ！）
					for s in 6:
						var frac := float(s) / 5.0
						var py := p.y - frac * plume_h
						var sway := sin(float(s) * 2.3 + t * 9.0) * (3.5 + frac * 5.0)
						var sr := lerpf(16.0, 6.5, frac) * (0.75 + 0.35 * arch)
						_draw_pixel_puff(Vector2(p.x + sway - 2.0, py + 2.0), sr, Color(0.62, 0.82, 0.94, 0.72 * ca))
						_draw_pixel_puff(Vector2(p.x + sway, py), sr * 0.78, Color(0.98, 1.0, 1.0, 0.94 * ca))
					# 放物線で周囲へ弧を描いて飛ぶ水しぶき粒
					for d in 18:
						var ang := lerpf(-PI * 0.92, -PI * 0.08, float(d) / 17.0)
						var spd := 34.0 + float((d * 17) % 5) * 14.0
						var dx := cos(ang) * spd * cu * 1.15
						var dy := sin(ang) * spd * cu - plume_h * 0.25 + cu * cu * 48.0
						var dp := p + Vector2(dx, dy)
						var dsz := 4.0 if d % 3 == 0 else 2.5
						draw_rect(Rect2(roundf(dp.x) - dsz * 0.5, roundf(dp.y) - dsz * 0.5, dsz, dsz), Color(0.96, 0.99, 1.0, ca))

		# 2) 海中からの予兆発光（t = 1.68..2.10s）：静寂の海面下で紅蓮の炉心が膨張する!
		if t >= 1.68 and t < 2.12:
			var gu := clampf((t - 1.68) / 0.38, 0.0, 1.0)
			var gr := 22.0 + gu * 64.0
			_draw_pixel_puff(p, gr, Color(1.0, 0.32, 0.10, 0.42 * gu))
			_draw_pixel_puff(p, gr * 0.58, Color(1.0, 0.84, 0.44, 0.72 * gu))

		# 3) どっかーーん!!（t = 2.05..3.95s）：海中大爆発のモクモク湧き上がるキノコ型爆炎＆水蒸気柱!
		if t >= 2.05 and t < 3.95:
			var bu := clampf((t - 2.05) / 1.55, 0.0, 1.0)
			var fade := 1.0 - pow(bu, 1.45)
			# 海面を走る巨大な白金＋白波衝撃波リング
			var sw_r := 30.0 + pow(bu, 0.62) * 235.0
			var sw_pts := PackedVector2Array()
			sw_pts.resize(41)
			for s in 41:
				var a0 := TAU * float(s) / 40.0
				var wob := 1.0 + sin(a0 * 9.0 + bu * 6.0) * 0.025
				sw_pts[s] = p + Vector2(cos(a0) * sw_r * wob, sin(a0) * sw_r * 0.74 * wob)
			draw_polyline(sw_pts, Color(0.86, 0.94, 1.0, 0.48 * fade), 10.0 * fade + 1.5, false)
			draw_polyline(sw_pts, Color(1.0, 0.82, 0.42, 0.72 * fade), 5.0 * fade + 1.0, false)
			draw_polyline(sw_pts, Color(1.0, 0.99, 0.92, 0.96 * fade), 2.2 * fade + 1.0, false)

			# 海面根元の泡立ち爆風ベース（左右へ巻き上がる白蒸気＋紅蓮炎）
			var col_h := (96.0 + sin(minf(bu * 1.35, 1.0) * PI * 0.5) * 116.0)
			for b in 9:
				var frac := (float(b) / 8.0) * 2.0 - 1.0
				var bx := p.x + frac * (34.0 + bu * 46.0)
				var by := p.y + absf(frac) * 10.0 - (1.0 - absf(frac)) * 14.0
				var br := (24.0 - absf(frac) * 8.0) * (0.85 + 0.35 * bu)
				_draw_pixel_puff(Vector2(bx, by + 4.0), br, Color(0.68, 0.78, 0.86, 0.62 * fade))
				_draw_pixel_puff(Vector2(bx, by), br * 0.80, Color(1.0, 0.44, 0.14, 0.78 * fade))

			# 多段の湧き上がる爆炎柱幹（矩形ではなく重なり合う灼熱パフの連なり！）
			for s in 8:
				var frac := float(s) / 7.0
				var py := p.y - frac * col_h * 0.82
				var sway := sin(float(s) * 2.1 + bu * 5.0) * (5.0 + frac * 7.0)
				var sr := lerpf(32.0, 20.0, frac * 0.5) * (0.9 + 0.25 * sin(frac * PI))
				_draw_pixel_puff(Vector2(p.x + sway - 4.0, py + 3.0), sr * 1.15, Color(0.56, 0.22, 0.16, 0.68 * fade))
				_draw_pixel_puff(Vector2(p.x + sway, py), sr * 0.92, Color(1.0, 0.48, 0.14, 0.86 * fade))
				_draw_pixel_puff(Vector2(p.x + sway * 0.6, py - 2.0), sr * 0.56, Color(1.0, 0.94, 0.70, 0.95 * fade))

			# 頂上のカリフラワー型キノコ雲＆水蒸気ドーム（左右へ大きく巻き上がる11塊パフ！）
			var top_c := p + Vector2(0.0, -col_h * 0.86)
			for m in 11:
				var ang := TAU * float(m) / 11.0
				var mx := cos(ang) * (28.0 + bu * 28.0)
				var my := sin(ang) * (16.0 + bu * 14.0)
				var mr := 22.0 + float(m % 3) * 7.0 + bu * 10.0
				_draw_pixel_puff(top_c + Vector2(mx, my + 4.0), mr, Color(0.76, 0.78, 0.84, 0.66 * fade))
				_draw_pixel_puff(top_c + Vector2(mx * 0.72, my * 0.72), mr * 0.78, Color(1.0, 0.56, 0.20, 0.82 * fade))
				_draw_pixel_puff(top_c + Vector2(mx * 0.42, my * 0.42), mr * 0.48, Color(1.0, 0.95, 0.76, 0.92 * fade))

			# 飛び散る灼熱の火の粉＆水蒸気破片
			for k in 22:
				var ang := lerpf(-PI * 0.96, -PI * 0.04, float(k) / 21.0)
				var dist := (48.0 + float((k * 13) % 5) * 28.0) * pow(bu, 0.68)
				var ep := p + Vector2(cos(ang) * dist * 1.25, sin(ang) * dist - col_h * 0.30 + bu * bu * 64.0)
				var esz := 6.0 if k % 3 == 0 else 4.0
				var ecol := Color(1.0, 0.88, 0.42, fade) if k % 2 == 0 else Color(0.95, 0.98, 1.0, fade * 0.85)
				draw_rect(Rect2(roundf(ep.x) - esz * 0.5, roundf(ep.y) - esz * 0.5, esz, esz), ecol)
