extends Node2D
class_name Pseudo3DDirector
## 斑鳩風 疑似3D演出ディレクター（実ドット絵機体スプライト ＋ Pixel3DBackdrop 連携版）。
## 仮のポリゴン機体や滑らかなベクター図形は一切使わず、実ゲームの自機・敵機ドット絵スプライトと
## 336×448 Nearest の実3D背景（Pixel3DBackdrop）で本編クオリティの演出を行う。
##   1) play_side_to_topdown(): 横斜め3D視点＋実機体斜め飛行＋ドット絵ソニックブーム
##      → Camera3D ピッチ回転（16°→48°→90°）→ 真上トップダウンの実自機へシームレス着地!
##   2) play_mid_stage_raid(): 戦闘中（操作可能のまま）背景パースが開き、
##      奥の高度から実敵ドット絵編隊がマッハ輪を裂いて戦場へ飛び込む!
##   3) play_vanguard_pursuit(): 1面開幕の雲抜け直後、実敵ドット絵迎撃編隊が追い抜いて布陣!

signal finished
signal raid_arrived(positions : Array[Vector2])
signal breach_wall_smashed(wall_idx : int, is_final : bool)

enum Mode { IDLE, SIDE_TO_TOPDOWN, MID_STAGE_RAID, VANGUARD_PURSUIT, SIDE_INTERCEPT, STAGE2_RAIL_DESCENT, STAGE4_SHAFT_DIVE, STAGE4_BREACH }

const _Pixel3DBackdrop := preload("res://Component/Stage/pixel_3d_backdrop.gd")
const _ImpactFrame := preload("res://Component/Effect/impact_frame.gd")
const _CLOUD_SHADER := preload("res://Shaders/scrolling_clouds.gdshader")
const _PUFF_CLOUD_SHADER := preload("res://Shaders/puff_cloud.gdshader")
const _FALLBACK_PLAYER_TEX := preload("res://Assets/PHOENIX.png")
const _DEFAULT_ENEMY_TEX := preload("res://Assets/Full Shmup Asset Pack/Medium tiny enemies Asset pack/pp_1.png")
const _SWAN_BODY_TEX := preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/Body_strip6.png")
const _SWAN_WINGS_TEX := preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/Wings_strip6.png")

## 外部の Pixel3DBackdrop を共有したい場合に指定（未指定なら演出中だけ自動で一時生成する）
var backdrop : Node = null
## true のとき、SIDE_TO_TOPDOWN 終了後も外部 backdrop を消さずに残す（CinemaLab用）
var keep_external_backdrop : bool = false

var _mode : Mode = Mode.IDLE
var _t : float = 0.0
var _dur : float = 4.9
var _player : Node2D
var _was_player_processing : bool = true
var _raid_emitted : bool = false
var _sky_theme : int = 0
var _enemy_tex : Texture2D = _DEFAULT_ENEMY_TEX
var _enemy_scale : float = 1.15
var _enemy_faces_up : bool = false
var _intercept_enemy_angs : Array[float] = []
var _player_guarded : bool = false
var _manual_step : bool = false
var _flight_ang : float = -PI * 0.5
var _last_ship_pos : Vector2 = Vector2.ZERO
var _has_last_ship_pos : bool = false

var _temp_backdrop : Node = null
var _ship_sprite : Sprite2D = null
var _ship_base_scale : Vector2 = Vector2(0.75, 0.75)
var _swan_node : Node2D = null
var _swan_fx : Node2D = null
var _side_puff_fx : Node2D = null
var _side_fg_fx : Node2D = null
var _side_white_tex : ImageTexture = null
var _intercept_fg_fx : Node2D = null
var _swan_pos : Vector2 = Vector2.ZERO
var _swan_ang : float = deg_to_rad(-22.0)
var _swan_alpha : float = 0.0
var _enemy_sprites : Array[Sprite2D] = []
var _cloud_rect : ColorRect = null
var _cloud_mat : ShaderMaterial = null
var _cloud_scroll : float = 0.0
var _cloud_drift : float = 0.0
var _cloud_break_fired : bool = false
var _cloud_flash_a : float = 0.0
## 3面開幕：塔旋回後の垂直ソニックブーム上昇＆雲突き抜け演出用の状態
var _side_end_ang : float = deg_to_rad(-22.0)
var _climb_boom_fired : bool = false
var _climb_boom_t : float = -1.0
var _climb_boom_pos : Vector2 = Vector2.ZERO
var _climb_power : float = 0.0
var _cloud_entry_veil : float = 0.0
var _pierce_ring_t : float = -1.0
var _pierce_pos : Vector2 = Vector2.ZERO
var _pierce_puffs : Array[Dictionary] = []
var _cam_ref : Camera2D = null
var _cam_base_zoom : Vector2 = Vector2.ONE
var _cam_zoom_saved : bool = false
## 4面開幕（縦穴ダイブ）＆4面中盤（3連隔壁ブチ破り）用の状態
var _shaft_ignite_fired : bool = false
var _shaft_ignite_t : float = -1.0
var _breach_smashed : Array[bool] = [false, false, false]
var _breach_slammed : Array[bool] = [false, false, false]
var _breach_sparks : Array[Dictionary] = []
var _breach_shock_t : float = -1.0
var _breach_shock_pos : Vector2 = Vector2.ZERO
var _breach_ram_power : float = 0.0
var _breach_start_pos : Vector2 = Vector2.ZERO
var _breach_end_pos : Vector2 = Vector2.ZERO
var _breach_has_end_pos : bool = false

func _ready() -> void:
	z_as_relative = false
	z_index = 25
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func is_active() -> bool:
	return _mode != Mode.IDLE

## ① 真横〜斜め3D高速飛行 → 巨大ビルをぐるっと回り込み → 横流れから雲海へ突入＆突き抜けてトップダウン着地!
func play_side_to_topdown(player : Node2D, sky_theme : int = 0, duration : float = 4.95) -> void:
	stop_all()
	_mode = Mode.SIDE_TO_TOPDOWN
	_t = 0.0
	_dur = duration
	_sky_theme = sky_theme
	_player = player
	_has_last_ship_pos = false
	_cloud_scroll = 0.0
	_cloud_drift = 0.0
	_cloud_break_fired = false
	_cloud_flash_a = 0.0
	_side_end_ang = deg_to_rad(-22.0)
	_climb_boom_fired = false
	_climb_boom_t = -1.0
	_climb_boom_pos = Vector2.ZERO
	_climb_power = 0.0
	_cloud_entry_veil = 0.0
	_pierce_ring_t = -1.0
	_pierce_pos = Vector2.ZERO
	_pierce_puffs.clear()
	z_index = 25

	_cam_ref = get_viewport().get_camera_2d()
	if _cam_ref:
		_cam_base_zoom = _cam_ref.zoom
		_cam_zoom_saved = true

	if is_instance_valid(_player):
		_was_player_processing = _player.is_physics_processing()
		_player.set_physics_process(false)
		_player.visible = false

	_spawn_real_player_sprite()
	if _side_white_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_side_white_tex = ImageTexture.create_from_image(img)
	_side_puff_fx = _SidePuffLayer.new()
	_side_puff_fx.owner_dir = self
	_side_puff_fx.z_index = 3 # 自機(2)より手前、衝撃波・レターボックス(4)の直下に 2px 積雲パフを描画!
	_side_puff_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var pmat := ShaderMaterial.new()
	pmat.shader = _PUFF_CLOUD_SHADER
	_side_puff_fx.material = pmat
	add_child(_side_puff_fx)

	_side_fg_fx = _SideOverlayFX.new()
	_side_fg_fx.owner_dir = self
	_side_fg_fx.z_index = 4 # 自機スプライト(2)・雲パフ(3)より手前にソニックブーム輪・雲貫通衝撃波・レターボックスを描画!
	add_child(_side_fg_fx)
	if _sky_theme == 0:
		_spawn_distant_black_swan()
	_spawn_cloud_layer()

	var bg := _active_backdrop()
	if bg == null:
		_temp_backdrop = _Pixel3DBackdrop.new()
		_temp_backdrop.z_index = -4 # RailGround(-10) / Stage2RailPerspective(-6) / SkyBackground(-20) より確実に手前!
		_temp_backdrop.set_show_sky(true)
		var host := get_parent() if get_parent() else self
		host.add_child(_temp_backdrop)
		bg = _temp_backdrop
	bg.visible = true
	bg.intensity = 1.0
	bg.auto_sway = false
	bg.scroll_speed = 32.0
	bg.set_style(_sky_theme)
	bg.set_altitude_haze(0.0)
	if _sky_theme == 0 and bg.has_method("reset_tsunami_skyline"):
		# 3面開幕：左(+Z)=点灯する稼働塔＆正常電波塔 → 中央=停電＆折れ電波塔 → 右(-Z)=津波直撃の半壊ビル群!
		bg.reset_tsunami_skyline(12.0)
	bg.set_hero_tower(true, -50.0)
	bg.set_camera_orbit(90.0, 17.0, 22.0, 27.5, 8.8)
	_step_side_to_topdown(0.0)
	queue_redraw()

## ② 戦闘中の疑似3D敵飛来（自機操作・ショットを一切止めない!）
func play_mid_stage_raid(duration : float = 4.4, enemy_tex : Texture2D = null) -> void:
	stop_all()
	_mode = Mode.MID_STAGE_RAID
	_t = 0.0
	_dur = duration
	_raid_emitted = false
	_enemy_tex = enemy_tex if enemy_tex else _DEFAULT_ENEMY_TEX
	z_index = -4 # 敵・自機・弾の背後に奥行きパース＋奥の飛来機を描く
	_spawn_enemy_sprites(5)
	queue_redraw()

## ③ 1面開幕の締め：背後から実敵ドット絵の迎撃編隊が追い抜いて布陣!
func play_vanguard_pursuit(duration : float = 2.5, enemy_tex : Texture2D = null) -> void:
	stop_all()
	_mode = Mode.VANGUARD_PURSUIT
	_t = 0.0
	_dur = duration
	_raid_emitted = false
	_enemy_tex = enemy_tex if enemy_tex else _DEFAULT_ENEMY_TEX
	z_index = 18
	_spawn_enemy_sprites(6)
	queue_redraw()

## ④ 横視点から実敵ドット絵編隊が飛来→カメラがぐるっとトップダウンへ回ってバトル開始!
func play_side_intercept(player : Node2D, enemy_tex : Texture2D = null, enemy_count : int = 3, sky_theme : int = 0, duration : float = 3.4, enemy_scale : float = 1.15, enemy_faces_up : bool = false) -> void:
	stop_all()
	_mode = Mode.SIDE_INTERCEPT
	_t = 0.0
	_dur = maxf(duration, 1.8)
	_sky_theme = sky_theme
	_player = player
	_raid_emitted = false
	_enemy_tex = enemy_tex if enemy_tex else _DEFAULT_ENEMY_TEX
	_enemy_scale = enemy_scale
	_enemy_faces_up = enemy_faces_up
	_cloud_flash_a = 0.0
	_cloud_break_fired = false
	_intercept_enemy_angs.clear()
	for _i in maxi(enemy_count, 1):
		_intercept_enemy_angs.append(PI)
	z_index = 25

	if is_instance_valid(_player):
		_was_player_processing = _player.is_physics_processing()
		_player.set_physics_process(false)
		_player.visible = false
		if _player.has_method("begin_guard"):
			_player.begin_guard()
			_player_guarded = true

	_spawn_real_player_sprite()
	_spawn_enemy_sprites(maxi(enemy_count, 1))
	for sp in _enemy_sprites:
		sp.z_index = 2
	_intercept_fg_fx = _InterceptOverlayFX.new()
	_intercept_fg_fx.owner_dir = self
	_intercept_fg_fx.z_index = 4 # 敵機スプライト(2)より手前に白いソニックブーム輪＋紅蓮ロックオン枠を描画!
	add_child(_intercept_fg_fx)

	var bg := _active_backdrop()
	if bg == null:
		_temp_backdrop = _Pixel3DBackdrop.new()
		_temp_backdrop.set_show_sky(true)
		var host := get_parent() if get_parent() else self
		host.add_child(_temp_backdrop)
		_temp_backdrop.z_index = -4 # SkyBackground(-20)より手前、Player(0..2)・Enemy(0)より奥!
		bg = _temp_backdrop
	bg.visible = true
	bg.intensity = 1.0
	bg.auto_sway = false
	bg.scroll_speed = 36.0
	bg.set_style(_sky_theme)
	bg.set_hero_tower(false, 0.0)
	bg.set_camera_orbit(90.0, 14.0, 6.0, 21.0, 6.0)
	_step_side_intercept(0.0)
	queue_redraw()

## ⑤ 2面開幕専用：左側斜めカメラで雲の中から降下 → 電線・架線門・線路＆遠景の都市シルエット → 少しずつトップダウンへ移行!
func play_stage2_rail_descent(player : Node2D, duration : float = 4.6) -> void:
	stop_all()
	_mode = Mode.STAGE2_RAIL_DESCENT
	_t = 0.0
	_dur = maxf(duration, 3.0)
	_sky_theme = 1
	_player = player
	_cloud_scroll = 0.0
	_cloud_drift = 0.0
	_cloud_flash_a = 0.0
	_cloud_break_fired = false
	z_index = 25

	if is_instance_valid(_player):
		_was_player_processing = _player.is_physics_processing()
		_player.set_physics_process(false)
		_player.visible = false
		if _player.has_method("begin_guard"):
			_player.begin_guard()
			_player_guarded = true

	_spawn_real_player_sprite()
	_spawn_cloud_layer()

	var bg := _active_backdrop()
	if bg == null:
		_temp_backdrop = _Pixel3DBackdrop.new()
		_temp_backdrop.set_show_sky(true)
		var host := get_parent() if get_parent() else self
		host.add_child(_temp_backdrop)
		_temp_backdrop.z_index = -4 # RailGround(-10)・RailPerspective(-6)より手前、Player(0..2)より奥!
		bg = _temp_backdrop
	bg.visible = true
	bg.intensity = 1.0
	bg.auto_sway = false
	bg.scroll_speed = 36.0
	bg.set_style(1) # CITY_INDUSTRIAL
	if bg.has_method("set_rail_corridor_mode"):
		bg.set_rail_corridor_mode(true)
	bg.set_hero_tower(false, 0.0)
	bg.set_camera_orbit(-62.0, 26.0, -9.0, 25.5, 19.0)
	_step_stage2_rail_descent(0.0)
	queue_redraw()

## ⑥ 4面開幕専用（案A）：静寂の縦穴ダイブ — 雲割れ → 高俯角トップダウン3D排気シャフトを無音滑空 → 底部ハッチ開放＆紅蓮再点火!
func play_stage4_shaft_dive(player : Node2D, duration : float = 4.9) -> void:
	stop_all()
	_mode = Mode.STAGE4_SHAFT_DIVE
	_t = 0.0
	_dur = maxf(duration, 3.2)
	_sky_theme = 2
	_player = player
	_cloud_scroll = 0.0
	_cloud_drift = 0.0
	_cloud_flash_a = 0.0
	_shaft_ignite_fired = false
	_shaft_ignite_t = -1.0
	z_index = 25

	_cam_ref = get_viewport().get_camera_2d()
	if _cam_ref:
		_cam_base_zoom = _cam_ref.zoom
		_cam_zoom_saved = true

	if is_instance_valid(_player):
		_was_player_processing = _player.is_physics_processing()
		_player.set_physics_process(false)
		_player.visible = false
		if _player.has_method("begin_guard"):
			_player.begin_guard()
			_player_guarded = true

	_spawn_real_player_sprite()
	_spawn_cloud_layer()

	var bg := _active_backdrop()
	var has_live_stage_bg := get_tree().get_first_node_in_group("background_scroller") != null
	if bg == null:
		_temp_backdrop = _Pixel3DBackdrop.new()
		_temp_backdrop.set_show_sky(not has_live_stage_bg)
		var host := get_parent() if get_parent() else self
		host.add_child(_temp_backdrop)
		_temp_backdrop.z_index = 10 # Stage4 の Scroller(0)・NucleoAmbience(0) より確実に手前、雲(22)・自機(27)より奥!
		bg = _temp_backdrop
	bg.visible = true
	bg.intensity = 1.0
	bg.auto_sway = false
	bg.scroll_speed = 18.0
	bg.set_style(2) # FORTRESS_CRIMSON
	if bg.has_method("set_shaft_dive_mode"):
		# 4面本編(BackgroundScroller あり)ではハッチ底部を実透過にし、開いた扉の隙間から本物の Stage4 が直接見える!
		bg.set_shaft_dive_mode(true, has_live_stage_bg)
	if bg.has_method("set_shaft_hatch"):
		bg.set_shaft_hatch(0.0, -66.0)
	bg.set_hero_tower(false, 0.0)
	bg.set_camera_orbit(0.0, 84.5, 0.0, 19.5, 0.0)
	_step_stage4_shaft_dive(0.0)
	queue_redraw()

