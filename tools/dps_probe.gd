extends Node
## 開発用: 機体ごとの DPS(1秒あたりに敵へ入るダメージ)を測る。
## ステージを敵なしで始め、自機の正面に動かない的(HP がとても多い敵)を置いて撃ち続け、HP の減りを数える。
##   godot --headless --fixed-fps 60 --path . res://tools/dps_probe.tscn -- [機体,機体,...] [的までの距離px]
## 出力: 「DPS,機体,状態,ゲージLv,DPS,測った秒数」の行(CSV)。
## 測るもの:
##   SHOT / FOCUS     : ゲージ Lv0〜Lv5 のそれぞれで、ショットを撃ち続けたとき / 低速(Shift)で撃ち続けたとき
##   SHOT+OPT         : 子機を最大まで付けたとき(Lv0 と Lv5)
##   IGNITE(1Lv)      : Lv5 から単押しのイグナイト(1Lv 消費)。発動しているあいだの平均
##   MAX IGNITE       : Lv1〜Lv5 を長押しで全部使った MAXイグナイト。発動しているあいだの平均
## 敵の弾がないので、イグナイトで弾を焼いた・跳ね返した分のダメージは入らない(ショットの火力だけ)。

const TARGET_SIZE := Vector2(96, 64) # 中型のボスくらいの、当たり判定の大きさ
const WARMUP := 0.6
const MEASURE := 4.0

var keeper := false
var _ships : Array = ["phoenix", "vespa", "bastion"]
var _distance := 110.0
## true なら、いちばん強い状態(_measure_peak)だけ測る(3つ目の引数に peak)
var _peak_only := false
var _dummy : Enemy
var _player_at := Vector2.ZERO

func _ready() -> void:
	if keeper:
		return
	var a := Array(OS.get_cmdline_user_args()).filter(func(x) -> bool: return x != "--keep-window")
	var w := Node.new()
	w.set_script(get_script())
	w.set("keeper", true)
	if a.size() > 0 and str(a[0]) != "":
		w.set("_ships", Array(str(a[0]).split(",")))
	if a.size() > 1:
		w.set("_distance", float(a[1]))
	if a.size() > 2 and str(a[2]) == "peak":
		w.set("_peak_only", true)
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	var tree := get_tree()
	(func() -> void:
		tree.root.add_child(w)
		w.call("_run")).call_deferred()

func _run() -> void:
	DebugTools.used = true # 実績もスコアも保存しない
	for ship in _ships:
		await _measure_ship(str(ship))
	get_tree().quit()

func _measure_ship(ship : String) -> void:
	RunConfig.has_selection = true
	RunConfig.difficulty = 1
	RunConfig.ship = load("res://Resources/Ships/%s.tres" % ship)
	StageIntro.skip_next = true
	DebugTools.skip_intro_once = true
	get_tree().change_scene_to_file("res://stage2.tscn")
	for i in 30:
		await get_tree().physics_frame
	var gm := get_tree().current_scene as GameManager
	if gm == null:
		push_error("dps_probe: ステージを開けません")
		return
	var runner := get_tree().get_first_node_in_group("stage_runner") as Node
	if runner:
		runner.set_process(false)
		runner.set_physics_process(false)
	_spawn_dummy(gm)
	if _peak_only:
		await _measure_peak(gm, ship)
		_release()
		return
	for level in range(0, 6):
		await _steady(gm, ship, "SHOT", level, false)
	for level in range(0, 6):
		await _steady(gm, ship, "FOCUS", level, true)
	await _ignite(gm, ship, "IGNITE(1Lv)", 5, false, false)
	await _ignite(gm, ship, "IGNITE(1Lv)FOCUS", 5, false, true)
	for level in range(1, 6):
		await _ignite(gm, ship, "MAX IGNITE", level, true, false)
	for level in range(1, 6):
		await _ignite(gm, ship, "MAX IGNITE FOCUS", level, true, true)
	# ショット強化(Lv5 の MAXイグナイトで1段階ずつ上がる)を最大にしたとき
	if gm.player.uses_shot_stage():
		await _steady(gm, ship, "SHOT(STAGE5)", 5, false, Player.MAX_SHOT_STAGE)
		await _steady(gm, ship, "FOCUS(STAGE5)", 5, true, Player.MAX_SHOT_STAGE)
	while gm.player.add_option():
		pass
	await _steady(gm, ship, "SHOT+OPT", 0, false)
	await _steady(gm, ship, "SHOT+OPT", 5, false)
	await _steady(gm, ship, "FOCUS+OPT", 5, true)
	await _ignite(gm, ship, "MAX IGNITE+OPT", 5, true, false)
	await _measure_peak(gm, ship)
	_release()

## いちばん強い状態: 子機4・SHOT UP 5段階で、Lv5 の MAXイグナイト。ANOTHER の強化(POWER/RATE 最大)を足したものも
func _measure_peak(gm : GameManager, ship : String) -> void:
	while gm.player.add_option():
		pass
	var stage := Player.MAX_SHOT_STAGE if gm.player.uses_shot_stage() else 0
	await _ignite(gm, ship, "MAX IGNITE FULL", 5, true, false, stage)
	await _ignite(gm, ship, "MAX IGNITE FULL FOCUS", 5, true, true, stage)
	gm.player.power_boost = Player.BOOST_MAX
	gm.player.rate_boost = Player.BOOST_MAX
	gm.player.boost_changed.emit()
	await _ignite(gm, ship, "MAX IGNITE FULL+BOOST", 5, true, false, stage)
	await _ignite(gm, ship, "MAX IGNITE FULL+BOOST FOCUS", 5, true, true, stage)
	gm.player.power_boost = 0
	gm.player.rate_boost = 0
	gm.player.boost_changed.emit()

