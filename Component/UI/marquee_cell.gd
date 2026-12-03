extends Control
class_name MarqueeCell
## 文字の欄 1 つぶん(REPLAY・PRACTICE の一覧)。入りきらない文字は「…」で切る。
## 流す(set_scrolling(true))ときは、少し待ってから横へ流し、端まで見えたら少し止まって、頭に戻る(くり返す)。
##   var cell := MarqueeCell.make(label, Vector2(幅, 高さ))   # label の文字・色・揃えをそのまま使う
##   cell.show_text("長い名前", 色)
##   cell.set_scrolling(selected)

const WAIT : float = 1.0
const SPEED : float = 26.0
const HOLD : float = 1.0

var label : Label
var _align : HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
var _scrolling : bool = false
var _over : float = 0.0
var _t : float = 0.0

## label を中に入れた欄を作る(label は、まだどこにも足していないもの)
static func make(l : Label, area : Vector2) -> MarqueeCell:
	var cell := MarqueeCell.new()
	cell.size = area
	cell.custom_minimum_size = area
	cell.label = l
	cell._align = l.horizontal_alignment
	cell.add_child(l)
	l.position = Vector2.ZERO
	l.size = area
	cell._measure()
	return cell

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_measure()

func show_text(text : String, color : Color) -> void:
	label.text = text
	label.add_theme_color_override("font_color", color)
	_measure()

func set_color(color : Color) -> void:
	label.add_theme_color_override("font_color", color)

func set_scrolling(on : bool) -> void:
	if on == _scrolling:
		return
	_scrolling = on
	_t = 0.0
	_layout()

## 文字の幅を測って、はみ出す量を決める
func _measure() -> void:
	if label == null:
		return
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font and label.text != "" else 0.0
	_over = maxf(width - size.x, 0.0)
	_t = 0.0
	_layout()

## 入りきるなら、ふつうに置く。入りきらず、流さないなら「…」で切る。流すなら、文字の幅いっぱいにして左へずらす
func _layout() -> void:
	var flowing := _scrolling and _over > 0.5
	label.clip_text = not flowing
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if flowing else TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if flowing else _align
	label.size = Vector2(size.x + (_over if flowing else 0.0), size.y)
	label.position.x = 0.0

func _process(delta : float) -> void:
	if not _scrolling or _over <= 0.5 or not is_visible_in_tree():
		return
	_t += delta
	var cycle := WAIT + _over / SPEED + HOLD
	label.position.x = -clampf((fmod(_t, cycle) - WAIT) * SPEED, 0.0, _over)
