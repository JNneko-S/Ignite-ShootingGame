extends Node
class_name BossPhaseController
const _ImpactFrame := preload("res://Component/Effect/impact_frame.gd")
## ボスのHPを見て、段階(BossPhase)を切り替える。
##
## 置き方は2通り:
##   ・ボスのシーンに、このノードを置いて Phases を設定する(おすすめ)。
##     砲口ごとの弾幕は、各 EnemyShooter の Phases に入れる
##   ・ステージの SpawnEvent の Phases を設定すると、StageRunner が自動で付ける(シーンに置いていないとき)
##
## 段階が変わると: 画面の敵弾を消し(Clear Bullets)、各砲口を その段階の弾幕に切り替え、ボスが光ってから その段階の色になる。
## 砲口の弾幕: EnemyShooter に Phases があれば、その段階のもの。なければ BossPhase の Patterns(全ての砲口に同じもの)

signal phase_started(index : int)

## 段階。HPの多い順(第一形態が最初、Hp Ratio 1.0)に並べる
@export var phases : Array[BossPhase] = []
## false なら、段階が変わっても砲口の弾幕を切り替えない(ボスのステートが、今の段階を見て撃たせるとき)
@export var switch_shooters : bool = true

@export_group("援護を呼び続ける")
## 0 より大きければ、その段階の呼び寄せが済んだあと、援護(Summons で出したもの)がいなくなってから、この秒数たったら、
## 今の段階の Summons から順に1つずつ、左右交互に、ボスのすぐ隣の線路へ呼ぶ(援護を倒し続ける戦いにする)
@export var resummon_delay : float = 0.0
## 呼ぶ前に、入ってくる線路に予告を出す時間(秒)
@export var resummon_warning : float = 1.4
## 援護のグループ(StageRunner が付ける「stage_ + タグ」)
@export var support_group : StringName = &"stage_support"
## 援護を出す線路は、ボスや他の列車から、この距離(px)以上はなれたところにする(列車どうしが重ならないように)
@export var support_min_gap : float = 340.0

var _hp : HPComponent
var _index : int = 0
## 呼び寄せ(Summons)が済んだ段階
var _summoned : Dictionary = {}
## 呼び寄せの演出の途中か(呼び続けるのを待たせる)
var _summoning : bool = false
## 最後に援護を呼んだ画面(0 = 左、2 = 右)。次は反対側へ呼ぶ
var _last_lane : int = 2
## 呼び続けるときに、次に使う Summons の番号
var _resummon_index : int = 0
## 段階の呼び寄せ(演出つき)をするたびに増える
var _summon_serial : int = 0
## 攻撃の合間に雑魚を呼ぶ(Summon Between Attacks): 撃ち終えた主砲の弾幕の数・次に呼ぶ Summons の番号・雑魚を待っているか
var _attacks_done : int = 0
var _interlude_index : int = 0
var _in_interlude : bool = false
var _main_shooter : EnemyShooter

func _ready() -> void:
	if _hp == null:
		var boss := get_parent()
		if boss:
			_hp = boss.get_node_or_null("HPComponent") as HPComponent
		if _hp:
			_hp.hp_changed.connect(_on_hp_changed)
	if resummon_delay > 0.0 and not Engine.is_editor_hint():
		_resummon_loop.call_deferred()
	if not Engine.is_editor_hint():
		_first_summon.call_deferred()
		_connect_main_shooter.call_deferred()

## StageRunner が SpawnEvent の Phases から付けるときに使う(ツリーに入る前に呼ぶ)
func setup(hp : HPComponent, boss_phases : Array[BossPhase]) -> void:
	_hp = hp
	phases = boss_phases
	_hp.hp_changed.connect(_on_hp_changed)

## 最初の段階の弾幕を、砲口に入れる(敵がツリーに入る前に呼ぶと、そのまま撃ち始める)。
## Phases を持つ砲口は、自分で第一形態の弾幕を使うので、何もしない
func apply_first(enemy : Node) -> void:
	if phases.is_empty():
		return
	for shooter in _shooters(enemy):
		if not shooter.has_phases():
			shooter.patterns = phases[0].patterns

## 今の段階(0 = 第一形態)
func current_phase() -> int:
	return _index

