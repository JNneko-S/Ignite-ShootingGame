extends Node
## 開発用: 台本どおりに自機を動かして、「この動きをすると何が起きるか」を測る(イグナイトの場面づくりの確認)。頭なしでも動く。
##   godot --headless --path . --fixed-fps 60 res://tools/ignite_scene_probe.tscn -- --no-cpp-bullets <ステージ1-4> <難易度0-2> <始める秒> <終わる秒> <台本> [出力PNGの接頭辞]
## 台本: 「秒 命令」を ; でつなぐ(秒はステージの時間)。命令は、
##   go x y … ふつうの速さで向かう / slow x y … 低速(Shift)で向かう / stop … 止まる
##   tap … イグナイト単押し / max … 長押し(全部使う) / fire 1|0 … ショットを撃つ・やめる
##   pick 1|0 … 補給が落ちていたら、取りに行く・やめる(自分より上にあるときは、画面の下半分で待ち受ける)
##   who … いる敵と、弾の出どころの一覧 / gauge n … ゲージを n 段にする / shot … 画面を PNG に残す(窓を出して動かすときだけ) / mark 名前 … そこまでの数を区切る
## 測るもの: 倒した数(うちイグナイト中・返した弾で倒した数) / 焼いた弾 / 返した弾 / 被弾 / 残りゲージ / 画面の中の弾の数
## 弾の数え方は、ノードの弾(--no-cpp-bullets)が前提。被弾しても死なないように、残機だけ足す(ゲージはふつうに減る)

var keeper := false
var _until : float = 0.0
var _plan : Array = []
var _next : int = 0
var _prefix : String = ""
var _target : Vector2 = Vector2.INF
var _slow : bool = false
var _pick : bool = false
var _shots : int = 0
var _inited := false
var _runner : Node = null
var _last_hits : int = 0
var _count : Dictionary = {}
var _seen : Dictionary = {}
var _start_t : float = 0.0

func _ready() -> void:
	if keeper:
		return
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return not str(x).begins_with("--"))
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
	w.set("_until", float(a[3]))
	w.set("_start_t", float(a[2]))
	w.set("_prefix", str(a[5]) if a.size() > 5 else "")
	var plan : Array = []
	for line : String in str(a[4]).split(";", false):
		var words := line.strip_edges().split(" ", false)
		if words.size() >= 2:
			plan.append(words)
	w.set("_plan", plan)
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred("res://stage%d.tscn" % int(a[0]))

func _reset_count() -> void:
	_count = {"kills": 0, "ignite_kills": 0, "burned": 0, "reflected": 0, "hits": 0, "bullets_max": 0}

func _physics_process(_delta : float) -> void:
	if not keeper:
		return
	var gm := get_tree().current_scene as GameManager
	if gm == null or not is_instance_valid(gm.player):
		return
	var p := gm.player
	if not _inited:
		_inited = true
		_reset_count()
		_runner = get_tree().get_first_node_in_group("stage_runner")
		_last_hits = gm.hit_count
		seed(1)
		if p.ignite_aura:
			p.ignite_aura.burned.connect(func(_at : Vector2) -> void: _count["burned"] += 1)
			p.ignite_aura.reflected.connect(func(_at : Vector2) -> void: _count["reflected"] += 1)
		print("画面 ", CameraView.visible_rect(p), " 自機 ", p.global_position)
	if _runner == null:
		return
	p.lives = maxi(p.lives, 3)
	var t : float = _runner.stage_time
	if gm.hit_count != _last_hits:
		_count["hits"] += gm.hit_count - _last_hits
		print("  %6.2f 被弾 自機%s" % [t, p.global_position.round()])
		_last_hits = gm.hit_count
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Enemy
		if e and not _seen.has(e.get_instance_id()):
			_seen[e.get_instance_id()] = true
			e.died.connect(func(who : Enemy) -> void:
				_count["kills"] += 1
				if who.ignite_kill or who.killed_by_reflect:
					_count["ignite_kills"] += 1)
	var view := CameraView.visible_rect(p)
	var on_screen := 0
	for b in get_tree().get_nodes_in_group("enemy_bullet"):
		if b is Node2D and view.has_point(b.global_position):
			on_screen += 1
	_count["bullets_max"] = maxi(_count["bullets_max"], on_screen)
	while _next < _plan.size() and float(_plan[_next][0]) <= t:
		_do(_plan[_next], gm, p, t)
		_next += 1
	_steer(p)
	if t >= _until:
		_report("おわり", gm, t)
		get_tree().quit()

