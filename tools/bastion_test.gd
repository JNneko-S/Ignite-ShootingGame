extends Node
## 開発用: BASTION の低速移動ミサイルと、長押しイグナイト中のショットのレベルを確かめる。
##   godot --headless --path . --fixed-fps 60 res://tools/bastion_test.tscn
var keeper := false
var _t := 0.0
var _step := 0
var _before := 0

func _ready() -> void:
	if keeper:
		return
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.ship = load("res://Resources/Ships/bastion.tres")
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred("res://stage1.tscn")

func _physics_process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.start_invincibility(1.0)
	if _t > 60.0:
		print("BASTION TEST TIMEOUT")
		get_tree().quit()
		return
	if p == null or not p is BastionPlayer or not p.is_physics_processing() or p.has_meta("camera_frozen"):
		return
	var b := p as BastionPlayer
	var gm := get_tree().get_first_node_in_group("game_manager")
	if gm == null:
		gm = get_tree().current_scene.find_children("*", "GameManager", true, false).front() if not get_tree().current_scene.find_children("*", "GameManager", true, false).is_empty() else null
	match _step:
		0:
			if _t < 8.0:
				return
			while b.options.size() < 2:
				b.add_option()
			Input.action_press("UI_Focus")
			Input.action_press("UI_Shoot")
			Input.action_press("UI_Left")
			_step = 1
			_t = 8.0
		1:
			if _t < 9.5:
				return
			var missiles := 0
			var right := 0
			for n in get_tree().current_scene.get_children():
				if n is Bullet and n.has_node("Tail") or (n is Bullet and n.get_child_count() > 0 and n.get_child(n.get_child_count() - 1).get_script() == b._MissileTail):
					missiles += 1
					if n.direction.x > 0.0 and n.direction.y < 0.0:
						right += 1
			print("MISSILES in flight: %d, up-right: %d (options=%d)" % [missiles, right, b.options.size()])
			Input.action_release("UI_Left")
			Input.action_release("UI_Focus")
			if gm:
				gm.refill_ignite(3)
			_step = 2
		2:
			if _t < 10.0:
				return
			print("before ignite: gauge level=%d shot_level=%d" % [b.shot_look_level, b.shot_level()])
			_before = b.shot_look_level
			b.ignite_requested.emit(true)
			_step = 3
		3:
			if _t < 10.5:
				return
			print("during long-press ignite: igniting=%s gauge level=%d ignite_shot_level=%d shot_level=%d" % [
				b.is_igniting, b.shot_look_level, b.ignite_shot_level, b.shot_level()])
			for lv in 6:
				var per_second : float = b._at(b.pellet_bursts, lv, 1) / b._at(b.pellet_intervals, lv, 0.2)
				print("Lv%d ignite shotgun DPS = %.0f" % [lv, b._volley_damage(lv) * per_second])
			print("BASTION TEST %s" % ("OK" if b.is_igniting and _before >= 1 and b.shot_level() == _before and b.shot_look_level < _before else "NG"))
			Input.action_release("UI_Shoot")
			get_tree().quit()
