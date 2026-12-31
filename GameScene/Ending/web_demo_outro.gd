extends CanvasLayer
class_name WebDemoOutro
## Web 版で 2 面をクリアしたあとに出す案内画面。
## タイトルと同じ背景(線画・回る輪・ロゴ)の上に、「続きはダウンロードして遊んでね」と表示し、
## キー・ボタン・クリックで暗転してタイトル画面へ戻る。

signal finished

const BG_TEX := preload("res://Assets/1106_20261120122130.png")
const LOGO_TEX := preload("res://Assets/1106_20261120122154.png")
const RING_A := preload("res://Assets/1106_20261120122200.png")
const RING_B := preload("res://Assets/1106_20261120122203.png")
const FONT_JA := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const FONT_NUM := preload("res://Assets/Fonts/micronian.ttf")
const CONFIRM_SOUND := preload("res://Assets/Sounds/UI/AS_1213023_ゲームスタート（SFシューティング）10.mp3")

const PAPER := Color(1.0, 0.99, 0.97)
const INK := Color(0.12, 0.09, 0.09)
const SUB_INK := Color(0.38, 0.32, 0.30)
const VERMILION := Color(0.8, 0.14, 0.06)

const MIN_WAIT : float = 0.8

var _root : Control
var _rings : Array[TextureRect] = []
var _prompt : Label
var _flash : ColorRect
var _age : float = 0.0
var _leaving : bool = false

## 画面を出して、プレイヤーがボタンを押して暗転が終わるまで待つ
static func show_and_wait(tree : SceneTree) -> void:
	var outro := WebDemoOutro.new()
	outro.layer = 115
	outro.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.current_scene.add_child(outro)
	await outro.finished

func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_build()
	_play_intro()

func _build() -> void:
	var size := get_viewport().get_visible_rect().size

	# 白地 + タイトルの線画背景
	var base := ColorRect.new()
	base.color = Color.WHITE
	base.size = size
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(base)

	var bg := TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture = BG_TEX
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ごく薄い和紙のヴェールで背景をなじませる
	var wash := ColorRect.new()
	wash.color = Color(1.0, 0.99, 0.97, 0.20)
	wash.size = size
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(wash)

	# 上部に回る輪とロゴ
	var emblem_center := Vector2(size.x * 0.5, 118.0)
	var emblem_size := Vector2(236.0, 236.0)
	for tex in [RING_A, RING_B]:
		var ring := TextureRect.new()
		ring.texture = tex
		ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ring.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ring.size = emblem_size
		ring.pivot_offset = emblem_size * 0.5
		ring.position = emblem_center - emblem_size * 0.5
		ring.modulate.a = 0.85
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(ring)
		_rings.append(ring)

	var logo := TextureRect.new()
	logo.texture = LOGO_TEX
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size = Vector2(220.0, 220.0)
	logo.position = emblem_center - logo.size * 0.5
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(logo)

	# 右上のバージョン表記
	var ver := _label("web v1", FONT_NUM, 11, Color(0.45, 0.14, 0.08), Vector2(size.x - 108.0, 8.0), Vector2(100.0, 16.0), HORIZONTAL_ALIGNMENT_RIGHT)
	ver.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.9))
	ver.add_theme_constant_override("outline_size", 3)
	_root.add_child(ver)

	# 中央の案内パネル(紙に朱の枠と四隅の角飾り)
	var card := Control.new()
	card.position = Vector2(16.0, 212.0)
	card.size = Vector2(size.x - 32.0, 166.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(func() -> void: _draw_card(card))
	_root.add_child(card)

	var tag := _label("WEB VERSION CLEAR", FONT_NUM, 10, PAPER, Vector2(0.0, -9.0), Vector2(card.size.x, 18.0), HORIZONTAL_ALIGNMENT_CENTER)
	card.add_child(tag)

	var thanks := _label("遊んでくれてありがとう！", FONT_JA, 17, VERMILION, Vector2(8.0, 18.0), Vector2(card.size.x - 16.0, 28.0), HORIZONTAL_ALIGNMENT_CENTER)
	card.add_child(thanks)

	var sep := ColorRect.new()
	sep.color = Color(VERMILION, 0.45)
	sep.position = Vector2(28.0, 50.0)
	sep.size = Vector2(card.size.x - 56.0, 1.0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(sep)

	var main_msg := _label("Web版はステージ2までとなります。\n続きはダウンロードして遊んでね！", FONT_JA, 14, INK, Vector2(10.0, 58.0), Vector2(card.size.x - 20.0, 48.0), HORIZONTAL_ALIGNMENT_CENTER)
	main_msg.add_theme_constant_override("line_spacing", 4)
	card.add_child(main_msg)

	var sub_msg := _label("ダウンロード版では、全4ステージ・複数機体・\nプラクティス・リプレイ・二周目まで楽しめます。", FONT_JA, 10, SUB_INK, Vector2(10.0, 114.0), Vector2(card.size.x - 20.0, 38.0), HORIZONTAL_ALIGNMENT_CENTER)
	sub_msg.add_theme_constant_override("line_spacing", 3)
	card.add_child(sub_msg)

	# 下部のタイトル復帰案内
	_prompt = _label("PRESS ANY KEY TO TITLE", FONT_NUM, 12, VERMILION, Vector2(0.0, size.y - 42.0), Vector2(size.x, 22.0), HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.96))
	_prompt.add_theme_constant_override("outline_size", 5)
	_prompt.modulate.a = 0.0
	_root.add_child(_prompt)

	# 切り替え用のフラッシュ / 暗転幕
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 1.0, 1.0, 1.0)
	_flash.size = size
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

