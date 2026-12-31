extends Node2D
class_name LepidoGreatThingEntry
## EX面（氷海ステージ）ボス「全域対応型潜水艦 レピド・コンパス」専用：
## ダライアス外伝『GREAT THING』オマージュの 3D 急浮上 → 豪快着水 → 真上出港シネマティック！
##
## 構成（合計約 6.2 秒・2D/3D スプライト重複ゼロ＆ポップインゼロ）：
##   1. [0.00〜0.95s] 全プレイHUDを左右外へ滑らかに退避＋黒シネマバー展開。
##                    3D氷海背景(z=-4)が実 SeaIceGround(-10) へ滑らかに溶け込み、海面下に巨大魚影＆双眸ソナーが走る!
##   2. [0.95〜1.95s] 真上(89.6°)から低角度3D氷海パース(16°)へダイナミックにチルトダウン!
##                    極北のオーロラ＆氷山水平線が出現し、海面が沸騰・3D流氷が軋み割れる!
##   3. [1.95〜3.75s] ざぱぁーーっ!! 本編レピド実スプライト＋立体艦底キールを纏った巨大3D潜水艦が
##                    巨大なドット絵水柱・船体両舷からの滝・爆散飛沫を巻き上げて天空へ急浮上!
##   4. [3.75〜5.15s] どぱぁーーん!! 雷鳴のような豪快着水＆巨大白波リング →
##                    真上トップダウン(89.6°)へ滑らかに旋回復帰しながら、本編レピドの実待機座標(hold_y)へ出港!
##   5. [5.15〜6.20s] 出港完了と同時に 1:1 座標一致で実2Dレピドへシームレス引継ぎ（重複0フレーム!）＆
##                    退避していた全プレイHUDが TRANS_BACK で気持ちよく復帰し、即座に戦闘開始!!

signal sail_out_handoff(boss_world_pos : Vector2)
signal finished

const _Pixel3DBackdrop := preload("res://Component/Stage/pixel_3d_backdrop.gd")
const _FontJa : Font = preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")

## 演出の全長（秒）
@export var duration : float = 6.20
## 本編 LepidoDock.hold_y と一致させる真上出港時の目標Y（画面上端からの px）
@export var hold_y : float = 125.0
## プレイ中HUDを退避＆出港時に復帰させるか
@export var hide_hud : bool = true
## CinemaLab 等のデモ用：HUD の名前ホワイトリストを緩めて実験場HUD以外も対象にするか
@export var include_all_low_layers : bool = true

var _backdrop : Node = null
var _player_exit : Node = null
var _player_returned : bool = false
var _t : float = 0.0
var _active : bool = false
var _manual_step : bool = false
var _handoff_emitted : bool = false
var _splash_fired : bool = false
var _breach_burst_fired : bool = false

# UI 退避＆復帰管理（途中破棄されても _exit_tree で確実に復元!）
var _ui_hidden : bool = false
var _hidden_ui : Array[Dictionary] = [] # {layer: CanvasLayer, home: Vector2, side: float}

# シネマティック黒帯＆最小限のボス名プレート（layer = 65）
var _cinema_layer : CanvasLayer
var _bar_top : ColorRect
var _bar_bot : ColorRect
var _title_label : Label
var _bar_ratio : float = 0.0

# 2D ドット絵水柱・滝・爆発しぶき・着水波紋パーティクル（z_index = -3：3D背景の上、自機の下!）
var _sprays : Array[Dictionary] = []
var _rings : Array[Dictionary] = []
var _flash_a : float = 0.0
var _sub_3d_pos : Vector3 = Vector3(0.0, -7.0, -1.5)
var _sub_3d_pitch : float = -42.0
var _sub_3d_visible : bool = false
var _breach_power : float = 0.0
var _waterfall_power : float = 0.0
var _boil_power : float = 0.0
var _wake_2d_power : float = 0.0

## シーンへ即座に再生インスタンスを生成して開始
static func play(tree : SceneTree, target_hold_y : float = 125.0, hide_gameplay_hud : bool = true) -> Node:
	if tree == null or tree.current_scene == null:
		return null
	var script : GDScript = load("res://Component/Sea/lepido_great_thing.gd") as GDScript
	var node : Node = script.new()
	node.set("hold_y", target_hold_y)
	node.set("hide_hud", hide_gameplay_hud)
	tree.current_scene.add_child(node)
	node.call("start")
	return node

