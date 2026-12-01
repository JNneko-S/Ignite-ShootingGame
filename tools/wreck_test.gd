extends Node2D
## 開発用: ステージ1の中ボス(Big_Enm)を倒して、砲台だけ壊れて土台が残るかを見る
##   godot --path . res://tools/wreck_test.tscn -- --keep-window 出力の接頭辞(絶対パス)
const SCENE := preload("res://GameScene/Enemy/Zako/midboss_big_enm.tscn")
var _boss : Enemy
var _t := 0.0
var _shots := [0.5, 1.5, 4.0]
var _prefix := ""

func _ready() -> void:
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	_prefix = str(a[0]) if a.size() > 0 else ""
	var cam := Camera2D.new()
	cam.position = Vector2(224, 300)
	add_child(cam)
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.32, 0.28)
	bg.size = Vector2(448, 600)
	bg.z_index = -10
	add_child(bg)
	_boss = SCENE.instantiate()
	_boss.position = Vector2(224, 220)
	add_child(_boss)

func _process(delta : float) -> void:
	_t += delta
	if _t > 1.0 and is_instance_valid(_boss) and not _boss._is_dead:
		_boss.hp_component.apply_damage(999999)
	if not _shots.is_empty() and _t >= _shots[0]:
		var img := get_viewport().get_texture().get_image()
		if img and _prefix != "":
			img.save_png("%s_%.1f.png" % [_prefix, _shots[0]])
		_shots.remove_at(0)
	if _shots.is_empty():
		var turret := _boss.get_node("Turret") as CanvasItem if is_instance_valid(_boss) else null
		print("[wreck] boss_alive=%s dead=%s turret_visible=%s wreck=%s" % [is_instance_valid(_boss), _boss._is_dead if is_instance_valid(_boss) else "-", turret.visible if turret else "-", _boss.is_wreck() if is_instance_valid(_boss) else "-"])
		get_tree().quit()
