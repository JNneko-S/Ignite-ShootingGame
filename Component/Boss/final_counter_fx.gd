extends Node2D
class_name FinalCounterFX
## ラスボスのカウンター大技中、異色の動きをする紫のカウンター弾(counter_hp_ratio > 0)に
## ネオン紫の軌跡リボン・位相点滅(フェーズ跳躍)リング・星環コンステレーション線を描画する。
## これにより「ブーメラン旋回→半透明フェーズ停止→逆カーブフック / ヘアピン逆走」の軌道が一目で読める!

const MAX_TRAIL := 28

var _enemy : Enemy
var _trails : Dictionary = {} # instance_id -> {"b": EnemyBullet, "pts": PackedVector2Array, "t": float}
var _time : float = 0.0

func _ready() -> void:
	_enemy = get_parent() as Enemy
	top_level = true
	z_index = 36 # 敵弾(37)の直背面に描いて視認性を高める

func _any_spell_active() -> bool:
	if _enemy == null or not is_instance_valid(_enemy) or _enemy._is_dead:
		return false
	return bool(_enemy.get_meta(&"counter_spell", false))

func _physics_process(delta : float) -> void:
	_time += delta
	if not _any_spell_active():
		if not _trails.is_empty():
			_trails.clear()
			queue_redraw()
		return

	# 生存中の紫カウンター弾を収集して軌跡を更新
	var alive_ids : Dictionary = {}
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var b := node as EnemyBullet
		if b == null or b.counter_hp_ratio <= 0.0 or not b.is_normal():
			continue
		var id := b.get_instance_id()
		alive_ids[id] = true
		if not _trails.has(id):
			_trails[id] = {"b": b, "pts": PackedVector2Array([b.global_position]), "t": 0.0}
		else:
			var d : Dictionary = _trails[id]
			d["t"] = float(d["t"]) + delta
			var pts : PackedVector2Array = d["pts"]
			if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(b.global_position) >= 16.0:
				pts.append(b.global_position)
				if pts.size() > MAX_TRAIL:
					pts.remove_at(0)
				d["pts"] = pts

	for id in _trails.keys():
		if not alive_ids.has(id):
			_trails.erase(id)
	queue_redraw()

func _draw() -> void:
	if _trails.is_empty():
		return
	var centers : Array[Vector2] = []
	for id in _trails:
		var d : Dictionary = _trails[id]
		var raw = d.get("b")
		if not is_instance_valid(raw):
			continue
		var b := raw as EnemyBullet
		if b == null:
			continue
		var pos := b.global_position
		centers.append(pos)
		var pts : PackedVector2Array = d["pts"]
		if pts.size() >= 2:
			# グラデーション風に外周ネオン紫＋中心白紫の彗星リボンを描く
			var n := pts.size()
			for i in range(n - 1):
				var u := float(i + 1) / float(n)
				var w_outer := lerpf(2.0, 9.0, u)
				var w_core := lerpf(1.0, 3.2, u)
				draw_line(pts[i], pts[i + 1], Color(0.68, 0.22, 1.0, 0.42 * u), w_outer, true)
				draw_line(pts[i], pts[i + 1], Color(0.96, 0.84, 1.0, 0.72 * u), w_core, true)

		# 位相点滅(fade_to で半透明化中)の瞬間は二重の魔方陣リングを出して方向転換を予告!
		if b.modulate.a < 0.88:
			var ph := 1.0 - b.modulate.a
			var r := 22.0 + 18.0 * ph
			draw_arc(pos, r, 0.0, TAU, 32, Color(0.92, 0.48, 1.0, 0.85), 2.5, true)
			draw_arc(pos, r * 0.62, _time * 5.0, _time * 5.0 + PI * 1.4, 24, Color(1.0, 0.88, 1.0, 0.9), 2.0, true)
			for k in 4:
				var a := _time * -4.2 + k * PI * 0.5
				var dir := Vector2.from_angle(a)
				draw_line(pos + dir * (r - 5.0), pos + dir * (r + 7.0), Color(1.0, 0.72, 1.0, 0.9), 2.0, true)

	# 複数弾が同時に展開しているときは星環コンステレーションの細い糸で結ぶ
	if centers.size() >= 2:
		for i in range(centers.size()):
			var a := centers[i]
			var b := centers[(i + 1) % centers.size()]
			if a.distance_to(b) < 340.0:
				draw_line(a, b, Color(0.76, 0.36, 1.0, 0.22), 1.5, true)
