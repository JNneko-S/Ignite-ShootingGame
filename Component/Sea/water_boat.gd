extends Node
class_name WaterBoat
## 水の上だけを進む船(Sea Ice Stage の小ボス「潮騒艇」など)。敵(Enemy)の子に置き、敵の Pattern は空にする。
##   ・画面の上の外から、水の上に現れる(氷の島の上には出ない)
##   ・海(SeaIceGround)と一緒に流されながら、少しずつ前(画面の上)へ進む。前に島があれば、横の水路へ舵を切る
##   ・島にはさまれて逃げ場がないときは、島の手前で止まって待つ(島の上には乗らない)
##   ・画面の下へ流れ出たら、消える(倒したことにはならない)

## 船の大きさの半分(px。この四角が、全部水の上にある所を進む)
@export var half_size : Vector2 = Vector2(52.0, 26.0)
## 前へ進む速さ(px/秒。海の流れより遅いので、画面の中では、ゆっくり下がっていく)
@export var forward_speed : float = 42.0
## 舵を切る速さ(px/秒)と、水路を探す幅(px)
@export var steer_speed : float = 120.0
@export var search_range : float = 260.0
## 先を見る距離(px)
@export var look_ahead : float = 70.0
## 画面の上で、出てくる位置(画面の上の端からの px)と、画面の中で止まっていてよい一番上(画面の上の端からの px)
@export var spawn_above : float = 50.0
@export var min_screen_y : float = 110.0

var _enemy : Enemy
var _ground : SeaIceGround
var _target_x : float = NAN
var _placed : bool = false

func _ready() -> void:
	_enemy = get_parent() as Enemy
	_place.call_deferred()

func _place() -> void:
	if _enemy == null or not is_instance_valid(_enemy):
		return
	_ground = SeaIceGround.of(_enemy)
	var view := CameraView.visible_rect(_enemy)
	var start := Vector2(view.get_center().x, view.position.y - spawn_above) # 今の画面の、真ん中の上から(そこが島なら、近くの水路)
	if _ground:
		var spot := _ground.find_water_spot(start, half_size, 8.0, [], search_range * 1.5)
		if not is_inf(spot.x):
			start = spot
	_enemy.global_position = start
	_target_x = start.x
	_placed = true

func _physics_process(delta : float) -> void:
	if not _placed or _enemy == null or not is_instance_valid(_enemy) or _enemy._is_dead:
		return
	var view := CameraView.visible_rect(_enemy)
	var drift := _ground.current_speed if _ground else 70.0
	var pos := _enemy.global_position
	# 海と一緒に流され、前へ進む。ただし、画面に入ったら、上の端に張りつきすぎないように
	var dy := (drift - forward_speed) * delta
	if pos.y < view.position.y + min_screen_y:
		dy = maxf(dy, drift * 0.6 * delta) # 画面の上の端から、早めに入ってくる
	if _ground:
		var ahead := Vector2(pos.x, pos.y - look_ahead)
		if not _all_water(ahead) or not is_equal_approx(_target_x, pos.x) and not _all_water(Vector2(_target_x, pos.y - look_ahead)):
			# 前に島がある: 横の水路を探して、舵を切る
			var spot := _ground.find_water_spot(ahead, half_size, 6.0, [], search_range)
			if not is_inf(spot.x):
				_target_x = spot.x
		if not _all_water(Vector2(pos.x, pos.y - 4.0)):
			dy = drift * delta # 島にぶつかりそう: 前へは進まず、流されるだけ(島と一緒に、下がる)
	pos.x = move_toward(pos.x, _target_x if not is_nan(_target_x) else pos.x, steer_speed * delta)
	pos.y += dy
	_enemy.global_position = pos
	# 舵を切っているあいだは、少し傾く
	var sprite := _enemy.get_node_or_null("Sprite2D") as Node2D
	if sprite:
		var lean := clampf((_target_x - pos.x) / 80.0, -1.0, 1.0) if not is_nan(_target_x) else 0.0
		sprite.rotation = lerpf(sprite.rotation, lean * 0.18, minf(delta * 6.0, 1.0))
	if pos.y > view.end.y + 90.0:
		_enemy.queue_free()

func _all_water(center : Vector2) -> bool:
	for p in [center, center + Vector2(-half_size.x, 0.0), center + Vector2(half_size.x, 0.0), center + Vector2(0.0, -half_size.y), center + Vector2(0.0, half_size.y)]:
		if not _ground.is_water(p):
			return false
	return true
