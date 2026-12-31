extends CanvasLayer
class_name ImpactFrame
## 高コントラスト白黒インパクトフレーム＋色収差衝撃波（全ステージ・全ボス共通部品）。
## 実ゲームの機体・母艦・ボス・弾幕をそのまま白黒反転シルエットにして「出撃・斬撃・撃破」の決定打を刻む。
##
## 使い方:
##   ImpactFrame.play(get_tree(), world_pos, ImpactFrame.Style.PURGE)
##   ImpactFrame.play(get_tree(), boss.global_position, ImpactFrame.Style.BOSS_KILL)
##   ImpactFrame.play(get_tree(), player.global_position, ImpactFrame.Style.COUNTER_BREAK)

enum Style { PURGE, COUNTER_BREAK, BOSS_KILL, BREACH_CRIMSON }

const SHADER := preload("res://Shaders/impact_frame.gdshader")

var _rect : ColorRect
var _mat : ShaderMaterial
var _style : Style = Style.PURGE
var _center_uv : Vector2 = Vector2(0.5, 0.5)
var _time : float = 0.0

static func play(tree : SceneTree, world_pos : Vector2, style : Style = Style.PURGE) -> CanvasLayer:
	if tree == null or tree.current_scene == null:
		return null
	var script := load("res://Component/Effect/impact_frame.gd") as GDScript
	var fx = script.new()
	fx._style = style
	fx._center_uv = _world_to_uv(tree, world_pos)
	tree.current_scene.add_child(fx)
	return fx

static func _world_to_uv(tree : SceneTree, world_pos : Vector2) -> Vector2:
	var vp := tree.root.get_viewport()
	if vp == null:
		return Vector2(0.5, 0.5)
	var size := vp.get_visible_rect().size
	if size.x <= 1.0 or size.y <= 1.0:
		return Vector2(0.5, 0.5)
	var screen := vp.get_canvas_transform() * world_pos
	return Vector2(clampf(screen.x / size.x, 0.05, 0.95), clampf(screen.y / size.y, 0.05, 0.95))

func _ready() -> void:
	layer = 65 # ゲームUIより上、ポーズ(80)より下
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("center_uv", _center_uv)
	_rect.material = _mat
	add_child(_rect)
	_run.call_deferred()

func _process(delta : float) -> void:
	_time += delta
	if _mat:
		_mat.set_shader_parameter("u_time", _time)

