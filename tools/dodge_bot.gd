extends Node
## 開発用: 弾を避けるボットがステージを遊んで、被弾の数・弾の多さを測る(難易度の調整用。頭なしで動く)
##   godot --headless --path . res://tools/dodge_bot.tscn -- --keep-window ステージ 難易度(0-3) 始める秒 遊ぶ秒 ランク 倍速 機体 ラベル [seed]
## ボットは、イグナイトを使わず、先の 0.4 秒を予測して、いちばん安全な動きを選ぶ(弾の速さは、前の位置との差から求める)。
## 被弾したら、イグナイトを満タンに戻して、続ける。10 秒ごとに、被弾・弾の数・近さを出す。
var keeper := false
var HORIZON_STEPS : int = 9
## 判断の間隔(フレーム)・見える範囲(px)・動きの粗さ(人間らしくするための制限)
var _react : int = 1
var _see : float = 150.0
var _frame : int = 0
var _cur_dir : Vector2 = Vector2.ZERO
var _cur_focus : bool = false
const STEP_DT : float = 0.04
const PLAYER_R : float = 3.0
## 結果
var _hits_total : int = 0
var _window_hits : int = 0
var _bullet_sum : float = 0.0
var _bullet_n : int = 0
var _near_sum : float = 0.0
var _t : float = 0.0
var _dur : float = 60.0
var _label : String = ""
var _last_print : float = 0.0
var _prev : Dictionary = {} # 弾の id → 前の位置
var _rng := RandomNumberGenerator.new()
var _noise : float = 0.0
var _hit_times : Array[float] = []
var _stage_start_time : float = 0.0
var _last_hit_count : int = 0
var _recent : Array = [] # [時刻, 敵, 弾幕のファイル名]
var _scan_wait : float = 0.0
var _boss_seen : float = -1.0
## 「壁」: どの動きを選んでも、先の数フレームで弾に当たってしまう(逃げ道がない)瞬間の数と、そのとき撃っていた弾幕
var _trapped : bool = false
var _vel : Dictionary = {} # 弾の id → 速さ
var _traps_total : int = 0
var _window_traps : int = 0
var _trap_pats : Dictionary = {}

func _ready() -> void:
	if keeper:
		return
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = int(a[1])
	RunConfig.ship = load("res://Resources/Ships/%s.tres" % (a[6] if a.size() > 6 else "phoenix"))
	DebugTools.pending_start_time = float(a[2])
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_dur", float(a[3]))
	w.set("_label", str(a[7]) if a.size() > 7 else "bot")
	w.set("_start_rank", int(a[4]))
	w.set("_scale", float(a[5]))
	w.set("_seed", int(a[8]) if a.size() > 8 else 1)
	w.set("_react", int(a[9]) if a.size() > 9 else 1)
	w.set("HORIZON_STEPS", int(a[10]) if a.size() > 10 else 9)
	w.set("_see", float(a[11]) if a.size() > 11 else 150.0)
	w.set("_norefill", a.size() > 12 and str(a[12]) == "norefill")
	w.set("_boss_hp", float(a[13]) if a.size() > 13 else -1.0)
	w.set("_laser_from", float(a[14]) if a.size() > 14 else -1.0)
	w.set("_shot_prefix", str(a[15]) if a.size() > 15 else "")
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred(str(a[0]))

var _start_rank : int = 0
var _scale : float = 4.0
var _norefill : bool = false
var _deaths : int = 0
var _boss_hp : float = -1.0
var _laser_from : float = -1.0
var _shot_prefix : String = ""
var _next_shot : float = 0.0
var _next_ignite : float = 0.0
var _boss_hp_done : bool = false
var _seed : int = 1
var _inited := false

