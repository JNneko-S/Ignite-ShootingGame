extends CanvasLayer
class_name ResultScreen
## ゲームクリアのリザルト画面(1人用)。タイトルと同じ、白い紙に墨と朱の見た目。
##   ・出てすぐに、サウンドロゴ(アイキャッチ)が鳴る
##   ・4秒の表示アニメーション: 白く光る → 背景と輪が出る → 「GAME CLEAR」 → ボーナスの欄 → 記録の欄 → スコアが数え上がる → 評価の判子が押される
##   ・Space(決定・ショットのボタンも)を押すと、1回目は全部表示し、全部出たあとの2回目で終わる。出てから 10 秒たっても終わる
##       "phantom"(true なら、スコアのところに「The phantom plane was nowhere to be found.」と1.2秒出て、ノイズで消える。EX ステージで隠し機体が未解禁のとき)
## 使い方: var screen := ResultScreen.show_result(get_tree(), data); await screen.finished
## data: "score" / "hi_score" / "lines"(ScoreSystem の stage_bonus の行: [名前, 点か文字]) / "bonus" / "kills" / "misses" /
##       "ignites" / "grade" / "difficulty" / "ship" / "banner" / "title"(見出し。なければ GAME CLEAR)
##       "next"(次に進む先。あれば、下に「Next -> ○○」と出す。例: Extra Stage)
## ステージクリアでも使う(StageTransition)。終わったら close() で、白い光ごと消えてゲームの画面に戻る

signal finished

const SKETCH := preload("res://Assets/1106_20261120122130.png")
const LOGO := preload("res://Assets/1106_20261120122154.png")
const RING_A := preload("res://Assets/1106_20261120122200.png")
const RING_B := preload("res://Assets/1106_20261120122203.png")
const FONT_JA := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const FONT_NUM := preload("res://Assets/Fonts/micronian.ttf")
const JINGLE := preload("res://Assets/Sounds/Music/AS_1385797_アイキャッチ・サウンドロゴ.mp3")
## サウンドロゴの音量(dB)。素材の音が大きいので下げる
const JINGLE_VOLUME_DB := -12.0

const INK := Color(0.12, 0.09, 0.09)
const DIM := Color(0.45, 0.4, 0.4)
const RED := Color(0.8, 0.14, 0.06)
const PAPER := Color(1.0, 0.99, 0.97, 0.93)
const GOLD := Color(0.86, 0.62, 0.12)

## 表示アニメーションの長さと、自動で終わるまでの時間(秒)
const ANIM_TIME := 4.0
const AUTO_END := 10.0

var _data : Dictionary
var _root : Control
var _flash : ColorRect
var _rings : Array[TextureRect] = []
var _age : float = 0.0
var _done : bool = false
var _anim : Tween
var _hint : Label
var _next : _ExtraBand
var _shake : float = 0.0

static func show_result(tree : SceneTree, data : Dictionary) -> ResultScreen:
	var screen := ResultScreen.new()
	screen._data = data
	screen.layer = 95
	screen.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.current_scene.add_child(screen)
	return screen

func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()
	_animate()
	var jingle := AudioStreamPlayer.new()
	jingle.name = "ResultJingleMusic" # 曲の音量(BGM)で鳴らす
	jingle.stream = JINGLE
	jingle.volume_db = JINGLE_VOLUME_DB
	if "loop" in jingle.stream:
		jingle.stream.loop = false
	add_child(jingle)
	jingle.play()

func _size() -> Vector2:
	return _root.get_viewport_rect().size

# ---------------------------------------------------------------- 組み立て