func _ready() -> void:
	z_as_relative = false
	z_index = -3 # Pixel3DBackdrop(-4)より手前、Player(0..2)やEnemyBullet(37)より奥!
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _exit_tree() -> void:
	# どのような経路で解放されても、退避したHUDが消えたままにならない安全保証!
	if _ui_hidden:
		_restore_ui(true)
	if is_instance_valid(_backdrop):
		_backdrop.queue_free()
		_backdrop = null
	if is_instance_valid(_cinema_layer):
		_cinema_layer.queue_free()
		_cinema_layer = null

func start() -> void:
	_t = 0.0
	_active = true
	_handoff_emitted = false
	_player_returned = false
	_splash_fired = false
	_breach_burst_fired = false
	_sprays.clear()
	_rings.clear()
	_flash_a = 0.0
	# 3D急浮上カメラ切替の開始と同時に、自機がカッコよく高Gバンク旋回で画面外へ離脱!
	if not _manual_step and not is_instance_valid(_player_exit):
		var exit_script : GDScript = load("res://Component/Stage/player_cinema_exit.gd") as GDScript
		if exit_script:
			var p : Player = null
			for n in get_tree().get_nodes_in_group("player"):
				if n is Player:
					p = n as Player
					break
			if is_instance_valid(p):
				_player_exit = exit_script.new()
				add_child(_player_exit)
				_player_exit.call("depart", p, 1.0)

	if not is_instance_valid(_backdrop):
		_backdrop = _Pixel3DBackdrop.new()
		_backdrop.set_show_sky(true)
		var host := get_parent() if get_parent() else self
		host.add_child(_backdrop)
		_backdrop.z_index = -4 # SeaIceGround(-10)・GroundLayer(-5)の上、Player(0..2)の下!
	_backdrop.visible = true
	_backdrop.intensity = 0.0
	_backdrop.auto_sway = false
	_backdrop.set_style(_Pixel3DBackdrop.Style.SKY_TOWERS)
	if _backdrop.has_method("set_arctic_breach_mode"):
		_backdrop.set_arctic_breach_mode(true)
	_backdrop.set_hero_tower(false, 0.0)
	_backdrop.set_approach_train(false, 80.0)

	_build_cinema_bars()
	if hide_hud:
		_hide_ui()

	_apply_frame(0.0)
	queue_redraw()

func stop() -> void:
	_active = false
	if _ui_hidden:
		_restore_ui(true)
	if is_instance_valid(_backdrop):
		_backdrop.queue_free()
		_backdrop = null
	if is_instance_valid(_cinema_layer):
		_cinema_layer.queue_free()
		_cinema_layer = null
	if is_instance_valid(_player_exit):
		_player_exit.queue_free()
		_player_exit = null
	queue_redraw()

## テスト・スクリーンショット用：指定秒数の姿勢へ即座にシーク
func seek_for_test(t_sec : float) -> void:
	_manual_step = true
	if not _active:
		start()
	_t = clampf(t_sec, 0.0, duration)
	# シーク時にパーティクルも充実して見えるよう数フレーム分サンプリング
	_sprays.clear()
	_rings.clear()
	_apply_frame(0.016)
	for _k in 14:
		_update_fx_particles(0.045)
	queue_redraw()

func _build_cinema_bars() -> void:
	if is_instance_valid(_cinema_layer):
		return
	_cinema_layer = CanvasLayer.new()
	_cinema_layer.name = "GreatThingCinemaBars"
	_cinema_layer.layer = 65
	add_child(_cinema_layer)

	_bar_top = ColorRect.new()
	_bar_top.color = Color(0.02, 0.04, 0.06, 0.94)
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_top.anchor_left = 0.0
	_bar_top.anchor_right = 1.0
	_bar_top.anchor_top = 0.0
	_bar_top.anchor_bottom = 0.0
	_bar_top.offset_bottom = 0.0
	_cinema_layer.add_child(_bar_top)

	_bar_bot = ColorRect.new()
	_bar_bot.color = Color(0.02, 0.04, 0.06, 0.94)
	_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bot.anchor_left = 0.0
	_bar_bot.anchor_right = 1.0
	_bar_bot.anchor_top = 1.0
	_bar_bot.anchor_bottom = 1.0
	_bar_bot.offset_top = 0.0
	_cinema_layer.add_child(_bar_bot)

	_title_label = Label.new()
	_title_label.text = "全域対応型潜水艦  レピド・コンパス"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_override("font", _FontJa)
	_title_label.add_theme_font_size_override("font_size", 11)
	_title_label.add_theme_color_override("font_color", Color(0.76, 0.95, 1.0, 1.0))
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_label.modulate.a = 0.0
	_bar_bot.add_child(_title_label)

