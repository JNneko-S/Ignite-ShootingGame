extends Control
class_name EndingEpilogue
## スタッフロールが流れ終わったあとの、ひと幕(StaffRoll が、暗くなったところで出す)。
##   LOOP_HINT … 一周目を、コンティニューしてクリアしたとき: 画面の下に「一周目をノーコンティニューしてクリアすると...？」。
##               赤い帯がかすかに明滅して、二周目(Another Round)があることを匂わせる
##   B_HINT    … 二周目(HARD 以上)をクリアしたが、裏ボス Union の条件を満たさず、Union をまだ一度も倒していないとき:
##               紫の縁の、棘の付いた鎖が降りてきて左右へ開き、画面の上の真ん中から Union の影がオーラと一緒に降りてくる。
##               B エンドの条件が、見た回数ぶん(最大5回で全部)明かされ、この周で満たした条件には色が付く。下に「B END...?」
##   HARD_HINT … 二周目の NORMAL 以下をクリアしたとき: 同じように鎖が降り、Union の影が、闇の奥にかすかに降りてくる。
##               下に「HARD に挑戦し、二周目をクリアしてみよう...」(一周目でコンティニューしていれば、その下に一周目の匂わせも)
##   ASSIST_HINT … アシスト(二周目からスタートのほか)を使ってクリアしたとき: Union は見せず、温かい色の線と
##               「アシストに慣れたら、/ アシストを外して挑戦しよう！」
## 発射ボタン: 1回目で演出を飛ばして最後の姿にする(B_HINT は、初めて見るときは飛ばせない)、2回目でフェードアウトしてタイトルへ。
## 演出は、経過時間 _t だけで決まる(飛ばす = _t を最後まで進める)

enum Kind { NONE, LOOP_HINT, B_HINT, HARD_HINT, ASSIST_HINT }

const FONT := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const METAL_SOUNDS : Array[AudioStream] = [
	preload("res://Assets/Sounds/UnionScene/AS_1424516_金属の衝撃音_03.mp3"),
	preload("res://Assets/Sounds/UnionScene/AS_1424517_金属の衝撃音_04.mp3"),
]
const BOOM_SOUND : AudioStream = preload("res://Assets/Sounds/UnionScene/AS_40934_ドーン（リバーヴ長め）破壊系.mp3")
const UNION_VIEW := preload("res://Component/Boss/union_view.gd")
const UNION_AURA := preload("res://Component/Boss/union_aura.gd")
const PURPLE := Color(0.62, 0.18, 1.0)
const LOOP_HINT_TEXT := "一周目をノーコンティニューしてクリアすると...？"
const ASSIST_HINT_TEXT := "アシストに慣れたら、
アシストを外して挑戦しよう！"
const HARD_HINT_TEXT := "HARD に挑戦し、
二周目をクリアしてみよう..."

## B エンドの条件の文(GameManager の値を入れて、EndingSequence が作る)と、この周で満たしたか
var kind : int = Kind.NONE
var conditions : Array[String] = []
var met : Array[bool] = []
## 明かす条件の数(見た回数。最大で全部)
var revealed : int = 1
## 演出を飛ばせるか(B_HINT は、2回目から)
var skippable : bool = true
## HARD_HINT で、一周目の匂わせ(ノーコンティニュー)も添えるか
var with_loop_hint : bool = false
## 終わったら進むシーン
var next_scene : String = "res://title.tscn"

## 演出の長さ(秒)。これを過ぎたら、最後の姿のまま待つ
var _end_time : float = 4.0
var _t : float = 0.0
var _skipped : bool = false
var _leaving : bool = false
var _shake : float = 0.0
var _cues : Array = [] # [時刻, Callable] 時刻を過ぎたら1回だけ呼ぶ(飛ばしたときは呼ばない)

var _bg : ColorRect
var _fade : ColorRect
var _hint : Label
var _hint2 : Label # HARD_HINT の2行目
var _bands : Array[ColorRect] = []
var _chains : Array[SpikeChain] = []
var _union : Node2D # Union の姿(後ろのオーラ・影・まとう棘をまとめたもの)
var _header : Label
var _lines : Array[Label] = []
var _b_end : Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = ColorRect.new()
	_bg.color = Color(0.0, 0.0, 0.0, 1.0)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	if kind == Kind.B_HINT:
		_build_b_hint()
	elif kind == Kind.HARD_HINT:
		_build_hard_hint()
	elif kind == Kind.ASSIST_HINT:
		_build_assist_hint()
	else:
		_build_loop_hint()
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_apply(0.0)

