extends Node2D
## 被弾したとき、当たった弾を一瞬だけ強調する(何に当たったか分かるように)。見た目だけで、当たり判定はない。
## 弾は当たるとすぐ消えるので、当たった瞬間の姿を snapshot() で写しておいて、show_at() で出す。

## 出している時間(秒、実際の時間)
const LIFE : float = 0.75
## 輪の大きさ: 外から縮んできて、弾を囲んで止まる
const RING_FROM : float = 34.0
const RING_TO : float = 11.0
const RED := Color(1.0, 0.16, 0.12)

var _t : float = 0.0
var _player_at : Vector2

## 敵弾の今の姿を写し取る
static func snapshot(bullet : Node2D) -> Dictionary:
	var shot := {"at": bullet.global_position, "sprites": []}
	for child in bullet.find_children("*", "", true, false):
		var texture : Texture2D = null
		var sprite := child as Sprite2D
		var animated := child as AnimatedSprite2D
		var region := Rect2()
		if sprite and sprite.visible and sprite.texture:
			texture = sprite.texture
		elif animated and animated.visible and animated.sprite_frames:
			texture = animated.sprite_frames.get_frame_texture(animated.animation, animated.frame)
		if texture == null:
			continue
		var copy := Sprite2D.new()
		copy.texture = texture
		if sprite:
			copy.hframes = sprite.hframes
			copy.vframes = sprite.vframes
			copy.frame = sprite.frame
			copy.region_enabled = sprite.region_enabled
			copy.region_rect = sprite.region_rect
		var body := child as Node2D
		copy.set_meta("transform", body.global_transform)
		copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shot["sprites"].append(copy)
	return shot

## 写し取った姿を出す。player_at は、当たったときの自機の位置
static func show_at(tree : SceneTree, shot : Dictionary, player_at : Vector2) -> void:
	if tree == null or tree.current_scene == null or shot.is_empty():
		return
	var marker = load("res://GameScene/Effect/hit_cause_marker.gd").new()
	marker.z_as_relative = false
	marker.z_index = 60 # 爆発や炎より手前
	marker._player_at = player_at
	tree.current_scene.add_child(marker)
	marker.global_position = shot["at"]
	for copy : Sprite2D in shot["sprites"]:
		var xf : Transform2D = copy.get_meta("transform")
		marker.add_child(copy)
		copy.global_transform = xf
		copy.self_modulate = Color(2.2, 2.2, 2.2) # 白く光らせる

## 出さずに捨てる(写した絵を片付ける)
static func discard(shot : Dictionary) -> void:
	for copy in shot.get("sprites", []):
		if is_instance_valid(copy) and not copy.is_inside_tree():
			copy.free()

func _ready() -> void:
	var tween := create_tween().set_ignore_time_scale(true) # ヒットストップ中も進める
	tween.tween_method(_set_time, 0.0, LIFE, LIFE)
	tween.tween_callback(queue_free)

func _set_time(t : float) -> void:
	_t = t
	modulate.a = clampf((LIFE - t) / 0.25, 0.0, 1.0) # 終わりの 0.25 秒で消える
	queue_redraw()

func _draw() -> void:
	var k := clampf(_t / 0.18, 0.0, 1.0)
	var radius := lerpf(RING_FROM, RING_TO, 1.0 - (1.0 - k) * (1.0 - k))
	# 弾から自機へ、短い線(どの弾が当たったか)
	var to_player := _player_at - global_position
	if to_player.length() > radius + 4.0:
		draw_line(to_player.normalized() * radius, to_player, Color(RED, 0.8), 1.5)
	draw_arc(Vector2.ZERO, radius + 1.5, 0.0, TAU, 32, Color(1, 1, 1, 0.9), 1.5)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, RED, 2.5)
