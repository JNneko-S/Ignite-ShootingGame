extends Node
## 開発用: 腕前の違うテストプレイロボット(8体 + 静止の1体)が1ステージを遊んで、難易度の指標を測る(頭なしで動く)
##   godot --headless --path . --fixed-fps 60 res://tools/difficulty_survey.tscn -- --no-cpp-bullets <ステージ1-4> <難易度0-3> <ロボット0-8> <seed> <出力JSON> [倍速=8] [最大秒=480] [機体=phoenix]
## 測るもの(10 秒ごとの窓にして、最後に JSON で出す):
##   被弾の数と、そのとき撃っていた弾幕 / 画面の中の弾の数 / 近くの弾の数(自機から 40px)
##   逃げ場: グレイズ範囲の3倍の円の中で、弾に当たらない場所の割合(円の上に点を並べて、弾の今と少し先の位置と比べる)
##   静止の危険: その場で止まったままだと、1 秒以内に弾に当たるか(等速の直線として予測)
##   壁・袋小路: 逃げ道がない瞬間(dodge_bot と同じ考え方)
## ロボットは 0=静止(撃つだけ) 1=初心者 … 8=達人。判断の間隔・先を読む長さ・見える範囲・操作のミスの率・弾の出る所の予測・イグナイトの使い方が違う。
## 弾の予測(6〜8): 弾を撃った敵の「次に撃つ時刻と弾の並び」を前の撃ち方から予想して、まだ出ていない弾も避ける対象に入れる。
## 注意: 弾は --no-cpp-bullets(ノードの弾)で測る。C++ の弾は、ボットが見えない。

const PLAYER_R : float = 3.0
const STEP_DT : float = 0.04
const WINDOW : float = 10.0

## ロボットごとの腕前: [名前, 判断の間隔(フレーム), 先を読むステップ数(1 ステップ 0.04 秒), 見える範囲(px), 操作のミスの率, 弾の予測, イグナイトを使う, 低速移動を使う, 余裕(px)]
const BOTS : Array = [
	["静止", 0, 0, 0.0, 0.0, false, false, false, 0.0],
	["初心者", 16, 4, 70.0, 0.25, false, false, false, 2.0],
	["慣れ始め", 12, 5, 90.0, 0.15, false, false, true, 3.0],
	["ふつう", 9, 6, 110.0, 0.10, false, true, true, 4.0],
	["中級", 6, 7, 130.0, 0.06, false, true, true, 5.0],
	["上級", 4, 9, 150.0, 0.03, false, true, true, 6.0],
	["エキスパート", 3, 11, 180.0, 0.01, true, true, true, 6.0],
	["達人", 3, 13, 200.0, 0.0, true, true, true, 7.0],
	["超人", 2, 15, 230.0, 0.0, true, true, true, 8.0],
]

var keeper := false
var _bot_index : int = 5
var _stage : int = 1
var _difficulty : int = 2
var _seed : int = 1
var _out_path : String = ""
var _scale : float = 8.0
var _max_t : float = 480.0
var _ship : String = "phoenix"
var _inited := false

var _t : float = 0.0
var _frame : int = 0
var _rng := RandomNumberGenerator.new()
var _cfg : Array = []
var _cur_dir : Vector2 = Vector2.ZERO
var _cur_focus : bool = false
var _prev : Dictionary = {}
var _vel : Dictionary = {}
var _recent : Array = [] # [時刻, 敵, 弾幕]
var _volleys : Dictionary = {} # 敵の id → {pos, times:[], tpl:[[相対位置, 速度, 半径]]}
var _scan_wait : float = 0.0
var _last_hit_count : int = 0
var _trapped : bool = false
var _next_ignite : float = 0.0
var _cleared_t : float = -1.0
var _last_boss : bool = false
var _boss_seen_t : float = -1.0
var _boss_first_t : float = -1.0
var _runner : Node = null
var _wait_acc : float = 0.0
var _bul_frame : int = -1
var _bul_cache : Array = []
var _beam_scan_t : float = -10.0
var _beam_nodes : Array = []
var _stage_scene_path : String = ""

