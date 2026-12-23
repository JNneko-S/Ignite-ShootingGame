extends Node
## プラクティスのミッションを、ステージの中で進める(GameManager が、プラクティス中だけ置く)。
##   道中        … 区間の終わり(End Time)まで生き残れば成功
##   ボスの攻撃  … ボスは削れず倒れず、選んだ形態の行動を本番どおりにまるごと行う。登場が済んでから、選んだ秒数(標準 SURVIVE_TIME 秒)生き残れば成功。
##                 耐久(秒数 0)は、やられるまで続け、生き残った秒数を記録する(SURVIVE_TIME 秒以上ならクリア)
##   カウンター大技 … すぐ大技を始め、大技が終わるまで生き残れば成功
##   Union       … ステージの最後に、裏ボス Union を呼び出して、同じように戦う
##   Union モード(full) … タイトルの UNION から。Union を本番どおりに、倒れるまで戦う(子機は最大、イグナイトは選んだレベル)。
##                 倒せば UNION DOWN、やられたら FAILED。終わるとタイトルへ戻る
## 残機が尽きたら失敗。成功・失敗のあと、結果を見せて、プラクティスの一覧に戻る

const _Run := preload("res://Component/Practice/practice_run.gd")
const _Records := preload("res://Component/Practice/practice_records.gd")
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
const _ENTRANCE_BLAST := preload("res://Component/Boss/entrance_blast.gd")

## ボスの攻撃を、何秒生き残れば成功か(標準。始める前の設定で変えられる)
const SURVIVE_TIME := 20.0
const _Rating := preload("res://Component/Practice/practice_rating.gd")

var _mission : Dictionary
var _gm : GameManager
var _runner : StageRunner
var _done : bool = false
## 始めたときの総合レート(結果で、上がった分を見せる)
var _rate_before : float = 0.0
## 数えはじめる準備ができた(攻撃を撃ちはじめた)。登場の演出が終わったら、数えはじめる
var _armed : bool = false
## 数えている(攻撃が始まってから)。_elapsed は生き残った秒数、_goal は成功までの秒数(0 なら耐久)
var _counting : bool = false
var _elapsed : float = 0.0
var _goal : float = SURVIVE_TIME
var _boss : Enemy
var _hud : Label
## 形態に入ったときの HP(ダメージが積もって次の形態へ移らないように、ここへ戻す)
var _phase_hp : int = 0
## 部位が全部壊れてからの秒数と、直すまでの秒数
var _parts_gone : float = 0.0
const PARTS_REVIVE_DELAY := 2.0

func _ready() -> void:
	_mission = _Run.mission
	_gm = get_parent() as GameManager
	_runner = _gm.get_node_or_null("StageRunner") as StageRunner if _gm else null
	if _gm == null or _runner == null:
		return
	_gm.game_over_handler = _on_failed
	_rate_before = _Rating.overall()
	_setup_player.call_deferred()
	_make_hud()
	var kind : String = _mission.get("kind", "")
	if kind != "zako":
		_runner.practice_event_filter = _allow_event # ボスのほかの敵は出さない
		_runner.boss_spawned.connect(_on_boss_spawned)
	if kind == "union":
		_spawn_union()

## タイトルの UNION モードか(Union を倒れるまで戦う)
func _full() -> bool:
	return bool(_mission.get("full", false))

func _setup_player() -> void:
	var player := _gm.player
	if not is_instance_valid(player):
		return
	if _full():
		# Union モード: 残機はふつうのまま、子機は最大、イグナイトは選んだレベルから(やられて戻っても、そのレベル)
		while player.add_option():
			pass
		_gm.ignite.start_level = clampi(int(_mission.get("ignite_level", 0)), IgniteGauge.MIN_LEVEL, IgniteGauge.MAX_LEVEL)
		_gm.ignite.reset_to_start()
		return
	player.lives = _Run.lives
	player.lives_changed.emit(player.lives)
	if _Run.plus:
		player.ignite_locked = true

