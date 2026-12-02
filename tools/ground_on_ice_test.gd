extends Node
## 開発用: Sea Ice Stage で、地上の敵(戦車・砲台)が、島の氷の上から出ないかを、時間を進めて数える(頭なしで動く)
var keeper := false
var _t := 0.0
var _max_water := 0
var _samples := 0
func _ready() -> void:
	if keeper:
		return
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = 2
	RunConfig.ship = load("res://Resources/Ships/phoenix.tres")
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred("res://stage_sea_ice.tscn")
func _physics_process(delta : float) -> void:
	if not keeper:
		return
	var gm := get_tree().current_scene as GameManager
	if gm == null or not is_instance_valid(gm.player):
		return
	if _t == 0.0:
		Engine.time_scale = 6.0
	_t += delta
	gm.player.start_invincibility(1.0)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and e.is_midboss and e.hp_component.hp > 1:
			e.hp_component.hp = 1 # 中ボスは、すぐ倒して、後半(嵐)まで進める
	var sea := SeaIceGround.of(gm)
	if sea == null:
		return
	var in_water := 0
	for node in get_tree().get_nodes_in_group("ground_unit"):
		var enemy := node.get_parent() as Enemy
		if enemy == null or enemy._is_dead:
			continue
		var view := CameraView.visible_rect(enemy)
		if not view.grow(30.0).has_point(enemy.global_position):
			continue # 画面の外(出てくる前)は、数えない
		_samples += 1
		if sea.is_water(enemy.global_position):
			in_water += 1
	_max_water = maxi(_max_water, in_water)
	if _t >= 190.0:
		print("[ice] 地上の敵が画面の中で水の上にいた最大数=%d (調べた回数 %d)" % [_max_water, _samples])
		get_tree().quit()