func _view() -> Vector2:
	return get_viewport_rect().size

func _label(text : String, font_size : int, color : Color, outline := 0) -> Label:
	var label := Label.new()
	label.text = text
	var settings := LabelSettings.new()
	settings.font = FONT
	settings.font_size = font_size
	settings.font_color = color
	if outline > 0:
		settings.outline_size = outline
		settings.outline_color = Color(0.0, 0.0, 0.0, 1.0)
	label.label_settings = settings
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 5 # Union のまとう棘(z 2)より手前
	add_child(label)
	return label

# ---------------------------------------------------------------- 一周目の匂わせ

func _build_loop_hint() -> void:
	_end_time = 3.6
	var view := _view()
	for i in 2:
		var band := ColorRect.new()
		band.color = Color(0.7, 0.02, 0.04, 0.0)
		band.size = Vector2(view.x, 18.0)
		band.position = Vector2(0.0, 26.0 if i == 0 else view.y - 44.0)
		add_child(band)
		_bands.append(band)
	_hint = _label("", 14, Color(0.92, 0.88, 0.86), 4)
	_hint.size = Vector2(view.x, 24.0)
	_hint.position = Vector2(0.0, view.y - 84.0)
	_cues.append([0.5, func() -> void: _play(METAL_SOUNDS[1], 0.55, -14.0)])

## 一周目の匂わせ: 文字が1つずつ出て、赤い帯がかすかに明滅する(ノイズのように、ときどき強く)
func _apply_loop_hint(t : float) -> void:
	var chars := LOOP_HINT_TEXT.length()
	var typed := clampi(int((t - 0.6) / 0.09), 0, chars)
	_hint.text = LOOP_HINT_TEXT.substr(0, typed)
	_hint.modulate.a = 1.0
	var flicker := 0.0
	if t > 0.6:
		flicker = 0.16 + 0.1 * sin(t * 3.1)
		if fmod(t * 7.3, 5.0) < 0.35:
			flicker = 0.5 # ときどき、ノイズのように強く
	for band in _bands:
		band.color.a = flicker
	_hint.position.x = (randf_range(-2.0, 2.0) if fmod(t * 7.3, 5.0) < 0.35 else 0.0)

# ---------------------------------------------------------------- アシストを使ったクリア

func _build_assist_hint() -> void:
	_end_time = 4.2
	var view := _view()
	for i in 2:
		var band := ColorRect.new()
		band.color = Color(1.0, 0.55, 0.12, 0.0)
		band.size = Vector2(0.0, 2.0)
		band.position = Vector2(0.0, view.y * 0.5 - 34.0 if i == 0 else view.y * 0.5 + 32.0)
		add_child(band)
		_bands.append(band)
	_hint = _label("", 15, Color(1.0, 0.9, 0.78), 4)
	_hint.size = Vector2(view.x, 24.0)
	_hint.position = Vector2(0.0, view.y * 0.5 - 24.0)
	_hint2 = _label("", 15, Color(1.0, 0.9, 0.78), 4)
	_hint2.size = Vector2(view.x, 24.0)
	_hint2.position = Vector2(0.0, view.y * 0.5)
	_cues.append([0.5, func() -> void: _play(METAL_SOUNDS[0], 1.2, -16.0)])

