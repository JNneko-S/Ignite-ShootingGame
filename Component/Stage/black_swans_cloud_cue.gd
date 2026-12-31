extends Node2D
class_name BlackSwansCloudCue
## ステージ3 中ボス「ブラックスワンズ」専用：左右の雲スクロール＆影・ぼふっ出現・非フェード雲退場演出!
##   - 横3Dカットイン(SideInterceptCue)は使わず、SkyBackground と完全に統一されたドット絵夕焼け積雲で演出!
##   [1回目（左右2機）]
##     1. 出現8秒前: 左右から段々とスクロールする夕焼けドット絵積雲(flank_clouds.gdshader)が進入
##     2. 雲が出て4秒後: 左右の雲の中にブラックスワンズの影が出現
##     3. WARNING演出が終了した瞬間: 左右のブラックスワンズが雲の中から「ぼふっ!!」とドット雲パフを散らして出現!
##     4. いずれか1体を撃破: 左右の雲がフェードアウトなしで段々と左右の画面外へスクロール退場!
##   [2回目（左右2機＋中央1機）]
##     1. 出現8秒前: 同じく左右に段々とスクロールする夕焼けドット絵積雲が進入
##     2. 雲が出て4秒後: 左右の雲の中に左右2機の影が出現
##     3. WARNING中: 中央からブラックスワンズの影が画面上外へ「ビュン!!」と超高速で飛び去る!
##     4. WARNING演出が終了した瞬間: 左右のブラックスワンズが雲から「ぼふっ!!」と出現し、
##        中央の画面外へ出ていったブラックスワンズが上からちょっとずつ下へ降りてくる!
##     5. いずれか1体を撃破: 左右の雲がフェードアウトなしで段々と左右の画面外へスクロール退場!

const _SWAN_TEX := preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/makebead-256x256.png")
const _FLANK_SHADER := preload("res://Shaders/flank_clouds.gdshader")
const _PUFF_SHADER := preload("res://Shaders/puff_cloud.gdshader")

## 出現の何秒前に左右の雲がスクロール進入を始めるか
@export var cloud_lead_sec : float = 8.0
## 雲が出始めてから何秒後にブラックスワンズの影が現れるか
@export var shadow_delay_sec : float = 4.0
## 左右の雲が画面端から入り切るまでの時間（秒）
@export var cloud_enter_time : float = 3.8
## 1体撃破後、左右の雲が画面外へ完全に出ていくまでの時間（秒・フェードアウトなし!）
@export var cloud_exit_time : float = 3.2
## 2回目・中央機のゆっくり降下時間（秒）
@export var center_descend_time : float = 2.65

enum CloudState { IDLE, ENTERING, HOLDING, EXITING }

var _runner : StageRunner
var _warning_display : WarningDisplay
var _warning_active : bool = false
var _encounters : Array[Dictionary] = []
var _active_idx : int = -1
var _cloud_state : int = CloudState.IDLE
var _cloud_slide : float = 0.0 # 0.0=完全画面外, 1.0=左右フランク展開完了（不透明度フェード一切なし!）
var _cloud_scroll : float = 0.0
var _cloud_scroll_spd : float = 1.6 # 急加速・退場時の急減速を防ぐ滑らかな現在スクロール倍率
var _exit_scroll_floor : float = 0.0 # 退場中は最低でも離脱開始時のスクロール速度を維持!

# シェーダー雲矩形（左・右 × 下層本体(-3) & 影の上の薄ヴェール(-1)）
var _cloud_base_l : ColorRect
var _cloud_base_r : ColorRect
var _cloud_veil_l : ColorRect
var _cloud_veil_r : ColorRect

# 影＆パフレイヤー（z=-2 影 / z=3 風輪 / z=4 ノイズ雲パフ）
var _shadow_layer : Node2D
var _ring_layer : Node2D
var _puff_layer : Node2D
var _white_tex : Texture2D

# 影ステート
var _side_shadows_active : bool = false
var _side_shadow_t : float = 0.0
var _side_shadow_offsets : Array[float] = [-100.0, 100.0]

# 2回目WARNING時の中央影「ビュン!!」ステート
var _center_streak_active : bool = false
var _center_streak_delay : float = -1.0
var _center_streak_t : float = 0.0
var _center_streak_dur : float = 0.84
var _center_streak_pos : Vector2 = Vector2.ZERO
var _center_streak_trail : Array[Dictionary] = []