func _hide_ui() -> void:
	_ui_hidden = true
	_scan_and_hide_ui_layers(false)

func _scan_and_hide_ui_layers(instant : bool) -> void:
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene == null:
		return
	var width := get_viewport().get_visible_rect().size.x
	for node in scene.find_children("*", "CanvasLayer", true, false):
		var layer := node as CanvasLayer
		if layer == null or not layer.visible:
			continue
		if layer.layer >= 70 or is_ancestor_of(layer) or layer == _cinema_layer:
			continue
		if layer is SeaFrost:
			continue
		if layer.name.contains("Debug") or layer.name.contains("Pause"):
			continue
		if _already_hidden(layer):
			continue
		var side := _ui_side(layer, width)
		var home := layer.offset
		_hidden_ui.append({"layer": layer, "home": home, "side": side})
		if instant or side == 0.0:
			layer.visible = false
		else:
			var tw := layer.create_tween()
			tw.tween_property(layer, "offset", home + Vector2(side * width * 0.65, 0.0), 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void:
				if is_instance_valid(layer) and _ui_hidden:
					layer.visible = false)

func _already_hidden(layer : CanvasLayer) -> bool:
	for entry in _hidden_ui:
		if entry["layer"] == layer:
			return true
	return false

func _restore_ui(instant : bool = false) -> void:
	_ui_hidden = false
	var width := get_viewport().get_visible_rect().size.x if is_inside_tree() else 360.0
	var order := 0
	for entry in _hidden_ui:
		var raw = entry["layer"]
		if not is_instance_valid(raw):
			continue
		var layer := raw as CanvasLayer
		if layer == null:
			continue
		var home : Vector2 = entry["home"]
		var side : float = float(entry["side"])
		layer.visible = true
		if instant or side == 0.0:
			layer.offset = home
		else:
			layer.offset = home + Vector2(side * width * 0.62, 0.0)
			var tw := layer.create_tween()
			tw.tween_interval(order * 0.06)
			tw.tween_property(layer, "offset", home, 0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			order += 1
	_hidden_ui.clear()

static func _ui_side(layer : CanvasLayer, width : float) -> float:
	if layer is IgniteHint:
		return 0.0
	var total := 0.0
	var count := 0
	for node in layer.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size.x >= width * 0.9:
			continue
		if control.find_children("*", "Control", false, false).size() > 0:
			continue
		total += control.get_global_rect().get_center().x
		count += 1
	if count == 0:
		return -1.0
	return -1.0 if total / count < width * 0.5 else 1.0

func _process(delta : float) -> void:
	if not _active or _manual_step:
		return
	_t += delta
	# 演出中に遅れて出現したボスHPバー等のHUDも確実に退避対象へ取り込む
	if _ui_hidden and _t < 4.95:
		_scan_and_hide_ui_layers(true)
	var exit_done : bool = (not is_instance_valid(_player_exit)) or bool(_player_exit.call("is_done"))
	if _t >= duration and exit_done:
		stop()
		finished.emit()
		queue_free()
		return
	_apply_frame(delta)
	_update_fx_particles(delta)
	queue_redraw()

static func _ease_in(u : float) -> float:
	return u * u * u

static func _ease_out(u : float) -> float:
	var k := 1.0 - u
	return 1.0 - k * k * k

static func _ease_in_out(u : float) -> float:
	return 2.0 * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 2.0) * 0.5

## 真上トップダウン(r=22m, fov=52°)で実2Dレピドの hold_y 座標へ1:1一致する3Dの Z 座標を厳密計算
func _topdown_target_z() -> float:
	var view := CameraView.visible_rect(self)
	if view.size.y <= 1.0:
		return -5.56
	var padded_h := view.size.y + 48.0 # Pixel3DBackdrop._sync_screen_sprite の view.grow(24) と完全一致!
	var deck_dist := 22.0 - 1.05       # orbit_radius(22m) - deck_y(1.05m)
	var world_h := 2.0 * deck_dist * tan(deg_to_rad(26.0))
	var px_per_m := padded_h / world_h
	var dy_from_center := (view.position.y + hold_y) - view.get_center().y
	return dy_from_center / px_per_m

