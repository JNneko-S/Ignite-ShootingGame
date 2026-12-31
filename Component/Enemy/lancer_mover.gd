extends "res://Component/Enemy/ace_mover.gd"
## 一閃: 自機のいる所へ線を引き、少しためて、画面の端まで一気に突っ切る。通り道に弾を置いていく。何回かくり返して帰る。
## 機体に当たっても平気(当たるのは、置いていった弾だけ)

## 突っ切る回数。EASY, NORMAL, HARD の順
@export var dashes : Array[int] = [2, 3, 3]
## 線を引いてから突っ切るまで / 突っ切る時間 / 着いてから次の線まで(秒)
@export var aim_time : Array[float] = [1.05, 0.85, 0.7]
@export var dash_time : float = 0.5
@export var rest_time : Array[float] = [1.5, 1.2, 1.0]
## 通り道に置く弾(進む向きを正面として撃つ)と、置く数
@export var trail_pattern : ShotPattern
@export var trail_count : Array[int] = [4, 6, 8]

const EDGE := 40.0
const LINE_COLOR := Color(1.0, 0.35, 0.3)

enum Phase { REST, AIM, DASH }

var _phase : Phase = Phase.REST
var _phase_time : float = 0.0
var _done : int = 0
var _start : Vector2
var _goal : Vector2
var _dropped : int = 0
var _line : Line2D

func _begin() -> void:
	_phase_time = rest_time[_level()] - 0.25
	_line = Line2D.new()
	_line.width = 2.0
	_line.top_level = true
	_line.z_as_relative = false
	_line.z_index = 4
	_line.visible = false
	_enemy.add_child(_line)

func _think(delta : float) -> void:
	_phase_time += delta
	match _phase:
		Phase.REST:
			_pos.y += sin(_time * 3.0) * 6.0 * delta
			if _phase_time >= rest_time[_level()] and _done < dashes[_level()]:
				_aim()
		Phase.AIM:
			var t := clampf(_phase_time / aim_time[_level()], 0.0, 1.0)
			_pos = _start - _start.direction_to(_goal) * 14.0 * t * t # 後ろへ引いて、ためる
			_draw_line(t)
			if t >= 1.0:
				_phase = Phase.DASH
				_phase_time = 0.0
				_dropped = 0
				_start = _pos
				_line.visible = false
		Phase.DASH:
			var t := clampf(_phase_time / dash_time, 0.0, 1.0)
			var eased := t * t * t * (t * (t * 6.0 - 15.0) + 10.0) # ゆっくり出て、真ん中が最も速い
			_pos = _start.lerp(_goal, eased)
			_drop_trail(eased)
			if t >= 1.0:
				_phase = Phase.REST
				_phase_time = 0.0
				_done += 1

## 自機のいる所を通って、画面の端に着く線を引く
func _aim() -> void:
	_phase = Phase.AIM
	_phase_time = 0.0
	_start = _pos
	var view := _view().size
	var dir := _pos.direction_to(_player_pos())
	var area := Rect2(EDGE, EDGE, view.x - EDGE * 2.0, view.y - EDGE * 2.0)
	var reach := INF
	if absf(dir.x) > 0.001:
		reach = minf(reach, maxf(((area.end.x if dir.x > 0.0 else area.position.x) - _pos.x) / dir.x, 0.0))
	if absf(dir.y) > 0.001:
		reach = minf(reach, maxf(((area.end.y if dir.y > 0.0 else area.position.y) - _pos.y) / dir.y, 0.0))
	_goal = _pos + dir * (reach if reach < INF else 0.0)

func _draw_line(t : float) -> void:
	var origin := _view().position
	_line.visible = true
	_line.points = PackedVector2Array([origin + _pos, origin + _start.lerp(_goal, minf(t * 2.5, 1.0))])
	var blink := 0.75 if t < 0.7 or int(_phase_time * 24.0) % 2 == 0 else 0.25 # 突っ切る直前に、細かくまたたく
	_line.default_color = Color(LINE_COLOR, blink * (0.35 + 0.65 * t))

func _drop_trail(done : float) -> void:
	if trail_pattern == null or EnemyShooter.is_holding_fire():
		return
	var total := trail_count[_level()]
	while _dropped < total and done >= (_dropped + 0.5) / total:
		var at := _start.lerp(_goal, (_dropped + 0.5) / total)
		_dropped += 1
		if at.distance_to(_player_pos()) < 46.0:
			continue # 自機の目の前には置かない
		EnemyShooter.spawn_bullets(DifficultyTuning.tune(trail_pattern, true), _dropped, _start.direction_to(_goal).angle(),
			_view().position + at, get_tree().current_scene, null)

func _can_leave() -> bool:
	return _phase == Phase.REST and _done >= dashes[_level()] and _phase_time >= 0.6

func _end() -> void:
	super()
	if _line:
		_line.visible = false
