extends Node2D
class_name SeaOpenWater
## 島のない、海だけの水面(Sea Ice Stage のボス戦)。SeaIceGround の上に重ねて、ゆっくり現れる(島が消えて、海だけになる)。
## 絵は、SeaIceGround と同じ Sea Ice の絵の、上の水だけの部分。流れる速さと水のゆらぎは、SeaIceGround にそろえる。
## SeaIceGround が "sea_open" シグナルで作る。

var ground : SeaIceGround
var _sprites : Array[Sprite2D] = []
var _tile_h : float = 0.0
var _alpha : float = 0.0
var _target_alpha : float = 0.0
## 流れる速さの倍率(ボス戦では、レピドの航跡が「進む向き」を見せるので、海の流れは、ゆっくりにする)
@export var scroll_scale : float = 0.35
var _fade_time : float = 3.0

func setup(source : SeaIceGround) -> void:
	ground = source

func _ready() -> void:
	z_as_relative = false
	z_index = -9 # 海の地面(-10)より手前、地上の敵や氷塊(-5〜-2)より奥
	top_level = true
	global_position = Vector2.ZERO
	var region_h := 960 # 絵の上の、水だけの部分(下の「文字」の線より上)
	_tile_h = region_h * ground.pixel_scale
	var tint := _match_tint()
	for row in 2:
		for col in ground.tiles_x:
			var sprite := Sprite2D.new()
			sprite.texture = ground.texture
			sprite.centered = false
			sprite.region_enabled = true
			sprite.region_rect = Rect2(0, 6, ground.frame_width, region_h)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.scale = Vector2(ground.pixel_scale, ground.pixel_scale)
			sprite.modulate = Color(tint.r, tint.g, tint.b, 0.0)
			add_child(sprite)
			sprite.set_meta(&"row", row)
			sprite.set_meta(&"col", col)
			_sprites.append(sprite)

## 上の水の色を、島のあたりの水の色に合わせる倍率(つなぎ目が目立たないように)
func _match_tint() -> Color:
	var img := ground.texture.get_image()
	if img == null:
		return Color.WHITE
	if img.is_compressed():
		img.decompress()
	var top := img.get_pixel(6, 400)
	var low := img.get_pixel(6, ground.region_y + 30)
	return Color(minf(low.r / maxf(top.r, 0.01), 1.4), minf(low.g / maxf(top.g, 0.01), 1.4), minf(low.b / maxf(top.b, 0.01), 1.4))

func open(time : float) -> void:
	_target_alpha = 1.0
	_fade_time = maxf(time, 0.1)

func _process(delta : float) -> void:
	if not is_instance_valid(ground):
		return
	_alpha = move_toward(_alpha, _target_alpha, delta / _fade_time)
	var view := CameraView.visible_rect(self)
	var tile_w := ground.frame_width * ground.pixel_scale
	var shift := fposmod(ground.scrolled * scroll_scale, _tile_h)
	var x0 := ground.global_position.x - tile_w * 0.5 - (ground.tiles_x / 2) * tile_w
	for sprite in _sprites:
		var row : int = sprite.get_meta(&"row")
		var col : int = sprite.get_meta(&"col")
		sprite.global_position = Vector2(x0 + col * tile_w, view.position.y - _tile_h + shift + row * _tile_h)
		sprite.flip_h = col % 2 == 1
		sprite.modulate.a = _alpha
		sprite.region_rect.position.x = ground._frame * ground.frame_width