func _apply_frame(delta : float) -> void:
	if not is_instance_valid(_backdrop):
		return

	var target_z := _topdown_target_z()
	var shake_s := GameSettings.shake_scale()
	var t_shadow_end := 0.95
	var t_tilt_end := 1.95
	var t_breach_end := 3.75
	var t_splash_end := 4.30
	var t_sail_end := 5.20

	_breach_power = 0.0
	_waterfall_power = 0.0
	_boil_power = 0.0
	_wake_2d_power = 0.0

	var title_a := 0.0

	if _t < t_shadow_end:
		# Beat 1: UI退避＆真上の海からシームレスに3D氷海へクロスフェード＋海面下に巨大魚影＆双眸ソナー!
		var u := clampf(_t / t_shadow_end, 0.0, 1.0)
		_bar_ratio = _ease_out(clampf(u / 0.55, 0.0, 1.0))
		_backdrop.visible = true
		_backdrop.intensity = _ease_out(clampf(u / 0.45, 0.0, 1.0))
		_backdrop.scroll_speed = lerpf(8.0, 12.0, u)
		_backdrop.set_camera_orbit(0.0, 89.6, 0.0, 22.0, 0.0)
		_backdrop.set_arctic_shadow(sin(minf(u * 1.15, 1.0) * PI * 0.5), lerpf(-7.5, -1.2, _ease_in_out(u)))
		_backdrop.set_arctic_ice_crack(0.0)
		_backdrop.set_arctic_breach_fx(0.0, 0.0, -1.0, 0.75)
		_sub_3d_visible = false
		_backdrop.set_arctic_sub_pose(Vector3(0.0, -8.0, -1.2), -24.0, 0.0, 1.0, false)
	elif _t < t_tilt_end:
		# Beat 2: 低角度3/4斜め氷海パース(89.6°→27.5°, az=-32°)へチルトダウン＆海面沸騰・流氷亀裂!
		var u := clampf((_t - t_shadow_end) / (t_tilt_end - t_shadow_end), 0.0, 1.0)
		var eu := _ease_in_out(u)
		_bar_ratio = 1.0
		var rumble := sin(_t * 48.0) * 0.35 * u * shake_s
		_backdrop.visible = true
		_backdrop.intensity = 1.0
		_backdrop.scroll_speed = lerpf(12.0, 16.0, u)
		_backdrop.set_camera_orbit(lerpf(0.0, -38.0, eu) + rumble, lerpf(89.6, 21.5, eu), lerpf(0.0, -2.5, eu) + rumble * 0.6, lerpf(22.0, 19.2, eu), lerpf(0.0, 2.2, eu))
		_backdrop.set_arctic_shadow(1.0 - u * 0.75, lerpf(-1.2, 0.4, u))
		_backdrop.set_arctic_ice_crack(u * 0.32)
		_boil_power = clampf((u - 0.20) / 0.80, 0.0, 1.0)
		_backdrop.set_arctic_breach_fx(_boil_power * 0.92, 0.0, 0.0, 0.75 + u * 0.35)
		_sub_3d_visible = false
		_backdrop.set_arctic_sub_pose(Vector3(0.0, -6.5, -1.5), -28.0, 0.0, 1.0, false)
	elif _t < t_breach_end:
		# Beat 3: ざぱぁーーっ!! 3/4斜め低アングルで円筒耐圧船殻・双胴ポッド・司令塔・3D連装主砲・肉厚潜舵・垂直尾翼を誇示して天空へ急浮上!!
		var u := clampf((_t - t_tilt_end) / (t_breach_end - t_tilt_end), 0.0, 1.0)
		_bar_ratio = 1.0
		if not _breach_burst_fired:
			_breach_burst_fired = true
			_spawn_breach_burst()
			_flash_a = 0.14 * GameSettings.flash_scale()
		# 急加速で飛び出し、頂点で堂々と滞空する GREAT THING 型ブリーチ曲線!
		var rise_curve := sin(minf(u * 1.15, 1.0) * PI * 0.5)
		var sub_y := lerpf(-4.2, 3.6, rise_curve) + sin(u * PI) * 0.85
		var sub_z := lerpf(-1.8, 1.1, _ease_out(u))
		var sub_pitch := lerpf(-28.0, -11.0, _ease_in_out(u))
		var sub_roll := lerpf(-9.0, 5.0, _ease_in_out(u))
		_sub_3d_pos = Vector3(0.0, sub_y, sub_z)
		_sub_3d_pitch = sub_pitch
		_sub_3d_visible = true
		var rumble := sin(_t * 62.0) * (1.0 - u * 0.55) * 0.58 * shake_s
		_backdrop.visible = true
		_backdrop.intensity = 1.0
		_backdrop.scroll_speed = 18.0
		_backdrop.set_camera_orbit(
			lerpf(-38.0, -22.0, _ease_in_out(u)) + rumble * 1.4,
			lerpf(21.5, 31.0, _ease_in_out(u)),
			lerpf(-2.5, 1.0, u) + rumble * 0.9,
			lerpf(19.2, 20.6, u),
			lerpf(2.2, 3.2, rise_curve)
		)
		_backdrop.set_arctic_shadow(0.0, 0.0)
		_backdrop.set_arctic_ice_crack(0.32 + _ease_out(u) * 0.68)
		_backdrop.set_arctic_breach_fx(1.0 - u * 0.25, 0.0, sub_z * 0.35, 1.10 + u * 0.35)
		_backdrop.set_arctic_sub_pose(_sub_3d_pos, sub_pitch, sub_roll, 1.0, true)
		_breach_power = sin(clampf(u / 0.72, 0.0, 1.0) * PI)
		_waterfall_power = clampf((u - 0.10) / 0.90, 0.0, 1.0)
		_boil_power = 0.85
		title_a = clampf((u - 0.25) / 0.22, 0.0, 1.0)
	elif _t < t_splash_end:
		# Beat 4a: どぱぁーーん!! 雷鳴のような豪快着水＆巨大水柱＋白波衝撃輪!!
		var u := clampf((_t - t_breach_end) / (t_splash_end - t_breach_end), 0.0, 1.0)
		_bar_ratio = 1.0
		var sub_y := lerpf(3.8, -0.45, _ease_in(clampf(u / 0.62, 0.0, 1.0)))
		if u > 0.62:
			sub_y = lerpf(-0.45, 0.0, _ease_out((u - 0.62) / 0.38))
		if u >= 0.56 and not _splash_fired:
			_splash_fired = true
			_spawn_splashdown_burst()
			_flash_a = 0.18 * GameSettings.flash_scale()
		var sub_z := lerpf(1.2, 0.2, u)
		var sub_pitch := lerpf(-9.0, 6.0, clampf(u / 0.65, 0.0, 1.0))
		if u > 0.65:
			sub_pitch = lerpf(6.0, 0.0, _ease_out((u - 0.65) / 0.35))
		_sub_3d_pos = Vector3(0.0, sub_y, sub_z)
		_sub_3d_pitch = sub_pitch
		_sub_3d_visible = true
		var impact_shk := (1.0 - absf(u - 0.60) * 2.4)
		var rumble := sin(_t * 74.0) * maxf(impact_shk, 0.0) * 1.15 * shake_s
		_backdrop.visible = true
		_backdrop.intensity = 1.0
		_backdrop.scroll_speed = 22.0
		_backdrop.set_camera_orbit(
			lerpf(-22.0, -9.0, u) + rumble * 1.5,
			lerpf(31.0, 38.0, u),
			lerpf(1.0, 0.0, u) + rumble,
			lerpf(20.6, 21.0, u),
			lerpf(3.2, 1.6, u)
		)
		_backdrop.set_arctic_ice_crack(1.0)
		_backdrop.set_arctic_breach_fx(1.0, clampf((u - 0.55) / 0.45, 0.0, 1.0) * 0.6, sub_z, 1.45 + u * 0.45)
		_backdrop.set_arctic_sub_pose(_sub_3d_pos, sub_pitch, 0.0, 1.0, true)
		_waterfall_power = (1.0 - u) * 0.65
		_boil_power = 1.0
		title_a = 1.0
	elif _t < t_sail_end:
		# Beat 4b: 真上トップダウンへ滑らかに旋回上昇＆レピド水平出港（1:1 待機座標へ巡航!!）
		var u := clampf((_t - t_splash_end) / (t_sail_end - t_splash_end), 0.0, 1.0)
		var eu := _ease_in_out(u)
		_bar_ratio = 1.0 - _ease_in(clampf((u - 0.55) / 0.45, 0.0, 1.0))
		var sub_z := lerpf(0.2, target_z, eu)
		_sub_3d_pos = Vector3(0.0, 0.0, sub_z)
		_sub_3d_pitch = 0.0
		_sub_3d_visible = true
		_backdrop.visible = true
		_backdrop.intensity = 1.0
		_backdrop.scroll_speed = lerpf(24.0, 16.0, eu)
		_backdrop.set_camera_orbit(
			lerpf(-8.0, 0.0, eu),
			lerpf(38.0, 89.6, eu),
			0.0,
			lerpf(21.0, 22.0, eu),
			lerpf(1.6, 0.0, eu)
		)
		_backdrop.set_arctic_ice_crack(1.0)
		_backdrop.set_arctic_breach_fx((1.0 - eu) * 0.75, 0.6 + eu * 0.4, sub_z, 1.9)
		_backdrop.set_arctic_sub_pose(_sub_3d_pos, 0.0, 0.0, 1.0, true)
		_wake_2d_power = 0.55 + eu * 0.45
		title_a = 1.0 - clampf(u / 0.45, 0.0, 1.0)
	else:
		# Beat 5: 出港完了! 真上1:1シルエット一致のまま、3D氷海＆3D艦が滑らかに薄れつつ実2Dレピドへクロスフェード引継ぎ＆全HUD復帰!!
		var hu := clampf((_t - t_sail_end) / maxf(duration - t_sail_end, 0.01), 0.0, 1.0)
		_bar_ratio = 0.0
		if not _handoff_emitted:
			_handoff_emitted = true
			var view := CameraView.visible_rect(self)
			var handoff_pos := Vector2(view.get_center().x, view.position.y + hold_y)
			sail_out_handoff.emit(handoff_pos)
			if _ui_hidden:
				_restore_ui(false)
			if not _player_returned:
				_player_returned = true
				if is_instance_valid(_player_exit):
					_player_exit.call("return_to_battle")
		# 真上同座標で0.52秒かけて3D艦＋3D氷海を実2Dレピド＋実SeaIceGroundへ滑らかに溶かす（唐突な切替ゼロ!）
		var fade_u := _ease_in_out(clampf(hu / 0.58, 0.0, 1.0))
		_sub_3d_visible = fade_u < 0.99
		_backdrop.set_arctic_sub_pose(Vector3(0.0, 0.0, target_z), 0.0, 0.0, 1.0, _sub_3d_visible)
		_backdrop.set_arctic_breach_fx(0.0, 1.0 - fade_u, target_z, 1.0)
		_backdrop.set_camera_orbit(0.0, 89.6, 0.0, 22.0, 0.0)
		_backdrop.scroll_speed = 16.0
		_backdrop.intensity = 1.0 - fade_u
		_backdrop.visible = _backdrop.intensity > 0.01
		_wake_2d_power = (1.0 - fade_u) * 0.55

	if _flash_a > 0.0:
		_flash_a = maxf(_flash_a - delta * 1.4, 0.0)

	# シネマティック黒帯＆最小限タイトルの反映
	if is_instance_valid(_bar_top) and is_instance_valid(_bar_bot):
		var bh := 26.0 * _bar_ratio
		_bar_top.offset_bottom = bh
		_bar_bot.offset_top = -bh
	if is_instance_valid(_title_label):
		_title_label.modulate.a = title_a * _bar_ratio