func _physics_process(delta : float) -> void:
	if not keeper:
		return
	var gm := get_tree().current_scene as GameManager
	if gm == null or not is_instance_valid(gm.player):
		return
	var p := gm.player
	if not _inited:
		_inited = true
		Engine.time_scale = _scale
		_rng.seed = _seed
		if HazardRank.active:
			HazardRank.rank = _start_rank
			HazardRank.floor_rank = _start_rank
		_last_hit_count = gm.hit_count
	_t += delta
	if gm.hit_count != _last_hit_count:
		_hits_total += gm.hit_count - _last_hit_count
		_window_hits += gm.hit_count - _last_hit_count
		_last_hit_count = gm.hit_count
		_hit_times.append(_t)
		_log_hit(p)
		if not _norefill:
			gm.refill_ignite(5) # 死なないように、満タンに戻す
	_deaths = gm.death_count
	if _laser_from >= 0.0 and _t >= _laser_from and _t >= _next_ignite and not p.is_igniting:
		_next_ignite = _t + 3.0
		gm.refill_ignite(5)
		gm._on_ignite_requested(true)
	if true:
		if _shot_prefix != "" and _t >= _next_shot:
			_next_shot = _t + 1.0
			var img := get_viewport().get_texture().get_image()
			if img:
				img.save_png("%s_%05.1f.png" % [_shot_prefix, _t])
	if _boss_hp > 0.0 and not _boss_hp_done:
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Enemy and e.boss_reach_time >= 0.0 and not e._is_dead:
				_boss_hp_done = true
				e.hp_component.hp = int(e.hp_component.max_hp * _boss_hp)
				e.hp_component.hp_changed.emit()
	if p.lives < 3:
		p.lives = 3
	_scan_wait -= delta
	if _scan_wait <= 0.0:
		_scan_wait = 0.25
		_connect_shooters()
	_drive(p)
	_sample(p)
	if _frame % 6 == 0:
		_scan_walls(p)
	var boss := false
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and e.boss_reach_time >= 0.0 and not e._is_dead:
			boss = true
	if _t - _last_print >= 10.0:
		_report(false, boss)
	if _t >= _dur or get_tree().current_scene != gm:
		_report(true, boss)
		get_tree().quit()

func _connect_shooters() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if not e is Enemy:
			continue
		for s in e.find_children("*", "EnemyShooter", true, false):
			if s.has_meta(&"bot_conn"):
				continue
			s.set_meta(&"bot_conn", true)
			var nm : String = e.scene_file_path.get_file().get_basename() + "/" + String(s.name)
			(s as EnemyShooter).pattern_started.connect(func(pt : ShotPattern) -> void:
				_recent.append([_t, nm, pt.resource_path.get_file().get_basename() if pt else "?"]))

func _log_hit(p : Player) -> void:
	var names : Dictionary = {}
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and not e._is_dead:
			var nm : String = e.scene_file_path.get_file().get_basename()
			names[nm + ("*" if (e.is_midboss or e.boss_reach_time >= 0.0) else "")] = int(names.get(nm + ("*" if (e.is_midboss or e.boss_reach_time >= 0.0) else ""), 0)) + 1
	var near := 0
	for b in get_tree().get_nodes_in_group("enemy_bullet"):
		if b is Node2D and (b as Node2D).global_position.distance_to(p.global_position) < 60.0:
			near += 1
	var pats : Array = []
	for r in _recent:
		if _t - float(r[0]) < 5.0:
			pats.append("%s:%s" % [r[1], r[2]])
	var kinds : Dictionary = {}
	for b in get_tree().get_nodes_in_group("enemy_bullet"):
		var k : String = b.scene_file_path.get_file().get_basename()
		kinds[k] = int(kinds.get(k, 0)) + 1
	var top : Array = kinds.keys()
	top.sort_custom(func(x, y) -> bool: return kinds[x] > kinds[y])
	var shown : Array = []
	for k in top.slice(0, 3):
		shown.append("%s:%d" % [k, kinds[k]])
	var bosses : Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and not e._is_dead and (e.is_midboss or e.boss_reach_time >= 0.0):
			var st := e.find_child("StateMachine", true, false)
			bosses.append("%s(%s)" % [e.scene_file_path.get_file().get_basename(), str(st.get("current_state").name) if st and st.get("current_state") else "-"])
	print("[hit %s] t=%.1f bullets=%d near60=%d pats=%s kinds=%s boss=%s" % [_label, _t, get_tree().get_nodes_in_group("enemy_bullet").size(), near, str(pats), str(shown), str(bosses)])

func _report(final : bool, boss : bool) -> void:
	var seen : Dictionary = {}
	for r in _recent:
		if _t - float(r[0]) < 10.0:
			seen[str(r[2])] = true
	var orbs := 0
	for b in get_tree().get_nodes_in_group("enemy_bullet"):
		if b.scene_file_path.contains("Black_Orb"):
			orbs += 1
	print("[pats] ", seen.keys(), " black_orbs=", orbs)
	var n := maxf(_bullet_n, 1.0)
	if final:
		print("[traps %s] total=%d by=%s" % [_label, _traps_total, str(_trap_pats)])
		print("[walls %s] total=%d by=%s" % [_label, _walls_total, str(_wall_pats)])
	print("[bot %s] walls=%d traps=%d deaths=%d t=%5.1f hits(window)=%d total=%d bullets_avg=%.0f near_avg=%.1f rank=%d%s%s" % [_label, _window_walls, _window_traps, _deaths, _t, _window_hits, _hits_total, _bullet_sum / n, _near_sum / n, HazardRank.rank, " BOSS" if boss else "", " FINAL" if final else ""])
	_window_hits = 0
	_window_traps = 0
	_window_walls = 0
	_bullet_sum = 0.0
	_bullet_n = 0
	_near_sum = 0.0
	_last_print = _t

