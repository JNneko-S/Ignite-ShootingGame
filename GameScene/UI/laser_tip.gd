extends CanvasLayer
class_name LaserTip
## 敵のレーザー(BeamShooter)が初めて予告線を出したとき、画面の上のほうに小さく出す TIPS。
## 「レーザーはイグナイトで跳ね返せない。でもイグナイトの炎(焼却範囲)で相殺できる」を伝える(全機体)。
##   ・ゲームを起動しているあいだに一度だけ(全難易度・プラクティスも)。自機が隠れている演出中は出さない
##   ・自機の回避帯と重ならないよう画面上部(EasyGuide 帯)に出し、自機が近づいたら半透明に薄くする
##   ・機体ごとの MAXイグナイトの止め方(PHOENIX のレーザー、BASTION のバリア)も添える

## 出しておく秒数と、出る・消える時間
const SHOW_TIME : float = 4.5
const FADE_TIME : float = 0.35
## 文の真ん中の高さ(画面の高さに対する割合: ボスHPバーの下、自機の回避帯より上)
const CENTER_Y : float = 0.17

static var _shown : bool = false

## レーザーが予告線を出した(BeamShooter が呼ぶ)
static func notify(from : Node) -> void:
	if _shown or from == null or not from.is_inside_tree():
		return
	var tree := from.get_tree()
	var player := tree.get_first_node_in_group("player") as Player
	if player == null or not player.visible or player.ignite_blocked():
		return
	var text := _text_for(player)
	if text == "":
		return
	_shown = true
	var tip := LaserTip.new()
	tip._text = text
	tree.current_scene.add_child(tip)

static func _text_for(player : Player) -> String:
	var head := "[color=#ff7a6a]敵のレーザー[/color]は跳ね返せないが、\n[color=#ffc04d]イグナイトの炎(低速で大円)[/color]で相殺できる！"
	if player is BastionPlayer:
		return head + "\n[color=#9be8ff](MAXバリアでも止められる)[/color]"
	if player is VespaPlayer:
		return head
	return head + "\n[color=#ffd27a](MAXレーザーでも相殺可)[/color]"

## テスト用: 一度出した記録を消す
static func reset_shown() -> void:
	_shown = false

var _text : String = ""
var _panel : PanelContainer
var _player : Player
var _base_alpha : float = 0.0
var _near_alpha : float = 1.0

func _process(delta : float) -> void:
	if _panel == null:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	var wanted := 1.0
	if is_instance_valid(_player) and _player.visible:
		var p_canvas := _player.get_global_transform_with_canvas().origin
		var rect := Rect2(_panel.position, _panel.size).grow(28.0)
		if rect.has_point(p_canvas):
			wanted = 0.25 # 自機が近づいたら薄くして視界を塞がない
	_near_alpha = move_toward(_near_alpha, wanted, delta * 5.0)
	_panel.modulate.a = _base_alpha * _near_alpha

func _ready() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.1, 0.6)
	style.border_color = Color(1.0, 0.45, 0.35, 0.7)
	style.border_width_left = 2
	style.set_corner_radius_all(2)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 2
	style.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	panel.add_child(box)
	var header := Label.new()
	header.text = "TIPS"
	var header_settings := LabelSettings.new()
	header_settings.font = load("res://Assets/Fonts/micronian.ttf")
	header_settings.font_size = 7
	header_settings.font_color = Color(1.0, 0.55, 0.45)
	header.label_settings = header_settings
	box.add_child(header)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Yu Gothic UI", "Meiryo", "Hiragino Sans", "Noto Sans CJK JP", "MS Gothic"])
	font.font_weight = 700
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	body.add_theme_font_override("normal_font", font)
	body.add_theme_font_size_override("normal_font_size", 9)
	body.add_theme_color_override("default_color", Color(1, 1, 1, 0.95))
	body.add_theme_constant_override("outline_size", 3)
	body.add_theme_color_override("font_outline_color", Color.BLACK)
	body.text = _text
	box.add_child(body)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = panel
	add_child(panel)
	panel.modulate.a = 0.0
	await get_tree().process_frame
	if not is_inside_tree():
		return
	panel.reset_size()
	var view := get_viewport().get_visible_rect().size
	panel.position = Vector2((view.x - panel.size.x) * 0.5, view.y * CENTER_Y - panel.size.y * 0.5).round()
	var tween := create_tween()
	tween.tween_property(self, "_base_alpha", 0.88, FADE_TIME)
	tween.tween_interval(SHOW_TIME)
	tween.tween_property(self, "_base_alpha", 0.0, FADE_TIME)
	tween.tween_callback(queue_free)
