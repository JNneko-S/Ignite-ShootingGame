extends CanvasLayer
## ステージ開始時の章タイトル演出（A×C『墨韻・光陰』スタイル）。
##   ・斜めの白光カーテンが右帯を切り裂き、一瞬だけ「白地・漆黒の縦書き二字＋朱の落款」を刻む
##   ・白光が墨霧へ滲み消えると同時に、二字が「墨地・生成り白」へ陰陽反転
##   ・反転直後、左側の余白へ6行の縦書き口上を一気に結像（操作ロックなし・約4.4秒で煙のように退場）
## StageRunner がステージを最初から始めたときに show_for() で出す。

const FONT_JA := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const FONT_NUM := preload("res://Assets/Fonts/micronian.ttf")
const FX_SHADER := preload("res://Shaders/chapter_caption_fx.gdshader")

## シーンのファイル名 → ステージ章データ
const CHAPTERS := {
	"stage1": {
		"sub": "STAGE I",
		"en": "CROSSING THE FANG",
		"kanji": ["渡", "牙"],
		"seal": "壱",
		"ice": false,
		"accent": Color(0.76, 0.21, 0.16),
		"lines": [
			"猛る牙を前に、退く事は容易い。",
			"距離を取り、傷を避け続ければ、",
			"あるいは一時は永らえる事も出来よう。",
			"だが、牙の懐へ身を投じる者だけが、",
			"敵の刃を己の鏡へと変える術を知る。",
			"越えるべきは戦線ではなく、竦む己だ。",
		],
	},
	"stage1_mirror": {
		"sub": "STAGE I",
		"en": "CROSSING THE FANG",
		"kanji": ["渡", "牙"],
		"seal": "壱",
		"ice": false,
		"accent": Color(0.76, 0.21, 0.16),
		"lines": [
			"猛る牙を前に、退く事は容易い。",
			"距離を取り、傷を避け続ければ、",
			"あるいは一時は永らえる事も出来よう。",
			"だが、牙の懐へ身を投じる者だけが、",
			"敵の刃を己の鏡へと変える術を知る。",
			"越えるべきは戦線ではなく、竦む己だ。",
		],
	},
	"stage2": {
		"sub": "STAGE II",
		"en": "NATURE OF STEEL",
		"kanji": ["特", "質"],
		"seal": "弐",
		"ice": false,
		"accent": Color(0.76, 0.31, 0.15),
		"lines": [
			"誰もが自らの特質を、",
			"生まれ持った枷のように語るものだ。",
			"敷かれた鉄路を辿るだけの生ならば、",
			"迷う事も、砕かれる事もないだろう。",
			"だが、真の特質とは与えられた型ではない。",
			"抗えぬ質量を前に、なお折れぬ在り方にある。",
		],
	},
	"stage2_mirror": {
		"sub": "STAGE II",
		"en": "NATURE OF STEEL",
		"kanji": ["特", "質"],
		"seal": "弐",
		"ice": false,
		"accent": Color(0.76, 0.31, 0.15),
		"lines": [
			"誰もが自らの特質を、",
			"生まれ持った枷のように語るものだ。",
			"敷かれた鉄路を辿るだけの生ならば、",
			"迷う事も、砕かれる事もないだろう。",
			"だが、真の特質とは与えられた型ではない。",
			"抗えぬ質量を前に、なお折れぬ在り方にある。",
		],
	},
	"stage3": {
		"sub": "STAGE III",
		"en": "THE DARK SPHERE",
		"kanji": ["玄", "丸"],
		"seal": "参",
		"ice": false,
		"accent": Color(0.68, 0.19, 0.31),
		"lines": [
			"人は光のみを正とし、",
			"底知れぬ黒をただ恐れるものだ。",
			"蒼穹を覆う黒き翼の群れは、",
			"己の輪郭さえ曖昧にしてゆく。",
			"だが、極まった玄の静寂に身を置いてこそ、",
			"焼き尽くすべき一点の核が見えてくる。",
		],
	},
	"stage4": {
		"sub": "FINAL STAGE",
		"en": "TORRENT OF FANGS",
		"kanji": ["流", "牙"],
		"seal": "肆",
		"ice": false,
		"accent": Color(0.82, 0.16, 0.14),
		"lines": [
			"砕いたはずの牙は途絶える事なく、",
			"やがて大河の如き奔流となる。",
			"流れに逆らい力を誇るも自由、",
			"呑まれて灰に還るもまた一つの結末だ。",
			"だが、真に流れを制するとは、",
			"牙の渦中でなお、己の焔を澄ませる事にある。",
		],
	},
	"stage_sea_ice": {
		"sub": "EXTRA STAGE",
		"en": "ETERNAL CROSSING",
		"kanji": ["往", "来"],
		"seal": "外",
		"ice": true,
		"accent": Color(0.32, 0.72, 0.84),
		"lines": [
			"凍てつく深海と白き嵐の狭間に、",
			"終着と呼べる岸など存在しない。",
			"往けば還り、還ればまた往く――",
			"無為にも見えるその反復を、人は徒労と呼ぶ。",
			"だが、幾度もの往来を経た翼だけが、",
			"境界の向こう側へ辿り着く資格を持つ。",
		],
	},
}