func _on_hp_changed() -> void:
	if _hp.max_hp <= 0:
		return
	if counter_spell_active():
		return # カウンター大技のあいだは、次の形態へ移らない(終わったら CounterSpell が確かめ直す)
	var ratio := float(_hp.hp) / _hp.max_hp
	# HPが一気に減ったときは、飛ばした段階も含めて、当てはまる最後の段階まで進める
	var next := _index
	while next + 1 < phases.size() and ratio <= phases[next + 1].hp_ratio:
		next += 1
	if next != _index and _hp.hp > 0:
		_start_phase(next)
	_check_summon(ratio)

func _start_phase(index : int) -> void:
	_end_opening()
	_index = index
	_attacks_done = 0
	_interlude_index = 0
	if _in_interlude:
		_in_interlude = false
		_set_boss_silent(false) # 雑魚を待っているあいだに段階が変わった: 新しい段階の攻撃から始める
	var phase := phases[index]
	if index > 0 and get_parent() is Node2D:
		# 形態移行の決定打：0.14秒の斜め白黒斬撃インパクト＋ズームパンチ!
		_ImpactFrame.play(get_tree(), (get_parent() as Node2D).global_position, _ImpactFrame.Style.COUNTER_BREAK)
	if phase.clear_bullets:
		# ボスから近い弾ほど先に、光ってはじけて消える(点にはならない)
		EnemyBullet.vanish_all(get_tree(), (get_parent() as Node2D).global_position, 0.35, true)
	var boss := get_parent()
	for shooter in (_shooters(boss) if switch_shooters else []):
		if shooter.has_phases():
			shooter.set_phase(index)
		else:
			shooter.set_patterns(phase.patterns)
	# 白く光ってから、この段階の色になる
	var tween := create_tween()
	tween.tween_property(boss, "modulate", Color(2.0, 2.0, 2.0), 0.08)
	tween.tween_property(boss, "modulate", phase.boss_modulate, 0.4)
	phase_started.emit(index)
	if phase.opening:
		_play_opening(phase)
	if _hp and _hp.max_hp > 0:
		_check_summon(float(_hp.hp) / _hp.max_hp)

var _opening : Node

## 段階に入った直後の演出攻撃。そのあいだ、ボスは撃たない
func _play_opening(phase : BossPhase) -> void:
	_set_boss_silent(true)
	_opening = phase.opening.new()
	_opening.set("boss", get_parent())
	_opening.connect("finished", _end_opening)
	get_tree().current_scene.add_child(_opening)

func _end_opening() -> void:
	if _opening == null:
		return
	if is_instance_valid(_opening):
		_opening.call("cancel")
	_opening = null
	_set_boss_silent(false)

## 戦いが始まったら(列車のボスなら、入ってきて止まったら)、最初の段階の呼び寄せを確かめる。
## 呼び寄せは HP が変わったときにも確かめるが、Summon Hp Ratio が 1.0 のときは、ダメージを受ける前に呼ぶため
func _first_summon() -> void:
	var mover : TrainBossMover = null
	for child in get_parent().get_children():
		if child is TrainBossMover:
			mover = child
	var waited := 0.0
	while mover and is_instance_valid(mover) and not mover.entered and waited < 15.0:
		await get_tree().create_timer(0.2, false).timeout
		waited += 0.2
	if not is_inside_tree() or _hp == null or _hp.hp <= 0 or _hp.max_hp <= 0:
		return
	_check_summon(float(_hp.hp) / _hp.max_hp)

## 今の段階の呼び寄せ: HPの割合が Summon Hp Ratio 以下になったら、1回だけ出す
func _check_summon(ratio : float) -> void:
	if phases.is_empty() or _summoned.has(_index) or _hp.hp <= 0:
		return
	var phase := phases[_index]
	if phase.summon_between_attacks:
		return # 攻撃の合間に呼ぶ段階は、HPでは呼ばない
	if phase.summons_for_difficulty().is_empty() or ratio > phase.summon_hp_ratio:
		return
	_summoned[_index] = true
	_summon(phase)

func _summon(phase : BossPhase) -> void:
	_summon_serial += 1 # 呼び続けている途中の援護は、取りやめる(段階の援護と重ならないように)
	_summoning = true
	await _summon_inner(phase)
	_summoning = false