# 窓ごとの集計
var _win : Dictionary = {}
var _windows : Array = []
var _win_start : float = 0.0
var _hits : Array = []
var _totals : Dictionary = {"hits": 0, "traps": 0, "walls": 0}

func _ready() -> void:
	if keeper:
		return
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return not str(x).begins_with("--"))
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = int(a[1])
	RunConfig.ship = load("res://Resources/Ships/%s.tres" % (a[7] if a.size() > 7 else "phoenix"))
	DebugTools.pending_start_time = 0.0
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_stage", int(a[0]))
	w.set("_difficulty", int(a[1]))
	w.set("_bot_index", int(a[2]))
	w.set("_seed", int(a[3]))
	w.set("_out_path", str(a[4]))
	w.set("_scale", float(a[5]) if a.size() > 5 else 8.0)
	w.set("_max_t", float(a[6]) if a.size() > 6 else 480.0)
	get_tree().root.add_child.call_deferred(w)
	var scene := "res://stage%d.tscn" % int(a[0])
	SceneSwitcher.change.call_deferred(scene)

func _new_window() -> Dictionary:
	return {"n": 0, "bullets_sum": 0.0, "bullets_max": 0, "near_sum": 0.0, "free_n": 0, "free_sum": 0.0, "free_min": 1.0, "free_lt20": 0,
		"still_n": 0, "still_danger": 0, "hits": 0, "traps": 0, "walls": 0, "boss": false}

func _physics_process(delta : float) -> void:
	if not keeper:
		return
	var gm := get_tree().current_scene as GameManager
	if gm == null or not is_instance_valid(gm.player):
		return
	var p := gm.player
	if not _inited:
		_inited = true
		_cfg = BOTS[_bot_index]
		_stage_scene_path = get_tree().current_scene.scene_file_path
		# 倍速: 物理の回数を倍速に合わせて増やす(1 回の長さは 1/60 秒のまま。細かい弾も、すり抜けない)
		Engine.physics_ticks_per_second = int(60.0 * _scale)
		Engine.max_physics_steps_per_frame = int(_scale * 3.0) + 8
		Engine.time_scale = _scale
		_rng.seed = _seed * 7919 + _bot_index
		if HazardRank.active:
			HazardRank.rank = 0
			HazardRank.floor_rank = 0
		_last_hit_count = gm.hit_count
		p.ignite_toggled.connect(func(on : bool) -> void:
			if on:
				_totals["ignites"] = int(_totals.get("ignites", 0)) + 1)
		_win = _new_window()
		var runner := get_tree().get_first_node_in_group("stage_runner")
		_runner = runner
		if runner:
			runner.boss_spawned.connect(_on_boss_spawned)
			runner.stage_cleared.connect(func() -> void: _cleared_t = _t if _cleared_t < 0.0 else _cleared_t)
	_t += delta
	_frame += 1
	_skip_stalled_wait(delta)
	_limit_boss_forms(delta)
	if p.lives < 3:
		p.lives = 3
	# 被弾
	if gm.hit_count != _last_hit_count:
		var n := gm.hit_count - _last_hit_count
		_last_hit_count = gm.hit_count
		_totals["hits"] += n
		_win["hits"] += n
		_log_hit(p)
		if not bool(_cfg[6]):
			gm.refill_ignite(5) # イグナイトを使わないロボットは、死なないように満タンに戻す
	_scan_wait -= delta
	if _scan_wait <= 0.0:
		_scan_wait = 0.25
		_connect_shooters()
	var view := CameraView.visible_rect(p)
	_sample(p, view)
	if _bot_index == 0:
		_collect(p, delta, 1.0) # 速さの記録だけ(逃げ場・静止の危険を測るため)
		_apply(Vector2.ZERO, false)
	else:
		_drive(p, gm, view, delta)
	var boss := false
	var boss_any := false
	var zako_n := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and not e._is_dead:
			if e.boss_reach_time < 0.0 and not e.is_midboss and view.has_point(e.global_position):
				zako_n += 1
			if e.boss_reach_time >= 0.0:
				boss = true
			if e.boss_reach_time >= 0.0 or e.is_midboss:
				boss_any = true
	# イグナイト(ふつう以上): ゲージが 4 以上たまったら、ボス・中ボスへ全部使って攻める
	if boss_any and bool(_cfg[6]) and _t >= _next_ignite and gm.ignite.level >= 4 and not p.is_igniting:
		_next_ignite = _t + 3.0
		gm._on_ignite_requested(true)
	elif bool(_cfg[6]) and zako_n >= 3 and _t >= _next_ignite and gm.ignite.level >= 1 and not p.is_igniting:
		# 雑魚戦: ゲージが満タンなら全部使い、少ないときは 1 レベルずつ、どんどん使う(軌跡の貫通弾で押し切る)
		_next_ignite = _t + (3.0 if gm.ignite.level >= 5 else 1.5)
		gm._on_ignite_requested(gm.ignite.level >= 5)
	if boss:
		_win["boss"] = true
		if _boss_first_t < 0.0:
			_boss_first_t = _t
	if _t - _win_start >= WINDOW:
		_close_window()
	var changed := get_tree().current_scene == null or get_tree().current_scene.scene_file_path != _stage_scene_path
	if _t >= _max_t or changed or (_cleared_t >= 0.0 and _t - _cleared_t > 2.0):
		_finish(gm, changed)

