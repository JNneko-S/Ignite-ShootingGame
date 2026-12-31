extends CanvasLayer
## スマートフォン向けゲーム内タッチ操作(自動読み込み: TouchControls)。
##   - タッチ操作中のみ表示し、コントローラーやキーボード入力を検知したら即座に非表示になる。
##   - プレイ中: 画面のどこでも相対ドラッグで自機を滑らかに 360° 移動 + 自動ショット(AUTO 切替可) +
##              左下に FOCUS(低速)、右下に IGNITE(単押し / 長押し MAX)、上中央に PAUSE。
##   - メニュー中(タイトル・機体選択・ポーズ・リザルト等): 画面下に十字キー + 決定 / 戻るボタンを表示。

const FONT_JA := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const FONT_EN := preload("res://Assets/Fonts/micronian.ttf")

const INK := Color(0.08, 0.06, 0.06)
const PAPER := Color(0.98, 0.96, 0.93)
const VERMILION := Color(0.88, 0.22, 0.1)
const GOLD := Color(1.0, 0.78, 0.28)
const CYAN := Color(0.42, 0.86, 1.0)

## 仮想タッチ UI が現在表示されているか
var active : bool = false
## プレイ中の自動ショット(スマホでは既定 ON で移動・回避に集中しやすくする)
var auto_shot : bool = true

var _play_mode : bool = false
var _auto_shot_held : bool = false
var _canvas : _TouchCanvas

## マルチタッチ管理: finger_index -> button_id
var _finger_buttons : Dictionary = {}
## button_id -> 押している指の本数
var _button_counts : Dictionary = {}
## action_name -> 押している要因の参照カウント
var _action_refs : Dictionary = {}

## プレイ中の相対ドラッグ用
var _drag_finger : int = -1
var _drag_delta : Vector2 = Vector2.ZERO
var _ignite_charge : float = 0.0

## 現在のボタン配置一覧: [{id, shape("circle"|"rect"), pos, radius, rect, label, sub, action, accent}]
var _buttons : Array[Dictionary] = []
var _last_viewport_size : Vector2 = Vector2.ZERO

func _ready() -> void:
	layer = 115 # HUD より手前、LoadingOverlay(120) や SceneSwitcher(128) より奥
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = _TouchCanvas.new()
	_canvas.owner_ctrl = self
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var is_mobile_web := OS.has_feature("web_android") or OS.has_feature("web_ios")
	# Android 端末(Xperia 等)は指紋センサー等が仮想 Joypad として列挙されることがあるため、
	# 起動時に get_connected_joypads() だけで隠さず、実際のコントローラー入力が来た時点で非表示にする
	if is_mobile_web or DisplayServer.is_touchscreen_available():
		_set_active(true)
	else:
		_set_active(false)
	_rebuild_layout(true)

func _is_real_joypad(device : int) -> bool:
	var jname := Input.get_joy_name(device).to_lower()
	for ignored in ["fpc", "fingerprint", "sensor", "gpio", "uinput", "accelerometer", "gyro", "hall", "power", "volume"]:
		if jname.contains(ignored):
			return false
	return true

func _on_joy_connection_changed(device : int, connected : bool) -> void:
	if connected and _is_real_joypad(device) and Input.is_joy_known(device):
		_set_active(false)

## Player._physics_process から毎フレーム呼ばれ、蓄積された相対ドラッグ移動量を取り出す
func consume_drag_delta() -> Vector2:
	var d := _drag_delta
	_drag_delta = Vector2.ZERO
	return d

func _set_active(on : bool) -> void:
	if active == on:
		return
	active = on
	visible = on
	if not on:
		_release_all()
	_canvas.queue_redraw()

func _release_all() -> void:
	_drag_finger = -1
	_drag_delta = Vector2.ZERO
	_finger_buttons.clear()
	_button_counts.clear()
	_set_auto_shot_held(false)
	for action in _action_refs.keys():
		_send_action(action, false)
	_action_refs.clear()

func _set_auto_shot_held(on : bool) -> void:
	if _auto_shot_held == on:
		return
	_auto_shot_held = on
	if on:
		_hold_action(&"UI_Shoot")
	else:
		_release_action(&"UI_Shoot")

func _hold_action(action : StringName) -> void:
	if not InputMap.has_action(action):
		return
	var prev : int = int(_action_refs.get(action, 0))
	_action_refs[action] = prev + 1
	if prev == 0:
		_send_action(action, true)

func _release_action(action : StringName) -> void:
	if not InputMap.has_action(action):
		return
	var prev : int = int(_action_refs.get(action, 0))
	if prev <= 0:
		return
	if prev == 1:
		_action_refs.erase(action)
		_send_action(action, false)
	else:
		_action_refs[action] = prev - 1

func _send_action(action : StringName, pressed : bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)