## ⑦ 4面中盤専用（案B改）：疑似3D隔壁ブチ破り突破 — 3枚の閉鎖シャッター壁をイグナイト突撃で粉砕 → 第3隔壁で白黒＋紅蓮1色カット!
func play_stage4_breach(player : Node2D, duration : float = 3.6, end_pos : Vector2 = Vector2.INF) -> void:
	stop_all()
	_mode = Mode.STAGE4_BREACH
	_t = 0.0
	_dur = maxf(duration, 2.8)
	_sky_theme = 2
	_player = player
	_cloud_flash_a = 0.0
	_breach_smashed = [false, false, false]
	_breach_slammed = [false, false, false]
	_breach_sparks.clear()
	_breach_shock_t = -1.0
	_breach_ram_power = 0.0
	var view := CameraView.visible_rect(self)
	_breach_start_pos = player.global_position if is_instance_valid(player) else Vector2(view.get_center().x, view.position.y + view.size.y * 0.72)
	_breach_has_end_pos = is_finite(end_pos.x) and is_finite(end_pos.y)
	_breach_end_pos = end_pos if _breach_has_end_pos else _breach_start_pos
	z_index = 25

	_cam_ref = get_viewport().get_camera_2d()
	if _cam_ref:
		_cam_base_zoom = _cam_ref.zoom
		_cam_zoom_saved = true

	if is_instance_valid(_player):
		_was_player_processing = _player.is_physics_processing()
		_player.set_physics_process(false)
		_player.visible = false
		if _player.has_method("begin_guard"):
			_player.begin_guard()
			_player_guarded = true

	_spawn_real_player_sprite()

	var bg := _active_backdrop()
	if bg == null:
		_temp_backdrop = _Pixel3DBackdrop.new()
		_temp_backdrop.set_show_sky(true)
		var host := get_parent() if get_parent() else self
		host.add_child(_temp_backdrop)
		_temp_backdrop.z_index = 10 # Stage4 の Scroller(0)・NucleoAmbience(0) より確実に手前、雲(22)・自機(27)より奥!
		bg = _temp_backdrop
	bg.visible = true
	bg.intensity = 1.0
	bg.auto_sway = false
	bg.scroll_speed = 42.0
	bg.set_style(2) # FORTRESS_CRIMSON
	if bg.has_method("set_breach_corridor_mode"):
		bg.set_breach_corridor_mode(true)
	if bg.has_method("reset_breach_walls"):
		bg.reset_breach_walls()
	bg.set_hero_tower(false, 0.0)
	bg.set_camera_orbit(0.0, 89.6, 0.0, 22.0, 0.0)
	_step_stage4_breach(0.0)
	queue_redraw()

## テスト・スクリーンショット用：指定秒数の状態へ即座にシーク
func seek_for_test(t_sec : float) -> void:
	_manual_step = true
	_t = clampf(t_sec, 0.0, _dur)
	match _mode:
		Mode.SIDE_TO_TOPDOWN:
			_step_side_to_topdown(0.016)
		Mode.MID_STAGE_RAID:
			_step_mid_stage_raid()
		Mode.VANGUARD_PURSUIT:
			_step_vanguard_pursuit()
		Mode.SIDE_INTERCEPT:
			_step_side_intercept(0.016)
		Mode.STAGE2_RAIL_DESCENT:
			_step_stage2_rail_descent(0.016)
		Mode.STAGE4_SHAFT_DIVE:
			_step_stage4_shaft_dive(0.016)
		Mode.STAGE4_BREACH:
			_step_stage4_breach(0.016)
	queue_redraw()

## スキップや中断時に全リソースを安全に片付け、実自機を即座に復帰する
func stop_all() -> void:
	if (_mode == Mode.SIDE_TO_TOPDOWN or _mode == Mode.SIDE_INTERCEPT or _mode == Mode.STAGE2_RAIL_DESCENT or _mode == Mode.STAGE4_SHAFT_DIVE or _mode == Mode.STAGE4_BREACH) and is_instance_valid(_player):
		_player.visible = true
		_player.set_physics_process(_was_player_processing)
		if _player_guarded and _player.has_method("end_guard"):
			_player.end_guard()
			if _player.has_method("start_invincibility"):
				_player.start_invincibility(0.6)
		_player_guarded = false
	_manual_step = false
	if _cam_zoom_saved and is_instance_valid(_cam_ref):
		_cam_ref.zoom = _cam_base_zoom
		_cam_zoom_saved = false
	if is_instance_valid(_ship_sprite):
		_ship_sprite.queue_free()
		_ship_sprite = null
	if is_instance_valid(_swan_node):
		_swan_node.queue_free()
		_swan_node = null
	if is_instance_valid(_swan_fx):
		_swan_fx.queue_free()
		_swan_fx = null
	if is_instance_valid(_side_puff_fx):
		_side_puff_fx.queue_free()
		_side_puff_fx = null
	if is_instance_valid(_side_fg_fx):
		_side_fg_fx.queue_free()
		_side_fg_fx = null
	if is_instance_valid(_intercept_fg_fx):
		_intercept_fg_fx.queue_free()
		_intercept_fg_fx = null
	_swan_alpha = 0.0
	_climb_boom_fired = false
	_climb_boom_t = -1.0
	_climb_power = 0.0
	_cloud_entry_veil = 0.0
	_pierce_ring_t = -1.0
	_pierce_puffs.clear()
	if is_instance_valid(_cloud_rect):
		_cloud_rect.queue_free()
		_cloud_rect = null
		_cloud_mat = null
	for s in _enemy_sprites:
		if is_instance_valid(s):
			s.queue_free()
	_enemy_sprites.clear()
	if is_instance_valid(_temp_backdrop):
		_temp_backdrop.queue_free()
		_temp_backdrop = null
	if is_instance_valid(backdrop):
		backdrop.visible = true
		if backdrop.has_method("clear_tsunami_skyline_lock"):
			backdrop.clear_tsunami_skyline_lock()
		if backdrop.has_method("set_rail_corridor_mode"):
			backdrop.set_rail_corridor_mode(false)
		if backdrop.has_method("set_shaft_dive_mode"):
			backdrop.set_shaft_dive_mode(false)
		if backdrop.has_method("set_breach_corridor_mode"):
			backdrop.set_breach_corridor_mode(false)
		backdrop.set_hero_tower(false, 0.0)
		backdrop.set_altitude_haze(0.0)
		backdrop.set_camera_pose(90.0, 0.0)
		backdrop.scroll_speed = 15.0
		backdrop.auto_sway = true
		if keep_external_backdrop:
			backdrop.intensity = 1.0
	_mode = Mode.IDLE
	_t = 0.0
	z_index = 25
	queue_redraw()

func _active_backdrop() -> Node:
	if is_instance_valid(backdrop):
		return backdrop
	if is_instance_valid(_temp_backdrop):
		return _temp_backdrop
	return null

func _spawn_real_player_sprite() -> void:
	_ship_sprite = Sprite2D.new()
	_ship_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ship_sprite.z_index = 2
	var src : Sprite2D = null
	if is_instance_valid(_player):
		src = _player.get_node_or_null("Sprite2D") as Sprite2D
	if src and src.texture:
		_ship_sprite.texture = src.texture
		_ship_sprite.hframes = src.hframes
		_ship_sprite.vframes = src.vframes
		_ship_sprite.frame = src.frame
		_ship_sprite.region_enabled = src.region_enabled
		_ship_sprite.region_rect = src.region_rect
		_ship_base_scale = src.scale
	else:
		_ship_sprite.texture = _FALLBACK_PLAYER_TEX
		_ship_base_scale = Vector2(0.75, 0.75)
	add_child(_ship_sprite)

## 3面開幕の遠景を横切るブラックスワンの影（実機体スプライト合成・遠方シルエット）
func _spawn_distant_black_swan() -> void:
	_swan_node = Node2D.new()
	_swan_node.z_as_relative = false
	_swan_node.z_index = 14 # 3D背景(-10)の手前、雲海(22)や自機(27)より奥の遠景レイヤー!
	_swan_node.visible = false
	var wings := Sprite2D.new()
	wings.texture = _SWAN_WINGS_TEX
	wings.hframes = 6
	wings.frame = 0
	wings.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wings.modulate = Color(0.11, 0.14, 0.24, 0.92)
	_swan_node.add_child(wings)
	var body := Sprite2D.new()
	body.texture = _SWAN_BODY_TEX
	body.hframes = 6
	body.frame = 0
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.modulate = Color(0.14, 0.17, 0.28, 0.95)
	_swan_node.add_child(body)
	add_child(_swan_node)
	_swan_fx = _SwanTrailFX.new()
	_swan_fx.owner_dir = self
	_swan_fx.z_as_relative = false
	_swan_fx.z_index = 13 # ブラックスワン本体(14)の直後、雲海(22)・自機(25..27)より奥!
	add_child(_swan_fx)

func _spawn_cloud_layer() -> void:
	_cloud_rect = ColorRect.new()
	_cloud_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud_rect.z_as_relative = false
	_cloud_rect.z_index = 22 # 3D背景(-10)の手前、実自機スプライト(27)の背後で雲を突き抜ける!
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = _CLOUD_SHADER
	# テーマ別のドット絵雲パレット（Stage 3 は SkyBackground の夕暮れ桃雲・藤影と完全一致!）
	match _sky_theme:
		0:
			_cloud_mat.set_shader_parameter("sky_color", Color(0.46, 0.56, 0.72, 1.0))
			_cloud_mat.set_shader_parameter("cloud_color", Color(0.96, 0.68, 0.54, 1.0))
			_cloud_mat.set_shader_parameter("shadow_color", Color(0.62, 0.46, 0.54, 1.0))
		1:
			_cloud_mat.set_shader_parameter("sky_color", Color(0.18, 0.22, 0.28, 1.0))
			_cloud_mat.set_shader_parameter("cloud_color", Color(0.92, 0.94, 0.97, 1.0))
			_cloud_mat.set_shader_parameter("shadow_color", Color(0.42, 0.46, 0.52, 1.0))
		_:
			_cloud_mat.set_shader_parameter("sky_color", Color(0.24, 0.08, 0.11, 1.0))
			_cloud_mat.set_shader_parameter("cloud_color", Color(0.92, 0.46, 0.38, 1.0))
			_cloud_mat.set_shader_parameter("shadow_color", Color(0.36, 0.14, 0.18, 1.0))
	_cloud_mat.set_shader_parameter("coverage", 0.0)
	_cloud_mat.set_shader_parameter("sky_alpha", 0.0)
	_cloud_mat.set_shader_parameter("opacity", 0.0)
	_cloud_mat.set_shader_parameter("cloud_scale", 1.75)
	_cloud_mat.set_shader_parameter("pixel_size", 2.0)
	_cloud_mat.set_shader_parameter("color_steps", 6.0)
	_cloud_rect.material = _cloud_mat
	_cloud_rect.visible = false
	add_child(_cloud_rect)

func _spawn_enemy_sprites(count : int) -> void:
	for i in count:
		var sp := Sprite2D.new()
		sp.texture = _enemy_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.visible = false
		add_child(sp)
		_enemy_sprites.append(sp)

func _process(delta : float) -> void:
	if _mode == Mode.IDLE or _manual_step:
		return
	_t += delta
	match _mode:
		Mode.SIDE_TO_TOPDOWN:
			_step_side_to_topdown(delta)
		Mode.MID_STAGE_RAID:
			_step_mid_stage_raid()
		Mode.VANGUARD_PURSUIT:
			_step_vanguard_pursuit()
		Mode.SIDE_INTERCEPT:
			_step_side_intercept(delta)
		Mode.STAGE2_RAIL_DESCENT:
			_step_stage2_rail_descent(delta)
		Mode.STAGE4_SHAFT_DIVE:
			_step_stage4_shaft_dive(delta)
		Mode.STAGE4_BREACH:
			_step_stage4_breach(delta)

	if _t >= _dur:
		stop_all()
		finished.emit()
		return
	queue_redraw()

static func _ease_out(u : float) -> float:
	var k := 1.0 - u
	return 1.0 - k * k * k

static func _ease_in_out(u : float) -> float:
	return 2.0 * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 2.0) * 0.5

