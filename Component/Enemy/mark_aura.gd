extends RefCounted
class_name MarkAura
## 敵の印に使う、ドット絵のオーラ。敵のドット絵に合わせて、ドットを粗く並べた絵(8コマ)を作って、パラパラ漫画のように流す
## (滑らかな丸や多角形ではなく、ドットの濃淡と市松の網点で、炎の舌とにじみを表す)。作った絵は色ごとに覚えておく
## 使い方: var frames := MarkAura.frames("bomb", color, power, false); MarkAura.draw(self, frames, age)

const SIZE := 64
const FRAMES := 8
## パラパラ漫画の速さ(コマ/秒)
const FPS := 9.0
static var _cache : Dictionary = {}

## 4x4 の網点(市松のような、ドット絵の階調の付け方)
const BAYER : Array[float] = [0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0]

## key と色と強さ(power: 0〜1。炎の長さ・濃さ。4段階に丸める)と向き(up: 上へ燃える炎)で作った、FRAMES 枚のテクスチャ
static func frames(key : String, color : Color, power : float = 0.5, up : bool = false) -> Array[ImageTexture]:
	var level := clampi(roundi(power * 3.0), 0, 3)
	var id := "%s_%s_%d_%s" % [key, color.to_html(false), level, str(up)]
	if _cache.has(id):
		return _cache[id]
	var out : Array[ImageTexture] = []
	for f in FRAMES:
		out.append(ImageTexture.create_from_image(_make(f, color, level / 3.0, up)))
	_cache[id] = out
	return out

## frames の絵を、canvas の真ん中に重ねて描く(canvas の texture_filter は NEAREST にしておく)
static func draw(canvas : CanvasItem, textures : Array[ImageTexture], age : float, alpha : float = 1.0) -> void:
	if textures.is_empty():
		return
	var tex := textures[int(age * FPS) % textures.size()]
	canvas.draw_texture(tex, -Vector2(SIZE, SIZE) * 0.5, Color(1.0, 1.0, 1.0, alpha))

static func _make(frame : int, color : Color, power : float, up : bool) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2(SIZE, SIZE) * 0.5
	var phase := TAU * frame / FRAMES
	var core := Color(color.lerp(Color.WHITE, 0.55), 0.95)
	var mid := Color(color, 0.8)
	var dark := Color(color.darkened(0.45), 0.55)
	var body := SIZE * 0.17
	var reach := SIZE * (0.2 + 0.14 * power) # 炎の舌の、いちばん長いところ
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x + 0.5, y + 0.5) - center
			var dist := d.length()
			var a := atan2(d.y, d.x)
			# 舌の形: 角度ごとに長さが違い、コマごとに揺れる(波が回って見える)
			var wob := 0.5 + 0.5 * sin(a * 5.0 + phase) * 0.6 + 0.5 * sin(a * 9.0 - phase * 2.0) * 0.4
			wob = clampf(wob, 0.0, 1.0)
			var edge := body + reach * (0.35 + 0.65 * wob)
			if up:
				var upward := clampf(-d.y / maxf(dist, 0.001), 0.0, 1.0) # 上向きほど長い
				edge = body * 0.9 + reach * (0.15 + 0.95 * wob) * (0.25 + 0.75 * upward)
			var v := 1.0 - (dist - body * 0.55) / maxf(edge - body * 0.55, 0.001)
			if v <= 0.0:
				continue
			# 網点を足して、段階を付ける(ドット絵の階調)
			var dither := (BAYER[(y % 4) * 4 + (x % 4)] / 16.0 - 0.5) * 0.3
			v += dither
			if v > 0.82:
				img.set_pixel(x, y, core)
			elif v > 0.52:
				img.set_pixel(x, y, mid)
			elif v > 0.2:
				img.set_pixel(x, y, dark)
	return img