func _spawn_breach_burst() -> void:
	if not is_instance_valid(_backdrop):
		return
	var origin : Vector2 = _backdrop.project_3d_to_world2d(Vector3(0.0, 0.2, 0.0))
	# 左右へ爆散する大水柱＆大しぶき!
	for i in 44:
		var side := -1.0 if (i % 2 == 0) else 1.0
		var col_like := (i < 16)
		_sprays.append({
			"pos": origin + Vector2(side * randf_range(8.0, 58.0), randf_range(-16.0, 12.0)),
			"vel": Vector2(side * (randf_range(18.0, 62.0) if col_like else randf_range(55.0, 175.0)), randf_range(-270.0, -145.0) if col_like else randf_range(-180.0, -70.0)),
			"life": randf_range(0.65, 1.25),
			"max": 1.25,
			"size": randf_range(5.0, 11.0) if col_like else randf_range(3.0, 7.0),
			"cyan": randf() < 0.45,
		})
	_rings.append({"pos": origin, "rx": 36.0, "ry": 12.0, "grow": 160.0, "life": 0.95, "max": 0.95})

func _spawn_splashdown_burst() -> void:
	if not is_instance_valid(_backdrop):
		return
	var origin : Vector2 = _backdrop.project_3d_to_world2d(Vector3(0.0, 0.2, _sub_3d_pos.z))
	# 豪快着水：左右へ吹き上がる巨大な白波の壁!
	for i in 56:
		var side := -1.0 if (i % 2 == 0) else 1.0
		_sprays.append({
			"pos": origin + Vector2(side * randf_range(14.0, 82.0), randf_range(-12.0, 18.0)),
			"vel": Vector2(side * randf_range(75.0, 240.0), randf_range(-230.0, -65.0)),
			"life": randf_range(0.55, 1.10),
			"max": 1.10,
			"size": randf_range(4.0, 10.0),
			"cyan": randf() < 0.35,
		})
	_rings.append({"pos": origin, "rx": 48.0, "ry": 16.0, "grow": 230.0, "life": 0.90, "max": 0.90})
	_rings.append({"pos": origin + Vector2(0.0, 8.0), "rx": 24.0, "ry": 8.0, "grow": 170.0, "life": 0.78, "max": 0.78})

