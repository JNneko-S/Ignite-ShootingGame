extends RefCounted
class_name MirrorFx
## イグナイトの鏡の演出。
##   reflect(): 敵弾を鏡で返したとき。金色の火花とリングが、返した向きへ散り、続けて返すほど音が高くなる(コンボ音)
##   pierce():  自機のショットが跡を通って、貫通する火の弾に変わったとき。短い炎の閃光と、軽い音

## 続けて返したとみなす間隔(ミリ秒)。これより空くとコンボが切れる
const COMBO_GAP_MSEC : int = 700
## コンボ音の高さ: 1回ごとに上がる量と、上限(倍率)
const PITCH_STEP : float = 0.07
const PITCH_MAX : float = 2.0
## 同じ種類の音の鳴らす最短間隔(ミリ秒)
const REFLECT_SOUND_GAP_MSEC : int = 65
const SCORCH_SOUND_GAP_MSEC : int = 120
const PIERCE_SOUND_GAP_MSEC : int = 90
## 反射チェインで「焼赫弾」が発生するコンボ数(初回と、以後の間隔)
const SCORCH_FIRST_COMBO : int = 10
const SCORCH_EVERY : int = 6
## 同時に出せる火花の数
const MAX_ACTIVE : int = 36

## 光の予算: 弾のハロ(光の出どころ)がこの数までは、フルの明るさ。超えたら1つあたりを薄くして、画面全体の明るさを一定に保つ
## (加算合成は重なるほど白くなる。弾が多い場面でイグナイトを使うと眩しくなるのを防ぐ)
const LIGHT_BUDGET : float = 14.0
## 弾のハロの色。白ではなく橙寄りにする(白は重なるとすぐ白飛びする。橙なら重なっても炎の色のまま)
const HALO_TINT := Color(1.0, 0.78, 0.45)
## 薄くするときの下限(これ以下にはしない。返した弾が見えなくならないように)
const LIGHT_MIN : float = 0.15
## 火花の「大きな閃光」を、フルで出す同時数のめやす。超えたら閃光を弱くする
const SPARK_FULL : float = 8.0
static var _lit : int = 0
static var _scale_frame : int = -1
static var _scale_value : float = 1.0

## 光の出どころが多いときの倍率(0.15〜1)。設定には関係しない
static func crowd_scale() -> float:
	return clampf(LIGHT_BUDGET / float(maxi(_lit, 1)), LIGHT_MIN, 1.0)

## 光の強さの倍率 = 設定のフラッシュ(0〜100%) × 光の予算。弾のハロや火の粉に掛ける(1フレームに1回だけ計算する)
static func light_scale() -> float:
	var frame := Engine.get_process_frames()
	if frame != _scale_frame:
		_scale_frame = frame
		_scale_value = GameSettings.flash_scale() * crowd_scale()
	return _scale_value

## 画面の四辺の光など、画面全体の光の倍率。設定のフラッシュ × (光の出どころが多いほど弱める。下限は 0.55)
static func screen_light_scale() -> float:
	return GameSettings.flash_scale() * lerpf(1.0, 0.55, clampf((float(_lit) - LIGHT_BUDGET) / 120.0, 0.0, 1.0))

static var combo : int = 0
static var _last_reflect_msec : int = -100000
static var _last_reflect_sound_msec : int = -100000
static var _last_scorch_sound_msec : int = -100000
static var _last_pierce_sound_msec : int = -100000
static var _active : int = 0
static var _reflect_sound : AudioStreamPlayer
static var _scorch_sound : AudioStreamPlayer
static var _pierce_sound : AudioStreamPlayer

