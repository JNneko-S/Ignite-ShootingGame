extends Node2D
class_name MirrorGuide
## 鏡の予告線。イグナイト中、鏡(跡の火)へ向かっている敵弾に、「当たる場所」と「返る向き」を細い線で見せる。
## 見た目だけで、弾も鏡も動かさない。IgniteAura の子として置く。
## 返る向きは、跡(鏡)に垂直な向き(入射角に関係なし)。狙いの補正(レベルが低いほど強い)は、返ったあとに曲がる分なので、線には入れない。

## 予告を出す、弾から鏡までの距離(px)
const LOOK_AHEAD : float = 150.0
## 予告線の長さ(px)
const LINE_LENGTH : float = 64.0
## 同時に出す予告の数(近い順)
const MAX_GUIDES : int = 20
## 当たると返る弾の大きさ(px)として足す余白
const BULLET_PAD : float = 4.0

const CORE := Color(1.0, 0.97, 0.8)
const GLOW := Color(1.0, 0.62, 0.18)

var aura : IgniteAura
var _guides : Array = []

func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	z_as_relative = false
	z_index = 36 # 炎(34〜35)より手前、敵弾(37)より奥
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

func _physics_process(_delta : float) -> void:
	_guides.clear()
	if aura == null:
		queue_redraw()
		return
	var flares : Array = aura.get("_flares")
	var live : Array = []
	for f in flares:
		if is_instance_valid(f) and not f._gone and f.tangent != Vector2.ZERO and f.scale.x > 0.3:
			live.append(f)
	if not live.is_empty():
		for node in get_tree().get_nodes_in_group("enemy_bullet"):
			var b := node as EnemyBullet
			if b == null or not b.is_normal() or b.is_unreflectable():
				continue
			var hit := _first_hit(b, live)
			if not hit.is_empty():
				_guides.append(hit)
		_guides.sort_custom(func(x, y): return x[2] < y[2])
		if _guides.size() > MAX_GUIDES:
			_guides.resize(MAX_GUIDES)
	queue_redraw()

## 弾が最初に当たる鏡の、[当たる位置, 返る向き, 弾からの距離]。当たらなければ空
func _first_hit(b : EnemyBullet, live : Array) -> Array:
	var best : Array = []
	var dir := b.direction
	for f in live:
		var to : Vector2 = f.global_position - b.global_position
		var along := to.dot(dir)
		if along < 0.0 or along > LOOK_AHEAD:
			continue
		var perp := absf(to.cross(dir))
		var reach : float = f.get("_radius") * f.scale.x + BULLET_PAD
		if perp > reach:
			continue
		var normal : Vector2 = f.tangent.orthogonal()
		if f.lean_dir != Vector2.ZERO:
			normal = f.lean_dir
		else:
			if (b.global_position - f.global_position).dot(normal) < 0.0:
				normal = -normal
			if dir.dot(normal) >= 0.0:
				continue # 鏡から離れていく弾は、そのまま通る
		var dist := along - sqrt(maxf(reach * reach - perp * perp, 0.0))
		if best.is_empty() or dist < best[2]:
			var reflected := normal # 跡に垂直に返る
			best = [b.global_position + dir * maxf(dist, 0.0), reflected, dist, f.tangent]
	return best

func _draw() -> void:
	var silver := Color(0.88, 0.97, 1.0)
	for g in _guides:
		var p : Vector2 = g[0]
		var d : Vector2 = g[1]
		var tan : Vector2 = g[3]
		var near := 1.0 - clampf(float(g[2]) / LOOK_AHEAD, 0.0, 1.0) # 近づくほど濃く
		var a := (0.28 + 0.55 * near) * GameSettings.flash_scale()
		var tip := p + d * LINE_LENGTH
		# 当たる鏡の面(小さな反射バー) + 返る向きの矢印
		draw_line(p - tan * 8.0, p + tan * 8.0, Color(silver, a * 0.9), 2.0)
		draw_circle(p, 2.8, Color(CORE, a))
		draw_line(p, tip, Color(GLOW, a * 0.78), 3.0)
		draw_line(p, tip, Color(CORE, a), 1.2)
		var side := d.orthogonal() * 4.5
		draw_line(tip, tip - d * 9.0 + side, Color(CORE, a), 1.6)
		draw_line(tip, tip - d * 9.0 - side, Color(CORE, a), 1.6)
