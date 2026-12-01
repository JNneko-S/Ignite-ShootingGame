extends CanvasLayer
class_name RateTierUp
## レートの段階が上がった瞬間の演出(プラクティスレート・ゲームレートで共通)。画面の上に重ねて出す。
##   1. 画面が暗くなり、真ん中から段階の色の光の筋が回りながら広がる
##   2. レートの枠(RateBadge)が弾むように大きく出て、数字が前の値から数え上がる
##   3. 「RANK UP!」と、新しい段階の名前が出る。全部埋めた(16・王冠)ときは「COMPLETE」
## 約 3 秒か、ショット・決定のボタンで終わる(finished)。
## 使い方: var fx := RateTierUp.play(get_tree(), "PRACTICE RATE", 8.95, 9.12, false); await fx.finished

const _Rating := preload("res://Component/Practice/practice_rating.gd")
const FONT_EN := preload("res://Assets/Fonts/micronian.ttf")
const SOUND := preload("res://Assets/Sounds/UI/AS_1213023_ゲームスタート（SFシューティング）10.mp3")
const DURATION := 3.2

signal finished

var title : String = "RATE"
var before : float = 0.0
var after : float = 0.0
var crowned : bool = false

var _time : float = 0.0
var _rays : Control
var _badge : RateBadge
var _head : Label
var _tier : Label
var _done : bool = false

## 演出を出す(段階が上がっていなければ、何もしないで null)
static func play(tree : SceneTree, rate_title : String, from : float, to : float, crown : bool = false) -> RateTierUp:
	if _Rating.tier_of(to) <= _Rating.tier_of(from) and not crown:
		return null
	var fx := RateTierUp.new()
	fx.title = rate_title
	fx.before = from
	fx.after = to
	fx.crowned = crown
	tree.root.add_child(fx)
	return fx

## 段階が上がったか
static func tier_raised(from : float, to : float) -> bool:
	return _Rating.tier_of(to) > _Rating.tier_of(from)

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.02, 0.03, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)
	create_tween().tween_property(veil, "color:a", 0.72, 0.25)
	_rays = Control.new()
	_rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays)
	root.add_child(_rays)
	var view := root.get_viewport_rect().size
	_head = _text("COMPLETE" if crowned else "RANK UP!", 26, Color(1, 0.97, 0.9))
	_head.position = Vector2(0, view.y * 0.5 - 92)
	_head.size = Vector2(view.x, 34)
	root.add_child(_head)
	_badge = RateBadge.new()
	_badge.title = title
	_badge.font = FONT_EN
	_badge.font_size = 12
	_badge.size = Vector2(190, 38)
	_badge.position = Vector2((view.x - 190) * 0.5, view.y * 0.5 - 19)
	_badge.pivot_offset = _badge.size * 0.5
	_badge.rate = before
	_badge.crowned = false
	_badge.scale = Vector2.ZERO
	root.add_child(_badge)
	_tier = _text(_Rating.tier_name(after), 20, _Rating.color_of(after))
	_tier.position = Vector2(0, view.y * 0.5 + 30)
	_tier.size = Vector2(view.x, 28)
	_tier.modulate.a = 0.0
	root.add_child(_tier)
	_head.modulate.a = 0.0
	# 出てくる順: 枠が弾んで出る → 数字が数え上がる → 段階の名前と見出し
	var tween := create_tween()
	tween.tween_interval(0.15)
	tween.tween_property(_badge, "scale", Vector2.ONE * 1.25, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_badge, "scale", Vector2.ONE, 0.12)
	tween.tween_method(func(v : float) -> void: _badge.rate = v, before, after, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_on_reached)
	tween.tween_property(_tier, "modulate:a", 1.0, 0.2)
	var player := AudioStreamPlayer.new()
	player.stream = SOUND
	player.volume_db = -8.0
	player.bus = &"SFX"
	add_child(player)
	player.play()

func _text(text : String, font_size : int, color : Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT_EN)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## 数字が届いた: 枠が光って弾み、見出しが出る(全部埋めたなら王冠が付く)
func _on_reached() -> void:
	_badge.crowned = crowned
	var pop := create_tween()
	pop.tween_property(_badge, "scale", Vector2.ONE * 1.15, 0.08)
	pop.tween_property(_badge, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_head.scale = Vector2(1.0, 1.0)
	create_tween().tween_property(_head, "modulate:a", 1.0, 0.15)

func _process(delta : float) -> void:
	_time += delta
	_rays.queue_redraw()
	_tier.add_theme_color_override("font_color", _Rating.color_of(after, _time + 0.001))
	if _done:
		return
	var skip := _time > 0.8 and (Input.is_action_just_pressed("UI_Shoot") or Input.is_action_just_pressed("ui_accept"))
	if _time >= DURATION or skip:
		_close()

## 回りながら広がる光の筋(段階の色)
func _draw_rays() -> void:
	var center := _rays.size * 0.5
	var grow := clampf(_time / 0.5, 0.0, 1.0)
	var color := _Rating.color_of(after, _time + 0.001)
	for i in 16:
		var a := _time * 0.6 + TAU * i / 16.0
		var length := 260.0 * grow * (0.75 + 0.25 * sin(_time * 3.0 + i))
		var width := 0.09
		var points := PackedVector2Array([center, center + Vector2.from_angle(a - width) * length, center + Vector2.from_angle(a + width) * length])
		_rays.draw_colored_polygon(points, Color(color, 0.18 * grow))
	_rays.draw_circle(center, 70.0 * grow, Color(color, 0.12))

func _close() -> void:
	_done = true
	var tween := create_tween()
	tween.tween_property(get_child(0), "modulate:a", 0.0, 0.3)
	tween.tween_callback(func() -> void:
		finished.emit()
		queue_free())