func _physics_process(delta : float) -> void:
	if _done:
		return
	if _full():
		return # Union モード: 秒数では終わらない(倒すか、やられるまで)
	if _Run.plus and is_instance_valid(_gm.player):
		_gm.player.ignite_locked = true # プラクティス+: イグナイトなし
	var kind : String = _mission.get("kind", "")
	if kind != "zako":
		_hold_phase(delta)
	if kind == "zako":
		var left : float = float(_mission["end_time"]) - _runner.stage_time
		_hud.text = "道中  あと %.1f 秒" % maxf(left, 0.0)
		if left <= 0.0:
			_succeed()
	elif _armed and not _counting:
		_hud.text = "登場中"
		if _entrance_over():
			_counting = true # 登場の演出が終わってから数える
			_elapsed = 0.0
			_goal = _Run.duration if _Run.has_duration(_mission) else SURVIVE_TIME
	elif _counting:
		_elapsed += delta
		if _goal <= 0.0:
			var best := _Records.best_time(str(_mission["key"]))
			_hud.text = "耐久  %s%s" % [_clock(_elapsed), ("    BEST %s" % _clock(best)) if best > 0.0 else ""]
		else:
			var left := maxf(_goal - _elapsed, 0.0)
			_hud.text = "生き残れ  あと %s" % (("%.1f 秒" % left) if left < 60.0 else _clock(left))
			if _elapsed >= _goal:
				_succeed()

## 秒数を「1:23.4」の形に
static func _clock(seconds : float) -> String:
	return "%d:%04.1f" % [int(seconds) / 60, fmod(seconds, 60.0)]

# ---------------------------------------------------------------- ボス

## ボスのミッションで、タイムラインのイベントを実行するか: 練習するボスを出すイベントと、
## 背景・スクロール・カメラ・合図(WARNING や曲)だけを通す。ほかの敵・列車・倒した数を待つイベントは飛ばす
func _allow_event(event : StageEvent) -> bool:
	if str(_mission.get("kind", "")) == "union":
		return false # Union は、空の上で(タイムラインは使わない)
	if event is SpawnEvent:
		var spawn := event as SpawnEvent
		return spawn.enemy_scene != null and spawn.enemy_scene.resource_path == str(_mission.get("boss_scene", "")) 			and absf(spawn.time - float(_mission.get("boss_time", spawn.time))) < 0.05
	if event is TrainEvent or event is WaitKillsEvent:
		return false
	return true

func _on_boss_spawned(enemy : Enemy, _boss_name : String, _t : Array[float]) -> void:
	if _done or _boss != null or enemy.scene_file_path != str(_mission.get("boss_scene", "")):
		return
	_boss = enemy
	if _full():
		enemy.died.connect(func(_e : Enemy) -> void: _succeed(), CONNECT_ONE_SHOT)
		_hud.text = ""
		return
	if _mission.has("spell") and _mission["spell"] != "":
		_start_spell.call_deferred()
		return
	var hp := enemy.get_node_or_null("HPComponent") as HPComponent
	if hp:
		hp.damage_lock = true # 削れない(ダメージは 1 だけ入る)
		hp.hp_floor = 1 # 倒れない(列車の砲台を全部壊しても、ミッションは秒数で終わる)
	for spell in _Catalog.spells_of(enemy):
		spell.queue_free() # 攻撃の練習では、カウンター大技は出さない
	_enter_phase()

