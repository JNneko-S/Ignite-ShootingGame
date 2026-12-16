extends Node
## 画面の端に並んで、横向きにレーザーを撃つ砲台の部品。地上の敵(GroundUnit)の子に置く。
## 登場: 端からレールだけが伸びて見え、少し間をおいて、砲台が「ガタン！」と一気に滑り出て止まる。止まったら撃ち始める。
## 横の位置は、砲台のシーンの GroundUnit の Spawn X。

## オンなら画面の右端(左へ撃つ)。オフなら左端(右へ撃つ)
@export var right_side : bool = true
## ビームの長さ(画面の幅に対する割合)。1 で反対側の端まで届く。撃っていない合間に横切る
@export_range(0.3, 1.2, 0.01) var reach : float = 1.0
## 画面の外に隠れている距離(px)
@export var hide_distance : float = 70.0
## レールが見えてから滑り出るまで / 滑り出る時間(秒)
@export var rail_time : float = 0.45
@export var slam_time : float = 0.12
## 隣の砲台と、出るのをずらす時間(秒)
@export var stagger : float = 0.09
@export var slam_sound : AudioStream

var _enemy : Enemy
var _started : bool = false
var _offset : float = 0.0 # いま、元の位置から外へずれている量
var _rail : Rail

## レールと、行き止まりの車止め(砲台の下に描く)
class Rail extends Node2D:
	var toward_wall : float = 1.0 # 壁のある向き(右端なら +1)
	var length : float = 0.0

	func _draw() -> void:
		var far := toward_wall * length
		for y : float in [-7.0, 7.0]:
			draw_line(Vector2(-toward_wall * 11.0, y), Vector2(far, y), Color(0.12, 0.12, 0.15), 3.0)
			draw_line(Vector2(-toward_wall * 11.0, y - 1.0), Vector2(far, y - 1.0), Color(0.75, 0.76, 0.82), 1.0)
		var x := 0.0
		while x < length:
			draw_rect(Rect2(toward_wall * x - 1.5, -10.0, 3.0, 20.0), Color(0.25, 0.22, 0.2))
			x += 9.0
		draw_rect(Rect2(-toward_wall * 13.0 - 2.0, -11.0, 4.0, 22.0), Color(0.95, 0.75, 0.2)) # 車止め

func _ready() -> void:
	_enemy = get_parent() as Enemy

func _process(_delta : float) -> void:
	if _rail:
		_rail.global_position = _enemy.global_position # レールは動かない
	if not _started:
		_started = true
		_start()

func _start() -> void:
	var view := CameraView.visible_rect(_enemy)
	var angle := PI if right_side else 0.0
	var beams : Array[BeamShooter] = []
	for beam : BeamShooter in _enemy.find_children("*", "BeamShooter", true, false):
		beam.start_angle_deg = rad_to_deg(angle)
		beam.length = view.size.x * reach
		if beam._shape:
			beam._shape.shape.size.x = beam.length
		beam.set_silenced(true) # 出て止まるまでは撃たない
		beams.append(beam)
	var turret := _enemy.get_node_or_null("Turret") as Node2D
	if turret:
		turret.rotation = angle - PI * 0.5 # 砲身の絵は下向き
	var aim := _enemy.get_node_or_null("TurretAim")
	if aim:
		aim.process_mode = Node.PROCESS_MODE_DISABLED

	var wall := 1.0 if right_side else -1.0
	_move(wall * hide_distance)
	_rail = Rail.new()
	_rail.toward_wall = wall
	_rail.length = hide_distance
	_rail.top_level = true
	_rail.z_index = -1
	_enemy.add_child(_rail)
	_enemy.move_child(_rail, 0)
	_rail.global_position = _enemy.global_position

	await get_tree().create_timer(rail_time + stagger * _enemy.unit_index, false).timeout
	if not is_inside_tree():
		return
	var tween := create_tween()
	tween.tween_method(_move, wall * hide_distance, -wall * 5.0, slam_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_slam.bind(wall))
	tween.tween_method(_move, -wall * 5.0, 0.0, 0.1)
	await tween.finished
	for beam in beams:
		beam.set_silenced(false)

## ガタン！(止まった瞬間の揺れ・火花・音)
func _slam(wall : float) -> void:
	var camera := StageCamera.of(_enemy)
	if camera:
		camera.shake(3.5, 0.15)
	for y : float in [-7.0, 7.0]:
		HitSpark.spawn(get_tree(), _enemy.global_position + Vector2(-wall * 12.0, y), Vector2(wall, y * 0.1).normalized(), 1.4)
	if slam_sound:
		var player := AudioStreamPlayer.new()
		player.stream = slam_sound
		player.volume_db = -14.0
		player.pitch_scale = 1.7
		if AudioServer.get_bus_index(&"SFX") >= 0:
			player.bus = &"SFX"
		player.finished.connect(player.queue_free)
		add_child(player)
		player.play()

## 元の位置から横へ offset だけずらす。砲台そのものの位置は地面(GroundUnit)が毎フレーム決めるので、
## 中の絵・当たり判定・ビームのほうをずらす
func _move(offset : float) -> void:
	_offset = offset
	var local := offset / maxf(absf(_enemy.global_scale.x), 0.01)
	for child in _enemy.get_children():
		if child is Node2D and child != _rail:
			if not child.has_meta(&"rail_base"):
				child.set_meta(&"rail_base", child.position.x)
			child.position.x = float(child.get_meta(&"rail_base")) + local
