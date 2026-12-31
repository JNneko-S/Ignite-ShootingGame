extends Node2D
class_name BulletServerHost
## C++ の弾(BulletServer)を、本編で使うための入れ物。
## ・BulletServer を1つ持ち、見た目のシェーダーと、画面の座標(top_level)を整える。
## ・弾のシーン(E_Red_Normal.tscn など)を見て、BulletServer の「種類」として登録する。
##   C++ の弾にできるのは、「まっすぐ飛ぶだけ」の素直な弾のシーンだけ。そうでないシーンは try_spawn が false を返す
##   (呼んだ側が、これまでどおりノードの弾を出す)。
## ・自機との連携(グレイズ・被弾)は、Player.connect_bullet_server がやる。

const _WebBuild := preload("res://Component/Settings/web_build.gd")
const _SHADER := preload("res://CPlus/bullet_anim.gdshader")
const _ENEMY_BULLET_SCRIPT := "res://enemy_bullet.gd"
## 種類の番号の代わり: C++ の弾にできない弾のシーン
const NOT_SUPPORTED : int = -1

## true のとき、素直な弾(まっすぐ飛ぶだけ)を C++ の弾で出す。ふだんは true(C++ の拡張が入っていないときだけ false)。
## イグナイトなどで弾に触る間は、飛んでいる弾を全部ノードの弾に変身させる(set_nodes_only / hatch_all)。
## これまでどおり全部ノードの弾にしたいときは、起動の引数に --no-cpp-bullets を付ける
static var enabled : bool = not _WebBuild.is_web() and ClassDB.class_exists(&"BulletServer") and not (OS.get_cmdline_user_args().has("--no-cpp-bullets") or OS.get_cmdline_args().has("--no-cpp-bullets"))

## いまのステージの入れ物(なければ null)
static func find(tree : SceneTree) -> BulletServerHost:
	return tree.get_first_node_in_group(&"bullet_server_host") as BulletServerHost

var server : Node2D
## true のあいだは、新しい弾も全部ノードの弾で出す(イグナイト中など、跳ね返し・弾消しがノードの弾に触る間)
var nodes_only : bool = false
## true なら、このステージはずっとノードの弾で出す(弾に触る仕掛けが、いつも動いているステージ)
var force_nodes : bool = false
var _base_nodes_only : bool = false
var _flare_lock : bool = false
var _nodes_only_token : int = 0
## 種類の番号 → 弾のシーン(ノードの弾に変身させるときに使う)
var _scene_by_type : Dictionary = {}
## 弾のシーンのパス → 種類の番号(NOT_SUPPORTED なら、C++ の弾にできない)
var _types : Dictionary = {}

func _init() -> void:
	top_level = true # 親の位置・回転に左右されない(弾の位置は、ワールドの座標のまま使う)
	z_index = EnemyBullet.DRAW_Z + 1
	server = ClassDB.instantiate(&"BulletServer") as Node2D
	if server == null:
		return
	var material := ShaderMaterial.new()
	material.shader = _SHADER
	server.material = material
	add_child(server)
	add_to_group(&"bullet_server_host")

func _ready() -> void:
	_sync_eye_care()
	if GameSettings and not GameSettings.changed.is_connected(_sync_eye_care):
		GameSettings.changed.connect(_sync_eye_care)

func _sync_eye_care() -> void:
	if server and server.material is ShaderMaterial:
		(server.material as ShaderMaterial).set_shader_parameter("eye_care", GameSettings.eye_care_bullet_softness())

func _physics_process(_delta : float) -> void:
	if server and server.has_method(&"set_launch_easing"):
		server.call(&"set_launch_easing", EnemyBullet.launch_easing)

## 弾を1発、C++ の弾として出す。出せなければ false(そのシーンは、ノードの弾で出す)
func try_spawn(scene : PackedScene, position : Vector2, velocity : Vector2) -> bool:
	if server == null:
		return false
	var type_id := type_for(scene)
	if type_id == NOT_SUPPORTED:
		return false
	server.call(&"spawn", position, velocity, type_id)
	return true

