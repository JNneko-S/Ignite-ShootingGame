extends Node
## 開発用: デバッグ用の F1 → K で、Sea Ice(隠しステージ)へ進めるかを確かめる
var keeper := false
var _t := 0.0
var _step := 0
func _ready() -> void:
	if keeper:
		return
	DebugTools.used = true
	DebugTools.unlocked = true
	RunConfig.has_selection = true
	RunConfig.difficulty = 2
	RunConfig.ship = load("res://Resources/Ships/phoenix.tres")
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	get_tree().root.add_child.call_deferred(w)
	SceneSwitcher.change.call_deferred("res://stage3.tscn")
func _key(code : Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
func _physics_process(delta : float) -> void:
	if not keeper:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	_t += delta
	if _step == 0 and _t > 3.0:
		_step = 1
		_key(KEY_F1)
	elif _step == 1 and _t > 3.3:
		_step = 2
		_key(KEY_K)
	elif _step == 2 and _t > 9.0:
		print("[jump] scene=", scene.scene_file_path)
		get_tree().quit()