## ボス・中ボス: 形態ごとに 60 秒は耐える(被弾を測る)。60 秒たったら、次の形態まで(最後の形態は撃破まで)体力を一気に削る
const FORM_SECONDS : float = 60.0
var _bosses : Array = [] # [敵, しきい値(大きい順), いまの形態, その形態の経過秒]

func _on_boss_spawned(enemy : Enemy, _boss_name : String, thresholds : Array) -> void:
	var th : Array = []
	for x in thresholds:
		th.append(float(x))
	th.sort()
	th.reverse()
	_bosses.append([enemy, th, 0, 0.0])

func _limit_boss_forms(delta : float) -> void:
	var i := _bosses.size() - 1
	while i >= 0:
		var entry : Array = _bosses[i]
		if not is_instance_valid(entry[0]):
			_bosses.remove_at(i)
			i -= 1
			continue
		var e := entry[0] as Enemy
		if e == null or e._is_dead or e.hp_component == null:
			_bosses.remove_at(i)
			i -= 1
			continue
		var hp := e.hp_component
		var ratio := float(hp.hp) / float(maxi(hp.max_hp, 1))
		var th : Array = entry[1]
		var form := 0
		for x in th:
			if ratio <= float(x):
				form += 1
		if form != int(entry[2]):
			entry[2] = form
			entry[3] = 0.0
		else:
			entry[3] = float(entry[3]) + delta
		if float(entry[3]) >= FORM_SECONDS:
			_totals["boss_skips"] = int(_totals.get("boss_skips", 0)) + 1
			entry[3] = 0.0
			if form < th.size():
				hp.hp = maxi(1, int(float(hp.max_hp) * (float(th[form]) - 0.01)))
			else:
				hp.hp = 0
		i -= 1

## 倒せないまま待ちが 120 秒続いたら、時間切れと同じに敵を帰らせて先へ進む(ラスボスは待つ)
var _end_acc : float = 0.0