## イグナイトなど、ノードの弾に触る間だけ true にする。true にした瞬間に、飛んでいる C++ の弾を全部ノードの弾に変身させる。
## false にしても、少し(0.5秒)待ってから戻す(イグナイトが終わったあとの後始末が、ノードの弾に当たるのを待つため)
func set_nodes_only(on : bool) -> void:
	_nodes_only_token += 1
	if on:
		_base_nodes_only = true
		nodes_only = true
		hatch_all()
		return
	var token := _nodes_only_token
	await get_tree().create_timer(0.5, false).timeout
	if token == _nodes_only_token:
		_base_nodes_only = false
		nodes_only = _flare_lock

## 生きている鏡(IgniteFlare)があるあいだ、C++ の弾が鏡をすり抜けないようにノードの弾を保つ
func set_flare_lock(on : bool) -> void:
	_flare_lock = on
	if on:
		nodes_only = true
		hatch_all()
	else:
		nodes_only = _base_nodes_only

## 飛んでいる C++ の弾を全部、同じ位置・向き・速さのノードの弾(EnemyBullet)に変身させる。変身した数を返す
func hatch_all() -> int:
	var parent : Node = get_tree().current_scene
	if parent == null or server == null:
		return 0
	var count := 0
	for data : Dictionary in server.call(&"take_all"):
		var scene : PackedScene = _scene_by_type.get(data["type"])
		if scene == null:
			continue
		var bullet := scene.instantiate() as EnemyBullet
		parent.add_child(bullet)
		var velocity : Vector2 = data["velocity"]
		bullet.global_position = data["position"]
		bullet.setup(velocity.normalized() if velocity != Vector2.ZERO else Vector2.DOWN, velocity.length(), 1.0, 0.0)
		bullet.source_id = data["source_id"] # 撃った敵(倒したら、その敵の弾を焼く機能が使う)
		bullet._launch_age = data["age"] # 撃ち出しのイージングの途中なら、続きから
		if data["grazed"]:
			bullet.set_meta(GrazeDetector.GRAZED_META, true) # グレイズ済みの印(二重に数えない)
		count += 1
	return count

## 弾のシーンの種類の番号(初めてなら登録する)。C++ の弾にできないシーンは NOT_SUPPORTED
func type_for(scene : PackedScene) -> int:
	var key := scene.resource_path
	if not _types.has(key):
		_types[key] = _register(scene)
		if _types[key] != NOT_SUPPORTED:
			_scene_by_type[_types[key]] = scene
	return _types[key]

## シーンを調べて、素直な弾なら登録する。少しでも特別な設定があれば NOT_SUPPORTED
func _register(scene : PackedScene) -> int:
	var bullet := scene.instantiate()
	var type_id := _register_instance(bullet)
	bullet.free()
	return type_id

