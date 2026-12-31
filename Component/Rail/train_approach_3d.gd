extends Node2D
class_name TrainApproach3D
## 2面ボス「バクリアー[特急]」登場時の3Dパース列車接近シネマティック。
## 低角度の3D工業線路パース（Pixel3DBackdrop CITY_INDUSTRIAL）の奥から、
## 3Dドット絵装甲特急が前照灯を輝かせてカメラへ猛烈に迫り、
## カメラが真上へチルトアップ（18°→89.6°）する瞬間に本物の2Dボス列車へシームレスに繋ぐ！

signal finished
signal handoff_ready

const _Pixel3DBackdrop := preload("res://Component/Stage/pixel_3d_backdrop.gd")

@export var duration : float = 3.60

var _backdrop : Node = null
var _player_exit : Node = null
var _player_returned : bool = false
var _t : float = 0.0
var _active : bool = false
var _flash_a : float = 0.0
var _flash_fired : bool = false
var _handoff_emitted : bool = false
var _manual_step : bool = false

## シーンへ即座に再生インスタンスを生成して開始
static func play(tree : SceneTree, dur : float = 3.60) -> Node:
	if tree == null or tree.current_scene == null:
		return null
	var script : GDScript = load("res://Component/Rail/train_approach_3d.gd") as GDScript
	var node : Node = script.new()
	node.set("duration", maxf(dur, 3.2))
	tree.current_scene.add_child(node)
	node.call("start")
	return node

func _ready() -> void:
	z_as_relative = false
	z_index = 24
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _exit_tree() -> void:
	if is_instance_valid(_backdrop):
		_backdrop.queue_free()
		_backdrop = null

func start() -> void:
	_t = 0.0
	_active = true
	_flash_a = 0.0
	_flash_fired = false
	_handoff_emitted = false
	_player_returned = false
	# 3Dカメラ切替の瞬間に自機がカッコよく高Gバンク旋回で画面外へ離脱（演出中の浮き防止!）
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
				_player_exit.call("depart", p, -1.0)
	if not is_instance_valid(_backdrop):
		_backdrop = _Pixel3DBackdrop.new()
		_backdrop.set_show_sky(true)
		var host := get_parent() if get_parent() else self
		host.add_child(_backdrop)
		_backdrop.z_index = -1 # RailGround(-10)・全2D列車(-2)より手前、Player(1)・自機弾(1)より奥!
	_backdrop.visible = true
	_backdrop.intensity = 0.0
	_backdrop.auto_sway = false
	_backdrop.set_style(_Pixel3DBackdrop.Style.CITY_INDUSTRIAL)
	if _backdrop.has_method("set_rail_corridor_mode"):
		# 2面開幕演出（play_stage2_rail_descent）と完全に同一の線路地面・架線門・電線・都市シルエットを使用!
		_backdrop.set_rail_corridor_mode(true)
	# 本編 RailGround の色味・鮮明さに近づけ、遠景の都市シルエットまでくっきり見せる!
	if _backdrop.has_method("set_atmosphere"):
		_backdrop.set_atmosphere(
			Color(0.20, 0.24, 0.31),
			Color(0.32, 0.34, 0.41),
			Color(1.0, 1.0, 1.0),
			44.0,
			156.0
		)
	_backdrop.set_hero_tower(false, 0.0)
	_backdrop.set_approach_train(true, -76.0)
	_apply_frame(0.0)
	queue_redraw()

func stop() -> void:
	_active = false
	if is_instance_valid(_backdrop):
		_backdrop.queue_free()
		_backdrop = null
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
	_apply_frame(0.016)
	queue_redraw()

func _process(delta : float) -> void:
	if not _active or _manual_step:
		return
	_t += delta
	var exit_done : bool = (not is_instance_valid(_player_exit)) or bool(_player_exit.call("is_done"))
	if _t >= duration and exit_done:
		stop()
		finished.emit()
		queue_free()
		return
	_apply_frame(delta)
	queue_redraw()

static func _ease_in(u : float) -> float:
	return u * u * u

static func _ease_out(u : float) -> float:
	var k := 1.0 - u
	return 1.0 - k * k * k

static func _ease_in_out(u : float) -> float:
	return 2.0 * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 2.0) * 0.5