## タイムラインが終わったのに、敵が残っていてクリアにならない(画面の外に残った雑魚など)ときは、45 秒で帰らせる
func _skip_stalled_end(delta : float) -> void:
	if _runner == null or not is_instance_valid(_runner) or bool(_runner.get("_waiting")) or bool(_runner.get("_finished")):
		_end_acc = 0.0
		return
	var entries : Array = _runner.get("_entries")
	if int(_runner.get("_next")) < entries.size():
		_end_acc = 0.0
		return
	# 画面の中(と、その近く)に敵がいるあいだは、戦いの途中なので、待つだけ(ボスの形態を飛ばすのは _limit_boss_forms)。
	# 画面の外に取り残された敵だけが残っているときに、帰らせる
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	var near := CameraView.visible_rect(player).grow(300.0)
	for node in get_tree().get_nodes_in_group("enemy"):
		var b := node as Enemy
		if b and not b._is_dead and (b.is_midboss or b.boss_reach_time >= 0.0 or near.has_point(b.global_position)):
			_end_acc = 0.0
			return
	_end_acc += delta
	if _end_acc < 60.0:
		return
	_end_acc = 0.0
	_totals["stall_skips"] = int(_totals.get("stall_skips", 0)) + 1
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Enemy
		if e and not e._is_dead:
			e.retreat()

func _skip_stalled_wait(delta : float) -> void:
	_skip_stalled_end(delta)
	if _runner == null or not is_instance_valid(_runner) or not bool(_runner.get("_waiting")):
		_wait_acc = 0.0
		return
	_wait_acc += delta
	if _wait_acc < 120.0 or String(_runner.get("_wait_tag")) == "final":
		return
	_wait_acc = 0.0
	_totals["stall_skips"] = int(_totals.get("stall_skips", 0)) + 1
	_runner.set("_kill_wait", null)
	_runner.call("_retreat_waiting_enemies")
	_runner.set("_waiting", false)

func _close_window() -> void:
	_win["t"] = _win_start
	if _runner:
		_win["st"] = _runner.stage_time
		_win["waiting"] = _runner._waiting
		var info : Array = []
		for node in get_tree().get_nodes_in_group("enemy"):
			var e := node as Enemy
			if e and not e._is_dead and (e.is_midboss or e.boss_reach_time >= 0.0) and e.hp_component:
				info.append("%s hp=%d y=%d" % [e.name, int(e.hp_component.hp), int(e.global_position.y)])
		_win["bosses"] = info
	_windows.append(_win)
	_win = _new_window()
	_win_start = _t

func _finish(gm : GameManager, changed : bool) -> void:
	if _win["n"] > 0:
		_close_window()
	var result := {
		"calib": DifficultyTuning.stage_calib, "stage": _stage, "difficulty": _difficulty, "bot": _bot_index, "bot_name": _cfg[0], "seed": _seed,
		"t_end": _t, "cleared": _cleared_t >= 0.0 or changed, "boss_first_t": _boss_first_t,
		"hits": _totals["hits"], "traps": _totals["traps"], "walls": _totals["walls"], "stall_skips": int(_totals.get("stall_skips", 0)), "ignites": int(_totals.get("ignites", 0)), "boss_skips": int(_totals.get("boss_skips", 0)), "spawned": int(_totals.get("spawned", 0)), "by_source": _totals.get("by_source", {}), "pat_skip": int(_totals.get("pat_skip", 0)), "pat_tuned": int(_totals.get("pat_tuned", 0)),
		"windows": _windows, "hit_list": _hits,
	}
	if _out_path != "":
		var f := FileAccess.open(_out_path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(result))
			f.close()
	print("SURVEY stage=%d diff=%d bot=%d(%s) t=%.0f cleared=%s hits=%d" % [_stage, _difficulty, _bot_index, _cfg[0], _t, str(result["cleared"]), _totals["hits"]])
	get_tree().quit()

# ---------------------------------------------------------------- 計測

