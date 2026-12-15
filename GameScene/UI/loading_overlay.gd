extends CanvasLayer
class_name LoadingOverlay
## ロード画面。閉じたシャッターや暗転の上に出して、そのあいだに PreloadCache でゲームのリソースを読み込む。
## 見た目はタイトルと同じ: 墨の帯に、明朝の「NOW LOADING」、朱の細いゲージ、回る輪。
##   await LoadingOverlay.run(get_tree())   … 読み込みが終わって、画面が消えるまで待つ(もう読み込んでいたら、すぐ戻る)

const _Preload := preload("res://Component/Scene/preload_cache.gd")
const TITLE_FONT := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const SMALL_FONT := preload("res://Assets/Fonts/micronian.ttf")

## 1フレームで読み込みに使う時間(マイクロ秒)。大きいほど早く終わるが、画面の動きがかくつく
const BUDGET_USEC : int = 14000
## 読み込みがすぐ終わっても、この時間は出しておく(ちらつかないように)
const MIN_TIME : float = 0.6
## Tips を読ませるときに出しておく時間(秒)。読み込みが終わっていれば、ボタンを押すと先へ進む
const TIPS_TIME : float = 4.0

## ロード画面の Tips。出すたびに、上から順に1つずつ
const TIPS : Array[String] = [
	"イグナイト中にザコ敵を倒すと、\nその敵が撃った弾が全部スコアアイテムになる！",
	"弾をギリギリでかすめる(グレイズ)と、\n炎がたまる。",
	"被弾すると一撃でやられる。\n炎はイグナイトを使える回数。",
	"イグナイトは、まわりの弾を跳ね返して\n敵にぶつけることができる。",
	"イグナイトのボタンを長押しすると、\n炎を全部使うMAXイグナイトになる。",
	"弾に当たった瞬間にイグナイトを押すと、\n被弾せずに切り返せることがある。",
	"低速移動を使うと、\n弾のすき間を細かくよけられる。",
]
## 次に出す Tips の番号(ゲームを起動しているあいだ覚えておく)
static var _next_tip : int = 0

const PAPER := Color(1.0, 0.99, 0.97)
const INK := Color(0.1, 0.07, 0.07)
const VERMILION := Color(0.85, 0.16, 0.07)

signal finished

var _bar : ColorRect
var _bar_width : float = 0.0
var _percent : Label
var _ring : Control
var _root : Control
var _progress : float = 0.0
var _shown : float = 0.0
var _time : float = 0.0
## もう読み込んである: 読み込まずに、出すだけ
var _skip_load : bool = false
## Tips を読めるあいだ出しておく
var _read_tips : bool = false
var _skip_hint : Label

## ロード画面を出して読み込み、終わるまで待つ
## force: もう読み込んでいても、ロード画面を少しのあいだ出す(プラクティスで、始める前にひと呼吸おくため)
## read_tips: Tips を読めるように、長めに出しておく(読み込みが終わっていれば、ボタンで先へ進める)
static func run(tree : SceneTree, force : bool = false, read_tips : bool = false) -> void:
	if _Preload.is_warm() and not force:
		return
	var overlay : CanvasLayer = (load("res://GameScene/UI/loading_overlay.gd") as GDScript).new()
	overlay.set("_skip_load", _Preload.is_warm())
	overlay.set("_read_tips", read_tips or not _Preload.is_warm()) # はじめての読み込みでも、読めるようにする
	tree.root.add_child(overlay)
	await overlay.finished

func _ready() -> void:
	layer = 120 # シャッター(90〜99)より手前
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	if _skip_load:
		_progress = 1.0
	else:
		_Preload.begin()

