extends Node
## ラスボス前のごほうびゾーン: 小ボスラッシュ + 雑魚の大群。タイムラインの StageSignalEvent(signal_name)で始まり、
## 終わるまでタイムラインを止める。気持ちよく壊すのが目的なので、
##   ・始まるときと、小ボスを倒すたびに、イグナイトのゲージが満タンになる
##   ・小ボスを倒すと、画面の弾が全部スコアアイテムになって吸い寄せられる
##   ・雑魚はほとんど撃たない(撃つのは SHOOTING_ZAKO 機に1機)。小ボスの体力は低め
## 波は、小ボスを全部倒すとすぐ次へ(倒せなくても、時間で次へ)。最後に、残った敵がまとめて爆発する。

@export var signal_name : String = "rush"
## 雑魚のうち、撃ってくる割合(この数に1機)
const SHOOTING_ZAKO : int = 6
## 小ボスの波の、いちばん短い長さ(秒)。早く倒しても、雑魚が出る間はある
const WAVE_MIN : float = 2.6

const BEE := preload("res://GameScene/Enemy/Stage4/bee_worker.tscn")
const QUEEN := preload("res://GameScene/Enemy/Stage4/bee_queen.tscn")
const FORMATION := preload("res://GameScene/Enemy/Stage4/formation_kai.tscn")
const GUNSHIP := preload("res://GameScene/Enemy/Stage4/gunship_kai.tscn")
const CARRIER := preload("res://GameScene/Enemy/Stage4/carrier_kai.tscn")
const BOMBER := preload("res://GameScene/Enemy/Stage4/bomber_kai.tscn")
const TANK := preload("res://GameScene/Enemy/Stage4/tank_small_kai.tscn")
const STRIKE := preload("res://GameScene/Enemy/Sky/strike_gunship.tscn")
const M_STRIKE := preload("res://Resources/MovePatterns/Stage4/m4_scramble_strike.tres")
const M_BOMBER := preload("res://Resources/MovePatterns/Stage4/m4_bomber_down.tres")

const _BOSS_TAG := "rush_boss"
const _ZAKO_TAG := "rush_zako"
const _HOLD_TAG := "rush_hold"

var _runner : StageRunner
var _hold : Node
var _waves : Array[Dictionary] = []
var _wave : int = -1
var _time : float = 0.0
## これから出す敵: { time, event, unit }
var _queue : Array[Dictionary] = []
var _bosses_left : int = 0
var _zako_count : int = 0
var _end_time : float = -1.0

func _ready() -> void:
	set_physics_process(false)
	_connect_runner.call_deferred()

func _connect_runner() -> void:
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if _runner:
		_runner.stage_signal.connect(_on_stage_signal)

func _on_stage_signal(name_ : String, _text : String) -> void:
	if name_ != signal_name or _hold != null:
		return
	# 終わるまで、タイムラインを待たせる(このノードがグループにいる間は進まない)
	_hold = Node.new()
	add_child(_hold)
	_hold.add_to_group(_runner._tag_group(_HOLD_TAG))
	_runner.begin_wait(_HOLD_TAG, 0.0)
	_waves = _make_waves()
	_wave = -1
	_end_time = -1.0
	_zako_count = 0
	_queue.clear()
	_refill()
	_burst(Vector2.ZERO)
	_next_wave()
	set_physics_process(true)

func _physics_process(delta : float) -> void:
	_time += delta
	if _end_time >= 0.0:
		if _time >= _end_time:
			_finish()
		return
	while not _queue.is_empty() and _queue[0]["time"] <= _time:
		var entry : Dictionary = _queue.pop_front()
		_spawn(entry["event"], entry["unit"])
	var wave := _waves[_wave]
	var bosses_down : bool = wave["bosses"] > 0 and _bosses_left <= 0 and _time >= WAVE_MIN
	if bosses_down or _time >= wave["length"]:
		_next_wave()

func _next_wave() -> void:
	_wave += 1
	if _wave >= _waves.size():
		_clear_all()
		return
	_time = 0.0
	_queue.clear()
	_bosses_left = _waves[_wave]["bosses"]
	for event : SpawnEvent in _waves[_wave]["events"]:
		for i in event.unit_count():
			_queue.append({"time": event.unit_time(i), "event": event, "unit": i})
	_queue.sort_custom(func(a : Dictionary, b : Dictionary) -> bool: return a["time"] < b["time"])

func _spawn(event : SpawnEvent, unit : int) -> void:
	var group := _runner._tag_group(event.tag)
	_runner.spawn(event, unit)
	for node in get_tree().get_nodes_in_group(group):
		var enemy := node as Enemy
		if enemy == null or enemy.has_meta(&"rush_seen"):
			continue
		enemy.set_meta(&"rush_seen", true)
		if event.tag == _BOSS_TAG:
			enemy.died.connect(_on_boss_died.bind(_wave), CONNECT_ONE_SHOT)
		else:
			_zako_count += 1
			if _zako_count % SHOOTING_ZAKO != 0:
				_disarm(enemy)

func _disarm(enemy : Enemy) -> void:
	for node in enemy.find_children("*", "", true, false):
		if node is EnemyShooter or node is BeamShooter:
			node.process_mode = Node.PROCESS_MODE_DISABLED

func _on_boss_died(enemy : Enemy, wave : int) -> void:
	if wave == _wave:
		_bosses_left -= 1
	_refill()
	_burst(enemy.global_position)