## 「壁」を探す: 自機の高さを、同じ時間帯(WALL_SLICE 秒)に横切る弾が、画面の横幅をすき間なく埋めていたら壁
## (自機の当たり判定が通れるすき間 WALL_GAP px がどこにもない)。横切る位置は、今の速さのまま進むとして求める
const WALL_SLICE : float = 0.2
const WALL_GAP : float = 8.0
var _walls_total : int = 0
var _window_walls : int = 0
var _wall_pats : Dictionary = {}
var _wall_seen : Dictionary = {} # 数えた壁(横切る時刻の区切り)
func _scan_walls(p : Player) -> void:
	var view := CameraView.visible_rect(p)
	var py := p.global_position.y
	var slices : Dictionary = {}
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var b := node as EnemyBullet
		if b == null or not b.is_normal():
			continue
		var id := b.get_instance_id()
		if not _prev.has(id):
			continue
		var pos := b.global_position
		var v : Vector2 = _vel.get(id, Vector2.ZERO)
		if v.y < 5.0 or pos.y > py:
			continue
		var tc := (py - pos.y) / v.y
		if tc > 2.0:
			continue
		var x := pos.x + v.x * tc
		var r := _radius(b)
		var key := int(floor((_t + tc) / WALL_SLICE))
		if not slices.has(key):
			slices[key] = []
		(slices[key] as Array).append(Vector2(x - r - PLAYER_R, x + r + PLAYER_R))
	for key in slices:
		if _wall_seen.has(key):
			continue
		var spans : Array = slices[key]
		if spans.size() < 8:
			continue
		spans.sort_custom(func(a : Vector2, c : Vector2) -> bool: return a.x < c.x)
		var reach := view.position.x + 8.0
		var open := false
		for sp in spans:
			if (sp as Vector2).x - reach >= WALL_GAP * 0.5:
				open = true
				break
			reach = maxf(reach, (sp as Vector2).y)
		if not open and view.end.x - 8.0 - reach >= WALL_GAP * 0.5:
			open = true
		if open:
			continue
		_wall_seen[key] = true
		_walls_total += 1
		_window_walls += 1
		var names : Array = []
		for r in _recent:
			if _t - float(r[0]) < 6.0 and not names.has(str(r[2])):
				names.append(str(r[2]))
		names.sort()
		var k := "+".join(names)
		_wall_pats[k] = int(_wall_pats.get(k, 0)) + 1
		print("[wall %s] t=%.1f arrive=%.1f bullets=%d pats=%s" % [_label, _t, key * WALL_SLICE, spans.size(), k])

func _sample(p : Player) -> void:
	var bullets := get_tree().get_nodes_in_group("enemy_bullet")
	_bullet_sum += bullets.size()
	_bullet_n += 1
	var near := 0
	for b in bullets:
		if b is Node2D and (b as Node2D).global_position.distance_to(p.global_position) < 40.0:
			near += 1
	_near_sum += near

## 弾の当たり判定の半径(一度測ったら覚える)
func _radius(b : EnemyBullet) -> float:
	if b.has_meta(&"bot_r"):
		return b.get_meta(&"bot_r")
	var r : float = 4.0
	for child in b.get_children():
		if child is CollisionShape2D and (child as CollisionShape2D).shape is CircleShape2D:
			r = ((child as CollisionShape2D).shape as CircleShape2D).radius * absf((child as CollisionShape2D).global_scale.x)
			break
	b.set_meta(&"bot_r", r)
	return r

## 弾の位置と速さ(前の位置との差から)を集める
func _collect(p : Player, delta : float) -> Array:
	var list : Array = []
	var seen : Dictionary = {}
	var vel : Dictionary = {}
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var b := node as EnemyBullet
		if b == null or not b.is_normal():
			continue
		var id := b.get_instance_id()
		var pos := b.global_position
		var v := Vector2.ZERO
		if _prev.has(id):
			v = (pos - (_prev[id] as Vector2)) / maxf(delta, 0.0001)
		seen[id] = pos
		vel[id] = v
		if pos.distance_to(p.global_position) > _see:
			continue
		list.append([pos, v, _radius(b)])
	_prev = seen
	_vel = vel
	return list