# =====================================================================
# MODE 1: 真横3D飛行 → 巨大塔をぐるっと旋回 → ソニックブーム垂直急上昇("ビューーん!!") → 雲を貫いてトップダウン着地!
# =====================================================================
func _step_side_to_topdown(delta : float) -> void:
	var view := CameraView.visible_rect(self)
	var s := maxf(_dur / 4.95, 0.5)
	var t1 := 1.05 * s # Beat 1 終了：横斜め高速飛行＆ブラックスワン遠景通過
	var t2 := 2.40 * s # Beat 2 終了：海にそびえ立つ主塔をぐるっと回り込み→下中央で真上へ構える
	var t3 := 3.70 * s # Beat 3 終了：ソニックブーム垂直急上昇("ビューーん!!")で厚い雲層へ突入→突き抜け!
	var t_cloud_in := 1.95 * s

	var orbit_raw := clampf((_t - t1) / maxf(t2 - t1, 0.01), 0.0, 1.0)
	var orbit_u := _ease_in_out(orbit_raw)
	var climb_raw := clampf((_t - t2) / maxf(t3 - t2, 0.01), 0.0, 1.0)
	var climb_u := _ease_in_out(climb_raw)
	var break_raw := clampf((_t - t3) / maxf(_dur - t3, 0.4), 0.0, 1.0)
	var break_u := _ease_out(break_raw)

	var bg := _active_backdrop()
	if bg:
		if _t < t1:
			# Beat 1: 真横〜斜め高速飛行（左＝稼働塔 → 右へ行くほど荒廃＆津波半壊ビルが増え、海にそびえ立つ主塔へ迫る!）
			var ap := clampf(_t / maxf(t1, 0.01), 0.0, 1.0)
			bg.visible = true
			bg.intensity = 1.0
			bg.set_camera_orbit(90.0, 17.0, 22.0, 27.5, 8.8)
			bg.set_hero_tower(true, lerpf(-48.0, 0.0, ap))
			bg.scroll_speed = 36.0
		elif _t < t2:
			# Beat 2: 海にそびえ立つ巨大主塔をぐるっと回り込むオービット!
			var az := lerpf(90.0, 265.0, orbit_u)
			var el := lerpf(17.0, 36.0, orbit_u)
			var roll := lerpf(22.0, -12.0, orbit_u)
			var rad := lerpf(27.5, 21.0, sin(orbit_u * PI * 0.85))
			var piv_y := lerpf(8.8, 9.8, orbit_u)
			bg.visible = true
			bg.intensity = 1.0
			bg.set_camera_orbit(az, el, roll, rad, piv_y)
			bg.set_hero_tower(true, 0.0)
			bg.scroll_speed = lerpf(32.0, 6.0, sin(orbit_u * PI))
		elif _t < t3:
			# Beat 3: 自機の垂直ソニックブーム上昇に合わせてカメラが真上(87°)へ急ピッチ！塔が足元へ一気に遠ざかる!
			var az := lerpf(265.0, 360.0, climb_u)
			var el := lerpf(36.0, 87.0, climb_u)
			var roll := lerpf(-12.0, 0.0, climb_u)
			var rad := lerpf(21.0, 26.5, climb_u)
			var piv_y := lerpf(9.8, 0.0, climb_u)
			bg.visible = true
			bg.intensity = 1.0
			bg.set_camera_orbit(az, el, roll, rad, piv_y)
			bg.set_hero_tower(true, lerpf(0.0, 58.0, climb_raw * climb_raw))
			bg.scroll_speed = lerpf(14.0, 88.0, climb_raw * climb_raw)
		else:
			# Beat 4: 分厚い雲の奥で完全にトップダウン背景へ切替（フェードアウトなし！）
			if keep_external_backdrop and bg == backdrop:
				bg.visible = true
				bg.intensity = 1.0
				bg.set_hero_tower(false, 0.0)
				bg.set_camera_pose(90.0, 0.0)
				bg.scroll_speed = 16.0
			else:
				bg.visible = false

	# 2) ドット絵雲海レイヤー（1.95s から段々と濃くなり、Beat 3 の垂直急上昇で雲層へ突入 → Beat 4 で貫通＆開放!）
	if is_instance_valid(_cloud_rect) and _cloud_mat:
		var padded := view.grow(120.0)
		_cloud_rect.global_position = padded.position
		_cloud_rect.size = padded.size
		_cloud_mat.set_shader_parameter("aspect", padded.size.x / maxf(padded.size.y, 1.0))
		_cloud_mat.set_shader_parameter("rect_size", padded.size)

		if _t < t_cloud_in:
			_cloud_rect.visible = false
		elif _t < t3:
			# 急に雲が出ないよう、1.75秒かけて opacity(pow 1.75) と coverage(0.20→1.08) を段々と濃くする!
			var enter_u := clampf((_t - t_cloud_in) / maxf(t3 - t_cloud_in, 0.01), 0.0, 1.0)
			var smooth_u := _ease_in_out(enter_u)
			_cloud_rect.visible = true
			_cloud_drift += lerpf(1.6, 0.06, enter_u) * delta
			_cloud_scroll += lerpf(0.65, 5.4, enter_u * enter_u) * delta
			_cloud_mat.set_shader_parameter("drift", _cloud_drift)
			_cloud_mat.set_shader_parameter("scroll", _cloud_scroll)
			_cloud_mat.set_shader_parameter("coverage", lerpf(0.20, 1.08, smooth_u))
			_cloud_mat.set_shader_parameter("sky_alpha", pow(clampf((enter_u - 0.50) / 0.50, 0.0, 1.0), 1.5))
			_cloud_mat.set_shader_parameter("opacity", pow(enter_u, 1.75))
		else:
			# 雲を突き抜けた瞬間! 勢いよく下へ雲が裂け、Stage 3 本編のトップダウン空(SkyBackground)が開ける!
			var clear_u := clampf(break_raw / 0.84, 0.0, 1.0)
			_cloud_rect.visible = clear_u < 0.99
			_cloud_scroll += lerpf(6.0, 1.3, break_u) * delta
			_cloud_mat.set_shader_parameter("drift", _cloud_drift)
			_cloud_mat.set_shader_parameter("scroll", _cloud_scroll)
			_cloud_mat.set_shader_parameter("coverage", lerpf(1.08, 0.04, pow(clear_u, 1.10)))
			_cloud_mat.set_shader_parameter("sky_alpha", lerpf(1.0, 0.0, pow(clampf(clear_u * 1.32, 0.0, 1.0), 1.15)))
			_cloud_mat.set_shader_parameter("opacity", clampf(1.0 - pow(clear_u, 1.35), 0.0, 1.0))

	if _cloud_flash_a > 0.0:
		_cloud_flash_a = maxf(_cloud_flash_a - delta * 1.20, 0.0)

	# 雲突入〜ブチ抜きのカメラズーム演出（急上昇でぐっと寄り、雲を貫いた瞬間にワイドへ開く!）
	if _cam_zoom_saved and is_instance_valid(_cam_ref):
		if _t >= t2 and _t < t3:
			_cam_ref.zoom = _cam_base_zoom * lerpf(1.0, 1.12, climb_raw * climb_raw)
		elif _t >= t3:
			var z_mul : float
			if break_raw < 0.32:
				z_mul = lerpf(1.12, 0.93, _ease_out(break_raw / 0.32))
			else:
				z_mul = lerpf(0.93, 1.0, _ease_in_out((break_raw - 0.32) / 0.68))
			_cam_ref.zoom = _cam_base_zoom * z_mul

	# 3) 実自機スプライトの軌跡：塔をぐるっと旋回 → 下中央からソニックブーム垂直急上昇("ビューーん!!") → 雲貫通 → トップダウン定位置へ!
	var side_proj_ang : float = bg.get_projected_forward_angle() if (bg and _t < t1 + 0.03) else _side_end_ang
	var target_pos := Vector2(view.position.x + view.size.x * 0.50, view.position.y + view.size.y * 0.80)
	if is_instance_valid(_player):
		target_pos = _player.global_position
	var cx := view.position.x + view.size.x * 0.50
	var launch_pos := Vector2(cx, view.position.y + view.size.y * 0.78)
	var apex_pos := Vector2(cx, view.position.y + view.size.y * 0.16)

	var fx : float
	var fy : float
	var zoom_s : float
	var sx_mul := 1.0
	var sy_mul := 1.0
	_climb_power = 0.0
	_cloud_entry_veil = 0.0

	if _t < t1:
		var bob := 1.0 - clampf((_t - t1 * 0.72) / maxf(t1 * 0.28, 0.01), 0.0, 1.0)
		fx = view.position.x + view.size.x * 0.30 + sin(_t * 3.0) * 3.0 * bob
		fy = view.position.y + view.size.y * 0.60 + cos(_t * 2.4) * 3.0 * bob
		_flight_ang = side_proj_ang
		_side_end_ang = side_proj_ang
		zoom_s = 1.36
		sx_mul = 0.74
		sy_mul = 1.12
	elif _t < t2:
		# Beat 2: 主塔をぐるっと回り込みながら下中央(launch_pos)へ潜り込み、機首を真上(-90°)へ揃える!
		var p0 := Vector2(view.position.x + view.size.x * 0.30, view.position.y + view.size.y * 0.60)
		var p1 := Vector2(view.position.x + view.size.x * 0.72, view.position.y + view.size.y * 0.54)
		var p2 := Vector2(view.position.x + view.size.x * 0.56, view.position.y + view.size.y * 0.78)
		var iu := 1.0 - orbit_u
		var curve_pos := (iu * iu * iu) * p0 + (3.0 * iu * iu * orbit_u) * p1 + (3.0 * iu * orbit_u * orbit_u) * p2 + (orbit_u * orbit_u * orbit_u) * launch_pos
		fx = curve_pos.x
		fy = curve_pos.y
		_flight_ang = lerpf(_side_end_ang, -PI * 0.5, orbit_u)
		zoom_s = lerpf(1.36, 1.16, orbit_u)
		var bank_s := clampf((1.0 - orbit_u) + sin(orbit_u * PI) * 0.22, 0.0, 1.0)
		sx_mul = lerpf(1.0, 0.74, bank_s)
		sy_mul = lerpf(1.0, 1.12, bank_s)
	elif _t < t3:
		# Beat 3: ソニックブーム炸裂 → 画面下から真上へ"ビューーん!!"と超音速急上昇して雲層へ突入!
		if not _climb_boom_fired:
			_climb_boom_fired = true
			_climb_boom_t = 0.0
			_climb_boom_pos = launch_pos
			_cloud_flash_a = maxf(_cloud_flash_a, 0.14 * GameSettings.flash_scale())
			var cam := StageCamera.of(self)
			if cam:
				cam.shake(4.5, 0.28)
		var peak_env := sin(climb_raw * PI)
		_climb_power = clampf(sin(minf(climb_raw * 1.18, 1.0) * PI), 0.18, 1.0)
		if climb_raw < 0.08:
			# 0.10秒のタメ（アフターバーナー最大点火＆衝撃波リング炸裂の溜め）
			var sq := sin((climb_raw / 0.08) * PI * 0.5)
			fx = launch_pos.x
			fy = lerpf(launch_pos.y, view.position.y + view.size.y * 0.80, sq)
		else:
			var fly_u := clampf((climb_raw - 0.08) / 0.92, 0.0, 1.0)
			var rocket_u := 1.0 - pow(1.0 - fly_u, 2.15)
			fx = cx + sin(_t * 76.0) * 1.4 * peak_env
			fy = lerpf(view.position.y + view.size.y * 0.80, apex_pos.y, rocket_u)
		_flight_ang = -PI * 0.5
		zoom_s = lerpf(1.16, 0.96, climb_raw)
		sx_mul = lerpf(1.0, 0.90, peak_env)
		sy_mul = lerpf(1.0, 1.18, peak_env)
		# 雲天井へ突っ込む直前(終盤34%)、自機が夕焼け雲の靄へ溶け込むように包まれ、“雲を貫く直前”を自然に演出!
		var veil_u := clampf((climb_raw - 0.66) / 0.34, 0.0, 1.0)
		_cloud_entry_veil = pow(veil_u, 1.45) * 0.72
	else:
		# Beat 4: 雲を貫通!! 衝撃波＆ドット雲塊を吹き飛ばしてトップダウン視点へ抜け、戦闘定位置へ滑らかに着地!
		if not _cloud_break_fired:
			_cloud_break_fired = true
			_cloud_flash_a = 0.24 * GameSettings.flash_scale()
			_pierce_ring_t = 0.0
			_pierce_pos = apex_pos
			_spawn_cloud_pierce_puffs(apex_pos)
			var cam := StageCamera.of(self)
			if cam:
				cam.shake(5.5, 0.24)
		_climb_power = (1.0 - clampf(break_raw / 0.42, 0.0, 1.0)) * 0.75
		_flight_ang = -PI * 0.5
		if break_raw < 0.10:
			var crest_u := _ease_out(break_raw / 0.10)
			fx = apex_pos.x
			fy = lerpf(apex_pos.y, view.position.y + view.size.y * 0.145, crest_u)
			zoom_s = lerpf(0.96, 1.02, crest_u)
		elif break_raw < 0.82:
			var desc_u := _ease_in_out((break_raw - 0.10) / 0.72)
			var crest_pos := Vector2(apex_pos.x, view.position.y + view.size.y * 0.145)
			var cur := crest_pos.lerp(target_pos, desc_u)
			fx = cur.x
			fy = cur.y
			zoom_s = lerpf(1.02, 1.0, desc_u)
		else:
			fx = target_pos.x
			fy = target_pos.y
			zoom_s = 1.0

	# ソニックブーム発射リング・雲貫通リング・雲破片パーティクルの更新
	if _climb_boom_t >= 0.0:
		_climb_boom_t += delta / 0.62
		if _climb_boom_t > 1.0:
			_climb_boom_t = -1.0
	if _pierce_ring_t >= 0.0:
		_pierce_ring_t += delta / 0.76
		if _pierce_ring_t > 1.0:
			_pierce_ring_t = -1.0
	var pi := _pierce_puffs.size() - 1
	while pi >= 0:
		var pf : Dictionary = _pierce_puffs[pi]
		pf["life"] = float(pf["life"]) - delta
		if float(pf["life"]) <= 0.0:
			_pierce_puffs.remove_at(pi)
		else:
			var v : Vector2 = pf["vel"]
			pf["pos"] = Vector2(pf["pos"]) + v * delta
			pf["vel"] = Vector2(v.x * pow(0.18, delta), v.y + 420.0 * delta)
		pi -= 1

	# 雲が完全に晴れ、自機が定位置へ収まった瞬間(break_raw >= 0.84)に実自機へ1:1シームレスバトンタッチ!
	if is_instance_valid(_player) and break_raw >= 0.84 and not _player.visible:
		_player.visible = true
		_player.set_physics_process(_was_player_processing)

	# 4) 3面開幕の遠景：自機のずっと奥の上空をブラックスワンの影がソニックブーム＋飛行機雲を引きながら疾走!
	if is_instance_valid(_swan_node):
		if _sky_theme == 0 and _t >= 0.06 * s and _t <= 2.25 * s:
			var su := clampf((_t - 0.06 * s) / (2.05 * s), 0.0, 1.0)
			var s_from := Vector2(view.position.x - 45.0, view.position.y + view.size.y * 0.42)
			var s_to := Vector2(view.end.x + 85.0, view.position.y + view.size.y * 0.06)
			_swan_pos = s_from.lerp(s_to, su)
			_swan_ang = (s_to - s_from).angle()
			var a_in := clampf(su / 0.12, 0.0, 1.0)
			var a_out := 1.0 - clampf((_t - 1.98 * s) / (0.27 * s), 0.0, 1.0)
			_swan_alpha = a_in * a_out
			_swan_node.visible = _swan_alpha > 0.01
			_swan_node.global_position = Vector2(roundf(_swan_pos.x), roundf(_swan_pos.y))
			# BlackSwan のスプライトは上向き(-Y = -PI/2)なので、+PI/2 で進行角(-22° 右斜め上)に機首を完全一致させる!
			_swan_node.rotation = _swan_ang + PI * 0.5
			_swan_node.scale = Vector2(0.24, 0.28)
			_swan_node.modulate.a = _swan_alpha
		else:
			_swan_node.visible = false
			_swan_alpha = 0.0
	if is_instance_valid(_swan_fx):
		_swan_fx.queue_redraw()
	if is_instance_valid(_side_puff_fx):
		_side_puff_fx.queue_redraw()
	if is_instance_valid(_side_fg_fx):
		_side_fg_fx.queue_redraw()

	if is_instance_valid(_ship_sprite):
		var handed_off := is_instance_valid(_player) and _player.visible
		_ship_sprite.visible = not handed_off
		if not handed_off:
			_ship_sprite.global_position = Vector2(roundf(fx), roundf(fy))
			_ship_sprite.rotation = _flight_ang + PI * 0.5
			_ship_sprite.scale = Vector2(_ship_base_scale.x * zoom_s * sx_mul, _ship_base_scale.y * zoom_s * sy_mul)
			if _cloud_entry_veil > 0.01:
				var m := Color.WHITE.lerp(Color(0.98, 0.78, 0.66, 1.0), _cloud_entry_veil * 0.68)
				m.a = lerpf(1.0, 0.56, _cloud_entry_veil)
				_ship_sprite.modulate = m
			else:
				_ship_sprite.modulate = Color.WHITE

## 3面開幕：雲を貫通した瞬間に四方へ飛び散る 2px 積雲パフ（puff_cloud.gdshader）をスポーン
func _spawn_cloud_pierce_puffs(origin : Vector2) -> void:
	_pierce_puffs.clear()
	var count := 24
	for k in count:
		var ang := TAU * float(k) / float(count) + randf_range(-0.15, 0.15)
		var ring_r := randf_range(10.0, 30.0)
		var spd := randf_range(140.0, 360.0)
		var vel := Vector2(cos(ang) * spd * 1.18, sin(ang) * spd * 0.62 + randf_range(75.0, 210.0))
		var life := randf_range(0.62, 1.05)
		_pierce_puffs.append({
			"pos": origin + Vector2(cos(ang) * ring_r, sin(ang) * ring_r * 0.55),
			"vel": vel,
			"life": life,
			"max": life,
			"rad": randf_range(26.0, 48.0),
			"seed": randf(),
			"tone": randf_range(0.28, 0.88),
		})

