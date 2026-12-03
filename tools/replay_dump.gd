extends Node
## 開発用: リプレイ再生中の様子を、物理フレームごとに1行ずつファイルへ書く(2回の再生を比べて、最初にずれたところを探す)。
## replay_test が、環境変数 REPLAY_DUMP(書き出すファイル)があるときだけ置く。再生するたびに、ファイル名に回数を付ける

var path : String = ""
var _file : FileAccess
var _run : int = -1
var _was_playing : bool = false
## このフレーム数まで書いたら、2回目の再生のあとで終わる(0 なら最後まで)
var limit : int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000000 # どのノードよりも後(このフレームの結果)

func _physics_process(_delta : float) -> void:
	var playing := Replay.is_playing() and not Replay._starting and Replay._segment >= 0
	if playing and not _was_playing:
		_run += 1
		_file = FileAccess.open("%s.%d.txt" % [path, _run], FileAccess.WRITE)
	_was_playing = playing
	if not playing or _file == null:
		return
	var tree := get_tree()
	var parts := PackedStringArray()
	parts.append("f=%d seg=%d ts=%.4f clk=%d paused=%s hit=%s" % [Replay.current_frame(), Replay._segment,
		Engine.time_scale, GameClock.usec(), tree.paused, HitStop.is_active()])
	for node in tree.get_nodes_in_group(&"player"):
		if node is Node2D:
			parts.append("P %s %s" % [node.name, _pos(node)])
			if node is Player:
				var p := node as Player
				parts.append("st=%.5f/%s phys=%s shoot=%s vis=%s" % [p.shoot_timer.time_left, p.shoot_timer.is_stopped(), p.is_physics_processing(), Input.is_action_pressed("UI_Shoot"), p.visible])
	parts.append("score=%d" % Replay._last_score)
	for group in [&"enemy", &"enemy_bullet", &"player_shot", &"score_item", &"power_up_item"]:
		var nodes := tree.get_nodes_in_group(group)
		var h := 0
		for node in nodes:
			if node is Node2D:
				var p := (node as Node2D).global_position
				h = hash([h, roundi(p.x * 10.0), roundi(p.y * 10.0)])
		parts.append("%s=%d/%d" % [group, nodes.size(), h])
	for node in tree.get_nodes_in_group(&"enemy"):
		if node is Node2D:
			parts.append("E %s %s" % [node.name, _pos(node)])
	_file.store_line(" | ".join(parts))
	if limit > 0 and Replay.current_frame() >= limit:
		if _run >= 1:
			get_tree().quit()
		else:
			Replay._end_playback() # 次の再生へ

func _pos(node : Node2D) -> String:
	return "%.2f,%.2f" % [node.global_position.x, node.global_position.y]