# 「ぼふっ!!」雲分散パーティクル＆ヴェール開口
var _puffs : Array[Dictionary] = []
var _puff_rings : Array[Dictionary] = []
var _veil_clear : float = 0.0

# 出現済みブラックスワンズ追跡（WARNING終了まで雲中に待機させ、終了と同時に一斉出現させる!）
var _handled_swans : Dictionary = {}
var _pending_emerge : Array[Dictionary] = [] # { enemy, target_pos, is_center }
var _one_killed_triggered : bool = false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# 下層の本雲壁 (z=-3)：SkyBackground(-20)の手前、影(-2)・ブラックスワンズ(0)・自機(1)の奥!
	_cloud_base_l = _make_flank_rect(-1.0, -3, 0.42, 1.0, 0.0)
	_cloud_base_r = _make_flank_rect( 1.0, -3, 0.42, 1.0, 17.3)

	# 影レイヤー (z=-2)
	_shadow_layer = _SwanShadowLayer.new()
	_shadow_layer.owner_cue = self
	_shadow_layer.z_as_relative = false
	_shadow_layer.z_index = -2
	_shadow_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_shadow_layer)

	# 上層の薄ヴェール雲 (z=-1)：影(-2)の上からふんわり包んで「雲の中に潜んでいる感」を演出!
	_cloud_veil_l = _make_flank_rect(-1.0, -1, 0.44, 0.50, 31.7)
	_cloud_veil_r = _make_flank_rect( 1.0, -1, 0.44, 0.50, 48.1)

	# 「ぼふっ!!」風輪レイヤー (z=3)
	_ring_layer = _PuffRingLayer.new()
	_ring_layer.owner_cue = self
	_ring_layer.z_as_relative = false
	_ring_layer.z_index = 3
	_ring_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_ring_layer)

	# 「ぼふっ!!」ノイズ雲パフ爆散レイヤー (z=4, puff_cloud.gdshader で不定形にちぎれて霧散!)
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_white_tex = ImageTexture.create_from_image(img)
	_puff_layer = _PuffBurstLayer.new()
	_puff_layer.owner_cue = self
	_puff_layer.z_as_relative = false
	_puff_layer.z_index = 4
	_puff_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var pmat := ShaderMaterial.new()
	pmat.shader = _PUFF_SHADER
	_puff_layer.material = pmat
	add_child(_puff_layer)

	_setup_encounters.call_deferred()

func _make_flank_rect(side_sign : float, z_ord : int, reach : float, op : float, seed_off : float) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_as_relative = false
	r.z_index = z_ord
	r.visible = false
	var mat := ShaderMaterial.new()
	mat.shader = _FLANK_SHADER
	mat.set_shader_parameter("side_sign", side_sign)
	mat.set_shader_parameter("reach_width", reach)
	mat.set_shader_parameter("opacity", op)
	mat.set_shader_parameter("retract", 1.0)
	mat.set_shader_parameter("seed_offset", seed_off)
	mat.set_shader_parameter("pixel_size", 2.0)
	mat.set_shader_parameter("cloud_scale", 1.65)
	mat.set_shader_parameter("puff_density", 10.5)
	r.material = mat
	add_child(r)
	return r

func _setup_encounters() -> void:
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if _runner == null and get_parent():
		_runner = get_parent().get_node_or_null("StageRunner") as StageRunner
	if _runner == null or _runner.stage == null:
		return
	if not _runner.stage_signal.is_connected(_on_stage_signal):
		_runner.stage_signal.connect(_on_stage_signal)

	# WarningDisplay を探して finished シグナルを接続（「WARNING演出が終わると雲からぼふっ出現」を1フレーム精度で同期!）
	var scene := get_tree().current_scene
	if scene:
		for n in scene.find_children("*", "WarningDisplay", true, false):
			if n is WarningDisplay:
				_warning_display = n as WarningDisplay
				if not _warning_display.finished.is_connected(_on_warning_finished):
					_warning_display.finished.connect(_on_warning_finished)
				break

	var found : Array[Dictionary] = []
	for ev in _runner.stage.events:
		if ev is SpawnEvent and ev.boss_name == "ブラックスワンズ":
			var offs : Array[float] = []
			for i in ev.unit_count():
				offs.append(ev.unit_offset(i).x)
			found.append({
				"spawn_time": float(ev.time),
				"warn_time": float(ev.time) - 2.0,
				"offsets": offs,
				"count": ev.unit_count(),
				"started": false,
				"shadow_on": false,
				"streak_done": false,
				"spawned": false,
			})
	found.sort_custom(func(a : Dictionary, b : Dictionary) -> bool: return float(a["spawn_time"]) < float(b["spawn_time"]))
	for i in found.size():
		found[i]["is_second"] = (i >= 1) or (int(found[i]["count"]) >= 3)
	_encounters = found

	var now : float = _runner.stage_time
	for enc in _encounters:
		if now > float(enc["spawn_time"]) + 1.0:
			enc["started"] = true
			enc["shadow_on"] = true
			enc["streak_done"] = true
			enc["spawned"] = true