## 敵の弾の一覧。1 フレームに 1 回だけ集める(弾が何百もあると、毎回集めるのが重い)
func _bullets() -> Array:
	var f := Engine.get_physics_frames()
	if f != _bul_frame:
		_bul_frame = f
		_bul_cache = get_tree().get_nodes_in_group("enemy_bullet")
	return _bul_cache

func _sample(p : Player, view : Rect2) -> void:
	var bullets := _bullets()
	var inside := 0
	var near := 0
	var pp := p.global_position
	for b in bullets:
		var n2 := b as Node2D
		if n2 == null:
			continue
		if view.has_point(n2.global_position):
			inside += 1
		if n2.global_position.distance_squared_to(pp) < 1600.0:
			near += 1
	_win["n"] += 1
	_win["bullets_sum"] += inside
	_win["bullets_max"] = maxi(_win["bullets_max"], inside)
	_win["near_sum"] += near
	if _frame % 6 == 0:
		_measure_room(p, view)

## 逃げ場と静止の危険。弾の今・少し先の位置から調べる
func _measure_room(p : Player, view : Rect2) -> void:
	var pp := p.global_position
	var radius := 3.0 * p.graze_area.current_radius()
	var list : Array = []
	var any_near := false
	for node in _bullets():
		var b := node as EnemyBullet
		if b == null or not b.is_normal():
			continue
		var d := b.global_position.distance_to(pp)
		if d > radius + 110.0:
			continue
		var v : Vector2 = _vel.get(b.get_instance_id(), Vector2.ZERO)
		list.append([b.global_position, v, _radius(b)])
		any_near = true
	if not any_near:
		_win["free_n"] += 1
		_win["free_sum"] += 1.0
		return
	# 逃げ場: 円の上の点が、0.0 / 0.1 / 0.2 / 0.3 秒後のどれでも弾に当たらないか
	var total := 0
	var free := 0
	for ring in [0.34, 0.67, 1.0]:
		for i in 12:
			var pt : Vector2 = pp + Vector2.from_angle(TAU * i / 12.0) * radius * ring
			if not view.grow(-8.0).has_point(pt):
				continue
			total += 1
			var safe := true
			for b in list:
				var reach : float = PLAYER_R + (b[2] as float) + 1.0
				for t in [0.0, 0.1, 0.2, 0.3]:
					if ((b[0] as Vector2) + (b[1] as Vector2) * t).distance_squared_to(pt) < reach * reach:
						safe = false
						break
				if not safe:
					break
			if safe:
				free += 1
	var ratio := float(free) / float(maxi(total, 1))
	_win["free_n"] += 1
	_win["free_sum"] += ratio
	_win["free_min"] = minf(_win["free_min"], ratio)
	if ratio < 0.2:
		_win["free_lt20"] += 1
	# 静止の危険: 止まったまま、1 秒以内に当たるか(等速直線)
	_win["still_n"] += 1
	for b in list:
		var d : Vector2 = (b[0] as Vector2) - pp
		var v : Vector2 = b[1]
		var vv := v.length_squared()
		var reach : float = PLAYER_R + (b[2] as float)
		var tstar := 0.0
		if vv > 1.0:
			tstar = clampf(-d.dot(v) / vv, 0.0, 1.0)
		if (d + v * tstar).length_squared() < reach * reach:
			_win["still_danger"] += 1
			break

