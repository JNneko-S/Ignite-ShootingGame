extends Node2D
class_name Stage2RailPerspective
## ステージ2（列車ステージ）専用の背景位置依存・疑似3D架線門＆電線パース。
##   - 3D開幕／3D列車接近カットイン（Pixel3DBackdrop の _build_rail_gantry_corridor）と完全に同一の
##     「4本複々線を丸ごと跨ぐ鋼鉄H型トラス架線門（rail_gantry_truss.png）＋外向き腕金＋沿線高圧電線＋4本架線」を描画！
##   - 支柱・架線門・縦架線のすべてを RailGround の実ワールド座標（rail_x / scrolled）へ厳密固定するため、
##     自機が左右へ移動しても絶対に自機へ付いてこない！

const _GANTRY_TRUSS_PATH := "res://Assets/Stage3D/rail_gantry_truss.png"

@export var gantry_spacing : float = 360.0
@export var pillar_height_ratio : float = 0.16

var _rail : RailGround
var _truss_tex : Texture2D

func _ready() -> void:
	z_as_relative = false
	# 線路(-10)・地上(-5)・全列車(-2)より必ず手前、自機/自機弾(1)・空中敵/レーザー(2)・敵弾(37)より確実に奥!
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_truss_tex = _load_tex(_GANTRY_TRUSS_PATH)

