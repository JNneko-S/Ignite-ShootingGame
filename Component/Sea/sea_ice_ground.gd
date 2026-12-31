extends Node2D
class_name SeaIceGround
## 氷塊の海の地面(Sea Ice Stage)。Sea Ice の絵(3コマの水のアニメ)を、横にも縦にも並べて、下へ流し続ける。
##   ・横は Tiles X 枚(となりどうしは左右反転して、島の形が同じに見えないようにする)。縦はカメラに映る分 + 1枚
##   ・水面は、3コマをゆっくり順に送る(波のゆらぎ)
##   ・地上の敵(GroundUnit)用に、地面と一緒に流れる GroundLayer(Node2D)を作る(RailGround と同じ使い方。"ground" / "ground_layer")
##   ・StageRunner のスクロール倍率が、流れる速さに効く
## ステージのシーンに置く。ノードの位置の x が、真ん中の1枚の真ん中になる。

@export var texture : Texture2D
## 絵が横に何コマ並んでいるか(水のアニメ)と、1コマの幅(px)
@export var frames : int = 3
@export var frame_width : int = 240
## 縦に繰り返す範囲(絵の中の、つながる部分。上の水だけの部分と、文字を避ける)
@export var region_y : int = 1020
@export var region_height : int = 1421
## 絵の拡大率
@export var pixel_scale : float = 2.0
## 横に並べる枚数(奇数)
@export var tiles_x : int = 5
## 1秒あたりに流れる距離(px、ワールド)。StageRunner のスクロール倍率が掛かる
@export var scroll_speed : float = 70.0
## 水面のアニメの速さ(コマ/秒)
@export var water_fps : float = 2.5
## 色の補正(氷と水の色を変えたいとき。白ならそのまま)
@export var tint : Color = Color(1, 1, 1, 1)

## 今までに流れた距離(地上の敵などが、地面に合わせて動くのに使う)と、今の速さ
var scrolled : float = 0.0
var current_speed : float = 0.0
## 地面と一緒に流れるノード(地上の敵が乗る)
var ground_layer : Node2D

var _sprites : Array[Sprite2D] = []
var _rows : int = 2
var _runner : StageRunner
var _water_time : float = 0.0
var _frame : int = 0
## 水(暗い色)かどうかの地図(1コマ目の絵を、STEP px ごとに調べたもの)。氷塊を、背景の島に重ならない海の上に置くのに使う
const MAP_STEP : int = 3
## 島のない海(ボス戦)。"sea_open" シグナルで、時間をかけて島が消えて、海だけになる
var _open_water : SeaOpenWater
var _water : PackedByteArray = PackedByteArray()
var _map_w : int = 0
var _map_h : int = 0

func _ready() -> void:
	BulletServerHost.require_nodes.call_deferred(get_tree()) # 氷海ステージは開始時からノードの弾で統一する
	add_to_group("sea_ice_ground")
	z_as_relative = false
	z_index = -10
	if texture == null:
		return
	for row in _rows:
		for col in tiles_x:
			var sprite := Sprite2D.new()
			sprite.texture = texture
			sprite.centered = false
			sprite.region_enabled = true
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.scale = Vector2(pixel_scale, pixel_scale)
			sprite.flip_h = col % 2 == 1 # となりどうしは左右反転
			sprite.modulate = tint
			add_child(sprite)
			sprite.set_meta(&"row", row)
			sprite.set_meta(&"col", col)
			_sprites.append(sprite)
	_build_water_map()
	_apply_frame()
	ground_layer = Node2D.new()
	ground_layer.name = "GroundLayer"
	ground_layer.top_level = true
	ground_layer.z_as_relative = false
	ground_layer.z_index = -5
	ground_layer.add_to_group("ground")
	ground_layer.add_to_group("ground_layer")
	add_child(ground_layer)
	# 隠してある別の地面(継承元のステージの Scroller など)が同じグループにいると、地上の敵がそちらに出てしまうので外す
	for group in ["ground", "ground_layer"]:
		for node in get_tree().get_nodes_in_group(group):
			if node != ground_layer and node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
				node.remove_from_group(group)
	_place()
	_connect_signals.call_deferred()

static func of_tree(tree : SceneTree) -> SeaIceGround:
	return tree.get_first_node_in_group("sea_ice_ground") as SeaIceGround

