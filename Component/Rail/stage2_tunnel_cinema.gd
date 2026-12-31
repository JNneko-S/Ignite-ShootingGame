extends Node2D
class_name Stage2TunnelCinema
## ステージ2（列車ステージ）中盤演出：
##   1. ドット絵の鉄道高架トンネル通過（入口アーチ → ナトリウム灯付き暗室トンネル天井 → 出口アーチ＆明転）
##      - RailGround（Loop this at the end.png / 240px × scale 2.6）の線路配置へ1px単位で完全同期!
##      - z_index = 0（RailGround(-10)・全列車(-2)・架線(-1)の上、自機/自機弾(1)・敵弾(37)の下）
##   2. 中ボス列車のレーザーによるトンネル天井破壊（穴開き演出）!!
##      - トンネル通過中に中ボス列車がレーザー（BeamShooter）を撃つと、トンネル天井がレーザー軌道に沿って
##        バリバリに焼き切られてギザギザの破壊穴が開き、焦げたコンクリート縁・溶断の赤熱発光・むき出しの鉄筋・
##        吹き飛ぶコンクリート破片＆火花・煙が舞い上がる! 開いた穴から下の列車と線路がくっきり覗く!
##   3. 背景固定の頭上架線スパーク（中ボス列車／高速列車の接近時、頭上トロリー線を青白電撃アークが疾走!）

const _TEX_ENTER_PATH := "res://Assets/Stage2Tunnel/tunnel_portal_enter.png"
const _TEX_EXIT_PATH := "res://Assets/Stage2Tunnel/tunnel_portal_exit.png"
const _TEX_WALL_PATH := "res://Assets/Stage2Tunnel/tunnel_wall_tile.png"
const _BREACH_SHADER_PATH := "res://Shaders/tunnel_roof_breach.gdshader"

const MAX_SHADER_HOLES : int = 32

## ステージ2本編でトンネルを自動発動する経過時間（秒）。中ボス1(10..44s: 17.5s〜レーザー)と中ボス2(70..104s: 77.5s〜レーザー)の照射帯に完全同期!
@export var auto_tunnel_times : PackedFloat32Array = PackedFloat32Array([15.2, 74.5])
## トンネル暗室区間の長さ（ワールド px）
@export var tunnel_length_px : float = 1950.0
## 列車接近時の頭上架線スパーク自動検知を有効にするか
@export var auto_wire_sparks : bool = true
## RailGround が存在しない実験場(CinemaLab)向けのフォールバックスクロール速度
@export var fallback_scroll_speed : float = 210.0

var _rail : RailGround
var _runner : StageRunner
var _tex_enter : Texture2D
var _tex_exit : Texture2D
var _tex_wall : Texture2D
var _roof_layer : Node2D
var _roof_mat : ShaderMaterial
var _fx_layer : Node2D

var _triggered_idx : int = 0
var _virtual_scroll : float = 0.0
var _tunnels : Array[Dictionary] = []
var _sparks : Array[Dictionary] = []
var _spark_particles : Array[Dictionary] = []
var _rubble : Array[Dictionary] = []
var _smokes : Array[Dictionary] = []
var _exit_gleam : float = 0.0
var _seen_trains : Dictionary = {}
var _ambient_spark_cd : float = 3.5
var _breach_scan_cd : float = 0.0
var _breach_shake_cd : float = 0.0

func _ready() -> void:
	z_as_relative = false
	z_index = 0 # RailGround(-10)・Train(-2)・RailPerspective(-1)より手前、Player/PlayerBullet(1)・Enemy(2)・Bullet(37)より奥!
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex_enter = _load_tex(_TEX_ENTER_PATH)
	_tex_exit = _load_tex(_TEX_EXIT_PATH)
	_tex_wall = _load_tex(_TEX_WALL_PATH)

	# レーザー穴あきシェーダーを適用するトンネル天井本体レイヤー
	_roof_layer = _TunnelRoofLayer.new()
	_roof_layer.owner_cinema = self
	_roof_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sh := load(_BREACH_SHADER_PATH) as Shader
	if sh:
		_roof_mat = ShaderMaterial.new()
		_roof_mat.shader = sh
		_roof_layer.material = _roof_mat
	add_child(_roof_layer)

	# 穴の縁のむき出し鉄筋・飛散コンクリート破片・溶断火花・煙・架線スパークを描く上乗せレイヤー
	_fx_layer = _TunnelOverlayFX.new()
	_fx_layer.owner_cinema = self
	_fx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_fx_layer)