func _apply_frame(delta : float) -> void:
	if not is_instance_valid(_backdrop):
		return
	# 0.00..0.34s: 自機が真上視点のまま高G戦闘機ブレイク旋回で画面外へ離脱!（3D斜め線路と自機が絶対重ならない!）
	# 0.34..0.72s: 自機が抜けた瞬間に真上(89.6°)から左斜め低角度線路パース(-38°, 15°)へ滑らかにチルトダウン!
	# 0.72s..0.58*dur: 2面開幕と同一の複々線・架線門・電線・都市の影の奥から3D装甲特急が猛進!
	# 0.58..0.76*dur: 装甲特急が画面端へ抜け切ると同時に真上へ滑らかにチルトアップ（az: -16°→0°, el: 18°→89.6°）!
	# 0.76..1.00*dur: 真上到達と同時に handoff_ready 発火 → 2D実列車突入＆自機が画面下からアフターバーナー再突入!
	var depart_lead := minf(0.34, duration * 0.11)
	var tilt_in_end := depart_lead + minf(0.38, duration * 0.11)
	var approach_end := duration * 0.58
	var tilt_end := duration * 0.76

	if _t < depart_lead:
		var u := clampf(_t / maxf(depart_lead, 0.01), 0.0, 1.0)
		_backdrop.visible = u > 0.25
		_backdrop.intensity = _ease_out(clampf((u - 0.25) / 0.75, 0.0, 1.0))
		_backdrop.scroll_speed = 18.0
		_backdrop.set_approach_train(true, -86.0)
		_backdrop.set_camera_orbit(0.0, 89.6, 0.0, 22.0, 0.0)
	elif _t < tilt_in_end:
		var u := clampf((_t - depart_lead) / maxf(tilt_in_end - depart_lead, 0.01), 0.0, 1.0)
		var eu := _ease_in_out(u)
		var az := lerpf(0.0, -38.0, eu)
		var el := lerpf(89.6, 15.0, eu)
		var roll := lerpf(0.0, -4.0, eu)
		var rad := lerpf(22.0, 21.5, eu)
		var piv_y := lerpf(0.0, 4.4, eu)
		_backdrop.visible = true
		_backdrop.intensity = 1.0
		_backdrop.scroll_speed = lerpf(18.0, 34.0, eu)
		_backdrop.set_approach_train(true, lerpf(-86.0, -74.0, u))
		_backdrop.set_camera_orbit(az, el, roll, rad, piv_y)
	elif _t < approach_end:
		var u := clampf((_t - tilt_in_end) / maxf(approach_end - tilt_in_end, 0.01), 0.0, 1.0)
		var eu := _ease_in_out(u)
		var train_z := lerpf(-74.0, 8.0, pow(u, 1.24))
		var shake := sin(_t * 52.0) * 0.42 * u * GameSettings.shake_scale()
		var az := lerpf(-38.0, -16.0, eu) + shake * 1.4
		var el := lerpf(15.0, 18.0, eu)
		var roll := lerpf(-4.0, -1.5, eu) + shake * 0.8
		var rad := lerpf(21.5, 18.5, eu)
		var piv_y := lerpf(4.4, 3.2, eu)
		_backdrop.visible = true
		_backdrop.intensity = 1.0
		_backdrop.scroll_speed = lerpf(34.0, 52.0, u)
		_backdrop.set_approach_train(true, train_z)
		_backdrop.set_camera_orbit(az, el, roll, rad, piv_y)
	elif _t < tilt_end:
		var u := clampf((_t - approach_end) / maxf(tilt_end - approach_end, 0.01), 0.0, 1.0)
		var eu := _ease_in_out(u)
		# 3D列車は途中で突然消さず、画面外（Z=+62）まで自然に走り抜けさせる!
		var train_z := lerpf(8.0, 62.0, u)
		var az := lerpf(-16.0, 0.0, eu)
		var el := lerpf(18.0, 89.6, eu)
		var roll := lerpf(-1.5, 0.0, eu)
		var rad := lerpf(18.5, 22.0, eu)
		var piv_y := lerpf(3.2, 0.0, eu)
		_backdrop.visible = true
		_backdrop.intensity = 1.0
		_backdrop.scroll_speed = lerpf(52.0, 18.0, eu)
		_backdrop.set_approach_train(true, train_z)
		_backdrop.set_camera_orbit(az, el, roll, rad, piv_y)
	else:
		var hu := clampf((_t - tilt_end) / maxf(duration - tilt_end, 0.01), 0.0, 1.0)
		if not _handoff_emitted:
			_handoff_emitted = true
			handoff_ready.emit()
		if not _player_returned:
			_player_returned = true
			if is_instance_valid(_player_exit):
				_player_exit.call("return_to_battle")
		if not _flash_fired:
			_flash_fired = true
			_flash_a = 0.14 * GameSettings.flash_scale()
		_backdrop.set_approach_train(false, 80.0)
		_backdrop.set_camera_pose(90.0, 0.0)
		_backdrop.scroll_speed = 16.0
		_backdrop.intensity = 1.0 - _ease_in_out(hu)
		_backdrop.visible = _backdrop.intensity > 0.01

	if _flash_a > 0.0:
		_flash_a = maxf(_flash_a - delta * 1.8, 0.0)