func _log_hit(p : Player) -> void:
	var pats : Array = []
	for r in _recent:
		if _t - float(r[0]) < 5.0:
			var key := "%s:%s" % [r[1], r[2]]
			if not pats.has(key):
				pats.append(key)
	var bosses : Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and not e._is_dead and (e.is_midboss or e.boss_reach_time >= 0.0):
			bosses.append(e.scene_file_path.get_file().get_basename())
	# いちばん近いビームの状態(レーザーに当たったのか、弾か、の見分け)
	var beam_info := ""
	var best_d := INF
	for node in get_tree().root.find_children("*", "BeamShooter", true, false):
		var bm := node as BeamShooter
		if bm == null or not bm.is_inside_tree() or bm.state == BeamShooter.BeamState.IDLE:
			continue
		var from := bm.global_position
		var to := from + Vector2.from_angle(bm._angle) * minf(bm.cut_length, bm.length)
		var dd := Geometry2D.get_closest_point_to_segment(p.global_position, from, to).distance_to(p.global_position)
		if dd < best_d:
			best_d = dd
			beam_info = "%s d=%d w=%d" % ["FIRE" if bm.state == BeamShooter.BeamState.FIRE else "WARN", int(dd), int(bm.width * 0.5)]
	if _hits.size() < 120:
		_hits.append({"t": _t, "bullets": get_tree().get_nodes_in_group("enemy_bullet").size(), "pats": pats.slice(0, 5), "boss": bosses, "beam": beam_info})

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
				if pt:
					var k := "pat_skip" if pt.skip_auto_tuning else "pat_tuned"
					_totals[k] = int(_totals.get(k, 0)) + 1
				_recent.append([_t, nm, pt.resource_path.get_file().get_basename() if pt else "?"]))
			if bool(_cfg[5]):
				var enemy := e as Enemy
				(s as EnemyShooter).fired.connect(func() -> void: _on_fired(enemy))

## 敵が撃った: そのとき出た弾の並び(敵からの相対位置と速さ)と、撃った時刻を覚える
func _on_fired(enemy : Enemy) -> void:
	if not is_instance_valid(enemy):
		return
	var id := enemy.get_instance_id()
	var entry : Dictionary = _volleys.get(id, {"times": [], "tpl": []})
	var tpl : Array = []
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var b := node as EnemyBullet
		if b == null or b.source_id != id or _prev.has(b.get_instance_id()):
			continue
		tpl.append([b.global_position - enemy.global_position, b.direction * b.speed, _radius(b)])
		if tpl.size() >= 24:
			break
	if tpl.is_empty():
		return
	entry["tpl"] = tpl
	var times : Array = entry["times"]
	times.append(_t)
	if times.size() > 3:
		times.pop_front()
	entry["times"] = times
	_volleys[id] = entry

## 予測: 前の撃ち方と同じ間隔で、同じ並びの弾がまた出るとして、これから出る弾を作る(時刻のずれ付き)
func _predicted(horizon_t : float) -> Array:
	var out : Array = []
	for id in _volleys.keys():
		var enemy := instance_from_id(id) as Enemy
		if enemy == null or not is_instance_valid(enemy) or enemy._is_dead:
			_volleys.erase(id)
			continue
		var entry : Dictionary = _volleys[id]
		var times : Array = entry["times"]
		if times.size() < 2:
			continue
		var period : float = float(times[-1]) - float(times[-2])
		if period < 0.1 or period > 2.0 or _t - float(times[-1]) > 2.5 * period:
			continue
		var wait : float = float(times[-1]) + period - _t
		if wait <= 0.0 or wait > horizon_t:
			continue
		for tp in entry["tpl"]:
			out.append([enemy.global_position + (tp[0] as Vector2), tp[1], tp[2], wait])
	return out

# ---------------------------------------------------------------- 動き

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

func _collect(p : Player, delta : float, see : float) -> Array:
	var list : Array = []
	var seen : Dictionary = {}
	var vel : Dictionary = {}
	for node in _bullets():
		var b := node as EnemyBullet
		if b == null or not b.is_normal():
			continue
		var id := b.get_instance_id()
		var pos := b.global_position
		var v := Vector2.ZERO
		if _prev.has(id):
			v = (pos - (_prev[id] as Vector2)) / maxf(delta, 0.0001)
		else:
			_totals["spawned"] = int(_totals.get("spawned", 0)) + 1 # 撃たれた弾の数(弾幕の濃さの目安)
			var src := instance_from_id(b.source_id) as Node
			var nm := (src.scene_file_path.get_file().get_basename() if src and src.scene_file_path != "" else (String(src.name) if src else "?"))
			var by : Dictionary = _totals.get("by_source", {})
			by[nm] = int(by.get(nm, 0)) + 1
			_totals["by_source"] = by
		seen[id] = pos
		vel[id] = v
		if pos.distance_to(p.global_position) > see:
			continue
		list.append([pos, v, _radius(b), 0.0])
	_prev = seen
	_vel = vel
	return list