static func _load_tex(res_path : String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res := load(res_path) as Texture2D
		if res:
			return res
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	return ImageTexture.create_from_image(img) if img else null

func _current_scroll() -> float:
	if is_instance_valid(_rail):
		return _rail.scrolled
	return _virtual_scroll

func _tile_scale() -> float:
	if is_instance_valid(_rail):
		return _rail.global_scale.x
	return 2.0

## ドット絵トンネル通過を手動または自動で開始（画面上端の外から滑らかに流れ込む!）
func trigger_tunnel(length_px : float = -1.0) -> void:
	var view := CameraView.visible_rect(self)
	if view.size.y <= 1.0:
		return
	var len_val := length_px if length_px > 100.0 else tunnel_length_px
	# 入口ポータルの下端が画面上端の外(view.position.y - 36px)から出現するようアンカーを厳密固定!
	var enter_anchor : float = (view.position.y - 36.0) - _current_scroll()
	_tunnels.append({
		"enter_anchor": enter_anchor,
		"length": len_val,
		"gleamed": false,
		"holes": [] as Array[Dictionary],
	})
	# トンネル進入予告として最寄り架線にも青白スパークを1本走らせる!
	trigger_wire_spark(-1, false)

## 指定線路（-1ならカメラ中央付近の線路）の頭上トロリー線へ青白電撃スパークを走らせる!
func trigger_wire_spark(rail_idx : int = -1, from_bottom : bool = false) -> void:
	var view := CameraView.visible_rect(self)
	if view.size.x <= 1.0:
		return
	var r := rail_idx
	if is_instance_valid(_rail):
		if r < 0 or r >= _rail.rail_count():
			r = _rail.nearest_rail(view.get_center().x + randf_range(-90.0, 90.0))
	else:
		r = clampi(r if r >= 0 else randi_range(0, 3), 0, 3)
	_sparks.append({
		"rail": r,
		"u": 0.0,
		"dur": 0.85,
		"from_bottom": from_bottom,
		"seed": randf() * 100.0,
	})

## 現在トンネル暗室内に居る濃さ（0..1）。テスト・照明演出用
func current_tunnel_darkness() -> float:
	if _tunnels.is_empty():
		return 0.0
	var view := CameraView.visible_rect(self)
	var mid_y := view.get_center().y
	var s := _tile_scale()
	var portal_h := (float(_tex_enter.get_height()) if _tex_enter else 68.0) * s
	var scroll := _current_scroll()
	var best := 0.0
	for tn in _tunnels:
		var enter_y : float = float(tn["enter_anchor"]) + scroll
		var inner_bot : float = enter_y - portal_h * 0.45
		var inner_top : float = enter_y - portal_h - float(tn["length"]) + portal_h * 0.45
		if mid_y <= inner_bot and mid_y >= inner_top:
			var d_edge := minf(inner_bot - mid_y, mid_y - inner_top)
			best = maxf(best, clampf(d_edge / 110.0, 0.0, 1.0))
	return best

## 現在トンネル天井に開いている破壊穴の総数（検証用）
func total_breach_holes() -> int:
	var n := 0
	for tn in _tunnels:
		n += (tn["holes"] as Array).size()
	return n

func _process(delta : float) -> void:
	if not is_instance_valid(_rail):
		_rail = RailGround.of(self)
	if not is_instance_valid(_runner):
		_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner

	if not is_instance_valid(_rail):
		_virtual_scroll += fallback_scroll_speed * delta
	else:
		# 本編ステージ2で3Dカットイン(Pixel3DBackdrop, z=-1/-4)が覆っている間は2Dトンネルを隠して重複を防ぐ
		var bg3d_a := _active_3d_backdrop_alpha()
		modulate.a = clampf(1.0 - bg3d_a, 0.0, 1.0)
		visible = modulate.a > 0.01

	# 1) ステージ2本編のスケジュール発動（途中ジャンプ時も通過済みインデックスを自動でスキップ!）
	if is_instance_valid(_runner):
		var st : float = _runner.stage_time
		while _triggered_idx < auto_tunnel_times.size() and st > auto_tunnel_times[_triggered_idx] + 3.0:
			_triggered_idx += 1
		if _triggered_idx < auto_tunnel_times.size():
			if st >= auto_tunnel_times[_triggered_idx] and st < 102.0:
				_triggered_idx += 1
				if _tunnels.is_empty() and not _is_train_cutin_active():
					trigger_tunnel(tunnel_length_px)

	# 2) 中ボス・高速列車の出現を自動検知し、該当線路の頭上架線へ青白スパークを発火!
	if auto_wire_sparks and is_instance_valid(_rail) and not _is_train_cutin_active():
		_scan_incoming_trains(delta)

	# 3) トンネル完了・出口明転チェック＋穴の拡大・余熱冷却更新
	var view := CameraView.visible_rect(self)
	var scroll := _current_scroll()
	var s := _tile_scale()
	var portal_h := (float(_tex_enter.get_height()) if _tex_enter else 68.0) * s
	var keep_tunnels : Array[Dictionary] = []
	for tn in _tunnels:
		var enter_y : float = float(tn["enter_anchor"]) + scroll
		var exit_bot_y : float = enter_y - portal_h - float(tn["length"])
		var exit_top_y : float = exit_bot_y - portal_h
		if not bool(tn["gleamed"]) and exit_bot_y > view.position.y + view.size.y * 0.35:
			tn["gleamed"] = true
			_exit_gleam = 0.16 * GameSettings.flash_scale()
		# 既存の破壊穴を爆砕展開(cur_rad → rad)＆赤熱冷却(heat → 0.12)
		var holes : Array = tn["holes"]
		for h in holes:
			h["cur_rad"] = move_toward(float(h["cur_rad"]), float(h["rad"]), delta * 460.0)
			h["heat"] = maxf(float(h["heat"]) - delta * 0.30, 0.12)
		if exit_top_y < view.end.y + 96.0:
			keep_tunnels.append(tn)
	_tunnels = keep_tunnels

	# 4) トンネル通過中に中ボス列車のレーザー（BeamShooter）が撃たれたら天井を焼き切り穴を開ける!!
	if _breach_shake_cd > 0.0:
		_breach_shake_cd = maxf(_breach_shake_cd - delta, 0.0)
	if not _tunnels.is_empty() and not _is_train_cutin_active():
		_breach_scan_cd -= delta
		if _breach_scan_cd <= 0.0:
			_breach_scan_cd = 0.06
			_scan_lasers_breach_tunnel(view, scroll, portal_h)

	if _exit_gleam > 0.0:
		_exit_gleam = maxf(_exit_gleam - delta * 0.48, 0.0)

	# 5) 架線スパーク＆破片・煙パーティクル更新
	var keep_sparks : Array[Dictionary] = []
	for sp in _sparks:
		sp["u"] = float(sp["u"]) + delta / maxf(float(sp["dur"]), 0.1)
		if float(sp["u"]) < 1.0:
			keep_sparks.append(sp)
			if randf() < 0.65:
				var wx := _wire_world_x(int(sp["rail"]), view)
				var sy := lerpf(view.end.y + 12.0, view.position.y - 12.0, float(sp["u"])) if bool(sp["from_bottom"]) else lerpf(view.position.y - 12.0, view.end.y + 12.0, float(sp["u"]))
				_spark_particles.append({
					"pos": Vector2(wx + randf_range(-3.0, 3.0), sy + randf_range(-6.0, 6.0)),
					"vel": Vector2(randf_range(-58.0, 58.0), randf_range(30.0, 120.0)),
					"life": randf_range(0.16, 0.34),
					"max_life": 0.34,
					"size": randf_range(2.0, 3.8),
					"hot": false,
				})
	_sparks = keep_sparks

	var keep_parts : Array[Dictionary] = []
	for p in _spark_particles:
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) > 0.0:
			var v : Vector2 = p["vel"]
			if bool(p.get("hot", false)):
				v.y += 220.0 * delta
				p["vel"] = v
			p["pos"] = (p["pos"] as Vector2) + v * delta
			keep_parts.append(p)
	_spark_particles = keep_parts

	var keep_rubble : Array[Dictionary] = []
	for rb in _rubble:
		rb["life"] = float(rb["life"]) - delta
		if float(rb["life"]) > 0.0:
			var v : Vector2 = rb["vel"]
			v.y += 310.0 * delta
			rb["vel"] = v
			rb["pos"] = (rb["pos"] as Vector2) + v * delta
			rb["rot"] = float(rb["rot"]) + float(rb["spin"]) * delta
			keep_rubble.append(rb)
	_rubble = keep_rubble

	var keep_smokes : Array[Dictionary] = []
	for sm in _smokes:
		sm["life"] = float(sm["life"]) - delta
		if float(sm["life"]) > 0.0:
			sm["pos"] = (sm["pos"] as Vector2) + (sm["vel"] as Vector2) * delta
			sm["rad"] = float(sm["rad"]) + 28.0 * delta
			keep_smokes.append(sm)
	_smokes = keep_smokes

	_sync_breach_shader(scroll)
	if is_instance_valid(_roof_layer):
		_roof_layer.queue_redraw()
	if is_instance_valid(_fx_layer):
		_fx_layer.queue_redraw()