func _summon_inner(phase : BossPhase) -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner == null:
		return
	# まだ前の援護が残っていたら、先に急いで走り去らせて、いなくなってから次の援護を呼ぶ(重ならないように)
	var old : Array = []
	for node in get_tree().get_nodes_in_group("stage_support"):
		for child in node.get_children():
			if child is TrainBossMover:
				old.append(node)
				child.leave_now(1400.0)
	if not old.is_empty():
		EnemyShooter.hold_fire(4.0)
		var waited := 0.0
		while waited < 4.0 and old.any(func(n) -> bool: return is_instance_valid(n)):
			await get_tree().create_timer(0.1, false).timeout
			waited += 0.1
		if not is_inside_tree() or _hp.hp <= 0:
			return
	var entries : Array = []
	for event in phase.summons_for_difficulty():
		if event == null:
			continue
		for i in event.unit_count():
			entries.append([event.unit_time(i), event, i])
	entries.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	var camera := StageCamera.of(self)
	if phase.summon_look_lane >= 0 and camera:
		await _summon_with_cut_in(runner, camera, entries)
		return
	var elapsed := 0.0
	for entry in entries:
		var wait : float = entry[0] - elapsed
		if wait > 0.0:
			await get_tree().create_timer(wait, false).timeout
			elapsed = entry[0]
		if not is_inside_tree() or _hp.hp <= 0:
			return
		entry[1].execute(runner, entry[2])

## 割り込みの演出: 画面の弾を消して敵は撃たず、自機はその場に止めて、カメラだけを援護の来る画面へ向ける。
## 援護が何両もいれば、1両ずつ: その画面へ向く → 汽笛を鳴らして突っ込んでくる → 止まって汽笛が鳴り終わったら、すぐ次の画面へ。
## 最後の援護の汽笛が鳴り終わったら、すぐ元の位置へ戻って、戦闘に戻る
func _summon_with_cut_in(runner : StageRunner, camera : StageCamera, entries : Array) -> void:
	var boss := get_parent() as Node2D
	var player := camera._get_player() as Player
	var ground := RailGround.of(self)
	EnemyBullet.vanish_all(get_tree(), boss.global_position if boss else camera.global_position, 0.35, true)
	# 演出のあいだは自機が動けず、カメラも離れるので、出ているアイテムを先に全部回収する
	var score_system := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score_system:
		score_system.collect_everything()
	camera.begin_focus()
	# ボスが位置を移る途中(最後の段階で中央へ)なら、走り去り終わるまで待つ(援護と重ならないように)
	var boss_mover : TrainBossMover = null
	for child in get_parent().get_children():
		if child is TrainBossMover:
			boss_mover = child
	var waited := 0.0
	while boss_mover and boss_mover.is_relocating() and waited < 8.0:
		_keep_safe(player, 2.0)
		await get_tree().create_timer(0.1, false).timeout
		waited += 0.1
	var taken : Array[int] = []
	for entry in entries:
		if not is_inside_tree() or _hp.hp <= 0:
			break
		var event : StageEvent = entry[1]
		_keep_safe(player, 3.0) # カメラが向くまで(このあとは 0.1 秒ごとに延ばす。長くすると、演出のあとも撃たなくなる)
		var lane : int = event.camera_lane if "camera_lane" in event and event.camera_lane >= 0 else 1
		# ボスのすぐ隣の線路に呼ぶ(左の画面の援護は左隣、右は右隣を先に探す。空いていなければ反対側)
		var spot := _support_span(ground, lane, taken)
		_last_lane = lane
		var look_x := camera.lane_x(lane)
		if spot >= 0 and ground:
			taken.append(spot)
			runner.span_override = spot
			look_x = ground.span_x(spot)
		await camera.focus_to(look_x)
		if not is_inside_tree():
			return
		var before := get_tree().get_nodes_in_group("stage_support")
		event.execute(runner, entry[2])
		runner.span_override = -1
		# 出てきた援護が突っ込んで止まり、汽笛(ファーン)が鳴り終わるまで見せる
		await get_tree().process_frame
		if not is_inside_tree():
			return
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		var mover : TrainBossMover = null
		for node in get_tree().get_nodes_in_group("stage_support"):
			if not before.has(node):
				for child in node.get_children():
					if child is TrainBossMover:
						mover = child
		var shown := 0.0
		while mover and is_instance_valid(mover) and shown < 12.0:
			if mover.entered and mover.horn_remaining() <= 0.0:
				break
			_keep_safe(player, 2.0)
			await get_tree().create_timer(0.1, false).timeout
			shown += 0.1
	_keep_safe(player, 2.0)
	await camera.end_focus()