# =====================================================================
# MODE 2: 戦闘中（操作可能のまま）実敵ドット絵が奥の高度から急接近!
# =====================================================================
func _step_mid_stage_raid() -> void:
	var view := CameraView.visible_rect(self)
	var tilt_in := _ease_out(clampf(_t / 0.65, 0.0, 1.0))
	var tilt_out := 1.0 - _ease_in_out(clampf((_t - (_dur - 1.0)) / 1.0, 0.0, 1.0))
	var tilt := minf(tilt_in, tilt_out)

	# 外部3D背景が繋がっていれば、戦闘中もカメラを一時的に 90°→58°→90° へ傾ける!
	if is_instance_valid(backdrop):
		backdrop.set_camera_pose(lerpf(90.0, 58.0, tilt), 0.0)

	if not _raid_emitted and _t >= 2.75:
		_raid_emitted = true
		var pts : Array[Vector2] = []
		for i in 5:
			var ex := view.get_center().x + float(i - 2) * 58.0
			var ey := view.position.y + 110.0 + absf(float(i - 2)) * 20.0
			pts.append(Vector2(ex, ey))
		raid_arrived.emit(pts)

	var vp_x := view.get_center().x
	var top_y := view.position.y + view.size.y * 0.12
	var ru := clampf((_t - 0.30) / 2.40, 0.0, 1.0)
	var has_spawner := raid_arrived.get_connections().size() > 0

	for i in _enemy_sprites.size():
		var sp := _enemy_sprites[i]
		if not is_instance_valid(sp):
			continue
		var lane := float(i - 2) * 58.0
		var u := clampf((ru - absf(float(i - 2)) * 0.07) / 0.84, 0.0, 1.0)
		if u <= 0.0 or (_raid_emitted and has_spawner):
			sp.visible = false
			continue
		sp.visible = true
		var z := 7.2 - u * 6.2
		var sc := clampf(1.22 / z, 0.18, 1.30)
		var ex := vp_x + lane * (0.28 + 0.72 * _ease_out(u))
		var ey := (top_y + 12.0) + (view.position.y + 110.0 + absf(float(i - 2)) * 20.0 - top_y) * _ease_out(u)
		if _raid_emitted:
			# 実敵スポナー未接続時はフェードせず、画面外へそのまま急旋回離脱!
			var exit_t := maxf(_t - 2.75, 0.0)
			var side := signf(lane) if absf(lane) > 1.0 else 1.0
			ex += side * exit_t * 320.0
			ey -= exit_t * 280.0
			sp.rotation = side * 0.65
		else:
			sp.rotation = 0.0
		sp.global_position = Vector2(roundf(ex), roundf(ey))
		sp.scale = Vector2(sc, sc)
		var haze := _ease_out(u)
		sp.modulate = Color(0.42, 0.48, 0.66, 0.55).lerp(Color.WHITE, haze)

# =====================================================================
# MODE 3: 1面開幕の締め — 背後から実敵ドット絵の迎撃編隊が追い抜いて布陣!
# =====================================================================
func _step_vanguard_pursuit() -> void:
	var view := CameraView.visible_rect(self)
	var has_spawner := raid_arrived.get_connections().size() > 0
	if not _raid_emitted and _t >= 1.90:
		_raid_emitted = true
		var pts : Array[Vector2] = []
		for i in 6:
			var side := -1.0 if i < 3 else 1.0
			var idx := i % 3
			pts.append(Vector2(view.get_center().x + side * (46.0 + float(idx) * 44.0), view.position.y + 92.0 + float(idx) * 22.0))
		raid_arrived.emit(pts)

	var cx := view.get_center().x
	for i in _enemy_sprites.size():
		var sp := _enemy_sprites[i]
		if not is_instance_valid(sp):
			continue
		var side := -1.0 if i < 3 else 1.0
		var idx := i % 3
		var u := clampf((_t - float(idx) * 0.11) / 1.50, 0.0, 1.0)
		if u <= 0.0 or (_raid_emitted and has_spawner):
			sp.visible = false
			continue
		sp.visible = true
		var target_x := cx + side * (46.0 + float(idx) * 44.0)
		var target_y := view.position.y + 92.0 + float(idx) * 22.0
		var ex : float
		var ey : float
		var rot : float
		var sc : float
		if u < 0.72:
			var k := _ease_out(u / 0.72)
			ex = cx + side * (88.0 - float(idx) * 10.0)
			ey = lerpf(view.end.y + 42.0, target_y - 16.0, k)
			rot = PI
			sc = lerpf(1.55, 1.22, k)
		else:
			var k := _ease_in_out((u - 0.72) / 0.28)
			ex = lerpf(cx + side * (88.0 - float(idx) * 10.0), target_x, k)
			ey = lerpf(target_y - 16.0, target_y, k)
			rot = lerpf(PI, 0.0, k)
			sc = lerpf(1.22, 1.30, k)
		if _raid_emitted:
			# 実敵スポナー未接続時はフェードせず、左右上空へそのまま飛び去る!
			var exit_t := maxf(_t - 1.90, 0.0)
			ex += side * exit_t * 360.0
			ey -= exit_t * 240.0
			rot = side * 0.55
		sp.global_position = Vector2(roundf(ex), roundf(ey))
		sp.rotation = rot
		sp.scale = Vector2(sc, sc)
		sp.modulate = Color.WHITE

# =====================================================================
# MODE 4: 横視点から敵編隊が飛来 → カメラがトップダウンへ回ってバトル開始!
# =====================================================================
func _step_side_intercept(delta : float) -> void:
	var view := CameraView.visible_rect(self)
	var face_end := _dur * 0.46
	var orbit_end := _dur * 0.76
	var face_u := clampf(_t / maxf(face_end, 0.01), 0.0, 1.0)
	var orbit_raw := clampf((_t - face_end) / maxf(orbit_end - face_end, 0.01), 0.0, 1.0)
	var orbit_u := _ease_in_out(orbit_raw)
	var done_raw := clampf((_t - orbit_end) / maxf(_dur - orbit_end, 0.01), 0.0, 1.0)
	var done_u := _ease_in_out(done_raw)

	# 1) 3D背景カメラ：真横(az=90°, el=14°)で睨み合い → ぐるっとトップダウン(az=0°, el=89.6°)へ旋回 → 滑らかに本編背景へ溶け込む!
	var bg := _active_backdrop()
	if bg:
		if _t < face_end:
			bg.visible = true
			bg.intensity = 1.0
			bg.set_camera_orbit(90.0, 14.0, 6.0, lerpf(21.5, 19.5, _ease_out(face_u)), 6.0)
			bg.scroll_speed = lerpf(40.0, 26.0, _ease_out(face_u))
		elif _t < orbit_end:
			var az := lerpf(90.0, 0.0, orbit_u)
			var el := lerpf(14.0, 89.6, orbit_u)
			var roll := lerpf(6.0, 0.0, orbit_u)
			var rad := lerpf(19.5, 22.5, orbit_u)
			var piv_y := lerpf(6.0, 0.0, orbit_u)
			bg.visible = true
			bg.intensity = 1.0
			bg.set_camera_orbit(az, el, roll, rad, piv_y)
			bg.scroll_speed = lerpf(26.0, 16.0, orbit_u)
		else:
			if not _cloud_break_fired:
				_cloud_break_fired = true
				_cloud_flash_a = 0.14 * GameSettings.flash_scale()
			if keep_external_backdrop and bg == backdrop:
				bg.visible = true
				bg.intensity = 1.0
				bg.set_camera_pose(90.0, 0.0)
				bg.scroll_speed = 15.0
			else:
				# パッと消さず、真上トップダウンのまま本編の空背景へ滑らかにクロスフェード!
				bg.set_camera_pose(90.0, 0.0)
				bg.scroll_speed = 15.0
				bg.intensity = 1.0 - done_u
				bg.visible = bg.intensity > 0.01

	if _cloud_flash_a > 0.0:
		_cloud_flash_a = maxf(_cloud_flash_a - delta * 1.6, 0.0)

	# 2) 実自機スプライト：左側で右向き(0 rad)飛行 → 旋回しながら実自機位置・上向き(-PI/2)へ着地!
	var player_home := Vector2(view.position.x + view.size.x * 0.50, view.position.y + view.size.y * 0.78)
	if is_instance_valid(_player):
		player_home = _player.global_position
	var p_side := Vector2(view.position.x + view.size.x * 0.23, view.position.y + view.size.y * 0.56 + sin(_t * 4.5) * 3.0)
	var p_ctrl := Vector2(view.position.x + view.size.x * 0.24, view.position.y + view.size.y * 0.80)
	var p_pos : Vector2
	if _t < face_end:
		p_pos = p_side
		_flight_ang = 0.0
	elif _t < orbit_end:
		var iu := 1.0 - orbit_u
		p_pos = (iu * iu) * p_side + (2.0 * iu * orbit_u) * p_ctrl + (orbit_u * orbit_u) * player_home
		_flight_ang = lerpf(0.0, -PI * 0.5, orbit_u)
	else:
		p_pos = player_home
		_flight_ang = -PI * 0.5

	if is_instance_valid(_player) and _t >= orbit_end and not _player.visible:
		_player.visible = true
		_player.set_physics_process(_was_player_processing)

	if is_instance_valid(_ship_sprite):
		var handed_off := is_instance_valid(_player) and _player.visible
		_ship_sprite.visible = not handed_off
		if not handed_off:
			_ship_sprite.global_position = Vector2(roundf(p_pos.x), roundf(p_pos.y))
			_ship_sprite.rotation = _flight_ang + PI * 0.5
			var sc_mul := lerpf(1.24, 1.0, orbit_u)
			_ship_sprite.scale = _ship_base_scale * sc_mul

	# 3) 実敵編隊：画面右外から左向き(PI)にソニックブームを裂いて飛来 → トップダウン布陣へ!
	#    スポナー未接続（Stage3本編など）は途中で突然消さず、上空画面外へ滑らかに旋回上昇して実ボス突入へ繋ぐ!
	var n := _enemy_sprites.size()
	var combat_pts : Array[Vector2] = []
	for i in n:
		var frac := 0.5 if n <= 1 else float(i) / float(n - 1)
		var cx := view.position.x + view.size.x * lerpf(0.28, 0.72, frac)
		var cy := view.position.y + view.size.y * (0.20 + absf(frac - 0.5) * 0.14)
		combat_pts.append(Vector2(cx, cy))

	var has_spawner := raid_arrived.get_connections().size() > 0
	if not _raid_emitted and _t >= orbit_end:
		_raid_emitted = true
		raid_arrived.emit(combat_pts)

	for i in n:
		var sp := _enemy_sprites[i]
		if not is_instance_valid(sp):
			continue
		if _raid_emitted and has_spawner:
			sp.visible = false
			continue
		var frac := 0.5 if n <= 1 else float(i) / float(n - 1)
		var delay := float(i) * 0.08
		var eu := _ease_out(clampf((face_u - delay) / maxf(0.86 - delay, 0.2), 0.0, 1.0))
		var side_start := Vector2(view.end.x + 84.0 + float(i) * 24.0, view.position.y + view.size.y * lerpf(0.30, 0.66, frac))
		var side_hold := Vector2(view.position.x + view.size.x * (0.74 + absf(frac - 0.5) * 0.14), view.position.y + view.size.y * lerpf(0.32, 0.64, frac))
		var ep : Vector2
		var e_ang : float
		if _t < face_end:
			ep = side_start.lerp(side_hold, eu)
			e_ang = PI
		elif _t < orbit_end:
			var ctrl := Vector2(view.position.x + view.size.x * lerpf(0.52, 0.90, frac), view.position.y + view.size.y * lerpf(0.14, 0.30, frac))
			var iu := 1.0 - orbit_u
			ep = (iu * iu) * side_hold + (2.0 * iu * orbit_u) * ctrl + (orbit_u * orbit_u) * combat_pts[i]
			e_ang = lerpf(PI, PI * 0.5, orbit_u)
		else:
			# 本編のブラックスワンズが画面上から突入する前に、カットイン機が画面上端の外へ自然に離脱!
			var exit_pt := Vector2(combat_pts[i].x, view.position.y - 110.0)
			ep = combat_pts[i].lerp(exit_pt, done_u)
			e_ang = lerp_angle(PI * 0.5, -PI * 0.5, clampf(done_raw * 1.6, 0.0, 1.0))
		if i < _intercept_enemy_angs.size():
			_intercept_enemy_angs[i] = e_ang
		sp.visible = eu > 0.01 and (ep.y > view.position.y - 96.0)
		sp.global_position = Vector2(roundf(ep.x), roundf(ep.y))
		sp.rotation = e_ang + (PI * 0.5 if _enemy_faces_up else -PI * 0.5)
		var sc := _enemy_scale * lerpf(1.16, 1.0, orbit_u)
		sp.scale = Vector2(sc, sc)
		sp.modulate = Color.WHITE
	if is_instance_valid(_intercept_fg_fx):
		_intercept_fg_fx.queue_redraw()

# =====================================================================
# MODE 5: 2面開幕専用 — 左側斜めカメラで雲の中から降下 → 電線・架線門・線路＆都市シルエット → 少しずつトップダウンへ!
# =====================================================================
func _step_stage2_rail_descent(delta : float) -> void:
	var view := CameraView.visible_rect(self)
	# 0.00..0.30*dur: 雲の中から始まり、左側斜め(-62°)の角度で段々と高度を下げて雲底を割る!
	# 0.30..0.60*dur: 低空の左側斜め(-62°→-52°)で架線門・弛む3D電線・線路＆遠景の都市の影をくっきり見せる!
	# 0.60..0.92*dur: カメラの角度が少しずつトップダウン(-52°→0°, el: 16°→89.6°)へ連続変化!
	# 0.92..1.00*dur: 真上トップダウンの複々線同士を滑らかに本編の2D線路(RailGround)へ合流!
	var cloud_end := _dur * 0.28
	var rail_end := _dur * 0.56
	var tilt_end := _dur * 0.82

	var cloud_u := _ease_in_out(clampf(_t / maxf(cloud_end, 0.01), 0.0, 1.0))
	var rail_u := _ease_in_out(clampf((_t - cloud_end) / maxf(rail_end - cloud_end, 0.01), 0.0, 1.0))
	var tilt_raw := clampf((_t - rail_end) / maxf(tilt_end - rail_end, 0.01), 0.0, 1.0)
	var tilt_u := _ease_in_out(tilt_raw)
	var handoff_u := clampf((_t - tilt_end) / maxf(_dur - tilt_end, 0.01), 0.0, 1.0)

	var bg := _active_backdrop()
	if bg:
		if _t < cloud_end:
			# Beat 1: 雲の中から左側斜めの角度で降下!
			var az := -62.0
			var el := lerpf(26.0, 14.5, cloud_u)
			var roll := lerpf(-11.0, -7.0, cloud_u)
			var rad := lerpf(25.5, 20.5, cloud_u)
			var piv_y := lerpf(18.5, 5.2, cloud_u)
			bg.visible = true
			bg.intensity = 1.0
			bg.scroll_speed = lerpf(26.0, 38.0, cloud_u)
			bg.set_camera_orbit(az, el, roll, rad, piv_y)
		elif _t < rail_end:
			# Beat 2: 低空・左側斜めで電線・架線門・線路・遠景の都市シルエットを堪能!
			var az := lerpf(-62.0, -52.0, rail_u)
			var el := lerpf(14.5, 17.5, rail_u)
			var roll := lerpf(-7.0, -5.0, rail_u)
			var rad := lerpf(20.5, 19.5, rail_u)
			var piv_y := lerpf(5.2, 4.6, rail_u)
			bg.visible = true
			bg.intensity = 1.0
			bg.scroll_speed = 38.0
			bg.set_camera_orbit(az, el, roll, rad, piv_y)
		elif _t < tilt_end:
			# Beat 3: カメラ角度を少しずつ真上トップダウンへ変化させる!
			var az := lerpf(-52.0, 0.0, tilt_u)
			var el := lerpf(17.5, 89.6, tilt_u)
			var roll := lerpf(-5.0, 0.0, tilt_u)
			var rad := lerpf(19.5, 22.0, tilt_u)
			var piv_y := lerpf(4.6, 0.0, tilt_u)
			bg.visible = true
			bg.intensity = 1.0
			bg.scroll_speed = lerpf(38.0, 18.0, tilt_u)
			bg.set_camera_orbit(az, el, roll, rad, piv_y)
		else:
			# Beat 4: 真上トップダウンの複々線から2D RailGround へ滑らかに切替!
			if keep_external_backdrop and bg == backdrop:
				bg.visible = true
				bg.intensity = 1.0
				bg.set_camera_pose(90.0, 0.0)
				bg.scroll_speed = 16.0
			else:
				bg.visible = handoff_u < 0.99
				bg.intensity = 1.0 - _ease_in_out(handoff_u)
				bg.set_camera_pose(90.0, 0.0)
				bg.scroll_speed = 16.0

	# 雲レイヤー：冒頭は分厚い雲海の中からスタート → 降下するにつれて雲が晴れて下の架線門＆都市シルエットが現れる!
	if is_instance_valid(_cloud_rect) and _cloud_mat:
		var padded := view.grow(100.0)
		_cloud_rect.global_position = padded.position
		_cloud_rect.size = padded.size
		_cloud_mat.set_shader_parameter("aspect", padded.size.x / maxf(padded.size.y, 1.0))
		_cloud_mat.set_shader_parameter("rect_size", padded.size)
		var c_fade := 1.0 - _ease_in_out(clampf((_t - _dur * 0.04) / maxf(cloud_end * 1.12, 0.01), 0.0, 1.0))
		_cloud_rect.visible = c_fade > 0.01
		if _cloud_rect.visible:
			_cloud_drift -= lerpf(1.6, 0.5, 1.0 - c_fade) * delta # 左側斜め視点の進行に合わせた雲の流れ
			_cloud_scroll += lerpf(2.8, 1.0, 1.0 - c_fade) * delta
			_cloud_mat.set_shader_parameter("drift", _cloud_drift)
			_cloud_mat.set_shader_parameter("scroll", _cloud_scroll)
			_cloud_mat.set_shader_parameter("coverage", lerpf(0.0, 1.05, pow(c_fade, 0.72)))
			_cloud_mat.set_shader_parameter("sky_alpha", clampf((c_fade - 0.55) / 0.45, 0.0, 0.88))
			_cloud_mat.set_shader_parameter("opacity", clampf(c_fade * 1.25, 0.0, 1.0))

	# 実自機スプライト：雲の中から左斜め上空へ降下し、線路沿いに飛行しながら真上定位置へ合流!
	var target_pos := Vector2(view.position.x + view.size.x * 0.50, view.position.y + view.size.y * 0.78)
	if is_instance_valid(_player):
		target_pos = _player.global_position
	var proj_ang : float = bg.get_projected_forward_angle() if bg else deg_to_rad(-115.0)
	var p_cloud := Vector2(view.position.x + view.size.x * 0.62, view.position.y + view.size.y * 0.34)
	var p_cruise := Vector2(view.position.x + view.size.x * 0.44, view.position.y + view.size.y * 0.64)
	var p_pos : Vector2
	if _t < cloud_end:
		p_pos = p_cloud.lerp(p_cruise, cloud_u)
		_flight_ang = proj_ang
	elif _t < rail_end:
		p_pos = p_cruise + Vector2(sin(_t * 3.2) * 3.0, cos(_t * 2.5) * 3.0)
		_flight_ang = proj_ang
	elif _t < tilt_end:
		var ctrl := Vector2(view.position.x + view.size.x * 0.46, view.position.y + view.size.y * 0.78)
		var iu := 1.0 - tilt_u
		p_pos = (iu * iu) * p_cruise + (2.0 * iu * tilt_u) * ctrl + (tilt_u * tilt_u) * target_pos
		_flight_ang = lerp_angle(proj_ang, -PI * 0.5, tilt_u)
	else:
		p_pos = target_pos
		_flight_ang = -PI * 0.5

	if is_instance_valid(_player) and _t >= tilt_end and not _player.visible:
		_player.visible = true
		_player.set_physics_process(_was_player_processing)

	if is_instance_valid(_ship_sprite):
		var handed_off := is_instance_valid(_player) and _player.visible
		_ship_sprite.visible = not handed_off
		if not handed_off:
			_ship_sprite.global_position = Vector2(roundf(p_pos.x), roundf(p_pos.y))
			_ship_sprite.rotation = _flight_ang + PI * 0.5
			var sc := lerpf(1.22, 1.0, tilt_u)
			_ship_sprite.scale = _ship_base_scale * sc