## 発射中(FIRE)の中ボス列車レーザーを検出し、トンネル天井のレーザー通過ラインへギザギザ破壊穴を刻み込む!
func _scan_lasers_breach_tunnel(view : Rect2, scroll : float, portal_h : float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var active_beams : Array[BeamShooter] = []
	for node in scene.find_children("*", "BeamShooter", true, false):
		var bm := node as BeamShooter
		if bm == null or bm.state != BeamShooter.BeamState.FIRE:
			continue
		active_beams.append(bm)
	if active_beams.is_empty():
		return

	var screen_pad := view.grow(110.0)
	for tn in _tunnels:
		var enter_y : float = float(tn["enter_anchor"]) + scroll
		var enter_top_y : float = enter_y - portal_h
		var inner_top_y : float = enter_top_y - float(tn["length"])
		if inner_top_y > view.end.y + 40.0 or enter_y < view.position.y - 40.0:
			continue
		var holes : Array = tn["holes"]
		for bm in active_beams:
			var origin := bm.global_position
			var dir := Vector2.from_angle(bm._angle)
			var beam_len := minf(bm.cut_length, bm.length)
			# 砲口直上(dist=0)からレーザー軌道全体(最大760px)を一定間隔で走査し、トンネル天井＆アーチをブチ抜く!
			var dist := 0.0
			while dist <= minf(beam_len, 760.0):
				var pt := origin + dir * dist
				if screen_pad.has_point(pt) and pt.y >= inner_top_y + 10.0 and pt.y <= enter_y - 10.0:
					_try_punch_hole(tn, holes, pt, scroll, dist <= 1.0)
				dist += 38.0

func _try_punch_hole(_tn : Dictionary, holes : Array, world_pt : Vector2, scroll : float, is_muzzle : bool) -> void:
	var min_sep := 24.0 if is_muzzle else 30.0
	for h in holes:
		var hy : float = float(h["anchor_y"]) + scroll
		if Vector2(float(h["x"]), hy).distance_to(world_pt) < min_sep:
			# すでに穴がある場所をレーザーが再通過 → 溶断の赤熱グローを再加熱＋火花だけ散らす!
			h["heat"] = maxf(float(h["heat"]), 0.85)
			if randf() < 0.25:
				_spawn_breach_sparks(world_pt, 2)
			return

	# 最大上限を超えたら画面外に近い古い穴から入れ替え
	if holes.size() >= MAX_SHADER_HOLES:
		holes.remove_at(0)

	var rad := randf_range(44.0, 56.0) if is_muzzle else randf_range(30.0, 42.0)
	var rebars : Array[Dictionary] = []
	var rebar_n := 5 if is_muzzle else 3
	for k in rebar_n:
		var ang := randf() * TAU
		rebars.append({
			"ang": ang,
			"len": randf_range(8.0, 16.0),
			"bend": randf_range(-0.35, 0.35),
		})
	holes.append({
		"x": world_pt.x,
		"anchor_y": world_pt.y - scroll,
		"rad": rad,
		"cur_rad": 10.0,
		"heat": 1.0,
		"rebars": rebars,
	})
	_spawn_breach_burst(world_pt, is_muzzle)
	if _breach_shake_cd <= 0.0:
		_breach_shake_cd = 0.32
		var cam := StageCamera.of(self)
		if cam:
			cam.shake(4.8 if is_muzzle else 3.2, 0.22)

func _spawn_breach_burst(pos : Vector2, big : bool) -> void:
	# 1) 吹き飛ぶコンクリート破片ブロック（ドット絵風角礫）
	var n_rb := 10 if big else 6
	for _i in n_rb:
		if _rubble.size() >= 96:
			break
		var ang := randf() * TAU
		var spd := randf_range(75.0, 210.0) * (1.2 if big else 0.9)
		_rubble.append({
			"pos": pos + Vector2(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0)),
			"vel": Vector2.from_angle(ang) * spd + Vector2(0.0, -55.0),
			"life": randf_range(0.38, 0.72),
			"max_life": 0.72,
			"w": randf_range(5.0, 11.0),
			"h": randf_range(4.0, 9.0),
			"rot": randf() * TAU,
			"spin": randf_range(-9.0, 9.0),
			"shade": randf_range(0.18, 0.36),
		})
	# 2) レーザー溶断の高温火花スプラッシュ
	_spawn_breach_sparks(pos, 12 if big else 7)
	# 3) 破壊口から噴き上がる粉塵・黒煙パフ
	var n_sm := 4 if big else 2
	for _i in n_sm:
		if _smokes.size() >= 48:
			break
		_smokes.append({
			"pos": pos + Vector2(randf_range(-16.0, 16.0), randf_range(-14.0, 14.0)),
			"vel": Vector2(randf_range(-28.0, 28.0), randf_range(25.0, 75.0)),
			"rad": randf_range(8.0, 15.0),
			"life": randf_range(0.36, 0.64),
			"max_life": 0.64,
			"warm": randf() < 0.45,
		})

