extends CanvasLayer
class_name LoadingOverlay
## ロード画面。閉じたシャッターや暗転の上に出して、そのあいだに PreloadCache でゲームのリソースを読み込む。
## 見た目はタイトルと同じ: 墨の帯に、明朝の「NOW LOADING」、朱の細いゲージ、回る輪。
##   await LoadingOverlay.run(get_tree())   … 読み込みが終わって、画面が消えるまで待つ(もう読み込んでいたら、すぐ戻る)

const _Preload := preload("res://Component/Scene/preload_cache.gd")
const _WebBuild := preload("res://Component/Settings/web_build.gd")
const _WebWarmup := preload("res://Component/Scene/web_warmup.gd")
const TITLE_FONT := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const SMALL_FONT := preload("res://Assets/Fonts/micronian.ttf")

## 1フレームで読み込みに使う時間(マイクロ秒)。大きいほど早く終わるが、画面の動きがかくつく
const BUDGET_USEC : int = 14000
## Web 版はロード画面中の処理予算を広げて、事前読み込みを短時間で終わらせる
const WEB_BUDGET_USEC : int = 32000
## 読み込みがすぐ終わっても、この時間は出しておく(ちらつかないように)
const MIN_TIME : float = 0.6
const WEB_MIN_TIME : float = 0.35
## Tips を読ませるときに出しておく時間(秒)。読み込みが終わっていれば、ボタンを押すと先へ進む
const TIPS_TIME : float = 4.0
const WEB_TIPS_TIME : float = 1.5

## ロード画面の Tips。出すたびに、上から順に1つずつ
const TIPS : Array[String] = [
	"イグナイト中にザコ敵を倒すと、\nその敵が撃った弾が全部スコアアイテムになる！",
	"弾をギリギリでかすめる(グレイズ)と、\n炎がたまる。",
	"炎は体力でもあり、\nイグナイトを使える回数でもある。",
	"止まるか、ゆっくり動きながらイグナイトすると、\n円が大きくなり、まわりの弾をまとめて焼ける。",
	"動きながらイグナイトすると跡が鏡になる。\n横か縦かで、弾の返る向きが変わる。",
	"イグナイトのボタンを長押しすると、\n炎を全部使うMAXイグナイトになる。",
	"弾に当たった瞬間にイグナイトを押すと、\n被弾せずに切り返せることがある。",
	"低速移動を使うと、\n弾のすき間を細かくよけられる。",
	"イグナイトの跡を通したショットは敵を貫通する。\n跡が残っていれば、効果が切れた後でも使える。",
	"縦に動きながら左右に寄ると、\n寄った側へ弾が返る。",
	"イグナイトの炎は、\n敵のレーザーも止める。",
	"弾を焼いたり返したりすると、\n炎が少し戻る。",
	"返した弾やイグナイトで敵を倒すと、\n炎を取り戻すアイテムが落ちる。",
	"雑魚列車は、全車両を壊さないと\n炎を取り戻すアイテムを落とさない。",
	"Lv5のMAXイグナイトを出すと、\nショットが1段階強くなる。被弾すると戻る。",
	"イグナイトが切れた直後は、\n少しのあいだ無敵になる。",
	"放っておいた敵は怒る。\n赤い印の敵から撃ち落とそう。",
	"本編で受けたボスの攻撃は、\nプラクティスで練習できるようになる。",
	"黒い弾は焼けず、返せない。\nなぜ炎を拒むのかは、謎に包まれている……",
]
## 次に出す Tips の番号(ゲームを起動しているあいだ覚えておく)。-1 なら、まだ決めていない(起動して最初の1個は、ランダム)
static var _next_tip : int = -1

const PAPER := Color(1.0, 0.99, 0.97)
const INK := Color(0.1, 0.07, 0.07)
const VERMILION := Color(0.85, 0.16, 0.07)

signal finished