func _run() -> void:
	var tree := get_tree()
	var cam := tree.root.get_viewport().get_camera_2d()
	var base_zoom := cam.zoom if cam else Vector2.ONE
	var f_scale : float = GameSettings.flash_scale()
	var max_eye_care : bool = (GameSettings.eye_care == GameSettings.EyeCare.MAX) or (f_scale <= 0.20)
	# 目に優しい設定時は白黒反転ストロボを省略し、穏やかな暗転衝撃波のみに留める!
	if max_eye_care:
		await _play_shockwave(0.45, 0.014 * maxf(f_scale, 0.25))
		if is_inside_tree():
			queue_free()
		return
	var str_mul : float = clampf(0.45 + f_scale * 0.55, 0.45, 1.0)

	match _style:
		Style.PURGE:
			# パージ瞬間：和紙白・漆黒(0.11s) → 漆黒・白影(0.11s)＋斜め朱閃光＋軽いヒットストップ
			HitStop.apply(tree, 0.08, 0.05)
			_mat.set_shader_parameter("mode", 1)
			_mat.set_shader_parameter("strength", 0.95 * str_mul)
			_mat.set_shader_parameter("slash_width", 0.011)
			_mat.set_shader_parameter("slash_angle", -0.14)
			_mat.set_shader_parameter("speedlines", 0.75)
			await tree.create_timer(0.11, true, false, true).timeout
			if not is_inside_tree():
				return
			_mat.set_shader_parameter("mode", 2)
			_mat.set_shader_parameter("slash_width", 0.006)
			await tree.create_timer(0.11, true, false, true).timeout
			if not is_inside_tree():
				return
			_mat.set_shader_parameter("mode", 0)
			_mat.set_shader_parameter("strength", 0.0)
			await _play_shockwave(0.42, 0.022 * str_mul)

		Style.COUNTER_BREAK:
			# カウンターブレイク／形態移行：極短0.14秒の斜め白黒斬撃＋カメラ一瞬ズームパンチ
			HitStop.apply(tree, 0.06, 0.05)
			if cam and is_instance_valid(cam):
				var zt := create_tween().set_ignore_time_scale(true)
				zt.tween_property(cam, "zoom", base_zoom * 1.09, 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
				zt.tween_property(cam, "zoom", base_zoom, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_mat.set_shader_parameter("mode", 1)
			_mat.set_shader_parameter("strength", 0.92 * str_mul)
			_mat.set_shader_parameter("slash_width", 0.015)
			_mat.set_shader_parameter("slash_angle", -0.48)
			_mat.set_shader_parameter("speedlines", 0.65)
			await tree.create_timer(0.07, true, false, true).timeout
			if not is_inside_tree():
				return
			_mat.set_shader_parameter("mode", 2)
			_mat.set_shader_parameter("slash_width", 0.008)
			await tree.create_timer(0.07, true, false, true).timeout
			if not is_inside_tree():
				return
			_mat.set_shader_parameter("mode", 0)
			_mat.set_shader_parameter("strength", 0.0)
			await _play_shockwave(0.50, 0.028 * str_mul)

		Style.BOSS_KILL:
			# ボス撃破：0.16s白黒反転＋朱亀裂 → 0.16s暗転白閃光 → 0.25倍スロー＆色収差大衝撃波!
			HitStop.apply(tree, 0.34, 0.04)
			if cam and is_instance_valid(cam):
				var zt := create_tween().set_ignore_time_scale(true)
				zt.tween_property(cam, "zoom", base_zoom * 1.12, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
				zt.tween_property(cam, "zoom", base_zoom, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_mat.set_shader_parameter("mode", 1)
			_mat.set_shader_parameter("strength", 0.98 * str_mul)
			_mat.set_shader_parameter("slash_width", 0.016)
			_mat.set_shader_parameter("slash_angle", -0.32)
			_mat.set_shader_parameter("speedlines", 0.95)
			await tree.create_timer(0.16, true, false, true).timeout
			if not is_inside_tree():
				return
			_mat.set_shader_parameter("mode", 2)
			_mat.set_shader_parameter("slash_width", 0.005)
			_mat.set_shader_parameter("speedlines", 1.0)
			await tree.create_timer(0.16, true, false, true).timeout
			if not is_inside_tree():
				return
			_mat.set_shader_parameter("mode", 0)
			_mat.set_shader_parameter("strength", 0.0)
			# インパクト明けに 0.28倍速のスローモーション＋色収差大衝撃波!
			HitStop.apply(tree, 0.75, 0.28)
			await _play_shockwave(0.90, 0.040 * str_mul)

		Style.BREACH_CRIMSON:
			# 4面最終隔壁ブチ破り：白黒＋紅蓮1色（0.14s和紙白＋紅蓮 → 0.14s漆黒白影＋紅蓮）→ 衝撃波!
			HitStop.apply(tree, 0.12, 0.06)
			if cam and is_instance_valid(cam):
				var zt := create_tween().set_ignore_time_scale(true)
				zt.tween_property(cam, "zoom", base_zoom * 1.11, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
				zt.tween_property(cam, "zoom", base_zoom, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_mat.set_shader_parameter("crimson_keep", 1.0)
			_mat.set_shader_parameter("mode", 1)
			_mat.set_shader_parameter("strength", 0.96 * str_mul)
			_mat.set_shader_parameter("slash_width", 0.014)
			_mat.set_shader_parameter("slash_angle", -0.22)
			_mat.set_shader_parameter("speedlines", 0.92)
			await tree.create_timer(0.14, true, false, true).timeout
			if not is_inside_tree():
				return
			_mat.set_shader_parameter("mode", 2)
			_mat.set_shader_parameter("slash_width", 0.008)
			_mat.set_shader_parameter("speedlines", 1.0)
			await tree.create_timer(0.14, true, false, true).timeout
			if not is_inside_tree():
				return
			_mat.set_shader_parameter("crimson_keep", 0.0)
			_mat.set_shader_parameter("mode", 0)
			_mat.set_shader_parameter("strength", 0.0)
			await _play_shockwave(0.62, 0.032 * str_mul)

	if is_inside_tree():
		queue_free()

func _play_shockwave(dur : float, peak : float) -> void:
	if _mat == null or not is_inside_tree():
		return
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_method(func(v : float) -> void:
		if _mat:
			_mat.set_shader_parameter("wave_radius", v),
		0.03, 1.25, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v : float) -> void:
		if _mat:
			_mat.set_shader_parameter("wave_strength", v),
		peak, 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
