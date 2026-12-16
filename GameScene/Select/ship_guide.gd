extends Control
class_name ShipGuide
## 機体説明のUI(機体選択で、イグナイト(E)キーを押すと開く)。
## 機体ごとに、SHOT / SHIFT(低速移動) / IGNITE / MAX IGNITE / SPEC の5ページ。ページごとに、動くプレビューと説明が出る。
## 操作: 左右でページ / 上下で機体 / イグナイト・戻るで閉じる
## プレビューは見た目だけ(当たり判定もゲームの処理もない)。弾も敵も、コードで描いた小さな絵。

signal closed

const FONT := preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
const INK := Color(0.12, 0.09, 0.09)
const SUB_INK := Color(0.45, 0.38, 0.36)
const ACCENT := Color(0.8, 0.14, 0.06)

const PAGE_NAMES : Array[String] = ["SHOT", "SHIFT", "IGNITE", "MAX", "SPEC"]
const PAGE_TITLES : Array[String] = ["ショット", "低速移動(SHIFT)", "イグナイト(E)", "MAXイグナイト(E長押し)", "しくみ・特徴"]

## 機体ごとの説明(ページの順)。1行ずつ別の文字にする(この字体は、改行すると行の間が広い)
const GUIDE := {
	"PHOENIX": [
		["前方に3連射する、まっすぐなバルカン。", "ゲージのLvが上がるほど威力が増し、", "Lv2〜3は平行な弾、Lv4〜5は太いビームになる。", "子機(オプション)を取ると、手数がふえる。"],
		["低速移動で、ロックショットに切り替わる。", "敵を捉えて、当て続けやすい弾になる。", "そのかわり、威力は通常より低め(0.8倍)。", "細かい弾幕の中で、じっくり狙いたいときに。"],
		["Eで、ゲージを1Lv使う。止まれば弾を焼く。", "動きながらだと、通った跡が「鏡」になる。", "鏡は弾を跳ね返し、通したショットは貫通する。", "焼いた弾の数だけ、効果時間が延びる。", "被弾の瞬間に押すと、喰らいイグナイトになる。"],
		["Eを長押しすると、全Lvを使うMAXイグナイト。", "効果時間は、使ったLv×1秒。", "発動中は、まっすぐ伸びるイグナイトレーザーを", "撃てる。ショットの威力もさらに上がる。"],
		["体力 = イグナイトゲージ。Lvが残機の役目。", "グレイズ(弾をかすめる)でゲージが溜まる。", "Lv0で被弾すると撃墜、Lv1以上なら1Lv下がる。", "クセがなく、全ての基本になる機体。"],
	],
	"VESPA": [
		["左右から撃つ、威力の低いバルカン。", "少しぶれるが、手数で押す。", "Lvが高いほど、威力・連射が上がり、", "Lv4からは2wayになる。子機もワイドに開く。"],
		["低速移動で、スナイパーに切り替わる。", "細く速い弾が、敵を貫通する。", "敵の中心に近いほど、威力が高い。", "中心に当てると、火花と音が変わる。"],
		["弾が当たる瞬間にEを押すと、カウンター!", "被弾を無効にして、ゲージを使わずに", "反撃のイグナイト(Lv1)が出る。", "外すと、ふつうのイグナイト(1Lv消費)になる。", "イグナイト中に動くと、跡が「鏡」になる。"],
		["Eを長押しで、全Lvを使うMAX。使ったLv×0.5秒続く。", "発動中は、ショットを押し続けて「溜め撃ち」。", "離すと、溜めた段階(3段階)の大きな弾を撃つ。", "威力はスナイパー1回分の2〜3倍で、弾も大きくなる。", "Lv5で出すと威力が約3.4倍。Lv4以下は0.8〜1倍。"],
		["最後のグレイズから0.3秒以内に撃った弾は、", "威力が上がって、色が変わる。", "子機は自機の横に並んで撃ち、", "カウンターが決まると、飛んできた方向へ撃ち返す。"],
	],
	"BASTION": [
		["近距離ショットガン。大きく広がり、すぐ消える。", "近づくほど強い。", "Lv3で3連発、Lv4で間隔が短く、Lv5で5連発。", "子機は自機のまわりを回って、外向きに撃つ。"],
		["低速移動で、子機がミサイルを撃つ。", "左入力で右上、右入力で左上へ飛ぶ。", "少し進んで止まりかけ、そこから急加速する。", "追いかけず、撃った向きにまっすぐ飛ぶ。"],
		["Eで、ゲージを1Lv使う。止まれば弾を焼く。", "動きながらだと、通った跡が「鏡」になる。", "跳ね返した弾は、威力1.5倍になって返る。", "火力の目安は、PHOENIXの約1.4倍。"],
		["Eを長押しで、全Lvを使うMAX。使ったLv×1秒続く。", "自機の前に、画面の半分の幅のバリアを張る。", "黒い弾もふくめ全部はね返し、レーザーも押し返す。", "ショットガンはミサイルになり、射程が1.5倍。", "子機は前に並んで撃つ。連発数は使ったLv(Lv5=5連)。"],
		["無敵時間が短い(1.5秒)かわりに、", "被弾すると、まわりの弾が消える。", "グレイズ範囲が1.2倍。", "補給アイテムで、被弾した分のゲージが戻る。"],
	],
	"COMPASS:32": [
		["一点に集中する機関砲。", "子機は、移動している向きと逆へ弾を撃つ。", "後ろを守りながら、前へ進める。"],
		["低速移動で、機関砲は止まって衝撃波を溜める。", "低速をやめると、前方の扇に", "貫通する衝撃波を撃つ。", "溜めるほど、数も威力も上がる。"],
		["イグナイトの代わりに、「ソナー」を使う。", "単押しで、しばらく敵弾を全部隠す(当たらない)。", "そのあいだ自機に触れた弾は、", "ソナーが切れたとき、全部はね返される。"],
		["Eを長押しすると、全Lvを使うMAXソナー。", "発動中は無敵で、画面の敵弾を集め続ける。", "集めた弾で、自機のまわりにバリアを作る。", "50個ごとに、被弾を1回防ぐ(最大200個)。"],
		["ゲージの名前は、ソナー。", "ソナーの時間は、使ったLvごとに2.5〜4.5秒。", "集めたバリアの数は、ソナーが終わっても残る。", "EXTRAステージのボスを倒すと解禁される隠し機体。"],
	],
}

