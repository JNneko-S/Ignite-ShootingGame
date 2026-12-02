extends Node2D
class_name LepidoWake
## レピドが、海の上を泳いでいる演出(Sea Ice Stage)。ボス(Enemy)の子に置く。船首は下(進む向き)、船尾は上。
## 「進む向き」が分かるように、水の動きは、すべて、船首から船尾へ(下から上へ)流れる。
##   ・船首: 弓なりの波頭(白い弧)と、前へ・横へ飛び散るしぶき
##   ・矢じり(シェブロン): 船首の両わきで生まれて、進む向き(下)を指したまま、後ろへ流れながら広がって消える
##   ・泡の筋: 船のわきから、船尾へ伸びる白い筋(速さの向きに、線が伸びる)
##   ・航跡: 船尾から後ろへ広がる、長いV字の白い筋と、プロペラの渦の泡
##   ・波紋: 船首と船尾で、輪が広がって消える
##   ・船の下の、青白い光(水中の泡の光)
##   ・横へ素早く動いたときは、動いた側の泡としぶきが強くなる
## 強さは、ボスの "wake" メタ(0〜1)で決まる(入り江の中にいるあいだは 0)。船(Z -1)より奥に描く。

## 船の半分の長さと幅(px)。船首は +y(下)、船尾は -y(上)
@export var half_length : float = 185.0
@export var half_width : float = 52.0
@export var max_particles : int = 170
## 水が後ろへ流れる速さ(px/秒)
@export var flow_speed : float = 150.0

var _enemy : Enemy
var _foam : Array[Dictionary] = []      # 泡の筋(世界の位置 p・速さ v・残り life・最大 max・太さ w)
var _spray : Array[Dictionary] = []     # 船首のしぶき
var _chevrons : Array[Dictionary] = []  # 矢じり(世界の位置 p・残り life・最大 max・左右の向き)
var _rings : Array[Dictionary] = []     # 波紋(世界の位置 p・残り life・最大 max)
var _bubbles : Array[Dictionary] = []   # プロペラの渦の泡
var _time : float = 0.0
var _last_x : float = NAN
var _side_speed : float = 0.0
var _strength : float = 0.0
var _chevron_wait : float = 0.0
var _ring_wait : float = 0.0

func _ready() -> void:
	_enemy = get_parent() as Enemy
	z_as_relative = true
	z_index = -2 # 船(Z -1)より奥、背景より手前

func _process(delta : float) -> void:
	if _enemy == null or not is_instance_valid(_enemy):
		return
	_time += delta
	var want := float(_enemy.get_meta(&"wake", 0.0))
	_strength = move_toward(_strength, want, delta * 0.8)
	var x := _enemy.global_position.x
	if not is_nan(_last_x):
		_side_speed = lerpf(_side_speed, (x - _last_x) / maxf(delta, 0.0001), 1.0 - exp(-8.0 * delta))
	_last_x = x
	global_position = _enemy.global_position
	if _strength > 0.02:
		_emit(delta)
	_age_all(delta)
	queue_redraw()

func _emit(delta : float) -> void:
	var boost := minf(absf(_side_speed) / 260.0, 1.0)
	# 泡の筋
	var rate := (55.0 + 90.0 * boost) * _strength
	var n := int(rate * delta) + (1 if randf() < fmod(rate * delta, 1.0) else 0)
	for i in n:
		if _foam.size() >= max_particles:
			break
		var side := -1.0 if randf() < 0.5 else 1.0
		var y := randf_range(-half_length * 0.7, half_length * 0.95)
		var edge := half_width * (0.5 + 0.5 * (1.0 - absf(y) / half_length)) + randf_range(0.0, 8.0)
		var life := randf_range(0.8, 1.6)
		_foam.append({"p": global_position + Vector2(side * edge, y), "v": Vector2(side * randf_range(14.0, 40.0) + (side * _side_speed * 0.05), -flow_speed * randf_range(0.8, 1.3)), "life": life, "max": life, "w": randf_range(1.5, 3.5)})
	# 船首のしぶき(前・横へ飛び散って、落ちる)
	var spray_rate := (30.0 + 70.0 * boost) * _strength
	var sn := int(spray_rate * delta) + (1 if randf() < fmod(spray_rate * delta, 1.0) else 0)
	for i in sn:
		var side := -1.0 if randf() < 0.5 else 1.0
		var life := randf_range(0.35, 0.7)
		_spray.append({"p": global_position + Vector2(side * randf_range(4.0, 22.0), half_length * 0.96), "v": Vector2(side * randf_range(40.0, 120.0), randf_range(30.0, 110.0)), "life": life, "max": life})
	# 矢じり: 一定の間隔で、船首の両わきから流す
	_chevron_wait -= delta
	if _chevron_wait <= 0.0:
		_chevron_wait = 0.2
		for side in [-1.0, 1.0]:
			_chevrons.append({"p": global_position + Vector2(side * (half_width * 0.35), half_length * 0.8), "life": 1.6, "max": 1.6, "side": side})
	# 波紋: 船首と船尾から
	_ring_wait -= delta
	if _ring_wait <= 0.0:
		_ring_wait = 0.45
		_rings.append({"p": global_position + Vector2(0.0, half_length * 0.9), "life": 1.4, "max": 1.4})
		_rings.append({"p": global_position + Vector2(0.0, -half_length * 0.85), "life": 1.8, "max": 1.8})
	# プロペラの渦の泡(船尾)
	if _bubbles.size() < 40 and randf() < 0.9 * _strength:
		var life := randf_range(0.7, 1.3)
		_bubbles.append({"p": global_position + Vector2(randf_range(-30.0, 30.0), -half_length + randf_range(-6.0, 8.0)), "v": Vector2(randf_range(-30.0, 30.0), -randf_range(60.0, 140.0)), "life": life, "max": life, "r": randf_range(1.5, 4.0)})