var _bar : ColorRect
var _bar_width : float = 0.0
var _percent : Label
var _status : Label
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
## Web 版の GPU シェーダー・パーティクル・音声ウォームアップ
var _warmup : RefCounted = null
var _preload_done : bool = false
## 暗転の上で出さないとき(Web 初回 START 時など)は不透明な黒背景で裏を隠す
var _opaque_bg : bool = false

## ロード画面を出して読み込み、終わるまで待つ
## force: もう読み込んでいても、ロード画面を少しのあいだ出す(プラクティスで、始める前にひと呼吸おくため)
## read_tips: Tips を読めるように、長めに出しておく(読み込みが終わっていれば、ボタンで先へ進める)
## opaque_bg: 背景を不透明な黒で覆う(裏で WebGL2 ウォームアップを行うときなど)
static func run(tree : SceneTree, force : bool = false, read_tips : bool = false, opaque_bg : bool = false) -> void:
	var already_ready : bool = _Preload.is_warm() and _WebWarmup.is_done()
	if already_ready and not force:
		return
	var overlay : CanvasLayer = (load("res://GameScene/UI/loading_overlay.gd") as GDScript).new()
	overlay.set("_skip_load", already_ready)
	overlay.set("_read_tips", read_tips or not already_ready) # はじめての読み込みでも、読めるようにする
	overlay.set("_opaque_bg", opaque_bg or (not _WebWarmup.is_done()))
	tree.root.add_child(overlay)
	await overlay.finished

func _ready() -> void:
	layer = 120 # シャッター(90〜99)より手前
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	if _skip_load:
		_preload_done = true
		_progress = 1.0
	else:
		_preload_done = _Preload.is_warm()
		if not _preload_done:
			_Preload.begin()
		if not _WebWarmup.is_done():
			_warmup = _WebWarmup.new()
			_warmup.call("begin", get_tree())

func _exit_tree() -> void:
	if _warmup:
		_warmup.call("cleanup")
		_warmup = null

func _build() -> void:
	var size := get_viewport().get_visible_rect().size
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.size = size
	add_child(_root)
	if _opaque_bg:
		var backdrop := ColorRect.new()
		backdrop.color = Color(0.05, 0.03, 0.03, 1.0)
		backdrop.size = size
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(backdrop)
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
	_status = Label.new()
	_status.add_theme_font_override("font", SMALL_FONT)
	_status.add_theme_font_size_override("font_size", 9)
	_status.add_theme_color_override("font_color", Color(PAPER, 0.55))
	_status.position = Vector2(124.0, size.y * 0.5 + 19.0)
	_status.size = Vector2(size.x - 154.0, 14.0)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_status)
	_build_tips(size, band.position.y + band.size.y + 10.0)
	_root.modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(_root, "modulate:a", 1.0, 0.15)

## 墨の帯の下の Tips: タイトルの板と同じ「紙に朱の枠」。左上に朱の見出し、右上に何番目か
func _build_tips(size : Vector2, top : float) -> void:
	var pool : Array[String] = TIPS
	if _WebBuild.is_web():
		pool = []
		for tip in TIPS:
			if not tip.contains("プラクティス") and not tip.contains("黒い弾"):
				pool.append(tip)
	if _next_tip < 0:
		# ゲームの乱数(リプレイがたどる順番)を進めないように、専用の乱数を使う
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		_next_tip = rng.randi_range(0, pool.size() - 1)
	var index := _next_tip % pool.size()
	_next_tip += 1

	var panel := Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size = Vector2(size.x - 24.0, 80.0)
	panel.position = Vector2(12.0, top + 6.0)
	_root.add_child(panel)
	panel.draw.connect(func() -> void: _draw_tip_paper(panel))

	var head := _tip_label(panel, "TIPS", 11, PAPER, Vector2(14.0, -8.0), Vector2(52.0, 17.0))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var count := _tip_label(panel, "%02d / %02d" % [index + 1, pool.size()], 9, Color(INK, 0.5),
		Vector2(panel.size.x - 72.0, 7.0), Vector2(62.0, 12.0))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var body := _tip_label(panel, pool[index], 12, INK, Vector2(8.0, 20.0), Vector2(panel.size.x - 16.0, 44.0))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_constant_override("line_spacing", 3)
	_skip_hint = _tip_label(panel, "ボタンで進む ▶", 9, VERMILION, Vector2(panel.size.x - 112.0, 62.0), Vector2(102.0, 12.0))
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.visible = false