## 選んだ形態にする。本番と同じく、HP をその形態の境目まで減らして、ボス自身に形態を移らせる
## (砲口の弾幕だけでなく、列車が中央へ移る・部位が直る・援護を呼ぶなどの、形態ごとの行動も本番どおりになる)
func _enter_phase() -> void:
	# ボスの部品(列車の動き・部位・段階の管理)が、段階の合図をつなぎ終えるのを待つ(先に移ると、合図を受け取れない)
	for i in 4:
		await get_tree().physics_frame
	if _done or not is_instance_valid(_boss):
		return
	var phase := int(_mission.get("phase", 0))
	# 列車のボスは、入ってきて止まってから形態を移す(本番も、戦いの途中で移る。入ってくる途中で移ると、
	# 形態の始めの演出(援護を呼ぶカメラの切り替えなど)が、入ってくる動きと重なって、長いあいだ撃たなくなる)
	if phase > 0:
		var early := _controller()
		if early:
			for i in phase:
				early._summoned[i] = true # 前の形態の援護は呼ばない(本番では、もう済んでいる)
		var waited := 0.0
		while waited < 15.0 and is_instance_valid(_boss) and not _done and _boss.get_children().any(
				func(c) -> bool: return c is TrainBossMover and not c.entered):
			await get_tree().create_timer(0.1, false).timeout
			waited += 0.1
		if _done or not is_instance_valid(_boss):
			return
	var controller := _controller()
	var hp := _boss.get_node_or_null("HPComponent") as HPComponent
	if phase > 0:
		if controller and phase < controller.phases.size():
			if hp and hp.max_hp > 0:
				hp.hp = clampi(floori(hp.max_hp * controller.phases[phase].hp_ratio), 1, hp.max_hp)
			if controller.current_phase() != phase:
				controller._start_phase(phase)
		else:
			var main := _Catalog.main_shooter(_boss)
			if main and main.has_phases():
				main.set_phase(phase)
	if hp:
		_phase_hp = hp.hp
	_armed = true

func _controller() -> BossPhaseController:
	if not is_instance_valid(_boss):
		return null
	for child in _boss.get_children():
		if child is BossPhaseController:
			return child
	return null

## 形態のミッションのあいだ、ボスを選んだ形態のままにする:
##   ・ダメージ(1 ずつ)が積もって次の形態の境目に近づいたら、HP を戻す
##   ・部位(列車の砲台など)が全部壊れたら、少し待って直す(本番なら倒れるところ。耐久を続けられるように)
func _hold_phase(delta : float) -> void:
	if _full() or not is_instance_valid(_boss) or _mission.has("spell") and str(_mission["spell"]) != "":
		return
	var hp := _boss.get_node_or_null("HPComponent") as HPComponent
	var controller := _controller()
	var phase := int(_mission.get("phase", 0))
	if hp and controller and _phase_hp > 0 and phase + 1 < controller.phases.size() and hp.max_hp > 0:
		if float(hp.hp) / hp.max_hp <= controller.phases[phase + 1].hp_ratio + 0.02:
			hp.hp = _phase_hp
	var defeat := PartsDefeat.of(_boss)
	if defeat == null:
		return
	var alive := false
	for part in defeat.parts:
		if is_instance_valid(part) and not part.is_destroyed() and part.is_breakable():
			alive = true
			break
	if alive:
		_parts_gone = 0.0
		return
	_parts_gone += delta
	if _parts_gone >= PARTS_REVIVE_DELAY:
		_parts_gone = 0.0
		defeat._revive_all()

## ボスの登場の演出が終わったか: 撃つのを止める演出(ラスボスの目覚め・入場の爆発・列車の走り込み)と、
## 画面に入って光る演出が、どれも済んでいる
func _entrance_over() -> bool:
	if not is_instance_valid(_boss):
		return true
	if EnemyShooter.is_holding_fire() or TrainBossMover.holds_fire(_boss):
		return false
	for child in _boss.get_children():
		if child is BossEntranceFx and not child._done:
			return false
		if (child.get_script() == _ENTRANCE_BLAST or child is TankRushEntry) and child.holding:
			return false
	return true

func _on_main_pattern(_p : ShotPattern) -> void:
	if not _done:
		_armed = true

