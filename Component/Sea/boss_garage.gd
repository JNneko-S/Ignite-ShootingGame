extends Node2D
class_name BossGarage
## 氷の基地の入り江(Sea Ice Stage のボス戦のはじまり)。氷の基地の絵(Boss_Garage)で、上が海に開いた、船の形の入り江がある。
## SeaIceGround の GroundLayer の子になって、地面と一緒に流れてくる。レピドは、この入り江に収まって出てくる。
## ノードの位置は、絵の上の端の真ん中。入り江の真ん中が、ノードの x にくる。

const TEX : Texture2D = preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Sea Ice Stage/BG/Boss_Garage_strip3.png")
const FRAME_W : int = 240
const FRAME_H : int = 511
const PIXEL_SCALE : float = 2.0
## 入り江の中の、船(レピド)の真ん中の位置(ノードから、下へ。px)
const DOCK_OFFSET := Vector2(0.0, 265.0)

var _sprites : Array[Sprite2D] = []

func _ready() -> void:
	add_to_group("boss_garage")
	# 真ん中に入り江。左右には、左右反転した同じ絵を並べて、基地を横に広げる(となりどうしの端は、どちらも氷)
	for i in range(-1, 2):
		var sprite := Sprite2D.new()
		sprite.texture = TEX
		sprite.centered = false
		sprite.region_enabled = true
		sprite.region_rect = Rect2(0, 0, FRAME_W, FRAME_H)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
		sprite.flip_h = i != 0
		sprite.position = Vector2(-FRAME_W * PIXEL_SCALE * 0.5 + i * FRAME_W * PIXEL_SCALE, 0.0)
		add_child(sprite)
		_sprites.append(sprite)

## 水のコマ(SeaIceGround と同じコマ)に合わせる
func set_frame(frame : int) -> void:
	for sprite in _sprites:
		sprite.region_rect.position.x = frame * FRAME_W

## 入り江の中の、船の真ん中のワールド位置
func dock_point() -> Vector2:
	return global_position + DOCK_OFFSET

## 絵の高さ(px)
static func height_px() -> float:
	return FRAME_H * PIXEL_SCALE