func _on_stage_signal(sig_name : String, _text : String) -> void:
	if sig_name != "warning":
		return
	if _active_idx < 0 or _active_idx >= _encounters.size():
		return
	_warning_active = true
	var enc : Dictionary = _encounters[_active_idx]
	if bool(enc["is_second"]) and not bool(enc["streak_done"]):
		# WARNINGの中盤（帯が落ち着き画面上下が開く瞬間 = +1.35s）に、中央から影が上外へ「ビュン!!」と飛び去る!
		enc["streak_done"] = true
		_center_streak_delay = 1.35

func _on_warning_finished() -> void:
	_warning_active = false
	_release_pending_swans()

func _start_center_shadow_streak() -> void:
	var view := CameraView.visible_rect(self)
	_center_streak_active = true
	_center_streak_t = 0.0
	# 画面内で急に現れず、画面下端の完全に外から高速で駆け上がってくる!
	_center_streak_pos = Vector2(view.get_center().x, view.end.y + 145.0)
	_center_streak_trail.clear()
	_puff_rings.append({
		"pos": Vector2(view.get_center().x, view.end.y - 24.0),
		"rad": 14.0,
		"grow": 260.0,
		"life": 0.36,
		"max": 0.36,
		"dark": true,
	})

func _process(delta : float) -> void:
	if not is_instance_valid(_runner):
		return
	var now : float = _runner.stage_time
	var target_spd : float = maxf(_runner.scroll_multiplier, 1.0)
	# 雲が左右へ離れる途中で急にスクロールが遅くならないよう、退場時は最低速度を維持しつつ滑らか追従!
	if _cloud_state == CloudState.EXITING:
		target_spd = maxf(target_spd, _exit_scroll_floor)
	_cloud_scroll_spd = move_toward(_cloud_scroll_spd, target_spd, delta * 1.45)
	_cloud_scroll += 0.22 * _cloud_scroll_spd * delta

	# WarningDisplay の実際の表示状態を追従（finished 取りこぼし対策の安全ネット）
	if _warning_active and is_instance_valid(_warning_display):
		var wroot := _warning_display.get_node_or_null("Root") as CanvasItem
		if wroot and not wroot.visible and now > float(_encounters[_active_idx]["warn_time"]) + 0.8:
			_warning_active = false
			_release_pending_swans()

	# 1) 各ブラックスワンズ遭遇タイムライン監視（8秒前雲 → 4秒後影 → WARNING時中央影ビュン → 出現）
	for idx in _encounters.size():
		var enc : Dictionary = _encounters[idx]
		var t_spawn : float = float(enc["spawn_time"])
		var t_cloud : float = t_spawn - cloud_lead_sec
		var t_shadow : float = t_cloud + shadow_delay_sec
		var t_warn : float = float(enc["warn_time"])

		if not bool(enc["started"]) and now >= t_cloud and now < t_spawn + 1.0:
			enc["started"] = true
			_active_idx = idx
			_one_killed_triggered = false
			_pending_emerge.clear()
			_veil_clear = 0.0
			_side_shadows_active = false
			_side_shadow_t = 0.0
			_center_streak_delay = -1.0
			_cloud_scroll_spd = maxf(_runner.scroll_multiplier, 1.0)
			_exit_scroll_floor = 0.0
			_cloud_state = CloudState.ENTERING
			var side_offs : Array[float] = []
			for ox in (enc["offsets"] as Array):
				if absf(float(ox)) > 25.0:
					side_offs.append(float(ox))
			_side_shadow_offsets = side_offs if not side_offs.is_empty() else [-100.0, 100.0]

		if idx == _active_idx:
			if not bool(enc["shadow_on"]) and now >= t_shadow and now < t_spawn + 0.5:
				enc["shadow_on"] = true
				_side_shadows_active = true
				_side_shadow_t = 0.0
			if bool(enc["is_second"]) and not bool(enc["streak_done"]) and now >= t_warn:
				enc["streak_done"] = true
				_center_streak_delay = 1.35

	# 2) 新規出現したブラックスワンズを全機捕捉!
	if _active_idx >= 0 and _active_idx < _encounters.size():
		_capture_spawned_swans(_encounters[_active_idx])

	# 3) 左右の雲スライド更新（フェードアウト一切なし! 純粋に左右へ段々スクロール移動!）
	match _cloud_state:
		CloudState.ENTERING:
			_cloud_slide = move_toward(_cloud_slide, 1.0, delta / maxf(cloud_enter_time, 0.2))
			if _cloud_slide >= 1.0:
				_cloud_state = CloudState.HOLDING
		CloudState.EXITING:
			_cloud_slide = move_toward(_cloud_slide, 0.0, delta / maxf(cloud_exit_time, 0.2))
			if _cloud_slide <= 0.0:
				_cloud_state = CloudState.IDLE

	if _side_shadows_active:
		_side_shadow_t += delta
	if _veil_clear > 0.0 and _veil_clear < 1.0:
		_veil_clear = minf(_veil_clear + delta * 1.8, 1.0)

	# 4) 2回目WARNING時：中央から画面上外へ「ビュン!!」と飛ぶブラックスワンズの影
	if _center_streak_delay >= 0.0:
		_center_streak_delay -= delta
		if _center_streak_delay <= 0.0:
			_center_streak_delay = -1.0
			_start_center_shadow_streak()

	if _center_streak_active:
		_center_streak_t += delta
		var u := clampf(_center_streak_t / maxf(_center_streak_dur, 0.1), 0.0, 1.0)
		var view := CameraView.visible_rect(self)
		var start_y := view.end.y + 145.0
		var end_y := view.position.y - 185.0
		var eu := pow(u, 1.18)
		_center_streak_pos = Vector2(view.get_center().x, lerpf(start_y, end_y, eu))
		_center_streak_trail.append({
			"pos": _center_streak_pos,
			"life": 0.36,
			"max": 0.36,
		})
		if u >= 1.0:
			_center_streak_active = false

	var keep_tr : Array[Dictionary] = []
	for pt in _center_streak_trail:
		pt["life"] = float(pt["life"]) - delta
		if float(pt["life"]) > 0.0:
			keep_tr.append(pt)
	_center_streak_trail = keep_tr

	# 5) 「ぼふっ!!」ドット絵雲パフ＆風輪パーティクル更新
	var keep_puffs : Array[Dictionary] = []
	for pf in _puffs:
		pf["life"] = float(pf["life"]) - delta
		if float(pf["life"]) > 0.0:
			var v : Vector2 = pf["vel"]
			v *= (1.0 - delta * 2.5)
			v.y += 62.0 * delta
			pf["vel"] = v
			pf["pos"] = (pf["pos"] as Vector2) + v * delta
			pf["rad"] = float(pf["rad"]) + float(pf["grow"]) * delta
			keep_puffs.append(pf)
	_puffs = keep_puffs

	var keep_rings : Array[Dictionary] = []
	for rg in _puff_rings:
		rg["life"] = float(rg["life"]) - delta
		if float(rg["life"]) > 0.0:
			rg["rad"] = float(rg["rad"]) + float(rg["grow"]) * delta
			keep_rings.append(rg)
	_puff_rings = keep_rings

	# 6) 左右のシェーダー雲矩形へ現在位置・スクロール・退避量を反映!
	_sync_flank_cloud_rects()
	_shadow_layer.queue_redraw()
	_ring_layer.queue_redraw()
	_puff_layer.queue_redraw()