func _process(_delta : float) -> void:
	var loading_now := _is_loading()
	_canvas.visible = active and not loading_now
	var want_play := (not loading_now) and _detect_play_mode()
	if want_play != _play_mode:
		_play_mode = want_play
		_release_all()
		_rebuild_layout(true)
	else:
		_rebuild_layout(false)

	var want_auto := active and _play_mode and (auto_shot or _drag_finger != -1)
	_set_auto_shot_held(want_auto)

	if active and _play_mode:
		var player := _live_player()
		var ch := player._charge_ratio if player else 0.0
		if not is_equal_approx(ch, _ignite_charge):
			_ignite_charge = ch
			_canvas.queue_redraw()
	elif _ignite_charge != 0.0:
		_ignite_charge = 0.0
		_canvas.queue_redraw()

func _live_player() -> Player:
	var tree := get_tree()
	if tree == null or tree.paused:
		return null
	var node := tree.get_first_node_in_group("player")
	if node is Player:
		var p := node as Player
		if is_instance_valid(p) and p._is_alive and p.visible and p.is_physics_processing():
			return p
	return null

func _is_loading() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for child in tree.root.get_children():
		if child is LoadingOverlay:
			return true
	return false

func _detect_play_mode() -> bool:
	var tree := get_tree()
	if tree == null or tree.paused:
		return false
	for child in tree.root.get_children():
		if child is LoadingOverlay or child is GameOverScreen:
			return false
	var player := _live_player()
	if player == null:
		return false
	if player.has_meta("camera_frozen"):
		return false
	var scene := tree.current_scene
	if scene:
		for n in scene.find_children("*", "ResultScreen", true, false):
			if n is CanvasLayer and (n as CanvasLayer).visible:
				return false
	return true

func _input(event : InputEvent) -> void:
	if event is InputEventAction:
		return
	# コントローラー操作またはキーボード操作があれば、即座にタッチ UI を消す(スマホの指紋センサー等の誤検知は除外)
	if event is InputEventJoypadButton and event.is_pressed():
		var jb := event as InputEventJoypadButton
		if _is_real_joypad(jb.device) and jb.button_index >= 0 and jb.button_index <= 16:
			_set_active(false)
		return
	if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.45:
		var jm := event as InputEventJoypadMotion
		if _is_real_joypad(jm.device) and jm.axis >= 0 and jm.axis <= 5:
			_set_active(false)
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		_set_active(false)
		return

	if event is InputEventScreenTouch:
		_set_active(true)
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_set_active(true)
		_handle_drag(event as InputEventScreenDrag)

func _handle_touch(ev : InputEventScreenTouch) -> void:
	var idx := ev.index
	var pos := ev.position
	if ev.pressed:
		var hit := _hit_button(pos)
		if hit != "":
			if hit == "auto":
				auto_shot = not auto_shot
				_canvas.queue_redraw()
				get_viewport().set_input_as_handled()
				return
			_finger_buttons[idx] = hit
			var prev : int = int(_button_counts.get(hit, 0))
			_button_counts[hit] = prev + 1
			if prev == 0:
				var act := _action_of(hit)
				if act != &"":
					_hold_action(act)
			_canvas.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		# プレイ中、ボタン以外を触ったら相対ドラッグ移動を開始
		if _play_mode and _drag_finger == -1:
			_drag_finger = idx
	else:
		if _finger_buttons.has(idx):
			var bid : String = str(_finger_buttons[idx])
			_finger_buttons.erase(idx)
			var prev : int = int(_button_counts.get(bid, 0))
			if prev <= 1:
				_button_counts.erase(bid)
				var act := _action_of(bid)
				if act != &"":
					_release_action(act)
			else:
				_button_counts[bid] = prev - 1
			_canvas.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if idx == _drag_finger:
			_drag_finger = -1

func _handle_drag(ev : InputEventScreenDrag) -> void:
	if _play_mode and ev.index == _drag_finger:
		_drag_delta += ev.relative

func _hit_button(pos : Vector2) -> String:
	for b in _buttons:
		if b["shape"] == "circle":
			var center : Vector2 = b["pos"]
			var radius : float = float(b["radius"]) + 4.0 # 指で押しやすいよう当たり判定を少し広げる
			if pos.distance_to(center) <= radius:
				return str(b["id"])
		else:
			var rect : Rect2 = (b["rect"] as Rect2).grow(3.0)
			if rect.has_point(pos):
				return str(b["id"])
	return ""

func _action_of(bid : String) -> StringName:
	for b in _buttons:
		if b["id"] == bid:
			return b["action"]
	return &""

func is_pressed(bid : String) -> bool:
	return int(_button_counts.get(bid, 0)) > 0

