extends Node2D
## 開発用: ANOTHER の 1面の中ボスの後半で、オロチ弾が砲台の口から出るかを見る(窓つきで動かす)
##   godot --path . res://tools/orochi_test.tscn -- --keep-window 出力の接頭辞(絶対パス)
const BOSS := preload("res://GameScene/Enemy/Zako/midboss_big_enm.tscn")
var _t := 0.0
var _prefix := ""
var _shots := [2.5, 3.5, 4.5]
var _boss : Enemy
func _ready() -> void:
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	_prefix = str(a[0]) if a.size() > 0 else ""
	DebugTools.used = true
	HazardRank.active = true
	RunConfig.has_selection = true
	RunConfig.difficulty = 3
	var cam := Camera2D.new()
	cam.position = Vector2(224, 300)
	add_child(cam)
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.32, 0.28)
	bg.size = Vector2(448, 600)
	bg.z_index = -10
	add_child(bg)
	var player : Player = load("res://player.tscn").instantiate()
	add_child(player)
	player.global_position = Vector2(224, 520)
	_boss = BOSS.instantiate()
	_boss.get_node("MapAnchor").queue_free()
	_boss.position = Vector2(224, 180)
	add_child(_boss)
func _physics_process(delta : float) -> void:
	_t += delta
	var gm_player := get_tree().get_first_node_in_group("player") as Player
	if gm_player:
		gm_player.start_invincibility(1.0)
	if _t > 0.5 and is_instance_valid(_boss) and _boss.hp_component.hp > _boss.hp_component.max_hp * 0.45:
		_boss.hp_component.hp = int(_boss.hp_component.max_hp * 0.45)
		_boss.hp_component.hp_changed.emit()
	if not _shots.is_empty() and _t >= _shots[0]:
		var img := get_viewport().get_texture().get_image()
		if img and _prefix != "":
			img.save_png("%s_%.1f.png" % [_prefix, _shots[0]])
		_shots.remove_at(0)
		if _shots.is_empty():
			var orbs := 0
			for b in get_tree().get_nodes_in_group("enemy_bullet"):
				if b.scene_file_path.contains("Black_Orb"):
					orbs += 1
			print("[orochi] orbs=%d" % orbs)
			get_tree().quit()
