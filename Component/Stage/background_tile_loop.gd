extends Sprite2D
class_name BackgroundTileLoop
## 長い背景の一部(Tile Top から Tile Height px の帯。縦につながる柄)を、その帯より先(上)へくり返し並べて、
## 背景が流れても、その柄がずっと続いて見えるようにする。決まったボスを倒したら、すっと消えて、元の背景に戻る。
## 背景の絵(Source。BackgroundScroller の子の Sprite2D)と同じ親に置く。Source のアニメーションの枠(frame)にも合わせる。
## 帯より上が画面に入る前から置いておけば、つなぎ目は見えない(帯の上の端から先が、帯のくり返しになる)。

## くり返す柄を持つ背景の絵
@export var source : Sprite2D
## 帯の上の端(Source のテクスチャの 1 枠の中の y, px)と、帯の高さ(px。柄の周期)
@export var tile_top : int = 0
@export var tile_height : int = 120
## このボス(StageRunner の boss_spawned の名前)を倒したら、消える。空なら消えない
@export var end_boss_name : String = ""
## 消える時間(秒)
@export var fade_time : float = 2.0

var _textures : Array[ImageTexture] = []
var _ending : bool = false

func _ready() -> void:
	if source == null or source.texture == null:
		visible = false
		return
	var image := source.texture.get_image()
	if image == null:
		visible = false
		return
	if image.is_compressed():
		image.decompress()
	var frame_w := image.get_width() / maxi(source.hframes, 1)
	for f in maxi(source.hframes, 1):
		_textures.append(ImageTexture.create_from_image(image.get_region(Rect2i(f * frame_w, tile_top, frame_w, tile_height))))
	texture = _textures[0]
	centered = false
	region_enabled = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = source.texture_filter
	z_index = source.z_index
	scale = source.scale
	_hook_boss.call_deferred()

func _hook_boss() -> void:
	if end_boss_name == "":
		return
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner == null:
		return
	runner.boss_spawned.connect(func(enemy : Enemy, boss_name : String, _t) -> void:
		if boss_name == end_boss_name and is_instance_valid(enemy):
			enemy.died.connect(func(_e) -> void: _end(), CONNECT_ONE_SHOT))

func _end() -> void:
	if _ending:
		return
	_ending = true
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_time)
	tween.tween_callback(queue_free)

func _process(_delta : float) -> void:
	if _textures.is_empty() or not is_instance_valid(source):
		return
	texture = _textures[clampi(source.frame, 0, _textures.size() - 1)]
	var parent := get_parent() as Node2D
	if parent == null:
		return
	# 帯の上の端の位置(親から見た y)。Source は真ん中に描く絵
	var frame_h := source.texture.get_height() / maxi(source.vframes, 1)
	var anchor := source.position.y + (tile_top - frame_h * 0.5) * source.scale.y
	var tile := tile_height * source.scale.y
	var view := CameraView.visible_rect(self)
	var to_local := parent.global_transform.affine_inverse()
	var view_top := (to_local * view.position).y
	var view_bottom := (to_local * view.end).y
	# 下の端: 帯の上の端。それが画面の下より下へ流れたら、周期ぶんずつ上へずらす(柄はそのままつながる)。
	# ずらしても、画面の下の端までは必ず覆う(覆わないと、そのすき間に、もとの背景が見えてしまう)
	var bottom := anchor
	if bottom > view_bottom:
		bottom -= floorf((bottom - view_bottom) / tile) * tile
	var count := ceili((bottom - view_top) / tile) + 1
	if count <= 0:
		region_rect = Rect2(0, 0, 0, 0)
		return
	region_rect = Rect2(0, 0, _textures[0].get_width(), count * tile_height)
	var frame_w := _textures[0].get_width() * source.scale.x
	position = Vector2(source.position.x - frame_w * 0.5 + source.offset.x * source.scale.x, bottom - count * tile)
