extends Node
## 画面の左右の余白(フルスクリーンなどで、ウィンドウがゲームの画面より横に広いときに出る黒い帯)に、背景を出す。オートロード。
##   左: タイトル画面の背景の左半分
##   右: タイトル画面の背景の右半分 + 回るリング + ロゴ
## ステージ(GameManager のシーン)に入ったときだけ、左右から滑り込みながらフェードインする。
## タイトル画面やメニューでは出さない(戻るときはフェードアウトする)。
##
## しくみ: ゲームの画面(ルートのビューポート)は、ウィンドウの真ん中にだけ描かれ、左右は何も描かれない。
## そこで、ウィンドウ全体の大きさの SubViewport を別に作って、画面へ直接(ルートより先に)描く。
## ゲームの画面の大きさ・座標は全く変わらないので、ゲームの中身には影響しない。

const BG_TEXTURE : Texture2D = preload("res://Assets/1106_20261120122130.png")
const LOGO_TEXTURE : Texture2D = preload("res://Assets/1106_20261120122154.png")
const RING_TEXTURES : Array[Texture2D] = [
	preload("res://Assets/1106_20261120122200.png"),
	preload("res://Assets/1106_20261120122203.png"),
]
## リングの回る速さ(度/秒)。タイトル画面に合わせる
const RING_SPEEDS : Array[float] = [-8.0, 13.0]
## ゲームの画面との境目の線(タイトル・UI と同じ赤)
const EDGE_COLOR := Color(0.8, 0.14, 0.06)

## 出る・消える時間(秒)
@export var show_time : float = 1.1
@export var hide_time : float = 0.5

var _viewport : SubViewport
var _canvas : Control
var _left : Control
var _right : Control
var _logo_group : Control
var _rings : Array[TextureRect] = []
var _left_edge : ColorRect
var _right_edge : ColorRect

var _attached : bool = false
var _wanted : bool = false
var _window_size : Vector2i = Vector2i.ZERO
var _side_width : float = 0.0
## 0 = 隠れている、1 = 出ている
var _shown : float = 0.0
var _tween : Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		set_process(false)
		return
	_build()

func _build() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "SideFrameViewport"
	_viewport.disable_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.size = Vector2i(16, 16)
	add_child(_viewport)

	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.add_child(_canvas)
	var base := ColorRect.new()
	base.color = Color.BLACK
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(base)

	_left = _panel(_half_texture(0))
	_right = _panel(_half_texture(1))
	# 右: リングとロゴ(タイトル画面と同じ重ね方。絵はどれも同じ大きさで、真ん中にロゴがある)
	_logo_group = Control.new()
	_logo_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(_logo_group)
	for texture in RING_TEXTURES:
		var ring := _texture_rect(texture)
		_logo_group.add_child(ring)
		_rings.append(ring)
	_logo_group.add_child(_texture_rect(LOGO_TEXTURE))

	_left_edge = _edge()
	_right_edge = _edge()

## 背景の左半分(0)・右半分(1)
func _half_texture(half : int) -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = BG_TEXTURE
	var w := BG_TEXTURE.get_width() * 0.5
	atlas.region = Rect2(w * half, 0.0, w, BG_TEXTURE.get_height())
	return atlas

func _panel(texture : Texture2D) -> Control:
	var panel := Control.new()
	panel.clip_contents = true
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(panel)
	var bg := _texture_rect(texture)
	bg.name = "Background"
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	panel.add_child(bg)
	# ゲームの画面に近いほど、少し暗くする(画面との境目を締める)
	var shade := TextureRect.new()
	shade.name = "Shade"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.08, 0.03, 0.02, 0.0), Color(0.08, 0.03, 0.02, 0.55)])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.width = 64
	gradient_texture.height = 4
	shade.texture = gradient_texture
	panel.add_child(shade)
	return panel