func _tip_label(parent : Control, text : String, font_size : int, color : Color, at : Vector2, area : Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", TITLE_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = at
	label.size = area
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _draw_tip_paper(panel : Control) -> void:
	var rect := Rect2(Vector2.ZERO, panel.size)
	panel.draw_rect(rect, Color(PAPER, 0.97))
	panel.draw_rect(rect, VERMILION, false, 1.0)
	panel.draw_rect(rect.grow(-3.0), Color(VERMILION, 0.35), false, 1.0)
	# 四隅の朱の印
	for point in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var sx := 1.0 if point.x < rect.get_center().x else -1.0
		var sy := 1.0 if point.y < rect.get_center().y else -1.0
		panel.draw_line(point, point + Vector2(9.0 * sx, 0.0), VERMILION, 3.0)
		panel.draw_line(point, point + Vector2(0.0, 9.0 * sy), VERMILION, 3.0)
	# 見出しの朱の札
	panel.draw_rect(Rect2(14.0, -8.0, 52.0, 17.0), VERMILION)

## 読み込みが終わっていれば、ボタンや画面タップで、Tips の時間を待たずに進む
func _input(event : InputEvent) -> void:
	var min_t := WEB_MIN_TIME if _WebBuild.is_web() else MIN_TIME
	if not _read_tips or _progress < 1.0 or _time < min_t:
		return
	var tapped := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	var pressed := (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	if tapped or pressed:
		_read_tips = false
		get_viewport().set_input_as_handled()

func _draw_ring() -> void:
	var spin := _time * 4.0
	_ring.draw_arc(Vector2.ZERO, 13.0, spin, spin + PI * 1.4, 24, VERMILION, 2.0, true)
	_ring.draw_arc(Vector2.ZERO, 8.0, -spin * 1.4, -spin * 1.4 + PI, 18, Color(PAPER, 0.6), 1.2, true)

func _process(delta : float) -> void:
	_time += delta
	_ring.queue_redraw()
	var is_web := _WebBuild.is_web()
	var min_t := WEB_MIN_TIME if is_web else MIN_TIME
	var tips_t := WEB_TIPS_TIME if is_web else TIPS_TIME
	if _progress < 1.0:
		var has_warmup := _warmup != null
		var preload_weight := 0.55 if has_warmup else 1.0
		if not _preload_done:
			var p := _Preload.step(WEB_BUDGET_USEC if is_web else BUDGET_USEC)
			_progress = p * preload_weight
			if _status:
				_status.text = "LOADING ASSETS"
			if p >= 1.0:
				_preload_done = true
				if not has_warmup:
					_progress = 1.0
		elif has_warmup:
			var w : float = float(_warmup.call("step"))
			_progress = preload_weight + w * (1.0 - preload_weight)
			if _status:
				_status.text = "PREPARING SHADERS" if w < 1.0 else "READY"
			if w >= 1.0:
				_warmup = null
				_progress = 1.0
	_shown = move_toward(_shown, _progress, delta * (5.0 if is_web else 2.5)) # ゲージは、なめらかに伸ばす
	_bar.size.x = _bar_width * _shown
	_percent.text = "%3d%%" % int(round(_shown * 100.0))
	if _status and _progress >= 1.0 and _status.text != "READY":
		_status.text = "READY"
	_skip_hint.visible = _read_tips and _progress >= 1.0 and _time >= min_t
	if _progress >= 1.0 and _shown >= 1.0 and _time >= (tips_t if _read_tips else min_t):
		set_process(false)
		var fade := create_tween()
		fade.tween_interval(0.05 if is_web else 0.12)
		fade.tween_property(_root, "modulate:a", 0.0, 0.12 if is_web else 0.18)
		await fade.finished
		finished.emit()
		queue_free()