# =====================================================================
# MODE 6: 4面開幕（案A）— 静寂の縦穴ダイブ（段々と縦穴の奥へ吸い込まれるように進行 → ハッチ開放＆紅蓮再点火 → 下へ降りて着地!）
# =====================================================================
func _step_stage4_shaft_dive(delta : float) -> void:
	var view := CameraView.visible_rect(self)
	# 0.00..0.18*dur: 雲割れ＆八角形縦穴が出現（自機は画面下寄りから縦穴の中心奥へ向かって進行開始!）
	# 0.18..0.58*dur: 静寂の深部進行（自機が段々と奥の方へ進みながら小さく遠ざかる: y 0.62→0.45, scale 0.94→0.44!
	#                   同時に閉鎖ブラストハッチが -48 → -19 へ迫り、八角形シャフト壁が上へ流れ去る!）
	# 0.58..0.78*dur: 底部ブラストハッチ開放＆紅蓮再点火! 開いた扉の奥から本物の Stage4 が直接出現 → 再点火ショックウェーブ!
	# 0.78..1.00*dur: 開いたハッチ口を突き抜けて(-6 → +22)、自機が奥(0.52, 0.62x)から下へ降りて戦闘定位置(0.80, 1.00x)へ着地!!
	var cloud_end := _dur * 0.18
	var dive_end := _dur * 0.58
	var ignite_end := _dur * 0.78

	var cloud_u := _ease_in_out(clampf(_t / maxf(cloud_end, 0.01), 0.0, 1.0))
	var dive_u := clampf((_t - cloud_end) / maxf(dive_end - cloud_end, 0.01), 0.0, 1.0)
	var ignite_u := clampf((_t - dive_end) / maxf(ignite_end - dive_end, 0.01), 0.0, 1.0)
	var handoff_u := clampf((_t - ignite_end) / maxf(_dur - ignite_end, 0.01), 0.0, 1.0)

	var bg := _active_backdrop()
	if bg:
		bg.visible = true
		if _t < cloud_end:
			bg.intensity = 1.0
			bg.set_camera_orbit(0.0, lerpf(83.0, 87.2, cloud_u), 0.0, 19.5, 0.0)
			if bg.has_method("set_shaft_hatch"):
				bg.set_shaft_hatch(0.0, lerpf(-68.0, -48.0, cloud_u))
		elif _t < dive_end:
			# 静寂の深部進行：八角形シャフト全体が一体となって上へ流れ、閉じたハッチが奥で大きく迫る!
			bg.intensity = 1.0
			bg.set_camera_orbit(0.0, lerpf(87.2, 89.6, _ease_in_out(dive_u)), 0.0, 19.5, 0.0)
			if bg.has_method("set_shaft_hatch"):
				bg.set_shaft_hatch(0.0, lerpf(-48.0, -19.0, _ease_in_out(dive_u)))
		elif _t < ignite_end:
			# 底部ハッチ開放 → 開いた瞬間に本物の Stage4 が直接覗き、直後に紅蓮再点火!!
			if not _shaft_ignite_fired and ignite_u >= 0.14:
				_shaft_ignite_fired = true
				_shaft_ignite_t = 0.0
				_cloud_flash_a = 0.28 * GameSettings.flash_scale()
			bg.intensity = 1.0
			bg.set_camera_orbit(0.0, 89.6, 0.0, 19.5, 0.0)
			if bg.has_method("set_shaft_hatch"):
				bg.set_shaft_hatch(_ease_out(clampf(ignite_u * 1.45, 0.0, 1.0)), lerpf(-19.0, -6.0, _ease_in_out(ignite_u)))
		else:
			# 開いたハッチ口を完全に潜り抜ける(-6 → +22) → シャフト縁が画面4辺の外へ抜けてそのまま実ステージへ!
			if bg.has_method("set_shaft_hatch"):
				var pass_u := clampf(handoff_u / 0.72, 0.0, 1.0)
				bg.set_shaft_hatch(1.0, lerpf(-6.0, 22.0, pass_u * pass_u))
			bg.set_camera_orbit(0.0, 89.6, 0.0, 19.5, 0.0)
			if keep_external_backdrop and bg == backdrop:
				bg.intensity = 1.0
			else:
				var tail_fade := clampf((handoff_u - 0.72) / 0.22, 0.0, 1.0)
				bg.intensity = 1.0 - tail_fade
				bg.visible = bg.intensity > 0.01

	if _shaft_ignite_t >= 0.0:
		_shaft_ignite_t = minf(_shaft_ignite_t + delta * 1.55, 1.0)
	if _cloud_flash_a > 0.0:
		_cloud_flash_a = maxf(_cloud_flash_a - delta * 1.35, 0.0)

	# 雲レイヤー（冒頭0..1.05sで雲が裂けて縦穴が口を開ける!）
	if is_instance_valid(_cloud_rect) and _cloud_mat:
		var padded := view.grow(100.0)
		_cloud_rect.global_position = padded.position
		_cloud_rect.size = padded.size
		_cloud_mat.set_shader_parameter("aspect", padded.size.x / maxf(padded.size.y, 1.0))
		_cloud_mat.set_shader_parameter("rect_size", padded.size)
		var c_fade := 1.0 - _ease_in_out(clampf(_t / maxf(cloud_end * 1.18, 0.01), 0.0, 1.0))
		_cloud_rect.visible = c_fade > 0.01
		if _cloud_rect.visible:
			_cloud_scroll += lerpf(3.2, 0.8, 1.0 - c_fade) * delta
			_cloud_mat.set_shader_parameter("drift", 0.0)
			_cloud_mat.set_shader_parameter("scroll", _cloud_scroll)
			_cloud_mat.set_shader_parameter("coverage", lerpf(0.0, 1.05, pow(c_fade, 0.72)))
			_cloud_mat.set_shader_parameter("sky_alpha", clampf((c_fade - 0.55) / 0.45, 0.0, 0.82))
			_cloud_mat.set_shader_parameter("opacity", clampf(c_fade * 1.25, 0.0, 1.0))

	# カメラの微細ダイブズーム（奥へ進むほど引き締まり、ハッチ突破でワイド開放!）
	if _cam_zoom_saved and is_instance_valid(_cam_ref):
		if _t < dive_end:
			var zu := _ease_in_out(clampf(_t / maxf(dive_end, 0.01), 0.0, 1.0))
			_cam_ref.zoom = _cam_base_zoom * lerpf(1.0, 1.09, zu)
		else:
			var ru := clampf((_t - dive_end) / maxf(_dur - dive_end, 0.01), 0.0, 1.0)
			var z_mul := lerpf(1.09, 0.95, _ease_out(minf(ru / 0.42, 1.0))) if ru < 0.42 else lerpf(0.95, 1.0, _ease_in_out((ru - 0.42) / 0.58))
			_cam_ref.zoom = _cam_base_zoom * z_mul

	# 実自機スプライト：
	#   1) 0.00..0.18: 下寄り(0.76, 1.10x)から縦穴中央(0.62, 0.94x)へ進入!
	#   2) 0.18..0.58: 「段々と奥の方へ進む」— 縦穴の消失点中心(0.45)へ向かって上・奥へ進みながら 0.44x まで小さく潜行!
	#   3) 0.58..0.78: ハッチ開放＆紅蓮再点火 — 奥のハッチ開口(0.45→0.52)で再点火し、0.44x→0.62x へ抜け出す!
	#   4) 0.78..1.00: 「それから下に下がる」— 開いたハッチを抜けて下(0.52→target_pos≈0.80)へ降りながら 1.00x で着地!
	var target_pos := Vector2(view.position.x + view.size.x * 0.50, view.position.y + view.size.y * 0.80)
	if is_instance_valid(_player):
		target_pos = _player.global_position
	var cx := view.get_center().x
	var p_enter := Vector2(cx, view.position.y + view.size.y * 0.76)
	var p_mid := Vector2(cx, view.position.y + view.size.y * 0.62)
	var p_deep := Vector2(cx, view.position.y + view.size.y * 0.45)
	var p_breach := Vector2(cx, view.position.y + view.size.y * 0.52)
	var p_pos : Vector2
	var sc_mul : float = 1.0
	if _t < cloud_end:
		p_pos = p_enter.lerp(p_mid, cloud_u)
		sc_mul = lerpf(1.10, 0.94, cloud_u)
	elif _t < dive_end:
		var du := _ease_in_out(dive_u)
		p_pos = p_mid.lerp(p_deep, du) + Vector2(sin(_t * 2.8) * 1.6 * (1.0 - du * 0.4), 0.0)
		sc_mul = lerpf(0.94, 0.44, du) # 縦穴の奥深くへグングン吸い込まれるパース感!
	elif _t < ignite_end:
		var su := clampf((ignite_u - 0.14) / 0.86, 0.0, 1.0)
		var esu := su * su
		p_pos = p_deep.lerp(p_breach, esu)
		sc_mul = lerpf(0.44, 0.62, esu)
	else:
		var desc_u := _ease_out(clampf(handoff_u / 0.88, 0.0, 1.0))
		p_pos = p_breach.lerp(target_pos, desc_u)
		sc_mul = lerpf(0.62, 1.0, desc_u)

	_flight_ang = -PI * 0.5
	# Stage4 の 3D縦穴(_temp_backdrop, z=10)が完全に透明になるまで _ship_sprite(z=27) を出し続け、
	# 消滅＆降下完了の瞬間に同一ピクセルで実 Player(z=1) へバトンタッチ!
	var bg_still_above : bool = is_instance_valid(_temp_backdrop) and bool(_temp_backdrop.get("visible")) and float(_temp_backdrop.get("intensity")) > 0.02
	if is_instance_valid(_player) and _t >= ignite_end and handoff_u >= 0.88 and not bg_still_above and not _player.visible:
		_player.visible = true
		_player.set_physics_process(_was_player_processing)

	if is_instance_valid(_ship_sprite):
		var handed_off := is_instance_valid(_player) and _player.visible
		_ship_sprite.visible = not handed_off
		if not handed_off:
			_ship_sprite.global_position = Vector2(roundf(p_pos.x), roundf(p_pos.y))
			_ship_sprite.rotation = 0.0
			_ship_sprite.scale = _ship_base_scale * sc_mul