## 敵のレーザー(撃っている最中のもの): 線分(始点, 終点, 太さ)
func _beams() -> Array:
	var out : Array = []
	for node in get_tree().get_nodes_in_group("enemy_beam"):
		pass
	for node in get_tree().root.find_children("*", "BeamShooter", true, false):
		var beam := node as BeamShooter
		if beam == null or beam.state != BeamShooter.BeamState.FIRE:
			continue
		var from := beam.global_position
		var to := from + Vector2.from_angle(beam._angle) * minf(beam.cut_length, beam.length)
		out.append([from, to, beam.width * 0.5])
	return out

func _drive(p : Player) -> void:
	var delta := get_physics_process_delta_time()
	var bullets := _collect(p, delta)
	_frame += 1
	if _frame % _react != 0:
		_apply(_cur_dir, _cur_focus)
		return
	var beams := _beams()
	var view := CameraView.visible_rect(p)
	var speed_full : float = p.move_speed * p.level_move_scale
	var home := Vector2(view.position.x + view.size.x * 0.5, view.end.y - view.size.y * 0.2)
	var best_cost := INF
	var best_dir := Vector2.ZERO
	var best_focus := false
	var dirs : Array[Vector2] = [Vector2.ZERO]
	for i in 16:
		dirs.append(Vector2.from_angle(TAU * i / 16.0))
	for focus in [false, true]:
		var sp : float = speed_full * (p.focus_speed_multiplier if focus else 1.0)
		for dir in dirs:
			if dir == Vector2.ZERO and focus:
				continue
			var pos := p.global_position
			var cost := 0.0
			for s in range(1, HORIZON_STEPS + 1):
				pos += dir * sp * STEP_DT
				pos.x = clampf(pos.x, view.position.x + 8.0, view.end.x - 8.0)
				pos.y = clampf(pos.y, view.position.y + 8.0, view.end.y - 8.0)
				var t := s * STEP_DT
				var weight := 1.0 - 0.5 * float(s) / HORIZON_STEPS
				for b in bullets:
					var bp : Vector2 = (b[0] as Vector2) + (b[1] as Vector2) * t
					var d := bp.distance_to(pos)
					var reach : float = PLAYER_R + (b[2] as float)
					if d < reach + 1.0:
						cost += 1000.0 * weight
					elif d < reach + 9.0:
						cost += 6.0 * weight
				for bm in beams:
					var d2 := Geometry2D.get_closest_point_to_segment(pos, bm[0], bm[1]).distance_to(pos)
					if d2 < (bm[2] as float) + PLAYER_R:
						cost += 1000.0 * weight
			cost += pos.distance_to(home) * 0.02
			if focus:
				cost += 0.4 # 小さく動けるときは、小さく動く(同点の押し合い)
			cost += _rng.randf() * 0.3
			if cost < best_cost:
				best_cost = cost
				best_dir = dir
				best_focus = focus
	# 一番よい動きでも、ぶつかる(1 ステップ目〜最後のどこかで 500 以上): 逃げ道がない
	var trapped := best_cost >= 500.0
	if trapped and not _trapped:
		_traps_total += 1
		_window_traps += 1
		var names : Array = []
		for r in _recent:
			if _t - float(r[0]) < 6.0 and not names.has(str(r[2])):
				names.append(str(r[2]))
		names.sort()
		var key := "+".join(names)
		_trap_pats[key] = int(_trap_pats.get(key, 0)) + 1
		print("[trap %s] t=%.1f bullets=%d pats=%s" % [_label, _t, get_tree().get_nodes_in_group("enemy_bullet").size(), key])
	_trapped = trapped
	_cur_dir = best_dir
	_cur_focus = best_focus
	_apply(best_dir, best_focus)

func _apply(dir : Vector2, focus : bool) -> void:
	Input.action_press("UI_Shoot")
	if focus:
		Input.action_press("UI_Focus")
	else:
		Input.action_release("UI_Focus")
	_press("UI_Left", "UI_Right", dir.x)
	_press("UI_Forward", "UI_Back", dir.y)

func _press(neg : String, pos : String, v : float) -> void:
	if v < -0.01:
		Input.action_press(neg, -v)
		Input.action_release(pos)
	elif v > 0.01:
		Input.action_press(pos, v)
		Input.action_release(neg)
	else:
		Input.action_release(neg)
		Input.action_release(pos)