func _draw_card(card : Control) -> void:
	var rect := Rect2(Vector2.ZERO, card.size)
	card.draw_rect(rect, Color(PAPER, 0.95))
	card.draw_rect(rect, VERMILION, false, 1.5)
	card.draw_rect(rect.grow(-4.0), Color(VERMILION, 0.32), false, 1.0)
	for point in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var sx := 1.0 if point.x < rect.get_center().x else -1.0
		var sy := 1.0 if point.y < rect.get_center().y else -1.0
		card.draw_line(point, point + Vector2(11.0 * sx, 0.0), VERMILION, 3.0)
		card.draw_line(point, point + Vector2(0.0, 11.0 * sy), VERMILION, 3.0)
	# 上部の朱の帯ラベル
	var band_w := 148.0
	card.draw_rect(Rect2((card.size.x - band_w) * 0.5, -9.0, band_w, 18.0), VERMILION)

func _label(text : String, font : Font, font_size : int, color : Color, at : Vector2, area : Vector2, align : HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = area
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _play_intro() -> void:
	var tween := create_tween()
	tween.tween_property(_flash, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _process(delta : float) -> void:
	_age += delta
	if _rings.size() >= 2:
		_rings[0].rotation_degrees += 6.0 * delta
		_rings[1].rotation_degrees -= 4.0 * delta
	if not _leaving and _age >= MIN_WAIT:
		_prompt.modulate.a = 0.55 + 0.45 * cos((_age - MIN_WAIT) * 3.5)

func _input(event : InputEvent) -> void:
	if _leaving or _age < MIN_WAIT:
		return
	var pressed : bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	_leave()

func _leave() -> void:
	_leaving = true
	var se := AudioStreamPlayer.new()
	se.stream = CONFIRM_SOUND
	add_child(se)
	SoundManager.play(se)
	_flash.color = Color(0.0, 0.0, 0.0, 0.0)
	var fade := create_tween()
	fade.tween_property(_flash, "color:a", 1.0, 0.5)
	await fade.finished
	finished.emit()
	# 次のシーンへ切り替わるまで暗転幕を保ち、シーン切り替え時に自動で解放させる
