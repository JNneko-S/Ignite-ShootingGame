extends Node
class_name IgniteUI
## UIノードにアタッチ。GameManager から bind() で IgniteGauge を受け取り、
## ProgressBar と Label を Tween で動かして表示する。
##
## レベルは「炎のストック」(FlameStock)で見せる: 炎1個 = 被弾1回分 = イグナイト1回分。
## バーは、次の炎が1個たまるまでの進み具合。(COMPASS:32 のソナーのゲージは「Lv」と数字のまま)
##
## 表示する値は「レベル + そのレベル内の進捗」の1つの連続値(例: Lv2の40% = 2.4)。
## 減るときは、この値が Tween で滑らかに下がるので、
## バーが「空 → 満タン」を繰り返しながら、炎が 3個 → 2個 → 1個 と、1個ずつ弾けて消える。

@onready var bar : ProgressBar = $CanvasLayer/ProgressBar
@onready var label : Label = $CanvasLayer/Label
## レベル内の進捗(%)。Lv5 は MAX(なくてもよい)
@onready var percent_label : Label = get_node_or_null("CanvasLayer/PercentLabel")
## 自機がゲージ(画面の下)に近づいたら、ゲージを薄くする: 画面の下からこの割合より下にいたら
@export_range(0.0, 1.0, 0.01) var near_bottom_ratio : float = 0.07
@export_range(0.0, 1.0, 0.05) var near_bottom_alpha : float = 0.45
var _near_alpha : float = 1.0
var _player : Node2D

var _gauge : IgniteGauge
var _shown : float = 0.0        # 画面に出ている値(Tweenで動く)
var _target : float = 0.0       # ゲージの実際の値
var _shown_level : int = -1
var _bar_pos : Vector2

var _tween : Tween              # 値の移動
var _fx_tween : Tween           # 光る
var _shake_tween : Tween        # 揺れる
var _pop_tween : Tween          # ラベルが弾む
var _glow_tween : Tween         # 満タンの間の脈動
## イグナイト中の残り時間(ゲージの上に、金色の帯で出す。右から縮む)
var _time_fill : ColorRect
var _time_left : float = 0.0
var _time_total : float = 0.0

## ゲージの名前(COMPASS:32 は「SONAR」)。GameManager が bind の前に入れる
var head_text : String = "IGNITE"
## COMPASS:32 のゲージ: 緑のソナー画面風で、伸びるバーではなく「■■■□□」のマス目。GameManager が bind の前に入れる
var sonar_style : bool = false
var _sonar_cells : SonarCells

## 「IGNITE Lv3」の「Lv」(白)と数字(レベルごとの色)。IGNITE だけがグラデーションの文字(新しい配置)
var _lv_label : Label
var _num_label : Label
## 炎のストック(ソナーのゲージでは使わない)
var _flames : FlameStock
## MAXイグナイト中に出す「HOLD Lv5」の印
var _hold_label : Label
var _hold_time : float = 0.0
## レベル(0〜5)ごとの数字の色
const LEVEL_COLORS : Array[Color] = [Color(0.62, 0.66, 0.74), Color(0.45, 0.85, 1.0), Color(0.45, 1.0, 0.55),
	Color(1.0, 0.92, 0.35), Color(1.0, 0.6, 0.2), Color(1.0, 0.3, 0.45)]
const HOLD_COLOR : Color = Color(1.0, 0.85, 0.3)

func _ready() -> void:
	if GameSettings.ui_style == GameSettings.UiStyle.OLD:
		_apply_old_style()
	bar.max_value = 1.0
	bar.step = 0.001
	_bar_pos = bar.position
	_setup_pivots.call_deferred() # レイアウト確定後に、拡大の中心を決める
	_make_level_labels()
	add_to_group("boss_push") # ボスのゲージ(新しい配置)が出ているあいだ、残機とクリスタルが下へずれる
	for path in ["CanvasLayer/Label2", "CanvasLayer/CrystalLamps"]:
		var node := get_node_or_null(path) as Control
		if node:
			_push_bases[node] = node.position.y

## 残り時間の帯を作る(ゲージの上に重ねる)
func _make_time_fill() -> void:
	_time_fill = ColorRect.new()
	_time_fill.color = Color(1.0, 0.78, 0.25, 0.95)
	_time_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_fill.visible = false
	bar.add_child(_time_fill)

