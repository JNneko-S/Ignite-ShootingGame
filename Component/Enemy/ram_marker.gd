extends Node2D
class_name RamMarker
## 体当たりしてくる敵(突撃機など)の目印。敵の上に、敵弾と同じ見た目の赤い弾を重ねて光らせる。
## 「ぶつかると弾と同じく被弾する」ことを、見ただけで分かるようにする。敵の子に置く(敵と一緒に動き、敵と一緒に消える)。
##   ・敵弾(E_Red_Normal)の絵のコマを流しながら、ゆっくり脈打つ

const TEXTURE := preload("res://Assets/Full Shmup Asset Pack/Bullet Pack/Bullet Pack/Medium_tiny_Yellow_Red.png")
const FRAMES : int = 5

## 弾の絵の大きさ(敵の大きさに対して)
@export var bullet_scale : float = 1.1
## 敵の中心からのずれ(px)
@export var offset : Vector2 = Vector2.ZERO
## 脈打つ速さ(回/秒)
@export var pulse_speed : float = 2.5

var _sprite : Sprite2D
var _time : float = 0.0

func _ready() -> void:
	z_as_relative = false
	z_index = 5 # 敵弾と同じ高さ(敵の上)
	_sprite = Sprite2D.new()
	_sprite.texture = TEXTURE
	_sprite.hframes = FRAMES
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.position = offset
	add_child(_sprite)

func _process(delta : float) -> void:
	_time += delta
	_sprite.frame = int(_time / 0.08) % FRAMES
	var pulse := 0.5 + 0.5 * sin(_time * TAU * pulse_speed)
	# 敵の傾き・大きさに引っ張られないように、向きと大きさは画面に合わせる
	global_rotation = 0.0
	var parent_scale := (get_parent() as Node2D).global_scale if get_parent() is Node2D else Vector2.ONE
	var s := bullet_scale * (1.0 + 0.15 * pulse)
	scale = Vector2(s / maxf(absf(parent_scale.x), 0.01), s / maxf(absf(parent_scale.y), 0.01))
	queue_redraw()

func _draw() -> void:
	# 外側の赤い輪(脈打つ)
	var pulse := 0.5 + 0.5 * sin(_time * TAU * pulse_speed)
	draw_arc(offset, 9.0 + 2.0 * pulse, 0.0, TAU, 20, Color(1.0, 0.25, 0.2, 0.35 + 0.35 * pulse), 1.0, true)