static func _load_tex(res_path : String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res := load(res_path) as Texture2D
		if res:
			return res
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	return ImageTexture.create_from_image(img) if img else null

func _process(_delta : float) -> void:
	if not is_instance_valid(_rail):
		_rail = RailGround.of(self)
	# 3D開幕・3D列車接近カットイン(Pixel3DBackdrop, z=-4)が覆っている間は2D真上架線を滑らかに退避し、重複を防ぐ!
	var bg3d_alpha := _active_3d_backdrop_alpha()
	modulate.a = clampf(1.0 - bg3d_alpha, 0.0, 1.0)
	visible = modulate.a > 0.01
	if visible:
		queue_redraw()

func _active_3d_backdrop_alpha() -> float:
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene == null:
		return 0.0
	var max_a := 0.0
	for node in scene.find_children("*", "Pixel3DBackdrop", true, false):
		if node is CanvasItem and (node as CanvasItem).visible:
			max_a = maxf(max_a, float(node.get("intensity")))
	return max_a

func _draw() -> void:
	var view := CameraView.visible_rect(self)
	if view.size.x <= 1.0:
		return
	if not is_instance_valid(_rail):
		_rail = RailGround.of(self)
	if not is_instance_valid(_rail):
		return

	var inv := get_global_transform().affine_inverse()
	var scrolled : float = _rail.scrolled
	var rail_cnt : int = _rail.rail_count()
	var tile_cnt : int = maxi(rail_cnt / 4, 1)
	# 消失点は「背景カメラ中央」のみ（自機座標へ一切寄せない！）
	var cam_center := view.get_center()
	var vp := Vector2(cam_center.x, view.position.y + view.size.y * 0.44)
	var wire_shift_k := pillar_height_ratio * 0.46

	# 1) 4本線路の頭上トロリー線＋両脇の沿線高圧送電線（すべて完全背景ワールドX固定!）
	for r in rail_cnt:
		var rx : float = _rail.rail_x(r)
		if rx < view.position.x - 120.0 or rx > view.end.x + 120.0:
			continue
		var wx : float = rx + (rx - vp.x) * wire_shift_k
		var p_top := inv * Vector2(roundf(wx), view.position.y - 24.0)
		var p_bot := inv * Vector2(roundf(wx), view.end.y + 24.0)
		draw_line(p_top, p_bot, Color(0.10, 0.12, 0.16, 0.46), 1.5, false)
		draw_line(p_top + Vector2(1.0, 0.0), p_bot + Vector2(1.0, 0.0), Color(0.42, 0.48, 0.58, 0.24), 1.0, false)

	# 各4複線タイル両脇の外向き腕金に掛かる沿線高圧送電線（3Dカットインの post_x + 1.25 / 1.55 と一致!）
	for t_idx in tile_cnt:
		var base_r := t_idx * 4
		if base_r + 3 >= rail_cnt:
			continue
		var post_l := _rail.rail_x(base_r) - 72.0
		var post_r := _rail.rail_x(base_r + 3) + 72.0
		for px_side in [post_l - 22.0, post_l - 34.0, post_r + 22.0, post_r + 34.0]:
			if px_side < view.position.x - 120.0 or px_side > view.end.x + 120.0:
				continue
			var wx : float = px_side + (px_side - vp.x) * (pillar_height_ratio * 0.60)
			var pt := inv * Vector2(roundf(wx), view.position.y - 24.0)
			var pb := inv * Vector2(roundf(wx), view.end.y + 24.0)
			draw_line(pt, pb, Color(0.12, 0.14, 0.18, 0.36), 1.2, false)

	# 2) 3Dカットインと同一の「4複々線またぎ鋼鉄H型トラス架線門」（scrolled 完全同期!）
	var span := maxf(gantry_spacing, 160.0)
	var first_idx := int(floor((view.position.y - span - scrolled) / span))
	var last_idx := int(ceil((view.end.y + span - scrolled) / span))

	for idx in range(first_idx, last_idx + 1):
		var gy : float = float(idx) * span + scrolled
		for t_idx in tile_cnt:
			var base_r := t_idx * 4
			if base_r + 3 >= rail_cnt:
				continue
			var post_l : float = _rail.rail_x(base_r) - 72.0
			var post_r : float = _rail.rail_x(base_r + 3) + 72.0
			if post_r < view.position.x - 160.0 or post_l > view.end.x + 160.0:
				continue

			# 線路上に落ちる架線門の薄い落ち影（立体高さを演出）
			var sh_l := inv * Vector2(post_l, gy + 14.0)
			var sh_r := inv * Vector2(post_r, gy + 14.0)
			draw_line(sh_l, sh_r, Color(0.04, 0.05, 0.08, 0.24), 14.0, false)

			# 左右の鋼鉄H型架線柱＋外向き高圧腕金（クロスアーム）
			var top_l := _draw_h_column(inv, post_l, gy, vp, -1.0)
			var top_r := _draw_h_column(inv, post_r, gy, vp, +1.0)

			# 左右柱を繋ぐオープン鋼鉄トラス梁（3Dカットインと完全同一の rail_gantry_truss.png を使用!）
			var pl := inv * top_l
			var pr := inv * top_r
			var beam_y := (pl.y + pr.y) * 0.5
			var beam_w := maxf(pr.x - pl.x, 16.0)
			var beam_h := 24.0
			if _truss_tex:
				draw_texture_rect(_truss_tex, Rect2(pl.x, beam_y - beam_h * 0.5, beam_w, beam_h), false, Color(0.92, 0.94, 0.98, 0.78))
			else:
				draw_rect(Rect2(pl.x, beam_y - 5.0, beam_w, 10.0), Color(0.18, 0.21, 0.27, 0.72))
			# 天面の鋼鉄キャップ梁（3Dカットインの cap_box と完全一致!）
			draw_rect(Rect2(pl.x - 4.0, beam_y - beam_h * 0.5 - 3.0, beam_w + 8.0, 4.0), Color(0.32, 0.36, 0.44, 0.80))
			draw_line(Vector2(pl.x - 4.0, beam_y - beam_h * 0.5 - 3.0), Vector2(pr.x + 4.0, beam_y - beam_h * 0.5 - 3.0), Color(0.68, 0.74, 0.84, 0.52), 1.0, false)

func _draw_h_column(inv : Transform2D, bx : float, gy : float, vp : Vector2, out_dir : float) -> Vector2:
	# コンクリート基礎台座（地面にしっかり接地）
	var base_w := 24.0
	var base_h := 22.0
	var b_tl := inv * Vector2(bx - base_w * 0.5, gy - base_h * 0.5)
	draw_rect(Rect2(b_tl, Vector2(base_w, base_h)), Color(0.28, 0.30, 0.35, 0.78))
	draw_rect(Rect2(b_tl, Vector2(base_w, base_h)), Color(0.12, 0.14, 0.18, 0.82), false, 1.0)

	# 鋼鉄H柱本体（カメラ中心から放射方向に立ち上がる疑似3D支柱）
	var cw := 14.0
	var ch := 16.0
	var base := Rect2(bx - cw * 0.5, gy - ch * 0.5, cw, ch)
	var tl := base.position + (base.position - vp) * pillar_height_ratio
	var tr := Vector2(base.end.x, base.position.y) + (Vector2(base.end.x, base.position.y) - vp) * pillar_height_ratio
	var br := base.end + (base.end - vp) * pillar_height_ratio
	var bl := Vector2(base.position.x, base.end.y) + (Vector2(base.position.x, base.end.y) - vp) * pillar_height_ratio

	if bx < vp.x:
		draw_colored_polygon(PackedVector2Array([
			inv * Vector2(base.end.x, base.position.y),
			inv * Vector2(base.end.x, base.end.y),
			inv * br, inv * tr
		]), Color(0.14, 0.17, 0.22, 0.78))
	else:
		draw_colored_polygon(PackedVector2Array([
			inv * base.position,
			inv * Vector2(base.position.x, base.end.y),
			inv * bl, inv * tl
		]), Color(0.14, 0.17, 0.22, 0.78))

	draw_colored_polygon(PackedVector2Array([inv * tl, inv * tr, inv * br, inv * bl]), Color(0.28, 0.32, 0.40, 0.86))
	draw_polyline(PackedVector2Array([inv * tl, inv * tr, inv * br, inv * bl, inv * tl]), Color(0.58, 0.65, 0.76, 0.72), 1.0, false)

	var top_center := (tl + br) * 0.5
	var lp := inv * top_center
	# 外側へ張り出す高圧送電線の腕金（クロスアーム）
	var arm_end := lp + Vector2(out_dir * 38.0, 0.0)
	draw_line(lp, arm_end, Color(0.24, 0.28, 0.36, 0.84), 4.0, false)
	draw_line(lp + Vector2(0.0, -1.5), arm_end + Vector2(0.0, -1.5), Color(0.62, 0.68, 0.78, 0.55), 1.0, false)
	# 碍子ピン2個
	for dist : float in [20.0, 33.0]:
		var ip := lp + Vector2(out_dir * dist, 0.0)
		draw_rect(Rect2(roundf(ip.x) - 2.0, roundf(ip.y) - 3.0, 4.0, 6.0), Color(0.76, 0.82, 0.90, 0.78))
	return top_center