func _do(words : PackedStringArray, gm : GameManager, p : Player, t : float) -> void:
	match words[1]:
		"go", "slow":
			_target = Vector2(float(words[2]), float(words[3]))
			_slow = words[1] == "slow"
		"stop":
			_target = Vector2.INF
		"pick":
			_pick = words[2] == "1"
		"tap":
			_use(gm, p, t, false)
		"max":
			_use(gm, p, t, true)
		"fire":
			if words[2] == "1":
				Input.action_press("UI_Shoot")
			else:
				Input.action_release("UI_Shoot")
		"gauge":
			gm.ignite.value = 0.0
			gm.ignite._update()
			gm.refill_ignite(int(words[2]))
		"who":
			_who(p)
		"mark":
			_report(words[2], gm, t)
			_reset_count()
		"shot":
			if _prefix != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_%02d_%.1f.png" % [_prefix, _shots, t])
				_shots += 1

## いま画面にいる敵(位置と体力)と、弾を撃った敵ごとの弾の数を出す
func _who(p : Player) -> void:
	var view := CameraView.visible_rect(p)
	var names := {}
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Enemy
		if e == null:
			continue
		var kind := e.scene_file_path.get_file().get_basename()
		names[e.get_instance_id()] = kind
		var hp := e.get_node_or_null("HPComponent")
		print("     敵 %s %s hp%s" % [kind, e.global_position.round(), hp.hp if hp else "-"])
	var by := {}
	for b in get_tree().get_nodes_in_group("enemy_bullet"):
		if b is EnemyBullet and view.has_point(b.global_position):
			var key : String = "%s ← %s" % [b.scene_file_path.get_file().get_basename(), names.get(b.source_id, "倒れた敵など %d" % b.source_id)]
			by[key] = int(by.get(key, 0)) + 1
	print("     弾 ", by)

func _use(gm : GameManager, p : Player, t : float, full : bool) -> void:
	var before := gm.ignite.level
	gm._on_ignite_requested(full)
	print("  %6.2f イグナイト%s ゲージ%d→%d 発動%s 円%.0f" % [t, "(長押し)" if full else "", before, gm.ignite.level, "した" if p.is_igniting else "しない",
		p.ignite_aura.current_radius() if p.ignite_aura else 0.0])

func _report(title : String, gm : GameManager, t : float) -> void:
	print("  %6.2f [%s] 撃破%d(うちイグナイト%d) 焼%d 返%d 被弾%d ゲージ%d 弾の最大%d" % [t, title, _count["kills"], _count["ignite_kills"],
		_count["burned"], _count["reflected"], _count["hits"], gm.ignite.level, _count["bullets_max"]])

func _steer(p : Player) -> void:
	var dir := Vector2.ZERO
	var target := _target
	if _pick:
		var best := INF
		for item in get_tree().get_nodes_in_group("ignite_item"):
			var far : float = p.global_position.distance_to(item.global_position)
			if far < best:
				best = far
				var view := CameraView.visible_rect(p)
				target = Vector2(item.global_position.x, maxf(item.global_position.y, view.get_center().y))
	if target != Vector2.INF and p.global_position.distance_to(target) > 5.0:
		dir = p.global_position.direction_to(target)
	if _slow:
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