func _sync_flank_cloud_rects() -> void:
	var vis := _cloud_slide > 0.001
	var view := CameraView.visible_rect(self)
	var padded := view.grow(24.0)
	var eased := _cloud_slide * _cloud_slide * (3.0 - 2.0 * _cloud_slide)
	var retract := 1.0 - eased # 0=展開完了, 1=完全画面外（不透明度は一切落とさない!）
	var veil_op := lerpf(0.52, 0.16, clampf(_veil_clear, 0.0, 1.0))
	var aspect := padded.size.x / maxf(padded.size.y, 1.0)

	for pair in [
		[_cloud_base_l, _cloud_scroll, 1.0],
		[_cloud_base_r, _cloud_scroll * 1.03, 1.0],
		[_cloud_veil_l, _cloud_scroll * 1.18, veil_op],
		[_cloud_veil_r, _cloud_scroll * 1.21, veil_op],
	]:
		var rect : ColorRect = pair[0]
		if not is_instance_valid(rect):
			continue
		rect.visible = vis
		if not vis:
			continue
		rect.global_position = padded.position
		rect.size = padded.size
		var mat := rect.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("rect_size", padded.size)
			mat.set_shader_parameter("aspect", aspect)
			mat.set_shader_parameter("scroll", float(pair[1]))
			mat.set_shader_parameter("retract", retract)
			mat.set_shader_parameter("opacity", float(pair[2]))