const DIAG_TOP_RATIO := 0.69
const DIAG_BOT_RATIO := 0.60
const TOTAL_DURATION := 4.45

var _data : Dictionary = {}
var _fx_rect : ColorRect
var _fx_mat : ShaderMaterial
var _overlay : _CaptionOverlay
var _t : float = 0.0
var _motes : Array[Dictionary] = []

## このシーンの章タイトルを出す。登録のないシーン(テスト用など)では何もしない
static func show_for(node : Node) -> void:
	var scene := node.get_tree().current_scene
	if scene == null:
		return
	var key := scene.scene_file_path.get_file().get_basename()
	if not CHAPTERS.has(key):
		return
	var caption = load("res://Component/Stage/stage_caption.gd").new()
	caption.setup(CHAPTERS[key])
	scene.add_child(caption)

func setup(entry : Dictionary) -> void:
	layer = 6
	_data = entry
	var view := Vector2(336.0, 448.0)
	if is_inside_tree():
		view = get_viewport().get_visible_rect().size

	# 1) 斜光反転＋墨霧＋フィルム粒子シェーダー層
	_fx_rect = ColorRect.new()
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = FX_SHADER
	var is_ice : bool = bool(_data.get("ice", false))
	_fx_mat.set_shader_parameter("paper_color", Color(0.88, 0.96, 0.99) if is_ice else Color(0.955, 0.932, 0.895))
	_fx_mat.set_shader_parameter("ink_color", Color(0.020, 0.036, 0.052) if is_ice else Color(0.028, 0.024, 0.034))
	_fx_mat.set_shader_parameter("diag_top_x", DIAG_TOP_RATIO)
	_fx_mat.set_shader_parameter("diag_bot_x", DIAG_BOT_RATIO)
	_fx_rect.material = _fx_mat
	add_child(_fx_rect)

	# 2) 縦書き二字・朱の落款・極細斜め線・6行縦書き口上の描画層
	_overlay = _CaptionOverlay.new()
	_overlay.owner_caption = self
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)

	# 3) 静かに昇る微細な灰／氷晶の粒子
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(_data.get("sub", "I")))
	for i in 18:
		_motes.append({
			"x": rng.randf_range(16.0, view.x - 16.0),
			"y": rng.randf_range(36.0, view.y - 72.0),
			"r": rng.randf_range(0.6, 1.5),
			"vy": rng.randf_range(-16.0, -7.0),
			"vx": rng.randf_range(-3.0, 3.0),
			"a": rng.randf_range(0.14, 0.30),
			"ph": rng.randf_range(0.0, TAU),
		})

func _process(delta : float) -> void:
	_t += delta
	if _t >= TOTAL_DURATION:
		queue_free()
		return
	if _fx_mat:
		var ink_in := _ease_out(clampf(_t / 0.45, 0.0, 1.0))
		var exit_u := clampf((_t - 3.45) / 0.95, 0.0, 1.0)
		var exit_fade := 1.0 - _ease_in_out(exit_u)
		var light_cut := _ease_expo(clampf((_t - 0.04) / 0.24, 0.0, 1.0))
		var inv_in := _ease_expo(clampf((_t - 0.04) / 0.18, 0.0, 1.0))
		var inv_out := 1.0 - _ease_in_out(clampf((_t - 0.56) / 0.40, 0.0, 1.0))
		var inv_amt := minf(inv_in, inv_out)

		_fx_mat.set_shader_parameter("u_time", _t)
		_fx_mat.set_shader_parameter("ink_alpha", ink_in * exit_fade)
		_fx_mat.set_shader_parameter("light_cut", light_cut)
		_fx_mat.set_shader_parameter("inv_amount", inv_amt)
		_fx_mat.set_shader_parameter("exit_dissolve", _ease_in_out(exit_u))
	if _overlay:
		_overlay.queue_redraw()