func _spawn_breach_sparks(pos : Vector2, count : int) -> void:
	for _i in count:
		if _spark_particles.size() >= 110:
			break
		var ang := randf() * TAU
		var spd := randf_range(90.0, 270.0)
		_spark_particles.append({
			"pos": pos + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0)),
			"vel": Vector2.from_angle(ang) * spd,
			"life": randf_range(0.18, 0.40),
			"max_life": 0.40,
			"size": randf_range(2.5, 4.5),
			"hot": true,
		})

func _sync_breach_shader(scroll : float) -> void:
	if _roof_mat == null or not is_instance_valid(_roof_layer):
		return
	var inv := _roof_layer.get_global_transform().affine_inverse()
	var packed : Array[Vector4] = []
	for tn in _tunnels:
		for h in (tn["holes"] as Array):
			if packed.size() >= MAX_SHADER_HOLES:
				break
			var lp := inv * Vector2(float(h["x"]), float(h["anchor_y"]) + scroll)
			packed.append(Vector4(lp.x, lp.y, float(h["cur_rad"]), float(h["heat"])))
	var cnt := packed.size()
	while packed.size() < MAX_SHADER_HOLES:
		packed.append(Vector4.ZERO)
	_roof_mat.set_shader_parameter("hole_count", cnt)
	_roof_mat.set_shader_parameter("holes", packed)