func _capture_spawned_swans(enc : Dictionary) -> void:
	var view := CameraView.visible_rect(self)
	var cx := view.get_center().x
	var target_y := view.position.y + 140.0
	for node in get_tree().get_nodes_in_group("black_swans"):
		var enemy := node as Enemy
		if enemy == null or not is_instance_valid(enemy):
			continue
		var id := enemy.get_instance_id()
		if _handled_swans.has(id):
			continue
		_handled_swans[id] = true
		enc["spawned"] = true
		if not enemy.died.is_connected(_on_swan_defeated):
			enemy.died.connect(_on_swan_defeated)
		if not enemy.retreated.is_connected(_on_swan_defeated):
			enemy.retreated.connect(_on_swan_defeated)

		# MovePattern のデフォルト上から進入 Tween を解除し、本仕様の出現挙動へ切替!
		if enemy._tween and enemy._tween.is_valid():
			enemy._tween.kill()

		var off_x : float = enemy.path_offset.x
		var target_pos := Vector2(cx + off_x, target_y)
		var is_center := bool(enc["is_second"]) and absf(off_x) <= 25.0

		var item := {"enemy": enemy, "target_pos": target_pos, "is_center": is_center}
		if _warning_active:
			# WARNING演出が終わるまでは雲の中／画面上外に潜伏させて待機!
			enemy.visible = false
			enemy.set_meta(&"hold_position", true)
			if enemy.hurtbox:
				enemy.hurtbox.set_deferred("monitorable", false)
			enemy.global_position = Vector2(cx, view.position.y - 125.0) if is_center else (target_pos + Vector2(0.0, 18.0))
			_pending_emerge.append(item)
		else:
			_execute_swan_emerge(item)

func _release_pending_swans() -> void:
	if _pending_emerge.is_empty():
		return
	var list := _pending_emerge.duplicate()
	_pending_emerge.clear()
	for item in list:
		_execute_swan_emerge(item)

