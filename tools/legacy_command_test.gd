extends Node
## 開発用: 機体選択の隠しコマンド ↑↑↓↓←→←→BA(旧難易度)を確かめる。
##   godot --headless --path . res://tools/legacy_command_test.tscn
## 1. NORMAL でコマンドを入れると旧 NORMAL になり、難易度は NORMAL のまま、画面は機体の選択に戻らない
## 2. 機体の選択に戻ると、旧難易度は消える
## 3. EASY でも(← が端で止まっても)、入れ始めた EASY のまま
var _select : ShipSelect
var _queue : Array = []
var _wait := 0
var _fails := 0

func _ready() -> void:
	DebugTools.used = true
	RunConfig.difficulty = 1
	_select = (load("res://GameScene/Select/ship_select.tscn") as PackedScene).instantiate()
	add_child(_select)
	_queue = [["wait", 90], ["press", "UI_Shoot"], ["wait", 10]]
	_queue += _command()
	_queue += [["check", "NORMAL 旧", 1, true, ShipSelect.Step.DIFFICULTY], ["press", "UI_Ignite"], ["wait", 5],
		["check", "戻ると消える", 1, false, ShipSelect.Step.SHIP], ["press", "UI_Shoot"], ["wait", 5],
		["press", "UI_Left"], ["wait", 3], ["check", "EASY", 0, false, ShipSelect.Step.DIFFICULTY]]
	_queue += _command()
	_queue += [["check", "EASY 旧", 0, true, ShipSelect.Step.DIFFICULTY], ["done"]]

func _command() -> Array:
	var list := []
	for a in ["UI_Forward", "UI_Forward", "UI_Back", "UI_Back", "UI_Left", "UI_Right", "UI_Left", "UI_Right", "UI_Ignite", "UI_Shoot"]:
		list += [["press", a], ["wait", 3]]
	return list

var _held := ""

func _process(_delta : float) -> void:
	if _held != "":
		Input.action_release(_held)
		_held = ""
	if _wait > 0:
		_wait -= 1
		return
	if _queue.is_empty():
		return
	var step : Array = _queue.pop_front()
	match step[0]:
		"wait":
			_wait = step[1]
		"press":
			Input.action_press(step[1])
			_held = step[1]
		"check":
			var ok : bool = _select._difficulty == step[2] and _select._legacy == step[3] and _select._step == step[4]
			if not ok:
				_fails += 1
			print("%s %s: difficulty=%d legacy=%s step=%d board=%s" % ["OK" if ok else "NG", step[1], _select._difficulty,
				_select._legacy, _select._step, _select._desc_title.text])
		"done":
			print("LEGACY_TEST %s" % ("PASS" if _fails == 0 else "FAIL %d" % _fails))
			get_tree().quit()