func _rebuild_layout(force : bool) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var sz := vp.get_visible_rect().size
	if not force and sz == _last_viewport_size:
		return
	_last_viewport_size = sz
	_canvas.size = sz
	_buttons.clear()

	if _play_mode:
		# プレイ中: 指で画面中央を隠さないよう、隅にコンパクト配置
		_buttons.append({
			"id": "pause", "shape": "rect",
			"rect": Rect2(sz.x * 0.5 - 20.0, 4.0, 40.0, 20.0),
			"label": "II", "sub": "", "action": &"UI_Pause", "accent": PAPER,
		})
		_buttons.append({
			"id": "auto", "shape": "rect",
			"rect": Rect2(sz.x - 60.0, sz.y - 114.0, 54.0, 20.0),
			"label": "AUTO", "sub": "", "action": &"", "accent": GOLD,
		})
		_buttons.append({
			"id": "focus", "shape": "circle",
			"pos": Vector2(36.0, sz.y - 82.0), "radius": 23.0,
			"label": "SLOW", "sub": "低速", "action": &"UI_Focus", "accent": CYAN,
		})
		_buttons.append({
			"id": "ignite", "shape": "circle",
			"pos": Vector2(sz.x - 38.0, sz.y - 44.0), "radius": 28.0,
			"label": "IGNITE", "sub": "長押MAX", "action": &"UI_Ignite", "accent": VERMILION,
		})
	else:
		# メニュー中: 画面下部に十字キー + 決定 / 戻る
		var dcx := 68.0
		var dcy := sz.y - 54.0
		var step := 28.0
		var dr := 17.0
		_buttons.append({
			"id": "up", "shape": "circle", "pos": Vector2(dcx, dcy - step), "radius": dr,
			"label": "▲", "sub": "", "action": &"UI_Forward", "accent": PAPER,
		})
		_buttons.append({
			"id": "down", "shape": "circle", "pos": Vector2(dcx, dcy + step), "radius": dr,
			"label": "▼", "sub": "", "action": &"UI_Back", "accent": PAPER,
		})
		_buttons.append({
			"id": "left", "shape": "circle", "pos": Vector2(dcx - step, dcy), "radius": dr,
			"label": "◀", "sub": "", "action": &"UI_Left", "accent": PAPER,
		})
		_buttons.append({
			"id": "right", "shape": "circle", "pos": Vector2(dcx + step, dcy), "radius": dr,
			"label": "▶", "sub": "", "action": &"UI_Right", "accent": PAPER,
		})
		_buttons.append({
			"id": "back", "shape": "circle", "pos": Vector2(sz.x - 94.0, sz.y - 42.0), "radius": 21.0,
			"label": "戻る", "sub": "", "action": &"UI_Ignite", "accent": PAPER,
		})
		_buttons.append({
			"id": "ok", "shape": "circle", "pos": Vector2(sz.x - 40.0, sz.y - 52.0), "radius": 26.0,
			"label": "決定", "sub": "", "action": &"UI_Shoot", "accent": VERMILION,
		})
	_canvas.queue_redraw()


class _TouchCanvas extends Control:
	var owner_ctrl

	func _draw() -> void:
		if owner_ctrl == null or not owner_ctrl.active:
			return
		for b in owner_ctrl._buttons:
			var bid : String = str(b["id"])
			var pressed : bool = owner_ctrl.is_pressed(bid)
			var is_auto : bool = bid == "auto"
			var active_on : bool = pressed or (is_auto and owner_ctrl.auto_shot)
			var accent : Color = b["accent"]
			var fill := Color(accent, 0.52) if active_on else Color(INK, 0.44)
			var rim := Color(accent, 0.95) if active_on else Color(accent, 0.58)
			var text_col := Color(PAPER, 0.96) if active_on else Color(PAPER, 0.78)

			if b["shape"] == "circle":
				var pos : Vector2 = b["pos"]
				var r : float = float(b["radius"])
				draw_circle(pos, r, fill)
				draw_arc(pos, r, 0.0, TAU, 32, rim, 1.8 if active_on else 1.2, true)
				if bid == "ignite" and owner_ctrl._ignite_charge > 0.0:
					draw_arc(pos, r + 3.0, -PI * 0.5, -PI * 0.5 + TAU * owner_ctrl._ignite_charge, 32, GOLD, 2.8, true)
				var lbl : String = str(b["label"])
				var sub : String = str(b["sub"])
				var use_ja := lbl.unicode_at(0) > 127
				var font : Font = FONT_JA if use_ja else FONT_EN
				var fsize := 11 if use_ja else (10 if lbl.length() > 4 else 11)
				var tsize := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
				var y_off := -2.0 if sub != "" else 3.5
				draw_string(font, pos + Vector2(-tsize.x * 0.5, y_off), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)
				if sub != "":
					var ssize := FONT_JA.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1, 7)
					draw_string(FONT_JA, pos + Vector2(-ssize.x * 0.5, 11.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(PAPER, 0.68))
			else:
				var rect : Rect2 = b["rect"]
				draw_rect(rect, fill, true)
				draw_rect(rect, rim, false, 1.2)
				var lbl : String = str(b["label"])
				if is_auto:
					lbl = "AUTO ON" if owner_ctrl.auto_shot else "AUTO"
				var tsize := FONT_EN.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 9)
				var center := rect.get_center()
				draw_string(FONT_EN, Vector2(center.x - tsize.x * 0.5, center.y + 3.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, text_col)
