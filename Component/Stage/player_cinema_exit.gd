extends Node2D
class_name PlayerCinemaExit
## 3Dカメラワーク切替時の「自機スタイリッシュ離脱 → 演出中オフスクリーン待機 → 終了時アフターバーナー再突入」制御!
##   - 開始(depart): 操作ロック＆無敵保護し、ウィングバンク反転＋アフターバーナー点火＋翼端ベイパーを引きながら
##                   画面下外へ高G旋回でカッコよく離脱!（HitboxMarker・子機オプションも一緒に退避し残像ゴミ0!）
##   - 待機中:       画面外で完全非表示待機 → 3Dカメラ演出（列車接近・GREAT THING急浮上など）を純粋なシネマ構図で見せる!
##   - 復帰(return): 3Dカメラがトップダウンへ戻る瞬間に、画面下から爆速アフターバーナー＆ロール水平戻しで
##                   鮮やかに戦線へ再突入し、そのまま操作復帰＆安全無敵へ繋ぐ!

signal departed
signal returned

enum Phase { IDLE, DEPARTING, OFFSCREEN, RETURNING, DONE }

@export var depart_duration : float = 0.42
@export var return_duration : float = 0.52

var _player : Player = null
var _state : int = Phase.IDLE
var _t : float = 0.0
var _dir : float = 1.0 # +1=右バンク離脱 / -1=左バンク離脱
var _start_pos : Vector2 = Vector2.ZERO
var _home_pos : Vector2 = Vector2.ZERO
var _exit_pos : Vector2 = Vector2.ZERO
var _ctrl_pos : Vector2 = Vector2.ZERO
var _base_scale : Vector2 = Vector2.ONE
var _was_physics : bool = true
var _guarded : bool = false
var _last_pos : Vector2 = Vector2.ZERO
var _flight_ang : float = -PI * 0.5
var _burn_power : float = 0.0
var _burst_t : float = -1.0
var _burst_pos : Vector2 = Vector2.ZERO
var _burst_is_return : bool = false

# 翼端ベイパー軌跡＆アフターバーナー火花パーティクル
var _trail_l : Array[Dictionary] = []
var _trail_r : Array[Dictionary] = []
var _sparks : Array[Dictionary] = []

## 復帰が完了しているか（親演出が return_to_battle の途中で queue_free しないための確認用）
func is_done() -> bool:
	return _state == Phase.DONE or _state == Phase.IDLE

## シーンの自機を探して即座に離脱開始するヘルパー
static func attach_and_depart(parent : Node, bank_dir : float = 0.0) -> Node:
	if parent == null or not parent.is_inside_tree():
		return null
	var player : Player = null
	for n in parent.get_tree().get_nodes_in_group("player"):
		if n is Player:
			player = n as Player
			break
	if not is_instance_valid(player):
		return null
	var script : GDScript = load("res://Component/Stage/player_cinema_exit.gd") as GDScript
	var node : Node = script.new()
	parent.add_child(node)
	node.call("depart", player, bank_dir)
	return node

func _ready() -> void:
	z_as_relative = false
	z_index = 0 # 3D背景(-4/-1)より手前、Player(1, Sprite2D=2)のすぐ背後に噴射炎・翼端ベイパーを鮮明描画!
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _exit_tree() -> void:
	# どのような経路で途中解放されても自機が画面外・操作不能のまま取り残されない安全保証!
	if _state != Phase.IDLE and _state != Phase.DONE:
		_force_restore_player()

