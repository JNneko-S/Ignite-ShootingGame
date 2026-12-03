extends CanvasLayer
## ステージの始まりに、画面の左下へ出すステージ名(「STAGE 1 : 渡牙 -基地-」)。
##   ・細い線が左から伸びる → 文字が左から、すっと出る → しばらく残って → 薄れて消える
##   ・文字の後ろには、左が濃く右へ消えていく、暗い帯(背景の上でも読めるように)
##   ・EX(Sea Ice)は、氷の水色。ほかは、ロゴと同じ朱色
## StageRunner が、ステージを最初から始めたときに show_for() で出す(途中から始めたときは出さない)。

const FONT_JA := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const FONT_NUM := preload("res://Assets/Fonts/micronian.ttf")
const GRADIENT := preload("res://Component/UI/logo_gradient_text.gdshader")

## シーンのファイル名 → [番号の札, ステージ名, 氷の色か]
const TITLES := {
	"stage1": ["STAGE 1", "渡牙 -基地-", false],
	"stage2": ["STAGE 2", "The Genius of the Ruined Track", false],
	"stage3": ["STAGE 3", "大空を穿つ黒丸", false],
	"stage_sea_ice": ["STAGE EX", "吹雪、深海、台風", true],
	"stage4": ["STAGE 4", "流牙 -決戦-", false],
}

## 文字の左下の位置(画面の px)。イグナイトのゲージ(画面のいちばん下)の、少し上
const ORIGIN := Vector2(10.0, 404.0)
## 残っている時間(秒)
const HOLD_TIME := 3.6

var _root : Control
var _line : float = 0.0 # 下線の伸び(0〜1)
var _text_w : float = 0.0
var _accent : Color
var _t : float = 0.0

## このシーンのステージ名を出す。名前のないシーン(テスト用など)では、何もしない
static func show_for(node : Node) -> void:
	var scene := node.get_tree().current_scene
	if scene == null:
		return
	var key := scene.scene_file_path.get_file().get_basename()
	if not TITLES.has(key):
		return
	var caption = load("res://Component/Stage/stage_caption.gd").new()
	caption.setup(TITLES[key])
	scene.add_child(caption)

func setup(entry : Array) -> void:
	layer = 6
	_accent = Color(0.55, 0.9, 1.0) if entry[2] else Color(1.0, 0.45, 0.2)
	_root = _Draw.new()
	_root.owner_caption = self
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.position = ORIGIN
	_root.modulate.a = 1.0
	add_child(_root)
	var tag := _label(str(entry[0]), FONT_NUM, 10, _accent.lerp(Color.WHITE, 0.35))
	var colon := _label(":", FONT_NUM, 10, Color(1, 1, 1, 0.8))
	var name_label := _label(str(entry[1]), FONT_JA, 14, Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = GRADIENT
	if entry[2]:
		mat.set_shader_parameter("top_color", Color(1.0, 1.0, 1.0))
		mat.set_shader_parameter("bottom_color", Color(0.35, 0.8, 1.0))
	else:
		mat.set_shader_parameter("top_color", Color(1.0, 0.95, 0.85))
		mat.set_shader_parameter("bottom_color", Color(1.0, 0.45, 0.2))
	mat.set_shader_parameter("top_y", 4.0)
	mat.set_shader_parameter("bottom_y", 17.0)
	name_label.material = mat
	# 横に並べる(文字の大きさが違うので、下をそろえる)
	var x := 0.0
	for part in [[tag, 3.0], [colon, 3.0], [name_label, 0.0]]:
		var label := part[0] as Label
		var font := label.get_theme_font("font")
		var font_size := label.get_theme_font_size("font_size")
		var w := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		label.size = Vector2(w + 2.0, 20.0)
		label.position = Vector2(x, -20.0)
		label.modulate.a = 0.0
		_root.add_child(label)
		x += w + 6.0 + float(part[1])
	_text_w = x

func _label(text : String, font : Font, font_size : int, color : Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.04))
	label.add_theme_constant_override("outline_size", 4)
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _ready() -> void:
	var t := create_tween()
	t.tween_property(self, "_line", 1.0, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	# 文字は、少し遅れて、左から順にすっと出る
	var i := 0
	for child in _root.get_children():
		var label := child as Label
		if label == null:
			continue
		var to_x := label.position.x
		label.position.x = to_x - 18.0
		var p := create_tween().set_parallel(true)
		p.tween_property(label, "modulate:a", 1.0, 0.35).set_delay(0.2 + 0.1 * i)
		p.tween_property(label, "position:x", to_x, 0.45).set_delay(0.2 + 0.1 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		i += 1
	# 残って、左へ少し流れながら消える
	var out := create_tween().set_parallel(true)
	out.tween_property(_root, "modulate:a", 0.0, 0.8).set_delay(HOLD_TIME)
	out.tween_property(_root, "position:x", ORIGIN.x - 12.0, 0.8).set_delay(HOLD_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	out.chain().tween_callback(queue_free)

func _process(delta : float) -> void:
	_t += delta
	_root.queue_redraw()

## 帯と下線を描く(文字の後ろ)
class _Draw extends Control:
	var owner_caption

	func _draw() -> void:
		var c = owner_caption
		var w : float = c._text_w + 40.0
		var line : float = c._line
		# 暗い帯: 左が濃く、右へ消えていく
		var steps := 24
		for k in steps:
			var a := 0.55 * (1.0 - float(k) / steps) * line
			var x0 := w * line * float(k) / steps
			var x1 := w * line * float(k + 1) / steps
			draw_rect(Rect2(Vector2(x0 - 10.0, -24.0), Vector2(x1 - x0, 30.0)), Color(0.02, 0.02, 0.04, a))
		# 下線(左から伸びる)と、その先の菱形
		var end := Vector2((c._text_w - 4.0) * line, 3.0)
		draw_line(Vector2(-10.0, 3.0), end, Color(c._accent, 0.95), 1.5)
		draw_line(Vector2(-10.0, 5.0), end * Vector2(0.6, 1.0) + Vector2(0, 2.0), Color(c._accent, 0.35), 1.0)
		var d := 3.0
		draw_colored_polygon(PackedVector2Array([end + Vector2(0, -d), end + Vector2(d, 0), end + Vector2(0, d), end + Vector2(-d, 0)]), Color(1, 1, 1, 0.9 * line))
		# 下線の上を、光が一度だけ走る
		var run : float = clampf((c._t - 0.5) / 0.6, 0.0, 1.0)
		if run > 0.0 and run < 1.0:
			var at := Vector2(lerpf(-10.0, end.x, run), 3.0)
			draw_circle(at, 2.5, Color(1, 1, 1, 0.9 * sin(run * PI)))