func _age_all(delta : float) -> void:
	for p in _foam:
		p["life"] = float(p["life"]) - delta
		p["p"] = (p["p"] as Vector2) + (p["v"] as Vector2) * delta
	for p in _spray:
		p["life"] = float(p["life"]) - delta
		p["p"] = (p["p"] as Vector2) + (p["v"] as Vector2) * delta
		p["v"] = (p["v"] as Vector2) * (1.0 - 2.0 * delta)
	for c in _chevrons:
		c["life"] = float(c["life"]) - delta
		c["p"] = (c["p"] as Vector2) + Vector2(0.0, -flow_speed * 0.9) * delta # 後ろ(上)へ流れる
	for r in _rings:
		r["life"] = float(r["life"]) - delta
		r["p"] = (r["p"] as Vector2) + Vector2(0.0, -flow_speed * 0.5) * delta
	for b in _bubbles:
		b["life"] = float(b["life"]) - delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["v"] = (b["v"] as Vector2) + Vector2(sin(_time * 8.0 + float(b["r"]) * 5.0) * 60.0 * delta, 0.0)
	_foam = _foam.filter(func(p : Dictionary) -> bool: return float(p["life"]) > 0.0)
	_spray = _spray.filter(func(p : Dictionary) -> bool: return float(p["life"]) > 0.0)
	_chevrons = _chevrons.filter(func(c : Dictionary) -> bool: return float(c["life"]) > 0.0)
	_rings = _rings.filter(func(r : Dictionary) -> bool: return float(r["life"]) > 0.0)
	_bubbles = _bubbles.filter(func(b : Dictionary) -> bool: return float(b["life"]) > 0.0)

func _draw() -> void:
	if _strength <= 0.02:
		return
	var a := _strength
	# 船の下の、青白い光
	for i in 4:
		var r := 1.0 - i * 0.18
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.62 * r, r))
		draw_circle(Vector2.ZERO, half_length * 1.05, Color(0.55, 0.9, 1.0, (0.05 + 0.02 * sin(_time * 3.0)) * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 波紋
	for r in _rings:
		var k := 1.0 - float(r["life"]) / float(r["max"])
		var c := to_local(r["p"] as Vector2)
		draw_set_transform(c, 0.0, Vector2(1.0, 0.55))
		draw_arc(Vector2.ZERO, 14.0 + 120.0 * k, 0.0, TAU, 40, Color(0.9, 0.98, 1.0, 0.45 * (1.0 - k) * a), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 船尾の航跡: 後ろ(上)へ広がる、長いV字の筋
	var stern := Vector2(0.0, -half_length)
	for line in 7:
		var spread := (float(line) - 3.0) * 0.45
		var pts := PackedVector2Array()
		for i in 14:
			var t := float(i) / 13.0
			var wob := sin(_time * 5.0 + t * 7.0 + line) * 3.5 * t
			pts.append(stern + Vector2(spread * (12.0 + t * 120.0) + wob, -t * 340.0))
		for i in range(1, pts.size()):
			var k := 1.0 - float(i) / pts.size()
			draw_line(pts[i - 1], pts[i], Color(0.9, 0.98, 1.0, 0.38 * k * a), 2.0 + 4.0 * k)
	# 泡の筋(進む向きと逆に、線が伸びる)
	for p in _foam:
		var k := float(p["life"]) / float(p["max"])
		var head := to_local(p["p"] as Vector2)
		var v := p["v"] as Vector2
		draw_line(head, head - v.normalized() * (10.0 + 16.0 * (1.0 - k)), Color(0.93, 0.99, 1.0, 0.7 * k * a), float(p["w"]))
	# 矢じり: 進む向き(下)を指す
	for c in _chevrons:
		var k := 1.0 - float(c["life"]) / float(c["max"])
		var apex := to_local(c["p"] as Vector2)
		var side : float = c["side"]
		var wing := 16.0 + 30.0 * k
		var back := 10.0 + 18.0 * k
		var col := Color(1.0, 1.0, 1.0, 1.0 * (1.0 - k * 0.8) * a)
		draw_line(apex, apex + Vector2(side * wing, -back), col, 4.5 - 2.0 * k)
		draw_line(apex, apex + Vector2(-side * wing, -back), col, 4.5 - 2.0 * k)
	# 船首の波頭: 弓なりの、白い波
	var bow := Vector2(0.0, half_length * 1.0)
	for layer in 3:
		var pts2 := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0 * 2.0 - 1.0
			var wob := sin(_time * 8.0 + t * 6.0 + layer) * 2.0
			pts2.append(bow + Vector2(t * (half_width + 26.0 + layer * 8.0), 14.0 + layer * 8.0 - absf(t) * (30.0 + layer * 6.0) + wob))
		for i in range(1, pts2.size()):
			draw_line(pts2[i - 1], pts2[i], Color(1.0, 1.0, 1.0, (0.85 - layer * 0.22) * a), 4.0 - layer * 1.0)
	# しぶき
	for s in _spray:
		var k := float(s["life"]) / float(s["max"])
		var pos := to_local(s["p"] as Vector2)
		draw_circle(pos, 1.5 + 2.5 * k, Color(1.0, 1.0, 1.0, 0.9 * k * a))
	# プロペラの渦の泡(輪郭つき)
	for b in _bubbles:
		var k := float(b["life"]) / float(b["max"])
		var pos := to_local(b["p"] as Vector2)
		draw_arc(pos, float(b["r"]), 0.0, TAU, 10, Color(0.95, 1.0, 1.0, 0.8 * k * a), 1.2)