func _beams() -> Array:
	var out : Array = []
	# ノードが何百もあると、全部を探すのは重いので、ビームの一覧は 0.5 秒ごとに作り直す
	if _t - _beam_scan_t > 0.5:
		_beam_scan_t = _t
		_beam_nodes = get_tree().root.find_children("*", "BeamShooter", true, false)
	for node in _beam_nodes:
		if not is_instance_valid(node):
			continue
		var beam := node as BeamShooter
		if beam == null or not beam.is_inside_tree():
			continue
		var tracking := beam.track_deg_per_sec > 0.0
		# 自機を追うレーザーは、予告の線(自機がいた向きで止まっている)も、撃ち始めたあとに追ってくる動きも、先読みする
		# [始点, 終点, 半径, 当たり始める秒, 今の向き, 追う速さ(rad/s。追わないなら 0), 長さ]
		if beam.state == BeamShooter.BeamState.FIRE:
			var from := beam.global_position
			var to := from + Vector2.from_angle(beam._angle) * minf(beam.cut_length, beam.length)
			var cap := deg_to_rad(beam.track_deg_per_sec * DifficultyTuning.beam_track_scale()) if tracking else 0.0
			out.append([from, to, beam.width * 0.5, 0.0, beam._angle, cap, minf(beam.cut_length, beam.length)])
		elif tracking and beam.state == BeamShooter.BeamState.WARN:
			var from2 := beam.global_position
			var cap2 := deg_to_rad(beam.track_deg_per_sec * DifficultyTuning.beam_track_scale())
			var to2 := from2 + Vector2.from_angle(beam._angle) * beam.length
			out.append([from2, to2, beam.width * 0.5, maxf(beam.warn_time - beam._time, 0.0), beam._angle, cap2, beam.length])
	return out