func _is_train_cutin_active() -> bool:
	return _active_3d_backdrop_alpha() > 0.05

func _active_3d_backdrop_alpha() -> float:
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene == null:
		return 0.0
	var max_a := 0.0
	for node in scene.find_children("*", "Pixel3DBackdrop", true, false):
		if node is CanvasItem and (node as CanvasItem).visible:
			max_a = maxf(max_a, float(node.get("intensity")))
	return max_a

func _scan_incoming_trains(delta : float) -> void:
	_ambient_spark_cd -= delta
	var view := CameraView.visible_rect(self)
	var enemys := get_tree().current_scene.get_node_or_null("Enemys") if get_tree().current_scene else null
	if enemys:
		for child in enemys.get_children():
			if not (child is Node2D):
				continue
			var id := child.get_instance_id()
			if _seen_trains.has(id):
				continue
			var n_low := child.name.to_lower()
			var is_train := n_low.contains("train") or child.get_node_or_null("Train") != null or child.get_node_or_null("TrainBossMover") != null
			if is_train:
				_seen_trains[id] = true
				var n2 := child as Node2D
				var r := _rail.nearest_rail(n2.global_position.x)
				var from_bot := n2.global_position.y > view.get_center().y
				trigger_wire_spark(r, from_bot)
				if r + 1 < _rail.rail_count() and randf() < 0.55:
					trigger_wire_spark(r + 1, from_bot)
	if _seen_trains.size() > 48:
		_seen_trains.clear()

	if not _tunnels.is_empty() and _ambient_spark_cd <= 0.0:
		_ambient_spark_cd = randf_range(1.6, 2.8)
		trigger_wire_spark(-1, randf() < 0.35)

