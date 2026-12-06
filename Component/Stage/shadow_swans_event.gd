@tool
extends StageEvent
class_name ShadowSwansEvent
## ブラッドスワン戦の前ぶれの、さらに前に出す演出。ブラックスワンズ(2機)の影が、少しずれて、画面の下から上へ飛んでいく。

const _TEXTURE := preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/makebead-256x256.png")

## 影の大きさの倍率(上空を飛んでいるので、実物(0.58)より大きく)
@export var shadow_scale : float = 1.5
## 2機の横の間隔と、縦のずれ(2機目が遅れて通る距離)(px)
@export var spacing_x : float = 120.0
@export var lag_y : float = 90.0
## 2機の中心の横位置。画面の左端 0 〜 右端 1
@export_range(0.0, 1.0, 0.05) var center_ratio : float = 0.5
## 画面の下から上まで通り抜ける時間(秒)
@export var pass_time : float = 1.6
@export var shadow_color : Color = Color(0.0, 0.0, 0.05, 0.5)

func execute(runner : StageRunner, _unit_index : int) -> void:
	var scene := runner.get_tree().current_scene
	if scene == null:
		return
	var view := CameraView.visible_rect(scene)
	var half := _TEXTURE.get_size().y * shadow_scale
	var center := view.position.x + view.size.x * center_ratio
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var shadow := Sprite2D.new()
		shadow.texture = _TEXTURE
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shadow.scale = Vector2.ONE * shadow_scale
		shadow.rotation = PI # 機首を上へ
		shadow.modulate = shadow_color
		shadow.z_index = 0
		scene.add_child(shadow)
		var x := center + side * spacing_x * 0.5
		var lag := lag_y * float(i)
		shadow.global_position = Vector2(x, view.end.y + half + lag)
		var tween := scene.create_tween()
		tween.tween_property(shadow, "global_position", Vector2(x, view.position.y - half + lag), pass_time)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_callback(shadow.queue_free)