func _drive(p : Player, gm : GameManager, view : Rect2, delta : float) -> void:
	var react : int = _cfg[1]
	var steps : int = _cfg[2]
	var see : float = _cfg[3]
	var bullets := _collect(p, delta, see) # 毎フレーム集める(速さを前のフレームとの差から出すため)
	if _frame % react != 0:
		_apply(_cur_dir, _cur_focus)
		return
	var speed_full : float = p.move_speed * p.level_move_scale
	# 先読みの間に、動ける範囲へ届きそうにない弾は、計算から外す(結果は変わらない)
	var horizon_t : float = steps * STEP_DT
	var reach_all : float = speed_full * horizon_t + PLAYER_R + float(_cfg[8]) + 12.0
	var ppos := p.global_position
	var near_list : Array = []
	for b in bullets:
		var bp : Vector2 = b[0]
		var bv : Vector2 = b[1]
		var end : Vector2 = bp + bv * horizon_t
		if Geometry2D.get_closest_point_to_segment(ppos, bp, end).distance_to(ppos) <= reach_all + (b[2] as float):
			near_list.append(b)
	bullets = near_list
	if bool(_cfg[5]):
		bullets.append_array(_predicted(steps * STEP_DT))
	var beams := _beams()
	var home := Vector2(view.position.x + view.size.x * 0.5, view.end.y - view.size.y * 0.2)
	var margin : float = _cfg[8]
	var aim_x := _aim_target(p, view, home.x)
	var best_cost := INF
	var best_dir := Vector2.ZERO
	var best_focus := false
	var dirs : Array[Vector2] = [Vector2.ZERO]
	for i in 16:
		dirs.append(Vector2.from_angle(TAU * i / 16.0))
	var focus_options : Array = [false, true] if bool(_cfg[7]) else [false]
	for focus in focus_options:
		var sp : float = speed_full * (p.focus_speed_multiplier if focus else 1.0)
		for dir in dirs:
			if dir == Vector2.ZERO and focus:
				continue
			var pos := p.global_position
			var cost := 0.0
			for s in range(1, steps + 1):
				pos += dir * sp * STEP_DT
				pos.x = clampf(pos.x, view.position.x + 8.0, view.end.x - 8.0)
				pos.y = clampf(pos.y, view.position.y + 8.0, view.end.y - 8.0)
				var t := s * STEP_DT
				var weight := 1.0 - 0.5 * float(s) / steps
				for b in bullets:
					var dt : float = t - (b[3] as float)
					if dt < 0.0:
						continue
					var bp : Vector2 = (b[0] as Vector2) + (b[1] as Vector2) * dt
					var d := bp.distance_to(pos)
					var reach : float = PLAYER_R + (b[2] as float)
					if d < reach + 1.0:
						cost += 1000.0 * weight
					elif d < reach + margin + 3.0:
						cost += 6.0 * weight
				for bm in beams:
					var t_on : float = bm[3]
					if t < t_on:
						continue
					var seg_to : Vector2 = bm[1]
					var cap : float = bm[5]
					if cap > 0.0:
						var turn : float = cap * (t - t_on)
						var diff := angle_difference(bm[4], ((pos - (bm[0] as Vector2)).angle()))
						seg_to = (bm[0] as Vector2) + Vector2.from_angle((bm[4] as float) + clampf(diff, -turn, turn)) * (bm[6] as float)
					var d2 := Geometry2D.get_closest_point_to_segment(pos, bm[0], seg_to).distance_to(pos)
					if d2 < (bm[2] as float) + PLAYER_R:
						cost += 1000.0 * weight
			cost += absf(pos.y - home.y) * 0.02 + absf(pos.x - aim_x) * 0.03
			if focus:
				cost += 0.4
			cost += _rng.randf() * 0.3
			if cost < best_cost:
				best_cost = cost
				best_dir = dir
				best_focus = focus
	var trapped := best_cost >= 500.0
	if trapped and not _trapped:
		_totals["traps"] += 1
		_win["traps"] += 1
	# 当たりそうなとき(よけても、すれすれが続く / 逃げ道がない)は、イグナイトで弾を跳ね返す。
	# 逃げ道がないときは、ゲージが 3 以上なら全部使って切り開く
	if bool(_cfg[6]) and best_cost >= 12.0 and _t >= _next_ignite and gm.ignite.level >= 1 and not p.is_igniting:
		_next_ignite = _t + (2.5 if trapped else 1.5)
		gm._on_ignite_requested(trapped and gm.ignite.level >= 3)
	_trapped = trapped
	if _rng.randf() < float(_cfg[4]):
		best_dir = dirs[_rng.randi_range(0, dirs.size() - 1)] # 操作のミス
		best_focus = false
	_cur_dir = best_dir
	_cur_focus = best_focus
	_apply(best_dir, best_focus)

## 撃つ相手の真下の x。ボス・中ボスを優先し、いなければいちばん近い敵。いなければ中央
func _aim_target(p : Player, view : Rect2, fallback : float) -> float:
	var best : Enemy = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Enemy
		if e == null or e._is_dead:
			continue
		var gp := e.global_position
		if not view.grow(-4.0).has_point(gp) or gp.y > p.global_position.y - 24.0:
			continue
		var score := absf(gp.x - p.global_position.x) + (p.global_position.y - gp.y) * 0.5
		if e.is_midboss or e.boss_reach_time >= 0.0:
			score -= 100000.0
		if score < best_score:
			best_score = score
			best = e
	return best.global_position.x if best else fallback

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
