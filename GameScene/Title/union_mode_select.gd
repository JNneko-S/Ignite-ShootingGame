extends Control
class_name UnionModeSelect
## タイトルの UNION モード(裏ボス Union と遭遇した難易度だけ、解禁される)。タイトルの START で ← → を押すと、START → PRACTICE → UNION と変わる。
## 選ぶと: 暗くなり、紫の棘の鎖が降りて左右へ開き、Union の影がオーラと一緒に上から降りてくる(B END...? のときと同じ演出)。
## そこで難易度(遭遇した HARD / ANOTHER)・機体・イグナイトのレベル(Lv0〜5)を選ぶ。
## ショットで挑む: さらに鎖が何本も降りてきて画面をふさぎ、そのまま Union 戦の読み込みを待つ(進み具合を出す)。
##   読み込みが済むと、鎖が全部下へ抜けていき、暗転してから Union 戦が始まる(子機は最大の数)。
## 戻る(Esc / イグナイト): タイトルのメニューへ戻る。降りてくる途中にショットを押すと、演出を飛ばす。
## タイトルの文字や輪より手前に出すため、自分の CanvasLayer の上に置く(make で作る)

signal closed

const _PracticeRun := preload("res://Component/Practice/practice_run.gd")
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
const SHIP_SELECT := "res://GameScene/Select/ship_select.tscn"
const LEVEL_NAMES := ["EASY", "NORMAL", "HARD", "ANOTHER"]
const LEVEL_COLORS := [Color(0.35, 1.0, 0.4), Color(1.0, 0.62, 0.12), Color(1.0, 0.3, 0.25), Color(1.0, 0.13, 0.1)]
## 降りてくる演出の長さ(秒)。過ぎたら選べる
const INTRO_TIME := 4.4
## 挑んでから、鎖が降りきるまでの短い時間(読み込みがすぐ済んでも、これだけは見せる)
const LOAD_MIN_TIME := 1.6
## 鎖が下へ抜けて暗転するまで
const OUT_TIME := 1.5
## 挑んだときに、さらに降りてくる鎖の数
const EXTRA_CHAINS := 7
## 行: 難易度・機体・イグナイト
enum Row { DIFFICULTY, FIGHTER, IGNITE }
const ROW_COUNT := 3

enum USel { CLOSED, INTRO, SELECT, LOAD, OUT, CANCEL }

## 最後に選んだもの(次に開いたとき、同じものを選んでおく)
static var last_difficulty : int = -1
static var last_ignite : int = 0
static var last_ship : ShipData

var _state : USel = USel.CLOSED
var _t : float = 0.0
var _load_t : float = 0.0
var _out_t : float = 0.0
var _levels : Array = []
var _level_index : int = 0
var _ships : Array[ShipData] = []
var _ship_index : int = 0
var _ignite : int = 0
var _row : int = 0
var _shake : float = 0.0
var _cues : Array = []
## 読み込む最終面のシーンと、読み込んだもの(切り替えまで持っておく)
var _scene_path : String = ""
var _packed : PackedScene
var _progress : float = 0.0

var _stage : Control # 揺らすもの(鎖・Union・文字)
var _bg : ColorRect
var _glow : TextureRect # 暗転したあとの背景のグラデーション(下からの紫・Union の後ろの赤紫の光)
var _fade : ColorRect
var _chains : Array = []
var _extra : Array = []
var _union : Node2D
var _panel : SelectPanel # 難易度・機体・イグナイトを選ぶ板(自分で描く)
var _loading : LoadingBar

## タイトルに置く: 一番手前の CanvasLayer と、その上の選択画面
static func make(parent : Node) -> UnionModeSelect:
	var layer := CanvasLayer.new()
	layer.layer = 100
	parent.add_child(layer)
	var select := UnionModeSelect.new()
	layer.add_child(select)
	return select

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

## 開く(タイトルが呼ぶ)。遭遇した難易度がなければ、何もしない
func open() -> void:
	_levels = Achievements.union_mode_levels()
	if _levels.is_empty():
		closed.emit()
		return
	_level_index = maxi(_levels.find(last_difficulty), 0)
	_ships = available_ships()
	var current := last_ship if last_ship else RunConfig.ship
	_ship_index = 0
	for i in _ships.size():
		if current and _ships[i].resource_path == current.resource_path:
			_ship_index = i
	_ignite = last_ignite
	_row = 0
	_build()
	visible = true
	_state = USel.INTRO
	_t = 0.0
	_load_t = 0.0
	_out_t = 0.0
	_cues = [
		[0.75, func() -> void: _clank(0)],
		[1.0, func() -> void: _clank(1)],
		[2.0, func() -> void: _play(EndingEpilogue.BOOM_SOUND, 0.7, -8.0)],
	]
	_apply()