func _draw() -> void:
	if not _active:
		return
	var view := CameraView.visible_rect(self)
	var inv := get_global_transform().affine_inverse()
	var tl := inv * view.position
	var sz := (inv * view.end) - tl
	var depart_lead := minf(0.34, duration * 0.11)
	var tilt_in_end := depart_lead + minf(0.38, duration * 0.11)
	var approach_end := duration * 0.58
	var tilt_end := duration * 0.76

	# 1) 列車接近時のヘッドライト逆光グレア＆放射スピードライン（真上チルト開始時にすっと引く）
	if _t > tilt_in_end * 0.85 and _t < tilt_end:
		var u := clampf((_t - tilt_in_end) / maxf(approach_end - tilt_in_end, 0.01), 0.0, 1.0)
		var fade_in := clampf((_t - tilt_in_end * 0.85) / maxf(0.22, 0.01), 0.0, 1.0)
		var fade_tilt := (1.0 - clampf((_t - approach_end) / maxf((tilt_end - approach_end) * 0.55, 0.01), 0.0, 1.0)) * fade_in
		var vp := tl + Vector2(sz.x * 0.5, sz.y * lerpf(0.24, 0.34, _ease_in(u)))

		# 放射スピードライン（列車迫力の演出）
		var line_a := (0.16 + 0.34 * u) * fade_tilt
		if line_a > 0.02:
			for i in 18:
				var ang := TAU * float(i) / 18.0 + float(i % 2) * 0.08
				var r0 := lerpf(38.0, 16.0, u) + fposmod(_t * 280.0 + float(i) * 31.0, 56.0)
				var r1 := r0 + 44.0 + 42.0 * u
				var d := Vector2.from_angle(ang)
				draw_line(vp + d * r0, vp + d * r1, Color(1.0, 0.92, 0.76, line_a), 1.5, false)

		# ヘッドライトの強烈な横レンズフレア（先頭車前照灯の高さに完全一致！）
		if u > 0.25 and fade_tilt > 0.02:
			var glare := clampf((u - 0.25) / 0.75, 0.0, 1.0) * fade_tilt
			var flare_w := sz.x * (0.28 + 0.56 * glare)
			var flare_h := 2.0 + 4.0 * glare
			draw_rect(Rect2(vp.x - flare_w * 0.5, vp.y - flare_h * 0.5, flare_w, flare_h), Color(1.0, 0.94, 0.76, 0.45 * glare))
			draw_rect(Rect2(vp.x - flare_w * 0.22, vp.y - 1.5, flare_w * 0.44, 3.0), Color(1.0, 1.0, 0.95, 0.80 * glare))

		# 左右レール火花のアクセント
		var spark_a := u * fade_tilt
		if spark_a > 0.05:
			for k in 10:
				var side := -1.0 if k % 2 == 0 else 1.0
				var su := fposmod(_t * 3.4 + float(k) * 0.19, 1.0)
				var sx := vp.x + side * lerpf(18.0, sz.x * 0.36, su)
				var sy := lerpf(vp.y + 18.0, tl.y + sz.y - 10.0, su)
				draw_rect(Rect2(roundf(sx), roundf(sy), 3.0, 5.0), Color(1.0, 0.78, 0.34, 0.85 * spark_a))

	# 2) シネマレターボックス帯（開始時にスッと閉じ、真上移行完了時にスッと開く）
	var bar_k := 1.0
	if _t < tilt_in_end:
		bar_k = _ease_out(clampf(_t / maxf(tilt_in_end, 0.05), 0.0, 1.0))
	elif _t > approach_end:
		bar_k = 1.0 - _ease_out(clampf((_t - approach_end) / maxf(duration - approach_end, 0.1), 0.0, 1.0))
	var bar_h := roundf(22.0 * bar_k)
	if bar_h >= 1.0:
		draw_rect(Rect2(tl, Vector2(sz.x, bar_h)), Color(0.03, 0.03, 0.05, 0.92))
		draw_rect(Rect2(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(sz.x, bar_h)), Color(0.03, 0.03, 0.05, 0.92))
		# 帯の縁に工業警告の細赤ライン
		draw_line(Vector2(tl.x, tl.y + bar_h), Vector2(tl.x + sz.x, tl.y + bar_h), Color(0.92, 0.26, 0.18, 0.72 * bar_k), 1.0)
		draw_line(Vector2(tl.x, tl.y + sz.y - bar_h), Vector2(tl.x + sz.x, tl.y + sz.y - bar_h), Color(0.92, 0.26, 0.18, 0.72 * bar_k), 1.0)

	# 3) 2D実列車合流瞬間の白光フラッシュ
	if _flash_a > 0.01:
		draw_rect(Rect2(tl, sz), Color(1.0, 0.95, 0.84, _flash_a))
