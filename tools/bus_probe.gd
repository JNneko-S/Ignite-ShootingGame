extends Node
## 開発用: 音の再生ノードが、どのバス(BGM / SFX / Master)で鳴っているかを出す。タイトルを開いて調べる
##   godot --headless --path . res://tools/bus_probe.tscn
var keeper := false
var _t := 0.0
func _ready() -> void:
	if keeper:
		return
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	get_tree().root.add_child.call_deferred(w)
	get_tree().change_scene_to_file.call_deferred("res://title.tscn")
func _process(delta : float) -> void:
	if not keeper:
		return
	_t += delta
	if _t > 2.0:
		for n in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
			var p := n as AudioStreamPlayer
			if p.playing or String(p.name).to_lower().contains("music"):
				print("BUS %s  bus=%s playing=%s vol=%.1f" % [p.get_path(), p.bus, p.playing, p.volume_db])
		for v in [8, 3, 0]:
			GameSettings.bgm_volume = v
			GameSettings.apply_audio()
			var i := AudioServer.get_bus_index(&"BGM")
			print("BGM steps=%d -> bus index=%d db=%.1f mute=%s send=%s" % [v, i, AudioServer.get_bus_volume_db(i), AudioServer.is_bus_mute(i), AudioServer.get_bus_send(i)])
		for i in AudioServer.bus_count:
			print("BUSLIST %d %s send=%s db=%.1f" % [i, AudioServer.get_bus_name(i), AudioServer.get_bus_send(i), AudioServer.get_bus_volume_db(i)])
		get_tree().quit()