## 鏡で弾を返した。at は弾の位置、direction は返した向き、tangent は鏡の面の向き。
## 続けて返すほど半音ずつピッチが上がり、一定連鎖ごとに「焼赫弾」になる(戻り値: 焼赫弾なら true)
static func reflect(tree : SceneTree, at : Vector2, direction : Vector2, tangent : Vector2 = Vector2.ZERO) -> bool:
	var now := GameClock.msec()
	combo = combo + 1 if now - _last_reflect_msec <= COMBO_GAP_MSEC else 1
	_last_reflect_msec = now
	var scorch := combo >= SCORCH_FIRST_COMBO and (combo == SCORCH_FIRST_COMBO or (combo - SCORCH_FIRST_COMBO) % SCORCH_EVERY == 0)
	_spawn_reflect(tree, at, direction, tangent)
	if scorch:
		if now - _last_scorch_sound_msec >= SCORCH_SOUND_GAP_MSEC:
			_last_scorch_sound_msec = now
			if _scorch_sound == null:
				_scorch_sound = _make_sound("res://Assets/Sounds/Ignite/AS_1375401_ボッと炎が点く.mp3", -6.0)
			SoundManager.play_on_channel(&"mirror_scorch", _scorch_sound, clampf(1.15 + float(mini(combo, 30)) * 0.012, 1.15, 1.55))
	elif now - _last_reflect_sound_msec >= REFLECT_SOUND_GAP_MSEC:
		_last_reflect_sound_msec = now
		if _reflect_sound == null:
			_reflect_sound = _make_sound("res://Assets/Sounds/Score/AS_897229_ポチン（報酬獲得・クーポン・エントリー）.mp3", -14.0)
		var semitone := mini(combo - 1, 18)
		var pitch := clampf(0.92 * pow(2.0, float(semitone) / 12.0), 0.92, 2.35)
		SoundManager.play_on_channel(&"mirror_reflect", _reflect_sound, pitch)
	return scorch

static var _last_clash_msec : int = -1000

## 黒い弾と火が押し合っている火花(弾が多くても出しすぎないように、間引く)
static func clash(tree : SceneTree, at : Vector2) -> void:
	var now := GameClock.msec()
	if now - _last_clash_msec < 40:
		return
	_last_clash_msec = now
	_spawn(tree, at, Vector2.from_angle(randf() * TAU), 0.5)

## 自機のショットが、貫通する火の弾に変わった(炎の門をくぐった瞬間の専用フラッシュ + 軽い音)
static func pierce(tree : SceneTree, at : Vector2, direction : Vector2 = Vector2.UP) -> void:
	_spawn_pierce(tree, at, direction)
	var now := GameClock.msec()
	if now - _last_pierce_sound_msec < PIERCE_SOUND_GAP_MSEC:
		return
	_last_pierce_sound_msec = now
	if _pierce_sound == null:
		_pierce_sound = _make_sound("res://Assets/Sounds/Ignite/AS_1375401_ボッと炎が点く.mp3", -10.0)
	SoundManager.play_on_channel(&"mirror_pierce", _pierce_sound, randf_range(1.5, 1.8))

## 火の弾が敵に当たった箇所: 融けたようなエフェクト(溶けた塊が広がって縮み、しずくが垂れる)
const MAX_MELT : int = 24
static var _melt_active : int = 0
static func melt(tree : SceneTree, at : Vector2) -> void:
	if tree == null or tree.current_scene == null or _melt_active >= MAX_MELT:
		return
	var m := Melt.new()
	tree.current_scene.add_child.call_deferred(m)
	m.position = at

