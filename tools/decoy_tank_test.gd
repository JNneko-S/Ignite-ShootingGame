extends Node
## 開発用: 1面の、地面に止まっているボスの姿(ParkedBossDecoy)の下に、戦車がもぐり込まないかを確かめる。
##   godot --headless --path . --fixed-fps 60 res://tools/decoy_tank_test.tscn -- [難易度 0/1/2] [旧難易度 0/1] [秒数]
## 自機は無敵。雑魚は倒さず、中ボス・ボスだけ少しずつ削る。毎フレーム、姿の下にいる戦車を数え、
## 1両が続けて下にいた最長の時間と、下に入った戦車の数を出す
var _stage : Node
var _t := 0.0
var _until := 140.0
var _inside_frames := {}
var _max_inside := 0
var _entered := {}
var _decoy_seen := false
var _sample_lines := 0

func _ready() -> void:
	DebugTools.used = true
	var args := OS.get_cmdline_user_args()
	RunConfig.has_selection = true
	RunConfig.difficulty = int(args[0]) if args.size() > 0 else 1
	RunConfig.legacy_difficulty = args.size() > 1 and args[1] == "1"
	_until = float(args[2]) if args.size() > 2 else 140.0
	_stage = (load("res://stage1.tscn") as PackedScene).instantiate()
	add_child(_stage)

func _physics_process(delta : float) -> void:
	_t += delta
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("start_invincibility"):
		p.start_invincibility(1.0)
	var decoy := get_tree().get_first_node_in_group("parked_boss_decoy") as Node2D
	if decoy and not _decoy_seen and CameraView.visible_rect(decoy).has_point(decoy.global_position):
		_decoy_seen = true
		print("DECOY on screen at t=%.1f" % _t)
	for e in get_tree().get_nodes_in_group("enemy"):
		var enemy := e as Enemy
		if enemy == null or enemy._is_dead:
			continue
		if enemy.is_midboss or enemy.find_children("*", "BossPhaseController", true, false).size() > 0:
			if Engine.get_physics_frames() % 6 == 0:
				var hp := enemy.get_node_or_null("HPComponent")
				if hp:
					hp.apply_damage(int(max(hp.get("max_hp") * 0.006, 8)))
			continue
		if enemy.find_children("*", "GroundUnit", true, false).is_empty():
			continue
		var id := enemy.get_instance_id()
		if GroundObstacles.is_solid(get_tree(), enemy.global_position):
			_inside_frames[id] = _inside_frames.get(id, 0) + 1
			if not _entered.has(id):
				_entered[id] = true
				if _sample_lines < 8:
					_sample_lines += 1
					print("INSIDE t=%.1f %s at %s" % [_t, enemy.scene_file_path.get_file(), enemy.global_position.round()])
			_max_inside = maxi(_max_inside, _inside_frames[id])
		else:
			_inside_frames[id] = 0
	if _t > _until:
		print("DECOY_TEST decoy_seen=%s tanks_inside=%d longest_inside=%.2fs" % [_decoy_seen, _entered.size(), _max_inside / 60.0])
		get_tree().quit()
