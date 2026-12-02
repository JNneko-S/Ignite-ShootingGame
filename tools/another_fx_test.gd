extends Node2D
## 開発用: ANOTHER の演出(黒い雲・Union のささやき)の確認。窓つきで動かす
##   godot --path . res://tools/another_fx_test.tscn -- --keep-window 出力の接頭辞(絶対パス)
func _ready() -> void:
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	var prefix := str(a[0]) if a.size() > 0 else ""
	DebugTools.used = true
	HazardRank.active = true
	var cam := Camera2D.new()
	cam.position = Vector2(224, 300)
	add_child(cam)
	var bg := ColorRect.new()
	bg.color = Color(0.55, 0.7, 0.9)
	bg.size = Vector2(448, 600)
	bg.z_index = -10
	add_child(bg)
	var cloud := CloudOverlay.new()
	add_child(cloud)
	cloud.cover()
	await get_tree().create_timer(1.0).timeout
	_shot(prefix + "_cover.png")
	cloud.dissolve(2.0)
	await get_tree().create_timer(1.0).timeout
	_shot(prefix + "_dissolve.png")
	UnionWhisper.whisper(get_tree())
	await get_tree().create_timer(UnionWhisper.DELAY + 0.4).timeout
	var playing := false
	for c in get_children():
		if c is AudioStreamPlayer and c.playing:
			playing = true
	print("[fx] whisper_playing=%s bus=%s" % [playing, AudioServer.get_bus_index(UnionWhisper.BUS) >= 0])
	get_tree().quit()
func _shot(path : String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img and path != "_cover.png":
		img.save_png(path)