func _execute_swan_emerge(item : Dictionary) -> void:
	var enemy : Enemy = item["enemy"]
	if not is_instance_valid(enemy) or enemy._is_dead:
		return
	var target_pos : Vector2 = item["target_pos"]
	var is_center : bool = bool(item["is_center"])
	var view := CameraView.visible_rect(self)

	enemy.visible = true
	enemy.set_meta(&"hold_position", true)
	if is_center:
		# 2回目中央機：WARNING時に画面上外へ飛び去った影が、上からちょっとずつ下へ降りてくる!
		enemy.global_position = Vector2(target_pos.x, view.position.y - 118.0)
		enemy.scale = Vector2.ONE
		enemy.modulate.a = 1.0
		if enemy.hurtbox:
			enemy.hurtbox.set_deferred("monitorable", true)
		var tw := enemy.create_tween()
		tw.tween_interval(0.22)
		tw.tween_property(enemy, "global_position:y", target_pos.y, center_descend_time)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(enemy):
				enemy.remove_meta(&"hold_position"))
	else:
		# 左右のブラックスワンズ：WARNING終了と同時に雲の中から「ぼふっ!!」と雲パフを散らして出現!
		_side_shadows_active = false
		if _veil_clear < 0.01:
			_veil_clear = 0.02
		enemy.global_position = target_pos + Vector2(0.0, 20.0)
		enemy.scale = Vector2(0.50, 0.50)
		enemy.modulate.a = 0.0
		if enemy.hurtbox:
			enemy.hurtbox.set_deferred("monitorable", true)
		var tw := enemy.create_tween().set_parallel(true)
		tw.tween_property(enemy, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(enemy, "global_position:y", target_pos.y, 0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(enemy, "scale", Vector2.ONE, 0.46).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func() -> void:
			if is_instance_valid(enemy):
				enemy.remove_meta(&"hold_position"))
		_spawn_puff_burst(target_pos)

func _on_swan_defeated(_enemy : Enemy) -> void:
	if _one_killed_triggered:
		return
	_one_killed_triggered = true
	# 退場開始時点のスクロール速度を下限として記憶 → 左右の雲が画面外へ離れる間に絶対に減速しない!
	_exit_scroll_floor = maxf(_cloud_scroll_spd, _runner.scroll_multiplier if is_instance_valid(_runner) else 1.8)
	# ブラックスワンズの1体を倒した瞬間に左右の雲がだんだん画面外へ移動開始（フェードアウト一切なし!）
	if _cloud_state == CloudState.ENTERING or _cloud_state == CloudState.HOLDING:
		_cloud_state = CloudState.EXITING

## 雲の中から「ぼふっ!!」と飛び出した瞬間のドット絵夕焼け雲パフ爆散エフェクト
func _spawn_puff_burst(center : Vector2) -> void:
	var cam := StageCamera.of(self)
	if cam:
		cam.shake(4.0, 0.24)
	_puff_rings.append({
		"pos": center,
		"rad": 14.0,
		"grow": 210.0,
		"life": 0.44,
		"max": 0.44,
		"dark": false,
	})
	for i in 28:
		var ang := (TAU * float(i) / 28.0) + randf_range(-0.14, 0.14)
		var ring_outer := (i < 18)
		var spd := randf_range(120.0, 255.0) if ring_outer else randf_range(42.0, 110.0)
		_puffs.append({
			"pos": center + Vector2.from_angle(ang) * randf_range(10.0, 28.0),
			"vel": Vector2.from_angle(ang) * spd,
			"rad": randf_range(26.0, 44.0) if ring_outer else randf_range(34.0, 52.0),
			"grow": randf_range(18.0, 34.0),
			"life": randf_range(0.52, 0.88),
			"max": 0.88,
			"seed": randf(),
			"tone": randf(),
		})

## ドット絵調の2pxグリッド多段矩形パフ（「ぼふっ!!」雲分散用、SkyBackground と完全統一5色パレット!）
static func draw_pixel_puff_block(canvas : CanvasItem, center : Vector2, rad : float, tone : int, alpha : float) -> void:
	var cx := roundf(center.x * 0.5) * 2.0
	var cy := roundf(center.y * 0.5) * 2.0
	var r := maxf(roundf(rad * 0.5) * 2.0, 4.0)
	var c_deep := Color(0.48, 0.29, 0.36, alpha)
	var c_shad := Color(0.69, 0.50, 0.53, alpha)
	var c_mid := Color(0.85, 0.55, 0.50, alpha)
	var c_lit := Color(0.96, 0.66, 0.52, alpha)
	var c_hi := Color(0.99, 0.76, 0.60, alpha)

	# 深い左下陰ベース（十字型ドット絵パフ）
	canvas.draw_rect(Rect2(cx - r * 0.88, cy - r * 0.48 + 4.0, r * 1.76, r * 1.04), c_deep)
	canvas.draw_rect(Rect2(cx - r * 0.52 - 2.0, cy - r * 0.80 + 4.0, r * 1.04, r * 1.64), c_shad)
	# メインボディ
	var body := c_lit if tone == 1 else (c_mid if tone == 0 else c_shad)
	canvas.draw_rect(Rect2(cx - r * 0.80, cy - r * 0.48, r * 1.60, r * 0.96), body)
	canvas.draw_rect(Rect2(cx - r * 0.50, cy - r * 0.78, r * 1.00, r * 1.56), body)
	# 右上ハイライトこぶ
	canvas.draw_rect(Rect2(cx - r * 0.16, cy - r * 0.66, r * 0.76, r * 0.56), c_hi if tone != 2 else c_lit)

## レイヤー2 (z=-2): 左右雲の中のブラックスワンズ影 ＋ 2回目WARNING時の中央影「ビュン!!」
class _SwanShadowLayer extends Node2D:
	var owner_cue

	func _draw() -> void:
		var q = owner_cue
		if q == null:
			return
		var view : Rect2 = CameraView.visible_rect(self)
		var inv := get_global_transform().affine_inverse()
		var tex : Texture2D = q._SWAN_TEX
		var tex_sz := tex.get_size() * 0.58

		# 1) 左右の雲の中に潜むブラックスワンズの影（急に現れず、画面下端の外からスーッと上がってくる!）
		if q._side_shadows_active:
			var fly_u := clampf(q._side_shadow_t / 2.05, 0.0, 1.0)
			var ease_up := 1.0 - pow(1.0 - fly_u, 2.8)
			var cx := view.get_center().x
			var start_y := view.end.y + 130.0
			var target_y := view.position.y + 140.0
			var cur_y := lerpf(start_y, target_y, ease_up)
			for i in q._side_shadow_offsets.size():
				var ox : float = float(q._side_shadow_offsets[i])
				var hover_x := sin(q._side_shadow_t * 2.4 + float(i) * 2.1) * (4.0 * ease_up)
				var hover_y := cos(q._side_shadow_t * 2.9 + float(i)) * (3.5 * ease_up)
				var pos := inv * Vector2(roundf(cx + ox + hover_x), roundf(cur_y + hover_y))
				var col := Color(0.11, 0.08, 0.16, 0.80)
				draw_texture_rect(tex, Rect2(pos - tex_sz * 0.5, tex_sz), false, col)

		# 2) 2回目WARNING時：中央から画面上外へ「ビュン!!」と飛ぶ影＋高速コントレイル!
		for i in range(1, q._center_streak_trail.size()):
			var p0 := inv * (q._center_streak_trail[i - 1]["pos"] as Vector2)
			var p1 := inv * (q._center_streak_trail[i]["pos"] as Vector2)
			var la : float = clampf(float(q._center_streak_trail[i]["life"]) / float(q._center_streak_trail[i]["max"]), 0.0, 1.0)
			for side : float in [-32.0, 32.0]:
				draw_line(p0 + Vector2(side, 22.0), p1 + Vector2(side, 22.0), Color(0.18, 0.12, 0.24, la * 0.72), 5.5, false)
				draw_line(p0 + Vector2(side, 22.0), p1 + Vector2(side, 22.0), Color(1.0, 0.90, 0.84, la * 0.94), 2.2, false)

		if q._center_streak_active:
			var sp := inv * (q._center_streak_pos as Vector2)
			# makebead-256x256.png は機首が上(-Y)・エンジンが下(+Y)なので rotation=0.0 で上向き猛加速!
			draw_set_transform(sp, 0.0, Vector2(0.62, 0.76))
			draw_texture_rect(tex, Rect2(-tex.get_size() * 0.5, tex.get_size()), false, Color(0.08, 0.05, 0.13, 0.94))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## レイヤー3 (z=3): 「ぼふっ!!」衝撃風輪
class _PuffRingLayer extends Node2D:
	var owner_cue

	func _draw() -> void:
		var q = owner_cue
		if q == null:
			return
		var inv := get_global_transform().affine_inverse()
		for rg in q._puff_rings:
			var a : float = clampf(float(rg["life"]) / maxf(float(rg["max"]), 0.01), 0.0, 1.0)
			var c := inv * (rg["pos"] as Vector2)
			var r : float = float(rg["rad"])
			var col := Color(0.28, 0.20, 0.34, a * 0.70) if bool(rg["dark"]) else Color(0.99, 0.82, 0.68, a * 0.82)
			draw_arc(c, r, 0.0, TAU, 32, col, 4.0 * a + 1.4, false)

## レイヤー4 (z=4): 「ぼふっ!!」ノイズ雲パフ（puff_cloud.gdshader で不定形にちぎれて霧散!）
class _PuffBurstLayer extends Node2D:
	var owner_cue

	func _draw() -> void:
		var q = owner_cue
		if q == null or q._white_tex == null:
			return
		var inv := get_global_transform().affine_inverse()
		for pf in q._puffs:
			var a : float = clampf(float(pf["life"]) / maxf(float(pf["max"]), 0.01), 0.0, 1.0)
			var pp := inv * (pf["pos"] as Vector2)
			var r : float = float(pf["rad"])
			var data_col := Color(float(pf["seed"]), float(pf["tone"]), a, 1.0)
			draw_texture_rect(q._white_tex, Rect2(pp - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, data_col)