var _ships : Array[ShipData] = []
var _ship_index : int = 0
var _page : int = 0
var _open : bool = false
var _armed : bool = false

var _sheet : Control
var _title : Label
var _sub : Label
var _tabs : Array[Label] = []
var _tab_bar : ColorRect
var _page_title : Label
var _lines : Array[Label] = []
var _demo : Demo
var _counter : Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 50
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.02, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_sheet = Control.new()
	_sheet.position = Vector2(8.0, 22.0)
	_sheet.size = Vector2(320.0, 404.0)
	_sheet.clip_contents = true
	add_child(_sheet)
	var paper := ColorRect.new()
	paper.color = Color(1.0, 0.99, 0.97, 0.98)
	paper.size = _sheet.size
	_sheet.add_child(paper)
	var frame := AssistMenu.Frame.new()
	frame.size = _sheet.size
	_sheet.add_child(frame)
	_title = _label("", 18, ACCENT, 0)
	_title.position = Vector2(0.0, 8.0)
	_title.size = Vector2(_sheet.size.x, 24.0)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub = _label("", 9, SUB_INK, 0)
	_sub.position = Vector2(0.0, 31.0)
	_sub.size = Vector2(_sheet.size.x, 13.0)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter = _label("", 9, SUB_INK, 0)
	_counter.position = Vector2(_sheet.size.x - 56.0, 12.0)
	_counter.size = Vector2(40.0, 12.0)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# ページの見出し(選んでいるページに、朱の帯)
	_tab_bar = ColorRect.new()
	_tab_bar.color = ACCENT
	_tab_bar.size = Vector2(54.0, 17.0)
	_sheet.add_child(_tab_bar)
	for i in PAGE_NAMES.size():
		var tab := _label(PAGE_NAMES[i], 10, INK, 0)
		tab.position = Vector2(14.0 + i * 58.0, 49.0)
		tab.size = Vector2(54.0, 17.0)
		tab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_tabs.append(tab)
	_demo = Demo.new()
	_demo.position = Vector2(12.0, 72.0)
	_demo.size = Vector2(296.0, 156.0)
	_demo.clip_contents = true
	_sheet.add_child(_demo)
	var rule := ColorRect.new()
	rule.color = Color(ACCENT, 0.5)
	rule.position = Vector2(20.0, 236.0)
	rule.size = Vector2(_sheet.size.x - 40.0, 1.0)
	_sheet.add_child(rule)
	_page_title = _label("", 12, ACCENT, 0)
	_page_title.position = Vector2(22.0, 242.0)
	_page_title.size = Vector2(_sheet.size.x - 44.0, 16.0)
	for i in 5:
		var line := _label("", 10, INK, 0)
		line.position = Vector2(22.0, 264.0 + i * 17.0)
		line.size = Vector2(_sheet.size.x - 44.0, 15.0)
		_lines.append(line)
	var hint := _label("左右: ページ   上下: 機体   IGNITE: 閉じる", 8, SUB_INK, 0)
	hint.position = Vector2(0.0, _sheet.size.y - 18.0)
	hint.size = Vector2(_sheet.size.x, 12.0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _label(text : String, font_size : int, color : Color, outline : int) -> Label:
	var label := Label.new()
	label.text = text
	var settings := LabelSettings.new()
	settings.font = FONT
	settings.font_size = font_size
	settings.font_color = color
	if outline > 0:
		settings.outline_size = outline
		settings.outline_color = Color(1.0, 1.0, 1.0, 0.9)
	label.label_settings = settings
	_sheet.add_child(label)
	return label

func is_open() -> bool:
	return _open

## 今見ている機体(閉じたとき、機体選択の画面もこの機体にする)
func ship_index() -> int:
	return _ship_index

func open(ships : Array[ShipData], index : int) -> void:
	_ships = ships
	_ship_index = clampi(index, 0, maxi(ships.size() - 1, 0))
	_page = 0
	_open = true
	_armed = false
	visible = true
	_refresh()

func close() -> void:
	_open = false
	visible = false
	closed.emit()

## 開いているあいだ、毎フレーム呼ぶ。音を鳴らしたい操作の種類を返す("move" / "close" / "")
func handle() -> String:
	if not _armed:
		_armed = not _held(["UI_Ignite"]) # 開いたボタンを離すまで、閉じる操作を受け付けない
		return ""
	if _pressed(["UI_Ignite", "ui_cancel"]):
		close()
		return "close"
	if _pressed(["UI_Left", "UI_StickLeft", "ui_left"]):
		_page = wrapi(_page - 1, 0, PAGE_NAMES.size())
		_refresh()
		return "move"
	if _pressed(["UI_Right", "UI_StickRight", "ui_right"]):
		_page = wrapi(_page + 1, 0, PAGE_NAMES.size())
		_refresh()
		return "move"
	if _pressed(["UI_Forward", "UI_StickUp", "ui_up"]) and _ships.size() > 1:
		_ship_index = wrapi(_ship_index - 1, 0, _ships.size())
		_refresh()
		return "move"
	if _pressed(["UI_Back", "UI_StickDown", "ui_down"]) and _ships.size() > 1:
		_ship_index = wrapi(_ship_index + 1, 0, _ships.size())
		_refresh()
		return "move"
	return ""

func _pressed(actions : Array) -> bool:
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false

func _held(actions : Array) -> bool:
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return true
	return false

func _refresh() -> void:
	if _ships.is_empty():
		return
	var ship := _ships[_ship_index]
	_title.text = ship.ship_name
	_sub.text = ship.subtitle
	_counter.text = "%d / %d" % [_ship_index + 1, _ships.size()]
	for i in _tabs.size():
		_tabs[i].label_settings.font_color = Color.WHITE if i == _page else INK
	_tab_bar.position = Vector2(14.0 + _page * 58.0, 49.0)
	_page_title.text = PAGE_TITLES[_page]
	var pages : Array = GUIDE.get(ship.ship_name, [])
	var lines : Array = pages[_page] if _page < pages.size() else [ship.description]
	for i in _lines.size():
		_lines[i].text = lines[i] if i < lines.size() else ""
	_demo.show_demo(ship, _page)

# ================================================================ プレビュー

## 動くプレビュー。弾と敵は、コードで描いた小さな絵(ゲームの処理とは別)
class Demo extends Control:
	const SHIP_POS := Vector2(148.0, 126.0)
	const ENEMY_POS := Vector2(148.0, 24.0)

	var _ship : ShipData
	var _page : int = 0
	var _key : String = ""
	var _t : float = 0.0
	var _acc : float = 0.0
	var _acc2 : float = 0.0
	var _bullets : Array[Dictionary] = []
	var _flash : float = 0.0
	var _hit : float = 0.0
	var _caught : int = 0
	var _stored : Array[Vector2] = []
	var _sonar_off : float = 0.0
	var _color : Color = Color(1.0, 0.4, 0.1)
	var _hot : Color = Color(1.0, 0.88, 0.45)
	var _gauge : float = 0.0
	## 鏡の説明: 自機の横のずれと、通った跡
	var _sx : float = 0.0
	var _sy : float = 0.0
	var _acc2b : float = 0.0
	const BLACK_BULLET := Color(0.05, 0.03, 0.08)
	var _roll : float = 0.0
	var _last_x : float = 0.0
	## 鏡の跡が残る秒数と、鏡の説明の1周(はじめの MIRROR_STAND 秒は止まって焼く)
	const TRAIL_LIFE : float = 2.0
	const MIRROR_CYCLE : float = 5.2
	const MIRROR_STAND : float = 1.7
	var _trail : Array[Dictionary] = []

	func show_demo(ship : ShipData, page : int) -> void:
		_ship = ship
		_page = page
		_key = "%s:%d" % [ship.ship_name, page]
		_color = ship.ignite_color
		_hot = ship.ignite_hot_color
		_t = 0.0
		_acc = 0.0
		_acc2 = 0.0
		_acc2b = 0.0
		_bullets.clear()
		_stored.clear()
		_flash = 0.0
		_hit = 0.0
		_caught = 0
		_gauge = 0.0
		_sx = 0.0
		_sy = 0.0
		_roll = 0.0
		_last_x = 0.0
		_trail.clear()
		queue_redraw()

	func _process(delta : float) -> void:
		if not is_visible_in_tree() or _ship == null:
			return
		_t += delta
		_acc2b = _acc2b if _page == 3 else 0.0
		_fly(delta)
		_flash = maxf(_flash - delta, 0.0)
		_hit = maxf(_hit - delta, 0.0)
		_step(delta)
		_move(delta)
		queue_redraw()

	# ---- 弾

	func _add(pos : Vector2, vel : Vector2, color : Color, radius : float, kind : String, life : float = 4.0, extra : Dictionary = {}) -> void:
		var b := {"p": pos, "v": vel, "c": color, "r": radius, "k": kind, "life": life, "age": 0.0}
		b.merge(extra)
		_bullets.append(b)

	func _dir(angle_deg : float) -> Vector2:
		return Vector2.UP.rotated(deg_to_rad(angle_deg))

	func _move(delta : float) -> void:
		var rect := Rect2(Vector2.ZERO, size).grow(24.0)
		var keep : Array[Dictionary] = []
		for b in _bullets:
			b["age"] += delta
			if b.has("acc"):
				b["v"] = b["v"] + b["v"].normalized() * b["acc"] * delta
			b["p"] += b["v"] * delta
			b["life"] -= delta
			if b["life"] <= 0.0 or not rect.has_point(b["p"]):
				continue
			if b["k"] == "p" and not b.has("through") and _hits_enemy(b):
				_hit = 0.12
				continue
			if b["k"] == "p" and b.has("through") and _hits_enemy(b):
				_hit = 0.12
			keep.append(b)
		_bullets = keep

	func _hits_enemy(b : Dictionary) -> bool:
		for e in _enemies():
			if Rect2(e - Vector2(22.0, 8.0), Vector2(44.0, 16.0)).has_point(b["p"]):
				return true
		return false

	func _enemies() -> Array[Vector2]:
		if _key.begins_with("VESPA:1"):
			return [ENEMY_POS, ENEMY_POS + Vector2(0.0, 42.0)]
		return [ENEMY_POS]

	# ---- 場面ごとの動き

	func _step(delta : float) -> void:
		var sname := _ship.ship_name
		match _page:
			0:
				_step_shot(sname, delta)
			1:
				_step_shift(sname, delta)
			2:
				_step_ignite(sname, delta, false)
			3:
				_step_ignite(sname, delta, true)
			4:
				_step_spec(delta)

	func _fan_enemy_bullets(delta : float, interval : float, count : int, spread : float, speed : float) -> void:
		_acc2 += delta
		if _acc2 >= interval:
			_acc2 = 0.0
			for i in count:
				var a := 180.0 + (float(i) - (count - 1) * 0.5) * spread
				_add(ENEMY_POS + Vector2(0.0, 10.0), Vector2.UP.rotated(deg_to_rad(a)) * speed, Color(1.0, 0.3, 0.75), 3.0, "e", 6.0)

	func _step_shot(sname : String, delta : float) -> void:
		_acc += delta
		match sname:
			"PHOENIX":
				# Lv1(まっすぐな弾)と Lv5(ビーム)を、交互に見せる
				if fmod(_t, 8.0) < 4.0:
					if _acc >= 0.1:
						_acc = 0.0
						for dx in [-5.0, 0.0, 5.0]:
							_add(_ship_pos() + Vector2(dx, -12.0), _dir(dx * 0.6) * 340.0, Color(1.0, 0.95, 0.7), 2.2, "p")
			"VESPA":
				if _acc >= 0.07:
					_acc = 0.0
					var side := 1.0 if int(_t / 0.07) % 2 == 0 else -1.0
					for x in [11.0, 24.0]:
						_add(_ship_pos() + Vector2(x * side, -8.0), _dir(randf_range(-4.0, 4.0) + (3.0 if x > 20.0 else 0.0) * side) * 300.0, Color(0.75, 0.55, 1.0), 1.8, "p")
			"BASTION":
				if _acc >= 0.45:
					_acc = 0.0
					for i in 10:
						var a := (float(i) - 4.5) * 4.5 + randf_range(-2.0, 2.0)
						_add(_ship_pos() + Vector2(0.0, -12.0), _dir(a) * randf_range(250.0, 320.0), Color(0.85, 0.95, 1.0), 2.4, "p", 0.45)
			"COMPASS:32":
				if _acc >= 0.06:
					_acc = 0.0
					_add(_ship_pos() + Vector2(randf_range(-1.5, 1.5), -12.0), _dir(0.0) * 460.0, Color(0.6, 0.95, 1.0), 2.0, "p")

	func _step_shift(sname : String, delta : float) -> void:
		_acc += delta
		match sname:
			"PHOENIX":
				if _acc >= 0.14:
					_acc = 0.0
					_add(_ship_pos() + Vector2(0.0, -12.0), _dir(0.0) * 330.0, Color(1.0, 0.75, 0.4), 1.6, "p")
			"VESPA":
				if _acc >= 0.4:
					_acc = 0.0
					_add(_ship_pos() + Vector2(0.0, -12.0), _dir(0.0) * 380.0, Color(0.9, 0.7, 1.6), 1.4, "p", 4.0, {"through": true, "len": 20.0})
			"BASTION":
				if _acc >= 0.4:
					_acc = 0.0
					var side := 1.0 if int(_t / 0.4) % 2 == 0 else -1.0
					_add(_ship_pos() + Vector2(side * 22.0, -4.0), _dir(side * 20.0) * 30.0, Color(1.0, 1.0, 1.0), 2.4, "p", 3.0, {"acc": 560.0, "len": 12.0})
			"COMPASS:32":
				# 溜める(1.6秒)→ 前方の扇に衝撃波を撃つ
				var phase := fmod(_t, 3.0)
				if phase > 1.6 and _acc2 == 0.0:
					_acc2 = 1.0
					for i in 5:
						var a := (float(i) - 2.0) * 14.0
						_add(_ship_pos() + Vector2(0.0, -14.0), _dir(a) * 300.0, Color(0.5, 0.95, 1.0), 6.0, "p", 1.0, {"through": true, "wave": a})
				elif phase < 1.6:
					_acc2 = 0.0

	func _step_ignite(sname : String, delta : float, max_mode : bool) -> void:
		var cycle := 6.0
		var phase := fmod(_t, cycle)
		var active := phase < (5.0 if max_mode else 3.4)
		match sname:
			"VESPA":
				if not max_mode:
					_vespa_counter(delta)
					return
			"COMPASS:32":
				_compass_sonar(delta, max_mode, phase)
				return
		if not max_mode:
			_trail_mirror(delta)
			return
		_fan_enemy_bullets(delta, 0.45, 7, 14.0, 80.0)
		if max_mode and sname == "BASTION":
			_acc2b += delta
			if _acc2b >= 0.55:
				_acc2b = 0.0
				for dx in [-30.0, 30.0]:
					_add(ENEMY_POS + Vector2(dx, 10.0), Vector2(dx * 0.4, 85.0), BLACK_BULLET, 4.5, "e", 6.0)
		var aura := 34.0 if not max_mode else 46.0
		if active:
			var burnt : Array[Dictionary] = []
			for b in _bullets:
				if b["k"] == "e" and b["p"].distance_to(_ship_pos()) < aura:
					burnt.append(b)
			for b in burnt:
				_bullets.erase(b)
				var big := sname == "BASTION"
				var dir : Vector2 = (ENEMY_POS - b["p"]).normalized()
				_add(b["p"], dir * 220.0, _color.lightened(0.2) if not big else Color(0.7, 0.95, 1.4), 4.0 if big else 2.6, "p", 2.0)
		# MAX の見せ方: 機体ごとの攻撃を重ねる
		if max_mode and active:
			_acc += delta
			match sname:
				"PHOENIX":
					pass # レーザーは _draw で描く
				"VESPA":
					# 溜め撃ち: 押し続けて溜め(3段階)、離すと大きな弾を貫通で撃つ
					var before := _acc - delta
					if before < VESPA_RELEASE and _acc >= VESPA_RELEASE:
						var st := _vespa_stage(before)
						_add(_ship_pos() + Vector2(0.0, -14.0), _dir(0.0) * 520.0, VespaChargeOrb.STAGE_COLORS[st], 3.0 + st * 2.0, "p", 2.0, {"through": true, "len": 30.0 + st * 10.0})
						_flash = 0.12
					if _acc >= VESPA_CYCLE:
						_acc = 0.0
				"BASTION":
					# ショットガンはミサイルになり、射程が長い(バリアは _draw_under)
					if _acc >= 0.3:
						_acc = 0.0
						for i in 14:
							var a := (float(i) - 6.5) * 4.0
							_add(_ship_pos() + Vector2(0.0, -12.0), _dir(a) * randf_range(250.0, 330.0), Color(1.3, 0.9, 0.5), 3.0, "p", 0.75, {"len": 14.0})
		elif max_mode and sname == "VESPA":
			_acc = 0.0
		if max_mode and active and sname == "BASTION":
			_barrier_reflect()

## イグナイト中: 止まっていれば弾を焼き、動けば通った跡が鏡になって、跡に垂直に弾を返す
	func _trail_mirror(delta : float) -> void:
		_fan_enemy_bullets(delta, 0.3, 9, 13.0, 90.0)
		if _standing():
			var burnt : Array[Dictionary] = []
			for b in _bullets:
				if b["k"] == "e" and (b["p"] as Vector2).distance_to(_ship_pos()) < 34.0:
					burnt.append(b)
			for b in burnt:
				_bullets.erase(b)
		else:
			_acc += delta
			if _acc >= 0.05:
				_acc = 0.0
				_trail.append({"p": _ship_pos(), "born": _t})
		_trail = _trail.filter(func(f : Dictionary) -> bool: return _t - f["born"] < TRAIL_LIFE)
		for b in _bullets:
			if b["k"] != "e" or b["v"].y <= 0.0:
				continue
			for flare in _trail:
				if (b["p"] as Vector2).distance_to(flare["p"]) < 12.0:
					b["k"] = "p"
					b["c"] = _color.lightened(0.25)
					b["v"] = Vector2(0.0, -230.0)
					b["life"] = 2.0
					break

	func _ship_pos() -> Vector2:
		return SHIP_POS + Vector2(_sx, _sy)

	## 鏡の説明の、止まって焼いている時間か
	func _standing() -> bool:
		return fmod(_t, MIRROR_CYCLE) < MIRROR_STAND

	## ページごとの自機の動きと、横移動に合わせた機体の傾き(本編のロールに合わせる)
	func _fly(delta : float) -> void:
		var want := Vector2.ZERO
		match _page:
			0: # ショット: 左右に動きながら撃つ
				want = Vector2(sin(_t * 1.6) * 58.0, sin(_t * 3.2) * 5.0)
			1: # 低速移動: ゆっくり、小さく寄せる
				want = Vector2(sin(_t * 0.7) * 30.0, 0.0)
			2:
				if _ship.ship_name == "PHOENIX" or _ship.ship_name == "BASTION":
					var phase := fmod(_t, MIRROR_CYCLE)
					if phase >= MIRROR_STAND:
						var k := (phase - MIRROR_STAND) / (MIRROR_CYCLE - MIRROR_STAND)
						want = Vector2(sin(k * TAU) * 92.0, 0.0)
				else:
					want = Vector2(sin(_t * 1.3) * 40.0, 0.0)
			3: # MAX: 撃ちながら、なぎ払う
				want = Vector2(sin(_t * 1.2) * 44.0, 0.0)
			4: # グレイズ: 弾の列のあいだを縫う
				want = Vector2(sin(_t * 2.1) * 14.0, 0.0)
		# 急に飛ばないように、追いかける形で動かす
		var at := Vector2(_sx, _sy).lerp(want, 1.0 - exp(-14.0 * delta))
		_sx = at.x
		_sy = at.y
		var vx := (_sx - _last_x) / maxf(delta, 0.0001)
		_last_x = _sx
		var wanted_roll := clampf(vx / 150.0, -1.0, 1.0) * deg_to_rad(40.0)
		_roll = lerpf(_roll, wanted_roll, 1.0 - exp(-12.0 * delta))

	const VESPA_RELEASE : float = 1.7
	const VESPA_CYCLE : float = 2.7

	## 溜めた時間から、段階(0〜3)
	func _vespa_stage(t : float) -> int:
		var st := 0
		var steps : Array[float] = [0.35, 0.9, 1.5]
		for i in steps.size():
			if t >= steps[i]:
				st = i + 1
		return st

	## BASTION の MAX バリア(自機の前の三日月)の高さ。dx は中心からのずれ
	func _barrier_y(dx : float) -> float:
		var u := clampf(absf(dx) / 104.0, 0.0, 1.0)
		return SHIP_POS.y - 56.0 + 16.0 * u * u

	func _barrier_half() -> float:
		var k := clampf(fmod(_t, 6.0) / 0.4, 0.0, 1.0)
		return 104.0 * (1.0 - pow(1.0 - k, 3.0))

	## バリアに触れた敵弾を、全部はね返す
	func _barrier_reflect() -> void:
		var half := _barrier_half()
		for b in _bullets:
			if b["k"] != "e":
				continue
			var p : Vector2 = b["p"]
			if absf(p.x - _ship_pos().x) <= half and absf(p.y - _barrier_y(p.x - _ship_pos().x)) < 5.0 and b["v"].y > 0.0:
				b["k"] = "p"
				b["c"] = Color(0.7, 0.95, 1.4)
				b["v"] = (ENEMY_POS - p).normalized() * 200.0
				b["life"] = 2.0
				_flash = maxf(_flash, 0.04)

	func _vespa_counter(delta : float) -> void:
		# 弾が当たる瞬間にE: 被弾を無効にして、ゲージを使わずに撃ち返す
		_acc += delta
		if _acc >= 2.2:
			_acc = 0.0
			_add(ENEMY_POS + Vector2(0.0, 12.0), (_ship_pos() - ENEMY_POS).normalized() * 90.0, Color(1.0, 0.3, 0.75), 4.0, "e", 6.0, {"src": ENEMY_POS})
		for b in _bullets:
			if b["k"] == "e" and b["p"].distance_to(_ship_pos()) < 14.0:
				_flash = 0.35
				var from : Vector2 = b["src"]
				_bullets.erase(b)
				for i in 3:
					_add(_ship_pos() + Vector2((i - 1) * 6.0, -10.0), (from - _ship_pos()).normalized() * (300.0 + i * 20.0), Color(0.9, 0.7, 1.6), 3.2, "p")
				break

	func _compass_sonar(delta : float, max_mode : bool, phase : float) -> void:
		_fan_enemy_bullets(delta, 0.4, 7, 14.0, 80.0)
		if not max_mode:
			# ソナー(単押し): 弾が隠れて、自機に触れた弾はたまる。切れたら全部はね返す
			var active := phase < 3.2
			if active:
				var touched : Array[Dictionary] = []
				for b in _bullets:
					if b["k"] == "e" and b["p"].distance_to(_ship_pos()) < 22.0:
						touched.append(b)
				for b in touched:
					_stored.append(b["p"])
					_bullets.erase(b)
			elif not _stored.is_empty():
				_flash = 0.3
				for p in _stored:
					var dir : Vector2 = (p - _ship_pos()).normalized()
					if dir == Vector2.ZERO:
						dir = Vector2.UP
					_add(p, Vector2(dir.x * 140.0, -abs(dir.y) * 200.0 - 120.0), Color(0.6, 1.0, 1.0), 3.0, "p", 2.0)
				_stored.clear()
		else:
			# MAXソナー: 弾を集めて、バリアにする
			for b in _bullets:
				if b["k"] == "e":
					var d : Vector2 = _ship_pos() - b["p"]
					if d.length() < 70.0:
						b["v"] = d.normalized() * 160.0
			var eaten : Array[Dictionary] = []
			for b in _bullets:
				if b["k"] == "e" and b["p"].distance_to(_ship_pos()) < 16.0:
					eaten.append(b)
			for b in eaten:
				_bullets.erase(b)
				_caught = mini(_caught + 5, 200)
			if phase < 0.1:
				_caught = 0

	func _step_spec(delta : float) -> void:
		# グレイズ: 弾をかすめると、ゲージが溜まる
		_acc2 += delta
		if _acc2 >= 1.0:
			_acc2 = 0.0
			_add(ENEMY_POS + Vector2(0.0, 10.0), Vector2(0.0, 150.0), Color(1.0, 0.3, 0.75), 3.0, "e", 6.0)
			_add(ENEMY_POS + Vector2(-26.0, 10.0), Vector2(0.0, 150.0), Color(1.0, 0.3, 0.75), 3.0, "e", 6.0)
			_add(ENEMY_POS + Vector2(26.0, 10.0), Vector2(0.0, 150.0), Color(1.0, 0.3, 0.75), 3.0, "e", 6.0)
		for b in _bullets:
			if b["k"] == "e" and not b.has("grazed") and abs(b["p"].y - _ship_pos().y) < 6.0 and abs(b["p"].x - _ship_pos().x) < 30.0:
				b["grazed"] = true
				_flash = 0.12
				_gauge = minf(_gauge + 0.14, 1.0)
		if _gauge >= 1.0 and _acc < 99.0:
			_acc += delta
			if _acc > 1.2:
				_acc = 0.0
				_gauge = 0.0

	# ---- 描く

	func _draw() -> void:
		if _ship == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.09, 0.16))
		# 空の筋(流れる雲)
		for i in 6:
			var y := fposmod(i * 31.0 + _t * 36.0, size.y)
			var x := fposmod(i * 53.0, size.x)
			draw_line(Vector2(x, y), Vector2(x + 22.0, y), Color(1.0, 1.0, 1.0, 0.07), 1.0)
		var sname := _ship.ship_name
		# 的
		for e in _enemies():
			var c := Color(0.5, 0.18, 0.2) if _hit <= 0.0 else Color(1.0, 0.85, 0.7)
			draw_rect(Rect2(e - Vector2(22.0, 8.0), Vector2(44.0, 16.0)), c)
			draw_rect(Rect2(e - Vector2(22.0, 8.0), Vector2(44.0, 16.0)), Color(1.0, 0.45, 0.4), false, 1.0)
		if _key.begins_with("PHOENIX:1"):
			var s := 24.0 + sin(_t * 6.0) * 2.0
			draw_rect(Rect2(ENEMY_POS - Vector2(s, s) * 0.5, Vector2(s, s)), Color(1.0, 0.9, 0.3), false, 1.0)
		# ビーム・レーザー・ソナーなど、機体の下に描くもの
		_draw_under(sname)
		# 弾
		for b in _bullets:
			_draw_bullet(b)
		for p in _stored:
			draw_circle(p, 2.0, Color(0.6, 1.0, 1.0, 0.25))
		# 自機
		_draw_ship()
		_draw_over(sname)
		if _flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, _flash * 0.8))
		if _hit > 0.0 and false:
			pass

	func _draw_bullet(b : Dictionary) -> void:
		var c : Color = b["c"]
		var hidden : bool = _page == 2 and _ship.ship_name == "COMPASS:32" and b["k"] == "e" and fmod(_t, 6.0) < 3.2
		if hidden:
			c.a = 0.12
		if b.has("wave"):
			var a : float = b["wave"]
			var dir := Vector2.UP.rotated(deg_to_rad(a))
			var normal := dir.orthogonal()
			var p : Vector2 = b["p"]
			var fade : float = clampf(b["life"] * 1.6, 0.0, 1.0)
			for k in range(-4, 5):
				draw_circle(p + normal * k * 5.0 - dir * absf(k) * 2.0, 2.2, Color(c, 0.9 * fade))
			return
		if b.has("len"):
			var d : Vector2 = b["v"].normalized()
			draw_line(b["p"], b["p"] - d * float(b["len"]), c, maxf(b["r"], 1.5))
			return
		draw_circle(b["p"], b["r"] + 1.5, Color(0.85, 0.6, 1.0, 0.9) if c == BLACK_BULLET else Color(c, 0.35))
		draw_circle(b["p"], b["r"], c)

	func _draw_under(sname : String) -> void:
		var t := _t
		# PHOENIX: Lv5 のビーム(SHOT ページの後半)・MAX のイグナイトレーザー
		if sname == "PHOENIX":
			var beam := false
			var half := 8.0
			var col := Color(1.0, 0.8, 0.45)
			if _page == 0 and fmod(t, 8.0) >= 4.0:
				beam = true
			elif _page == 3 and fmod(t, 6.0) < 5.0:
				beam = true
				half = 15.0
				col = Color(1.0, 0.55, 0.2)
			if beam:
				for i in 3:
					var w := half * (1.0 - i * 0.28) + sin(t * 18.0 + i) * 1.5
					draw_rect(Rect2(_ship_pos().x - w, 0.0, w * 2.0, _ship_pos().y - 12.0), Color(col, 0.35 + i * 0.2))
				draw_rect(Rect2(_ship_pos().x - 2.5, 0.0, 5.0, _ship_pos().y - 12.0), Color(1.0, 1.0, 0.9, 0.9))
		if sname == "BASTION" and _page == 3:
			_draw_blocked_laser()
		# 鏡の跡
		var mirror_page := _page == 2 and (sname == "PHOENIX" or sname == "BASTION")
		for flare in _trail:
			var left : float = 1.0 - (t - flare["born"]) / TRAIL_LIFE
			draw_circle(flare["p"], 11.0 * (0.4 + 0.6 * left), Color(_color, 0.3 * left))
			draw_circle(flare["p"], 4.0 * left, Color(_hot, 0.9 * left))
		# 炎のうず(イグナイト)
		if _page >= 2 and _page <= 3 and sname != "COMPASS:32" and not mirror_page:
			var active := fmod(t, 6.0) < (5.0 if _page == 3 else 3.4)
			if active and not (sname == "VESPA" and _page == 2):
				var r := 34.0 if _page == 2 else 46.0
				for i in 4:
					var rr := r * (0.78 + i * 0.1) + sin(t * 9.0 + i * 1.7) * 2.0
					draw_arc(_ship_pos(), rr, 0.0, TAU, 40, Color(_color, 0.55 - i * 0.1), 2.0)
				draw_circle(_ship_pos(), r * 0.7, Color(_color, 0.22))
		if _page == 3 and fmod(t, 6.0) < 5.0:
			if sname == "BASTION":
				_draw_barrier()
			elif sname == "VESPA":
				_draw_charge_orb()
		# COMPASS: ソナー
		if sname == "COMPASS:32":
			_draw_compass()
		# 低速移動: PHOENIX・BASTION・VESPA の当たり判定の点
		if _page == 1 and sname != "COMPASS:32":
			draw_circle(_ship_pos(), 3.0, Color(1.0, 1.0, 1.0, 0.9))

	## 敵のレーザーが、バリアで押し返されているところ
	func _draw_blocked_laser() -> void:
		var phase := fmod(_t, 3.0)
		if phase < 1.0 or phase > 2.6:
			return
		var x := ENEMY_POS.x
		var end := size.y
		if fmod(_t, 6.0) < 5.0 and absf(x - _ship_pos().x) <= _barrier_half():
			end = _barrier_y(x - _ship_pos().x)
		var w := 7.0 + sin(_t * 30.0)
		var top := ENEMY_POS.y + 8.0
		draw_rect(Rect2(x - w, top, w * 2.0, end - top), Color(1.0, 0.2, 0.5, 0.55))
		draw_rect(Rect2(x - w * 0.4, top, w * 0.8, end - top), Color(1.0, 0.9, 0.95, 0.9))
		if end < size.y:
			draw_circle(Vector2(x, end), w * 1.5, Color(0.7, 0.97, 1.5, 0.6))

	func _draw_barrier() -> void:
		var half := _barrier_half()
		var pts := PackedVector2Array()
		var n := 20
		for i in n + 1:
			var dx := lerpf(-half, half, float(i) / n)
			pts.append(Vector2(_ship_pos().x + dx, _barrier_y(dx)))
		if pts.size() >= 2:
			draw_polyline(pts, Color(0.5, 0.9, 1.4, 0.25), 9.0)
			draw_polyline(pts, Color(0.7, 0.97, 1.5, 0.9), 3.0)

	func _draw_charge_orb() -> void:
		if _acc >= VESPA_RELEASE:
			return
		var st := _vespa_stage(_acc)
		var col : Color = VespaChargeOrb.STAGE_COLORS[st]
		var at := _ship_pos() + Vector2(0.0, -16.0)
		var r := 3.0 + st * 3.0 + _acc * 2.0
		draw_circle(at, r + 5.0, Color(col, 0.2))
		draw_circle(at, r, Color(col, 0.85))
		draw_circle(at, r * 0.45, Color(1.0, 1.0, 1.0, 0.9))

	func _draw_compass() -> void:
		var t := _t
		if _page == 1:
			# 溜めている円
			var phase := fmod(t, 3.0)
			if phase < 1.6:
				var k := phase / 1.6
				draw_arc(_ship_pos(), 36.0 * (1.0 - k) + 6.0, 0.0, TAU, 36, Color(0.5, 0.95, 1.0, 0.3 + k * 0.6), 1.5)
				draw_arc(_ship_pos(), 6.0 + k * 10.0, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, k), 2.0)
		elif _page == 2:
			var phase := fmod(t, 6.0)
			if phase < 3.2:
				var r := 30.0 + fmod(t * 40.0, 24.0)
				draw_arc(_ship_pos(), r, 0.0, TAU, 40, Color(0.4, 0.9, 1.0, 0.6 - (r - 30.0) / 40.0), 1.5)
				draw_arc(_ship_pos(), 24.0, 0.0, TAU, 32, Color(0.4, 0.9, 1.0, 0.5), 1.0)
		elif _page == 3:
			# バリア: 集めた数の分だけ、輪が増える
			var segments := _caught / 50
			draw_arc(_ship_pos(), 38.0, 0.0, TAU, 40, Color(0.4, 0.9, 1.0, 0.35), 1.0)
			for i in 4:
				if i < segments:
					draw_arc(_ship_pos(), 30.0 + i * 4.0, 0.0, TAU, 36, Color(0.5, 1.0, 1.0, 0.8), 2.0)
			var label := "%d / 200" % _caught
			draw_string(FONT, Vector2(size.x - 86.0, size.y - 8.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.6, 1.0, 1.0))

	func _draw_ship() -> void:
		var tex := _ship.icon_texture()
		if tex == null:
			return
		var ts := tex.get_size()
		var k := 30.0 / maxf(ts.x, ts.y)
		var s := ts * k
		draw_set_transform(_ship_pos(), _roll * 0.12, Vector2(cos(_roll), 1.0))
		var shade := 1.0 - absf(_roll) * 0.25
		draw_texture_rect(tex, Rect2(-s * 0.5, s), false, Color(shade, shade, shade))
		draw_set_transform(Vector2.ZERO)
		# 子機(PHOENIX / VESPA / BASTION)
		match _ship.ship_name:
			"VESPA", "PHOENIX":
				if _page == 0 or _page == 3:
					for side in [-1.0, 1.0]:
						draw_rect(Rect2(_ship_pos() + Vector2(side * 24.0 - 3.0, 8.0), Vector2(6.0, 8.0)), Color(0.6, 1.0, 0.8))
			"BASTION":
				var ang := _t * deg_to_rad(150.0)
				for i in 2:
					var p := _ship_pos() + Vector2.from_angle(ang + i * PI) * 22.0
					draw_rect(Rect2(p - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.7, 0.95, 1.0))

	func _draw_over(sname : String) -> void:
		var title := ""
		match _page:
			0:
				if sname == "PHOENIX":
					title = "Lv1" if fmod(_t, 8.0) < 4.0 else "Lv5 BEAM"
			2:
				if sname == "VESPA" and _flash > 0.0:
					title = "CRITICAL!"
				elif sname == "BASTION":
					title = "MIRROR x1.5"
				elif sname == "PHOENIX":
					title = "MIRROR"
			3:
				if sname == "BASTION":
					title = "BARRIER + MISSILE"
				elif sname == "VESPA":
					title = "CHARGE %d" % _vespa_stage(_acc) if _acc < VESPA_RELEASE else "RELEASE!"
		if _page == 4:
			# ゲージ
			draw_rect(Rect2(10.0, size.y - 16.0, 100.0, 7.0), Color(0.0, 0.0, 0.0, 0.5))
			draw_rect(Rect2(10.0, size.y - 16.0, 100.0 * _gauge, 7.0), Color(_color, 0.95))
			draw_rect(Rect2(10.0, size.y - 16.0, 100.0, 7.0), Color(1.0, 1.0, 1.0, 0.7), false, 1.0)
			draw_string(FONT, Vector2(10.0, size.y - 20.0), "IGNITE GAUGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 1.0, 1.0, 0.9))
		if title != "":
			draw_string(FONT, Vector2(10.0, 16.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.95, 0.7))