func _build() -> void:
	for child in get_children():
		child.queue_free()
	_chains.clear()
	_extra.clear()
	var view := get_viewport_rect().size
	_bg = ColorRect.new()
	_bg.color = Color(0.0, 0.0, 0.0, 0.0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_glow = TextureRect.new()
	_glow.texture = _backdrop_texture()
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.modulate.a = 0.0
	add_child(_glow)
	var halo := TextureRect.new()
	halo.name = "Halo"
	halo.texture = _halo_texture()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_SCALE
	halo.size = Vector2(view.x * 1.4, view.x * 1.4)
	halo.position = Vector2(view.x * 0.5, 120.0) - halo.size * 0.5
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.add_child(halo)
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_union = EndingEpilogue.make_union_figure(_stage)
	_union.position = Vector2(view.x * 0.5, -140.0)
	for i in 2:
		_chains.append(_new_chain(view))
	_panel = SelectPanel.new()
	_panel.position = Vector2(24.0, 226.0)
	_panel.size = Vector2(view.x - 48.0, 206.0)
	_panel.z_index = 5
	_stage.add_child(_panel)
	for i in EXTRA_CHAINS:
		var chain := _new_chain(view)
		chain.z_index = 6
		_extra.append(chain)
	_loading = LoadingBar.new()
	_loading.position = Vector2(view.x * 0.5 - 90.0, view.y * 0.5 - 22.0)
	_loading.size = Vector2(180.0, 44.0)
	_loading.z_index = 8
	_loading.modulate.a = 0.0
	_stage.add_child(_loading)
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_refresh()

## 背景: 上は闇、下へ向かって深い紫が濃くなる
static func _backdrop_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	gradient.colors = PackedColorArray([Color(0.01, 0.0, 0.02), Color(0.07, 0.0, 0.1), Color(0.2, 0.03, 0.3), Color(0.34, 0.06, 0.38)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	texture.width = 8
	texture.height = 128
	return texture

## Union の後ろの、ぼんやりした赤紫の光(丸く広がって消える)
static func _halo_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	gradient.colors = PackedColorArray([Color(0.6, 0.08, 0.42, 0.75), Color(0.32, 0.04, 0.38, 0.38), Color(0.1, 0.0, 0.15, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture

func _new_chain(view : Vector2) -> EndingEpilogue.SpikeChain:
	var chain := EndingEpilogue.SpikeChain.new()
	chain.z_index = 4
	chain.length = view.y + 60.0
	chain.position = Vector2(-100.0, -chain.length - 40.0)
	_stage.add_child(chain)
	return chain

func _refresh() -> void:
	_panel.levels = _levels
	_panel.level = _levels[_level_index]
	_panel.ship = _ships[_ship_index] if not _ships.is_empty() else null
	_panel.ship_count = _ships.size()
	_panel.ignite = _ignite
	_panel.row = _row
	_panel.queue_redraw()

func _process(delta : float) -> void:
	match _state:
		USel.INTRO:
			_t += delta
			if _pressed(["UI_Ignite", "ui_cancel"]):
				_cancel()
				return
			if _pressed(["UI_Shoot", "ui_accept"]):
				_t = INTRO_TIME # 飛ばす
				_cues.clear()
			if _t >= INTRO_TIME:
				_state = USel.SELECT
		USel.SELECT:
			_t += delta
			_handle_select()
		USel.LOAD:
			_t += delta
			_load_t += delta
			_poll_loading()
			if _packed and _load_t >= LOAD_MIN_TIME:
				_state = USel.OUT
				_out_t = 0.0
				_play(EndingEpilogue.BOOM_SOUND, 0.6, -10.0)
		USel.OUT:
			_t += delta
			_load_t += delta
			_out_t += delta
			if _out_t >= OUT_TIME:
				_start_fight()
				return
		USel.CANCEL:
			pass
		_:
			return
	for cue in _cues.duplicate():
		if _t >= cue[0]:
			_cues.erase(cue)
			(cue[1] as Callable).call()
	_shake = move_toward(_shake, 0.0, delta * 24.0)
	_stage.position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake > 0.0 else Vector2.ZERO
	_apply()

func _handle_select() -> void:
	if _pressed(["UI_Ignite", "ui_cancel"]):
		_cancel()
	elif _pressed(["UI_Forward", "UI_StickUp", "ui_up"]):
		_row = wrapi(_row - 1, 0, ROW_COUNT)
		_beep(1.2)
		_refresh()
	elif _pressed(["UI_Back", "UI_StickDown", "ui_down"]):
		_row = wrapi(_row + 1, 0, ROW_COUNT)
		_beep(1.2)
		_refresh()
	elif _pressed(["UI_Left", "UI_StickLeft", "ui_left"]):
		_change(-1)
	elif _pressed(["UI_Right", "UI_StickRight", "ui_right"]):
		_change(1)
	elif _pressed(["UI_Shoot", "ui_accept"]):
		_decide()

func _change(direction : int) -> void:
	match _row:
		Row.DIFFICULTY:
			if _levels.size() <= 1:
				return
			_level_index = wrapi(_level_index + direction, 0, _levels.size())
		Row.FIGHTER:
			if _ships.size() <= 1:
				return
			_ship_index = wrapi(_ship_index + direction, 0, _ships.size())
		Row.IGNITE:
			var next := clampi(_ignite + direction, IgniteGauge.MIN_LEVEL, IgniteGauge.MAX_LEVEL)
			if next == _ignite:
				return
			_ignite = next
	_beep(1.4)
	_refresh()

## 挑む: さらに鎖が降りてきて画面をふさぎ、そのあいだに最終面を読み込む
func _decide() -> void:
	_state = USel.LOAD
	_load_t = 0.0
	last_difficulty = _levels[_level_index]
	last_ignite = _ignite
	last_ship = _ships[_ship_index] if not _ships.is_empty() else null
	_play(EndingEpilogue.BOOM_SOUND, 0.9, -8.0)
	_clank(0)
	for i in EXTRA_CHAINS:
		_cues.append([_t + 0.12 + i * 0.09, func() -> void: _play(EndingEpilogue.METAL_SOUNDS[i % 2], 0.9 + 0.05 * i, -12.0)])
	_scene_path = str(_Catalog.STAGES[-1]["scene"])
	_packed = null
	_progress = 0.0
	if ResourceLoader.load_threaded_request(_scene_path) != OK:
		_packed = load(_scene_path) as PackedScene # 裏で読めないときは、ここで読む
		_progress = 1.0

func _poll_loading() -> void:
	if _packed:
		return
	var progress := []
	var status := ResourceLoader.load_threaded_get_status(_scene_path, progress)
	if not progress.is_empty():
		_progress = maxf(_progress, float(progress[0]))
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_packed = ResourceLoader.load_threaded_get(_scene_path) as PackedScene
		_progress = 1.0
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_packed = load(_scene_path) as PackedScene
		_progress = 1.0

func _cancel() -> void:
	_state = USel.CANCEL
	_beep(0.8)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	await tween.finished
	visible = false
	modulate.a = 1.0
	_state = USel.CLOSED
	closed.emit()

func _start_fight() -> void:
	_state = USel.CLOSED
	set_process(false)
	start_fight(get_tree(), last_difficulty, last_ignite, last_ship)

## Union 戦を始める(プラクティスの仕組みで、最終面の空の上に Union を呼び出す。倒すか、やられたら、タイトルへ戻る)
static func start_fight(tree : SceneTree, difficulty : int, ignite_level : int, ship : ShipData = null) -> void:
	var stages : Array = _Catalog.STAGES
	var m := {"key": "union_mode_%d" % difficulty, "kind": "union", "full": true,
		"title": "UNION  %s" % LEVEL_NAMES[difficulty], "stage": stages.size(), "scene": stages[-1]["scene"],
		"difficulty": difficulty, "loop": 1, "start_time": 9999.0, "boss_scene": _Catalog.UNION_SCENE,
		"boss_time": -1.0, "boss_name": "UNION", "phase": 0, "ignite_level": ignite_level}
	RunConfig.assist = 0
	_PracticeRun.cut_time = 0.0
	if ship == null:
		var ships := available_ships()
		ship = RunConfig.ship if RunConfig.ship else (ships[0] if not ships.is_empty() else null)
	_PracticeRun.begin(tree, m, 0, false, ship, 0.0)

## 選べる機体(機体の選択画面と同じ並び。隠し機体は解禁してから)
static func available_ships() -> Array[ShipData]:
	var out : Array[ShipData] = []
	var packed := load(SHIP_SELECT) as PackedScene
	var state := packed.get_state() if packed else null
	while state:
		for n in state.get_node_count():
			for p in state.get_node_property_count(n):
				if state.get_node_property_name(n, p) == &"ships":
					for ship in Array(state.get_node_property_value(n, p)):
						if ship and (ship as ShipData).is_available():
							out.append(ship)
					return out
		state = state.get_base_scene_state()
	return out

## 時刻の姿にする(降りてくる → 選ぶ → さらに鎖が降りて読み込む → 鎖が全部下へ抜けて暗転)
func _apply() -> void:
	var view := get_viewport_rect().size
	var t := _t
	_bg.color = Color(0.0, 0.0, 0.0, _ramp(t, 0.0, 0.5))
	# 暗転しきってから、下の紫と Union の後ろの光が、ゆっくり浮かぶ(光は、かすかに脈打つ)
	_glow.modulate.a = _ramp(t, 0.6, 2.2) * (1.0 - 0.6 * _ramp(_out_t, 0.2, 1.0) if _state == USel.OUT else 1.0)
	var halo := _glow.get_node("Halo") as CanvasItem
	halo.modulate.a = _ramp(t, 1.8, 3.6) * (0.8 + 0.2 * sin(t * 1.6))
	var out := _ease_in(_ramp(_out_t, 0.0, 1.0)) if _state == USel.OUT else 0.0
	var fall := out * (view.y + 120.0)
	var loading := _state == USel.LOAD or _state == USel.OUT
	for i in _chains.size():
		var chain : EndingEpilogue.SpikeChain = _chains[i]
		var side := -1.0 if i == 0 else 1.0
		var drop := _ramp(t, 0.45 + i * 0.25, 0.75 + i * 0.25)
		var open := _ease_back(_ramp(t, 1.3, 2.0))
		var x := view.x * 0.5 + side * lerpf(46.0, view.x * 0.5 - 22.0, open)
		chain.position = Vector2(x, lerpf(-chain.length - 20.0, -30.0, drop * drop) + fall)
		chain.sway = sin(t * 1.7 + i * 1.3) * 0.6 * _ramp(t, 1.8, 3.0)
		chain.glow = 0.55 + 0.45 * (1.0 - _ramp(t, 0.8 + i * 0.25, 1.8 + i * 0.25)) + out * 0.5
		chain.queue_redraw()
	# 挑んだあと: 左右の鎖のあいだに、さらに鎖が順に降りてきて、画面をふさぐ
	for j in _extra.size():
		var chain : EndingEpilogue.SpikeChain = _extra[j]
		var drop := _ramp(_load_t, 0.08 + j * 0.09, 0.4 + j * 0.09) if loading else 0.0
		var x := lerpf(58.0, view.x - 58.0, float(j) / maxf(EXTRA_CHAINS - 1, 1))
		chain.position = Vector2(x, lerpf(-chain.length - 40.0, -30.0 - (j % 2) * 8.0, drop * drop) + fall)
		chain.sway = sin(t * 1.9 + j * 0.8) * 0.5
		chain.glow = 0.6 + 0.4 * (1.0 - _ramp(_load_t, 0.3 + j * 0.09, 1.2 + j * 0.09)) + out * 0.5
		chain.visible = loading
		chain.queue_redraw()
	if loading and _load_t < 0.9:
		_shake = maxf(_shake, 2.5 * (1.0 - _load_t / 0.9))
	var descend := 1.0 - pow(1.0 - _ramp(t, 1.8, 4.2), 3.0)
	_union.position = Vector2(view.x * 0.5, lerpf(-140.0, 120.0, descend) + sin(t * 1.3) * 3.0 * _ramp(t, 4.2, 5.0))
	_union.modulate.a = _ramp(t, 1.8, 3.0) * (1.0 - 0.45 * _ramp(_load_t, 0.0, 0.8) if loading else 1.0)
	var ui := _ramp(t, 3.6, 4.4) * (1.0 - _ramp(_load_t, 0.0, 0.3) if loading else 1.0)
	_panel.modulate.a = ui
	_panel.position.y = 226.0 + (1.0 - _ease_back(_ramp(t, 3.6, 4.4))) * 14.0
	_panel.time = t
	_panel.queue_redraw()
	_loading.modulate.a = (_ramp(_load_t, 0.4, 0.7) * (1.0 - _ramp(_out_t, 0.0, 0.3) if _state == USel.OUT else 1.0)) if loading else 0.0
	_loading.progress = _progress
	_loading.time = t
	_loading.queue_redraw()
	_fade.color.a = _ramp(_out_t, 0.8, 1.4) if _state == USel.OUT else 0.0

func _clank(index : int) -> void:
	_play(EndingEpilogue.METAL_SOUNDS[index % 2], 0.8, -6.0)
	_shake = 6.0

func _beep(pitch : float) -> void:
	_play(EndingEpilogue.METAL_SOUNDS[1], pitch, -16.0)

func _play(stream : AudioStream, pitch : float, volume_db : float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.bus = &"SFX"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func _pressed(actions : Array) -> bool:
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false

static func _ramp(t : float, from : float, to : float) -> float:
	return clampf((t - from) / maxf(to - from, 0.001), 0.0, 1.0)

static func _ease_in(x : float) -> float:
	return x * x * x

static func _ease_back(x : float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)


## 読み込みの進み具合: 鎖の向こうの闇に、紫の細い帯と % を出す
class LoadingBar extends Control:
	var progress : float = 0.0
	var time : float = 0.0
	var _shown : float = 0.0

	func _draw() -> void:
		var font : Font = EndingEpilogue.FONT
		_shown = lerpf(_shown, progress, 0.25)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.0, 0.04, 0.88))
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), Color(SelectPanel.PURPLE, 0.7), false, 1.0)
		var label := "AWAKENING"
		var dots := ".".repeat(int(time * 3.0) % 4)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, Vector2(size.x * 0.5 - w * 0.5, 17.0), label + dots, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, SelectPanel.SOFT)
		var bar := Rect2(14.0, 26.0, size.x - 62.0, 6.0)
		draw_rect(bar, Color(SelectPanel.PURPLE, 0.2))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(_shown, 0.0, 1.0), bar.size.y)), SelectPanel.PURPLE)
		draw_rect(bar, Color(SelectPanel.PURPLE, 0.8), false, 1.0)
		var pct := "%d%%" % int(round(clampf(_shown, 0.0, 1.0) * 100.0))
		draw_string(font, Vector2(bar.end.x + 6.0, 33.0), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, SelectPanel.SOFT)


