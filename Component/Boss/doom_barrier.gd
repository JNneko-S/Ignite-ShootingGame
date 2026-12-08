extends Node2D
## ネクサニア・ディザスターの背後で回る、ハニカム六角形のバリア(見た目だけ。当たりはない)。
## ボスの直下に置く。形態が進むごとに、外側に層が1つ増える。弾が読めるように、薄く描く。

## 層ごとの: 内側と外側の半径、六角形1つの大きさ、回る速さ(ラジアン/秒)、切れ目の数
const LAYERS := [
	{"inner": 68.0, "outer": 92.0, "cell": 8.5, "spin": 0.35, "gaps": 3},
	{"inner": 104.0, "outer": 126.0, "cell": 9.5, "spin": -0.26, "gaps": 4},
	{"inner": 138.0, "outer": 162.0, "cell": 10.5, "spin": 0.18, "gaps": 6},
]
const COLORS := [Color(1.0, 0.55, 0.1), Color(1.0, 0.36, 0.08), Color(1.0, 0.16, 0.2)]

var _phases : Node
## 層ごとの六角形の中心(回る前の位置)
var _cells : Array = []
var _open : Array[float] = [0.0, 0.0, 0.0]
var _time : float = 0.0
var _hex := PackedVector2Array()

func _ready() -> void:
	z_index = 1 # ボスの絵(z_index 2)より下
	_phases = get_parent().get_node_or_null("BossPhaseController")
	for i in 6:
		_hex.append(Vector2.from_angle(TAU * i / 6.0))
	for data in LAYERS:
		_cells.append(_honeycomb(data))

## inner〜outer の輪の中に敷き詰めた六角形の中心。切れ目の所は抜く
func _honeycomb(data : Dictionary) -> PackedVector2Array:
	var cells := PackedVector2Array()
	var size : float = data["cell"]
	var reach := ceili(data["outer"] / (size * 1.5)) + 2
	var sector : float = TAU / data["gaps"]
	for q in range(-reach, reach + 1):
		for r in range(-reach * 2, reach * 2 + 1):
			var p := Vector2(1.5 * q, sqrt(3.0) * (r + q * 0.5)) * size
			var d := p.length()
			if d < data["inner"] or d > data["outer"]:
				continue
			if fposmod(p.angle(), sector) < sector * 0.16:
				continue
			cells.append(p)
	return cells

func _physics_process(delta : float) -> void:
	var form : int = clampi(_phases.current_phase(), 0, 2) if _phases else 0
	_time += delta
	for i in _open.size():
		_open[i] = move_toward(_open[i], 1.0 if form >= i else 0.0, delta * 0.9)
	queue_redraw()

func _draw() -> void:
	for i in LAYERS.size():
		var open : float = ease(_open[i], 0.35)
		if open <= 0.0:
			continue
		var data : Dictionary = LAYERS[i]
		var size : float = data["cell"]
		var turn : float = _time * data["spin"]
		var grow := lerpf(0.45, 1.0, open) * (1.0 + 0.02 * sin(_time * 2.4 + i * 2.0))
		var color : Color = COLORS[i]
		for cell in _cells[i]:
			var at : Vector2 = cell.rotated(turn) * grow
			# 輪を回る光の波
			var wave := pow(0.5 + 0.5 * sin(at.angle() * 3.0 - _time * 4.0 * signf(data["spin"]) + i), 3.0)
			var points := PackedVector2Array()
			for corner in _hex:
				points.append(at + (corner * (size - 1.2) * grow).rotated(turn))
			if wave > 0.35:
				draw_colored_polygon(points, Color(color, 0.2 * wave * open))
			points.append(points[0])
			# 明るい地面でも見えるように、暗い縁を下に敷く
			draw_polyline(points, Color(0.18, 0.02, 0.0, 0.3 * open), 3.0)
			draw_polyline(points, Color(color.lerp(Color(1, 0.95, 0.6), wave * 0.6), (0.34 + 0.4 * wave) * open), 1.3)