## イグナイト中の残り時間(GameManager が毎フレーム入れる)。0 なら、帯を消してゲージの表示にもどす
func set_ignite_time(left : float, total : float) -> void:
	_time_left = left
	_time_total = total
	_refresh_time()

func _refresh_time() -> void:
	if _time_fill == null:
		_make_time_fill()
	var on := _time_left > 0.0 and _time_total > 0.0
	_time_fill.visible = on and _sonar_cells == null # ソナーのゲージは、マス目が残り時間を数える
	if on:
		var ratio := clampf(_time_left / _time_total, 0.0, 1.0)
		_time_fill.position = Vector2.ZERO
		_time_fill.size = Vector2(bar.size.x * ratio, bar.size.y)
		# 終わり際は点滅して、もうすぐ終わることを知らせる
		var warn := _time_left < 1.0 and int(_time_left * 8.0) % 2 == 0
		_time_fill.color = Color(1.0, 0.35, 0.2, 0.95) if warn else Color(1.0, 0.78, 0.25, 0.95)
		if percent_label:
			percent_label.text = "%.1fs" % _time_left
	elif percent_label and _shown_level >= 0:
		var lv := mini(_shown_level, IgniteGauge.MAX_LEVEL)
		percent_label.text = "MAX" if lv >= IgniteGauge.MAX_LEVEL else "%d%%" % int(floorf(bar.value * 100.0))

func _setup_pivots() -> void:
	# 左下から弾む(文字が長くなっても、左の端はずれない)。以前の配置は、真ん中から
	if old_style:
		label.pivot_offset = label.size / 2.0
		return
	label.pivot_offset = Vector2(0.0, label.size.y)