func _texture_rect(texture : Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	return rect

func _edge() -> ColorRect:
	var edge := ColorRect.new()
	edge.color = EDGE_COLOR
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(edge)
	return edge

# ---------------------------------------------------------------- 毎フレーム

func _process(delta : float) -> void:
	var wanted := _is_game_scene(get_tree().current_scene)
	if wanted != _wanted:
		_wanted = wanted
		_animate(wanted)
	if not _wanted and _shown <= 0.0:
		_detach()
		return
	var size := DisplayServer.window_get_size()
	if size != _window_size:
		_window_size = size
		_layout()
	if _side_width < 2.0:
		_detach()
		return
	_attach()
	for i in _rings.size():
		_rings[i].rotation_degrees += RING_SPEEDS[i % RING_SPEEDS.size()] * delta
	_apply_shown()

## ステージ(ゲーム中)のシーンか
func _is_game_scene(scene : Node) -> bool:
	return scene is GameManager

## 左右の余白の大きさに合わせて並べる(ウィンドウの px)
func _layout() -> void:
	var win := Vector2(_window_size)
	var view := Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width", 336)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 448)))
	var scale := minf(win.x / view.x, win.y / view.y)
	var game_width := view.x * scale
	_side_width = floorf((win.x - game_width) * 0.5)
	if _side_width < 2.0:
		return
	_viewport.size = _window_size
	_canvas.size = win
	_attached = false # 新しい大きさで、画面へ描き直す(_process で付け直す)
	var line := maxf(1.0, roundf(scale)) # 境目の線(ゲームの 1px 分)
	for panel in [_left, _right]:
		panel.size = Vector2(_side_width, win.y)
		var bg := panel.get_node("Background") as TextureRect
		bg.size = panel.size
		var shade := panel.get_node("Shade") as TextureRect
		shade.size = Vector2(minf(_side_width, win.y * 0.35), win.y)
	# 暗くするのは、画面に近い側(左のパネルは右端、右のパネルは左端)
	var left_shade := _left.get_node("Shade") as TextureRect
	left_shade.position = Vector2(_side_width - left_shade.size.x, 0.0)
	left_shade.flip_h = false
	var right_shade := _right.get_node("Shade") as TextureRect
	right_shade.position = Vector2.ZERO
	right_shade.flip_h = true
	_left_edge.size = Vector2(line, win.y)
	_right_edge.size = Vector2(line, win.y)
	# ロゴ: パネルに収まる大きさで、少し上に置く(ロゴは絵の真ん中の 4 割くらいの幅)
	var logo_aspect := float(LOGO_TEXTURE.get_height()) / float(LOGO_TEXTURE.get_width())
	var group_width := minf(_side_width * 1.7, win.y * 0.75 / logo_aspect)
	_logo_group.size = Vector2(group_width, group_width * logo_aspect)
	_logo_group.position = Vector2((_side_width - group_width) * 0.5, win.y * 0.44 - _logo_group.size.y * 0.5)
	_logo_group.pivot_offset = _logo_group.size * 0.5
	for child in _logo_group.get_children():
		var rect := child as Control
		rect.size = _logo_group.size
		rect.pivot_offset = rect.size * 0.5
	_apply_shown()

## 出し入れの途中の見た目: 左右から滑り込み、フェードイン。ロゴは少し遅れて現れる
func _apply_shown() -> void:
	var t := _shown
	var slide := (1.0 - t) * _side_width * 0.35
	_left.position = Vector2(-slide, 0.0)
	_right.position = Vector2(_window_size.x - _side_width + slide, 0.0)
	_left.modulate.a = t
	_right.modulate.a = t
	var logo_t := clampf((t - 0.35) / 0.65, 0.0, 1.0)
	_logo_group.modulate.a = logo_t
	_logo_group.scale = Vector2.ONE * lerpf(1.12, 1.0, logo_t)
	_left_edge.position = Vector2(_side_width - _left_edge.size.x, 0.0)
	_right_edge.position = Vector2(_window_size.x - _side_width, 0.0)
	_left_edge.modulate.a = t
	_right_edge.modulate.a = t

func _animate(show : bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if show:
		_tween.tween_property(self, "_shown", 1.0, show_time * (1.0 - _shown))\
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(self, "_shown", 0.0, hide_time * _shown)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

# ---------------------------------------------------------------- 画面へ描く

func _attach() -> void:
	if _attached:
		return
	_attached = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	RenderingServer.viewport_attach_to_screen(_viewport.get_viewport_rid(),
		Rect2(Vector2.ZERO, Vector2(_window_size)), DisplayServer.MAIN_WINDOW_ID)

func _detach() -> void:
	if not _attached:
		return
	_attached = false
	RenderingServer.viewport_attach_to_screen(_viewport.get_viewport_rid(), Rect2(), DisplayServer.MAIN_WINDOW_ID)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
