extends Node
## EMERALD DOOM の第2形態: 本体からビットを何機も飛ばして、画面のいちばん上と下を横に流す。ボス(Enemy)の子に置く。
## 本体の砲口が Core Pattern を撃ち始めたら出し、ほかの順番の弾幕に移ったら本体へ戻す。
## 横の端まで行ったビットは、反対の端からまた出てくる。時間は物理フレームで数える(リプレイで同じ動きになる)。

const _Bit := preload("res://Component/Boss/doom_bit.gd")
const _SHOOTER := preload("res://Component/Shooter/enemy_shooter_component.tscn")

@export var main_shooter : EnemyShooter
## この弾幕(本体の 3way 4連弾)のあいだ、ビットを流す
@export var core_pattern : ShotPattern
@export var top_pattern : ShotPattern
@export var bottom_pattern : ShotPattern
@export var top_count : int = 5
@export var bottom_count : int = 4
## 流れる速さ(px/秒)。上は右へ、下は左へ
@export var top_speed : float = 95.0
@export var bottom_speed : float = 70.0
## 画面の上と下の端から、ビットが流れる高さ(px)
@export var top_margin : float = 34.0
@export var bottom_margin : float = 30.0
## 本体から端まで飛んでいく時間と、戻る時間(秒)
@export var deploy_time : float = 1.1
@export var recall_time : float = 0.6
## 自機がこの距離(px)より近いビットは撃たない(目の前に弾がわく理不尽を防ぐ)
@export var safe_distance : float = 72.0

var _bits : Array[Node2D] = []
var _shooters : Array[EnemyShooter] = []
## 出ているか / 出した(戻し始めた)ときからの時間
var _out : bool = false
var _time : float = 0.0
var _firing : bool = false
var _recall_from : Array[Vector2] = []

func _ready() -> void:
	if main_shooter:
		main_shooter.pattern_started.connect(_on_pattern_started)

func _on_pattern_started(pattern : ShotPattern) -> void:
	if not pattern in main_shooter.sequence:
		return # 一緒に撃つ弾幕では切り替えない
	# 段階の切り替えが全部の砲口を止めたあとに動かす
	if pattern == core_pattern:
		_launch.call_deferred()
	elif _out:
		_recall.call_deferred()

## ビットを作る(初めて出すときだけ)。ボスの子にするので、砲口の持ち主はボスになる
func _build() -> void:
	var boss := get_parent()
	for i in top_count + bottom_count:
		var bit := Node2D.new()
		bit.name = "RailBit%d" % (i + 1)
		bit.set_script(_Bit)
		bit.z_index = 3
		var shooter := _SHOOTER.instantiate() as EnemyShooter
		shooter.name = "Shooter"
		shooter.autostart = false
		bit.add_child(shooter)
		boss.add_child(bit)
		bit.visible = false
		_bits.append(bit)
		_shooters.append(shooter)

func _launch() -> void:
	if _bits.is_empty():
		_build()
	_out = true
	_time = 0.0
	_firing = false
	var from := (get_parent() as Node2D).global_position
	for bit in _bits:
		bit.global_position = from
		bit.visible = true
		bit.set("armed", true)

func _recall() -> void:
	_out = false
	_time = 0.0
	_firing = false
	_recall_from.clear()
	for i in _bits.size():
		_recall_from.append(_bits[i].global_position)
		_bits[i].set("armed", false)
		_shooters[i].set_patterns([])

## index 番目のビットの、流れている位置
func _rail_position(index : int, view : Rect2) -> Vector2:
	var top := index < top_count
	var count := top_count if top else bottom_count
	var slot := index if top else index - top_count
	var left := view.position.x - 20.0
	var width := view.size.x + 40.0
	var travel := (top_speed if top else -bottom_speed) * _time
	var x := left + fposmod(width * (slot + 0.5) / maxi(count, 1) + travel, width)
	var y := view.position.y + top_margin if top else view.end.y - bottom_margin
	return Vector2(x, y)

func _physics_process(delta : float) -> void:
	var boss := get_parent() as Enemy
	if boss == null or _bits.is_empty():
		return
	if boss._is_dead:
		for bit in _bits:
			bit.visible = false
		return
	_time += delta
	if not _out:
		var back := smoothstep(0.0, 1.0, _time / maxf(recall_time, 0.01))
		for i in _bits.size():
			if i < _recall_from.size():
				_bits[i].global_position = _recall_from[i].lerp(boss.global_position, back)
			if back >= 1.0:
				_bits[i].visible = false
		return
	var view := CameraView.visible_rect(boss)
	var deploy := smoothstep(0.0, 1.0, _time / maxf(deploy_time, 0.01))
	for i in _bits.size():
		var at := _rail_position(i, view)
		_bits[i].global_position = boss.global_position.lerp(at, deploy) if deploy < 1.0 else at
	if not _firing and _time >= deploy_time:
		_firing = true
		for i in _shooters.size():
			var list : Array[ShotPattern] = [top_pattern if i < top_count else bottom_pattern]
			_shooters[i].set_patterns(list)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for i in _shooters.size():
		# 息継ぎ(DoomBits)は本体と一緒に取る
		_shooters[i].suppressed = main_shooter != null and main_shooter.suppressed
		_shooters[i].blocked = player != null and player.global_position.distance_to(_bits[i].global_position) < safe_distance
