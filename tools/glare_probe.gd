extends Node
## 開発用: 弾が多い場面でイグナイトを使い、画面の明るさ(平均の輝度、白飛びした画素の割合)と、光の出どころの数を測る。ウィンドウで動かす(描画が要る)
##   godot --path . res://tools/glare_probe.tscn -- <ステージ> <難易度> <開始秒> <機体> <レベル> <何秒後に出すか> <計る秒数> <間隔> <出力フォルダ> <名前> [フラッシュ%] [動き]
## 動き: 書かなければ左右に速く動く / slow … 低速で左右に動く / still … 止まったまま。
##       後ろに 0 を付けると(slow0・still0)、ゆっくりのときの大きな円を使わない(大きな円の眩しさを比べるとき)
## 自機は無敵。出したあとは、左右に動いて(跡の火を置いて)弾を返し続ける。間隔ごとに画面を保存して、輝度を表示する。
var keeper := false
var _t := 0.0
var _at := 2.0
var _dur := 6.0
var _step := 0.25
var _next := 0.0
var _level := 5
var _out := ""
var _tag := "glare"
var _way := ""
var _fired := false
var _lum : Array[float] = []
var _blown : Array[float] = []
var _lit : Array[int] = []

func _ready() -> void:
	if keeper:
		return
	var a := OS.get_cmdline_user_args()
	DebugTools.used = true
	RunConfig.has_selection = true
	RunConfig.difficulty = int(a[1])
	RunConfig.ship = load("res://Resources/Ships/%s.tres" % a[3])
	DebugTools.pending_start_time = float(a[2])
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	if a.size() > 10:
		GameSettings.flash_percent = int(a[10]) # 設定のフラッシュの明るさ(保存はしない)
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	w.set("_level", int(a[4]))
	w.set("_at", float(a[5]))
	w.set("_dur", float(a[6]))
	w.set("_step", float(a[7]))
	w.set("_out", str(a[8]))
	w.set("_tag", str(a[9]))
	w.set("_way", str(a[11]) if a.size() > 11 else "")
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred("res://stage%d.tscn" % int(a[0]))

func _physics_process(delta : float) -> void:
	if not keeper:
		return
	var gm := get_tree().current_scene as GameManager
	if gm == null or not is_instance_valid(gm.player):
		return
	_t += delta
	gm.player.start_invincibility(1.0)
	Input.action_press("UI_Shoot")
	if _way.begins_with("slow"):
		Input.action_press("UI_Focus")
	if _fired and not _way.begins_with("still"):
		var left := int((_t - _at) / 0.6) % 2 == 0 # 0.6 秒ごとに、左右へ動く(跡の火が弾を返す)
		if left:
			Input.action_press("UI_Left")
			Input.action_release("UI_Right")
		else:
			Input.action_press("UI_Right")
			Input.action_release("UI_Left")
	if not _fired and _t >= _at:
		_fired = true
		if _way.ends_with("0"):
			gm.burn_slow_radius = [0.0]
		gm.refill_ignite(_level)
		gm._on_ignite_requested(true)
		_next = _t
	if _fired and _t >= _next and _t <= _at + _dur:
		_measure(gm)
		_next += _step
	if _t > _at + _dur + 0.5:
		var n := _lum.size()
		var sl := 0.0
		var sb := 0.0
		var peak := 0.0
		for i in n:
			sl += _lum[i]
			sb += _blown[i]
			peak = maxf(peak, _lum[i])
		print("GLARE %s samples=%d 輝度の平均=%.3f 輝度の最大=%.3f 白飛びの平均=%.1f%% 光の出どころの最大=%d" % [_tag, n, sl / maxf(n, 1), peak, 100.0 * sb / maxf(n, 1), _lit.max() if n > 0 else 0])
		get_tree().quit()

func _measure(gm : GameManager) -> void:
	var img := get_viewport().get_texture().get_image()
	if _out != "":
		img.save_png("%s/%s_%05.2f.png" % [_out, _tag, _t - _at])
	img.resize(160, 120, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	var blown := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum += l
			if l > 0.9:
				blown += 1
	var px := float(img.get_width() * img.get_height())
	_lum.append(sum / px)
	_blown.append(float(blown) / px)
	var script : Script = MirrorFx
	var lit = script.get("_lit")
	_lit.append(int(lit) if lit != null else 0)
	print("  t=%.2f 輝度=%.3f 白飛び=%.1f%% 光=%s 弾=%d" % [_t - _at, _lum[-1], 100.0 * _blown[-1], str(lit), get_tree().get_node_count_in_group(&"enemy_bullet")])