func _wire_world_x(rail_idx : int, view : Rect2) -> float:
	var vp_x := view.get_center().x
	var wire_shift_k := 0.16 * 0.46
	var rx := vp_x
	if is_instance_valid(_rail):
		rx = _rail.rail_x(clampi(rail_idx, 0, maxi(_rail.rail_count() - 1, 0)))
	else:
		var offsets := [-147.0, -105.0, 91.0, 133.0]
		rx = vp_x + offsets[posmod(rail_idx, 4)]
	return rx + (rx - vp_x) * wire_shift_k

## トンネル天井＋入口/出口ポータル描画（レーザー穴あきシェーダーが掛かる専用子ノード）
class _TunnelRoofLayer extends Node2D:
	var owner_cinema

	func _draw() -> void:
		var c = owner_cinema
		if c == null:
			return
		var view : Rect2 = CameraView.visible_rect(self)
		if view.size.x <= 1.0:
			return
		var inv := get_global_transform().affine_inverse()
		var scroll : float = c._current_scroll()
		var s : float = c._tile_scale()
		var tile_w := 240.0 * s
		var portal_h := (float(c._tex_enter.get_height()) if c._tex_enter else 68.0) * s
		var wall_h := (float(c._tex_wall.get_height()) if c._tex_wall else 72.0) * s

		var base_x : float = c._rail.global_position.x if is_instance_valid(c._rail) else view.get_center().x
		var tiles_x : int = c._rail.tiles_x if is_instance_valid(c._rail) else 3
		var start_col := -(tiles_x / 2)
		var end_col := tiles_x / 2

		for tn in c._tunnels:
			var enter_y : float = float(tn["enter_anchor"]) + scroll
			var enter_top_y : float = enter_y - portal_h
			var inner_top_y : float = enter_top_y - float(tn["length"])
			var exit_top_y : float = inner_top_y - portal_h

			# 1a) トンネル天井タイル（レーザーが当たった箇所はシェーダーでギザギザ穴抜き!!）
			if c._tex_wall and inner_top_y < view.end.y + 40.0 and enter_top_y > view.position.y - 40.0:
				var y_cursor := inner_top_y
				while y_cursor < enter_top_y - 0.5:
					var seg_h := minf(wall_h, enter_top_y - y_cursor)
					if y_cursor + seg_h >= view.position.y - 32.0 and y_cursor <= view.end.y + 32.0:
						var src_h := (seg_h / wall_h) * float(c._tex_wall.get_height())
						var src_rect := Rect2(0.0, 0.0, float(c._tex_wall.get_width()), src_h)
						for col in range(start_col, end_col + 1):
							var tx := base_x + float(col) * tile_w - tile_w * 0.5
							if tx + tile_w < view.position.x - 32.0 or tx > view.end.x + 32.0:
								continue
							var dst_tl := inv * Vector2(tx, y_cursor)
							var dst_br := inv * Vector2(tx + tile_w, y_cursor + seg_h)
							draw_texture_rect_region(c._tex_wall, Rect2(dst_tl, dst_br - dst_tl), src_rect)
					y_cursor += seg_h

			# 1b) 入口コンクリートアーチポータル
			if c._tex_enter and enter_y >= view.position.y - 32.0 and enter_top_y <= view.end.y + 32.0:
				for col in range(start_col, end_col + 1):
					var tx := base_x + float(col) * tile_w - tile_w * 0.5
					if tx + tile_w < view.position.x - 32.0 or tx > view.end.x + 32.0:
						continue
					var dst_tl := inv * Vector2(tx, enter_top_y)
					var dst_br := inv * Vector2(tx + tile_w, enter_y)
					draw_texture_rect(c._tex_enter, Rect2(dst_tl, dst_br - dst_tl), false)

			# 1c) 出口コンクリートアーチポータル
			if c._tex_exit and inner_top_y >= view.position.y - 32.0 and exit_top_y <= view.end.y + 32.0:
				for col in range(start_col, end_col + 1):
					var tx := base_x + float(col) * tile_w - tile_w * 0.5
					if tx + tile_w < view.position.x - 32.0 or tx > view.end.x + 32.0:
						continue
					var dst_tl := inv * Vector2(tx, exit_top_y)
					var dst_br := inv * Vector2(tx + tile_w, inner_top_y)
					draw_texture_rect(c._tex_exit, Rect2(dst_tl, dst_br - dst_tl), false)