# =====================================================================
# MODE 7: 4面中盤（案B改）— 疑似3D隔壁ブチ破り突破 × 3連粉砕 ＋ 白黒紅蓮カット!
# =====================================================================
func _step_stage4_breach(delta : float) -> void:
	var view := CameraView.visible_rect(self)
	# 0.00..0.48s: 真上(89.6°) → 背面低角度チェイス(19°)へ急チルトイン! 第1隔壁が閉鎖開始!
	# 0.48..1.25s: 第1隔壁シャッター完全閉鎖 → t=1.12s で壁ごと粉砕突破!!
	# 1.25..2.02s: 第2隔壁シャッター閉鎖 → t=1.88s で連続粉砕突破!!
	# 2.02..2.82s: 第3最終中枢隔壁閉鎖 → t=2.64s で白黒＋紅蓮1色カットと共に完全粉砕!!
	# 2.82..3.60s: 背面低角度(19°) → 真上トップダウン(89.6°)へ滑らかに帰還＆Nucleo炉心鼓動覚醒!
	var s := _dur / 3.60
	var tilt_in_end := 0.46 * s
	var wall_impact_t : Array[float] = [1.06 * s, 1.78 * s, 2.50 * s]
	var tilt_out_start := 2.70 * s
	var handoff_start := 3.06 * s

	var bg := _active_backdrop()
	if bg:
		bg.visible = true
		if _t < tilt_in_end:
			var u := _ease_in_out(clampf(_t / maxf(tilt_in_end, 0.01), 0.0, 1.0))
			bg.intensity = 1.0
			bg.scroll_speed = lerpf(24.0, 62.0, u)
			bg.set_camera_orbit(0.0, lerpf(89.6, 19.0, u), 0.0, lerpf(22.0, 18.8, u), lerpf(0.0, 4.6, u))
		elif _t < tilt_out_start:
			# 激走チェイス視点：隔壁衝突の瞬間にわずかに前傾パンチ＆加速!
			var pulse_roll := sin(_t * 10.0) * 1.4
			var speed_boost := 74.0 if _t > wall_impact_t[1] else 64.0
			bg.intensity = 1.0
			bg.scroll_speed = speed_boost
			bg.set_camera_orbit(0.0, 19.0, pulse_roll, 18.8, 4.6)
		elif _t < handoff_start:
			var u := _ease_in_out(clampf((_t - tilt_out_start) / maxf(handoff_start - tilt_out_start, 0.01), 0.0, 1.0))
			bg.intensity = 1.0
			bg.scroll_speed = lerpf(64.0, 18.0, u)
			bg.set_camera_orbit(0.0, lerpf(19.0, 89.6, u), 0.0, lerpf(18.8, 22.0, u), lerpf(4.6, 0.0, u))
		else:
			var hu := clampf((_t - handoff_start) / maxf(_dur - handoff_start, 0.01), 0.0, 1.0)
			if keep_external_backdrop and bg == backdrop:
				bg.intensity = 1.0
				bg.scroll_speed = 16.0
				bg.set_camera_pose(90.0, 0.0)
			else:
				bg.visible = hu < 0.99
				bg.intensity = 1.0 - _ease_in_out(hu)
				bg.scroll_speed = 16.0
				bg.set_camera_pose(90.0, 0.0)

		# 3枚の3Dブラストシャッター隔壁を進行速度に同期して迫らせ、手前で完全に閉め切る!
		for wi in 3:
			var imp_t : float = wall_impact_t[wi]
			var dt_to_hit : float = imp_t - _t
			var wz : float = -2.5 - dt_to_hit * 66.0 # 衝突時刻に Z = -2.5（自機ノーズ直前）で粉砕し、巨大な3D鋼板破片が画面手前へ吹き飛ぶ!
			# 衝突の0.58秒前〜0.24秒前にかけてガシャン!!と完全に閉まる（くぐり抜けさせず、壁をブチ破らせる！）
			var slam_u := clampf((_t - (imp_t - 0.58 * s)) / (0.34 * s), 0.0, 1.0)
			var open_01 := clampf(lerpf(0.72, 0.0, _ease_in_out(slam_u)), 0.0, 1.0)
			if bg.has_method("set_breach_wall"):
				bg.set_breach_wall(wi, wz, open_01)
			if not _breach_smashed[wi] and _t >= imp_t:
				_breach_smashed[wi] = true
				var is_final := (wi == 2)
				if bg.has_method("shatter_breach_wall"):
					bg.shatter_breach_wall(wi, is_final)
				_trigger_breach_wall_impact(wi, is_final, view)

	# 実自機スプライト：現在位置から滑らかに突撃レーンへ移動→壁3連粉砕→着地位置へ滑らかに帰還!（テレポートゼロ!）
	var player_start := _breach_start_pos
	var player_end := _breach_end_pos if _breach_has_end_pos else player_start
	var charge_pos := Vector2(view.get_center().x, view.position.y + view.size.y * 0.66)
	var p_pos : Vector2
	var sc_mul : float = 1.0
	if _t < tilt_in_end:
		var u := _ease_in_out(clampf(_t / maxf(tilt_in_end, 0.01), 0.0, 1.0))
		p_pos = player_start.lerp(charge_pos, u)
		sc_mul = lerpf(1.0, 1.18, u)
		_breach_ram_power = u * 0.85
	elif _t < tilt_out_start:
		var surge := sin(clampf((_t - tilt_in_end) / maxf(tilt_out_start - tilt_in_end, 0.01), 0.0, 1.0) * PI * 3.0) * 6.0
		p_pos = charge_pos + Vector2(sin(_t * 28.0) * 1.5, -absf(surge))
		sc_mul = 1.18
		_breach_ram_power = 1.35 if _t > wall_impact_t[1] else 1.0
	elif _t < handoff_start:
		var u := _ease_in_out(clampf((_t - tilt_out_start) / maxf(handoff_start - tilt_out_start, 0.01), 0.0, 1.0))
		p_pos = charge_pos.lerp(player_end, u)
		sc_mul = lerpf(1.18, 1.0, u)
		_breach_ram_power = maxf(1.0 - u * 1.4, 0.0)
	else:
		p_pos = player_end
		sc_mul = 1.0
		_breach_ram_power = 0.0

	_flight_ang = -PI * 0.5
	# Stage4 の 3Dコリドー(_temp_backdrop, z=10)が完全に透明になるまで _ship_sprite(z=27) で描画を保ち、
	# 消滅の瞬間に同一ピクセルで実 Player(z=0) へシームレスにバトンタッチ!
	var bg_still_above : bool = is_instance_valid(_temp_backdrop) and bool(_temp_backdrop.get("visible")) and float(_temp_backdrop.get("intensity")) > 0.02
	if is_instance_valid(_player):
		_player.global_position = p_pos
		if _t >= handoff_start and not bg_still_above and not _player.visible:
			_player.visible = true
			_player.set_physics_process(_was_player_processing)

	if is_instance_valid(_ship_sprite):
		var handed_off := is_instance_valid(_player) and _player.visible
		_ship_sprite.visible = not handed_off
		if not handed_off:
			_ship_sprite.global_position = Vector2(roundf(p_pos.x), roundf(p_pos.y))
			_ship_sprite.rotation = 0.0
			_ship_sprite.scale = _ship_base_scale * sc_mul

	# 2D飛び散り火花・衝撃波の更新
	if _breach_shock_t >= 0.0:
		_breach_shock_t = minf(_breach_shock_t + delta * 2.6, 1.0)
	if _cloud_flash_a > 0.0:
		_cloud_flash_a = maxf(_cloud_flash_a - delta * 2.8, 0.0)
	if not _breach_sparks.is_empty():
		var next_sparks : Array[Dictionary] = []
		for sp in _breach_sparks:
			sp["life"] = float(sp["life"]) - delta
			if float(sp["life"]) > 0.0:
				sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
				sp["vel"] = (sp["vel"] as Vector2) * (1.0 - delta * 1.8)
				next_sparks.append(sp)
		_breach_sparks = next_sparks

func _trigger_breach_wall_impact(wall_idx : int, is_final : bool, view : Rect2) -> void:
	var hit_pos := Vector2(view.get_center().x, view.position.y + view.size.y * 0.56)
	if is_instance_valid(_ship_sprite):
		hit_pos = _ship_sprite.global_position + Vector2(0.0, -24.0)
	_breach_shock_t = 0.0
	_breach_shock_pos = hit_pos
	_cloud_flash_a = (0.36 if is_final else 0.24) * GameSettings.flash_scale()

	# ドット絵調の灼熱火花＆鋼鉄片スプラッシュを画面手前へ放射!
	var spark_n := 36 if is_final else 24
	for k in spark_n:
		var ang := randf() * TAU
		var spd := randf_range(160.0, 520.0) * (1.25 if is_final else 1.0)
		_breach_sparks.append({
			"pos": hit_pos + Vector2(randf_range(-18.0, 18.0), randf_range(-10.0, 10.0)),
			"vel": Vector2.from_angle(ang) * spd + Vector2(0.0, 90.0),
			"life": randf_range(0.28, 0.62),
			"max": 0.62,
			"hot": (k % 3 != 0),
			"sz": randf_range(2.5, 5.5),
		})

	var cam := StageCamera.of(self)
	if cam:
		cam.shake(12.0 if is_final else 7.5, 0.45 if is_final else 0.24)
	if is_final and not _manual_step:
		_ImpactFrame.play(get_tree(), hit_pos, _ImpactFrame.Style.BREACH_CRIMSON)
	breach_wall_smashed.emit(wall_idx, is_final)

# =====================================================================
# ドット絵調エフェクト描画（ソニックブーム衝撃波・マッハ風線・シネマ帯）
# =====================================================================
func _draw() -> void:
	if _mode == Mode.IDLE:
		return
	var view := CameraView.visible_rect(self)
	var inv := get_global_transform().affine_inverse()
	match _mode:
		Mode.SIDE_TO_TOPDOWN:
			_draw_side_fx(view, inv)
		Mode.MID_STAGE_RAID:
			_draw_raid_fx(view, inv)
		Mode.VANGUARD_PURSUIT:
			_draw_vanguard_fx(view, inv)
		Mode.SIDE_INTERCEPT:
			_draw_side_intercept_fx(view, inv)
		Mode.STAGE2_RAIL_DESCENT:
			_draw_stage2_rail_fx(view, inv)
		Mode.STAGE4_SHAFT_DIVE:
			_draw_stage4_shaft_fx(view, inv)
		Mode.STAGE4_BREACH:
			_draw_stage4_breach_fx(view, inv)

func _draw_side_fx(view : Rect2, inv : Transform2D) -> void:
	var s := maxf(_dur / 4.95, 0.5)
	var t2 := 2.40 * s
	var t3 := 3.70 * s
	var break_raw := clampf((_t - t3) / maxf(_dur - t3, 0.4), 0.0, 1.0)
	var fx_alpha := 1.0 - _ease_in_out(clampf((break_raw - 0.36) / 0.50, 0.0, 1.0))

	var flight_ang := _flight_ang
	var fdir := Vector2.from_angle(flight_ang)

	# 1) ドット絵調のシャープなマッハ風線（垂直急上昇中は高密度＆高速の縦スピードラインへ加速!）
	if fx_alpha > 0.02:
		var line_n := 22 + int(roundf(_climb_power * 12.0))
		var spd := lerpf(720.0, 1280.0, _climb_power)
		var seg_len := lerpf(38.0, 66.0, _climb_power)
		for i in line_n:
			var sx := view.position.x + fposmod(float(i) * 53.0 - fdir.x * _t * spd, view.size.x + 80.0) - 40.0
			var sy := view.position.y + fposmod(float(i) * 97.0 - fdir.y * _t * spd, view.size.y + 80.0) - 40.0
			var p0 := inv * Vector2(roundf(sx), roundf(sy))
			var p1 := inv * Vector2(roundf(sx - fdir.x * seg_len), roundf(sy - fdir.y * seg_len))
			var la := lerpf(0.36, 0.62, _climb_power) * fx_alpha
			draw_line(p0, p1, Color(0.98, 0.96, 1.0, la), 1.5 + _climb_power * 0.7, false)

	# 2) 実自機スプライト後方への飛行機雲＋灼熱アフターバーナー＋発射点ソニックブーム衝撃波!
	if is_instance_valid(_ship_sprite) and _ship_sprite.visible:
		var f_pos := inv * _ship_sprite.global_position
		var f_scale := clampf(_ship_sprite.scale.y / maxf(_ship_base_scale.y, 0.01), 0.75, 1.55)
		var trail_a := 1.0 - clampf((break_raw - 0.14) / 0.52, 0.0, 1.0)
		var trail_len := lerpf(280.0, 440.0, _climb_power)
		if trail_a > 0.02:
			_draw_contrails(f_pos, flight_ang, 14.5 * f_scale, trail_len, f_scale, trail_a * lerpf(0.86, 1.0, _climb_power))
		var jet_boost := 1.0 + _climb_power * 1.45
		var jet_a := 1.0 - clampf((break_raw - 0.45) / 0.40, 0.0, 1.0)
		if jet_a > 0.02:
			_draw_pixel_afterburner(f_pos, flight_ang, f_scale, jet_a, jet_boost)

		# Beat 1〜2 の横飛行ソニックブーム（垂直急上昇中の巨大ブーム輪は前面レイヤー _SideOverlayFX で機体に被せて強調!）
		if _t < t2:
			var side_boom_a := 1.0 - clampf((_t - (t2 - 0.45 * s)) / (0.45 * s), 0.0, 1.0) * 0.45
			if side_boom_a > 0.02:
				_draw_pixel_sonic_boom(f_pos, flight_ang, _t * 1.65, f_scale, side_boom_a)

func _draw_pixel_afterburner(pos : Vector2, ang : float, sc : float, alpha : float, boost : float = 1.0) -> void:
	draw_set_transform(pos, ang, Vector2(sc, sc))
	var fl := roundf((20.0 + sin(_t * 62.0) * 6.0) * boost)
	var jet_w := 4.0 + (boost - 1.0) * 1.8
	# ドット絵の矩形重ねで双発ジェット噴射を描く（超音速上昇時は白青コア＋長大な紅蓮噴炎へ拡張!）
	for side : float in [-4.0, 4.0]:
		draw_rect(Rect2(-14.0 - fl, side - jet_w * 0.5, fl, jet_w), Color(1.0, 0.42, 0.12, 0.82 * alpha))
		draw_rect(Rect2(-14.0 - fl * 0.62, side - jet_w * 0.28, fl * 0.62, jet_w * 0.56), Color(1.0, 0.94, 0.72, 0.96 * alpha))
		if boost > 1.25:
			draw_rect(Rect2(-14.0 - fl * 0.34, side - 1.0, fl * 0.34, 2.0), Color(0.92, 0.98, 1.0, 0.95 * alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## 両翼端から後方へ長く伸びる白い飛行機雲（コントレイル）
func _draw_contrails(pos : Vector2, ang : float, wing_half_span : float, trail_len : float, sc : float, alpha : float) -> void:
	var fwd := Vector2.from_angle(ang)
	var right := Vector2(-fwd.y, fwd.x)
	var segs := 14
	for side : float in [-1.0, 1.0]:
		var root := pos - fwd * (10.0 * sc) + right * (wing_half_span * side)
		for i in segs:
			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)
			var d0 := u0 * trail_len
			var d1 := u1 * trail_len
			var w0 := sin(_t * 10.0 + u0 * 9.0 + side) * (1.8 * u0 * sc)
			var w1 := sin(_t * 10.0 + u1 * 9.0 + side) * (1.8 * u1 * sc)
			var p0 := root - fwd * d0 + right * w0
			var p1 := root - fwd * d1 + right * w1
			var fade := pow(1.0 - u0, 1.35) * alpha
			if fade <= 0.02:
				continue
			var outer_w := (3.6 + u0 * 5.0) * sc
			var inner_w := maxf((1.8 + u0 * 1.2) * sc, 1.2)
			draw_line(p0, p1, Color(0.86, 0.93, 1.0, 0.34 * fade), outer_w, false)
			draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.82 * fade), inner_w, false)