func _spawn_dummy(gm : GameManager) -> void:
	_dummy = (load("res://GameScene/Enemy/Enemy.tscn") as PackedScene).instantiate() as Enemy
	for node in _dummy.find_children("*", "", true, false):
		if node is EnemyShooter or node.name == "EnemyShooterComponent" or node is ItemDrop:
			node.queue_free()
	var shape := RectangleShape2D.new()
	shape.size = TARGET_SIZE
	(_dummy.get_node("Hurtbox/CollisionShape2D") as CollisionShape2D).shape = shape
	_dummy.pattern = null # 動かない(移動パターンが終わると消えてしまうので外す)
	gm.add_child(_dummy)
	_dummy.hp_component.max_hp = 1000000000
	_dummy.hp_component.hp = 1000000000
	_dummy.set_physics_process(false)
	var view := CameraView.visible_rect(gm.player)
	_player_at = Vector2(view.get_center().x, view.end.y - 70.0)
	_dummy.global_position = _player_at + Vector2(0.0, -_distance)

## 毎フレーム: 自機を定位置に止め、ほかの敵と敵の弾を消す
func _physics_process(_delta : float) -> void:
	if not keeper:
		return
	var gm := get_tree().current_scene as GameManager
	if gm == null or not is_instance_valid(gm.player):
		return
	gm.player.start_invincibility(1.0)
	if _player_at != Vector2.ZERO:
		gm.player.global_position = _player_at
		gm.player.velocity = Vector2.ZERO
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy != _dummy and enemy is Enemy:
			enemy.queue_free()
	for bullet in get_tree().get_nodes_in_group("enemy_bullet"):
		bullet.queue_free()

func _set_level(gm : GameManager, level : int, stage : int = 0) -> void:
	gm.player.shot_stage = stage # ショット強化は、測るたびに決めた段階に戻す(前の MAXイグナイトで上がった分を持ち越さない)
	gm.player.shot_stage_changed.emit(stage)
	gm.ignite.value = gm.ignite.threshold(level)
	gm.ignite._update(true)
	gm._apply_level_stats()

func _press(focus : bool) -> void:
	Input.action_press("UI_Shoot")
	if focus:
		Input.action_press("UI_Focus")
	else:
		Input.action_release("UI_Focus")

func _release() -> void:
	Input.action_release("UI_Shoot")
	Input.action_release("UI_Focus")

func _wait(seconds : float) -> void:
	for i in int(round(seconds * 60.0)):
		await get_tree().physics_frame

func _wait_ignite_end(gm : GameManager) -> void:
	var guard := 0
	while gm.player.is_igniting and guard < 60 * 20:
		await get_tree().physics_frame
		guard += 1

func _steady(gm : GameManager, ship : String, mode : String, level : int, focus : bool, stage : int = 0) -> void:
	await _wait_ignite_end(gm)
	_release()
	await _wait(0.3)
	_set_level(gm, level, stage)
	_press(focus)
	await _wait(WARMUP)
	var hp0 := _dummy.hp_component.hp
	await _wait(MEASURE)
	var dealt := hp0 - _dummy.hp_component.hp
	print("DPS,%s,%s,%d,%.1f,%.2f" % [ship, mode, level, dealt / MEASURE, MEASURE])

## イグナイトを出して、発動しているあいだの平均を測る。最後の列は、1回の発動で入った合計ダメージ。
## VESPA の MAXイグナイトは、ショットを押し続けて溜め、最大まで溜まったら(または効果が切れる直前に)離して撃つ。
## 溜め撃ちは効果が切れたあとに当たることもあるので、離してから少し待って数える
func _ignite(gm : GameManager, ship : String, mode : String, level : int, full : bool, focus : bool, stage : int = 0) -> void:
	await _wait_ignite_end(gm)
	_release()
	await _wait(0.3)
	_set_level(gm, level, stage)
	_press(focus)
	await _wait(WARMUP)
	var hp0 := _dummy.hp_component.hp
	var samples : Array[int] = [hp0] # 1フレームごとの HP(いちばん強い1秒を探す)
	var charge := full and gm.player.has_method("_update_charge")
	if charge:
		_release() # 溜めは、発動してから押し始める
		await get_tree().physics_frame
		samples.append(_dummy.hp_component.hp)
	gm._on_ignite_requested(full)
	if charge:
		_press(focus)
	var frames := 0
	await get_tree().physics_frame
	while gm.player.is_igniting and frames < 60 * 20:
		if charge:
			var charge_stage := int(gm.player.get("_charge_stage"))
			var max_stage := (gm.player.get("charge_times") as Array).size()
			if charge_stage >= max_stage or gm._ignite_time_left < 2.0 / 60.0:
				Input.action_release("UI_Shoot") # 離して撃つ
				await get_tree().physics_frame
				samples.append(_dummy.hp_component.hp)
				frames += 1
				_press(focus)
		await get_tree().physics_frame
		samples.append(_dummy.hp_component.hp)
		frames += 1
	var seconds := maxf(frames / 60.0, 1.0 / 60.0)
	if charge:
		Input.action_release("UI_Shoot") # 溜めの途中なら撃ち切る
		for i in 36:
			await get_tree().physics_frame
			samples.append(_dummy.hp_component.hp)
	var dealt := hp0 - _dummy.hp_component.hp
	var peak := 0
	for i in range(60, samples.size()):
		peak = maxi(peak, samples[i - 60] - samples[i])
	print("DPS,%s,%s,%d,%.1f,%.2f,%d,peak1s=%d" % [ship, mode, level, dealt / seconds, seconds, dealt, peak])
