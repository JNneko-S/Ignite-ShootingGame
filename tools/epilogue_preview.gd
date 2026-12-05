extends Node
## 開発用: スタッフロールのあとの、ひと幕(EndingEpilogue)を出して、決めた時刻の画面を PNG に保存する。
##   godot --path . res://tools/epilogue_preview.tscn -- [1 = 一周目の匂わせ / 2 = Bエンドの匂わせ / 3 = HARD への誘い] [保存先のフォルダ] [明かす数] [1 = 一周目の匂わせも添える]
## 画面のない実行(--headless)では、保存はせず、演出が最後まで進んで、発射ボタン2回でタイトルへ進めるかだけを確かめる
var _node : EndingEpilogue
var _t := 0.0
var _dir := ""
var _shots := [2.6, 5.2, 7.0, 8.5]
var _headless := false
var _phase := 0

func _ready() -> void:
	DebugTools.used = true
	var args := OS.get_cmdline_user_args()
	_headless = DisplayServer.get_name() == "headless"
	_dir = args[1] if args.size() > 1 else ""
	_node = EndingEpilogue.new()
	_node.kind = int(args[0]) if args.size() > 0 else 2
	_node.conditions.assign(["イグナイトを全開放する (この周で8回以上)", "被弾を3回以下に抑える (この周)", "一周目をノーミスで進む",
		"ショットだけでステージを2つ越える", "隠されたステージを通る", "イグナイトでボスを2体以上倒す (この周)",
		"ポーズの RETRY を使わない"])
	_node.met.assign([true, false, true, false, false, true, true])
	_node.with_loop_hint = args.size() > 3 and args[3] == "1"
	_node.revealed = int(args[2]) if args.size() > 2 else 3
	_node.skippable = true
	_node.next_scene = "res://tools/epilogue_preview_done.tscn"
	add_child(_node)

func _process(delta : float) -> void:
	_t += delta
	if not _headless and not _shots.is_empty() and _t >= _shots[0]:
		var at : float = _shots.pop_front()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/epilogue_%d_%.1f.png" % [_dir, _node.kind, at])
		if _shots.is_empty():
			get_tree().quit()
	if _headless:
		# 0.5 秒で1回目(飛ばす)、少しあとに2回目(タイトルへ)
		if _phase == 0 and _t > 0.5:
			Input.action_press("UI_Shoot")
			_phase = 1
		elif _phase == 1:
			Input.action_release("UI_Shoot")
			print("SKIPPED t=%.2f leaving=%s" % [_node._t, _node._leaving])
			_phase = 2
		elif _phase == 2 and _t > 1.0:
			Input.action_press("UI_Shoot")
			_phase = 3
		elif _phase == 3:
			Input.action_release("UI_Shoot")
			print("SECOND press leaving=%s" % _node._leaving)
			_phase = 4
		elif _t > 4.0:
			print("DONE scene=%s" % get_tree().current_scene.scene_file_path)
			get_tree().quit()
