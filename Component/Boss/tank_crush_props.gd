extends Node2D
class_name TankCrushProps
## 1面ボス「殲滅戦車 ディステス」専用の地上構造物踏み砕き＆下端砂煙登場演出。
##   - 全構造物スプライトは必ず「戦車本体(VisualRoot z=1)の下・背景地面の上」へ描画し、戦車の上に絶対重ならない!
##   - 構造物座標はすべて背景依存：
##       * 1面本編(Stage1/Stage1Mirror): Scroller/GroundLayer へローカル配置し、地面スクロール＆BackgroundSway横揺れへ100%追従!
##       * 実験場(CinemaLab): Pixel3DBackdrop の3D路面(Y=0)座標(bg_x, bg_z)へ厳密固定し、路面スクロール＆横スウェイへ100%追従!
##   - ディステスが下から突撃すると履帯の下で構造物が次々粉砕され、黒焦げの破壊跡が地面に貼り付いたまま流れ去る!

const _PATH_BARRICADE := "res://Assets/Stage1Props/prop_barricade.png"
const _PATH_CONTAINER := "res://Assets/Stage1Props/prop_container.png"
const _PATH_BUNKER := "res://Assets/Stage1Props/prop_bunker.png"
const _SND_CRUSH := "res://Assets/Sounds/Explosive/AS_1474525_爆発01-1（短）.mp3"

## WARNING が鳴ってからボスが突撃してくるまでの秒数（Stage1Mirror は 3.0〜4.0s）
@export var warning_lead_time : float = 3.0
## 反応するステージ時刻の下限（中ボスではなく、終盤のボス戦車 WARNING にだけ反応）
@export var min_stage_time : float = 80.0

var _tex_barricade : Texture2D
var _tex_container : Texture2D
var _tex_bunker : Texture2D

# { "sprite": Sprite2D, "crushed": bool, "kind": int, "use_3d_bg": bool, "bg_x": float, "bg_z": float }
var _props : Array[Dictionary] = []
var _rubble : Array[Dictionary] = []
var _rumble_left : float = 0.0
var _rumble_total : float = 3.0
var _rumble_dust_acc : float = 0.0

var _boss : Enemy = null
var _boss_phase : int = 0 # 0=待機, 1=突撃中(粉砕!), 2=ドリフト回転急停止(火花!)
var _boss_last_pos : Vector2 = Vector2.ZERO
var _tread_fx_acc : float = 0.0
var _warning_fired : bool = false
var _bg_3d : Node = null

func _ready() -> void:
	add_to_group("tank_crush_props")
	z_as_relative = false
	z_index = 14 # 飛び散る瓦礫・火花・砂煙エフェクト専用（地上構造物スプライト自体は必ず戦車z=1より下へ個別設定!）
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex_barricade = _load_tex(_PATH_BARRICADE)
	_tex_container = _load_tex(_PATH_CONTAINER)
	_tex_bunker = _load_tex(_PATH_BUNKER)
	_connect_runner.call_deferred()

