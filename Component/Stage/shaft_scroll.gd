extends Node2D
## 二周目のラスト(ネクサニア・ディザスター戦)の背景: ステージ4の鉄の通路の1区画を、下へ流し続ける。
## 3枚の層を重ねた絵から、上下がつながる区画(TILE_TOP から TILE_HEIGHT)を切り出して、くり返して並べる。

const LAYERS : Array[Texture2D] = [
	preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Nucleo Stage/BG/Stage_BG_Layer0.png"),
	preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Nucleo Stage/BG/Stage_BG_Layer1.png"),
	preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Nucleo Stage/BG/Stage_BG_Layer2_strip6.png"),
]
## 絵の中の、くり返す区画(px)。上下の端がぴったりつながる
const TILE_TOP : int = 661
const TILE_HEIGHT : int = 282
const TILE_WIDTH : int = 240

## 横の中心(ステージ4の背景の層と同じ)と、拡大率
var center_x : float = 242.0
var pixel_scale : float = 2.6
## 流れる速さ(px/秒)。0 から target_speed まで、accel_time かけて上がる
var target_speed : float = 360.0
var accel_time : float = 0.4
## 画面の上から、この長さ(px)だけは描かない(下のステージの背景が見える)。通路の終わりを下へ送り出すときに使う
var reveal : float = 0.0
## この相手が動くと、背景も少しだけ逆へ動く(ディザスター)。Sway Scale は、相手の画面中央からのずれの何倍動くか
var follow : Node2D
var sway_scale : float = 0.14

var _sway : Vector2 = Vector2.ZERO

var _tile : ImageTexture
var _offset : float = 0.0
var _age : float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var image := Image.create(TILE_WIDTH, TILE_HEIGHT, false, Image.FORMAT_RGBA8)
	for layer in LAYERS:
		var source := layer.get_image()
		if source.is_compressed():
			source.decompress()
		source.convert(Image.FORMAT_RGBA8)
		image.blend_rect(source, Rect2i(0, TILE_TOP, TILE_WIDTH, TILE_HEIGHT), Vector2i.ZERO) # strip は1コマ目
	_tile = ImageTexture.create_from_image(image)

func _process(delta : float) -> void:
	_age += delta
	var k := clampf(_age / maxf(accel_time, 0.01), 0.0, 1.0)
	_offset += target_speed * k * k * delta
	if is_instance_valid(follow):
		var goal := (CameraView.visible_rect(self).get_center() - follow.global_position) * sway_scale
		_sway = _sway.lerp(goal, 1.0 - exp(-6.0 * delta))
	queue_redraw()

func _draw() -> void:
	if _tile == null:
		return
	var screen := CameraView.visible_rect(self)
	var view := screen.grow(32.0)
	var edge := screen.position.y + reveal if reveal > 0.0 else -INF
	var size := Vector2(TILE_WIDTH, TILE_HEIGHT) * pixel_scale
	var left := center_x - size.x * 0.5 + _sway.x
	var y := view.position.y - size.y + fposmod(_offset + _sway.y, size.y)
	while y < view.end.y:
		var x := left - ceilf(maxf(left - view.position.x, 0.0) / size.x) * size.x
		while x < view.end.x:
			if y >= edge:
				draw_texture_rect(_tile, Rect2(x, y, size.x, size.y), false)
			elif y + size.y > edge:
				var cut := edge - y
				draw_texture_rect_region(_tile, Rect2(x, edge, size.x, size.y - cut),
						Rect2(0.0, cut / pixel_scale, TILE_WIDTH, TILE_HEIGHT - cut / pixel_scale))
			x += size.x
		y += size.y
