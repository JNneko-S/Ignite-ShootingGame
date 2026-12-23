extends Node
## 開発用: ステージの CPU の重さ(物理フレームの処理時間)を、弾を C++ にした時(ふだん)としない時(--no-cpp-bullets)で比べる。描画は計らない
##   godot --headless --path . --fixed-fps 60 res://tools/bullet_perf.tscn -- <stage番号> <難易度> <開始秒> <計る秒> [--no-cpp-bullets]
## 1 フレームごとに Performance の TIME_PHYSICS_PROCESS を集めて、平均・中央値・90%・99%・最大(ミリ秒)と、弾の数を出す。
## ヘッドレスでは、画面から出た弾を消す仕組みが動かないので、このツールが代わりに消す(どちらも同じ条件になる)。
## 無敵(1 秒ごとに延ばす)で、やられずに最後まで見る。

var keeper := false
var _t := 0.0
var _process_ms : Array[float] = []
var _bullets_sum := 0
var _server_sum := 0
var _end := 30.0

func _ready() -> void:
	if keeper:
		return
	DebugTools.used = true
	var args := OS.get_cmdline_user_args()
	RunConfig.has_selection = true
	RunConfig.difficulty = int(args[1])
	DebugTools.pending_start_time = float(args[2])
	DebugTools.skip_intro_once = true
	var watcher := Node.new()
	watcher.set_script(get_script())
	watcher.set("keeper", true)
	watcher.set("_end", float(args[3]))
	get_tree().root.add_child.call_deferred(watcher)
	var stage := int(args[0])
	(func() -> void: get_tree().change_scene_to_file("res://stage%d.tscn" % stage)).call_deferred()

func _process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("start_invincibility"):
		p.start_invincibility(1.0)
	_emulate_screen_exit(p)
	if _t < 2.0:
		return
	var ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 # 物理フレームの処理時間(_physics_process と物理)。TIME_PROCESS は、待ち時間を含むので使わない
	_process_ms.append(ms)
	if int(_t * 60.0) % 180 == 0:
		print("  t=%.0f 弾=%d(C++ %d) 敵=%d" % [_t, BulletServerHost.count_in(get_tree()), BulletServerHost.count_in(get_tree()) - get_tree().get_node_count_in_group(&"enemy_bullet"), get_tree().get_node_count_in_group(&"enemy")])
	if int(_t * 60.0) == 1260:
		_dump()
	_bullets_sum += BulletServerHost.count_in(get_tree())
	_server_sum += BulletServerHost.count_in(get_tree()) - get_tree().get_node_count_in_group(&"enemy_bullet")
	if _t >= _end:
		_process_ms.sort()
		var n := _process_ms.size()
		var sum := 0.0
		for v in _process_ms:
			sum += v
		print("BULLET_PERF frames=%d avg=%.2fms median=%.2fms p90=%.2fms p99=%.2fms max=%.2fms 弾の平均=%.0f(うち C++ %.0f)" % [
			n, sum / maxf(n, 1), _process_ms[n / 2], _process_ms[int(n * 0.9)], _process_ms[int(n * 0.99)], _process_ms[n - 1],
			float(_bullets_sum) / maxf(n, 1), float(_server_sum) / maxf(n, 1)])
		get_tree().quit()

## 21 秒時点の、ノードの弾の内訳(シーンごとの数・画面の中の数)
func _dump() -> void:
	var player := get_tree().get_first_node_in_group("player") as CanvasItem
	var view := CameraView.visible_rect(player)
	var hist := {}
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var b := node as Node2D
		var key := b.scene_file_path.get_file()
		var inside := view.has_point(b.global_position)
		var row : Array = hist.get(key, [0, 0])
		row[0] += 1
		row[1] += 1 if inside else 0
		hist[key] = row
		if not inside and int(b.get("source_id") if b.get("source_id") != null else 0) >= 0 and hist.size() < 4 and row[0] <= 4:
			print("    外の例 ", key, " 位置=", b.global_position, " 向き=", b.get("direction"))
	print("  内訳(ノード) 画面=", view)
	var outside := 0
	for at in BulletServerHost.positions_in(get_tree()):
		if not view.has_point(at):
			outside += 1
	print("  C++の弾 全部=%d 画面の外=%d" % [BulletServerHost.positions_in(get_tree()).size(), outside])
	for key in hist:
		print("    %s 全部=%d 画面の中=%d" % [key, hist[key][0], hist[key][1]])

## ヘッドレスでは、画面から出た弾を消す仕組み(VisibleOnScreenNotifier2D)が動かない。ノードの弾が画面の外にたまって、比べられなくなるので、
## 一度画面に入った弾が出たら、このツールが消す(C++ の弾は、C++ 側で同じ決まりで消える)
func _emulate_screen_exit(player : Node) -> void:
	if player == null:
		return
	var view := CameraView.visible_rect(player as CanvasItem).grow(8.0)
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var b := node as Node2D
		if view.has_point(b.global_position):
			b.set_meta(&"perf_seen", true)
		elif b.has_meta(&"perf_seen"):
			b.queue_free()