func _register_instance(bullet : Node) -> int:
	var script := bullet.get_script() as Script
	if script == null or script.resource_path != _ENEMY_BULLET_SCRIPT:
		return NOT_SUPPORTED # 弾の動きを変えるスクリプトを持つ弾は、載せられない
	var enemy_bullet := bullet as EnemyBullet
	if enemy_bullet.clash_with_ignite or enemy_bullet.damage != 1:
		return NOT_SUPPORTED # 黒い弾(鍔迫り合い)と、ダメージの違う弾
	if enemy_bullet.modulate != Color.WHITE or enemy_bullet.material != null:
		return NOT_SUPPORTED

	var sprite : Sprite2D = null
	var shape_node : CollisionShape2D = null
	var anim : AnimationPlayer = null
	for child in bullet.get_children():
		if child is Sprite2D and sprite == null:
			sprite = child
		elif child is CollisionShape2D and shape_node == null:
			shape_node = child
		elif child is AnimationPlayer and anim == null:
			anim = child
		else:
			return NOT_SUPPORTED # 光(オーラ)や尾など、ほかの部品を持つ弾
	if sprite == null or shape_node == null or sprite.texture == null:
		return NOT_SUPPORTED
	if sprite.vframes != 1 or sprite.region_enabled or sprite.flip_h or sprite.flip_v or not sprite.centered:
		return NOT_SUPPORTED
	if sprite.position != Vector2.ZERO or sprite.offset != Vector2.ZERO or sprite.rotation != 0.0:
		return NOT_SUPPORTED
	if sprite.modulate != Color.WHITE or sprite.self_modulate != Color.WHITE or sprite.material != null:
		return NOT_SUPPORTED
	if sprite.texture_filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		return NOT_SUPPORTED # BulletServer は、プロジェクトの標準(ドット絵のまま)で描く
	var circle := shape_node.shape as CircleShape2D
	if circle == null or shape_node.position != Vector2.ZERO:
		return NOT_SUPPORTED

	var hframes := maxi(sprite.hframes, 1)
	# コマ送り: コマ番号(Sprite2D:frame)だけを動かすアニメなら、1コマの秒数にする。アニメがなければ、0番のまま動かさない
	var frame_time := 1.0e9
	if anim:
		var animation := anim.get_animation(anim.autoplay) if anim.autoplay != &"" else null
		if animation == null or animation.get_track_count() != 1 or animation.track_get_path(0) != NodePath("Sprite2D:frame"):
			return NOT_SUPPORTED # コマ送り以外の動き(明るさの変化など)を持つ弾
		frame_time = animation.length / hframes
	elif hframes > 1 and sprite.frame != 0:
		return NOT_SUPPORTED

	var node_scale := maxf(absf(enemy_bullet.scale.x), absf(enemy_bullet.scale.y))
	var radius := circle.radius * maxf(absf(shape_node.scale.x), absf(shape_node.scale.y)) * node_scale
	if HazardRank.active or HazardRank.small_bullet_hitbox:
		radius *= HazardRank.BULLET_HITBOX_SCALE # ANOTHER は当たり判定が半分(enemy_bullet.gd と同じ)
	var size := sprite.texture.get_size() / Vector2(hframes, 1) * sprite.scale * enemy_bullet.scale
	return int(server.call(&"register_type", sprite.texture, hframes, frame_time, radius, size)) if server else NOT_SUPPORTED

# ---------------------------------------------------------------- 弾に触る部品が使う道具(C++ の弾がなくても、そのまま使える)

## 飛んでいる C++ の弾を全部ノードの弾にする(これから、弾をグループで調べて、焼く・消す・押すときに呼ぶ)
static func hatch_all_in(tree : SceneTree) -> void:
	var host := find(tree)
	if host:
		host.hatch_all()

## 画面の敵弾の数(ノードの弾 + C++ の弾)
static func count_in(tree : SceneTree) -> int:
	var count := tree.get_node_count_in_group(&"enemy_bullet")
	var host := find(tree)
	if host and host.server:
		count += int(host.server.call(&"get_count"))
	return count

## C++ の弾の位置の一覧(なければ空)。ノードの弾は、これまでどおりグループで調べる
static func positions_in(tree : SceneTree) -> PackedVector2Array:
	var host := find(tree)
	return host.server.call(&"get_positions") if (host and host.server) else PackedVector2Array()

## C++ の弾を全部消す(ノードの弾は、呼んだ側が消す)
static func clear_in(tree : SceneTree) -> void:
	var host := find(tree)
	if host and host.server:
		host.server.call(&"clear_bullets")

## このステージは、ずっとノードの弾で出す(氷塊など、弾に触る仕掛けがいつも動いているステージが呼ぶ)
static func require_nodes(tree : SceneTree) -> void:
	var host := find(tree)
	if host:
		host.force_nodes = true
		host.hatch_all()
