extends Node
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var loop := int(args[0])
	var start := float(args[1])
	var shots := args[2].split(",")
	get_parent().remove_child(self)
	get_tree().root.add_child(self)
	RunConfig.difficulty = 1
	RunConfig.loop = loop
	DebugTools.used = true
	DebugTools.skip_intro_once = true
	DebugTools.pending_start_time = start
	get_tree().change_scene_to_file("res://stage1.tscn")
	var i := 0
	while i < shots.size():
		await get_tree().physics_frame
		var player := get_tree().get_first_node_in_group("player") as Player
		if player:
			player.invincibility.start(999.0)
		var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
		if runner == null:
			continue
		if runner.stage_time >= float(shots[i]):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://tools/_tmp/l%d_%s.png" % [loop, shots[i]])
			var names := {}
			for e in get_tree().get_nodes_in_group("enemy"):
				var k := (e as Node).scene_file_path.get_file()
				names[k] = names.get(k, 0) + 1
			print("DBG loop=", loop, " t=", shots[i], " ", names)
			i += 1
	get_tree().quit()