## 線が左右へ伸び、文字が1つずつ出る
func _apply_assist_hint(t : float) -> void:
	var view := _view()
	var open := clampf((t - 0.3) / 0.6, 0.0, 1.0)
	open = 1.0 - pow(1.0 - open, 3.0)
	for band in _bands:
		band.size.x = view.x * 0.8 * open
		band.position.x = (view.x - band.size.x) * 0.5
		band.color.a = 0.7 * open
	var chars := ASSIST_HINT_TEXT.length()
	var lines := ASSIST_HINT_TEXT.substr(0, clampi(int((t - 0.9) / 0.08), 0, chars)).split("
")
	_hint.text = lines[0]
	_hint2.text = lines[1] if lines.size() > 1 else ""

# ---------------------------------------------------------------- B エンドの匂わせ

## 鎖と Union の影(B_HINT・HARD_HINT で共通)
func _build_union_stage() -> void:
	var view := _view()
	_union = make_union_figure(self)
	_union.position = Vector2(view.x * 0.5, -140.0)
	for i in 2:
		var chain := SpikeChain.new()
		chain.z_index = 4
		chain.length = view.y + 60.0
		add_child(chain)
		_chains.append(chain)
	_cues.append([0.75, func() -> void: _clank(0)])
	_cues.append([1.0, func() -> void: _clank(1)])
	_cues.append([2.0, func() -> void: _play(BOOM_SOUND, 0.7, -8.0)])

func _build_b_hint() -> void:
	_end_time = 7.6
	_bg.color = Color(0.0, 0.0, 0.0, 1.0)
	var view := _view()
	_build_union_stage()
	_header = _label("― 目覚めの条件 ―", 13, Color(0.78, 0.6, 1.0), 4)
	_header.size = Vector2(view.x, 20.0)
	_header.position = Vector2(0.0, 248.0)
	for i in conditions.size():
		var shown := i < revealed
		var text := conditions[i] if shown else "？？？？？？？？"
		var color := Color(0.42, 0.4, 0.46)
		if shown and i < met.size() and met[i]:
			color = Color(1.0, 0.82, 1.0)
		var line := _label(("◆ " if shown and i < met.size() and met[i] else "◇ ") + text, 11, color, 3)
		line.size = Vector2(view.x, 16.0)
		line.position = Vector2(0.0, 270.0 + i * 16.0)
		_lines.append(line)
	_b_end = _label("B END...?", 24, Color(0.75, 0.35, 1.0), 6)
	_b_end.size = Vector2(view.x, 34.0)
	_b_end.position = Vector2(0.0, view.y - 56.0)
	for i in conditions.size():
		_cues.append([4.3 + i * 0.28, func() -> void: _play(METAL_SOUNDS[i % 2], 1.6, -20.0)])
	_cues.append([6.4, func() -> void: _play(BOOM_SOUND, 1.3, -14.0)])

# ---------------------------------------------------------------- HARD への誘い(NORMAL をクリアしたとき)

func _build_hard_hint() -> void:
	_end_time = 6.6
	var view := _view()
	_build_union_stage()
	_hint = _label("", 15, Color(0.86, 0.7, 1.0), 5)
	_hint.size = Vector2(view.x, 24.0)
	_hint.position = Vector2(0.0, view.y - 124.0)
	_hint2 = _label("", 15, Color(0.86, 0.7, 1.0), 5)
	_hint2.size = Vector2(view.x, 24.0)
	_hint2.position = Vector2(0.0, view.y - 100.0)
	if with_loop_hint:
		_header = _label(LOOP_HINT_TEXT, 11, Color(0.75, 0.72, 0.78), 3)
		_header.size = Vector2(view.x, 18.0)
		_header.position = Vector2(0.0, view.y - 66.0)
	_cues.append([4.4, func() -> void: _play(METAL_SOUNDS[1], 0.55, -14.0)])

func _apply_hard_hint(t : float) -> void:
	_apply_union_stage(t, 0.55, 118.0)
	var chars := HARD_HINT_TEXT.length()
	var lines := HARD_HINT_TEXT.substr(0, clampi(int((t - 4.3) / 0.08), 0, chars)).split("
")
	_hint.text = lines[0]
	_hint2.text = lines[1] if lines.size() > 1 else ""
	var glitch := t > 4.3 and fmod(t * 5.3, 4.0) < 0.15
	_hint.position.x = randf_range(-2.0, 2.0) if glitch else 0.0
	_hint2.position.x = _hint.position.x
	if _header:
		_header.modulate.a = _ramp(t, 5.9, 6.5)

func _clank(_index : int) -> void:
	_play(METAL_SOUNDS[_index % 2], 0.8, -6.0)
	_shake = 6.0

## Union の影: 体は闇に沈み、縁だけが紫に光る
static func _silhouette_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec4 fill : source_color = vec4(0.02, 0.0, 0.04, 1.0);
uniform vec4 rim : source_color = vec4(0.62, 0.18, 1.0, 1.0);
uniform float width = 3.0;
void fragment() {
	float a = texture(TEXTURE, UV).a;
	float m = 0.0;
	for (int i = 0; i < 12; i++) {
		float ang = float(i) * 0.5236;
		m = max(m, texture(TEXTURE, UV + vec2(cos(ang), sin(ang)) * TEXTURE_PIXEL_SIZE * width).a);
	}
	if (a > 0.4) {
		COLOR = fill;
	} else if (m > 0.4) {
		COLOR = rim;
	} else {
		COLOR = vec4(0.0);
	}
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

func _apply_b_hint(t : float) -> void:
	_apply_union_stage(t, 1.0, 132.0)
	# 条件: 1行ずつ
	_header.modulate.a = _ramp(t, 4.0, 4.4)
	for i in _lines.size():
		var appear := _ramp(t, 4.3 + i * 0.28, 4.55 + i * 0.28)
		_lines[i].modulate.a = appear
		_lines[i].position.x = (1.0 - appear) * 14.0
	# B END...?
	var b := _ramp(t, 6.4, 7.2)
	_b_end.modulate.a = b
	var glitch := b > 0.0 and fmod(t * 5.3, 4.0) < 0.18
	_b_end.position.x = randf_range(-3.0, 3.0) if glitch else 0.0
	_b_end.label_settings.font_color = Color(1.0, 0.4, 0.55) if glitch else Color(0.75, 0.35, 1.0)

## 闇・鎖・Union の影を、時刻 t の姿にする(alpha = 影の濃さ、rest_y = 降りきった高さ)
func _apply_union_stage(t : float, alpha : float, rest_y : float) -> void:
	var view := _view()
	# 闇: 黒から、底のほうがかすかに紫の闇へ
	_bg.color = Color(0.0, 0.0, 0.0).lerp(Color(0.035, 0.0, 0.06), _ramp(t, 0.2, 1.6))
	# 鎖: 上から一気に降りてきて(左、少し遅れて右)、左右の端へ開く
	for i in _chains.size():
		var chain := _chains[i]
		var side := -1.0 if i == 0 else 1.0
		var drop := _ramp(t, 0.45 + i * 0.25, 0.75 + i * 0.25)
		var open := _ease_back(_ramp(t, 1.3, 2.0))
		var x := view.x * 0.5 + side * lerpf(46.0, view.x * 0.5 - 22.0, open)
		chain.position = Vector2(x, lerpf(-chain.length - 20.0, -30.0, drop * drop))
		chain.sway = sin(t * 1.7 + i * 1.3) * 0.6 * _ramp(t, 1.8, 3.0)
		chain.glow = 0.55 + 0.45 * (1.0 - _ramp(t, 0.8 + i * 0.25, 1.8 + i * 0.25))
		chain.queue_redraw()
	# Union: 影とオーラが一緒に、画面の上の真ん中から降りてくる
	var descend := _ease_out(_ramp(t, 1.8, 4.2))
	var y := lerpf(-140.0, rest_y, descend) + sin(t * 1.3) * 3.0 * _ramp(t, 4.2, 5.0)
	_union.position = Vector2(view.x * 0.5, y)
	_union.modulate.a = _ramp(t, 1.8, 3.0) * alpha

# ---------------------------------------------------------------- 進め方

func _process(delta : float) -> void:
	if _leaving:
		return
	var pressed := Input.is_action_just_pressed("UI_Shoot") or Input.is_action_just_pressed("ui_accept")
	if pressed:
		if _t < _end_time and skippable and not _skipped:
			_skipped = true
			_t = _end_time # 飛ばす: 最後の姿へ
			_cues.clear()
		elif _t >= _end_time:
			_leave()
			return
	_t += delta
	for cue in _cues.duplicate():
		if _t >= cue[0]:
			_cues.erase(cue)
			(cue[1] as Callable).call()
	_shake = move_toward(_shake, 0.0, delta * 24.0)
	position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake > 0.0 else Vector2.ZERO
	_apply(_t)

func _apply(t : float) -> void:
	if kind == Kind.B_HINT:
		_apply_b_hint(t)
	elif kind == Kind.HARD_HINT:
		_apply_hard_hint(t)
	elif kind == Kind.ASSIST_HINT:
		_apply_assist_hint(t)
	else:
		_apply_loop_hint(t)

func _leave() -> void:
	_leaving = true
	var fade := create_tween()
	fade.tween_property(_fade, "color:a", 1.0, 1.2)
	await fade.finished
	await get_tree().create_timer(0.4).timeout
	SceneSwitcher.change(next_scene, 0.8)

func _play(stream : AudioStream, pitch : float, volume_db : float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.bus = &"SFX"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

## t が from から to へ進むあいだに 0 → 1(外は 0 か 1)
static func _ramp(t : float, from : float, to : float) -> float:
	return clampf((t - from) / maxf(to - from, 0.001), 0.0, 1.0)

static func _ease_out(x : float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)

static func _ease_back(x : float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)

# ---------------------------------------------------------------- 部品

## 棘の付いた鎖(上から下へ垂れる)。輪は闇色で、縁が紫に光る。正面の輪と横向きの輪が交互に並び、正面の輪から棘が左右へ出る
class SpikeChain extends Node2D:
	var length : float = 480.0
	var sway : float = 0.0 # 揺れ(度)
	var glow : float = 1.0 # 縁の光の強さ
	const PITCH := 17.0

	func _draw() -> void:
		var fill := Color(0.03, 0.01, 0.05)
		var rim := Color(0.62, 0.18, 1.0)
		var halo := Color(rim.r, rim.g, rim.b, 0.22 * glow)
		var count := int(length / PITCH) + 1
		for i in count:
			var y := i * PITCH
			var x := sin(deg_to_rad(sway) * (y / 60.0)) * y * 0.08
			var c := Vector2(x, y)
			if i % 2 == 0:
				var ring := _ellipse(c, 7.0, 11.0)
				draw_colored_polygon(_ellipse(c, 10.0, 14.0), halo)
				draw_colored_polygon(ring, fill)
				draw_polyline(ring, rim * Color(1, 1, 1, 0.6 + 0.4 * glow), 1.6, true)
				draw_colored_polygon(_ellipse(c, 3.0, 6.0), Color(0, 0, 0, 0.95))
				for side in [-1.0, 1.0]:
					var spike := PackedVector2Array([c + Vector2(6.0 * side, -4.0), c + Vector2(15.0 * side, 0.0), c + Vector2(6.0 * side, 4.0)])
					draw_colored_polygon(spike, fill)
					draw_polyline(PackedVector2Array([spike[0], spike[1], spike[2]]), rim * Color(1, 1, 1, 0.6 + 0.4 * glow), 1.3, true)
			else:
				var bar := Rect2(c - Vector2(2.5, 10.0), Vector2(5.0, 20.0))
				draw_rect(bar.grow(2.0), halo)
				draw_rect(bar, fill)
				draw_rect(bar, rim * Color(1, 1, 1, 0.6 + 0.4 * glow), false, 1.3)

	static func _ellipse(c : Vector2, rx : float, ry : float) -> PackedVector2Array:
		var points := PackedVector2Array()
		for k in 21:
			var a := TAU * k / 20.0
			points.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		return points

## Union の姿: Union 戦と同じ黒い太陽のオーラ(後ろ)・影になった Union(縁だけ紫に光る)・まとう棘(手前)。
## 大きさは Union 戦の 0.7 倍。タイトルの Union モードの演出でも使う
static func make_union_figure(parent : Node) -> Node2D:
	var figure := Node2D.new()
	figure.scale = Vector2.ONE * 0.7
	parent.add_child(figure)
	var back := UNION_AURA.new()
	figure.add_child(back)
	var view := UNION_VIEW.new()
	view.z_index = 1
	figure.add_child(view)
	var sprite := view.get("_sprite") as Sprite2D
	if sprite:
		sprite.material = _silhouette_material()
	var front := UNION_AURA.new()
	front.set("radius", 135.0)
	front.set("front", true)
	front.z_index = 2
	figure.add_child(front)
	return figure
