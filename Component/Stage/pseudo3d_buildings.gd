extends Node2D
class_name Pseudo3DBuildings
## 2.5D 疑似3D立体建物レイヤー（放射パース壁面＋屋上パラクス＋鋼鉄トラス橋）。
## 2Dのまま、各建物の「底面」と「画面中央（自機／カメラ）から放射状にズラした屋上」を側面ポリゴンで繋ぎ、
## スクロールや自機移動に合わせてビル群・要塞塔・橋脚が本物の3Dのように傾きながら流れる。

enum Style { CITY_INDUSTRIAL, FORTRESS_CRIMSON, SKY_TOWERS }

@export var style : Style = Style.CITY_INDUSTRIAL
@export var scroll_speed : float = 115.0
@export var sway_follow : float = 0.45
@export var draw_bridges : bool = true
## 0〜1 の表示強さ（演出のフェードイン／アウト用）
var intensity : float = 1.0

var _scroll : float = 0.0
var _time : float = 0.0
var _cam_x : float = 240.0
var _buildings : Array[Dictionary] = []

func _ready() -> void:
	z_index = -10
	_rebuild_layout()

func set_style(new_style : Style) -> void:
	style = new_style
	_rebuild_layout()

func _rebuild_layout() -> void:
	_buildings.clear()
	var presets : Array[Array] = [
		# [x_ratio, y_off, w, d, height_factor]
		[0.14,   0.0, 54.0, 66.0, 0.34],
		[0.86,  48.0, 58.0, 74.0, 0.38],
		[0.19, 155.0, 44.0, 52.0, 0.24],
		[0.82, 200.0, 50.0, 58.0, 0.30],
		[0.12, 310.0, 62.0, 76.0, 0.42],
		[0.88, 360.0, 56.0, 68.0, 0.36],
		[0.24, 465.0, 42.0, 48.0, 0.22],
		[0.77, 510.0, 48.0, 54.0, 0.28],
	]
	for i in presets.size():
		var p : Array = presets[i]
		_buildings.append({
			"xr": float(p[0]),
			"y0": float(p[1]),
			"w": float(p[2]),
			"d": float(p[3]),
			"h": float(p[4]),
			"seed": float(i) * 1.9,
		})

func _process(delta : float) -> void:
	_time += delta
	_scroll += scroll_speed * delta
	var view := CameraView.visible_rect(self)
	var target_x := view.get_center().x
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		target_x = lerpf(view.get_center().x, player.global_position.x, sway_follow)
	_cam_x = lerpf(_cam_x, target_x, 1.0 - exp(-6.0 * delta))
	queue_redraw()

func _draw() -> void:
	if intensity <= 0.01:
		return
	var view := CameraView.visible_rect(self)
	var inv := get_global_transform().affine_inverse()
	var cx := _cam_x
	var cy := view.position.y + view.size.y * 0.48
	var span_y := view.size.y + 180.0

	var bg_col : Color
	var road_col : Color
	var wall_col : Color
	var roof_col : Color
	var win_col : Color
	var bridge_col : Color
	match style:
		Style.FORTRESS_CRIMSON:
			bg_col = Color(0.08, 0.05, 0.07, intensity)
			road_col = Color(0.13, 0.08, 0.10, intensity)
			wall_col = Color(0.16, 0.11, 0.14, intensity)
			roof_col = Color(0.25, 0.17, 0.20, intensity)
			win_col = Color(1.0, 0.36, 0.22, 0.48 * intensity)
			bridge_col = Color(0.55, 0.32, 0.30, 0.78 * intensity)
		Style.SKY_TOWERS:
			bg_col = Color(0.07, 0.12, 0.20, intensity)
			road_col = Color(0.10, 0.18, 0.28, intensity)
			wall_col = Color(0.14, 0.22, 0.34, intensity)
			roof_col = Color(0.26, 0.38, 0.52, intensity)
			win_col = Color(0.56, 0.88, 1.0, 0.45 * intensity)
			bridge_col = Color(0.62, 0.78, 0.92, 0.72 * intensity)
		_:
			bg_col = Color(0.08, 0.09, 0.13, intensity)
			road_col = Color(0.12, 0.14, 0.19, intensity)
			wall_col = Color(0.17, 0.20, 0.27, intensity)
			roof_col = Color(0.28, 0.33, 0.42, intensity)
			win_col = Color(1.0, 0.70, 0.34, 0.44 * intensity)
			bridge_col = Color(0.52, 0.60, 0.72, 0.76 * intensity)

	# 1) 地上ベース＆中央幹線（縦スクロール目印）
	var tl := inv * view.position
	var br := inv * view.end
	draw_rect(Rect2(tl, br - tl), bg_col)
	var road_w := view.size.x * 0.34
	var road_l := inv * Vector2(view.get_center().x - road_w * 0.5, view.position.y)
	var road_r := inv * Vector2(view.get_center().x + road_w * 0.5, view.end.y)
	draw_rect(Rect2(road_l, road_r - road_l), road_col)

	var dash_step := 38.0
	var dash_off := fposmod(_scroll, dash_step)
	var y_cur := view.position.y - dash_step + dash_off
	while y_cur < view.end.y + dash_step:
		var p0 := inv * Vector2(view.get_center().x, y_cur)
		var p1 := inv * Vector2(view.get_center().x, y_cur + 16.0)
		draw_line(p0, p1, Color(win_col.r, win_col.g, win_col.b, 0.28 * intensity), 1.4)
		y_cur += dash_step

	# 2) カメラ中心からの距離でソート（遠い→近いペインター法）して2.5D立体ビルを描画!
	var draw_list : Array[Dictionary] = []
	for b in _buildings:
		var bx := view.position.x + view.size.x * float(b["xr"])
		var by := view.position.y - 90.0 + fposmod(float(b["y0"]) + _scroll, span_y)
		var d2 := Vector2(bx - cx, by - cy).length_squared()
		draw_list.append({"b": b, "x": bx, "y": by, "d2": d2})
	draw_list.sort_custom(func(a : Dictionary, b : Dictionary) -> bool: return float(a["d2"]) > float(b["d2"]))

	for item in draw_list:
		var b : Dictionary = item["b"]
		_draw_building(inv, float(item["x"]), float(item["y"]), float(b["w"]), float(b["d"]),
			float(b["h"]), float(b["seed"]), cx, cy, wall_col, roof_col, win_col)

	# 3) 頭上を通過する鋼鉄トラス橋（立体感と速度感を強調!）
	if draw_bridges:
		var bridge_y := view.position.y - 90.0 + fposmod(_scroll * 1.25 + 210.0, view.size.y + 220.0)
		var bl := inv * Vector2(view.position.x - 20.0, bridge_y)
		var br_pt := inv * Vector2(view.end.x + 20.0, bridge_y)
		draw_line(bl, br_pt, bridge_col, 3.0)
		draw_line(bl + Vector2(0, 14), br_pt + Vector2(0, 14), Color(bridge_col.r, bridge_col.g, bridge_col.b, bridge_col.a * 0.55), 1.8)
		var step_x := 28.0
		var x_cur := view.position.x - 20.0
		while x_cur < view.end.x + 20.0:
			var a := inv * Vector2(x_cur, bridge_y - 8.0)
			var m := inv * Vector2(x_cur + step_x * 0.5, bridge_y + 10.0)
			var c_pt := inv * Vector2(x_cur + step_x, bridge_y - 8.0)
			draw_line(a, m, Color(bridge_col.r, bridge_col.g, bridge_col.b, bridge_col.a * 0.7), 1.4)
			draw_line(m, c_pt, Color(bridge_col.r, bridge_col.g, bridge_col.b, bridge_col.a * 0.7), 1.4)
			x_cur += step_x