static func _load_tex(res_path : String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res := load(res_path) as Texture2D
		if res:
			return res
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	return ImageTexture.create_from_image(img) if img else null

func _connect_runner() -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner and not runner.stage_signal.is_connected(_on_stage_signal):
		runner.stage_signal.connect(_on_stage_signal)

## TankRushEntry から自動連携（ボスが突撃開始・回転開始・完了したタイミングを受け取る）
static func find_or_create(tree : SceneTree) -> Node2D:
	if tree == null or tree.current_scene == null:
		return null
	var existing := tree.get_first_node_in_group("tank_crush_props") as Node2D
	if is_instance_valid(existing):
		return existing
	var script := load("res://Component/Boss/tank_crush_props.gd") as GDScript
	var node : Node2D = script.new() as Node2D
	tree.current_scene.add_child(node)
	return node

func _on_stage_signal(sig_name : String, _text : String) -> void:
	if _warning_fired or sig_name != "warning":
		return
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner and runner.stage_time < min_stage_time:
		return
	_warning_fired = true
	begin_warning_prelude(warning_lead_time)

## WARNING 直後：下端地響き・砂煙予兆を開始し、背景座標へ固定された地上構造物を画面上端外から自然スクロール入場させる!
func begin_warning_prelude(lead_sec : float = 3.0) -> void:
	_rumble_total = maxf(lead_sec, 0.5)
	_rumble_left = _rumble_total
	_spawn_ground_props(true, lead_sec)
	var cam := StageCamera.of(self)
	if cam:
		cam.shake(2.8, minf(lead_sec, 2.8))

## TankRushEntry が突撃開始した瞬間に呼ばれる
func notify_boss_charge_started(boss : Enemy) -> void:
	_boss = boss
	_boss_phase = 1
	_boss_last_pos = boss.global_position
	_rumble_left = 0.0
	# プラクティス／ボスジャンプ等で WARNING 予兆を通らなかった場合は、背景座標上の突撃進路へ配置!
	if _props.is_empty():
		_spawn_ground_props(false, 0.0)

func notify_boss_spin_started(boss : Enemy) -> void:
	_boss = boss
	_boss_phase = 2
	if is_instance_valid(boss):
		_emit_drift_sparks(boss.global_position, 22)

func notify_boss_entry_finished() -> void:
	_boss_phase = 0
	# _boss 参照は保持し、戦闘開始直後に流れ込んできた未破壊構造物も戦車の履帯下で確実に踏み潰す!

func _find_scroller_host() -> Node2D:
	var g := get_tree().get_first_node_in_group("ground_layer") as Node2D
	if is_instance_valid(g) and g.is_visible_in_tree():
		return g
	var sc := get_tree().get_first_node_in_group("background_scroller") as Node2D
	if is_instance_valid(sc) and sc.is_visible_in_tree():
		return sc
	return null

func _find_pixel3d_backdrop() -> Node:
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene == null:
		return null
	for node in scene.find_children("*", "", true, false):
		if node is CanvasItem and (node as CanvasItem).is_visible_in_tree() and node.has_method("project_3d_to_world2d"):
			return node
	return null

## 1面背景（Scroller内の地面画像）のローカルX中心を取得（ParkedBossDecoy と同じ背景依存基準!）
func _stage1_ground_center_x(host : Node2D) -> float:
	var sc := get_tree().get_first_node_in_group("background_scroller") as Node2D
	var ground := get_tree().get_first_node_in_group("ground") as Node2D
	if is_instance_valid(ground) and is_instance_valid(sc) and sc.is_ancestor_of(ground):
		return host.to_local(ground.global_position).x
	if is_instance_valid(sc):
		var loop_sp : Sprite2D = sc.get("loop_sprite") as Sprite2D
		if is_instance_valid(loop_sp):
			return host.to_local(loop_sp.global_position).x
	return host.to_local(CameraView.visible_rect(self).get_center()).x

## ディステスのカーブ突撃経路（m1_boss_enter: (90,880) → (240,170)）へ5基の地上構造物を「背景依存座標」で配置!
func _spawn_ground_props(enter_from_above : bool, lead_sec : float) -> void:
	_clear_props()
	var view := CameraView.visible_rect(self)
	var scroller_host := _find_scroller_host()
	_bg_3d = null if is_instance_valid(scroller_host) else _find_pixel3d_backdrop()

	# 互いに重ならず、巨大戦車の履帯の下に綺麗に収まる配置（背景中央基準のオフセットX + 突撃到達タイミング）
	var layout : Array[Dictionary] = [
		{"kind": 0, "off_x": -128.0, "y_ratio": 0.84, "hit_t": 0.28, "scale": 1.75, "rot": -0.08},
		{"kind": 1, "off_x": -104.0, "y_ratio": 0.66, "hit_t": 0.50, "scale": 1.75, "rot":  0.07},
		{"kind": 2, "off_x":  -74.0, "y_ratio": 0.49, "hit_t": 0.72, "scale": 1.70, "rot":  0.00},
		{"kind": 1, "off_x":  -42.0, "y_ratio": 0.34, "hit_t": 0.94, "scale": 1.75, "rot": -0.09},
		{"kind": 0, "off_x":  -10.0, "y_ratio": 0.22, "hit_t": 1.14, "scale": 1.80, "rot":  0.05},
	]

	if is_instance_valid(scroller_host):
		# --- モードA: 1面本編（BackgroundScroller + GroundLayer のローカル座標へ完全固定!） ---
		# Scroller.position.y(縦スクロール) と BackgroundSway(横揺れ) に100%追従する!
		var sc := get_tree().get_first_node_in_group("background_scroller") as Node
		var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
		var mul : float = runner.scroll_multiplier if is_instance_valid(runner) else 1.0
		var scroll_est : float = 60.0 * mul
		if is_instance_valid(sc) and sc.get("scroll_speed") != null:
			scroll_est = absf(float(sc.get("scroll_speed"))) * mul
		var bg_center_local_x := _stage1_ground_center_x(scroller_host)

		for idx in layout.size():
			var item : Dictionary = layout[idx]
			var kind : int = int(item["kind"])
			var tex : Texture2D = [_tex_barricade, _tex_container, _tex_bunker][kind]
			if tex == null:
				continue
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.hframes = 2
			sp.frame = 0
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			# GroundLayer(z=0, Scroller内Sprite2D3の直後) の子として z=0 → 地面の上・戦車(VisualRoot z=1)の下!
			sp.z_as_relative = false
			sp.z_index = 0
			sp.rotation = float(item["rot"])
			var sc_val : float = float(item["scale"])
			sp.scale = Vector2(sc_val, sc_val)
			scroller_host.add_child(sp)

			var target_world_y := view.position.y + view.size.y * float(item["y_ratio"])
			var travel_t := (lead_sec + float(item["hit_t"])) if enter_from_above else 0.0
			var spawn_world_y := target_world_y - scroll_est * travel_t
			if enter_from_above:
				# 必ず画面上端の外から背景に乗って自然入場させつつ、ボス突撃時に全5基が画面内へ収まる密ピッチで配置!
				spawn_world_y = minf(spawn_world_y, view.position.y - 36.0 - float(idx) * 52.0)
			var local_y := scroller_host.to_local(Vector2(0.0, spawn_world_y)).y
			sp.position = Vector2(bg_center_local_x + float(item["off_x"]), local_y)
			_props.append({"sprite": sp, "crushed": false, "kind": kind, "use_3d_bg": false, "bg_x": 0.0, "bg_z": 0.0})
	elif is_instance_valid(_bg_3d):
		# --- モードB: CinemaLab 等の Pixel3DBackdrop 背景（3D路面 Y=0 の (bg_x, bg_z) へ完全固定!） ---
		var origin_2d : Vector2 = _bg_3d.call("project_3d_to_world2d", Vector3(0.0, 0.0, 0.0)) as Vector2
		var dx_2d : Vector2 = (_bg_3d.call("project_3d_to_world2d", Vector3(1.0, 0.0, 0.0)) as Vector2) - origin_2d
		var dz_2d : Vector2 = (_bg_3d.call("project_3d_to_world2d", Vector3(0.0, 0.0, 1.0)) as Vector2) - origin_2d
		var px_per_mx : float = maxf(absf(dx_2d.x), 8.0)
		var px_per_mz : float = maxf(absf(dz_2d.y), 8.0)
		var spd_3d : float = float(_bg_3d.get("scroll_speed")) if _bg_3d.get("scroll_speed") != null else 6.0

		for idx in layout.size():
			var item : Dictionary = layout[idx]
			var kind : int = int(item["kind"])
			var tex : Texture2D = [_tex_barricade, _tex_container, _tex_bunker][kind]
			if tex == null:
				continue
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.hframes = 2
			sp.frame = 0
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			# 絶対 z_index = -1：Pixel3DBackdrop(-4)より手前、BOSS_TANK(VisualRoot z=1)・Player(z=1)より確実に奥!!
			sp.z_as_relative = false
			sp.z_index = -1
			sp.rotation = float(item["rot"])
			var sc_val : float = float(item["scale"])
			sp.scale = Vector2(sc_val, sc_val)
			add_child(sp)

			var target_x := view.get_center().x + float(item["off_x"])
			var target_y := view.position.y + view.size.y * float(item["y_ratio"])
			var bg_x : float = (target_x - origin_2d.x) / px_per_mx
			var travel_t := (lead_sec + float(item["hit_t"])) if enter_from_above else 0.0
			var bg_z : float = (target_y - origin_2d.y) / px_per_mz - spd_3d * travel_t
			sp.global_position = _bg_3d.call("project_3d_to_world2d", Vector3(bg_x, 0.0, bg_z)) as Vector2
			_props.append({"sprite": sp, "crushed": false, "kind": kind, "use_3d_bg": true, "bg_x": bg_x, "bg_z": bg_z})
	else:
		# フォールバック：必ず戦車(z=1)より下(z=-1)へ配置!
		for item in layout:
			var kind : int = int(item["kind"])
			var tex : Texture2D = [_tex_barricade, _tex_container, _tex_bunker][kind]
			if tex == null:
				continue
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.hframes = 2
			sp.frame = 0
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.z_as_relative = false
			sp.z_index = -1
			sp.rotation = float(item["rot"])
			var sc_val : float = float(item["scale"])
			sp.scale = Vector2(sc_val, sc_val)
			add_child(sp)
			sp.global_position = Vector2(view.get_center().x + float(item["off_x"]), view.position.y + view.size.y * float(item["y_ratio"]))
			_props.append({"sprite": sp, "crushed": false, "kind": kind, "use_3d_bg": false, "bg_x": 0.0, "bg_z": 0.0})

func _clear_props() -> void:
	for p in _props:
		var sp : Sprite2D = p["sprite"]
		if is_instance_valid(sp):
			sp.queue_free()
	_props.clear()

func _process(delta : float) -> void:
	var view := CameraView.visible_rect(self)

	# 0) Pixel3DBackdrop 背景連動モード：全構造物を3D路面スクロール＆横スウェイへ毎フレーム厳密同期!
	if is_instance_valid(_bg_3d) and not _props.is_empty():
		var spd_3d : float = float(_bg_3d.get("scroll_speed")) if _bg_3d.get("scroll_speed") != null else 0.0
		for p in _props:
			if not bool(p["use_3d_bg"]):
				continue
			var sp : Sprite2D = p["sprite"]
			if not is_instance_valid(sp):
				continue
			p["bg_z"] = float(p["bg_z"]) + spd_3d * delta
			sp.global_position = _bg_3d.call("project_3d_to_world2d", Vector3(float(p["bg_x"]), 0.0, float(p["bg_z"]))) as Vector2

	# 1) WARNING 予兆中：画面下端から砂煙・小石・排熱がモクモク立ち上る!
	if _rumble_left > 0.0:
		_rumble_left = maxf(_rumble_left - delta, 0.0)
		var u := 1.0 - (_rumble_left / maxf(_rumble_total, 0.01))
		_rumble_dust_acc += delta * lerpf(10.0, 28.0, u)
		while _rumble_dust_acc >= 1.0:
			_rumble_dust_acc -= 1.0
			var sx := lerpf(60.0, 210.0, randf())
			var sy := view.end.y + randf_range(-4.0, 8.0)
			_spawn_dust(Vector2(sx, sy), Vector2(randf_range(-28.0, 42.0), randf_range(-130.0, -48.0)), randf_range(12.0, 24.0), randf_range(0.45, 0.85))
			if u > 0.45 and randf() < 0.45:
				_rubble.append({
					"pos": Vector2(sx, sy),
					"vel": Vector2(randf_range(-60.0, 85.0), randf_range(-240.0, -110.0)),
					"rot": randf() * TAU, "rvel": randf_range(-9.0, 9.0),
					"sz": Vector2(4.0, 4.0), "col": Color(0.62, 0.60, 0.56),
					"life": 0.55, "max": 0.55, "is_dust": false,
				})

	# 2) ディステス突撃中：地上構造物を接触瞬間に粉砕＆両履帯から砂煙と火花を撒き散らす!
	if _boss_phase == 1 and is_instance_valid(_boss):
		var bpos := _boss.global_position
		var move := bpos - _boss_last_pos
		var fwd := move.normalized() if move.length_squared() > 1.0 else Vector2.UP
		var right := Vector2(-fwd.y, fwd.x)
		_boss_last_pos = bpos

		var prow := bpos + fwd * 44.0
		for p in _props:
			if bool(p["crushed"]):
				continue
			var sp : Sprite2D = p["sprite"]
			if not is_instance_valid(sp):
				continue
			if sp.global_position.distance_to(prow) <= 108.0 or sp.global_position.distance_to(bpos) <= 100.0:
				_crush_prop(p, fwd)

		_tread_fx_acc += delta * 36.0
		while _tread_fx_acc >= 1.0:
			_tread_fx_acc -= 1.0
			for side : float in [-1.0, 1.0]:
				var tread_pt := bpos - fwd * randf_range(10.0, 42.0) + right * (side * randf_range(38.0, 52.0))
				_spawn_dust(tread_pt, -fwd * randf_range(40.0, 100.0) + right * (side * randf_range(24.0, 62.0)), randf_range(10.0, 18.0), randf_range(0.32, 0.58))
				if randf() < 0.35:
					_rubble.append({
						"pos": tread_pt,
						"vel": -fwd * randf_range(80.0, 180.0) + right * (side * randf_range(60.0, 140.0)),
						"rot": 0.0, "rvel": 0.0,
						"sz": Vector2(3.5, 3.5), "col": Color(1.0, 0.78, 0.32),
						"life": 0.28, "max": 0.28, "is_dust": false,
					})
	elif _boss_phase == 2 and is_instance_valid(_boss):
		_tread_fx_acc += delta * 42.0
		while _tread_fx_acc >= 1.0:
			_tread_fx_acc -= 1.0
			var ang := randf() * TAU
			var rim := _boss.global_position + Vector2.from_angle(ang) * randf_range(44.0, 62.0)
			var tangent := Vector2(-sin(ang), cos(ang)) * randf_range(120.0, 260.0)
			if randf() < 0.62:
				_rubble.append({
					"pos": rim, "vel": tangent,
					"rot": 0.0, "rvel": 0.0,
					"sz": Vector2(4.0, 4.0),
					"col": Color(1.0, 0.86, 0.38) if randf() < 0.55 else Color(1.0, 0.42, 0.16),
					"life": 0.34, "max": 0.34, "is_dust": false,
				})
			else:
				_spawn_dust(rim, tangent * 0.45, randf_range(14.0, 24.0), randf_range(0.38, 0.68))

	# 2b) 回転中・停止直後も含め、戦車本体の履帯下へ接触した未破壊構造物は必ず即座に踏み潰す（無傷すり抜け0!）
	if is_instance_valid(_boss) and not _boss._is_dead and not _props.is_empty():
		var bpos_any := _boss.global_position
		for p in _props:
			if bool(p["crushed"]):
				continue
			var sp : Sprite2D = p["sprite"]
			if not is_instance_valid(sp):
				continue
			if sp.global_position.distance_to(bpos_any) <= 112.0:
				_crush_prop(p, Vector2.UP)

	# 3) 飛び散る瓦礫・火花・砂煙の物理更新
	if not _rubble.is_empty():
		var alive : Array[Dictionary] = []
		for r in _rubble:
			r["life"] = float(r["life"]) - delta
			if float(r["life"]) <= 0.0:
				continue
			var v : Vector2 = r["vel"]
			var drag := 2.4 if bool(r["is_dust"]) else 1.35
			v *= maxf(1.0 - drag * delta, 0.0)
			if not bool(r["is_dust"]):
				v.y += 180.0 * delta
			r["vel"] = v
			r["pos"] = (r["pos"] as Vector2) + v * delta
			r["rot"] = float(r["rot"]) + float(r["rvel"]) * delta
			alive.append(r)
		_rubble = alive

	# 画面下へ完全に流れ去った構造物を自動掃除
	if not _props.is_empty():
		var kept : Array[Dictionary] = []
		for p in _props:
			var sp : Sprite2D = p["sprite"]
			if not is_instance_valid(sp):
				continue
			if sp.global_position.y > view.end.y + 220.0 and _rumble_left <= 0.0 and _boss_phase == 0:
				sp.queue_free()
				continue
			kept.append(p)
		_props = kept

	queue_redraw()

func _crush_prop(p : Dictionary, tank_fwd : Vector2) -> void:
	p["crushed"] = true
	var sp : Sprite2D = p["sprite"]
	var pos := sp.global_position
	var kind : int = int(p["kind"])
	sp.frame = 1 # 無傷スプライト → 粉砕・黒焦げ瓦礫跡フレームへ即切替（戦車の下に敷かれたまま背景と一緒に流れ去る!）

	var cam := StageCamera.of(self)
	if cam:
		cam.shake(5.5, 0.22)
	_play_crush_sound()
	Explosion.spawn(get_tree(), Explosion.EXPLOSIVE, pos, 0.85)

	var palette : Array[Color]
	match kind:
		0: palette = [Color(0.92, 0.68, 0.16), Color(0.42, 0.46, 0.54), Color(0.24, 0.27, 0.32), Color(1.0, 0.68, 0.24)]
		1: palette = [Color(0.56, 0.35, 0.28), Color(0.84, 0.68, 0.32), Color(0.32, 0.26, 0.26), Color(1.0, 0.52, 0.20)]
		_: palette = [Color(0.54, 0.60, 0.68), Color(0.34, 0.38, 0.46), Color(0.94, 0.34, 0.22), Color(1.0, 0.78, 0.34)]

	var right := Vector2(-tank_fwd.y, tank_fwd.x)
	for k in 24:
		var side := -1.0 if (k % 2 == 0) else 1.0
		var burst_dir := (right * side * randf_range(0.65, 1.25) + tank_fwd * randf_range(-0.35, 0.85)).normalized()
		var spd := randf_range(145.0, 380.0)
		var is_spark := (k % 4 == 3)
		var sz := Vector2(5.5, 5.5) if is_spark else Vector2(randf_range(8.0, 15.0), randf_range(6.0, 11.0))
		_rubble.append({
			"pos": pos + Vector2(randf_range(-20.0, 20.0), randf_range(-14.0, 14.0)),
			"vel": burst_dir * spd + Vector2(0.0, -randf_range(24.0, 95.0)),
			"rot": randf() * TAU,
			"rvel": randf_range(-14.0, 14.0),
			"sz": sz,
			"col": palette[k % palette.size()],
			"life": randf_range(0.55, 1.05),
			"max": 1.05,
			"is_dust": false,
		})
	for d in 9:
		var ang := TAU * float(d) / 9.0 + randf() * 0.4
		_spawn_dust(pos + Vector2.from_angle(ang) * 16.0, Vector2.from_angle(ang) * randf_range(60.0, 150.0), randf_range(20.0, 32.0), randf_range(0.48, 0.88))

func _emit_drift_sparks(center : Vector2, count : int) -> void:
	for k in count:
		var ang := TAU * float(k) / float(maxi(count, 1)) + randf() * 0.25
		var p := center + Vector2.from_angle(ang) * randf_range(44.0, 62.0)
		var v := Vector2.from_angle(ang + 0.55) * randf_range(160.0, 320.0)
		_rubble.append({
			"pos": p, "vel": v, "rot": 0.0, "rvel": 0.0,
			"sz": Vector2(4.5, 4.5),
			"col": Color(1.0, 0.88, 0.42) if k % 2 == 0 else Color(1.0, 0.46, 0.16),
			"life": randf_range(0.32, 0.58), "max": 0.58, "is_dust": false,
		})

func _spawn_dust(pos : Vector2, vel : Vector2, rad : float, life : float) -> void:
	_rubble.append({
		"pos": pos, "vel": vel, "rot": 0.0, "rvel": 0.0,
		"sz": Vector2(rad, rad),
		"col": Color(0.68, 0.64, 0.58, 0.52),
		"life": life, "max": life, "is_dust": true,
	})

func _play_crush_sound() -> void:
	if not ResourceLoader.exists(_SND_CRUSH):
		return
	var stream := load(_SND_CRUSH) as AudioStream
	if stream == null:
		return
	var ap := AudioStreamPlayer.new()
	ap.stream = stream
	ap.volume_db = -7.5
	ap.pitch_scale = randf_range(0.76, 0.94)
	ap.bus = SoundManager.SFX_BUS if AudioServer.get_bus_index(SoundManager.SFX_BUS) >= 0 else &"Master"
	add_child(ap)
	ap.play()
	ap.finished.connect(ap.queue_free)

func _draw() -> void:
	var inv := get_global_transform().affine_inverse()
	if _rumble_left > 0.0:
		var view := CameraView.visible_rect(self)
		var u := 1.0 - (_rumble_left / maxf(_rumble_total, 0.01))
		var glow_a := u * 0.24 * (0.75 + 0.25 * sin(_rumble_left * 18.0))
		var tl := inv * Vector2(view.position.x, view.end.y - 54.0)
		draw_rect(Rect2(tl, Vector2(view.size.x, 58.0)), Color(0.96, 0.42, 0.16, glow_a))

	for pass_idx in 2:
		var want_dust := (pass_idx == 0)
		for r in _rubble:
			if bool(r["is_dust"]) != want_dust:
				continue
			var k := clampf(float(r["life"]) / maxf(float(r["max"]), 0.01), 0.0, 1.0)
			var p := inv * (r["pos"] as Vector2)
			var col : Color = r["col"]
			if want_dust:
				var rad : float = (r["sz"] as Vector2).x * lerpf(1.35, 0.72, k)
				var rr := maxf(roundf(rad * 0.5) * 2.0, 2.0)
				var cx := roundf(p.x * 0.5) * 2.0
				var cy := roundf(p.y * 0.5) * 2.0
				var dc := Color(col.r, col.g, col.b, col.a * k)
				draw_rect(Rect2(cx - rr * 0.85, cy - rr * 0.55, rr * 1.70, rr * 1.10), dc)
				draw_rect(Rect2(cx - rr * 0.55, cy - rr * 0.85, rr * 1.10, rr * 1.70), dc)
			else:
				var sz : Vector2 = r["sz"]
				draw_set_transform(Vector2(roundf(p.x), roundf(p.y)), float(r["rot"]), Vector2.ONE)
				draw_rect(Rect2(-sz.x * 0.5, -sz.y * 0.5, sz.x, sz.y), Color(col.r, col.g, col.b, clampf(k * 1.4, 0.0, 1.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