## イグナイトのゲージを満タンにする
func _refill() -> void:
	var gm := get_tree().current_scene as GameManager
	if gm and gm.ignite:
		gm.ignite.value = gm.ignite.max_value()
		gm.ignite._update(true)

## 爆発の波と揺れ。画面の弾は全部スコアアイテムになる。at が ZERO なら画面の中央
func _burst(at : Vector2) -> void:
	var tree := get_tree()
	var view := CameraView.visible_rect(get_parent() as CanvasItem)
	var from := view.get_center() if at == Vector2.ZERO else at
	Explosion.spawn(tree, Explosion.WAVE, from, 2.6)
	var camera := StageCamera.of(tree.current_scene)
	if camera:
		camera.shake(9.0, 0.4)
	CinematicSafety.bullets_to_items(tree)
	CinematicSafety.collect_items(tree)

## 最後: 残った敵がまとめて爆発する
func _clear_all() -> void:
	_queue.clear()
	for tag in [_BOSS_TAG, _ZAKO_TAG]:
		for node in get_tree().get_nodes_in_group(_runner._tag_group(tag)):
			var enemy := node as Enemy
			if enemy == null or enemy._is_dead:
				continue
			enemy.hp_component.damage_lock = false
			enemy.hp_component.hp_floor = 0
			enemy.hp_component.apply_damage(enemy.hp_component.hp)
	_burst(Vector2.ZERO)
	_time = 0.0
	_end_time = 1.8

func _finish() -> void:
	set_physics_process(false)
	CinematicSafety.bullets_to_items(get_tree())
	CinematicSafety.collect_items(get_tree())
	if _hold:
		_hold.queue_free() # グループから抜けて、タイムラインが続きへ進む
		_hold = null

# ---------------------------------------------------------------- 波の中身

func _event(scene : PackedScene, tag : String, time : float, settings : Dictionary) -> SpawnEvent:
	var event := SpawnEvent.new()
	event.enemy_scene = scene
	event.tag = tag
	event.time = time
	for key in settings:
		event.set(key, settings[key])
	return event

## 小ボス1機。x は画面の中央からのずれ
func _boss(scene : PackedScene, time : float, x : float, hp : int) -> SpawnEvent:
	return _event(scene, _BOSS_TAG, time, {"offset": Vector2(x, 0), "hp_override": hp})

## 雑魚の列。x から step ずつ横にずらして、count 機
func _zako(scene : PackedScene, time : float, count : int, x : float, step : float, interval : float, move : MovePattern = null) -> SpawnEvent:
	return _event(scene, _ZAKO_TAG, time, {"count": count, "offset": Vector2(x, 0), "offset_step": Vector2(step, 0),
			"interval": interval, "move_pattern": move})

func _wave_of(length : float, events : Array) -> Dictionary:
	var bosses := 0
	for event : SpawnEvent in events:
		if event.tag == _BOSS_TAG:
			bosses += event.unit_count()
	return {"length": length, "events": events, "bosses": bosses}

func _make_waves() -> Array[Dictionary]:
	return [
		# 1. 開幕: 蜂の大群が左右から
		_wave_of(4.0, [
			_zako(BEE, 0.3, 10, -170.0, 36.0, 0.09),
			_zako(BEE, 1.2, 10, 170.0, -36.0, 0.09),
			_zako(FORMATION, 2.2, 8, -140.0, 40.0, 0.12, M_STRIKE),
		]),
		# 2. ガンシップ2機
		_wave_of(7.0, [
			_boss(GUNSHIP, 0.0, -110.0, 550), _boss(GUNSHIP, 0.0, 110.0, 550),
			_zako(BEE, 0.8, 12, -165.0, 30.0, 0.1),
			_zako(TANK, 1.5, 4, -120.0, 80.0, 0.3),
		]),
		# 3. 女王蜂と、取り巻き
		_wave_of(8.0, [
			_boss(QUEEN, 0.0, 0.0, 1000),
			_zako(BEE, 0.6, 10, -170.0, 30.0, 0.1),
			_zako(BEE, 2.0, 10, 170.0, -30.0, 0.1),
			_zako(BOMBER, 1.2, 4, -150.0, 100.0, 0.0, M_BOMBER),
		]),
		# 4. 強襲ガンシップ2機
		_wave_of(7.0, [
			_boss(STRIKE, 0.0, -110.0, 550), _boss(STRIKE, 0.4, 110.0, 550),
			_zako(FORMATION, 0.5, 10, -150.0, 33.0, 0.1, M_STRIKE),
			_zako(BEE, 2.5, 12, 160.0, -28.0, 0.08),
		]),
		# 5. 輸送機2機(壊すとごほうびを落とす)
		_wave_of(7.0, [
			_boss(CARRIER, 0.0, -90.0, 550), _boss(CARRIER, 0.0, 90.0, 550),
			_zako(BEE, 0.5, 16, -175.0, 23.0, 0.08),
			_zako(TANK, 1.0, 5, -140.0, 70.0, 0.25),
		]),
		# 6. 総力戦: 女王蜂 + ガンシップ2機 + 大群
		_wave_of(10.0, [
			_boss(QUEEN, 0.0, 0.0, 1300),
			_boss(GUNSHIP, 0.8, -140.0, 450), _boss(GUNSHIP, 0.8, 140.0, 450),
			_zako(BEE, 0.4, 14, -175.0, 27.0, 0.08),
			_zako(FORMATION, 1.6, 12, 160.0, -29.0, 0.09, M_STRIKE),
			_zako(BEE, 3.6, 14, 175.0, -27.0, 0.08),
		]),
	]