func depart(player : Player, bank_dir : float = 0.0) -> void:
	if not is_instance_valid(player):
		_state = Phase.DONE
		return
	_player = player
	_base_scale = _player.scale
	_was_physics = _player.is_physics_processing()
	_player.set_physics_process(false)
	_player.set_meta("camera_frozen", true)
	_player.velocity = Vector2.ZERO
	if _player.has_method("_cancel_ignite_hold"):
		_player.call("_cancel_ignite_hold")
	if _player.has_method("begin_guard"):
		_player.begin_guard()
		_guarded = true
	var marker = _player.get("_marker")
	if is_instance_valid(marker):
		marker.set("alpha", 0.0)

	var view := CameraView.visible_rect(self)
	_start_pos = _player.global_position
	# 復帰先の定位置（画面内の安全な戦闘エリア下側へ補正）
	var margin := 36.0
	_home_pos = Vector2(
		clampf(_start_pos.x, view.position.x + margin, view.end.x - margin),
		clampf(_start_pos.y, view.position.y + view.size.y * 0.62, view.end.y - 46.0)
	)
	# バンク方向：指定なければ画面中央から遠い外側へ綺麗に振り切る!
	if absf(bank_dir) > 0.1:
		_dir = signf(bank_dir)
	else:
		_dir = 1.0 if _start_pos.x >= view.get_center().x else -1.0

	# 高G戦闘機ブレイク（ウィングオーバー旋回）：一瞬上＋外側へキレよく跳ねてロール反転し、画面下外へ一気に振り抜ける!
	_ctrl_pos = _start_pos + Vector2(_dir * 96.0, -56.0)
	_exit_pos = Vector2(clampf(_start_pos.x + _dir * 135.0, view.position.x - 44.0, view.end.x + 44.0), view.end.y + 128.0)

	_last_pos = _start_pos
	_flight_ang = -PI * 0.5
	_t = 0.0
	_state = Phase.DEPARTING
	_burst_t = 0.0
	_burst_pos = _start_pos
	_burst_is_return = false
	_trail_l.clear()
	_trail_r.clear()
	_sparks.clear()
	queue_redraw()

func return_to_battle() -> void:
	if not is_instance_valid(_player):
		_state = Phase.DONE
		return
	if _state == Phase.RETURNING or _state == Phase.DONE:
		return
	var view := CameraView.visible_rect(self)
	var entry_x := clampf(_home_pos.x + _dir * 42.0, view.position.x + 44.0, view.end.x - 44.0)
	_exit_pos = Vector2(entry_x, view.end.y + 116.0)
	_ctrl_pos = Vector2(lerpf(entry_x, _home_pos.x, 0.35) - _dir * 18.0, lerpf(view.end.y, _home_pos.y, 0.55))
	_player.global_position = _exit_pos
	_sync_motion_tilt(_exit_pos)
	_player.rotation = -_dir * deg_to_rad(22.0)
	_player.scale = Vector2(_base_scale.x * 0.58, _base_scale.y * 1.18)
	_player.visible = true
	_set_options_visible(true)
	_last_pos = _exit_pos
	_flight_ang = -PI * 0.5
	_t = 0.0
	_state = Phase.RETURNING
	_burst_t = 0.0
	_burst_pos = Vector2(entry_x, view.end.y - 8.0)
	_burst_is_return = true
	_trail_l.clear()
	_trail_r.clear()
	queue_redraw()

func _sync_motion_tilt(pos : Vector2) -> void:
	if not is_instance_valid(_player):
		return
	var mt := _player.get_node_or_null("MotionTilt")
	if mt:
		mt.set("_last_pos", pos)
		mt.set("_velocity", Vector2.ZERO)
		mt.set("_roll", 0.0)

func _set_options_visible(vis : bool) -> void:
	if not is_instance_valid(_player):
		return
	for opt in _player.options:
		if is_instance_valid(opt):
			opt.visible = vis
			if vis:
				opt.global_position = _player.global_position

func _force_restore_player() -> void:
	if is_instance_valid(_player):
		_player.global_position = _home_pos
		_sync_motion_tilt(_home_pos)
		_player.rotation = 0.0
		_player.scale = _base_scale
		_player.visible = true
		_set_options_visible(true)
		if _player.has_meta("camera_frozen"):
			_player.remove_meta("camera_frozen")
		_player.set_physics_process(_was_physics)
		if _guarded and _player.has_method("end_guard"):
			_player.end_guard()
			_guarded = false
	_state = Phase.DONE

static func _ease_in(u : float) -> float:
	return u * u * u

static func _ease_out(u : float) -> float:
	var k := 1.0 - u
	return 1.0 - k * k * k

static func _ease_out_back(u : float) -> float:
	var c1 := 1.55
	var c3 := c1 + 1.0
	var x := u - 1.0
	return 1.0 + c3 * x * x * x + c1 * x * x