class Melt extends Node2D:
	const LIFE : float = 0.75
	static var _material : CanvasItemMaterial
	var _age : float = 0.0
	var _drops : Array = [] # [x, 垂れ始めの遅れ, 速さ, 大きさ]

	func _ready() -> void:
		MirrorFx._melt_active += 1
		modulate.a = GameSettings.flash_scale() # 設定のフラッシュに従う
		z_as_relative = false
		z_index = 36 # 炎(34〜35)より手前、敵弾(37)より奥
		if _material == null:
			_material = CanvasItemMaterial.new()
			_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = _material
		for i in 4:
			_drops.append([randf_range(-9.0, 9.0), randf_range(0.04, 0.22), randf_range(40.0, 85.0), randf_range(1.6, 3.2)])

	func _exit_tree() -> void:
		MirrorFx._melt_active -= 1

	func _process(delta : float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_age / LIFE, 0.0, 1.0)
		# 熱: 白熱 → 橙 → 暗い赤へ冷えていく
		var heat := Color(1.0, 0.95, 0.75).lerp(Color(1.0, 0.45, 0.08), clampf(t * 2.0, 0.0, 1.0)).lerp(Color(0.55, 0.1, 0.03), clampf(t * 2.0 - 1.0, 0.0, 1.0))
		var fade := 1.0 - t * t
		# 溶けた塊: ぐっと広がって、そのまま平たく縮む
		var spread := sin(minf(t * 1.6, 1.0) * PI * 0.5)
		var r := lerpf(5.0, 13.0, spread) * (1.0 - t * 0.55)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.8))
		draw_texture_rect(MirrorFx.glow_texture(), Rect2(-Vector2.ONE * r * 2.4, Vector2.ONE * r * 4.8), false, Color(heat, 0.55 * fade))
		draw_circle(Vector2.ZERO, r, Color(heat, 0.9 * fade))
		draw_circle(Vector2.ZERO, r * 0.45, Color(1.0, 1.0, 0.85, 0.9 * (1.0 - t)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# しずく: 下へ垂れて、細く伸びながら消える
		for d in _drops:
			var dt : float = maxf(_age - d[1], 0.0)
			if dt <= 0.0:
				continue
			var y : float = d[2] * dt + 140.0 * dt * dt * 0.5
			var drop_fade := clampf(1.0 - dt / (LIFE - d[1]), 0.0, 1.0)
			var top := Vector2(d[0], y * 0.45)
			var bottom := Vector2(d[0], y)
			draw_line(top, bottom, Color(heat, 0.7 * drop_fade), d[3] * 0.8)
			draw_circle(bottom, d[3] * drop_fade + 0.6, Color(heat, drop_fade))

static func _make_sound(path : String, volume_db : float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path) as AudioStream
	player.volume_db = volume_db
	return player

static var _pierce_fx_active : int = 0
const MAX_PIERCE_FX : int = 14
static var _last_pierce_fx_msec : int = -1000
static var _last_pierce_fx_pos : Vector2 = Vector2.ZERO
static var _ember_nodes_active : int = 0
const MAX_EMBER_NODES : int = 24

static func _spawn_reflect(tree : SceneTree, at : Vector2, direction : Vector2, tangent : Vector2) -> void:
	if tree == null or tree.current_scene == null or _active >= MAX_ACTIVE:
		return
	var intensity := GameSettings.flash_scale() * clampf(SPARK_FULL / float(_active + 1), 0.35, 1.0)
	if intensity < 0.02:
		return
	var fx := ReflectFx.new()
	fx.direction = direction.normalized() if direction.length_squared() > 0.0001 else Vector2.UP
	fx.tangent = tangent.normalized() if tangent.length_squared() > 0.0001 else fx.direction.orthogonal()
	fx.intensity = intensity
	tree.current_scene.add_child.call_deferred(fx)
	fx.position = at

static func _spawn_pierce(tree : SceneTree, at : Vector2, direction : Vector2) -> void:
	if tree == null or tree.current_scene == null or _pierce_fx_active >= MAX_PIERCE_FX:
		return
	# 平行5発ビームなどが同フレームに同じ場所を通ったときの白飛びを防ぐため、ごく近距離の同時着火は1つにまとめる
	var now := GameClock.msec()
	if now - _last_pierce_fx_msec < 35 and at.distance_to(_last_pierce_fx_pos) < 36.0:
		return
	_last_pierce_fx_msec = now
	_last_pierce_fx_pos = at
	var intensity := GameSettings.flash_scale() * clampf(SPARK_FULL / float(_pierce_fx_active + 1), 0.32, 0.9)
	if intensity < 0.02:
		return
	var fx := PierceGateFx.new()
	fx.direction = direction.normalized() if direction.length_squared() > 0.0001 else Vector2.UP
	fx.intensity = intensity
	tree.current_scene.add_child.call_deferred(fx)
	fx.position = at

static func _spawn(tree : SceneTree, at : Vector2, direction : Vector2, scale : float) -> void:
	if tree == null or tree.current_scene == null or _active >= MAX_ACTIVE:
		return
	# 同時に出ている火花が多いほど、1つの閃光を弱くする(設定のフラッシュも掛ける)
	var intensity := GameSettings.flash_scale() * clampf(SPARK_FULL / float(_active + 1), 0.3, 1.0)
	if intensity < 0.02:
		return
	var spark := Spark.new()
	spark.direction = direction.normalized() if direction.length_squared() > 0.0001 else Vector2.UP
	spark.size = scale
	spark.intensity = intensity
	tree.current_scene.add_child.call_deferred(spark)
	spark.position = at

## 鏡で弾を返した瞬間の専用エフェクト: 鏡面スリット閃光 + 反射方向V字波紋 + 菱形鏡片
class ReflectFx extends Node2D:
	const LIFE : float = 0.28
	const WHITE := Color(1.0, 0.99, 0.92)
	const SILVER := Color(0.86, 0.96, 1.0)
	const GOLD := Color(1.0, 0.72, 0.22)
	static var _material : CanvasItemMaterial
	var direction : Vector2 = Vector2.UP
	var tangent : Vector2 = Vector2.RIGHT
	var intensity : float = 1.0
	var _age : float = 0.0
	var _shards : Array = [] # [dir, speed, len, width]

	func _ready() -> void:
		MirrorFx._active += 1
		z_as_relative = false
		z_index = 40 # 敵弾(37〜39)・炎(34〜35)より手前
		if _material == null:
			_material = CanvasItemMaterial.new()
			_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = _material
		for i in maxi(3, roundi(6.0 * sqrt(intensity))):
			var d := direction.rotated(randf_range(-0.62, 0.62))
			_shards.append([d, randf_range(135.0, 260.0), randf_range(9.0, 17.0), randf_range(2.2, 3.8)])

	func _exit_tree() -> void:
		MirrorFx._active -= 1

	func _process(delta : float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_age / LIFE, 0.0, 1.0)
		var out := 1.0 - (1.0 - t) * (1.0 - t)
		var fade := (1.0 - t) * sqrt(intensity)
		# 1. 局所の白銀〜黄金フラッシュ
		var flash := MirrorFx.glow_texture()
		var flash_size := lerpf(78.0, 28.0, t) * lerpf(0.6, 1.0, intensity)
		draw_texture_rect(flash, Rect2(-Vector2.ONE * flash_size * 0.5, Vector2.ONE * flash_size), false, Color(1.0, 0.97, 0.85, (1.0 - t * t) * intensity * 0.85))
		# 2. 鏡面スリット(鏡の面 tangent に沿ってキランッと伸びる鋭い菱形閃光)
		var slit_t := clampf(t / 0.72, 0.0, 1.0)
		if slit_t < 1.0:
			var sf := (1.0 - slit_t) * sqrt(intensity)
			var slit_len := lerpf(18.0, 44.0, 1.0 - (1.0 - slit_t) * (1.0 - slit_t))
			var slit_w := lerpf(4.8, 0.8, slit_t)
			var p_a := tangent * slit_len
			var p_b := direction * slit_w
			draw_colored_polygon(PackedVector2Array([p_a, p_b, -p_a, -p_b]), Color(SILVER, 0.85 * sf))
			draw_colored_polygon(PackedVector2Array([p_a * 0.72, p_b * 0.55, -p_a * 0.72, -p_b * 0.55]), Color(WHITE, sf))
		# 3. 反射方向への二重V字シェブロン波紋(返った向きが一目で分かる記号)
		var side := direction.orthogonal()
		for k in 2:
			var dt := clampf((t - k * 0.14) / (1.0 - k * 0.14), 0.0, 1.0)
			if dt <= 0.0 or dt >= 1.0:
				continue
			var eo := 1.0 - (1.0 - dt) * (1.0 - dt)
			var cf := (1.0 - dt) * sqrt(intensity) * (1.0 if k == 0 else 0.72)
			var tip := direction * lerpf(8.0, 44.0 - k * 8.0, eo)
			var span := lerpf(11.0, 26.0 - k * 4.0, eo)
			var back := direction * lerpf(8.0, 14.0, eo)
			var pts := PackedVector2Array([tip - back - side * span, tip, tip - back + side * span])
			draw_polyline(pts, Color(GOLD, 0.8 * cf), 3.6 * (1.0 - dt) + 1.2)
			draw_polyline(pts, Color(WHITE, cf), 1.6 * (1.0 - dt) + 0.6)
		# 4. 鏡片(菱形スパークが反射方向へ弾け飛ぶ)
		for s in _shards:
			var d : Vector2 = s[0]
			var sd := d.orthogonal()
			var c := d * float(s[1]) * t * 0.44
			var hl := float(s[2]) * 0.5 * (1.0 - t * 0.4)
			var hw := float(s[3]) * 0.5 * (1.0 - t * 0.6)
			draw_colored_polygon(PackedVector2Array([c + d * hl, c + sd * hw, c - d * hl, c - sd * hw]), Color(GOLD, 0.7 * fade))
			draw_colored_polygon(PackedVector2Array([c + d * hl * 0.65, c + sd * hw * 0.55, c - d * hl * 0.65, c - sd * hw * 0.55]), Color(WHITE, fade))

## 自機ショットが炎の跡(門)を通過して貫通火炎弾に化けた瞬間の専用エフェクト:
## 通過点の横長ゲートリング + 進行方向への縦長着火スピア閃光 + 二重炎シェブロン
class PierceGateFx extends Node2D:
	const LIFE : float = 0.24
	const CORE := Color(1.0, 0.98, 0.85)
	const FIRE := Color(1.0, 0.48, 0.1)
	const CRIMSON := Color(1.0, 0.16, 0.05)
	static var _material : CanvasItemMaterial
	var direction : Vector2 = Vector2.UP
	var intensity : float = 1.0
	var _age : float = 0.0

	func _ready() -> void:
		MirrorFx._pierce_fx_active += 1
		z_as_relative = false
		z_index = 40 # 炎(34〜35)より手前
		if _material == null:
			_material = CanvasItemMaterial.new()
			_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = _material

	func _exit_tree() -> void:
		MirrorFx._pierce_fx_active -= 1

	func _process(delta : float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_age / LIFE, 0.0, 1.0)
		var out := 1.0 - (1.0 - t) * (1.0 - t)
		var fade := (1.0 - t) * sqrt(intensity)
		var rot := direction.angle() + PI * 0.5
		# 1. 通過点の横長「炎の門(ゲート)」楕円リング(弾の進路に垂直に開く)
		draw_set_transform(Vector2.ZERO, rot, Vector2(1.0, 0.38))
		var rx := lerpf(6.0, 24.0, out)
		draw_arc(Vector2.ZERO, rx, 0.0, TAU, 24, Color(CRIMSON, 0.8 * fade), 3.6 * (1.0 - t) + 1.0)
		draw_arc(Vector2.ZERO, rx * 0.82, 0.0, TAU, 24, Color(CORE, 0.95 * fade), 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 2. 進行方向へ突き抜ける鋭い着火スピア閃光
		var side := direction.orthogonal()
		var spear_fwd := direction * lerpf(14.0, 38.0, out)
		var spear_back := -direction * lerpf(8.0, 14.0, out)
		var spear_w := side * lerpf(5.0, 1.2, t)
		draw_colored_polygon(PackedVector2Array([spear_fwd, spear_w, spear_back, -spear_w]), Color(FIRE, 0.85 * fade))
		draw_colored_polygon(PackedVector2Array([spear_fwd * 0.85, spear_w * 0.45, spear_back * 0.6, -spear_w * 0.45]), Color(CORE, fade))
		# 3. 進行方向のアローシェブロン(「貫通弾に進化した」上向き記号)
		var tip := direction * lerpf(10.0, 34.0, out)
		var wing := side * lerpf(7.0, 14.0, out)
		var pts := PackedVector2Array([tip - direction * 9.0 - wing, tip, tip - direction * 9.0 + wing])
		draw_polyline(pts, Color(FIRE, 0.85 * fade), 2.8)
		draw_polyline(pts, Color(CORE, fade), 1.2)

## 描画だけの、短い火花(黒い弾の鍔迫り合いなど用)
class Spark extends Node2D:
	const LIFE : float = 0.3
	const CORE := Color(1.0, 0.97, 0.8)
	const GLOW := Color(1.0, 0.62, 0.18)
	static var _material : CanvasItemMaterial
	var direction : Vector2 = Vector2.UP
	var size : float = 1.0
	## 閃光の強さ(0〜1)。設定のフラッシュ × 同時数による減らし
	var intensity : float = 1.0
	var _age : float = 0.0
	var _sparks : Array = []

	func _ready() -> void:
		MirrorFx._active += 1
		z_as_relative = false
		z_index = 40 # 敵弾(37〜39)・炎(34〜35)より手前
		if _material == null:
			_material = CanvasItemMaterial.new()
			_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = _material
		for i in maxi(3, roundi(8.0 * sqrt(intensity))): # 強さが弱いときは、火花の線も減らす
			_sparks.append([direction.rotated(randf_range(-0.7, 0.7)), randf_range(110.0, 240.0), randf_range(7.0, 15.0)])

	func _exit_tree() -> void:
		MirrorFx._active -= 1

	func _process(delta : float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_age / LIFE, 0.0, 1.0)
		var fade := 1.0 - t
		var out := 1.0 - (1.0 - t) * (1.0 - t)
		# 局所のフラッシュ: その場だけが、ぱっと光ってすぐ消える(画面全体は光らせない)
		var flash := MirrorFx.glow_texture()
		var flash_size := lerpf(96.0, 40.0, t) * size * lerpf(0.6, 1.0, intensity)
		draw_texture_rect(flash, Rect2(-Vector2.ONE * flash_size * 0.5, Vector2.ONE * flash_size), false, Color(1.0, 1.0, 1.0, (1.0 - t * t) * intensity))
		var soft := sqrt(intensity) # リングと線は、閃光ほどは弱くしない(返した向きが分かるように)
		fade *= soft
		# リング: 広がりながら消える
		draw_arc(Vector2.ZERO, lerpf(5.0, 36.0, out) * size, 0.0, TAU, 28, Color(GLOW, 0.85 * fade), 3.0 * fade + 1.0)
		# 中心の閃光
		draw_circle(Vector2.ZERO, lerpf(10.0, 3.0, t) * size, Color(CORE, fade))
		# 火花: 返した向きへ散る
		for s in _sparks:
			var from : Vector2 = s[0] * s[1] * t * 0.45 * size
			var to : Vector2 = s[0] * (s[1] * t * 0.45 + s[2] * fade) * size
			draw_line(from, to, Color(CORE, fade), 2.0)
			draw_line(from, to, Color(GLOW, 0.6 * fade), 4.0)

## 飛んでいる弾から出続ける、火の粉のパーティクル。弾の子にして使う(同時数が多いときは軽量化のため null を返す)
static func make_embers(big : bool = false) -> CPUParticles2D:
	if _ember_nodes_active >= MAX_EMBER_NODES:
		return null
	var p := TrackedEmbers.new()
	p.z_as_relative = false
	p.z_index = 36
	var k := light_scale() # 光の出どころが多いほど、火の粉を減らす
	p.amount = maxi(3, roundi((16 if big else 10) * k))
	p.emitting = k > 0.03
	p.lifetime = 0.36
	p.local_coords = false # 弾が進んでも、火の粉は通った所に残る
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	p.direction = Vector2.ZERO
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 42.0
	p.texture = glow_texture() # 丸い火の粉
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.1
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.65, 1.0))
	fade.set_color(1, Color(1.0, 0.35, 0.05, 0.0))
	p.color_ramp = fade
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	return p

class TrackedEmbers extends CPUParticles2D:
	func _enter_tree() -> void:
		MirrorFx._ember_nodes_active += 1
	func _exit_tree() -> void:
		MirrorFx._ember_nodes_active -= 1

static var _glow_texture : GradientTexture2D

## やわらかい丸い光(局所のフラッシュ)の絵。全画面ではなく、その場所だけが光る
static func glow_texture() -> GradientTexture2D:
	if _glow_texture == null:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.95, 0.75, 1.0))
		ramp.set_color(1, Color(1.0, 0.5, 0.1, 0.0))
		_glow_texture = GradientTexture2D.new()
		_glow_texture.gradient = ramp
		_glow_texture.fill = GradientTexture2D.FILL_RADIAL
		_glow_texture.fill_from = Vector2(0.5, 0.5)
		_glow_texture.fill_to = Vector2(1.0, 0.5)
		_glow_texture.width = 64
		_glow_texture.height = 64
	return _glow_texture