## しっかりとした白い輪のソニックブーム衝撃波 ＋ マッハ凝縮円錐
func _draw_pixel_sonic_boom(pos : Vector2, ang : float, phase : float, sc : float, alpha : float) -> void:
	draw_set_transform(pos, ang, Vector2(sc, sc))
	for step in 8:
		var u := float(step) / 7.0
		var x := roundf(12.0 - u * 36.0)
		var half_h := roundf(5.0 + u * 28.0)
		var a := (0.58 - u * 0.30) * alpha
		draw_rect(Rect2(x, -half_h, 4.5, half_h * 2.0), Color(0.96, 0.98, 1.0, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var fwd := Vector2.from_angle(ang)
	var right := Vector2(-fwd.y, fwd.x)
	var segs := 36
	for k in 2:
		var u := fposmod(phase + float(k) * 0.5, 1.0)
		var ox := (8.0 - u * 58.0) * sc
		var rx := (6.5 + u * 12.0) * sc
		var ry := (18.0 + u * 46.0) * sc
		var ring_a := sin(u * PI) * 0.96 * alpha
		if ring_a <= 0.02:
			continue
		var center := pos + fwd * ox
		var pts := PackedVector2Array()
		pts.resize(segs + 1)
		for s in segs + 1:
			var a0 := TAU * float(s) / float(segs)
			pts[s] = center + fwd * (cos(a0) * rx) + right * (sin(a0) * ry)
		var core_w := maxf((3.2 - u * 1.2) * sc, 1.6)
		var glow_w := core_w * 2.2
		draw_polyline(pts, Color(0.82, 0.93, 1.0, 0.42 * ring_a), glow_w, false)
		draw_polyline(pts, Color(1.0, 1.0, 1.0, ring_a), core_w, false)

func _draw_raid_fx(view : Rect2, inv : Transform2D) -> void:
	var tilt_in := _ease_out(clampf(_t / 0.65, 0.0, 1.0))
	var tilt_out := 1.0 - _ease_in_out(clampf((_t - (_dur - 1.0)) / 1.0, 0.0, 1.0))
	var tilt := minf(tilt_in, tilt_out)
	if tilt <= 0.01:
		return

	# 背景の3Dパース補助ガイド（外部3D背景がないときも奥行きを明示）
	var vp_x := view.get_center().x
	var top_y := view.position.y + view.size.y * 0.12
	for i in range(-3, 4):
		var bx := vp_x + float(i) * 72.0
		var tx := vp_x + float(i) * (72.0 * (1.0 - tilt * 0.68))
		draw_line(inv * Vector2(tx, top_y), inv * Vector2(bx, view.end.y), Color(0.75, 0.90, 1.0, 0.16 * tilt), 1.0, false)

	# 敵編隊の高度突破ドット・ベーパーリング!
	var ru := clampf((_t - 0.30) / 2.40, 0.0, 1.0)
	for i in _enemy_sprites.size():
		var sp := _enemy_sprites[i]
		if not is_instance_valid(sp) or not sp.visible:
			continue
		var u := clampf((ru - absf(float(i - 2)) * 0.07) / 0.84, 0.0, 1.0)
		if u > 0.48 and u < 0.96:
			var vu := (u - 0.48) / 0.48
			var va := (1.0 - vu) * 0.85 * tilt
			var ep := inv * sp.global_position
			var rad := 8.0 + vu * 30.0
			for s in 20:
				var a0 := TAU * float(s) / 20.0
				var pt := ep + Vector2(cos(a0) * rad, sin(a0) * rad * 0.44)
				draw_rect(Rect2(roundf(pt.x) - 1.0, roundf(pt.y) - 1.0, 2.0, 2.0), Color(0.92, 0.97, 1.0, va))

func _draw_vanguard_fx(_view : Rect2, inv : Transform2D) -> void:
	var fade := 1.0 - clampf((_t - 1.95) / 0.55, 0.0, 1.0)
	if fade <= 0.01:
		return
	for i in _enemy_sprites.size():
		var sp := _enemy_sprites[i]
		if not is_instance_valid(sp) or not sp.visible:
			continue
		var idx := i % 3
		var u := clampf((_t - float(idx) * 0.11) / 1.50, 0.0, 1.0)
		var ep := inv * sp.global_position
		# 追い抜き加速時のドット・ベーパーリング
		if u > 0.22 and u < 0.56:
			var va := sin((u - 0.22) / 0.34 * PI) * 0.65 * fade
			for s in 16:
				var a0 := TAU * float(s) / 16.0
				var pt := ep + Vector2(cos(a0) * 18.0, sin(a0) * 7.0)
				draw_rect(Rect2(roundf(pt.x) - 1.0, roundf(pt.y) - 1.0, 2.0, 2.0), Color(1.0, 0.88, 0.72, va))

func _draw_side_intercept_fx(view : Rect2, inv : Transform2D) -> void:
	var face_end := _dur * 0.52
	var orbit_end := _dur * 0.88
	var face_u := clampf(_t / maxf(face_end, 0.01), 0.0, 1.0)
	var orbit_raw := clampf((_t - face_end) / maxf(orbit_end - face_end, 0.01), 0.0, 1.0)
	var fx_a := 1.0 - _ease_in_out(clampf((orbit_raw - 0.55) / 0.45, 0.0, 1.0))

	# 1) 真横スクロールの高速気流ライン（右→左へ激しく走る）
	if fx_a > 0.02:
		var wind_ang := lerpf(0.0, -PI * 0.5, _ease_in_out(orbit_raw))
		var wdir := Vector2.from_angle(wind_ang)
		for i in 20:
			var sx := view.position.x + fposmod(float(i) * 57.0 - wdir.x * _t * 760.0, view.size.x + 80.0) - 40.0
			var sy := view.position.y + fposmod(float(i) * 89.0 - wdir.y * _t * 760.0, view.size.y + 80.0) - 40.0
			draw_line(inv * Vector2(roundf(sx), roundf(sy)), inv * Vector2(roundf(sx - wdir.x * 42.0), roundf(sy - wdir.y * 42.0)), Color(0.96, 0.98, 1.0, 0.34 * fx_a), 1.5, false)

	# 2) 自機の飛行機雲＋アフターバーナー
	if is_instance_valid(_ship_sprite) and _ship_sprite.visible:
		var p_loc := inv * _ship_sprite.global_position
		if fx_a > 0.02:
			_draw_contrails(p_loc, _flight_ang, 14.0, 220.0, 1.1, fx_a * 0.85)
		_draw_pixel_afterburner(p_loc, _flight_ang, 1.1, 1.0)

	# 3) 右から飛来する敵編隊の飛行機雲（敵機より背後に引く）
	for i in _enemy_sprites.size():
		var sp := _enemy_sprites[i]
		if not is_instance_valid(sp) or not sp.visible:
			continue
		var e_loc := inv * sp.global_position
		var e_ang : float = _intercept_enemy_angs[i] if i < _intercept_enemy_angs.size() else PI
		if fx_a > 0.02:
			_draw_contrails(e_loc, e_ang, 18.0, 200.0, 0.85, fx_a * 0.82)

	# 4) シネマ帯（トップダウン完了と同時にスッと開く!）
	var tl := inv * view.position
	var sz := (inv * view.end) - tl
	var bar_k := 1.0 - _ease_out(orbit_raw)
	var bar_h := roundf(22.0 * bar_k)
	if bar_h >= 1.0:
		draw_rect(Rect2(tl, Vector2(sz.x, bar_h)), Color(0.03, 0.03, 0.05, 0.92))
		draw_rect(Rect2(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(sz.x, bar_h)), Color(0.03, 0.03, 0.05, 0.92))
		draw_line(Vector2(tl.x, tl.y + bar_h), Vector2(tl.x + sz.x, tl.y + bar_h), Color(1.0, 0.28, 0.24, 0.72 * bar_k), 1.0)
		draw_line(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(tl.x + sz.x, tl.y + sz.y - bar_h), Color(1.0, 0.28, 0.24, 0.72 * bar_k), 1.0)

	# 5) トップダウン戦闘切替の白フラッシュ
	if _cloud_flash_a > 0.01:
		draw_rect(Rect2(tl, sz), Color(1.0, 0.95, 0.92, _cloud_flash_a))

func _draw_stage2_rail_fx(view : Rect2, inv : Transform2D) -> void:
	var rail_end := _dur * 0.60
	var tilt_end := _dur * 0.92
	var tilt_raw := clampf((_t - rail_end) / maxf(tilt_end - rail_end, 0.01), 0.0, 1.0)
	var fx_a := 1.0 - _ease_in_out(clampf((tilt_raw - 0.50) / 0.50, 0.0, 1.0))

	# 1) 降下〜低空鉄道滑空のスピード気流線
	if fx_a > 0.02:
		var fdir := Vector2.from_angle(_flight_ang)
		for i in 18:
			var sx := view.position.x + fposmod(float(i) * 61.0 - fdir.x * _t * 620.0, view.size.x + 80.0) - 40.0
			var sy := view.position.y + fposmod(float(i) * 97.0 - fdir.y * _t * 620.0, view.size.y + 80.0) - 40.0
			draw_line(inv * Vector2(roundf(sx), roundf(sy)), inv * Vector2(roundf(sx - fdir.x * 34.0), roundf(sy - fdir.y * 34.0)), Color(0.92, 0.94, 0.98, 0.28 * fx_a), 1.3, false)

	# 2) 実自機スプライトの飛行機雲＋ジェット噴射
	if is_instance_valid(_ship_sprite) and _ship_sprite.visible:
		var p_loc := inv * _ship_sprite.global_position
		if fx_a > 0.02:
			_draw_contrails(p_loc, _flight_ang, 14.0, 220.0, 1.05, fx_a * 0.78)
		_draw_pixel_afterburner(p_loc, _flight_ang, 1.05, 1.0)

	# 3) シネマレターボックス帯（トップダウン完了に合わせてスッと引く）
	var tl := inv * view.position
	var sz := (inv * view.end) - tl
	var bar_k := 1.0 - _ease_out(tilt_raw)
	var bar_h := roundf(22.0 * bar_k)
	if bar_h >= 1.0:
		draw_rect(Rect2(tl, Vector2(sz.x, bar_h)), Color(0.03, 0.03, 0.05, 0.92))
		draw_rect(Rect2(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(sz.x, bar_h)), Color(0.03, 0.03, 0.05, 0.92))
	if _t < 0.24:
		var fin := 1.0 - _ease_out(clampf(_t / 0.24, 0.0, 1.0))
		draw_rect(Rect2(tl, sz), Color(0.03, 0.03, 0.05, fin))

func _draw_stage4_shaft_fx(view : Rect2, inv : Transform2D) -> void:
	var cloud_end := _dur * 0.18
	var dive_end := _dur * 0.58
	var ignite_end := _dur * 0.78
	var handoff_u := clampf((_t - ignite_end) / maxf(_dur - ignite_end, 0.01), 0.0, 1.0)
	var fx_a := 1.0 - _ease_in_out(clampf((handoff_u - 0.35) / 0.65, 0.0, 1.0))

	# 1) 静寂の縦穴深部進行：縦穴中心へ向かって奥へ吸い込まれる気流スジ＋垂直落下ライン!
	if fx_a > 0.02:
		var spd := 460.0 if _t < dive_end else 720.0
		var line_a := (0.22 if _t < dive_end else 0.36) * fx_a
		for i in 16:
			var sx := view.position.x + fposmod(float(i) * 43.0 + 17.0, view.size.x)
			var sy := view.position.y + fposmod(float(i) * 83.0 - _t * spd, view.size.y + 60.0) - 30.0
			var p0 := inv * Vector2(roundf(sx), roundf(sy))
			var p1 := inv * Vector2(roundf(sx), roundf(sy + 34.0))
			draw_line(p0, p1, Color(0.95, 0.88, 0.92, line_a), 1.2, false)

	# 2) 実自機スプライト：奥へ潜行中はバーナー消灯（無音滑空）→ ハッチ開放＆紅蓮再点火で爆炎点火し下へ降下!!
	if is_instance_valid(_ship_sprite) and _ship_sprite.visible:
		var p_loc := inv * _ship_sprite.global_position
		var cur_sc := _ship_sprite.scale.x / maxf(_ship_base_scale.x, 0.01)
		if _t < cloud_end:
			var dim := 1.0 - clampf(_t / maxf(cloud_end, 0.01), 0.0, 1.0)
			if dim > 0.05:
				_draw_pixel_afterburner(p_loc, -PI * 0.5, cur_sc * 0.9, dim * 0.8)
		elif _shaft_ignite_fired:
			var ign_t := maxf(_t - (dive_end + (ignite_end - dive_end) * 0.14), 0.0)
			var ign_u := clampf(ign_t / 0.24, 0.0, 1.0)
			var tail_a := 1.0 - clampf((handoff_u - 0.72) / 0.28, 0.0, 1.0)
			if tail_a > 0.02:
				_draw_pixel_afterburner(p_loc, -PI * 0.5, maxf(cur_sc * 1.28, 0.62), ign_u * tail_a)
		# 再点火瞬間の紅蓮衝撃波リング!
		if _shaft_ignite_t >= 0.0 and _shaft_ignite_t < 1.0:
			var ra := (1.0 - _shaft_ignite_t) * 0.95
			var rad := 12.0 + _ease_out(_shaft_ignite_t) * 140.0
			draw_arc(p_loc, rad, 0.0, TAU, 36, Color(1.0, 0.26, 0.16, ra * 0.85), 3.6, false)
			draw_arc(p_loc, rad * 0.72, 0.0, TAU, 32, Color(1.0, 0.92, 0.78, ra), 1.8, false)

	# 3) シネマレターボックス＆再点火の紅蓮炉心フラッシュ
	var tl := inv * view.position
	var sz := (inv * view.end) - tl
	var bar_k := 1.0 - _ease_out(handoff_u)
	var bar_h := roundf(22.0 * bar_k)
	if bar_h >= 1.0:
		draw_rect(Rect2(tl, Vector2(sz.x, bar_h)), Color(0.03, 0.02, 0.04, 0.94))
		draw_rect(Rect2(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(sz.x, bar_h)), Color(0.03, 0.02, 0.04, 0.94))
		draw_line(Vector2(tl.x, tl.y + bar_h), Vector2(tl.x + sz.x, tl.y + bar_h), Color(0.95, 0.22, 0.16, 0.55 * bar_k), 1.0)
		draw_line(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(tl.x + sz.x, tl.y + sz.y - bar_h), Color(0.95, 0.22, 0.16, 0.55 * bar_k), 1.0)
	if _cloud_flash_a > 0.01:
		draw_rect(Rect2(tl, sz), Color(1.0, 0.52, 0.34, _cloud_flash_a))

func _draw_stage4_breach_fx(view : Rect2, inv : Transform2D) -> void:
	var s := _dur / 3.60
	var tilt_out_start := 2.86 * s
	var handoff_start := 3.36 * s
	var out_u := clampf((_t - tilt_out_start) / maxf(_dur - tilt_out_start, 0.01), 0.0, 1.0)
	var fx_a := 1.0 - _ease_in_out(out_u)

	# 1) 放射スピード集中線（3Dトンネル中心の消失点から全周囲へ猛烈に噴き出す！）
	var vp_loc := inv * Vector2(view.get_center().x, view.position.y + view.size.y * 0.44)
	if fx_a > 0.02:
		for i in 24:
			var ang := float(i) * (TAU / 24.0) + sin(float(i) * 3.1) * 0.08
			var phase := fposmod(_t * 3.8 + float(i) * 0.17, 1.0)
			var r0 := 42.0 + phase * 190.0
			var r1 := r0 + 48.0 + phase * 55.0
			var dir := Vector2.from_angle(ang)
			var col := Color(1.0, 0.55, 0.32, 0.42 * fx_a) if (i % 3 == 0) else Color(1.0, 0.94, 0.88, 0.28 * fx_a)
			draw_line(vp_loc + dir * r0, vp_loc + dir * r1, col, 1.6, false)

	# 2) 実自機スプライトを包む「イグナイト突撃槍オーラ（壁ブチ破りマッハ錐）」＋大噴射バーナー!
	if is_instance_valid(_ship_sprite) and _ship_sprite.visible:
		var p_loc := inv * _ship_sprite.global_position
		_draw_pixel_afterburner(p_loc, -PI * 0.5, 1.2 + _breach_ram_power * 0.45, 1.0)
		if _breach_ram_power > 0.08:
			var rp := _breach_ram_power
			var pulse := 0.88 + 0.12 * sin(_t * 58.0)
			var alpha_r := clampf(rp, 0.0, 1.0)
			# 機首前方を突き抜ける紅蓮・白熱のV字突撃槍オーラ（まさに閉じた隔壁をブチ破る破城槌！）
			var tip := p_loc + Vector2(0.0, -44.0 * rp * pulse)
			var wing_l := p_loc + Vector2(-42.0 * rp, 28.0)
			var wing_r := p_loc + Vector2(42.0 * rp, 28.0)
			var cone := PackedVector2Array([wing_l, tip, wing_r, p_loc + Vector2(0.0, 12.0)])
			draw_colored_polygon(cone, Color(1.0, 0.28, 0.10, 0.24 * alpha_r))
			draw_polyline(PackedVector2Array([wing_l, tip, wing_r]), Color(1.0, 0.22, 0.12, 0.88 * alpha_r), 7.5, false)
			draw_polyline(PackedVector2Array([wing_l + Vector2(5.0, -5.0), tip + Vector2(0.0, 4.0), wing_r + Vector2(-5.0, -5.0)]), Color(1.0, 0.94, 0.72, 0.98 * alpha_r), 3.0, false)
			draw_circle(tip + Vector2(0.0, 7.0), 11.0 * pulse, Color(1.0, 0.44, 0.16, 0.65 * alpha_r))
			draw_circle(tip + Vector2(0.0, 7.0), 6.0 * pulse, Color(1.0, 0.98, 0.88, 0.96 * alpha_r))

	# 3) 壁粉砕時の衝撃波リング＆灼熱火花スプラッシュ
	if _breach_shock_t >= 0.0 and _breach_shock_t < 1.0:
		var sp := inv * _breach_shock_pos
		var sa := (1.0 - _breach_shock_t)
		var rad := 22.0 + _ease_out(_breach_shock_t) * 195.0
		draw_arc(sp, rad, 0.0, TAU, 36, Color(1.0, 0.34, 0.14, sa * 0.90), 5.0, false)
		draw_arc(sp, rad * 0.76, 0.0, TAU, 32, Color(1.0, 0.95, 0.80, sa), 2.2, false)

	for sp in _breach_sparks:
		var a : float = clampf(float(sp["life"]) / maxf(float(sp["max"]), 0.01), 0.0, 1.0)
		var pt := inv * (sp["pos"] as Vector2)
		var sz_px : float = float(sp["sz"])
		var col := Color(1.0, 0.82, 0.38, a) if bool(sp["hot"]) else Color(1.0, 0.26, 0.14, a)
		draw_rect(Rect2(roundf(pt.x - sz_px * 0.5), roundf(pt.y - sz_px * 0.5), sz_px, sz_px), col)

	# 4) シネマ帯＆衝突フラッシュ
	var tl := inv * view.position
	var sz := (inv * view.end) - tl
	var bar_k := 1.0 - _ease_out(clampf((_t - tilt_out_start) / maxf(handoff_start - tilt_out_start, 0.01), 0.0, 1.0))
	var bar_h := roundf(22.0 * bar_k)
	if bar_h >= 1.0:
		draw_rect(Rect2(tl, Vector2(sz.x, bar_h)), Color(0.03, 0.02, 0.04, 0.94))
		draw_rect(Rect2(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(sz.x, bar_h)), Color(0.03, 0.02, 0.04, 0.94))
		draw_line(Vector2(tl.x, tl.y + bar_h), Vector2(tl.x + sz.x, tl.y + bar_h), Color(1.0, 0.24, 0.16, 0.80 * bar_k), 1.4)
		draw_line(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(tl.x + sz.x, tl.y + sz.y - bar_h), Color(1.0, 0.24, 0.16, 0.80 * bar_k), 1.4)
	if _cloud_flash_a > 0.01:
		draw_rect(Rect2(tl, sz), Color(1.0, 0.72, 0.48, _cloud_flash_a))

## 遠景ブラックスワン専用の飛行機雲＆白いソニックブーム輪レイヤー（z_index=13 で雲・自機より確実に奥へ描画）
class _SwanTrailFX extends Node2D:
	var owner_dir

	func _draw() -> void:
		var d = owner_dir
		if d == null or d._swan_alpha <= 0.02 or not is_instance_valid(d._swan_node) or not d._swan_node.visible:
			return
		var inv := get_global_transform().affine_inverse()
		var sp_loc : Vector2 = inv * d._swan_pos
		var ang : float = d._swan_ang
		var a : float = d._swan_alpha
		var fwd := Vector2.from_angle(ang)
		var right := Vector2(-fwd.y, fwd.x)

		# 遠景の白い飛行機雲（両翼端から長く空を横切る!）
		var segs := 14
		for side : float in [-1.0, 1.0]:
			var root := sp_loc - fwd * 6.0 + right * (15.0 * side)
			for i in segs:
				var u0 := float(i) / float(segs)
				var u1 := float(i + 1) / float(segs)
				var p0 := root - fwd * (u0 * 260.0)
				var p1 := root - fwd * (u1 * 260.0)
				var fade := pow(1.0 - u0, 1.25) * a * 0.88
				if fade <= 0.02:
					continue
				draw_line(p0, p1, Color(0.84, 0.92, 1.0, 0.32 * fade), 3.2 + u0 * 2.5, false)
				draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.84 * fade), 1.5, false)

		# 遠景ブラックスワンの白いソニックブーム輪
		var sc := 0.56
		var phase : float = d._t * 2.0 + 0.3
		for k in 2:
			var u := fposmod(phase + float(k) * 0.5, 1.0)
			var ox := (6.0 - u * 46.0) * sc
			var rx := (6.0 + u * 10.0) * sc
			var ry := (18.0 + u * 40.0) * sc
			var ring_a := sin(u * PI) * 0.95 * a
			if ring_a <= 0.02:
				continue
			var center := sp_loc + fwd * ox
			var pts := PackedVector2Array()
			pts.resize(33)
			for s in 33:
				var a0 := TAU * float(s) / 32.0
				pts[s] = center + fwd * (cos(a0) * rx) + right * (sin(a0) * ry)
			draw_polyline(pts, Color(0.84, 0.94, 1.0, 0.40 * ring_a), 4.0, false)
			draw_polyline(pts, Color(1.0, 1.0, 1.0, ring_a), 2.0, false)