static func _ease_out(u : float) -> float:
	var k := 1.0 - u
	return 1.0 - k * k * k

static func _ease_expo(u : float) -> float:
	return 1.0 if u >= 1.0 else 1.0 - pow(2.0, -9.0 * u)

static func _ease_in_out(u : float) -> float:
	return 2.0 * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 2.0) * 0.5

## 縦書き文字・落款・斜め極細線・粒子の描画ノード
class _CaptionOverlay extends Control:
	var owner_caption

	static func _ease_out(u : float) -> float:
		var k := 1.0 - u
		return 1.0 - k * k * k

	static func _ease_expo(u : float) -> float:
		return 1.0 if u >= 1.0 else 1.0 - pow(2.0, -9.0 * u)

	static func _ease_in_out(u : float) -> float:
		return 2.0 * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 2.0) * 0.5

	func _draw() -> void:
		var c = owner_caption
		if c == null or c._data.is_empty():
			return
		var t : float = c._t
		var d : Dictionary = c._data
		var w : float = size.x
		var h : float = size.y
		if w < 10.0 or h < 10.0:
			return

		var exit_u := clampf((t - 3.45) / 0.95, 0.0, 1.0)
		var out_a := 1.0 - _ease_in_out(exit_u)
		if out_a <= 0.005:
			return

		var is_ice : bool = bool(d.get("ice", false))
		var accent : Color = d.get("accent", Color(0.76, 0.21, 0.16))
		var diag_top_x := w * DIAG_TOP_RATIO
		var diag_bot_x := w * DIAG_BOT_RATIO

		# 白光カーテンによる陰陽反転量(0.45超で白地・漆黒モード)
		var inv_in := _ease_expo(clampf((t - 0.04) / 0.18, 0.0, 1.0))
		var inv_out := 1.0 - _ease_in_out(clampf((t - 0.56) / 0.40, 0.0, 1.0))
		var inv_amt := minf(inv_in, inv_out)
		var dark_ink : bool = inv_amt > 0.46

		# 1) 静かに昇る灰／氷晶の微細粒子
		var mote_a := _ease_out(clampf(t / 0.5, 0.0, 1.0)) * out_a
		var mote_col := Color(0.84, 0.96, 1.0) if is_ice else Color(0.96, 0.91, 0.85)
		for m in c._motes:
			var mx := fposmod(float(m["x"]) + float(m["vx"]) * t + sin(t * 1.4 + float(m["ph"])) * 4.0, w)
			var my := fposmod(float(m["y"]) + float(m["vy"]) * t, h)
			draw_circle(Vector2(mx, my), float(m["r"]), Color(mote_col.r, mote_col.g, mote_col.b, float(m["a"]) * mote_a))

		# 2) 斜め境界の極細朱線（EXは氷青）＋微かな白の伴線
		var line_u := _ease_expo(clampf((t - 0.03) / 0.34, 0.0, 1.0))
		var retract_u := _ease_in_out(clampf((t - 3.35) / 0.85, 0.0, 1.0))
		if line_u > retract_u:
			var p0 := Vector2(lerpf(diag_top_x, diag_bot_x, retract_u), h * retract_u)
			var p1 := Vector2(lerpf(diag_top_x, diag_bot_x, line_u), h * line_u)
			draw_line(p0, p1, Color(accent.r, accent.g, accent.b, 0.86 * out_a), 1.1, true)
			draw_line(p0 + Vector2(3.5, 0.0), p1 + Vector2(3.5, 0.0), Color(0.96, 0.94, 0.90, 0.22 * out_a), 0.7, true)

		# 3) 右側・縦書きの二字（白光時は漆黒、墨沈降後は生成り白へ陰陽反転）
		var kanji : Array = d.get("kanji", ["渡", "牙"])
		var kanji_col := Color(0.06, 0.055, 0.07) if dark_ink else Color(0.96, 0.94, 0.90)
		var kanji_size := 46
		for idx in kanji.size():
			var ku := _ease_out(clampf((t - (0.12 + idx * 0.14)) / 0.38, 0.0, 1.0))
			if ku <= 0.005:
				continue
			var ch : String = str(kanji[idx])
			var kx := w - 54.0 - float(idx) * 4.5
			var ky := 108.0 + float(idx) * 66.0 - (1.0 - ku) * 5.0 - exit_u * 12.0
			_draw_centered_char(ch, Vector2(kx, ky), FONT_JA, kanji_size, Color(kanji_col.r, kanji_col.g, kanji_col.b, ku * out_a), not dark_ink)

		# 4) 朱の落款（壱〜外）＋ 控えめな STAGE 標記
		var seal_u := _ease_out(clampf((t - 0.36) / 0.34, 0.0, 1.0))
		if seal_u > 0.005:
			var sx := w - 60.0
			var sy := 222.0 - exit_u * 9.0
			var sa := seal_u * out_a * 0.92
			var rect := Rect2(Vector2(sx - 10.5, sy - 10.5), Vector2(21.0, 21.0))
			draw_rect(rect, Color(accent.r, accent.g, accent.b, sa), false, 1.2)
			_draw_centered_char(str(d.get("seal", "壱")), Vector2(sx, sy), FONT_JA, 12, Color(accent.r, accent.g, accent.b, sa), false)

			var sub_col := Color(0.08, 0.07, 0.09, 0.72 * sa) if dark_ink else Color(0.92, 0.89, 0.84, 0.62 * sa)
			_draw_centered_str(str(d.get("sub", "STAGE I")), Vector2(sx, sy + 24.0), FONT_NUM, 8, sub_col)
			_draw_centered_str(str(d.get("en", "")), Vector2(sx, sy + 36.0), FONT_NUM, 6, Color(sub_col.r, sub_col.g, sub_col.b, sub_col.a * 0.78))

		# 5) 左側・6行の縦書き口上を反転直後に「一斉結像」させる!
		var poem_u := _ease_out(clampf((t - 0.78) / 0.48, 0.0, 1.0))
		if poem_u > 0.005:
			var lines : Array = d.get("lines", [])
			var poem_a := poem_u * out_a * 0.94
			var poem_col := Color(0.94, 0.92, 0.88, poem_a)
			var poem_size := 10
			var step_y := 12.6
			var col_step := 26.0
			var start_x := diag_top_x - 32.0
			var base_y := 54.0 + (1.0 - poem_u) * 6.0 - exit_u * 9.0
			for i in lines.size():
				var line : String = str(lines[i])
				var cx := start_x - float(i) * col_step
				_draw_vertical_column(line, cx, base_y, step_y, poem_size, poem_col)

	func _draw_centered_char(ch : String, center : Vector2, font : Font, font_size : int, col : Color, soft_shadow : bool) -> void:
		var sz := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var asc := font.get_ascent(font_size)
		var pos := Vector2(center.x - sz.x * 0.5, center.y + asc * 0.38)
		if soft_shadow:
			draw_string(font, pos + Vector2(1.0, 1.5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.0, 0.0, 0.0, col.a * 0.42))
		draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)

	func _draw_centered_str(text : String, center : Vector2, font : Font, font_size : int, col : Color) -> void:
		var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var asc := font.get_ascent(font_size)
		var pos := Vector2(center.x - sz.x * 0.5, center.y + asc * 0.36)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)

	func _draw_vertical_column(line : String, cx : float, start_y : float, step_y : float, font_size : int, col : Color) -> void:
		for k in line.length():
			var ch := line.substr(k, 1)
			var cy := start_y + float(k) * step_y
			var ox := 0.0
			var oy := 0.0
			var rot := 0.0
			if ch == "、" or ch == "。":
				ox = font_size * 0.36
				oy = -font_size * 0.28
			elif ch == "―" or ch == "ー":
				rot = PI * 0.5
			if rot != 0.0:
				draw_set_transform(Vector2(cx + ox, cy + oy), rot, Vector2.ONE)
				_draw_centered_char(ch, Vector2.ZERO, FONT_JA, font_size, col, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				_draw_centered_char(ch, Vector2(cx + ox, cy + oy), FONT_JA, font_size, col, true)