# ---------------------------------------------------------------- 攻撃の合間に雑魚を呼ぶ

## 主砲(順番に撃つ弾幕を持つ、いちばん上の砲口)の、弾幕を1つ撃ち終えた合図をつなぐ
func _connect_main_shooter() -> void:
	var boss := get_parent()
	if boss == null:
		return
	var named := boss.get_node_or_null("EnemyShooterComponent") as EnemyShooter
	_main_shooter = named
	if _main_shooter == null:
		for shooter in _shooters(boss):
			_main_shooter = shooter
			break
	if _main_shooter:
		_main_shooter.sequence_step_finished.connect(_on_attack_finished)

func _on_attack_finished(_pattern : ShotPattern) -> void:
	if phases.is_empty() or _in_interlude or _hp == null or _hp.hp <= 0 or counter_spell_active():
		return
	var phase := phases[_index]
	if not phase.summon_between_attacks or phase.summons_for_difficulty().is_empty():
		return
	_attacks_done += 1
	if _attacks_done >= maxi(phase.attacks_per_summon, 1):
		_attacks_done = 0
		_interlude(phase)

## 撃つのをやめて、雑魚を1組呼び、いなくなるまで待ってから、攻撃に戻る
func _interlude(phase : BossPhase) -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	var events : Array = phase.summons_for_difficulty().filter(func(e) -> bool: return e != null)
	if runner == null or events.is_empty():
		return
	var index := _index
	_in_interlude = true
	_set_boss_silent(true)
	# 残っている弾が抜けるのを、少しだけ待つ(雑魚と弾幕を重ねない)
	var waited := 0.0
	while waited < 2.5 and BulletServerHost.count_in(get_tree()) > 12:
		await get_tree().create_timer(0.1, false).timeout
		waited += 0.1
		if not _interlude_alive(index):
			return
	var event : StageEvent = events[_interlude_index % events.size()]
	_interlude_index += 1
	# 呼んだ雑魚を覚える(出てきた Enemy を、ツリーに入った順に拾う)
	var spawned : Array[Node] = []
	var on_added := func(node : Node) -> void:
		if node is Enemy and node != get_parent():
			spawned.append(node)
	get_tree().node_added.connect(on_added)
	var start := event.time
	var elapsed := 0.0
	var units := event.unit_count()
	for i in units:
		var wait := (event.unit_time(i) - start) - elapsed
		if wait > 0.0:
			await get_tree().create_timer(wait, false).timeout
			elapsed += wait
		if not _interlude_alive(index):
			get_tree().node_added.disconnect(on_added)
			return
		event.execute(runner, i)
	await get_tree().process_frame
	if get_tree().node_added.is_connected(on_added):
		get_tree().node_added.disconnect(on_added)
	# 雑魚がいなくなるまで(最大 Summon Wait Max 秒)待つ
	waited = 0.0
	while waited < phase.summon_wait_max:
		await get_tree().create_timer(0.2, false).timeout
		waited += 0.2
		if not _interlude_alive(index):
			return
		if not spawned.any(func(n) -> bool: return is_instance_valid(n) and not n.is_queued_for_deletion()):
			break
	await get_tree().create_timer(0.8, false).timeout
	if not _interlude_alive(index):
		return
	_in_interlude = false
	_set_boss_silent(false)

## 段階が同じで、ボスが生きていて、まだ雑魚を待っているか
func _interlude_alive(index : int) -> bool:
	if counter_spell_active():
		_in_interlude = false # カウンター大技が始まった: 雑魚の待ちはやめる(大技が終わったら、攻撃に戻す)
		return false
	return is_inside_tree() and _in_interlude and index == _index and _hp and _hp.hp > 0

## ボスがカウンター大技(CounterSpell)のあいだか
func counter_spell_active() -> bool:
	var boss := get_parent()
	return boss != null and boss.get_meta(&"counter_spell", false)

## カウンター大技が終わったとき(CounterSpell が呼ぶ): 今のHPに合う形態にして、攻撃に戻す
func resume_after_counter_spell() -> void:
	_in_interlude = false
	_set_boss_silent(false)
	if _hp and _hp.max_hp > 0:
		_on_hp_changed()