static func of(node : Node) -> SeaIceGround:
	if node == null or not node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group("sea_ice_ground") as SeaIceGround

func _process(delta : float) -> void:
	if not is_instance_valid(_runner):
		_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	current_speed = scroll_speed * (_runner.scroll_multiplier if _runner else 1.0)
	scrolled += current_speed * delta
	_water_time += delta
	var f := int(_water_time * water_fps) % maxi(frames, 1)
	if f != _frame:
		_frame = f
		_apply_frame()
	_place()
	if ground_layer:
		ground_layer.global_position = Vector2(0.0, scrolled)

func _tile_size() -> Vector2:
	return Vector2(frame_width, region_height) * pixel_scale

## 今のコマの絵の範囲を、全部のタイルに入れる
func _apply_frame() -> void:
	var rect := Rect2(_frame * frame_width, region_y, frame_width, region_height)
	for sprite in _sprites:
		sprite.region_rect = rect
	for node in get_tree().get_nodes_in_group("boss_garage"):
		(node as BossGarage).set_frame(_frame)

## タイルを、カメラに映る範囲に合わせて並べる(縦は流れた分だけずらす)
func _place() -> void:
	if _sprites.is_empty():
		return
	var view := CameraView.visible_rect(self)
	var tile := _tile_size()
	var shift := fposmod(scrolled, tile.y)
	for sprite in _sprites:
		var row : int = sprite.get_meta(&"row")
		var col : int = sprite.get_meta(&"col")
		sprite.global_position = Vector2(global_position.x + (col - tiles_x / 2) * tile.x - tile.x * 0.5, view.position.y - tile.y + shift + row * tile.y)

# ---------------------------------------------------------------- 海の部分を調べる(氷塊を、島に重ならない場所に置く)

func _build_water_map() -> void:
	var img := texture.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	_map_w = frame_width / MAP_STEP
	_map_h = region_height / MAP_STEP
	_water.resize(_map_w * _map_h)
	for y in _map_h:
		for x in _map_w:
			var c := img.get_pixel(x * MAP_STEP + MAP_STEP / 2, region_y + y * MAP_STEP + MAP_STEP / 2)
			_water[y * _map_w + x] = 1 if c.get_luminance() < 0.45 else 0 # 氷は明るく、水は暗い

## ワールドの位置が、水の上か(島の氷の上や、並べた絵の外なら false)
func is_water(world : Vector2) -> bool:
	if _water.is_empty():
		return true
	var tile := _tile_size()
	var view := CameraView.visible_rect(self)
	var shift := fposmod(scrolled, tile.y)
	var dy := fposmod(world.y - (view.position.y + shift), tile.y)
	var x0 := global_position.x - tile.x * 0.5 - (tiles_x / 2) * tile.x
	var rel := world.x - x0
	if rel < 0.0 or rel >= tiles_x * tile.x:
		return false
	var col := int(rel / tile.x)
	var u := fmod(rel, tile.x) / pixel_scale
	if col % 2 == 1:
		u = frame_width - 1.0 - u # となりの絵は左右反転している
	var mx := clampi(int(u / MAP_STEP), 0, _map_w - 1)
	var my := clampi(int((dy / pixel_scale) / MAP_STEP), 0, _map_h - 1)
	return _water[my * _map_w + mx] == 1

## 中心 center・半分の大きさ half の四角が、全部水の上で、avoid の四角にも重ならない位置を探す(x を左右にずらして)。
## 見つからなければ、(INF, INF)
func find_water_spot(center : Vector2, half : Vector2, margin : float, avoid : Array[Rect2], max_shift : float = 360.0) -> Vector2:
	var shift := 0.0
	while shift <= max_shift:
		for sign in ([1.0, -1.0] if shift > 0.0 else [1.0]):
			var c := center + Vector2(shift * sign, 0.0)
			if _rect_is_free(c, half + Vector2(margin, margin), avoid):
				return c
		shift += 24.0
	return Vector2(INF, INF)

## 中心 center・半分の大きさ half の四角が、全部氷の上(水でない)になる位置を、x を左右にずらして探す。見つからなければ (INF, INF)
func find_ice_spot(center : Vector2, half : Vector2, max_shift : float = 360.0, avoid : Array[Rect2] = []) -> Vector2:
	var shift := 0.0
	while shift <= max_shift:
		for sign in ([1.0, -1.0] if shift > 0.0 else [1.0]):
			var c := center + Vector2(shift * sign, 0.0)
			var blocked := false
			var rect := Rect2(c - half, half * 2.0)
			for other in avoid:
				if rect.intersects(other):
					blocked = true
					break
			if not blocked and _rect_all_ice(c, half):
				return c
		shift += 24.0
	return Vector2(INF, INF)