func _build() -> void:
	var size := _size()
	var paper := ColorRect.new()
	paper.color = Color(1.0, 1.0, 1.0)
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.name = "Paper"
	_root.add_child(paper)
	var sketch := TextureRect.new()
	sketch.texture = SKETCH
	sketch.set_anchors_preset(Control.PRESET_FULL_RECT)
	sketch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sketch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sketch.modulate.a = 0.55
	sketch.name = "Sketch"
	_root.add_child(sketch)
	# 見出しの後ろで回る、朱と橙の輪
	for tex in [RING_A, RING_B]:
		var ring := TextureRect.new()
		ring.texture = tex
		ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ring.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ring.size = Vector2(260, 260)
		ring.pivot_offset = ring.size * 0.5
		ring.position = Vector2(size.x * 0.5, 52.0) - ring.size * 0.5
		ring.modulate.a = 0.0
		_root.add_child(ring)
		_rings.append(ring)
	# 小さなロゴ(左上)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size = Vector2(60, 80)
	logo.position = Vector2(-6, -8)
	logo.name = "Logo"
	_root.add_child(logo)
	# 見出し
	var title_text := str(_data.get("title", "GAME CLEAR"))
	var title := _gradient_label(title_text, 30 if title_text.length() <= 10 else 24, size.x) # 長い見出し(STAGE 1 CLEAR)は、左上のロゴに重ならないよう小さく
	title.position = Vector2(0, 26)
	title.name = "Title"
	_root.add_child(title)
	var parts := [str(_data.get("difficulty", "")), str(_data.get("ship", ""))].filter(func(s) -> bool: return s != "")
	var sub := _label("  ·  ".join(parts), FONT_NUM, 9, DIM, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(0, 70)
	sub.name = "Sub"
	_root.add_child(sub)
	var banner := _label(str(_data.get("banner", "")), FONT_NUM, 9, RED, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	banner.position = Vector2(0, 82)
	banner.name = "Banner"
	_root.add_child(banner)
	# ボーナスの欄
	var bonus_lines : Array = []
	var record_lines : Array = []
	for line in _data.get("lines", []):
		if line[1] is int:
			bonus_lines.append(line)
		else:
			record_lines.append(line)
	var bonus := _Frame.new()
	bonus.title = "BONUS"
	bonus.position = Vector2(10, 100)
	bonus.size = Vector2(size.x - 20, 38 + 26 * maxi(bonus_lines.size(), 1))
	bonus.name = "BonusFrame"
	_root.add_child(bonus)
	for i in bonus_lines.size():
		var row := _row(bonus, bonus_lines[i][0], bonus_lines[i][1], i)
		row.position = Vector2(8, 22 + 26 * i)
	var bonus_total := _label("BONUS  %s" % _fmt(int(_data.get("bonus", 0))), FONT_NUM, 10, RED, bonus.size.x - 14, HORIZONTAL_ALIGNMENT_RIGHT)
	bonus_total.position = Vector2(4, bonus.size.y - 14)
	bonus_total.name = "BonusTotal"
	bonus.add_child(bonus_total)
	# 記録の欄(倒した数・ミス・イグナイト・タイム)
	var record := _Frame.new()
	record.title = "RECORD"
	record.position = Vector2(10, bonus.position.y + bonus.size.y + 8)
	var stats : Array = [["KILLS", str(_data.get("kills", 0))], ["MISS", str(_data.get("misses", 0))], ["IGNITE", str(_data.get("ignites", 0))]]
	stats.append_array(record_lines)
	record.size = Vector2(size.x - 20, 24 + 15 * ceili(stats.size() / 2.0))
	record.name = "RecordFrame"
	_root.add_child(record)
	for i in stats.size():
		var cell := _stat(str(stats[i][0]), str(stats[i][1]), (record.size.x - 20) * 0.5 - 18.0)
		cell.position = Vector2(10 + (i % 2) * (record.size.x - 20) * 0.5, 22 + 15 * (i / 2))
		record.add_child(cell)
	# スコア
	var score_box := _Frame.new()
	score_box.title = "SCORE"
	score_box.position = Vector2(10, record.position.y + record.size.y + 8)
	score_box.size = Vector2(size.x - 20, 56)
	score_box.name = "ScoreFrame"
	_root.add_child(score_box)
	var score := _label("0", FONT_NUM, 22, INK, score_box.size.x - 92, HORIZONTAL_ALIGNMENT_RIGHT)
	score.position = Vector2(6, 18)
	score.name = "Score"
	score_box.add_child(score)
	var hi := _label("HI-SCORE  %s" % _fmt(int(_data.get("hi_score", 0))), FONT_NUM, 8, DIM, score_box.size.x - 92, HORIZONTAL_ALIGNMENT_RIGHT)
	hi.position = Vector2(6, 42)
	score_box.add_child(hi)
	if int(_data.get("score", 0)) >= int(_data.get("hi_score", 0)) and int(_data.get("score", 0)) > 0:
		var new_record := _label("NEW RECORD!", FONT_NUM, 9, RED, 90, HORIZONTAL_ALIGNMENT_LEFT)
		new_record.position = Vector2(8, 42)
		new_record.name = "NewRecord"
		new_record.modulate.a = 0.0
		score_box.add_child(new_record)
	if _data.get("phantom", false):
		_build_phantom(score_box)
	# 評価の判子
	var stamp := _Stamp.new()
	stamp.grade = str(_data.get("grade", "C"))
	stamp.size = Vector2(70, 70)
	stamp.pivot_offset = stamp.size * 0.5
	stamp.position = Vector2(size.x - 86, score_box.position.y - 16)
	stamp.rotation_degrees = -12.0
	stamp.modulate.a = 0.0
	stamp.name = "Stamp"
	_root.add_child(stamp)
	# PLAYER-01 の札
	var plate := _Plate.new()
	plate.text = "PLAYER-01"
	plate.size = Vector2(110, 22)
	plate.position = Vector2(10, minf(score_box.position.y + score_box.size.y + 8, size.y - 28))
	plate.name = "Plate"
	_root.add_child(plate)
	_hint = _label("SPACE  SKIP", FONT_NUM, 8, DIM, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.position = Vector2(size.x - 128, size.y - 14)
	_hint.modulate.a = 0.0
	_root.add_child(_hint)
	# 次に進む先(隠しステージへ進むときなど)。数え上げが終わったら、氷の帯が走り込んできて、特別に知らせる
	if str(_data.get("next", "")) != "":
		var band := _ExtraBand.new()
		band.position = Vector2(0, size.y - 54)
		band.size = Vector2(size.x, 32)
		band.name = "Next"
		band.visible = false
		_root.add_child(band)
		_next = band
		# 「Next → EXTRA STAGE」。数字の字体には「>」がないので、矢印は明朝の「→」
		var head := _label("NEXT", FONT_NUM, 9, Color(0.75, 0.92, 1.0), 0, HORIZONTAL_ALIGNMENT_LEFT)
		var arrow := _label("→", FONT_JA, 13, Color(0.55, 0.9, 1.0), 0, HORIZONTAL_ALIGNMENT_LEFT)
		var dest := _gradient_label(str(_data["next"]).to_upper(), 19, 0)
		var dest_label := dest.get_child(1) as Label
		var dest_w := FONT_JA.get_string_size(dest_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 4.0 # (木に入る前は、Label の大きさが測れない)
		for child in dest.get_children():
			(child as Label).size.x = dest_w
		dest.size.x = dest_w
		var mat := dest_label.material as ShaderMaterial
		mat.set_shader_parameter("top", Color(1.0, 1.0, 1.0))
		mat.set_shader_parameter("bottom", Color(0.3, 0.75, 1.0))
		(dest.get_child(0) as Label).add_theme_color_override("font_color", Color(0.0, 0.1, 0.25, 0.7))
		var head_w := FONT_NUM.get_string_size("NEXT", HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 2.0
		var arrow_w := FONT_JA.get_string_size("→", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 2.0
		var total := head_w + 8.0 + arrow_w + 12.0 + dest_w
		var x := (size.x - total) * 0.5 # 文字は、帯(画面)の真ん中。雪の結晶は、その左に添える
		head.position = Vector2(x, 11)
		arrow.position = Vector2(x + head_w + 8.0, 8)
		dest.position = Vector2(x + head_w + 8.0 + arrow_w + 12.0, 4)
		for part in [head, arrow, dest]:
			band.add_child(part)
			band.texts.append(part)
		band.crystals = [Vector2(x - 18.0, 16.0), Vector2(x + total + 18.0, 16.0)] # 文字の両わきに、雪の結晶(左右対称)
	# 最初の白い光
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 1)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

## ボーナスの1行: 紋章・名前・点(数え上げる)
const _NOISE := "shader_type canvas_item;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float tick = floor(TIME * 40.0);
	float n = h(floor(FRAGCOORD.xy / vec2(5.0, 2.0)) + tick);
	float band = h(vec2(floor(FRAGCOORD.y / 5.0), tick));
	float k = clamp(amount + step(0.8, band) * amount * 0.5, 0.0, 1.0);
	COLOR.rgb = mix(COLOR.rgb, vec3(n), k * 0.6);
	COLOR.a *= step(k, n);
}
"

## 「The phantom plane was nowhere to be found.」: スコア欄の中に、紙色の下地と一緒に置く(ノイズのシェーダーで消す)
func _build_phantom(score_box : Control) -> void:
	var holder := Control.new()
	holder.name = "Phantom"
	holder.position = Vector2(3, 15)
	holder.size = score_box.size - Vector2(6, 19)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = false
	var shader := Shader.new()
	shader.code = _NOISE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	holder.material = mat
	var back := ColorRect.new()
	back.color = Color(1.0, 0.99, 0.97, 1.0)
	back.size = holder.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.use_parent_material = true
	holder.add_child(back)
	var text := "The phantom plane was nowhere to be found."
	var font_size := 11
	while font_size > 6 and FONT_NUM.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > holder.size.x - 104.0: # 右の判子にかからない幅に収める
		font_size -= 1
	var label := _label(text, FONT_NUM, font_size, INK, holder.size.x - 100.0, HORIZONTAL_ALIGNMENT_LEFT)
	label.position = Vector2(8.0, 5.0)
	label.use_parent_material = true
	holder.add_child(label)
	# 下に、解禁の条件のヒント
	var hint_text := "Make it a flawless victory(NO MISS)..."
	var hint_size := font_size
	while hint_size > 6 and FONT_NUM.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x > holder.size.x - 104.0:
		hint_size -= 1
	var hint := _label(hint_text, FONT_NUM, hint_size, RED, holder.size.x - 100.0, HORIZONTAL_ALIGNMENT_LEFT)
	hint.position = Vector2(8.0, 5.0 + font_size + 8.0)
	hint.use_parent_material = true
	holder.add_child(hint)
	score_box.add_child(holder)

func _row(frame : Control, name_text : String, value : int, index : int) -> Control:
	var row := Control.new()
	row.size = Vector2(frame.size.x - 16, 24)
	row.modulate.a = 0.0
	row.name = "Row%d" % index
	frame.add_child(row)
	var emblem := _Emblem.new()
	emblem.kind = index % 2
	emblem.size = Vector2(22, 22)
	emblem.position = Vector2(0, 0)
	row.add_child(emblem)
	var name_label := _label(name_text, FONT_NUM, 10, INK, 150, HORIZONTAL_ALIGNMENT_LEFT)
	name_label.position = Vector2(28, 5)
	row.add_child(name_label)
	var value_label := _label("0", FONT_NUM, 12, INK, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	value_label.position = Vector2(row.size.x - 124, 3)
	value_label.set_meta(&"target", value)
	value_label.name = "Value"
	row.add_child(value_label)
	# 朱の下線
	var line := ColorRect.new()
	line.color = Color(RED, 0.5)
	line.position = Vector2(26, 21)
	line.size = Vector2(row.size.x - 26, 1)
	row.add_child(line)
	return row

func _stat(name_text : String, value : String, width : float) -> Control:
	var cell := Control.new()
	cell.size = Vector2(width, 14)
	cell.modulate.a = 0.0
	var a := _label(name_text, FONT_NUM, 8, DIM, width * 0.5, HORIZONTAL_ALIGNMENT_LEFT)
	cell.add_child(a)
	var b := _label(value, FONT_NUM, 10, INK, width * 0.5, HORIZONTAL_ALIGNMENT_RIGHT)
	b.position.x = width * 0.5
	cell.add_child(b)
	return cell

func _label(text : String, font : Font, font_size : int, color : Color, width : float, align : HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align
	label.size = Vector2(width, font_size + 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

const _GRADIENT := "shader_type canvas_item;\nuniform vec4 top : source_color = vec4(0.95, 0.32, 0.12, 1.0);\nuniform vec4 bottom : source_color = vec4(0.35, 0.06, 0.04, 1.0);\nuniform float height = 40.0;\nvarying float vy;\nvoid vertex() { vy = VERTEX.y; }\nvoid fragment() { float t = clamp(vy / height, 0.0, 1.0); COLOR = vec4(mix(top.rgb, bottom.rgb, t), COLOR.a); }\n"

## 「焼赫」のような、朱から深紅へのグラデーションの文字(墨の影つき)
func _gradient_label(text : String, font_size : int, width : float) -> Control:
	var box := Control.new()
	box.size = Vector2(width, font_size + 10)
	box.pivot_offset = box.size * 0.5
	var shadow := _label(text, FONT_JA, font_size, Color(0.1, 0.05, 0.05, 0.55), width, HORIZONTAL_ALIGNMENT_CENTER)
	shadow.position = Vector2(2, 3)
	box.add_child(shadow)
	var label := _label(text, FONT_JA, font_size, Color.WHITE, width, HORIZONTAL_ALIGNMENT_CENTER)
	var shader := Shader.new()
	shader.code = _GRADIENT
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("height", float(font_size) + 6.0)
	label.material = mat
	box.add_child(label)
	return box

static func _fmt(n : int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

# ---------------------------------------------------------------- 表示アニメーション(4 秒)

func _animate() -> void:
	var t := create_tween().set_parallel(true)
	_anim = t
	t.tween_property(_flash, "color:a", 0.0, 0.5).set_delay(0.05)
	var sketch := _root.get_node("Sketch")
	sketch.modulate.a = 0.0
	t.tween_property(sketch, "modulate:a", 0.55, 0.6)
	for i in _rings.size():
		var ring := _rings[i]
		ring.scale = Vector2.ONE * 0.4
		t.tween_property(ring, "modulate:a", 0.55, 0.6).set_delay(0.1 * i)
		t.tween_property(ring, "scale", Vector2.ONE, 0.7).set_delay(0.1 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var logo := _root.get_node("Logo")
	logo.modulate.a = 0.0
	t.tween_property(logo, "modulate:a", 1.0, 0.5).set_delay(0.3)
	# 見出し: 大きく落ちてきて、ぴたっと止まる
	var title := _root.get_node("Title") as Control
	title.modulate.a = 0.0
	title.scale = Vector2.ONE * 1.8
	t.tween_property(title, "modulate:a", 1.0, 0.2).set_delay(0.35)
	t.tween_property(title, "scale", Vector2.ONE, 0.45).set_delay(0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for n in ["Sub", "Banner"]:
		var node := _root.get_node(n) as Control
		node.modulate.a = 0.0
		t.tween_property(node, "modulate:a", 1.0, 0.3).set_delay(0.75)
	# ボーナスの欄: 左から滑り込み、1行ずつ数え上げる
	var bonus := _root.get_node("BonusFrame") as Control
	var bonus_x := bonus.position.x
	bonus.position.x = -bonus.size.x
	t.tween_property(bonus, "position:x", bonus_x, 0.3).set_delay(0.8).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var at := 1.1
	for child in bonus.get_children():
		if not String(child.name).begins_with("Row"):
			continue
		t.tween_property(child, "modulate:a", 1.0, 0.15).set_delay(at)
		var value := child.get_node("Value") as Label
		var target := int(value.get_meta(&"target", 0))
		t.tween_method(func(v : float) -> void: value.text = _fmt(roundi(v)), 0.0, float(target), 0.35).set_delay(at)
		at += 0.3
	var bonus_total := bonus.get_node("BonusTotal") as Control
	bonus_total.modulate.a = 0.0
	t.tween_property(bonus_total, "modulate:a", 1.0, 0.2).set_delay(at)
	at = maxf(at, 2.3)
	# 記録の欄: 右から滑り込み、項目が順に出る
	var record := _root.get_node("RecordFrame") as Control
	var record_x := record.position.x
	record.position.x = _size().x
	t.tween_property(record, "position:x", record_x, 0.3).set_delay(at).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var k := 0
	for cell in record.get_children():
		if cell is Control and not cell is Label and cell.modulate.a == 0.0:
			t.tween_property(cell, "modulate:a", 1.0, 0.12).set_delay(at + 0.25 + 0.06 * k)
			k += 1
	# スコア: 数え上げる
	var score_box := _root.get_node("ScoreFrame") as Control
	score_box.modulate.a = 0.0
	t.tween_property(score_box, "modulate:a", 1.0, 0.25).set_delay(2.9)
	var score := score_box.get_node("Score") as Label
	var final_score := int(_data.get("score", 0))
	t.tween_method(func(v : float) -> void: score.text = _fmt(roundi(v)), 0.0, float(final_score), 0.7).set_delay(2.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var new_record := score_box.get_node_or_null("NewRecord")
	if new_record:
		t.tween_property(new_record, "modulate:a", 1.0, 0.2).set_delay(3.6)
	var phantom := score_box.get_node_or_null("Phantom") as Control
	if phantom:
		# スコアが数え上がったあと、点数のところに一言。1.2秒出て、ノイズがかかって消える(下のスコアが現れる)
		var mat := phantom.material as ShaderMaterial
		t.tween_callback(func() -> void:
			mat.set_shader_parameter("amount", 0.7)
			phantom.visible = true).set_delay(3.65)
		t.tween_method(func(v : float) -> void: mat.set_shader_parameter("amount", v), 0.7, 0.04, 0.16).set_delay(3.65)
		t.tween_method(func(v : float) -> void: mat.set_shader_parameter("amount", v), 0.04, 1.0, 0.55).set_delay(3.65 + 1.2)
		t.tween_callback(func() -> void: phantom.visible = false).set_delay(3.65 + 1.2 + 0.56)
	# 評価の判子: どんと押される
	var stamp := _root.get_node("Stamp") as Control
	stamp.scale = Vector2.ONE * 2.6
	t.tween_property(stamp, "modulate:a", 1.0, 0.12).set_delay(3.6)
	t.tween_property(stamp, "scale", Vector2.ONE, 0.22).set_delay(3.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_shake = 1.0
		_flash.color = Color(1, 1, 1, 0.5)
		create_tween().tween_property(_flash, "color:a", 0.0, 0.3)).set_delay(3.82)
	var plate := _root.get_node("Plate") as Control
	plate.modulate.a = 0.0
	t.tween_property(plate, "modulate:a", 1.0, 0.3).set_delay(3.4)

func _process(delta : float) -> void:
	_age += delta
	for i in _rings.size():
		_rings[i].rotation += delta * (0.25 if i == 0 else -0.18)
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 4.0, 0.0)
		_root.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 5.0 * _shake
	else:
		_root.position = Vector2.ZERO
	if _hint:
		_hint.modulate.a = 0.0 if _age < 0.6 else 0.45 + 0.4 * sin(_age * 4.0)
		_hint.text = "SPACE  SHOW ALL" if _anim != null and _anim.is_valid() and _anim.is_running() else "SPACE  NEXT"
	if _next and not _next.visible and _age > 1.0 and not (_anim != null and _anim.is_valid() and _anim.is_running()):
		_play_next()
	if not _done and _age >= AUTO_END:
		_finish()

func _input(event : InputEvent) -> void:
	if _done:
		return
	var skip := false
	if Replay.is_playing() and not event is InputEventAction:
		return # リプレイの再生中は、記録した入力(アクション)だけで進む
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
		skip = true
	elif event.is_action_pressed(&"ui_accept") or (InputMap.has_action(&"UI_Shoot") and event.is_action_pressed(&"UI_Shoot")):
		skip = true
	if skip:
		get_viewport().set_input_as_handled()
		if _anim != null and _anim.is_valid() and _anim.is_running():
			# 1回目: アニメーションの途中なら、全部表示する(読めないうちに飛ばない)
			_anim.custom_step(100.0)
			_age = maxf(_age, ANIM_TIME + 0.5)
			return
		_finish() # 2回目(全部表示したあと): 終わる

## 終わる: 白くなって消え、終わった合図を出す
func _finish() -> void:
	if _done:
		return
	_done = true
	var t := create_tween()
	t.tween_property(_flash, "color:a", 1.0, 0.45)
	t.tween_callback(func() -> void: finished.emit())


# ---------------------------------------------------------------- 部品(描くだけ)

## 紙の欄: 白い紙に、墨の二重線と朱の角。左上に、朱の見出しの札
class _Frame extends Control:
	var title : String = ""
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.text = title
		label.add_theme_font_override("font", ResultScreen.FONT_NUM)
		label.add_theme_font_size_override("font_size", 9)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.position = Vector2(10, 1)
		add_child(label)
	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, ResultScreen.PAPER)
		draw_rect(rect, ResultScreen.INK, false, 1.5)
		draw_rect(rect.grow(-3.0), Color(ResultScreen.INK, 0.35), false, 1.0)
		# 見出しの札(朱)
		var font := ResultScreen.FONT_NUM
		var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 18.0
		draw_colored_polygon(PackedVector2Array([Vector2(4, 2), Vector2(4 + w + 8, 2), Vector2(4 + w, 15), Vector2(4, 15)]), ResultScreen.RED)
		# 朱の角
		for c in [Vector2(0, 0), Vector2(size.x, 0), Vector2(0, size.y), Vector2(size.x, size.y)]:
			var dx := 10.0 if c.x == 0.0 else -10.0
			var dy := 10.0 if c.y == 0.0 else -10.0
			draw_line(c, c + Vector2(dx, 0), ResultScreen.RED, 2.5)
			draw_line(c, c + Vector2(0, dy), ResultScreen.RED, 2.5)

## 金の紋章(星 / 五角形の中の星)
class _Emblem extends Control:
	var kind : int = 0
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		if kind == 1:
			draw_colored_polygon(_poly(c, r, r, 5, -PI / 2.0), Color(0.45, 0.28, 0.05))
			draw_colored_polygon(_poly(c, r * 0.82, r * 0.82, 5, -PI / 2.0), ResultScreen.GOLD)
			draw_colored_polygon(_star(c, r * 0.62, r * 0.27), Color(1.0, 0.92, 0.6))
		else:
			draw_colored_polygon(_star(c, r, r * 0.45), Color(0.45, 0.28, 0.05))
			draw_colored_polygon(_star(c, r * 0.8, r * 0.36), ResultScreen.GOLD)
			draw_colored_polygon(_star(c + Vector2(-1, -1), r * 0.4, r * 0.18), Color(1.0, 0.95, 0.7))
	func _poly(c : Vector2, rx : float, ry : float, n : int, start : float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in n:
			var a := start + TAU * i / n
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		return pts
	func _star(c : Vector2, outer : float, inner : float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + TAU * i / 10.0
			var rr := outer if i % 2 == 0 else inner
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		return pts

## 評価の判子: 朱の二重丸の中に、評価の文字
class _Stamp extends Control:
	var grade : String = "C"
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.text = grade
		label.add_theme_font_override("font", ResultScreen.FONT_JA)
		label.add_theme_font_size_override("font_size", 38)
		label.add_theme_color_override("font_color", ResultScreen.RED)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size = size
		label.position = Vector2(0, -2)
		add_child(label)
		var rank := Label.new()
		rank.text = "RANK"
		rank.add_theme_font_override("font", ResultScreen.FONT_NUM)
		rank.add_theme_font_size_override("font_size", 7)
		rank.add_theme_color_override("font_color", ResultScreen.RED)
		rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank.size = Vector2(size.x, 10)
		rank.position = Vector2(0, size.y - 17)
		add_child(rank)
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(c, r, Color(1.0, 0.97, 0.94, 0.85))
		draw_arc(c, r, 0.0, TAU, 48, ResultScreen.RED, 3.0)
		draw_arc(c, r - 5.0, 0.0, TAU, 48, ResultScreen.RED, 1.2)

## PLAYER-01 の札: 墨の板に、朱と白の文字(斜めの切れ込み)
class _Plate extends Control:
	var text : String = "PLAYER-01"
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.text = text
		label.add_theme_font_override("font", ResultScreen.FONT_NUM)
		label.add_theme_font_size_override("font_size", 11)
		label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.9))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = size
		label.position = Vector2(0, 3)
		add_child(label)
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w - 10, 0), Vector2(w, h), Vector2(0, h)]), ResultScreen.INK)
		draw_line(Vector2(0, h - 2), Vector2(w - 1, h - 2), ResultScreen.RED, 2.0)
		draw_line(Vector2(4, 3), Vector2(w - 12, 3), Color(1, 1, 1, 0.25), 1.0)

## 終わったあと(finished のあと)に、白い光ごと消えて、ゲームの画面に戻る(ステージクリアのとき)
func close(time : float = 0.5) -> void:
	var t := create_tween()
	t.tween_property(_root, "modulate:a", 0.0, time)
	await t.finished
	queue_free()

# ---------------------------------------------------------------- 次は、隠しステージ

## 氷の帯を走り込ませる: ソナーの「ピーン」が鳴り、画面が少し揺れる
func _play_next() -> void:
	_next.visible = true
	_next.play()
	_shake = 0.5
	var ping := AudioStreamPlayer.new()
	ping.stream = SonarReveal.ping_stream()
	ping.volume_db = -8.0
	ping.bus = SoundManager.SFX_BUS if AudioServer.get_bus_index(SoundManager.SFX_BUS) >= 0 else &"Master"
	add_child(ping)
	ping.play()

## 「NEXT → EXTRA STAGE」の帯: 紙の上を横切る、深い海の色の氷の帯。
##   ・右から一気に走り込み(白く光る)、文字が少し遅れて、大きくから収まる
##   ・帯のふちは、氷の水色の線。左に、ゆっくり回る雪の結晶
##   ・光の筋が、ときどき斜めに走る。まわりで、細かい氷のきらめきが瞬く
class _ExtraBand extends Control:
	const ICE := Color(0.55, 0.9, 1.0)
	const DEEP := Color(0.03, 0.09, 0.18, 0.94)
	var texts : Array = []
	var crystals : Array = []
	var _reveal : float = 0.0
	var _glow : float = 0.0
	var _t : float = 0.0
	var _sparks : Array = [] # [位置, 生まれた時刻, 大きさ]

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for part in texts:
			(part as Control).modulate.a = 0.0

	func play() -> void:
		_reveal = 0.0
		_glow = 1.0
		var t := create_tween()
		t.tween_property(self, "_reveal", 1.0, 0.32).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		for i in texts.size():
			var part := texts[i] as Control
			part.modulate.a = 0.0
			part.pivot_offset = part.size * 0.5
			part.scale = Vector2.ONE * 1.6
			var p := create_tween().set_parallel(true)
			p.tween_property(part, "modulate:a", 1.0, 0.18).set_delay(0.22 + 0.08 * i)
			p.tween_property(part, "scale", Vector2.ONE, 0.32).set_delay(0.22 + 0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(delta : float) -> void:
		if not visible:
			return
		_t += delta
		_glow = maxf(_glow - delta * 1.6, 0.0)
		if _reveal >= 1.0 and randf() < delta * 9.0:
			_sparks.append([Vector2(randf_range(10.0, size.x - 10.0), randf_range(-6.0, size.y + 6.0)), _t, randf_range(2.0, 4.5)])
		_sparks = _sparks.filter(func(s : Array) -> bool: return _t - float(s[1]) < 0.7)
		# 「EXTRA STAGE」が、ゆっくり脈打つ
		if not texts.is_empty() and _reveal >= 1.0:
			var dest := texts.back() as Control
			dest.modulate = Color(1, 1, 1, dest.modulate.a).lerp(Color(1.3, 1.45, 1.6, dest.modulate.a), 0.5 + 0.5 * sin(_t * 4.0))
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var left := w * (1.0 - _reveal) # 右から走り込む
		var slant := 10.0
		var pts := PackedVector2Array([Vector2(left + slant, 0), Vector2(w + slant, 0), Vector2(w, h), Vector2(left, h)])
		draw_colored_polygon(pts, DEEP)
		# 帯の中の、下へ向かって明るくなる海の色
		var inner := PackedVector2Array([Vector2(left + slant * 0.5, h * 0.5), Vector2(w + slant, h * 0.5), Vector2(w, h), Vector2(left, h)])
		draw_colored_polygon(inner, Color(0.08, 0.25, 0.42, 0.5))
		# ふちの線(上は太く、下は細く二重)
		draw_line(Vector2(left + slant, 0), Vector2(w, 0), ICE, 2.0)
		draw_line(Vector2(left, h), Vector2(w, h), Color(ICE, 0.8), 1.0)
		draw_line(Vector2(left, h + 3.0), Vector2(w, h + 3.0), Color(ICE, 0.35), 1.0)
		# 走り込んだ瞬間の、白い光
		if _glow > 0.0:
			draw_colored_polygon(pts, Color(1, 1, 1, 0.85 * _glow * _glow))
		if _reveal < 1.0:
			# 先頭の光の筋
			draw_line(Vector2(left + slant, -4), Vector2(left - 2.0, h + 4), Color(1, 1, 1, 0.9), 3.0)
			return
		# 光の筋が、ときどき斜めに走る
		var sweep := fmod(_t, 2.4) / 0.6
		if sweep < 1.0:
			var sx := lerpf(-40.0, w + 40.0, sweep)
			var band := PackedVector2Array([Vector2(sx + 12.0, 0), Vector2(sx + 26.0, 0), Vector2(sx + 14.0, h), Vector2(sx, h)])
			draw_colored_polygon(band, Color(1, 1, 1, 0.22))
		# 雪の結晶(6本の枝)
		for i in crystals.size():
			var at : Vector2 = crystals[i]
			var spin := _t * (0.8 if i % 2 == 0 else -0.8) # 左右で、逆に回る
			for k in 6:
				var dir := Vector2.from_angle(spin + TAU * k / 6.0)
				draw_line(at, at + dir * 9.0, ICE, 1.5)
				var mid := at + dir * 5.5
				draw_line(mid, mid + dir.rotated(0.8) * 3.0, ICE, 1.0)
				draw_line(mid, mid + dir.rotated(-0.8) * 3.0, ICE, 1.0)
			draw_circle(at, 2.0, Color(1, 1, 1, 0.9))
		# 氷のきらめき(4つ角の星)
		for s in _sparks:
			var k := (_t - float(s[1])) / 0.7
			var r := float(s[2]) * sin(k * PI)
			var at : Vector2 = s[0]
			var c := Color(0.85, 0.97, 1.0, 0.9 * sin(k * PI))
			draw_line(at - Vector2(r, 0), at + Vector2(r, 0), c, 1.0)
			draw_line(at - Vector2(0, r), at + Vector2(0, r), c, 1.0)