## ボスの全ての砲口を、黙らせる(true)・今の段階の攻撃を最初から撃ち直させる(false)
func _set_boss_silent(silent : bool) -> void:
	for shooter in _shooters(get_parent()):
		if silent:
			shooter.suppressed = true
			shooter.stop()
		else:
			shooter.suppressed = false
			if not switch_shooters:
				continue
			if shooter.has_phases():
				shooter.set_phase(_index, true) # 雑魚の前に撃ち終えた弾幕の、続きから
			elif not phases.is_empty():
				shooter.set_patterns(phases[_index].patterns, [], true)
	for node in get_parent().find_children("*", "", true, false):
		if node is BeamShooter:
			(node as BeamShooter).set_silenced(silent)

# ---------------------------------------------------------------- 援護を呼び続ける

## 援護がいなくなったら、Resummon Delay 秒たってから、次の援護を反対側に呼ぶ
func _resummon_loop() -> void:
	var empty := 0.0
	var step := 0.25
	while is_inside_tree() and _hp and _hp.hp > 0:
		await get_tree().create_timer(step, false).timeout
		if not is_inside_tree() or _hp.hp <= 0:
			return
		if _summoning or not _summoned.has(_index) or _supports_alive():
			empty = 0.0
			continue
		empty += step
		if empty >= resummon_delay:
			empty = 0.0
			await _resummon()

func _supports_alive() -> bool:
	for node in get_tree().get_nodes_in_group(support_group):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			return true
	return false

## 今の段階の Summons から1つ、前の援護と反対側の、ボスのすぐ隣の線路に呼ぶ(呼ぶ前に、その線路に予告を出す)
func _resummon() -> void:
	if phases.is_empty():
		return
	var events : Array = phases[_index].summons_for_difficulty().filter(func(e) -> bool: return e != null)
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	var ground := RailGround.of(self)
	if events.is_empty() or runner == null or ground == null:
		return
	var event : StageEvent = events[_resummon_index % events.size()]
	_resummon_index += 1
	var lane := 0 if _last_lane >= 2 else 2
	var spot := _support_span(ground, lane, [])
	if spot < 0:
		return
	# 空いていなくて反対側になったときも、実際に呼んだ側を覚えておく
	_last_lane = 0 if ground.span_x(spot) < (get_parent() as Node2D).global_position.x else 2
	var serial := _summon_serial
	if resummon_warning > 0.0:
		LaneWarning.spawn(get_parent(), ground.span_x(spot), 140.0, true, resummon_warning)
		await get_tree().create_timer(resummon_warning, false).timeout
	if is_inside_tree() and _hp.hp > 0 and serial == _summon_serial and not _summoning:
		runner.span_override = spot
		event.execute(runner, 0)
		runner.span_override = -1

## 援護を出す位置(Span): ボスのすぐ隣で、空いているところ。lane が左(0)なら左隣、右(2)なら右隣を先に探す
func _support_span(ground : RailGround, lane : int, taken : Array[int]) -> int:
	if ground == null:
		return -1
	var boss_span := -1
	for child in get_parent().get_children():
		if child is TrainBossMover:
			boss_span = child.target_span()
	if boss_span < 0:
		return -1
	var busy := TrainBossMover.occupied_spans(get_tree())
	busy.append_array(taken)
	var side := -1 if lane <= 1 else 1
	for offset in [side, -side, side * 2, -side * 2]:
		var s : int = boss_span + offset
		if s < 0 or s >= ground.span_count() or busy.has(s):
			continue
		# ボスや他の列車と近すぎる(重なる)位置は使わない
		var near := false
		for other in busy + [boss_span]:
			if absf(ground.span_x(s) - ground.span_x(other)) < support_min_gap:
				near = true
		if not near:
			return s
	return -1

## 演出のあいだ、敵は撃たず、自機は当たらない
func _keep_safe(player : Player, seconds : float) -> void:
	EnemyShooter.hold_fire(seconds)
	if is_instance_valid(player):
		player.start_invincibility(seconds)

func _shooters(enemy : Node) -> Array[EnemyShooter]:
	var result : Array[EnemyShooter] = []
	for node in enemy.find_children("*", "", true, false):
		if node is EnemyShooter:
			result.append(node)
	return result