func _process(delta : float) -> void:
	_burn_power = 0.0
	if _state == Phase.DEPARTING:
		if not is_instance_valid(_player):
			_state = Phase.OFFSCREEN
			return
		_t += delta
		var u := clampf(_t / maxf(depart_duration, 0.1), 0.0, 1.0)
		# 序盤はキビキビ溜め、中盤からアフターバーナー全開で画面外へ加速!
		var cu := pow(u, 1.45)
		var iu := 1.0 - cu
		var pos := (iu * iu) * _start_pos + (2.0 * iu * cu) * _ctrl_pos + (cu * cu) * _exit_pos
		var vel := pos - _last_pos
		_last_pos = pos
		if vel.length_squared() > 0.25:
			_flight_ang = vel.angle()
		_player.global_position = pos
		# 鋭いウィングバンク反転＋進行方向への機首追従!
		var bank_squeeze := lerpf(1.0, 0.56, sin(minf(u * 1.25, 1.0) * PI))
		var stretch_y := lerpf(1.0, 1.16, cu)
		_player.scale = Vector2(_base_scale.x * bank_squeeze, _base_scale.y * stretch_y)
		_player.rotation = lerp_angle(_player.rotation, _flight_ang + PI * 0.5, clampf(delta * 18.0, 0.0, 1.0))
		_burn_power = 0.65 + 0.55 * sin(u * PI)
		_append_trails(pos, _flight_ang, 14.0 * bank_squeeze)
		_emit_burner_sparks(pos, _flight_ang, 2)
		var marker = _player.get("_marker")
		if is_instance_valid(marker):
			marker.set("alpha", 0.0)

		if u >= 1.0:
			_player.visible = false
			_player.rotation = 0.0
			_player.scale = _base_scale
			_set_options_visible(false)
			_state = Phase.OFFSCREEN
			departed.emit()
	elif _state == Phase.RETURNING:
		if not is_instance_valid(_player):
			_state = Phase.DONE
			return
		_t += delta
		var u := clampf(_t / maxf(return_duration, 0.1), 0.0, 1.0)
		var eu := _ease_out_back(u)
		var cu := clampf(_ease_out(u), 0.0, 1.0)
		var iu := 1.0 - cu
		# 横からキレよく切れ込むS字カーブ＋縦のTRANS_BACKオーバーシュートで戦闘機らしくピタッと着地!
		var curve_pos := (iu * iu) * _exit_pos + (2.0 * iu * cu) * _ctrl_pos + (cu * cu) * _home_pos
		var overshoot_y := (_exit_pos.y - _home_pos.y) * (1.0 - eu) - (_exit_pos.y - _home_pos.y) * (1.0 - cu)
		var pos := Vector2(curve_pos.x, curve_pos.y + overshoot_y)
		var vel := pos - _last_pos
		_last_pos = pos
		_flight_ang = vel.angle() if vel.length_squared() > 0.25 else -PI * 0.5
		_player.global_position = pos
		# 画面下から猛加速で飛び出し、ロール水平戻しでピタッと着地!
		var roll_k := 1.0 - _ease_out(clampf(u / 0.80, 0.0, 1.0))
		_player.rotation = -_dir * deg_to_rad(22.0) * roll_k
		var sx := lerpf(0.56, 1.0, _ease_out(clampf(u / 0.76, 0.0, 1.0)))
		var sy := lerpf(1.20, 1.0, _ease_out(u))
		_player.scale = Vector2(_base_scale.x * sx, _base_scale.y * sy)
		_burn_power = (1.0 - u) * 1.35
		if u < 0.88:
			_append_trails(pos, _flight_ang, 14.0 * sx)
			_emit_burner_sparks(pos, _flight_ang, 2)
		var marker = _player.get("_marker")
		if is_instance_valid(marker):
			marker.set("alpha", 0.0)

		if u >= 1.0:
			_force_restore_player()
			returned.emit()

	if _burst_t >= 0.0:
		_burst_t += delta / 0.26
		if _burst_t >= 1.0:
			_burst_t = -1.0

	# 翼端ベイパー＆火花の減衰更新
	_age_trails(delta)
	if not _trail_l.is_empty() or not _trail_r.is_empty() or not _sparks.is_empty() or _burn_power > 0.01 or _burst_t >= 0.0:
		queue_redraw()
	elif _state == Phase.OFFSCREEN or _state == Phase.DONE:
		queue_redraw()

func _append_trails(center : Vector2, ang : float, half_span : float) -> void:
	var fwd := Vector2.from_angle(ang)
	var right := Vector2(-fwd.y, fwd.x)
	var rear := center - fwd * 8.0
	_trail_l.append({"p": rear - right * half_span, "life": 0.28, "max": 0.28})
	_trail_r.append({"p": rear + right * half_span, "life": 0.28, "max": 0.28})

func _emit_burner_sparks(center : Vector2, ang : float, count : int) -> void:
	var back := -Vector2.from_angle(ang)
	var right := Vector2(-back.y, back.x)
	for _i in count:
		if _sparks.size() >= 48:
			break
		_sparks.append({
			"p": center + back * 14.0 + right * randf_range(-5.0, 5.0),
			"v": back * randf_range(120.0, 240.0) + right * randf_range(-34.0, 34.0),
			"life": randf_range(0.14, 0.28),
			"max": 0.28,
			"sz": randf_range(2.5, 4.5),
			"hot": randf() < 0.55,
		})