func _update_fx_particles(delta : float) -> void:
	if not is_instance_valid(_backdrop):
		return
	# 1) 海面沸騰泡＆急浮上水柱の連続発生
	if _boil_power > 0.05:
		var origin : Vector2 = _backdrop.project_3d_to_world2d(Vector3(0.0, 0.2, _sub_3d_pos.z * 0.4))
		var n := int(ceil(_boil_power * 4.0))
		for _i in n:
			if _sprays.size() >= 180:
				break
			_sprays.append({
				"pos": origin + Vector2(randf_range(-74.0, 74.0), randf_range(-14.0, 16.0)),
				"vel": Vector2(randf_range(-42.0, 42.0), randf_range(-120.0, -45.0) * (0.6 + _breach_power)),
				"life": randf_range(0.32, 0.68),
				"max": 0.68,
				"size": randf_range(3.0, 7.0),
				"cyan": randf() < 0.50,
			})

	# 2) 巨体の両舷からザァーッと滝のように流れ落ちる海水カーテン!
	if _waterfall_power > 0.05 and _sub_3d_visible:
		for sx : float in [-2.35, 2.35]:
			var flank_3d := _sub_3d_pos + Vector3(sx, 0.6, randf_range(-2.6, 2.6))
			var fp : Vector2 = _backdrop.project_3d_to_world2d(flank_3d)
			if _sprays.size() < 190:
				_sprays.append({
					"pos": fp + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)),
					"vel": Vector2(signf(sx) * randf_range(12.0, 38.0), randf_range(28.0, 85.0)),
					"life": randf_range(0.34, 0.62),
					"max": 0.62,
					"size": randf_range(3.0, 6.5),
					"cyan": randf() < 0.40,
				})

	var alive_s : Array[Dictionary] = []
	for p in _sprays:
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			continue
		var v : Vector2 = p["vel"]
		v.y += 340.0 * delta
		p["vel"] = v
		p["pos"] = (p["pos"] as Vector2) + v * delta
		alive_s.append(p)
	_sprays = alive_s

	var alive_r : Array[Dictionary] = []
	for r in _rings:
		r["life"] = float(r["life"]) - delta
		if float(r["life"]) <= 0.0:
			continue
		var g : float = float(r["grow"]) * delta
		r["rx"] = float(r["rx"]) + g
		r["ry"] = float(r["ry"]) + g * 0.34
		alive_r.append(r)
	_rings = alive_r