## 弾に付ける、まわりの光(ハロ)。size はピクセル。弾の子にする
## counted が true なら「光の出どころ」として数え、多いほど薄くなる。短い演出の光(加熱の白熱など)は false にして、設定のフラッシュだけに従わせる
static func make_halo(size : float, strength : float = 0.8, counted : bool = true) -> Sprite2D:
	var halo : Sprite2D = Halo.new() if counted else Sprite2D.new()
	if counted:
		(halo as Halo).base_alpha = strength
	halo.texture = glow_texture()
	halo.scale = Vector2.ONE * size / 64.0
	halo.modulate = Color(HALO_TINT, strength * (light_scale() if counted else GameSettings.flash_scale())) if counted else Color(1.0, 1.0, 1.0, strength * GameSettings.flash_scale())
	halo.z_index = 4
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = mat
	return halo

## 弾に付ける光のハロ。木に入っている間は「光の出どころ」として数えられ、数が多いほど自分で薄くなる
class Halo extends Sprite2D:
	var base_alpha : float = 0.8
	var _shown : float = -1.0

	func _enter_tree() -> void:
		MirrorFx._lit += 1

	func _exit_tree() -> void:
		MirrorFx._lit -= 1

	func _process(_delta : float) -> void:
		var k := MirrorFx.light_scale()
		if absf(k - _shown) > 0.01:
			_shown = k
			modulate.a = base_alpha * k