## 横視点バトル飛来用：敵機スプライトより手前に白いソニックブーム輪＆紅蓮ロックオン枠を描くレイヤー
class _InterceptOverlayFX extends Node2D:
	var owner_dir

	func _draw() -> void:
		var d = owner_dir
		if d == null or d._mode != d.Mode.SIDE_INTERCEPT:
			return
		var inv := get_global_transform().affine_inverse()
		var face_end : float = d._dur * 0.52
		var orbit_end : float = d._dur * 0.88
		var face_u : float = clampf(d._t / maxf(face_end, 0.01), 0.0, 1.0)
		var orbit_raw : float = clampf((d._t - face_end) / maxf(orbit_end - face_end, 0.01), 0.0, 1.0)
		var fx_a : float = 1.0 - d._ease_in_out(clampf((orbit_raw - 0.55) / 0.45, 0.0, 1.0))

		for i in d._enemy_sprites.size():
			var sp : Sprite2D = d._enemy_sprites[i]
			if not is_instance_valid(sp) or not sp.visible:
				continue
			var e_loc : Vector2 = inv * sp.global_position
			var e_ang : float = d._intercept_enemy_angs[i] if i < d._intercept_enemy_angs.size() else PI
			var fwd := Vector2.from_angle(e_ang)
			var right := Vector2(-fwd.y, fwd.x)

			# 白いソニックブーム衝撃波輪
			var boom_a := sin(clampf(face_u, 0.0, 1.0) * PI) * fx_a
			if boom_a > 0.04:
				var phase : float = d._t * 1.9 + float(i) * 0.25
				for k in 2:
					var u := fposmod(phase + float(k) * 0.5, 1.0)
					var ox := (10.0 - u * 44.0) * 0.9
					var rx := (7.0 + u * 10.0) * 0.9
					var ry := (22.0 + u * 36.0) * 0.9
					var ring_a := sin(u * PI) * 0.95 * boom_a
					if ring_a <= 0.02:
						continue
					var center := e_loc + fwd * ox
					var pts := PackedVector2Array()
					pts.resize(33)
					for s in 33:
						var a0 := TAU * float(s) / 32.0
						pts[s] = center + fwd * (cos(a0) * rx) + right * (sin(a0) * ry)
					draw_polyline(pts, Color(0.84, 0.94, 1.0, 0.42 * ring_a), 4.4, false)
					draw_polyline(pts, Color(1.0, 1.0, 1.0, ring_a), 2.2, false)

			# 紅蓮の交戦ターゲットロックオン・ブラケット
			if d._t > face_end * 0.20 and d._t < orbit_end:
				var lk_u : float = d._ease_out(clampf((d._t - face_end * 0.20) / (face_end * 0.45), 0.0, 1.0))
				var lk_a : float = (1.0 - clampf((orbit_raw - 0.65) / 0.35, 0.0, 1.0)) * 0.96
				var rad := lerpf(58.0, 38.0, lk_u)
				var arm := 11.0
				var col := Color(1.0, 0.22, 0.20, lk_a)
				for sx : float in [-1.0, 1.0]:
					for sy : float in [-1.0, 1.0]:
						var corner := e_loc + Vector2(sx * rad, sy * rad)
						draw_line(corner, corner + Vector2(-sx * arm, 0.0), col, 2.4, false)
						draw_line(corner, corner + Vector2(0.0, -sy * arm), col, 2.4, false)

## 3面開幕用：雲を貫通した瞬間に四方へ弾ける 2px 積雲パフ（puff_cloud.gdshader で元の Stage 3 雲と画風統一!）
class _SidePuffLayer extends Node2D:
	var owner_dir

	func _draw() -> void:
		var d = owner_dir
		if d == null or d._mode != d.Mode.SIDE_TO_TOPDOWN or d._side_white_tex == null:
			return
		var inv := get_global_transform().affine_inverse()
		for pf_v in d._pierce_puffs:
			var pf : Dictionary = pf_v
			var a := clampf(float(pf["life"]) / maxf(float(pf["max"]), 0.01), 0.0, 1.0)
			var pp := inv * Vector2(pf["pos"])
			var r := float(pf["rad"]) * lerpf(0.75, 1.25, 1.0 - a)
			var data_col := Color(float(pf["seed"]), float(pf["tone"]), a, 1.0)
			draw_texture_rect(d._side_white_tex, Rect2(pp - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, data_col)

## 3面開幕用：自機スプライト(z=27)より手前(z=29)に垂直ソニックブーム輪・雲貫通衝撃波・レターボックスを描くレイヤー
class _SideOverlayFX extends Node2D:
	var owner_dir

	func _draw() -> void:
		var d = owner_dir
		if d == null or d._mode != d.Mode.SIDE_TO_TOPDOWN:
			return
		var view := CameraView.visible_rect(self)
		var inv := get_global_transform().affine_inverse()
		var s : float = maxf(d._dur / 4.95, 0.5)
		var t2 : float = 2.40 * s
		var t3 : float = 3.70 * s
		var break_raw : float = clampf((d._t - t3) / maxf(d._dur - t3, 0.4), 0.0, 1.0)

		# 1) 塔旋回直後の音速突破・発射点ビッグ・ソニックブーム輪("ビューーん!!"の起点!)
		if d._climb_boom_t >= 0.0 and d._climb_boom_t <= 1.0:
			var bu : float = d._climb_boom_t
			var eo : float = d._ease_out(bu)
			var ba := (1.0 - bu) * (1.0 - bu * 0.35)
			var bp : Vector2 = inv * d._climb_boom_pos
			var segs := 36
			for ring_i in 2:
				var r_off := float(ring_i) * 0.16
				var ru := clampf((bu - r_off) / (1.0 - r_off), 0.0, 1.0)
				if ru <= 0.0:
					continue
				var reo : float = d._ease_out(ru)
				var rx := lerpf(18.0, 162.0 if ring_i == 0 else 118.0, reo)
				var ry := lerpf(7.0, 48.0 if ring_i == 0 else 34.0, reo)
				var ra := (1.0 - ru) * (0.98 if ring_i == 0 else 0.78)
				var pts := PackedVector2Array()
				pts.resize(segs + 1)
				for k in segs + 1:
					var a0 := TAU * float(k) / float(segs)
					pts[k] = bp + Vector2(cos(a0) * rx, sin(a0) * ry + ru * 18.0)
				draw_polyline(pts, Color(0.80, 0.94, 1.0, 0.45 * ra), 7.0 - ru * 3.5, false)
				draw_polyline(pts, Color(1.0, 1.0, 1.0, ra), 3.4 - ru * 1.4, false)
			# 放射ドット衝撃ティック
			for k in 12:
				var ang := TAU * float(k) / 12.0
				var r0 := lerpf(14.0, 72.0, eo)
				var r1 := r0 + lerpf(24.0, 8.0, bu)
				var p0 := bp + Vector2(cos(ang) * r0 * 1.25, sin(ang) * r0 * 0.50)
				var p1 := bp + Vector2(cos(ang) * r1 * 1.25, sin(ang) * r1 * 0.50)
				draw_line(p0, p1, Color(1.0, 0.98, 0.94, 0.78 * ba), 2.0, false)

		# 2) 垂直急上昇中(t2..t3+0.25s)：機首＆両翼を包む鮮烈な白いマッハ円錐＋連続ソニックブーム輪!
		if d._t >= t2 and is_instance_valid(d._ship_sprite) and d._ship_sprite.visible and d._climb_power > 0.04:
			var fp : Vector2 = inv * d._ship_sprite.global_position
			var fsc : float = clampf(d._ship_sprite.scale.y / maxf(d._ship_base_scale.y, 0.01), 0.75, 1.45)
			var cp : float = d._climb_power * lerpf(1.0, 0.55, d._cloud_entry_veil)
			# マッハ凝縮ベーパー・コーン（2pxスナップのドット帯を機首後方へ重ねる）
			for step in 8:
				var u := float(step) / 7.0
				var y := roundf(-14.0 + u * 44.0) * fsc
				var hw := roundf((6.0 + u * 34.0) * fsc)
				var ca := (0.62 - u * 0.34) * cp
				draw_rect(Rect2(roundf(fp.x - hw), roundf(fp.y + y), hw * 2.0, 4.0), Color(0.96, 0.98, 1.0, ca))
			# 連続する白い楕円ソニックブーム輪（機体の周りを高速で下方へ抜けていく!）
			var phase : float = d._t * 2.85
			var segs := 36
			for k in 3:
				var u := fposmod(phase + float(k) / 3.0, 1.0)
				var oy := (-14.0 + u * 72.0) * fsc
				var rx := (22.0 + u * 54.0) * fsc
				var ry := (7.0 + u * 15.0) * fsc
				var ra := sin(u * PI) * 0.98 * cp
				if ra <= 0.02:
					continue
				var center := fp + Vector2(0.0, oy)
				var pts := PackedVector2Array()
				pts.resize(segs + 1)
				for idx in segs + 1:
					var a0 := TAU * float(idx) / float(segs)
					pts[idx] = center + Vector2(cos(a0) * rx, sin(a0) * ry)
				var cw := maxf((3.6 - u * 1.4) * fsc, 1.8)
				draw_polyline(pts, Color(0.82, 0.94, 1.0, 0.44 * ra), cw * 2.3, false)
				draw_polyline(pts, Color(1.0, 1.0, 1.0, ra), cw, false)

		# 3) 雲を貫通した瞬間のブチ抜き衝撃波リング!（雲パフは直下の _SidePuffLayer で 2px 積雲描画）
		if d._pierce_ring_t >= 0.0 and d._pierce_ring_t <= 1.0:
			var pu : float = d._pierce_ring_t
			var peo : float = d._ease_out(pu)
			var pp : Vector2 = inv * d._pierce_pos
			var segs := 40
			for ring_i in 2:
				var rx := lerpf(20.0, 215.0 if ring_i == 0 else 150.0, peo)
				var ry := rx * 0.68
				var ra := (1.0 - pu) * (0.98 if ring_i == 0 else 0.74)
				var pts := PackedVector2Array()
				pts.resize(segs + 1)
				for idx in segs + 1:
					var a0 := TAU * float(idx) / float(segs)
					pts[idx] = pp + Vector2(cos(a0) * rx, sin(a0) * ry + pu * 36.0)
				var glow := Color(1.0, 0.84, 0.72, 0.48 * ra) if ring_i == 0 else Color(0.86, 0.95, 1.0, 0.40 * ra)
				draw_polyline(pts, glow, 8.0 - pu * 4.5, false)
				draw_polyline(pts, Color(1.0, 0.98, 0.95, ra), 3.6 - pu * 1.8, false)

		# 4) シネマレターボックス（雲を突き抜けた瞬間にスッと引く!）
		var tl := inv * view.position
		var sz := (inv * view.end) - tl
		var bar_h := roundf(24.0 * (1.0 - d._ease_out(break_raw)))
		if bar_h >= 1.0:
			draw_rect(Rect2(tl, Vector2(sz.x, bar_h)), Color(0.03, 0.03, 0.05, 0.94))
			draw_rect(Rect2(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(sz.x, bar_h)), Color(0.03, 0.03, 0.05, 0.94))

		# 5) ソニックブーム点火・雲突き抜け瞬間の夕焼けフラッシュ
		if d._cloud_flash_a > 0.01:
			draw_rect(Rect2(tl, sz), Color(1.0, 0.92, 0.86, d._cloud_flash_a))

		# 6) 冒頭0.28秒のシネマフェードイン
		if d._t < 0.28:
			var fin : float = 1.0 - d._ease_out(clampf(d._t / 0.28, 0.0, 1.0))
			draw_rect(Rect2(tl, sz), Color(0.03, 0.03, 0.05, fin))