func _draw() -> void:
	if not _active or not is_instance_valid(_backdrop):
		return
	var inv := get_global_transform().affine_inverse()

	# 1) 着水・急浮上ホワイトウォーター衝撃輪（ドット絵風に段差楕円で描画!）
	for r in _rings:
		var a : float = clampf(float(r["life"]) / maxf(float(r["max"]), 0.01), 0.0, 1.0)
		var c := inv * (r["pos"] as Vector2)
		var rx : float = float(r["rx"])
		var ry : float = float(r["ry"])
		var pts := PackedVector2Array()
		var segs := 28
		for i in segs + 1:
			var ang := TAU * float(i) / float(segs)
			pts.append(Vector2(roundf(c.x + cos(ang) * rx), roundf(c.y + sin(ang) * ry)))
		draw_polyline(pts, Color(0.62, 0.92, 0.96, a * 0.65), 4.0, false)
		draw_polyline(pts, Color(0.95, 1.0, 1.0, a * 0.90), 2.0, false)

	# 2) 急浮上時の巨大ドット絵水柱（船体両脇から天へ突き上げる白波の柱!!）
	if _breach_power > 0.04:
		var bp := _breach_power
		var base_l : Vector2 = inv * (_backdrop.project_3d_to_world2d(Vector3(-2.9, 0.2, 0.4)) as Vector2)
		var base_r : Vector2 = inv * (_backdrop.project_3d_to_world2d(Vector3( 2.9, 0.2, 0.4)) as Vector2)
		var col_h := 130.0 * bp
		for base_pt : Vector2 in [base_l, base_r]:
			for k in 5:
				var ox := (float(k) - 2.0) * 9.0
				var h_k := col_h * (1.0 - absf(float(k) - 2.0) * 0.19) * (0.85 + 0.15 * sin(_t * 28.0 + float(k) * 2.1))
				var w_k := 10.0 + (2.0 - absf(float(k) - 2.0)) * 3.0
				var top_y := roundf(base_pt.y - h_k)
				var x0 := roundf(base_pt.x + ox - w_k * 0.5)
				draw_rect(Rect2(x0, top_y, w_k, h_k), Color(0.68, 0.92, 0.96, 0.52 * bp))
				draw_rect(Rect2(x0 + 2.0, top_y + 4.0, maxf(w_k - 4.0, 2.0), maxf(h_k - 8.0, 2.0)), Color(0.94, 0.99, 1.0, 0.78 * bp))

	# 3) 巨体両舷から滝のように流れ落ちる海水筋（GREAT THING らしさの核!）
	if _waterfall_power > 0.05 and _sub_3d_visible:
		var wp := _waterfall_power
		for sx : float in [-2.4, -1.7, 1.7, 2.4]:
			var top_pt : Vector2 = inv * (_backdrop.project_3d_to_world2d(_sub_3d_pos + Vector3(sx, 0.7, 0.8)) as Vector2)
			var sea_pt : Vector2 = inv * (_backdrop.project_3d_to_world2d(Vector3(sx * 1.15, 0.1, _sub_3d_pos.z + 0.8)) as Vector2)
			if sea_pt.y > top_pt.y + 4.0:
				var h : float = sea_pt.y - top_pt.y
				var shimmer := 0.65 + 0.35 * sin(_t * 32.0 + sx * 5.0)
				draw_rect(Rect2(roundf(top_pt.x) - 3.0, roundf(top_pt.y), 6.0, h), Color(0.72, 0.94, 0.98, 0.45 * wp * shimmer))
				draw_rect(Rect2(roundf(top_pt.x) - 1.0, roundf(top_pt.y), 2.0, h), Color(0.96, 1.0, 1.0, 0.76 * wp * shimmer))

	# 4) 出港時のV字白波シェブロン＆泡筋（実2Dレピドの LepidoWake と違和感なく繋がるドット表現!）
	if _wake_2d_power > 0.04:
		var wk := _wake_2d_power
		var bow : Vector2 = inv * (_backdrop.project_3d_to_world2d(Vector3(0.0, 0.2, _sub_3d_pos.z + 5.7)) as Vector2)
		var bow_l : Vector2 = inv * (_backdrop.project_3d_to_world2d(Vector3(-1.4, 0.2, _sub_3d_pos.z + 4.9)) as Vector2)
		var bow_r : Vector2 = inv * (_backdrop.project_3d_to_world2d(Vector3( 1.4, 0.2, _sub_3d_pos.z + 4.9)) as Vector2)
		draw_polyline(PackedVector2Array([bow_l, bow, bow_r]), Color(0.92, 0.99, 1.0, 0.72 * wk), 3.0, false)
		for k in 5:
			var frac := fposmod(float(k) * 0.2 + _t * 0.75, 1.0)
			var alpha_k := (1.0 - frac) * 0.65 * wk
			var z_k := _sub_3d_pos.z + 4.6 - frac * 12.0
			var spread := 1.4 + frac * 3.0
			for sgn : float in [-1.0, 1.0]:
				var p0 : Vector2 = inv * (_backdrop.project_3d_to_world2d(Vector3(sgn * spread, 0.15, z_k)) as Vector2)
				var p1 : Vector2 = inv * (_backdrop.project_3d_to_world2d(Vector3(sgn * (spread + 0.55), 0.15, z_k - 1.4)) as Vector2)
				draw_line(p0, p1, Color(0.86, 0.98, 1.0, alpha_k), 2.5, false)

	# 5) 飛散ドットしぶき＆泡パーティクル
	for p in _sprays:
		var a : float = clampf(float(p["life"]) / maxf(float(p["max"]), 0.01), 0.0, 1.0)
		var pp := inv * (p["pos"] as Vector2)
		var sz : float = roundf(float(p["size"]) * (0.45 + 0.55 * a))
		var col := Color(0.70, 0.94, 0.98, a * 0.85) if bool(p["cyan"]) else Color(0.96, 1.0, 1.0, a * 0.92)
		draw_rect(Rect2(roundf(pp.x - sz * 0.5), roundf(pp.y - sz * 0.5), maxf(sz, 2.0), maxf(sz, 2.0)), col)

	# 6) 急浮上／着水瞬間の柔らかな水しぶきフラッシュ（EyeCare / flash_scale 準拠）
	if _flash_a > 0.004:
		var view := CameraView.visible_rect(self)
		var tl := inv * view.position
		var br := inv * view.end
		draw_rect(Rect2(tl, br - tl), Color(0.86, 0.98, 1.0, _flash_a))