## 難易度・機体・イグナイトを選ぶ板: 闇色の板に紫の二重の縁と四隅の印。選んでいる行に紫の帯と ◆ の印。
## 難易度は札(遭遇した難易度だけ。ほかは ？？？)、機体は小さな絵と名前、イグナイトは 5 つの菱形のゲージで見せる
class SelectPanel extends Control:
	const PURPLE := Color(0.62, 0.18, 1.0)
	const SOFT := Color(0.86, 0.78, 0.95)
	const DIM := Color(0.42, 0.38, 0.48)
	var levels : Array = []
	var level : int = 2
	var ignite : int = 0
	var row : int = 0
	var time : float = 0.0
	var ship : ShipData
	var ship_count : int = 0

	func _draw() -> void:
		var font : Font = EndingEpilogue.FONT
		var rect := Rect2(Vector2.ZERO, size)
		# 板と縁
		draw_rect(rect, Color(0.03, 0.0, 0.06, 0.92))
		draw_rect(rect.grow(-1.0), Color(PURPLE, 0.9), false, 1.5)
		draw_rect(rect.grow(-5.0), Color(PURPLE, 0.3), false, 1.0)
		for point in [Vector2(1, 1), Vector2(size.x - 1, 1), Vector2(size.x - 1, size.y - 1), Vector2(1, size.y - 1)]:
			var sx := 1.0 if point.x < size.x * 0.5 else -1.0
			var sy := 1.0 if point.y < size.y * 0.5 else -1.0
			draw_line(point, point + Vector2(12.0 * sx, 0.0), PURPLE, 3.0)
			draw_line(point, point + Vector2(0.0, 12.0 * sy), PURPLE, 3.0)
		# 見出し
		var glow := 0.5 + 0.5 * sin(time * 2.2)
		_text(font, "UNION", 22, Vector2(size.x * 0.5, 30.0), Color(PURPLE, 0.35 + 0.25 * glow), true, Vector2(0, 1))
		_text(font, "UNION", 22, Vector2(size.x * 0.5, 29.0), Color(0.82, 0.5, 1.0), true)
		_text(font, "― 共鳴する影と、もう一度 ―", 9, Vector2(size.x * 0.5, 44.0), DIM, true)
		# 選んでいる行の帯と印
		var row_y := [70.0, 106.0, 142.0]
		var bar := Rect2(10.0, row_y[row] - 15.0, size.x - 20.0, 30.0)
		draw_rect(bar, Color(PURPLE, 0.22))
		draw_line(bar.position, Vector2(bar.end.x, bar.position.y), Color(PURPLE, 0.6), 1.0)
		draw_line(Vector2(bar.position.x, bar.end.y), bar.end, Color(PURPLE, 0.6), 1.0)
		_diamond(Vector2(20.0 + sin(time * 6.0) * 1.5, row_y[row]), 4.0, PURPLE, true)
		# 難易度: 札
		_text(font, "DIFFICULTY", 10, Vector2(30.0, row_y[0] + 4.0), SOFT if row == 0 else DIM, false)
		var names := {2: "HARD", 3: "ANOTHER"}
		var x := 128.0
		for d in [2, 3]:
			var known : bool = d in levels
			var label : String = names[d] if known else "？？？"
			var w := 70.0 if d == 3 else 54.0
			var plate := Rect2(x, row_y[0] - 10.0, w, 20.0)
			var color : Color = UnionModeSelect.LEVEL_COLORS[d]
			if known and d == level:
				draw_rect(plate, color)
				_text(font, label, 11, plate.get_center() + Vector2(0, 4.0), Color.WHITE, true)
			else:
				draw_rect(plate, Color(color if known else DIM, 0.8), false, 1.0)
				_text(font, label, 11, plate.get_center() + Vector2(0, 4.0), Color(color, 0.8) if known else DIM, true)
			x += w + 8.0
		# 機体: 小さな絵と名前(左右で変える)
		_text(font, "FIGHTER", 10, Vector2(30.0, row_y[1] + 4.0), SOFT if row == 1 else DIM, false)
		if ship:
			var arrows := Color(SOFT, 0.9 if row == 1 and ship_count > 1 else 0.3)
			_text(font, "<", 12, Vector2(130.0, row_y[1] + 5.0), arrows, true)
			_text(font, ">", 12, Vector2(size.x - 22.0, row_y[1] + 5.0), arrows, true)
			if ship.texture:
				var frames := maxi(ship.hframes, 1)
				var frame_w := ship.texture.get_width() / float(frames)
				var src := Rect2(frame_w * ship.frame, 0.0, frame_w, ship.texture.get_height())
				var h := 24.0
				var w := h * frame_w / maxf(src.size.y, 1.0)
				draw_texture_rect_region(ship.texture, Rect2(Vector2(150.0, row_y[1] - h * 0.5), Vector2(w, h)), src)
			_text(font, ship.ship_name, 12, Vector2(186.0, row_y[1] + 5.0), Color.WHITE if row == 1 else SOFT, false)
		# イグナイト: 菱形のゲージ
		_text(font, "IGNITE", 10, Vector2(30.0, row_y[2] + 4.0), SOFT if row == 2 else DIM, false)
		var gold := Color(1.0, 0.75, 0.25)
		for i in 5:
			var c := Vector2(136.0 + i * 20.0, row_y[2])
			_diamond(c, 7.0, Color(gold, 0.35), false)
			if i < ignite:
				_diamond(c, 5.5, gold, true)
		_text(font, "Lv%d" % ignite, 13, Vector2(size.x - 34.0, row_y[2] + 5.0), gold if ignite > 0 else DIM, true)
		# 下: 子機と操作
		draw_line(Vector2(20.0, 166.0), Vector2(size.x - 20.0, 166.0), Color(PURPLE, 0.4), 1.0)
		_text(font, "OPTION  MAX   ・   残機 3", 9, Vector2(size.x * 0.5, 181.0), SOFT, true)
		_text(font, "上下: えらぶ   左右: かえる   SHOT: 挑む   ESC: もどる", 8, Vector2(size.x * 0.5, 197.0), DIM, true)

	func _text(font : Font, text : String, font_size : int, at : Vector2, color : Color, centered : bool, outline := Vector2.ZERO) -> void:
		var x := at.x - (font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5 if centered else 0.0)
		draw_string(font, Vector2(x, at.y) + outline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

	func _diamond(c : Vector2, r : float, color : Color, filled : bool) -> void:
		var points := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.7, 0), c + Vector2(0, r), c + Vector2(-r * 0.7, 0)])
		if filled:
			draw_colored_polygon(points, color)
		else:
			points.append(points[0])
			draw_polyline(points, color, 1.2)