## 自機が画面の下(ゲージのあたり)にいるあいだは、ゲージを薄くして、弾や自機を隠さない
func _process(delta : float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if not (_player is Player):
			_player = null
	var wanted := 1.0
	if _player and _player.visible and _player.is_inside_tree():
		var area := CameraView.visible_rect(_player)
		if _player.global_position.y > area.end.y - area.size.y * near_bottom_ratio:
			wanted = near_bottom_alpha
	if old_style:
		wanted = 1.0 # 以前の配置はゲージが上にあるので、薄くするのは HudFader に任せる
	_near_alpha = move_toward(_near_alpha, wanted, 4.0 * delta)
	for item in [bar, label, percent_label, _hold_label, _lv_label, _num_label, _flames]:
		if item:
			item.self_modulate.a = _near_alpha
	if _sonar_cells:
		_sonar_cells.self_modulate.a = _near_alpha
	_update_hold(delta)

## 「Lv」と数字を、IGNITE の文字の子として作る(一緒に弾む)。HOLD の印も作る
func _make_level_labels() -> void:
	var base := label.label_settings
	if not old_style and base:
		for i in 2:
			var l := Label.new()
			var settings := base.duplicate() as LabelSettings
			settings.font_color = Color.WHITE
			l.label_settings = settings
			l.vertical_alignment = label.vertical_alignment
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.add_child(l)
			if i == 0:
				_lv_label = l
				l.text = "Lv"
			else:
				_num_label = l
	_hold_label = Label.new()
	var hold := LabelSettings.new()
	if base:
		hold.font = base.font
	hold.font_size = 9
	hold.font_color = HOLD_COLOR
	hold.outline_size = 4
	hold.outline_color = Color(0.08, 0.05, 0.05)
	_hold_label.label_settings = hold
	_hold_label.visible = false
	_hold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.get_parent().add_child(_hold_label)

## 「IGNITE」のうしろに「Lv」と数字を並べる
func _place_level_labels(lv : int) -> void:
	if _lv_label == null or label.label_settings == null:
		return
	var settings := label.label_settings
	var font := settings.font if settings.font else ThemeDB.fallback_font
	var head := font.get_string_size(head_text + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, settings.font_size).x
	var lv_w := font.get_string_size("Lv", HORIZONTAL_ALIGNMENT_LEFT, -1, settings.font_size).x
	_lv_label.position = Vector2(head, 0.0)
	_lv_label.size = Vector2(lv_w + 2.0, label.size.y)
	_num_label.text = str(lv)
	_num_label.label_settings.font_color = LEVEL_COLORS[clampi(lv, 0, LEVEL_COLORS.size() - 1)]
	_num_label.position = Vector2(head + lv_w + 1.0, 0.0)
	_num_label.size = Vector2(16.0, label.size.y)

## 「IGNITE」のうしろに、炎のストックを並べる(「Lv」と数字の代わり)
func _make_flames() -> void:
	_flames = FlameStock.new()
	_flames.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_child(_flames)
	for old in [_lv_label, _num_label]:
		if old:
			old.queue_free()
	_lv_label = null
	_num_label = null
	label.text = head_text
	_place_flames()

func _place_flames() -> void:
	var settings := label.label_settings
	var font : Font = settings.font if settings and settings.font else ThemeDB.fallback_font
	var font_size : int = settings.font_size if settings else 14
	var head := font.get_string_size(head_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_flames.size = _flames.wanted_size()
	var y := 1.0 if old_style else label.size.y - _flames.size.y - 1.0
	_flames.position = Vector2(head + 4.0, y)

## MAXイグナイト中: 「HOLD ×5」が炎の右で点滅する(出したレベルを保っている合図)
func _update_hold(delta : float) -> void:
	if _hold_label == null:
		return
	var holding := _player is Player and (_player as Player).is_max_ignite()
	if holding != _hold_label.visible:
		_hold_label.visible = holding
		_hold_time = 0.0
		if holding:
			var lv : int = (_player as Player).max_ignite_level
			_hold_label.text = ("HOLD Lv%d" if sonar_style else "HOLD ×%d") % lv
			_hold_label.label_settings.font_color = LEVEL_COLORS[clampi(lv, 0, LEVEL_COLORS.size() - 1)].lerp(Color(0.45, 1.0, 0.6) if sonar_style else HOLD_COLOR, 0.4 if not sonar_style else 0.75)
	if not holding:
		return
	_hold_time += delta
	var right := label.position.x + label.size.x * label.scale.x
	if _num_label:
		right = label.position.x + (_num_label.position.x + 14.0) * label.scale.x
	elif _flames:
		right = label.position.x + (_flames.position.x + _flames.size.x) * label.scale.x
	_hold_label.position = Vector2(right + 6.0, label.position.y + label.size.y - 13.0)
	var blink := 0.55 + 0.45 * absf(sin(_hold_time * 5.0))
	_hold_label.modulate = Color(1.0 + 0.4 * blink, 1.0 + 0.3 * blink, 1.0, blink)
	_hold_label.scale = Vector2.ONE * (1.0 + (0.25 * maxf(0.3 - _hold_time, 0.0) / 0.3))

func bind(gauge : IgniteGauge) -> void:
	_gauge = gauge
	if sonar_style and _sonar_cells == null:
		_apply_sonar_style()
	if not sonar_style and _flames == null:
		_make_flames()
	gauge.progress_changed.connect(_on_progress_changed) # level_changed のあとに必ず出る
	_target = _gauge_value()
	_set_shown(_target, false)
	_update_glow()

## レベル + 進捗(0.0〜5.0)。Lv5 は満タンなので進捗は足さない
func _gauge_value() -> float:
	var lv := _gauge.level
	if lv >= IgniteGauge.MAX_LEVEL:
		return float(lv)
	return float(lv) + _gauge.ratio()

func _on_progress_changed(_ratio : float) -> void:
	var new_target := _gauge_value()
	var delta := new_target - _target
	_target = new_target
	if is_zero_approx(delta):
		return

	if _tween:
		_tween.kill()
	_stop_glow()
	_tween = create_tween()
	if delta < 0.0:
		# 減少: 勢いよく落ちて、ゆっくり止まる。減る量が多いほど長くかける
		var amount := absf(delta)
		var duration := clampf(0.35 + 0.3 * amount, 0.35, 1.8)
		_tween.tween_method(_set_shown_animated, _shown, _target, duration)\
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_play_drain_fx(amount)
	else:
		_tween.tween_method(_set_shown_animated, _shown, _target, 0.18)
		if floorf(_target + 0.0001) > floorf(_shown + 0.0001):
			_play_gain_fx() # レベルが上がった
	_tween.finished.connect(_update_glow)

func _set_shown_animated(value : float) -> void:
	_set_shown(value, true)

## 値をバーとラベルに反映する。レベルが切り替わったら、ラベルを更新して弾ませる
func _set_shown(value : float, pop : bool) -> void:
	_shown = value
	var lv := mini(int(floorf(value + 0.0001)), IgniteGauge.MAX_LEVEL)
	bar.value = 1.0 if lv >= IgniteGauge.MAX_LEVEL else clampf(value - lv, 0.0, 1.0)
	if percent_label:
		percent_label.text = "MAX" if lv >= IgniteGauge.MAX_LEVEL else "%d%%" % int(floorf(bar.value * 100.0))
	if _flames:
		_flames.set_progress(bar.value if lv < IgniteGauge.MAX_LEVEL else 0.0)
	if lv != _shown_level:
		var first := _shown_level < 0
		_shown_level = lv
		if _flames:
			label.text = head_text
			_flames.set_stock(lv, pop and not first)
		elif _lv_label:
			label.text = head_text
			_place_level_labels(lv)
		else:
			label.text = (head_text + (" %d" if old_style else " Lv%d")) % lv
		if pop and not first:
			_pop_label(1.4)

# ---------------------------------------------------------------- 演出

## 減少: 赤く光って、減った量に応じて揺れる
func _play_drain_fx(amount : float) -> void:
	_flash(Color(2.0, 0.55, 0.4), 0.45 + 0.1 * amount)
	_shake(clampf(3.0 + 3.0 * amount, 3.0, 14.0))

## 増加(レベルアップ): 黄色く光って、ラベルが大きく弾む
func _play_gain_fx() -> void:
	_flash(Color(1.8, 1.6, 0.9), 0.35)
	_pop_label(1.6)

## 明るい色から、元の色へ戻る
func _flash(color : Color, time : float) -> void:
	if _fx_tween:
		_fx_tween.kill()
	bar.modulate = color
	label.modulate = color
	_fx_tween = create_tween().set_parallel(true)
	_fx_tween.tween_property(bar, "modulate", Color.WHITE, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fx_tween.tween_property(label, "modulate", Color.WHITE, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## だんだん小さくなる揺れ
func _shake(amplitude : float) -> void:
	if _shake_tween:
		_shake_tween.kill()
	_shake_tween = create_tween()
	var steps := 6
	for i in steps:
		var power := amplitude * (1.0 - float(i) / steps)
		var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * power
		_shake_tween.tween_property(bar, "position", _bar_pos + offset, 0.04)
	_shake_tween.tween_property(bar, "position", _bar_pos, 0.04)

## ラベルが一瞬大きくなって、弾んで戻る
func _pop_label(scale_to : float) -> void:
	if _pop_tween:
		_pop_tween.kill()
	label.scale = Vector2.ONE
	_pop_tween = create_tween()
	_pop_tween.tween_property(label, "scale", Vector2.ONE * scale_to, 0.07)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(label, "scale", Vector2.ONE, 0.22)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 満タン(Lv5)の間は、バーがゆっくり脈打つ
func _update_glow() -> void:
	if _target >= float(IgniteGauge.MAX_LEVEL) - 0.0001:
		_start_glow()
	else:
		_stop_glow()

func _start_glow() -> void:
	if _glow_tween and _glow_tween.is_valid():
		return
	_glow_tween = create_tween().set_loops()
	_glow_tween.tween_property(bar, "modulate", Color(0.95, 1.6, 1.05) if sonar_style else Color(1.5, 1.25, 0.9), 0.6)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_tween.tween_property(bar, "modulate", Color.WHITE, 0.6)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _stop_glow() -> void:
	if _glow_tween:
		_glow_tween.kill()
		_glow_tween = null
		bar.modulate = Color.WHITE

# ---------------------------------------------------------------- UI の OLD STYLE

const _MINCHO := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
## 以前の配置(オプションの UI: OLD STYLE)か
var old_style : bool = false

## 以前の配置にする: ゲージは左上(「IGNITE 3」と、% の入ったバー)、その下に残機、さらに下にクリスタルを横に並べる
func _apply_old_style() -> void:
	old_style = true
	bar.position = Vector2(5, 24)
	bar.size = Vector2(88, 27)
	bar.show_percentage = true
	bar.add_theme_font_override("font", _MINCHO)
	bar.add_theme_font_size_override("font_size", 12)
	bar.add_theme_color_override("font_color", Color(1, 0.97, 0.92))
	bar.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.05))
	bar.add_theme_constant_override("outline_size", 3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.2, 0.08)
	fill.border_width_bottom = 2
	fill.border_color = Color(1, 0.55, 0.35)
	bar.add_theme_stylebox_override("fill", fill)
	label.material = null
	var settings := LabelSettings.new()
	settings.font = _MINCHO
	settings.font_size = 14
	settings.font_color = Color(1, 0.4, 0.22)
	settings.outline_size = 4
	settings.outline_color = Color(0.08, 0.05, 0.05)
	label.label_settings = settings
	label.position = Vector2(5, 6)
	label.size = Vector2(57, 18)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if percent_label:
		percent_label.visible = false
	var lives := get_node_or_null("CanvasLayer/Label2") as Control
	if lives:
		lives.position = Vector2(6, 54)
	var lamps := get_node_or_null("CanvasLayer/CrystalLamps") as Control
	if lamps:
		lamps.position = Vector2(97, 26) # ゲージの右(ボスのゲージと重ならない高さ)
		lamps.size = Vector2(70, 22)
		lamps.set("horizontal", true)

# ---------------------------------------------------------------- ボスのゲージ

## 押し下げる前の高さ(残機・クリスタル → y)
var _push_bases : Dictionary = {}

## ボスのゲージ(新しい配置)が、画面のいちばん上に出ているあいだ、残機とクリスタルを px だけ下げる
func set_boss_push(px : float) -> void:
	for node in _push_bases:
		if is_instance_valid(node):
			(node as Control).position.y = _push_bases[node] + px

# ---------------------------------------------------------------- 炎のストック

## 炎のストック: 持っているレベルの数だけ炎が燃える。炎1個 = 被弾1回分 = イグナイト1回分。
##   ・減った炎は、大きく弾けて、火の粉を散らして上へ消える
##   ・増えた炎は、ぼっと大きく燃え上がって落ち着く
##   ・次の炎の場所には、たまった分だけ、下から薄く火の色が満ちる
##   ・炎が1個もないとき(次の被弾で撃墜)は、空の炎が赤く点滅する
class FlameStock extends Control:
	const STEP : float = 12.0
	const WIDTH : float = 10.0
	const HEIGHT : float = 14.0
	const BURST_TIME : float = 0.55
	const FLARE_TIME : float = 0.35
	## 炎の形(横 -0.5〜0.5、縦 0 = 底 〜 1 = 先端)
	const SHAPE : Array[Vector2] = [Vector2(0.06, 1.0), Vector2(0.24, 0.76), Vector2(0.42, 0.52), Vector2(0.5, 0.32),
		Vector2(0.4, 0.12), Vector2(0.18, 0.0), Vector2(-0.18, 0.0), Vector2(-0.4, 0.12), Vector2(-0.5, 0.32),
		Vector2(-0.4, 0.56), Vector2(-0.26, 0.68), Vector2(-0.2, 0.52), Vector2(-0.12, 0.76)]

	var count : int = 0
	var _progress : float = 0.0
	var _t : float = 0.0
	var _bursts : Array = [] # [何個目か, 経った秒数]
	var _flares : Array = [] # [何個目か, 経った秒数]

	func wanted_size() -> Vector2:
		return Vector2(STEP * IgniteGauge.MAX_LEVEL, HEIGHT)

	func set_progress(ratio : float) -> void:
		_progress = clampf(ratio, 0.0, 1.0)

	## 炎の数を変える。animate なら、増えた・減った炎に演出を付ける
	func set_stock(value : int, animate : bool) -> void:
		value = clampi(value, 0, IgniteGauge.MAX_LEVEL)
		if animate:
			for i in range(value, count):
				_bursts.append([i, 0.0])
			for i in range(count, value):
				_flares.append([i, 0.0])
		count = value
		queue_redraw()

	func _process(delta : float) -> void:
		_t += delta
		for list in [_bursts, _flares]:
			for e in list:
				e[1] += delta
		_bursts = _bursts.filter(func(e : Array) -> bool: return e[1] < BURST_TIME)
		_flares = _flares.filter(func(e : Array) -> bool: return e[1] < FLARE_TIME)
		queue_redraw()

	## i 個目の炎の、底の中心
	func _base(i : int) -> Vector2:
		return Vector2(STEP * i + STEP * 0.5, HEIGHT)

	## 炎の形の点。sway は先端の横ゆれ(px)、cut より上は切り落とす
	func _points(base : Vector2, width : float, height : float, sway : float, cut : float = 1.0) -> PackedVector2Array:
		var points := PackedVector2Array()
		for p in SHAPE:
			var up := minf(p.y, cut)
			points.append(base + Vector2(p.x * width + sway * up * up, -up * height))
		return points

	func _flame(base : Vector2, scale_to : float, sway : float, alpha : float, full : bool) -> void:
		var w := WIDTH * scale_to
		var h := HEIGHT * scale_to
		var outline := _points(base, w, h, sway)
		var edge := outline.duplicate()
		edge.append(edge[0])
		draw_polyline(edge, Color(0.1, 0.03, 0.02, alpha), 2.5)
		draw_colored_polygon(outline, Color(1.0, 0.82, 0.3, alpha) if full else Color(1.0, 0.34, 0.08, alpha))
		draw_colored_polygon(_points(base + Vector2(0, -0.5), w * 0.64, h * 0.64, sway * 0.7), Color(1.0, 0.7, 0.12, alpha))
		draw_colored_polygon(_points(base + Vector2(0, -1.0), w * 0.34, h * 0.36, sway * 0.4), Color(1.0, 0.97, 0.75, alpha))

	func _draw() -> void:
		var full := count >= IgniteGauge.MAX_LEVEL
		for i in IgniteGauge.MAX_LEVEL:
			var base := _base(i)
			var sway := sin(_t * 9.0 + i * 1.9) * 1.1
			if i < count:
				var grow := 1.0 + 0.06 * sin(_t * 13.0 + i * 2.7)
				for e in _flares:
					if e[0] == i:
						grow += 0.8 * (1.0 - e[1] / FLARE_TIME)
				_flame(base, grow, sway, 1.0, full)
				continue
			# 空の炎: 形だけを暗く出して、あと何個持てるかが分かるようにする
			var empty := _points(base, WIDTH, HEIGHT, 0.0)
			draw_colored_polygon(empty, Color(0.08, 0.04, 0.04, 0.65))
			var line := Color(0.62, 0.42, 0.36, 0.85)
			if count == 0:
				line = line.lerp(Color(1.0, 0.18, 0.12, 1.0), 0.5 + 0.5 * sin(_t * 8.0))
			if i == count and _progress > 0.08:
				draw_colored_polygon(_points(base, WIDTH, HEIGHT, 0.0, _progress), Color(1.0, 0.45, 0.12, 0.55))
			empty.append(empty[0])
			draw_polyline(empty, line, 1.0)
		for e in _bursts:
			var k : float = e[1] / BURST_TIME
			var base := _base(int(e[0])) + Vector2(0, -14.0 * k)
			_flame(base, 1.0 + 1.2 * k, 0.0, 1.0 - k, false)
			for j in 7:
				var a := TAU * j / 7.0 + float(e[0])
				var at := _base(int(e[0])) + Vector2(0, -HEIGHT * 0.5) + Vector2.from_angle(a) * (4.0 + 15.0 * k)
				draw_circle(at, 1.6 * (1.0 - k), Color(1.0, 0.85, 0.45, 1.0 - k))

# ---------------------------------------------------------------- COMPASS:32 のソナーのゲージ

## 緑のソナー画面風にする: 文字は緑、バーはマス目(SonarCells)に描きかえる
func _apply_sonar_style() -> void:
	var empty := StyleBoxEmpty.new()
	bar.add_theme_stylebox_override("background", empty)
	bar.add_theme_stylebox_override("fill", empty)
	bar.show_percentage = false
	_sonar_cells = SonarCells.new()
	_sonar_cells.ui = self
	_sonar_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sonar_cells.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.add_child(_sonar_cells)
	var mat := label.material as ShaderMaterial
	if mat:
		mat = mat.duplicate() as ShaderMaterial
		mat.set_shader_parameter("top_color", Color(0.75, 1.0, 0.8))
		mat.set_shader_parameter("bottom_color", Color(0.2, 0.85, 0.45))
		label.material = mat
	if label.label_settings:
		var settings := label.label_settings.duplicate() as LabelSettings
		if old_style:
			settings.font_color = Color(0.35, 1.0, 0.55)
		settings.outline_color = Color(0.0, 0.08, 0.04)
		settings.shadow_color = Color(0.2, 1.0, 0.45, 0.35)
		label.label_settings = settings
	if percent_label and percent_label.label_settings:
		var pct := percent_label.label_settings.duplicate() as LabelSettings
		pct.font_color = Color(0.5, 1.0, 0.65)
		pct.outline_color = Color(0.0, 0.08, 0.04)
		percent_label.label_settings = pct

## マス目に出す割合: イグナイト(ソナー)中は残り時間、ふだんはレベル内の進捗
func _sonar_ratio() -> float:
	if _time_left > 0.0 and _time_total > 0.0:
		return clampf(_time_left / _time_total, 0.0, 1.0)
	return bar.value

## ソナーのゲージ: 「■■■□□」のマス目。暗い緑の地に、点いたマスは緑に光る
##   ・ソナーの光が、左から右へ、くり返し通る(通ったマスが明るくなる)
##   ・次に点くマスは、ソナーの反応のように、ゆっくり明滅する
##   ・マスが点いた瞬間、そのマスから四角い波紋が広がる
##   ・走査線と、ちらつくノイズ
class SonarCells extends Control:
	const GREEN : Color = Color(0.3, 1.0, 0.5)
	const BRIGHT : Color = Color(0.8, 1.0, 0.85)
	const DIM : Color = Color(0.12, 0.45, 0.25)
	var ui : IgniteUI
	var _t : float = 0.0
	var _lit : int = -1
	var _pings : Array = [] # [マスの番号, 経った秒数]

	func _cells() -> int:
		return 20 if size.x > 200.0 else 10

	func _cell_rect(i : int, n : int) -> Rect2:
		var gap := 2.0
		var w := (size.x - gap * (n + 1)) / n
		return Rect2(Vector2(gap + i * (w + gap), 1.0), Vector2(w, maxf(size.y - 2.0, 2.0)))

	func _process(delta : float) -> void:
		_t += delta
		var n := _cells()
		var lit := clampi(int(floorf(ui._sonar_ratio() * n + 0.0001)), 0, n)
		if _lit >= 0 and lit > _lit:
			for i in range(_lit, lit):
				_pings.append([i, 0.0])
		_lit = lit
		for p in _pings:
			p[1] += delta
		_pings = _pings.filter(func(p : Array) -> bool: return p[1] < 0.45)
		queue_redraw()

	func _draw() -> void:
		var n := _cells()
		var ratio := ui._sonar_ratio()
		var timing := ui._time_left > 0.0
		# 暗い緑の地と、枠
		draw_rect(Rect2(Vector2(-1, -1), size + Vector2(2, 2)), Color(0.0, 0.08, 0.04, 0.8))
		draw_rect(Rect2(Vector2(-1, -1), size + Vector2(2, 2)), Color(0.2, 0.75, 0.4, 0.55), false, 1.0)
		# ソナーの光(左から右へ)
		var sweep := fmod(_t / 1.6, 1.0) * (size.x + 80.0) - 40.0
		var warn := timing and ui._time_left < 1.0 and int(ui._time_left * 8.0) % 2 == 0
		for i in n:
			var r := _cell_rect(i, n)
			var cx := r.get_center().x
			var near := exp(-pow((cx - sweep) / 22.0, 2.0))
			var flicker := _hash(i, floorf(_t * 14.0)) * 0.18
			if i < _lit or ratio >= 1.0:
				var c := GREEN.lerp(BRIGHT, near * 0.8)
				if warn:
					c = Color(1.0, 0.45, 0.35)
				c.v = c.v * (0.85 + flicker)
				draw_rect(r, c)
				draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), Color(BRIGHT, 0.7)) # 上のふちの光
			else:
				draw_rect(r, Color(0.0, 0.18, 0.09, 0.85))
				var edge := DIM
				if i == _lit:
					# 次に点くマス: 反応のように明滅し、たまった分だけ、うっすら満ちる
					var part := ratio * n - _lit
					var blink := 0.5 + 0.5 * sin(_t * 7.0)
					draw_rect(Rect2(r.position, Vector2(r.size.x * part, r.size.y)), Color(GREEN, 0.25 + 0.2 * blink))
					edge = DIM.lerp(GREEN, 0.4 + 0.5 * blink)
				edge = edge.lerp(GREEN, near * 0.5)
				draw_rect(r, edge, false, 1.0)
		# 走査線
		var y := 0.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.0, 0.0, 0.0, 0.18), 1.0)
			y += 2.0
		# ソナーの光の帯
		draw_rect(Rect2(Vector2(sweep - 1.0, -1.0), Vector2(2.0, size.y + 2.0)), Color(BRIGHT, 0.35))
		# マスが点いた瞬間の、四角い波紋
		for p in _pings:
			var k : float = p[1] / 0.45
			var r := _cell_rect(int(p[0]), n).grow(2.0 + 7.0 * k)
			draw_rect(r, Color(BRIGHT, 0.8 * (1.0 - k)), false, 1.0)

	static func _hash(a : int, b : float) -> float:
		return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)
