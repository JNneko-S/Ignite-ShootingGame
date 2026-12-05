extends Node
## 開発用: 作り直した EASY / NORMAL / HARD と、旧難易度を比べる(自機は無敵)。
##   godot --headless --path . --fixed-fps 60 res://tools/revised_probe.tscn -- res://stage2.tscn 90 1 0 1.5
##   引数: ステージ 秒数 難易度(0/1/2) 旧難易度(0/1) 雑魚を倒すまでの秒数(-1 なら倒さない) [killforbidden]
## 画面に入ってから「倒すまでの秒数」たった雑魚を倒す(撃つのが遅い人をまねる)。中ボス・ボスは少しずつ削る。
## 最後に、速い弾(300px/秒より速い)を撃った敵ごとの数・出た敵の数・撃たれた弾の数・同時に出ていた弾の最大・怒った雑魚の数・倒してはいけない敵の数を出す
var _t := 0.0
var _stage : Node
var _until := 90.0
var _kill_after := 1.5
var _kill_forbidden := false
var _seen_since := {}
var _spawned := 0
var _bullets := 0
var _max_bullets := 0
var _rage := 0
var _forbidden := 0
var _forbidden_killed := 0
var _bullets_per_10 : Array[int] = []
var _window := 0
var _mini_hp := []
## 速い弾(300px/秒より速い)を撃った敵(近くの敵のシーン名)ごとの数
var _fast := {}


func _ready() -> void:
	DebugTools.used = true
	var args := OS.get_cmdline_user_args()
	var path := args[0] if args.size() > 0 else "res://stage1.tscn"
	_until = float(args[1]) if args.size() > 1 else 90.0
	RunConfig.has_selection = true
	RunConfig.difficulty = int(args[2]) if args.size() > 2 else 1
	RunConfig.legacy_difficulty = args.size() > 3 and args[3] == "1"
	_kill_after = float(args[4]) if args.size() > 4 else 1.5
	_kill_forbidden = args.size() > 5 and args[5] == "killforbidden"
	get_tree().node_added.connect(_on_added)
	_stage = (load(path) as PackedScene).instantiate()
	add_child(_stage)

func _on_added(node : Node) -> void:
	if node is EnemyBullet:
		_bullets += 1
		_window += 1
		(func() -> void:
			if is_instance_valid(node) and node.speed * node._speed_scale > 300.0:
				var best := "?"
				var near := 1e9
				for e in get_tree().get_nodes_in_group("enemy"):
					var d : float = (e as Node2D).global_position.distance_to(node.global_position)
					if d < near:
						near = d
						best = (e as Node).scene_file_path.get_file().get_basename()
				var key := "%s:%s:%d" % [best, node.scene_file_path.get_file().get_basename(), int(node.speed * node._speed_scale / 50.0) * 50]
				_fast[key] = _fast.get(key, 0) + 1).call_deferred()
	elif node is RageMark:
		_rage += 1
	elif node is Enemy and node.scene_file_path != "":
		_spawned += 1
		if node.has_meta(&"mini_boss") and _mini_hp.size() < 4:
			(func() -> void:
				var hp := node.get_node_or_null("HPComponent")
				if hp:
					_mini_hp.append("%s=%d" % [node.scene_file_path.get_file().get_basename(), hp.max_hp])).call_deferred()
		if node.scene_file_path.contains("forbidden"):
			_forbidden += 1

func _is_boss(e : Enemy) -> bool:
	return e.is_midboss or e.has_meta(&"no_rage") or e.find_children("*", "BossPhaseController", true, false).size() > 0

func _physics_process(delta : float) -> void:
	_t += delta
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("start_invincibility"):
		p.start_invincibility(1.0)
	var view := CameraView.visible_rect(p as CanvasItem) if p is CanvasItem else Rect2(0, 0, 336, 448)
	for e in get_tree().get_nodes_in_group("enemy"):
		var enemy := e as Enemy
		if enemy == null or enemy._is_dead:
			continue
		var hp := enemy.get_node_or_null("HPComponent")
		if hp == null or not hp.has_method("apply_damage"):
			continue
		if _is_boss(enemy):
			if Engine.get_physics_frames() % 6 == 0:
				hp.apply_damage(int(max(hp.get("max_hp") * 0.004, 8)))
			continue
		if _kill_after < 0.0 or not view.has_point(enemy.global_position):
			continue
		var id := enemy.get_instance_id()
		if not _seen_since.has(id):
			_seen_since[id] = _t
		var forbidden := enemy.scene_file_path.contains("forbidden")
		if forbidden and not _kill_forbidden:
			continue
		if _t - _seen_since[id] >= _kill_after:
			if forbidden:
				_forbidden_killed += 1
			hp.apply_damage(int(hp.get("max_hp")) + 1)
	_max_bullets = maxi(_max_bullets, get_tree().get_nodes_in_group("enemy_bullet").size())
	if int(_t * 60.0) % 600 == 0:
		_bullets_per_10.append(_window)
		_window = 0
	if _t > _until:
		var runner := _stage.get_node_or_null("StageRunner")
		print("RESULT stage_time=%.1f spawned=%d bullets=%d max_bullets=%d rage=%d forbidden=%d forbidden_killed=%d mini_hp=%s per10s=%s fast=%s" % [
			runner.get("stage_time") if runner else -1.0, _spawned, _bullets, _max_bullets, _rage, _forbidden, _forbidden_killed,
			str(_mini_hp), str(_bullets_per_10), str(_fast)])
		get_tree().quit()