## カウンター大技を、すぐ始める(倒れる直前の大技も、終わってもボスが倒れないようにする)
func _start_spell() -> void:
	# 登場の演出が終わるまで待つ(大技の時間に、登場を入れない)
	var waited := 0.0
	while waited < 12.0 and is_instance_valid(_boss) and not _done and not _entrance_over():
		await get_tree().create_timer(0.1, false).timeout
		waited += 0.1
	_hud.text = ""
	await get_tree().create_timer(0.5, false).timeout
	if _done or not is_instance_valid(_boss):
		return
	for spell in _Catalog.spells_of(_boss):
		if String(spell.name) == str(_mission["spell"]):
			spell.lethal = false
			var hp := _boss.get_node_or_null("HPComponent") as HPComponent
			if hp:
				hp.hp_floor = 0
			spell.finished.connect(_succeed, CONNECT_ONE_SHOT)
			spell._start()
			_hud.text = "大技を生き残れ"
			if _Run.cut_time > 0.0:
				# 大技の長さより短く選んだ: その秒数で終わる(クリアにはならない)
				_counting = true
				_elapsed = 0.0
				_goal = _Run.cut_time
			return
		else:
			spell.queue_free()
	_armed = true

## 裏ボス Union を、ステージの上の真ん中に呼び出す
func _spawn_union() -> void:
	# 本番と同じ場所: 脱出したあとの、暗く禍々しい雲の空(曲も Union 戦のもの)
	var sequence : Node = null
	for node in get_tree().current_scene.find_children("*", "", true, false):
		if node.has_method("practice_union_backdrop"):
			node.practice_union_backdrop()
			sequence = node
			break
	await get_tree().create_timer(1.0, false).timeout
	# Union モード: 黒い波動が左・右・真ん中に広がり、画面の上で大きく広がってから現れる
	var entrance := _full() and sequence != null and sequence.has_method("union_mode_entrance")
	if entrance:
		var area := CameraView.visible_rect(get_tree().current_scene as CanvasItem)
		await sequence.union_mode_entrance(Vector2(area.get_center().x, area.position.y + area.size.y * 0.24))
	var packed := load(str(_mission["boss_scene"])) as PackedScene
	if packed == null:
		return
	var event := SpawnEvent.new()
	event.enemy_scene = packed
	event.is_boss = true
	event.boss_name = "UNION"
	event.boss_phase_thresholds = [0.66, 0.33]
	event.tag = "union"
	_runner.spawn(event, 0)
	if not is_instance_valid(_boss):
		return
	for child in _boss.get_children():
		if child is BossEntranceFx:
			child.queue_free()
	var view := CameraView.visible_rect(_boss)
	var home := Vector2(view.get_center().x, view.position.y + view.size.y * 0.24)
	_boss.global_position = home
	var ub := _boss.get_node_or_null("UnionBoss")
	if entrance:
		# 波動の中から、にじみ出るように現れる
		_boss.modulate.a = 0.0
		var appear := _boss.create_tween()
		appear.tween_property(_boss, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		await get_tree().create_timer(0.9, false).timeout
	else:
		await get_tree().create_timer(0.5, false).timeout
	if ub and is_instance_valid(_boss):
		ub.begin_fight(home)
		if not (_mission.has("spell") and _mission["spell"] != "") and not _full():
			var hp := _boss.get_node_or_null("HPComponent") as HPComponent
			if hp:
				hp.damage_lock = true

# ---------------------------------------------------------------- 結果

func _succeed() -> void:
	if _done:
		return
	_done = true
	if _full():
		_finish("UNION DOWN", Color(0.85, 0.55, 1.0), "%s  IGNITE Lv%d" % [str(_mission.get("title", "")), int(_mission.get("ignite_level", 0))])
		return
	if _Run.cut_time > 0.0:
		# 決まった時間より短い秒数で終えた: 練習にはなるが、クリアにはしない
		_finish("TIME UP", Color(0.75, 0.8, 0.9), "%s 生存(固定より短いので、クリアにはなりません)" % _Run.duration_text(_Run.cut_time))
		return
	var kind := _clear_kind()
	_record_clear(kind)
	var text : String = {"clear": "MISSION CLEAR", "plus": "PRACTICE+ CLEAR", "assist": "ASSIST CLEAR"}[kind]
	var color : Color = {"clear": Color(1.0, 0.95, 0.7), "plus": Color(1.0, 0.25, 0.2), "assist": Color(0.4, 1.0, 0.5)}[kind]
	var sub := ""
	if _counting and _goal > SURVIVE_TIME:
		sub = "%s 生存" % _Run.duration_text(_goal)
		if _Records.set_best_time(str(_mission["key"]), _goal):
			sub += "    NEW RECORD"
	_finish(text, color, sub)

func _clear_kind() -> String:
	if _Run.lives > 0:
		return _Records.CLEAR_ASSIST
	if _Run.plus:
		return _Records.CLEAR_PLUS
	return _Records.CLEAR_NORMAL

func _record_clear(kind : String) -> void:
	_Records.set_clear(str(_mission["key"]), kind)

func _on_failed() -> void:
	if _done:
		return
	_done = true
	if _full():
		_finish("FAILED", Color(0.7, 0.7, 0.8))
		return
	if _counting and _elapsed > 0.0 and _Run.cut_time <= 0.0:
		# 生き残った秒数を記録する。耐久で標準の秒数を超えていれば、クリアにもなる
		var key := str(_mission["key"])
		var record := _Records.set_best_time(key, _elapsed)
		var sub := "%s 生存%s" % [_clock(_elapsed), "    NEW RECORD" if record else ""]
		if _goal <= 0.0 and _elapsed >= SURVIVE_TIME:
			_record_clear(_clear_kind())
			_finish("ENDURANCE", Color(1.0, 0.75, 0.3), sub)
			return
		_finish("FAILED", Color(0.7, 0.7, 0.8), sub)
		return
	_finish("FAILED", Color(0.7, 0.7, 0.8))

func _finish(text : String, color : Color, sub : String = "") -> void:
	var lines : Array[String] = []
	if sub != "":
		lines.append(sub)
	var rate_after := _Rating.overall()
	if rate_after > _rate_before + 0.001:
		lines.append("RATE  %.2f → %.2f" % [_rate_before, rate_after])
	var tree := get_tree()
	EnemyShooter.hold_fire(30.0)
	BulletServerHost.hatch_all_in(tree)
	tree.call_group("enemy_bullet", "vanish", 0.2)
	if is_instance_valid(_gm.player):
		_gm.player.start_invincibility(10.0)
	var layer := CanvasLayer.new()
	layer.layer = 95
	add_child(layer)
	var label := Label.new()
	label.text = text
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	label.add_theme_constant_override("outline_size", 8)
	layer.add_child(label)
	label.modulate.a = 0.0
	create_tween().tween_property(label, "modulate:a", 1.0, 0.25)
	if not lines.is_empty():
		# 生き残った秒数・総合レートの上がり方は、小さく下に
		label.offset_top = -24.0
		label.offset_bottom = -24.0
		var detail := Label.new()
		detail.text = "\n".join(lines)
		detail.set_anchors_preset(Control.PRESET_FULL_RECT)
		detail.offset_top = 40.0
		detail.offset_bottom = 40.0
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		detail.add_theme_font_size_override("font_size", 13)
		detail.add_theme_color_override("font_color", Color(1, 1, 1))
		detail.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
		detail.add_theme_constant_override("outline_size", 5)
		layer.add_child(detail)
		detail.modulate.a = 0.0
		create_tween().tween_property(detail, "modulate:a", 1.0, 0.25).set_delay(0.2)
	await tree.create_timer(2.6, true, false, true).timeout
	_Run.finish(tree)

## 画面の上に、ミッションの名前と残り時間を出す
func _make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var title := Label.new()
	title.text = str(_mission.get("title", "")) if _full() else "PRACTICE%s  %s" % ["+" if _Run.plus else "", _mission.get("title", "")]
	title.position = Vector2(8, 96)
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3) if _Run.plus else Color(1.0, 0.9, 0.6))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	title.add_theme_constant_override("outline_size", 4)
	layer.add_child(title)
	_hud = Label.new()
	_hud.position = Vector2(8, 112)
	_hud.add_theme_font_size_override("font_size", 11)
	_hud.add_theme_color_override("font_color", Color(1, 1, 1))
	_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hud.add_theme_constant_override("outline_size", 4)
	layer.add_child(_hud)