func _age_trails(delta : float) -> void:
	for arr in [_trail_l, _trail_r]:
		for pt in arr:
			pt["life"] = float(pt["life"]) - delta
	_trail_l = _trail_l.filter(func(pt : Dictionary) -> bool: return float(pt["life"]) > 0.0)
	_trail_r = _trail_r.filter(func(pt : Dictionary) -> bool: return float(pt["life"]) > 0.0)
	var alive : Array[Dictionary] = []
	for sp in _sparks:
		sp["life"] = float(sp["life"]) - delta
		if float(sp["life"]) <= 0.0:
			continue
		sp["p"] = (sp["p"] as Vector2) + (sp["v"] as Vector2) * delta
		alive.append(sp)
	_sparks = alive

func _draw() -> void:
	var inv := get_global_transform().affine_inverse()

	# 0) 離脱キックオフ／再突入時のマッハGベイパー衝撃輪!
	if _burst_t >= 0.0 and _burst_t < 1.0:
		var bu := _ease_out(_burst_t)
		var ba := (1.0 - _burst_t)
		var bp := inv * _burst_pos
		var rad := lerpf(10.0, 56.0, bu)
		var col_outer := Color(1.0, 0.72, 0.36, ba * 0.72) if _burst_is_return else Color(0.76, 0.94, 1.0, ba * 0.78)
		var col_inner := Color(1.0, 0.98, 0.88, ba * 0.95)
		draw_arc(bp, rad, 0.0, TAU, 28, col_outer, 3.2, false)
		draw_arc(bp, rad * 0.68, 0.0, TAU, 24, col_inner, 1.6, false)

	# 1) 左右の翼端ホワイトベイパー軌跡（戦闘機的高G機動のカッコよさ!）
	for arr in [_trail_l, _trail_r]:
		for i in range(1, arr.size()):
			var a0 : float = clampf(float(arr[i - 1]["life"]) / float(arr[i - 1]["max"]), 0.0, 1.0)
			var a1 : float = clampf(float(arr[i]["life"]) / float(arr[i]["max"]), 0.0, 1.0)
			var p0 := inv * (arr[i - 1]["p"] as Vector2)
			var p1 := inv * (arr[i]["p"] as Vector2)
			draw_line(p0, p1, Color(0.84, 0.96, 1.0, minf(a0, a1) * 0.84), 3.0, false)
			draw_line(p0, p1, Color(1.0, 1.0, 1.0, minf(a0, a1) * 0.96), 1.4, false)

	# 2) アフターバーナー噴射炎（離脱・再突入中）
	if _burn_power > 0.04 and is_instance_valid(_player) and _player.visible:
		var p_loc := inv * _player.global_position
		var back := -Vector2.from_angle(_flight_ang)
		var right := Vector2(-back.y, back.x)
		var pulse := 0.85 + 0.15 * sin(_t * 68.0)
		var flen := (30.0 + 22.0 * _burn_power) * pulse
		for side : float in [-4.5, 4.5]:
			var base := p_loc + back * 12.0 + right * side
			var tip := base + back * flen
			var poly_outer := PackedVector2Array([
				base - right * 4.5,
				base + right * 4.5,
				tip,
			])
			var poly_inner := PackedVector2Array([
				base - right * 2.2,
				base + right * 2.2,
				base + back * (flen * 0.60),
			])
			draw_colored_polygon(poly_outer, Color(1.0, 0.36, 0.12, clampf(_burn_power, 0.0, 1.0) * 0.92))
			draw_colored_polygon(poly_inner, Color(1.0, 0.96, 0.78, clampf(_burn_power, 0.0, 1.0) * 0.98))

	# 3) 噴射火花パーティクル
	for sp in _sparks:
		var a : float = clampf(float(sp["life"]) / maxf(float(sp["max"]), 0.01), 0.0, 1.0)
		var pp := inv * (sp["p"] as Vector2)
		var sz : float = float(sp["sz"])
		var col := Color(1.0, 0.88, 0.42, a) if bool(sp["hot"]) else Color(1.0, 0.38, 0.14, a * 0.88)
		draw_rect(Rect2(roundf(pp.x - sz * 0.5), roundf(pp.y - sz * 0.5), sz, sz), col)