## 破壊穴のむき出し鉄筋・飛散コンクリート破片・溶断火花・煙・自機ヘッドライト・架線スパーク描画
class _TunnelOverlayFX extends Node2D:
	var owner_cinema

	func _draw() -> void:
		var c = owner_cinema
		if c == null:
			return
		var view : Rect2 = CameraView.visible_rect(self)
		if view.size.x <= 1.0:
			return
		var inv := get_global_transform().affine_inverse()
		var scroll : float = c._current_scroll()
		var s : float = c._tile_scale()
		var portal_h := (float(c._tex_enter.get_height()) if c._tex_enter else 68.0) * s

		# 1) 破壊穴の縁から内側へ突き出す折れ曲がった鉄筋（背景スクロール完全固定!）
		for tn in c._tunnels:
			var enter_y : float = float(tn["enter_anchor"]) + scroll
			var enter_top_y : float = enter_y - portal_h
			var inner_top_y : float = enter_top_y - float(tn["length"])

			for h in (tn["holes"] as Array):
				var wy : float = float(h["anchor_y"]) + scroll
				if wy < view.position.y - 80.0 or wy > view.end.y + 80.0:
					continue
				var center := inv * Vector2(float(h["x"]), wy)
				var rad : float = float(h["cur_rad"])
				var heat : float = float(h["heat"])
				for rb in (h["rebars"] as Array):
					var ang : float = float(rb["ang"])
					var d := Vector2.from_angle(ang)
					var p_outer := center + d * (rad + 2.0)
					var tip_dir := Vector2.from_angle(ang + PI + float(rb["bend"]))
					var p_tip := p_outer + tip_dir * float(rb["len"])
					var bar_col := Color(0.24, 0.23, 0.26, 0.92).lerp(Color(1.0, 0.45, 0.14, 0.96), heat * 0.55)
					draw_line(p_outer, p_tip, bar_col, 2.2, false)
					if heat > 0.28:
						draw_rect(Rect2(roundf(p_tip.x - 1.5), roundf(p_tip.y - 1.5), 3.0, 3.0), Color(1.0, 0.84, 0.36, heat))

			# 自機の前照灯円錐（トンネル暗室内）
			var player := c.get_tree().get_first_node_in_group("player") as Node2D
			if is_instance_valid(player):
				var py := player.global_position.y
				if py <= enter_y - portal_h * 0.3 and py >= inner_top_y - 30.0:
					var pl := inv * player.global_position
					var beam_top := maxf(inner_top_y, player.global_position.y - 160.0)
					var bl_top := (inv * Vector2(player.global_position.x, beam_top)).y
					var pts := PackedVector2Array([
						pl + Vector2(-7.0, -8.0),
						pl + Vector2(7.0, -8.0),
						Vector2(pl.x + 42.0, bl_top),
						Vector2(pl.x - 42.0, bl_top),
					])
					draw_colored_polygon(pts, Color(0.76, 0.90, 1.0, 0.12))
					draw_circle(pl + Vector2(0.0, -4.0), 24.0, Color(0.82, 0.92, 1.0, 0.09))

		# 2) 吹き飛ぶ粉塵・黒煙パフ
		for sm in c._smokes:
			var a : float = clampf(float(sm["life"]) / maxf(float(sm["max_life"]), 0.01), 0.0, 1.0)
			var sp := inv * (sm["pos"] as Vector2)
			var r : float = roundf(float(sm["rad"]))
			var col := Color(0.82, 0.42, 0.24, a * 0.45) if bool(sm["warm"]) else Color(0.24, 0.24, 0.28, a * 0.55)
			draw_rect(Rect2(roundf(sp.x - r), roundf(sp.y - r), r * 2.0, r * 2.0), col)

		# 3) 吹き飛ぶコンクリート角礫破片
		for rb in c._rubble:
			var a : float = clampf(float(rb["life"]) / maxf(float(rb["max_life"]), 0.01), 0.0, 1.0)
			var rp := inv * (rb["pos"] as Vector2)
			var sh_v : float = float(rb["shade"])
			draw_set_transform(rp, float(rb["rot"]), Vector2.ONE)
			draw_rect(Rect2(-float(rb["w"]) * 0.5, -float(rb["h"]) * 0.5, float(rb["w"]), float(rb["h"])), Color(sh_v, sh_v * 0.96, sh_v * 1.05, a))
			draw_rect(Rect2(-float(rb["w"]) * 0.5, -float(rb["h"]) * 0.5, float(rb["w"]), 2.0), Color(sh_v + 0.16, sh_v + 0.16, sh_v + 0.18, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 4) 出口通過時の柔らかなデイライト明転
		if c._exit_gleam > 0.002:
			var tl := inv * view.position
			var br := inv * view.end
			draw_rect(Rect2(tl, br - tl), Color(1.0, 0.96, 0.88, c._exit_gleam))

		# 5) 背景固定の頭上架線・青白ドット電撃スパーク!
		for sp in c._sparks:
			var u : float = clampf(float(sp["u"]), 0.0, 1.0)
			var wx : float = c._wire_world_x(int(sp["rail"]), view)
			if wx < view.position.x - 40.0 or wx > view.end.x + 40.0:
				continue
			var from_bot : bool = bool(sp["from_bottom"])
			var head_y : float = lerpf(view.end.y + 18.0, view.position.y - 18.0, u) if from_bot else lerpf(view.position.y - 18.0, view.end.y + 18.0, u)
			var dir_y : float = -1.0 if from_bot else 1.0
			var tail_y : float = head_y - dir_y * 135.0
			var fade : float = sin(u * PI)
			var seed_v : float = float(sp["seed"])

			var p_top := inv * Vector2(roundf(wx), view.position.y - 10.0)
			var p_bot := inv * Vector2(roundf(wx), view.end.y + 10.0)
			draw_line(p_top, p_bot, Color(0.45, 0.86, 1.0, 0.24 * fade), 2.0, false)

			var segs := 9
			var pts := PackedVector2Array()
			for i in segs + 1:
				var t := float(i) / float(segs)
				var py := lerpf(tail_y, head_y, t)
				var jit := 0.0
				if i > 0 and i < segs:
					jit = sin(seed_v + float(i) * 7.3 + u * 54.0) * (7.5 * (0.35 + 0.65 * t))
				pts.append(inv * Vector2(roundf(wx + jit), roundf(py)))
			draw_polyline(pts, Color(0.32, 0.82, 1.0, 0.72 * fade), 3.2, false)
			draw_polyline(pts, Color(0.92, 0.98, 1.0, 0.95 * fade), 1.4, false)

			var hp := inv * Vector2(roundf(wx), roundf(head_y))
			draw_rect(Rect2(hp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.45, 0.90, 1.0, 0.88 * fade))
			draw_rect(Rect2(hp - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(1.0, 1.0, 1.0, 0.98 * fade))
			draw_line(hp - Vector2(11.0, 0.0), hp + Vector2(11.0, 0.0), Color(0.75, 0.95, 1.0, 0.85 * fade), 1.5, false)

		# 6) 飛散ドット火花パーティクル（青白架線スパーク＋橙白レーザー溶断火花）
		for p in c._spark_particles:
			var a : float = clampf(float(p["life"]) / maxf(float(p["max_life"]), 0.01), 0.0, 1.0)
			var pp := inv * (p["pos"] as Vector2)
			var sz : float = float(p["size"]) * (0.5 + 0.5 * a)
			var col := Color(1.0, 0.82, 0.34, a) if bool(p.get("hot", false)) else Color(0.68, 0.94, 1.0, a)
			draw_rect(Rect2(Vector2(roundf(pp.x - sz * 0.5), roundf(pp.y - sz * 0.5)), Vector2(sz, sz)), col)