func _rect_all_ice(center : Vector2, half : Vector2) -> bool:
	for iy in 5:
		for ix in 6:
			var p := center - half + Vector2(half.x * 2.0 * ix / 5.0, half.y * 2.0 * iy / 4.0)
			if is_water(p) or not _inside_tiles(p):
				return false
	return true

func _inside_tiles(p : Vector2) -> bool:
	var tile := _tile_size()
	var x0 := global_position.x - tile.x * 0.5 - (tiles_x / 2) * tile.x
	return p.x >= x0 and p.x < x0 + tiles_x * tile.x

func _rect_is_free(center : Vector2, half : Vector2, avoid : Array[Rect2]) -> bool:
	var rect := Rect2(center - half, half * 2.0)
	for other in avoid:
		if rect.intersects(other):
			return false
	for iy in 6:
		for ix in 8:
			var p := rect.position + Vector2(rect.size.x * ix / 7.0, rect.size.y * iy / 5.0)
			if not is_water(p):
				return false
	return true

## 同じフレームに出す敵が、まだ地面に出ていなくても、重ならないように、置く予定の四角を、地面の中の位置で覚えておく
var _reserved : Array[Rect2] = []

func reserve(world_rect : Rect2) -> void:
	var view := CameraView.visible_rect(self)
	_reserved = _reserved.filter(func(r : Rect2) -> bool: return r.position.y + scrolled < view.end.y + 250.0)
	_reserved.append(Rect2(world_rect.position - Vector2(0.0, scrolled), world_rect.size))

## 今いる地上の敵(砲台・戦車)の四角と、氷塊の四角(新しく置くものが、重ならないように避ける)。margin だけ広げる
static func occupied_rects(tree : SceneTree, margin : float) -> Array[Rect2]:
	var rects : Array[Rect2] = []
	for node in tree.get_nodes_in_group("ground_unit"):
		var enemy := node.get_parent() as Enemy
		if enemy != null and not enemy._is_dead:
			rects.append(Rect2(enemy.global_position - Vector2(46, 46), Vector2(92, 92)).grow(margin))
	for node in tree.get_nodes_in_group("ice_block"):
		rects.append((node as IceBlock).world_rect().grow(margin))
	var sea := SeaIceGround.of_tree(tree)
	if sea != null:
		for r in sea._reserved:
			rects.append(Rect2(r.position + Vector2(0.0, sea.scrolled), r.size).grow(margin))
	return rects

func _connect_signals() -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner:
		runner.stage_signal.connect(_on_signal)

func _on_signal(signal_name : String, text : String) -> void:
	if signal_name == "sea_open":
		open_water(float(text) if text != "" else 3.0)
	elif signal_name == "garage":
		spawn_garage(float(text) if text != "" else 250.0)

## 島を消して、海だけにする(time 秒かけて)
func open_water(time : float = 3.0) -> void:
	if _open_water == null:
		_open_water = SeaOpenWater.new()
		_open_water.setup(self)
		add_child(_open_water)
	_open_water.open(time)

## true のときはボス直前の2D入り江(BossGarage)を出さず、外洋から GREAT THING 風3D急浮上へ直結させる!
@export var open_sea_boss_entry : bool = true

## 氷の基地の入り江(BossGarage)を、画面の上の外に置く。地面と一緒に流れてくる(ボスは、ここに収まって出る)
func spawn_garage(x : float = 250.0) -> BossGarage:
	var camera := get_viewport().get_camera_2d() as StageCamera
	if camera:
		camera.change(StageCamera.Mode.LOCK, 1, 2.2) # ボス登場へ向けて真ん中の画面へ戻して固定する
	if open_sea_boss_entry:
		open_water(1.5)
		return null
	if ground_layer == null:
		return null
	var garage := BossGarage.new()
	ground_layer.add_child(garage)
	var view := CameraView.visible_rect(self)
	garage.position = Vector2(x, view.position.y - BossGarage.height_px() - 40.0 - scrolled)
	garage.set_frame(_frame)
	return garage