func _draw_building(inv : Transform2D, bx : float, by : float, bw : float, bd : float,
		h_fac : float, seed_v : float, cx : float, cy : float,
		wall_col : Color, roof_col : Color, win_col : Color) -> void:
	var hw := bw * 0.5
	var hd := bd * 0.5
	var base : Array[Vector2] = [
		Vector2(bx - hw, by - hd),
		Vector2(bx + hw, by - hd),
		Vector2(bx + hw, by + hd),
		Vector2(bx - hw, by + hd),
	]
	var roof : Array[Vector2] = []
	for p in base:
		roof.append(p + Vector2(p.x - cx, p.y - cy) * h_fac)

	# 地上影
	var sh_tl := inv * (base[0] + Vector2(10.0, 10.0))
	var sh_br := inv * (base[2] + Vector2(10.0, 10.0))
	draw_rect(Rect2(sh_tl, sh_br - sh_tl), Color(0.01, 0.02, 0.04, 0.45 * intensity))

	# 4面の立体壁ポリゴン＋階層ウィンドウライン
	var faces : Array = [[0, 1, 0.72], [2, 3, 0.55], [3, 0, 0.88], [1, 2, 0.62]]
	for f in faces:
		var i0 : int = int(f[0])
		var i1 : int = int(f[1])
		var shade : float = float(f[2])
		var poly := PackedVector2Array([inv * base[i0], inv * base[i1], inv * roof[i1], inv * roof[i0]])
		var c := Color(wall_col.r * shade, wall_col.g * shade, wall_col.b * shade, wall_col.a)
		draw_colored_polygon(poly, c)
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]),
			Color(0.72, 0.84, 0.98, 0.16 * intensity), 0.9)
		# 窓帯3段
		for k in range(1, 4):
			var u := float(k) / 4.0
			var w0 := inv * base[i0].lerp(roof[i0], u)
			var w1 := inv * base[i1].lerp(roof[i1], u)
			draw_line(w0, w1, win_col, 1.1)

	# 屋上面＋縁取り＋赤色航空障害灯
	var r_poly := PackedVector2Array([inv * roof[0], inv * roof[1], inv * roof[2], inv * roof[3]])
	draw_colored_polygon(r_poly, roof_col)
	draw_polyline(PackedVector2Array([r_poly[0], r_poly[1], r_poly[2], r_poly[3], r_poly[0]]),
		Color(0.80, 0.90, 1.0, 0.30 * intensity), 1.1)
	var r_center := (r_poly[0] + r_poly[2]) * 0.5
	var blink := 0.40 + 0.60 * sin(_time * 6.5 + seed_v)
	draw_circle(r_center, 2.4, Color(1.0, 0.28, 0.18, blink * intensity))
