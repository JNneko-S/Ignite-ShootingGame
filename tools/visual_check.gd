extends Node
## 開発用: 見た目の確認。画面を撮って、スクラッチの PNG に書く(ウィンドウありで動かす)。
##   godot --path . res://tools/visual_check.tscn -- <出力フォルダ>
##   1. プラクティス: 始める前の設定(弾幕の下見つき)
##   2. レートの段階が上がった演出
##   3. ステージ: IGNITE の表示・MAXイグナイトの HOLD・BASTION のミサイル・カウンター弾・超巨大弾の凝縮
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
var keeper := false
var _out := ""
var _t := 0.0
var _step := 0
var _shooter : EnemyShooter
var _preview : MissionPreview

func _ready() -> void:
	if keeper:
		return
	DebugTools.used = true
	DebugTools.unlocked = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	var args := Array(OS.get_cmdline_user_args())
	w.set("_out", args[0] if not args.is_empty() else "user://")
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred("res://GameScene/Practice/practice_menu.tscn")

func _shot(name : String) -> void:
	get_viewport().get_texture().get_image().save_png(_out + "/" + name + ".png")
	print("SHOT " + name)

func _physics_process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	var scene := get_tree().current_scene
	match _step:
		0:
			if _t > 1.5 and scene and scene.scene_file_path.contains("practice_menu"):
				# HARD の STAGE 2 のボスの攻撃を選んで、始める前の設定を開く
				scene._mode = 2
				scene._stage = 1
				scene._refresh()
				for i in scene._entries.size():
					if scene._entries[i]["kind"] == "boss":
						scene._cursor = i + 1
						break
				scene._update_cursor()
				scene._open_options()
				_step = 1
				_t = 0.0
		1:
			if _t > 3.0:
				_shot("practice_preview")
				RateTierUp.play(get_tree(), "PRACTICE RATE", 8.95, 9.21, false)
				_step = 2
				_t = 0.0
		2:
			if _t > 1.6:
				_shot("tier_up")
				RunConfig.has_selection = true
				RunConfig.ship = load("res://Resources/Ships/bastion.tres")
				RunConfig.difficulty = 2
				SceneSwitcher.change("res://stage1.tscn")
				_step = 3
				_t = 0.0
		3:
			var p := get_tree().get_first_node_in_group("player") as Player
			if p and _t > 9.0 and p.is_physics_processing():
				p.start_invincibility(60.0)
				while p.options.size() < 4:
					p.add_option()
				var gm : Node = scene if scene is GameManager else scene.find_children("*", "GameManager", true, false).front()
				gm.refill_ignite(4)
				Input.action_press("UI_Shoot")
				Input.action_press("UI_Focus")
				_step = 4
				_t = 0.0
		4:
			if _t > 1.0:
				_shot("ignite_ui_lv4_missiles")
				Input.action_release("UI_Focus")
				var p := get_tree().get_first_node_in_group("player") as Player
				p.ignite_requested.emit(true)
				_step = 5
				_t = 0.0
		5:
			if _t > 1.2:
				_shot("max_ignite_hold")
				Input.action_release("UI_Shoot")
				# 超巨大弾(カウンター弾): 下見と同じ仕組みで、画面いっぱいに撃たせる
				var layer := CanvasLayer.new()
				layer.layer = 50
				get_tree().root.add_child(layer)
				_preview = MissionPreview.new()
				_preview.size = Vector2(336, 448)
				layer.add_child(_preview)
				for m in _Catalog.build(1, 1)[3]["missions"]:
					if m["kind"] == "spell" and str(m["spell"]).contains("Giga"):
						_preview.show_mission(m)
				_step = 6
				_t = 0.0
		6:
			for b in _preview._world.get_children():
				if b is EnemyBullet and b._condensing and _step == 6:
					_step = 7
					_t = 0.0
			if _step == 6 and is_equal_approx(snappedf(_t, 1.0/60.0), 2.5):
				_shot("counter")
			if _t > 14.0:
				print("NO CONDENSE SEEN")
				get_tree().quit()
		7:
			if _t > 0.25 and _step == 7:
				_shot("giga_condense")
				_step = 8
				_t = 0.0
		8:
			if _t > 0.4:
				_shot("giga_burst")
				print("VISUAL DONE")
				get_tree().quit()