## 自機のショットが、イグナイトの範囲で加熱されて、火の弾になるとき。弾の子にして使う
## 白熱した光(大きなハロ)が橙へ冷え、火の粉がぱっと散りながら、発光して飛んでいく
const HEAT_TIME : float = 0.4
static func heat_up(bullet : Node2D) -> void:
	var tree := bullet.get_tree()
	# 白熱: 大きな光が、縮みながら消える
	var k := light_scale()
	var glow := make_halo(78.0, 1.0, false)
	glow.modulate = Color(1.0, 0.97, 0.8, k)
	bullet.add_child(glow)
	var tw := glow.create_tween().set_parallel(true)
	tw.tween_property(glow, "scale", Vector2.ONE * 34.0 / 64.0, HEAT_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(glow, "modulate", Color(1.0, 0.6, 0.2, 0.0), HEAT_TIME)
	tw.chain().tween_callback(glow.queue_free)
	# 加熱の火の粉: 同時数に余裕があるときだけ四方へ散らす(BASTION の散弾連射で重くならないように)
	var sparks := make_embers(true)
	if sparks != null:
		sparks.amount = maxi(4, roundi(22.0 * k))
		sparks.lifetime = 0.45
		sparks.initial_velocity_min = 60.0
		sparks.initial_velocity_max = 150.0
		sparks.scale_amount_min = 0.06
		sparks.scale_amount_max = 0.14
		bullet.add_child(sparks)
		# 火の粉自身の Tween にする: 弾が先に消えたら、Tween も一緒に止まる
		var life := sparks.create_tween()
		life.tween_interval(HEAT_TIME)
		life.tween_callback(sparks.set_emitting.bind(false))
		life.tween_interval(sparks.lifetime + 0.1)
		life.tween_callback(sparks.queue_free)
	# 弾そのものも、白熱から火の色へ冷える
	var heat := Color(1.7, 0.95, 0.45).lerp(Color(2.6, 2.0, 1.2), k) # 多いときは、白熱の度合いも弱める
	bullet.modulate = heat
	var cool := bullet.create_tween()
	cool.tween_property(bullet, "modulate", Color(1.7, 0.95, 0.45), HEAT_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
