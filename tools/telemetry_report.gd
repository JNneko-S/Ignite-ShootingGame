extends SceneTree
## 遊んだ記録(user://telemetry/*.jsonl)の集計。10秒ごとの表を出す。
## 実行: godot --headless --path . --script res://tools/telemetry_report.gd -- ステージ名(例 Stage1Mirror)
## ステージ名を省くと、すべての記録を合わせる。
## 2つめの引数: 構成の版(記録の start の layout)。latest なら、いちばん新しい記録と同じ版だけ集計する(ステージ構成を変えた前の記録を混ぜない)。
## 例: ... -- Stage1Mirror latest

const WINDOW : float = 10.0

func _initialize() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var want_layout := args[1] if args.size() > 1 else ""
	var dir := DirAccess.open("user://telemetry")
	if dir == null:
		print("記録がありません(user://telemetry)")
		quit()
		return
	var rows := {} # 窓の番号 -> {hits, ign, bul_sum, n2_sum, samples, gz, rf, causes}
	var runs := 0
	if want_layout == "latest":
		want_layout = ""
		var names := Array(dir.get_files()).filter(func(n): return n.ends_with(".jsonl") and (filter == "" or n.begins_with(filter)))
		names.sort()
		for i in range(names.size() - 1, -1, -1):
			if _layout_of(names[i]) != "":
				want_layout = _layout_of(names[i])
				break
		if want_layout == "":
			want_layout = "none"
	for name in dir.get_files():
		if not name.ends_with(".jsonl") or (filter != "" and not name.begins_with(filter)):
			continue
		var file := FileAccess.open("user://telemetry/" + name, FileAccess.READ)
		if want_layout != "" and _layout_of(name) != want_layout:
			continue
		runs += 1
		while file and not file.eof_reached():
			var line := file.get_line()
			if line == "":
				continue
			var e = JSON.parse_string(line)
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var w := int(floor(float(e.get("t", 0.0)) / WINDOW))
			if not rows.has(w):
				rows[w] = {"hits": 0, "ign": 0, "bul": 0, "n2": 0, "n": 0, "gz": 0, "rf": 0, "causes": {}}
			var r : Dictionary = rows[w]
			match e.get("k", ""):
				"s":
					r.n += 1; r.bul += int(e.bul); r.n2 += int(e.n2); r.gz += int(e.gz); r.rf += int(e.rf)
				"hit":
					r.hits += 1
					var c := str(e.get("cause", ""))
					r.causes[c] = int(r.causes.get(c, 0)) + 1
				"ign":
					if e.get("on", false):
						r.ign += 1
	print("記録 %d 回ぶん(%s)%s" % [runs, filter if filter != "" else "すべて", " 構成 " + want_layout if want_layout != "" else ""])
	print("時間(秒)  被弾  イグナイト  平均弾数  近い弾(100px)  グレイズ  反射  被弾の原因")
	var keys := rows.keys()
	keys.sort()
	for w in keys:
		var r : Dictionary = rows[w]
		var n := maxi(int(r.n), 1)
		var causes := ", ".join(r.causes.keys().map(func(c): return "%s×%d" % [c if c != "" else "?", r.causes[c]]))
		print("%3d-%3d   %4d  %9d  %8.1f  %12.1f  %8d  %4d  %s" % [w * 10, w * 10 + 10, r.hits, r.ign, float(r.bul) / n, float(r.n2) / n, r.gz, r.rf, causes])
	quit()

## 記録の最初の行(start)にある構成の版。なければ ""
func _layout_of(name : String) -> String:
	var f := FileAccess.open("user://telemetry/" + name, FileAccess.READ)
	if f == null:
		return ""
	var e = JSON.parse_string(f.get_line())
	return str(e.get("layout", "")) if typeof(e) == TYPE_DICTIONARY else ""
