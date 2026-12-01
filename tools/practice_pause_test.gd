extends Node
## 開発用: プラクティスのポーズ画面(RESUME / RETRY / MISSION LIST)と、一覧へ戻ったときのスクロール位置を確かめる。
## 記録は user://practice_test.cfg に書く。
##   godot --headless --path . --fixed-fps 60 res://tools/practice_pause_test.tscn
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
const _Records := preload("res://Component/Practice/practice_records.gd")
const _Run := preload("res://Component/Practice/practice_run.gd")

var keeper := false
var _step := 0
var _t := 0.0
var _mission : Dictionary

func _ready() -> void:
	if keeper:
		return
	DebugTools.used = true
	DebugTools.unlocked = true
	_Records.path_override = "user://practice_test.cfg"
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	get_tree().root.add_child.call_deferred(w)

func _physics_process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	if _t > 90.0:
		print("PAUSE TEST TIMEOUT step=%d" % _step)
		get_tree().quit()
		return
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene else ""
	match _step:
		0:
			# 一覧の後ろのほうのミッション(STAGE 4 の HARD)を選んでいたことにする
			var list : Array = _Catalog.build(2, 1)[3]["missions"].filter(func(m) -> bool: return m["kind"] != "union")
			_mission = list[list.size() - 2]
			_Run.last_stage = 3 # 一覧で始めたときと同じく、選んでいた所を覚えておく
			_Run.last_difficulty = 2
			_Run.last_loop = 1
			_Run.begin(get_tree(), _mission, 0, false, null, 30.0)
			_step = 1
		1:
			var menu := _pause_menu()
			if path.contains("stage") and menu and is_instance_valid(menu.player) and _t > 8.0:
				menu._open_menu()
				var texts := []
				for item in menu._items:
					if item.visible:
						texts.append(item.text)
				print("PAUSE ITEMS: %s" % ", ".join(texts))
				menu._index = 1
				menu._decide() # RETRY
				_step = 2
				_t = 0.0
		2:
			# やり直し: もう一度ステージが読み込まれ、同じミッション・同じ秒数のまま
			var menu := _pause_menu()
			if path.contains("stage") and menu and is_instance_valid(menu.player) and _t > 6.0:
				print("RETRY: active=%s key=%s duration=%.0f" % [_Run.active, _Run.mission.get("key", ""), _Run.duration])
				menu._open_menu()
				menu._index = 2
				menu._decide() # MISSION LIST
				_step = 3
				_t = 0.0
		3:
			if path.contains("practice_menu") and _t > 3.0:
				var m := scene
				var row : Control = m._rows[m._cursor - 1]
				var center : float = row.position.y + row.size.y * 0.5 - m._scroll.scroll_vertical
				print("MENU: cursor=%d/%d key_match=%s scroll=%d row_center_in_view=%.0f view_h=%.0f" % [
					m._cursor, m._rows.size(), m._entries[m._cursor - 1]["key"] == _mission["key"],
					m._scroll.scroll_vertical, center, m._scroll.size.y])
				var ok : bool = m._entries[m._cursor - 1]["key"] == _mission["key"] and absf(center - m._scroll.size.y * 0.5) < 30.0
				print("PAUSE TEST %s" % ("OK" if ok else "NG"))
				get_tree().quit()

func _pause_menu() -> PauseMenu:
	for n in get_tree().root.find_children("*", "PauseMenu", true, false):
		return n
	return null