func _build() -> void:
	var size := get_viewport().get_visible_rect().size
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.size = size
	add_child(_root)
	# 真ん中の墨の帯
	var band := ColorRect.new()
	band.color = Color(INK, 0.92)
	band.size = Vector2(size.x, 92.0)
	band.position = Vector2(0.0, size.y * 0.5 - 46.0)
	_root.add_child(band)
	for y in [band.position.y, band.position.y + band.size.y - 1.0]:
		var line := ColorRect.new()
		line.color = VERMILION
		line.size = Vector2(size.x, 1.0)
		line.position = Vector2(0.0, y)
		_root.add_child(line)
	# 回る輪(墨の帯の左)
	_ring = Control.new()
	_ring.position = Vector2(40.0, size.y * 0.5)
	_ring.draw.connect(_draw_ring)
	_root.add_child(_ring)
	var title := Label.new()
	title.text = "NOW LOADING"
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PAPER)
	title.position = Vector2(72.0, size.y * 0.5 - 30.0)
	_root.add_child(title)
	# 朱の細いゲージ
	_bar_width = size.x - 72.0 - 30.0
	var back := ColorRect.new()
	back.color = Color(PAPER, 0.18)
	back.size = Vector2(_bar_width, 2.0)
	back.position = Vector2(72.0, size.y * 0.5 + 12.0)
	_root.add_child(back)
	_bar = ColorRect.new()
	_bar.color = VERMILION
	_bar.size = Vector2(0.0, 2.0)
	_bar.position = back.position
	_root.add_child(_bar)
	_percent = Label.new()
	_percent.add_theme_font_override("font", SMALL_FONT)
	_percent.add_theme_font_size_override("font_size", 10)
	_percent.add_theme_color_override("font_color", Color(PAPER, 0.7))
	_percent.position = Vector2(72.0, size.y * 0.5 + 18.0)
	_root.add_child(_percent)
	_build_tips(size, band.position.y + band.size.y + 10.0)
	_root.modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(_root, "modulate:a", 1.0, 0.15)

## 墨の帯の下の Tips
func _build_tips(size : Vector2, top : float) -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Yu Gothic UI", "Meiryo", "Hiragino Sans", "Noto Sans CJK JP", "MS Gothic"])
	font.font_weight = 700
	var panel := ColorRect.new()
	panel.color = Color(INK, 0.92)
	panel.size = Vector2(size.x - 32.0, 66.0)
	panel.position = Vector2(16.0, top)
	_root.add_child(panel)
	var head := Label.new()
	head.text = "TIPS"
	head.add_theme_font_override("font", SMALL_FONT)
	head.add_theme_font_size_override("font_size", 10)
	head.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	head.position = Vector2(10.0, 5.0)
	panel.add_child(head)
	var body := Label.new()
	body.text = TIPS[_next_tip % TIPS.size()]
	_next_tip += 1
	body.add_theme_font_override("font", font)
	body.add_theme_font_size_override("font_size", 12)
	body.add_theme_color_override("font_color", PAPER)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.position = Vector2(0.0, 18.0)
	body.size = Vector2(panel.size.x, 44.0)
	panel.add_child(body)
	_skip_hint = Label.new()
	_skip_hint.text = "ボタンで進む"
	_skip_hint.add_theme_font_override("font", font)
	_skip_hint.add_theme_font_size_override("font_size", 9)
	_skip_hint.add_theme_color_override("font_color", Color(PAPER, 0.6))
	_skip_hint.position = Vector2(panel.size.x - 66.0, 3.0)
	_skip_hint.visible = false
	panel.add_child(_skip_hint)

## 読み込みが終わっていれば、ボタンを押すと、Tips の時間を待たずに進む
func _input(event : InputEvent) -> void:
	if not _read_tips or _progress < 1.0 or _time < MIN_TIME:
		return
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
		_read_tips = false
		get_viewport().set_input_as_handled()

func _draw_ring() -> void:
	var spin := _time * 4.0
	_ring.draw_arc(Vector2.ZERO, 13.0, spin, spin + PI * 1.4, 24, VERMILION, 2.0, true)
	_ring.draw_arc(Vector2.ZERO, 8.0, -spin * 1.4, -spin * 1.4 + PI, 18, Color(PAPER, 0.6), 1.2, true)

func _process(delta : float) -> void:
	_time += delta
	_ring.queue_redraw()
	if _progress < 1.0:
		_progress = _Preload.step(BUDGET_USEC)
	_shown = move_toward(_shown, _progress, delta * 2.5) # ゲージは、なめらかに伸ばす
	_bar.size.x = _bar_width * _shown
	_percent.text = "%3d%%" % int(round(_shown * 100.0))
	_skip_hint.visible = _read_tips and _progress >= 1.0 and _time >= MIN_TIME
	if _progress >= 1.0 and _shown >= 1.0 and _time >= (TIPS_TIME if _read_tips else MIN_TIME):
		set_process(false)
		var fade := create_tween()
		fade.tween_interval(0.12)
		fade.tween_property(_root, "modulate:a", 0.0, 0.18)
		await fade.finished
		finished.emit()
		queue_free()
