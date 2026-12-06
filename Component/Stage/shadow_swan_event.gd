@tool
extends StageEvent
class_name ShadowSwanEvent
## ブラッドスワン戦の前ぶれ(WARNING の前に出す)。はるか上空を、大きなスワンの影が、画面の下から上へ飛んでいく。
## 影は、スワンの絵(翼・胴体・エンジン)を黒く半透明にして重ねたもの。地面・建物の上、自機と空の敵の下に描く。

const _BODY := preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/Body_strip6.png")
const _WINGS := preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/Wings_strip6.png")
const _ENGINES := preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/Wings_engines_strip6.png")

## 影の大きさの倍率(上空を飛んでいるので、実物(1.4)より大きく)
@export var shadow_scale : float = 2.4
## 画面の左端 0 〜 右端 1 の、影の横位置
@export_range(0.0, 1.0, 0.05) var center_ratio : float = 0.5
## 画面の下から上まで通り抜ける時間(秒)
@export var pass_time : float = 1.5
@export var shadow_color : Color = Color(0.0, 0.0, 0.05, 0.58)
## 通り抜けるあいだの横への流れ(px)
@export var drift_x : float = 0.0

func execute(runner : StageRunner, _unit_index : int) -> void:
	var scene := runner.get_tree().current_scene
	if scene == null:
		return
	var view := CameraView.visible_rect(scene)
	var shadow := Node2D.new()
	shadow.z_index = 0
	for texture in [_WINGS, _BODY, _ENGINES]:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.hframes = 6
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.modulate = shadow_color
		shadow.add_child(sprite)
	shadow.scale = Vector2.ONE * shadow_scale
	shadow.rotation = PI # 機首を上へ
	scene.add_child(shadow)
	var half := _WINGS.get_size().y * shadow_scale
	var x := view.position.x + view.size.x * center_ratio
	shadow.global_position = Vector2(x, view.end.y + half)
	var tween := scene.create_tween()
	tween.tween_property(shadow, "global_position", Vector2(x + drift_x, view.position.y - half), pass_time)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(shadow.queue_free)
