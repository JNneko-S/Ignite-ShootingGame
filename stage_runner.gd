extends Node
class_name StageRunner
const _RunState := preload("res://Component/Settings/run_state.gd")
const _PracticeCatalog := preload("res://Component/Practice/practice_catalog.gd")
const _StageCaption := preload("res://Component/Stage/stage_caption.gd")
## ステージのタイムラインを実行する。ステージのシーンに子ノードとして置く。
##
## 使い方:
##   1. StageData(.tres)を作り、Events に SpawnEvent などを並べる
##   2. このノードの Stage に StageData を割り当てる
##   3. 実行すると、start_delay 秒後からタイムラインが進む
##
## 背景のスクロールは、シーン内の Parallax2D を自動で探して、autoscroll を倍率で変える。
## BackgroundScroller は scroll_multiplier を読んで、同じ倍率で進む。

signal stage_started
## タイムラインが最後まで終わり、画面から敵がいなくなったときに出る
signal stage_cleared
## StageSignalEvent から出る(WARNING表示や、BGM切り替えなど)
signal stage_signal(signal_name : String, text : String)
## is_boss の SpawnEvent で敵を出したときに出る(BossGauge が受け取る)
signal boss_spawned(enemy : Enemy, boss_name : String, phase_thresholds : Array[float])
## ステージの最後のボスを倒した瞬間に出る(このあと爆発の演出 → stage_cleared)
signal final_boss_defeated

@export var stage : StageData
@export var autostart : bool = true
## 開始してから、タイムラインが動き出すまでの待ち時間(秒)
@export var start_delay : float = 1.0
## 敵の生成先。未設定なら現在のシーン直下
@export var enemy_parent : Node
## true なら、最後のイベントのあと、敵が全滅した時点で stage_cleared を出す
@export var auto_finish : bool = true
## 中ボスを倒したら、かならず落とすアイテム(オプション)。空なら落とさない。
## 中ボスのシーンに、すでに同じアイテムを出す ItemDrop があれば、そちらを確定にする(2個にはしない)
@export var midboss_drop_scene : PackedScene = preload("res://GameScene/Item/power_up_option.tscn")
## スクロールさせる Parallax2D。空なら、シーン内から自動で探す
@export var parallax_layers : Array[Parallax2D] = []

@export_group("テスト用")
## 0 より大きければ、ステージのこの秒数の位置から始める(途中だけ確認したいとき)
@export var debug_start_time : float = 0.0
@export var debug_log : bool = false

## エディタの「ここから試遊」が書き出す、開始時刻のファイル(読んだら消す)
const PLAYTEST_FILE : String = "user://stage_playtest.cfg"
## 書き出してから、この秒数を過ぎた指定は使わない
const PLAYTEST_EXPIRE : float = 60.0

## ステージの経過時間(秒)。待機中は進まない。開始前は start_delay 分だけマイナス
var stage_time : float = 0.0
var scroll_multiplier : float = 1.0
## 背景から出てくる敵(SpawnEvent の Emerge)が来る、この秒数前に enemy_incoming を出す(背景に影を出すため)
@export var foreshadow_lead : float = 10.0
## 背景から出てくる敵が、もうすぐ来る(seconds 秒後)。SkyBackground が、背景に同じ編隊の影を出す
signal enemy_incoming(event : SpawnEvent, seconds : float)
var _foreshadow_next : int = 0
## 何機かでまとめて出てくるボスの、全機の HP の合計(SpawnEvent ごと)
var _squads : Dictionary = {}

var _entries : Array[Dictionary] = []
var _next : int = 0
var _running : bool = false
var _finished : bool = false
var _waiting : bool = false
var _wait_group : String = ""
var _wait_timeout : float = 0.0
var _wait_retreat : bool = false
## このステージで、倒されずに帰った中ボスの出現(SpawnEvent)。何機かで出る中ボスも、1回の出現で1回だけ数える
var _escaped_midboss_events : Dictionary = {}
var _wait_elapsed : float = 0.0
var _parallax : Array[Parallax2D] = []
var _base_autoscroll : Array[Vector2] = []
var _scroll_tween : Tween
## 全滅ボーナスを数えている隊列(SpawnEvent → {total, gone, killed, last})
var _formations : Dictionary = {}
## 列全滅チェイン追跡(SpawnEvent -> {total, gone, killed, ignited_kills, last})
var _chain_rows : Dictionary = {}
## 戦闘中のボス数(>0 のあいだはチェインを保留して途切れさせない)
var _active_bosses : int = 0
## 0 以上なら、次に出す敵の RailRider の Span をこれにする(1回だけ)
var span_override : int = -1
## tag ごとの、倒された数(WaitKillsEvent が使う)
var _kills : Dictionary = {}
## WaitKillsEvent の待機中: 待っている tag と数、待ち始めたときの倒した数
var _kill_wait : WaitKillsEvent
## WaitClearEvent の Include Trains(通り過ぎる列車がいなくなるまで待つ)
var _wait_trains : bool = false
var _kill_base : int = 0
## WaitKillsEvent の待機中に繰り返すイベント(1回ごとに展開したもの)と、その時計
var _loop_entries : Array[Dictionary] = []
var _loop_next : int = 0
var _loop_time : float = 0.0

func _ready() -> void:
	add_to_group("stage_runner")
	if stage:
		HazardRank.zako_rate_ratio = stage.another_zako_rate_ratio # ANOTHER: このステージの雑魚の撃つ頻度の上がり方
		HazardRank.stage_force_black = stage.another_force_black # ANOTHER: 最終面は、最初から BLACK ANOTHER の弾幕
	_collect_parallax()
	_load_playtest()
	# デバッグパネルの「ボスへジャンプ」など
	if DebugTools.pending_start_time > 0.0:
		debug_start_time = DebugTools.pending_start_time
		DebugTools.pending_start_time = 0.0
	if _RunState.checkpoint_restart:
		_RunState.checkpoint_restart = false
		if stage:
			_checkpoint_restarted.call_deferred()
	if autostart:
		start()

func start() -> void:
	if stage == null:
		push_warning("StageRunner: Stage(StageData)が設定されていません")
		return
	# パワーアップの落とし方(雑魚が落とすか、列車の全車両撃破で落とすか)
	ItemDrop.enabled = stage.zako_power_drops
	Train.setup_clear_power_up(stage.train_clear_power_up, stage.train_clear_power_interval)
	_build_entries()
	if ForbiddenDirector.applies(get_tree()) and get_node_or_null("ForbiddenDirector") == null:
		var director := ForbiddenDirector.new() # 倒してはいけない敵を、全難易度で足す
		director.name = "ForbiddenDirector"
		director.runner = self
		add_child(director)
	_formations.clear()
	_chain_rows.clear()
	_active_bosses = 0
	_kills.clear()
	_kill_wait = null
	_next = 0
	_finished = false
	_waiting = false
	stage_time = -start_delay
	if debug_start_time > 0.0:
		stage_time = debug_start_time
		var last_scroll : ScrollSpeedEvent = null
		var last_camera : StageCameraEvent = null
		while _next < _entries.size() and _entries[_next]["time"] < stage_time:
			if _entries[_next]["event"] is ScrollSpeedEvent:
				last_scroll = _entries[_next]["event"]
			elif _entries[_next]["event"] is StageCameraEvent and _entries[_next]["event"].mode != StageCamera.Mode.LOOK:
				last_camera = _entries[_next]["event"]
			_next += 1
		# 飛ばしたスクロール変更・カメラの移動のうち、最後のものだけを即座に反映する
		if last_scroll:
			set_scroll_speed(last_scroll.speed_multiplier, 0.0)
		if last_camera and StageCamera.of(self):
			StageCamera.of(self).change(last_camera.mode, last_camera.lane, 0.0)
	_foreshadow_next = _next
	# プラクティスの解禁: 道中の区間を、ミスせずに抜けたか
	_seg_list = _PracticeCatalog.segments(stage)
	_seg_index = 0
	while _seg_index < _seg_list.size() and _seg_list[_seg_index]["end"] <= stage_time:
		_seg_index += 1
	_seg_deaths = -1
	_running = true
	stage_started.emit()
	if stage_time <= 0.0:
		_StageCaption.show_for(self) # 最初から始めたときだけ、左下にステージ名(「STAGE 1 : 渡牙 -基地-」)
	if debug_log:
		print("[Stage] 開始 %s イベント%d件" % [stage.stage_name, _entries.size()])

## エディタから「ここから試遊」で起動されたときだけ、debug_start_time を上書きする
func _load_playtest() -> void:
	if not OS.has_feature("editor") or not FileAccess.file_exists(PLAYTEST_FILE):
		return
	var config := ConfigFile.new()
	var error := config.load(PLAYTEST_FILE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PLAYTEST_FILE)) # 次の通常起動に影響させない
	if error != OK:
		return
	var written_at : float = config.get_value("playtest", "written_at", 0.0)
	if Time.get_unix_time_from_system() - written_at > PLAYTEST_EXPIRE:
		return # 古い指定(試遊ボタンを押したあと、別の方法で起動した)
	var stage_path : String = config.get_value("playtest", "stage_path", "")
	if stage and stage_path != "" and stage_path != stage.resource_path:
		return # 別のステージ用の指定
	debug_start_time = config.get_value("playtest", "start_time", 0.0)
	print("[Stage] 試遊: %.1f 秒から開始" % debug_start_time)

## イベントを1回ごとの実行(SpawnEvent なら1体ごと)に展開して、時間順に並べる
func _build_entries() -> void:
	_entries.clear()
	var order := 0
	var events : Array[StageEvent] = stage.events.duplicate()
	if HazardRank.active:
		events.append_array(stage.another_events) # ANOTHER だけの追加の敵
	elif DifficultyTuning.revised and DifficultyTuning.chosen_level == DifficultyTuning.HARD:
		events.append_array(stage.hard_events) # 作り直した HARD だけの追加の敵(イグナイトで焼く波)
	for event in events:
		if event == null:
			continue
		for i in event.unit_count():
			var at : float = event.unit_time(i)
			if HazardRank.active and stage.another_tail_delay > 0.0 and at >= stage.another_tail_from and not stage.another_events.has(event):
				at += stage.another_tail_delay # ANOTHER: 最後の WARNING・ボスを後ろへずらす(足した雑魚の波は、そのままの時刻)
			_entries.append({"time": at, "order": order, "event": event, "unit": i})
			order += 1
	_entries.sort_custom(func(a : Dictionary, b : Dictionary) -> bool:
		if is_equal_approx(a["time"], b["time"]):
			return a["order"] < b["order"]
		return a["time"] < b["time"])

## これから出てくるザコ敵(ボスでない SpawnEvent)を、出る時刻順に返す。[{ "event", "time" }]。
## stop_signal のシグナル(WARNING など)か、ボスの出現まで(背景に、フェーズの敵の影を集めるため)
func upcoming_spawns(stop_signal : String = "warning") -> Array[Dictionary]:
	var list : Array[Dictionary] = []
	for i in range(_next, _entries.size()):
		var entry := _entries[i]
		var event = entry["event"]
		if event is StageSignalEvent and event.signal_name == stop_signal:
			break
		if event is SpawnEvent:
			if event.is_boss:
				break
			if entry["unit"] == 0 and event.enemy_scene:
				list.append({"event": event, "time": entry["time"]})
	return list

## これから出てくる、いちばん近いボス(Is Boss の SpawnEvent)の名前。いなければ空(WARNING の表示に使う)
func upcoming_boss_name() -> String:
	for i in range(maxi(_next - 1, 0), _entries.size()):
		var event = _entries[i]["event"]
		if event is SpawnEvent and event.is_boss and event.boss_name != "":
			return event.boss_name
	return ""

## 今から、次のボス(Is Boss の SpawnEvent)が出るまでの秒数(いなければ -1。BGM のフェードの長さに使う)
func seconds_to_next_boss() -> float:
	for i in range(maxi(_next - 1, 0), _entries.size()):
		var event = _entries[i]["event"]
		if event is SpawnEvent and event.is_boss:
			return maxf(float(_entries[i]["time"]) - stage_time, 0.0)
	return -1.0

## そのシグナル(StageSignalEvent)の、タイムラインの時刻(なければ -1)
func signal_time(signal_name : String) -> float:
	for entry in _entries:
		if entry["event"] is StageSignalEvent and entry["event"].signal_name == signal_name:
			return float(entry["time"])
	return -1.0

## そのシグナル(StageSignalEvent)を、もう出したか(途中から始めたときも、飛ばした分は出したことにする)
func signal_passed(signal_name : String) -> bool:
	for i in mini(_next, _entries.size()):
		var event = _entries[i]["event"]
		if event is StageSignalEvent and event.signal_name == signal_name:
			return true
	return false

## プラクティスの解禁(道中の区間): 区間の並び・次に見る区間・区間に入ったときのミスの数(-1 なら、まだ入っていない)
var _seg_list : Array = []
var _seg_index : int = 0
var _seg_deaths : int = -1

func _check_segments() -> void:
	if _seg_index >= _seg_list.size():
		return
	var gm := get_tree().current_scene as GameManager
	var deaths := gm.death_count if gm else 0
	var seg : Dictionary = _seg_list[_seg_index]
	if _seg_deaths < 0 and stage_time >= seg["start"]:
		_seg_deaths = deaths
	if stage_time >= seg["end"]:
		if _seg_deaths >= 0 and deaths == _seg_deaths:
			_PracticeCatalog.note_segment(get_tree(), _seg_index)
		_seg_index += 1
		_seg_deaths = -1

## プラクティス: タイムラインのイベントを実行するかを決める(false なら飛ばす)。空なら全部実行する
var practice_event_filter : Callable

func _physics_process(delta : float) -> void:
	if not _running or _finished:
		return
	if _waiting:
		_update_wait(delta)
		return

	stage_time += delta
	_check_segments()
	# 背景から出てくる敵が来る少し前に、知らせる(背景に影を出す)
	while _foreshadow_next < _entries.size() and _entries[_foreshadow_next]["time"] <= stage_time + foreshadow_lead:
		var ahead := _entries[_foreshadow_next]
		_foreshadow_next += 1
		if ahead["unit"] == 0 and ahead["event"] is SpawnEvent and ahead["event"].emerge > 0:
			enemy_incoming.emit(ahead["event"], ahead["time"] - stage_time)
	while _next < _entries.size() and _entries[_next]["time"] <= stage_time:
		var entry := _entries[_next]
		_next += 1
		if practice_event_filter.is_valid() and not practice_event_filter.call(entry["event"]):
			continue
		entry["event"].execute(self, entry["unit"])
		if _waiting:
			return # 待機イベントが実行された。続きは待機が終わってから

	if _next >= _entries.size() and auto_finish and _enemies_alive() == 0:
		_finished = true
		if debug_log:
			print("[Stage] クリア t=%.1f" % stage_time)
		_RunState.clear_checkpoint()
		stage_cleared.emit()

## ステージの最後のボス(Boss Time Bonus の敵)を倒した: 残っている敵は去らせて、ボスの爆発が終わったらクリアにする
@export var final_boss_clear_delay : float = 3.0

## 中ボスに、オプションの確定ドロップを付ける(ステージで雑魚のドロップを切っていても出す)
## 小ボスを倒したとき: その場所から、ゲージ levels 段ぶんのイグナイト補給アイテムを飛び散らせる(列車のごほうびと同じ)
func _drop_ignite_items(enemy : Enemy, levels : float) -> void:
	var drop := TrainRewards.new()
	drop.ignite_levels = levels
	drop._drop_ignite(get_tree(), enemy.global_position)
	drop.free()

## イグナイトの Lv が 1 上がる補給を落とした波(1つの波につき 1個だけ)
var _level_item_done : Dictionary = {}
func _drop_level_item(enemy : Enemy, event : SpawnEvent) -> void:
	if _level_item_done.has(event):
		return
	_level_item_done[event] = true
	var item := (load("res://GameScene/Item/ignite_item_lv.tscn") as PackedScene).instantiate() as Node2D
	var at := enemy.global_position
	item.position = at
	get_tree().current_scene.add_child.call_deferred(item)

func _add_midboss_drop(enemy : Enemy) -> void:
	if midboss_drop_scene == null:
		return
	for child in enemy.get_children():
		if child is TrainRewards and child.power_up_scene != null:
			return # 列車のごほうびで、もうパワーアップを落とす
		if child is ItemDrop and child.item_scene and child.item_scene.resource_path == midboss_drop_scene.resource_path:
			child.chance = 1.0
			child.always = true
			return
	var drop := ItemDrop.new()
	drop.name = "MidbossDrop"
	drop.item_scene = midboss_drop_scene
	drop.always = true
	enemy.add_child(drop)

func _on_final_boss_died(_boss : Enemy) -> void:
	if _finished:
		return
	_finished = true # これより後のイベントは進めない
	final_boss_defeated.emit()
	EnemyShooter.hold_fire(final_boss_clear_delay + 10.0)
	EnemyBullet.vanish_all(get_tree(), _boss.global_position, 0.35, true)
	for node in get_tree().get_nodes_in_group("enemy"):
		if node == _boss:
			continue
		var mover : TrainBossMover = null
		for child in node.get_children():
			if child is TrainBossMover:
				mover = child
		if mover:
			mover.leave_now() # 援護の列車は、走り去る
		elif node is Enemy:
			node.remove_from_group("enemy")
			var fade : Tween = (node as Node2D).create_tween()
			fade.tween_property(node, "modulate:a", 0.0, 0.6)
			fade.tween_callback(node.queue_free)
	await get_tree().create_timer(final_boss_clear_delay, false).timeout
	# ボスの最期の演出(DeathExplosion の Finale)が長いときは、終わってから少し間を置いてクリアにする
	var death := DeathExplosion.of(_boss) if is_instance_valid(_boss) else null
	if death and death.playing:
		while is_instance_valid(death) and death.playing:
			await get_tree().process_frame
		await get_tree().create_timer(1.0, false).timeout
	if debug_log:
		print("[Stage] クリア(最後のボスを撃破) t=%.1f" % stage_time)
	_RunState.clear_checkpoint()
	stage_cleared.emit()

func _enemies_alive() -> int:
	return get_tree().get_nodes_in_group("enemy").size()

# ---------------------------------------------------------------- 敵の出現

func spawn(event : SpawnEvent, unit_index : int) -> void:
	if event.enemy_scene == null:
		push_warning("StageRunner: SpawnEvent に enemy_scene がありません (t=%.1f)" % event.time)
		return
	var enemy := event.enemy_scene.instantiate() as Enemy
	if enemy and span_override >= 0:
		# 線路の位置を指定して出す(ボスが援護を、自分のすぐ隣の線路に呼ぶとき)
		for child in enemy.get_children():
			if child is RailRider:
				child.span = span_override
		span_override = -1
	if enemy == null:
		push_error("StageRunner: enemy_scene のルートが Enemy(enemy.gd)ではありません")
		return
	# ANOTHER: ランクが上がると、編隊の一部(高いランクでは全部)が、ハザードの敵に置き換わる
	var replaced := false
	if HazardRank.active and _hazard_replaces(event, unit_index, enemy):
		var substitute := (load(HAZARD_DRONE) as PackedScene).instantiate() as Enemy
		substitute.pattern = enemy.pattern # 元の敵と同じ動き(SpawnEvent の Move Pattern があれば、下で上書き)
		enemy.free()
		enemy = substitute
		replaced = true

	if event.move_pattern:
		enemy.pattern = event.move_pattern
	if event.tag != "":
		enemy.set_meta(&"no_rage", true) # 名前の付いた敵(中ボス・イグナイトのおとりなど)は、作り直した EASY / NORMAL でも「怒らない」
	if event.tag == "ignite_scene":
		enemy.set_meta(&"ignite_scene", true) # イグナイトの場面のあいだは、「倒してはいけない敵」を紛れ込ませない(ForbiddenDirector)
	enemy.mirror_x = event.unit_mirrored(unit_index)
	enemy.path_offset = event.unit_offset(unit_index)
	enemy.formation_offset = event.formation_offset(unit_index)
	enemy.in_formation = event.formation != SpawnEvent.Formation.NONE
	if enemy.mirror_x:
		enemy.formation_offset.x = -enemy.formation_offset.x
	if enemy.pattern == null:
		# 移動パターンで動かない敵(地面の戦車・自機を見て動く敵)は、隊形の位置に出すだけ
		enemy.path_offset += enemy.formation_offset
		enemy.formation_offset = Vector2.ZERO
	enemy.unit_index = unit_index
	# カメラが横に動くステージ(StageCamera)では、座標は「今の画面」の座標として扱う
	var view_offset := StageCamera.view_offset(self)
	var camera := StageCamera.of(self)
	if camera and event.camera_lane >= 0:
		view_offset = Vector2(camera.lane_x(event.camera_lane) - camera.home_x, 0.0)
	if view_offset != Vector2.ZERO:
		enemy.path_offset += view_offset
		enemy.mirror_center_x = camera.home_x + (camera.get_screen_center_position().x - camera.global_position.x)

	if event.follow_player_x:
		var target := get_tree().get_first_node_in_group("player") as Node2D
		if target:
			var center_x := CameraView.visible_rect((enemy_parent if enemy_parent else get_tree().current_scene) as CanvasItem).get_center().x
			enemy.path_offset.x += clampf(target.global_position.x - center_x, -event.follow_player_max, event.follow_player_max)
	if event.ignite_drop_levels > 0.0:
		enemy.died.connect(_drop_ignite_items.bind(event.ignite_drop_levels))
	if event.ignite_level_item:
		enemy.died.connect(_drop_level_item.bind(event))
	if not event.shot_patterns.is_empty() and not replaced:
		for node in enemy.find_children("*", "", true, false):
			if node is EnemyShooter:
				node.patterns = event.shot_patterns
	if not event.unit_shoots(unit_index):
		# 隊列の中の、撃たない機体
		for node in enemy.find_children("*", "", true, false):
			if node is EnemyShooter:
				node.patterns = [] as Array[ShotPattern]
				node.enabled = false
			elif node is ItemDrop:
				node.chance = 0.0 # 機数を増やしたぶん、パワーアップが増えないように
	if event.hp_override > 0:
		var hp := enemy.get_node_or_null("HPComponent")
		if hp:
			hp.max_hp = event.hp_override
			hp.hp = event.hp_override
	# 二周目の体力の調整に使う、倍率を掛ける前の体力(雑魚か小ボスかを見分ける)
	var base_hp_node := enemy.get_node_or_null("HPComponent")
	var base_hp : int = base_hp_node.max_hp if base_hp_node else 0
	# このステージの雑魚は、ふつうより強い(全部の難易度で、雑魚のHPに倍率をかける)
	if stage and not event.is_boss and not is_equal_approx(stage.zako_hp_scale, 1.0):
		var strong_hp := enemy.get_node_or_null("HPComponent")
		if strong_hp:
			var strong := maxi(roundi(strong_hp.max_hp * stage.zako_hp_scale), 1)
			strong_hp.max_hp = strong
			strong_hp.hp = strong
	var soft_scale : float = 1.0
	# 最後のステージと隠しステージ(ANOTHER 以外)の雑魚: 地上は半分、空中は7割の体力
	var finale_scale : float = 1.0
	if DifficultyTuning.finale and not HazardRank.active and not event.is_boss and not event.mini_boss and _zako_sized(enemy):
		finale_scale = DifficultyTuning.FINALE_ZAKO_HP_GROUND if GroundUnit.is_ground(enemy) else DifficultyTuning.FINALE_ZAKO_HP_AIR
	if not HazardRank.active and stage:
		soft_scale = stage.boss_hp_scale_below_another if event.is_boss else stage.zako_hp_scale_below_another
	# 作り直した EASY / NORMAL: 小ボスと中ボスは硬い(長く撃ち合って、その弾でゲージを稼ぐ)
	if DifficultyTuning.rage_enabled() and not DifficultyTuning.finale: # 最後のステージ・隠しステージは、前の難易度の硬さのまま
		if event.mini_boss and not event.is_boss:
			soft_scale *= DifficultyTuning.REVISED_MINIBOSS_HP
			enemy.set_meta(&"mini_boss", true)
		elif event.is_boss and event.tag.begins_with("midboss"):
			soft_scale *= DifficultyTuning.REVISED_MIDBOSS_HP
	soft_scale *= finale_scale
	if not is_equal_approx(soft_scale, 1.0):
		# EASY / NORMAL / HARD: ステージの設定で、雑魚・中ボス・ボスを柔らかくする
		var soft_hp := enemy.get_node_or_null("HPComponent")
		if soft_hp:
			var softened := maxi(roundi(soft_hp.max_hp * soft_scale), 1)
			soft_hp.max_hp = softened
			soft_hp.hp = softened
		enemy.set_meta(&"hazard_hp_scale", soft_scale) # 部位で HP が決まる敵(列車など)は、PartsDefeat が部位にも掛ける
		# 部位が本体と別に HP を持つ敵(PartsDefeat を使わないボスの砲台など)は、ここで部位にも掛ける
		var nodes := enemy.find_children("*", "", true, false)
		if not nodes.any(func(n : Node) -> bool: return n is PartsDefeat):
			for node in nodes:
				if node is EnemyPart:
					node.max_hp = maxi(roundi(node.max_hp * soft_scale), 1)
	if HazardRank.active:
		# ANOTHER: 出てきた瞬間のランクで、硬さが決まる
		var hp_node := enemy.get_node_or_null("HPComponent")
		if hp_node:
			var kind := HazardRank.Kind.BOSS if event.boss_time_bonus else (HazardRank.Kind.MIDBOSS if event.is_boss else HazardRank.Kind.ZAKO)
			if replaced:
				kind = HazardRank.Kind.HAZARD # 置き換わったドローンは、硬くしすぎない
			if kind == HazardRank.Kind.BOSS or kind == HazardRank.Kind.MIDBOSS:
				enemy.set_meta(&"hazard_boss", true) # 反射弾のダメージが減る(Hurtbox が見る)
			var hp_scale := HazardRank.hp_scale(kind)
			enemy.set_meta(&"hazard_hp_scale", hp_scale * enemy.another_hp_scale) # 部位で HP が決まる敵(列車など)は、PartsDefeat が部位にも掛ける
			var scaled := maxi(roundi(hp_node.max_hp * hp_scale * enemy.another_hp_scale), 1)
			hp_node.max_hp = scaled
			hp_node.hp = scaled
	_apply_loop2_hp(enemy, event, base_hp)
	if event.flight_curve:
		# 数式の曲線に沿って飛ぶ(敵がツリーに入る前に付けて、移動パターンの代わりにする)
		var flight := CurveFlight.new()
		flight.curve = event.flight_curve
		flight.unit_index = unit_index
		enemy.add_child(flight)
	if event.emerge > 0:
		# 背景から出てくる(敵がツリーに入る前に付けて、移動パターンを預かる)
		var emerge := BackgroundEmerge.new()
		emerge.mode = event.emerge as BackgroundEmerge.Mode
		emerge.time = event.emerge_time
		enemy.add_child(emerge)
	if event.power_drop_chance >= 0.0:
		for child in enemy.get_children():
			if child is ItemDrop and child.item_scene != null:
				child.chance = event.power_drop_chance
	if event.tag != "":
		register_tag(enemy, event.tag)
	if event.is_boss or event.mini_boss:
		enemy.set_meta(&"boss_like", true) # 二周目の黒い弾の対象
	if event.is_boss:
		var death := DeathExplosion.of(enemy)
		if death:
			death.big = true # 連鎖爆発 → 大爆発してから消える
		# 登場の演出(ラスボスは専用の演出があるので付けない)
		if not enemy.get_children().any(func(n : Node) -> bool: return n is FinalBattleIntro):
			enemy.add_child(BossEntranceFx.new())
	if event.boss_time_bonus:
		enemy.boss_reach_time = stage_time # スタートからボス到達までの時間(待機イベントの時間は含まない)
		enemy.died.connect(_on_final_boss_died) # ステージの最後のボスを倒したら、ほかの敵が残っていてもクリア
	elif event.is_boss:
		enemy.is_midboss = true # ゲージは出すが時間ボーナスのない敵 = 中ボス
		_add_midboss_drop(enemy)
		enemy.tree_exiting.connect(_on_midboss_exiting.bind(enemy, event))
	# 段階の切り替え: ボスのシーンに BossPhaseController があれば、そちらを使う(SpawnEvent の Phases は使わない)
	var has_controller := enemy.get_children().any(func(n : Node) -> bool: return n is BossPhaseController)
	if not event.phases.is_empty() and not has_controller:
		var controller := BossPhaseController.new()
		controller.name = "BossPhaseController"
		controller.setup(enemy.get_node("HPComponent"), event.phases)
		controller.apply_first(enemy)
		enemy.add_child(controller)

	var parent : Node = enemy_parent if enemy_parent else get_tree().current_scene
	if GroundUnit.is_ground(enemy):
		# 地上の敵は、地面と屋根のあいだの層に出す(建物の下をくぐる)
		var layer := get_tree().get_first_node_in_group("ground_layer")
		if layer:
			parent = layer
	parent.add_child(enemy)
	_track_formation(event, enemy)
	_track_chain(event, enemy)
	if event.is_boss and event.unit_count() > 1:
		# 何機かでまとめて出てくるボス(ブラックスワンズなど): ゲージは全機の HP の合計にする(1機倒しても消えないように)
		var squad : SquadHP = _squads.get(event)
		var first := squad == null or not is_instance_valid(squad)
		if first:
			squad = SquadHP.new()
			squad.name = "SquadHP"
			add_child(squad)
			_squads[event] = squad
		squad.add_member(enemy)
		enemy.set_meta(&"squad_hp", squad)
		if first:
			boss_spawned.emit(enemy, event.boss_name, event.boss_phase_thresholds)
	elif event.is_boss:
		boss_spawned.emit(enemy, event.boss_name, event.boss_phase_thresholds)
	if debug_log:
		print("[Stage] t=%.1f 出現 %s #%d" % [stage_time, enemy.name, unit_index])
	# ANOTHER: 編隊の最後の1機のあとに、ランクに応じて機数を足す(5 段階ごとに +1 機)
	if HazardRank.active and unit_index == event.unit_count() - 1 and _hazard_formation(event):
		for k in HazardRank.extra_units():
			var timer := get_tree().create_timer(maxf(event.interval, 0.15) * (k + 1), false)
			timer.timeout.connect(spawn.bind(event, event.unit_count() + k))

# ---------------------------------------------------------------- ANOTHER(ハザードランク)

## 置き換えに使う、ハザードの敵
const HAZARD_DRONE := "res://GameScene/Enemy/Hazard/hazard_drone.tscn" # (preload すると読み込みが循環するので、使うときに load)
## 編隊ごとの、置き換える機の番号(最初の1機が出るときに決める)
var _hazard_plan : Dictionary = {}

## 編隊として数や置き換えを変えてよい出現か(ボス・中ボス、全滅ボーナスのある隊列、1〜2機は変えない)
func _hazard_formation(event : SpawnEvent) -> bool:
	return not event.is_boss and event.unit_count() >= 3 and event.formation_bonus <= 0

## この機を、ハザードの敵に置き換えるか
##   5 段階〜: 編隊のうち 1〜2 機 / 10 段階〜: 3〜5 機 / 15 段階〜: ときどき編隊まるごと
func _hazard_replaces(event : SpawnEvent, unit_index : int, enemy : Enemy) -> bool:
	if not _hazard_formation(event) or GroundUnit.is_ground(enemy):
		return false
	if unit_index == 0 or not _hazard_plan.has(event):
		var count := event.unit_count() + HazardRank.extra_units()
		var step := HazardRank.step()
		var replace := 0
		if step >= 15 and randf() < 0.35:
			replace = count
		elif step >= 10:
			replace = randi_range(3, 5)
		elif step >= 5:
			replace = randi_range(1, 2)
		var order := range(count)
		order.shuffle()
		_hazard_plan[event] = order.slice(0, mini(replace, count))
	return unit_index in _hazard_plan[event]

## 全滅ボーナス: 隊列の全員がいなくなったときに、全員倒されていればボーナス
func _track_formation(event : SpawnEvent, enemy : Enemy) -> void:
	if event.formation_bonus <= 0 or event.unit_count() < 2:
		return
	if not _formations.has(event):
		_formations[event] = {"total": event.unit_count(), "gone": 0, "killed": 0, "last": Vector2.ZERO}
	var record : Dictionary = _formations[event]
	enemy.died.connect(func(dead : Enemy) -> void:
		record["killed"] += 1
		record["last"] = dead.global_position)
	enemy.tree_exited.connect(func() -> void:
		record["gone"] += 1
		if record["gone"] >= record["total"]:
			_formations.erase(event)
			if record["killed"] >= record["total"]:
				_award_formation_bonus(event.formation_bonus, record["last"]))

func _award_formation_bonus(points : int, at : Vector2) -> void:
	var score_system := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score_system:
		score_system.add_points(points, at)
	FloatingText.spawn(get_tree(), at, "全滅 +%d" % points)
	if debug_log:
		print("[Stage] t=%.1f 全滅ボーナス %d" % [stage_time, points])

## 列全滅・中型機/中ボス撃破チェイン追跡:
##   ・敵の列(2体以上)を全滅 → +1チェイン(1体でも逃がすとチェイン途切れ)
##   ・中型機(score_value>=300) / 中ボスを撃破 → +1チェイン(逃がすと途切れ)
##   ・ボスはカウントせず、ボス戦中はチェインを保留して途切れさせない
func _track_chain(event : SpawnEvent, enemy : Enemy) -> void:
	if event == null or enemy == null:
		return
	if event.is_boss or enemy.boss_reach_time >= 0.0:
		_active_bosses += 1
		var released := {"done": false}
		var release := func() -> void:
			if released["done"]:
				return
			released["done"] = true
			_active_bosses = maxi(_active_bosses - 1, 0)
		enemy.died.connect(func(_d : Enemy) -> void: release.call())
		enemy.tree_exited.connect(release)
		return
	if event.unit_count() >= 2 and not enemy.is_midboss:
		if not _chain_rows.has(event):
			var extra := HazardRank.extra_units() if HazardRank.active and _hazard_formation(event) else 0
			_chain_rows[event] = {
				"total": event.unit_count() + extra,
				"gone": 0,
				"killed": 0,
				"ignited_kills": 0,
				"last": Vector2.ZERO,
			}
		var record : Dictionary = _chain_rows[event]
		enemy.died.connect(func(dead : Enemy) -> void:
			if not is_instance_valid(dead) or dead.has_meta(&"self_destruct") or not is_inside_tree():
				return
			record["killed"] += 1
			record["last"] = dead.global_position
			var ss := get_tree().get_first_node_in_group("score_system") as ScoreSystem
			if dead.ignite_kill or dead.killed_by_reflect or (ss != null and ss.is_ignite_kill()):
				record["ignited_kills"] += 1)
		enemy.tree_exited.connect(func() -> void:
			if _finished or not is_inside_tree() or get_tree().current_scene == null:
				return
			record["gone"] += 1
			if record["gone"] >= record["total"]:
				_chain_rows.erase(event)
				if _active_bosses > 0:
					return # ボス戦中は保留
				var ss := get_tree().get_first_node_in_group("score_system") as ScoreSystem
				if ss == null:
					return
				if record["killed"] >= record["total"]:
					ss.on_chain_clear(record["last"], record["ignited_kills"] > 0)
				else:
					ss.break_chain())
		return
	# 単体の中型機・中ボス
	var reward := ScoreReward.of(enemy)
	var is_mid : bool = enemy.is_midboss or (reward != null and reward.score_value >= 300)
	if not is_mid:
		return
	var state := {"killed": false}
	enemy.died.connect(func(dead : Enemy) -> void:
		if dead.has_meta(&"self_destruct"):
			return
		state["killed"] = true
		if _finished or _active_bosses > 0 or not is_inside_tree():
			return
		var ss := get_tree().get_first_node_in_group("score_system") as ScoreSystem
		if ss == null:
			return
		var ignited := dead.ignite_kill or dead.killed_by_reflect or ss.is_ignite_kill()
		ss.on_chain_clear(dead.global_position, ignited))
	enemy.tree_exited.connect(func() -> void:
		if _finished or _active_bosses > 0 or state["killed"] or not is_inside_tree() or get_tree().current_scene == null:
			return
		var ss := get_tree().get_first_node_in_group("score_system") as ScoreSystem
		if ss:
			ss.break_chain())

## 背景のオブジェクトを、画面の上の端のすぐ外に出す(PropEvent)
func spawn_prop(event : PropEvent) -> void:
	if event.scene == null:
		return
	var root := get_tree().current_scene
	var parent : Node2D = root.get_node_or_null(event.parent_path) as Node2D if root else null
	if parent == null:
		parent = get_tree().get_first_node_in_group("ground") as Node2D # 見つからなければ、地面の絵("ground" グループ)に乗せる
	if parent == null:
		push_warning("StageRunner: PropEvent の親 %s が見つかりません (t=%.1f)" % [event.parent_path, event.time])
		parent = root as Node2D
		if parent == null:
			return
	var top := CameraView.visible_rect(parent).position.y
	var top_local := parent.to_local(Vector2(0.0, top)).y
	for i in maxi(event.count, 1):
		var prop := event.scene.instantiate() as Node2D
		parent.add_child(prop)
		# 1両の高さの半分くらい、画面の外から出す
		prop.position = Vector2(event.local_x, top_local - event.spacing * 0.6 - event.spacing * i)
	if debug_log:
		print("[Stage] t=%.1f 背景オブジェクト x%d" % [stage_time, event.count])

func _tag_group(tag : String) -> String:
	return "stage_" + tag

## 敵に tag の印を付けて、倒された数を数える(待機イベントが使う)。列車など、SpawnEvent 以外で出したものも、これを呼ぶ
func register_tag(enemy : Node, tag : String) -> void:
	if tag == "":
		return
	enemy.add_to_group(_tag_group(tag))
	if enemy.has_signal("died"):
		enemy.died.connect(func(_dead) -> void: _kills[tag] = int(_kills.get(tag, 0)) + 1)

## tag の敵が、これまでに倒された数
func kills_of(tag : String) -> int:
	return int(_kills.get(tag, 0))

# ---------------------------------------------------------------- 待機(中ボス・ボス)

## 今の待機(begin_wait)の Tag
var _wait_tag : String = ""

## コンティニューの救済: 決まった待機(中ボスなど)を越えたら、ここから始め直せるように覚える
func _record_checkpoint() -> void:
	if stage == null or stage.continue_checkpoint_tag == "" or _wait_tag != stage.continue_checkpoint_tag:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	_RunState.checkpoint_scene = scene.scene_file_path
	_RunState.checkpoint_time = stage_time + 0.1 # 越えた待機のイベントより、少しだけ後
	if debug_log:
		print("[Stage] 再開の場所を記録 t=%.1f" % _RunState.checkpoint_time)

## コンティニューで、記録したところから始め直した: 難易度によって子機を付けて、知らせる
func _checkpoint_restarted() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	if DifficultyTuning.chosen() <= stage.checkpoint_options_max_difficulty:
		while player.options.size() < stage.checkpoint_options and player.add_option():
			pass
	FloatingText.spawn(get_tree(), player.global_position + Vector2(0, -60), "RESTART", Color(1.0, 0.85, 0.5), 16)

func begin_wait(tag : String, timeout : float, include_trains : bool = false, retreat : bool = false) -> void:
	_wait_group = _tag_group(tag) if tag != "" else "enemy"
	_wait_retreat = retreat
	_wait_trains = include_trains
	if include_trains:
		# 通り過ぎる列車は、急いで画面の外へ去る(中ボスの前など)
		for node in get_tree().get_nodes_in_group("train"):
			if node.has_method("hurry"):
				node.hurry()
	_wait_timeout = timeout
	_wait_elapsed = 0.0
	_waiting = true
	_wait_tag = tag
	if debug_log:
		print("[Stage] 待機 group=%s timeout=%.1f" % [_wait_group, timeout])

## tag の敵を count 体倒すまで、ステージの進行を止める。そのあいだ、event の Loop Events を繰り返す
func begin_kill_wait(event : WaitKillsEvent) -> void:
	_kill_wait = event
	_kill_base = kills_of(event.tag)
	_wait_timeout = event.timeout
	_wait_elapsed = 0.0
	_waiting = true
	_loop_entries.clear()
	var order := 0
	for e in event.loop_events:
		if e == null:
			continue
		for i in e.unit_count():
			_loop_entries.append({"time": e.unit_time(i), "order": order, "event": e, "unit": i})
			order += 1
	_loop_entries.sort_custom(func(a : Dictionary, b : Dictionary) -> bool:
		if is_equal_approx(a["time"], b["time"]):
			return a["order"] < b["order"]
		return a["time"] < b["time"])
	_loop_next = 0
	_loop_time = 0.0
	if debug_log:
		print("[Stage] 撃破待ち %s x%d (繰り返し %d件)" % [event.tag, event.kills, _loop_entries.size()])

func _update_kill_wait(delta : float) -> void:
	_wait_elapsed += delta
	var done := kills_of(_kill_wait.tag) - _kill_base >= _kill_wait.kills
	var timed_out := _wait_timeout > 0.0 and _wait_elapsed >= _wait_timeout
	if done or timed_out:
		_waiting = false
		_kill_wait = null
		if debug_log:
			print("[Stage] 撃破待ち終了 (%s)" % ("達成" if done else "タイムアウト"))
		return
	if _loop_entries.is_empty():
		return
	_loop_time += delta
	while _loop_next < _loop_entries.size() and _loop_entries[_loop_next]["time"] <= _loop_time:
		var entry := _loop_entries[_loop_next]
		_loop_next += 1
		if entry["event"] is WaitClearEvent or entry["event"] is WaitKillsEvent:
			continue # 繰り返しの中では、待機はしない
		entry["event"].execute(self, entry["unit"])
	var length := maxf(_kill_wait.loop_length, 0.5)
	if _loop_time >= length:
		_loop_time -= length
		_loop_next = 0

## 時間切れ: 待っていた敵(ブラックスワンズなど)は、倒されずに画面の外へ帰る(帰った中ボスは _on_midboss_exiting で数える)
func _retreat_waiting_enemies() -> void:
	for node in get_tree().get_nodes_in_group(_wait_group):
		if node is Enemy and not node._is_dead:
			node.retreat()

## 中ボスが消えるとき: 倒されずに帰ったなら、(周を問わず)隠しステージ(Sea Ice)の条件に数える(どのステージの中ボスでもよい)。
## 時間切れで帰らせたときも、動きが終わって自分で飛び去ったときも数える。何機かで出る中ボスは、1回の出現で1回
func _on_midboss_exiting(enemy : Enemy, event : SpawnEvent) -> void:
	if not enemy.escaped or enemy._is_dead or _escaped_midboss_events.has(event):
		return
	_escaped_midboss_events[event] = true
	RunConfig.timeout_retreats += 1
	print("[Stage] 中ボスが帰った 回数=%d" % RunConfig.timeout_retreats)

func _update_wait(delta : float) -> void:
	if _kill_wait:
		_update_kill_wait(delta)
		return
	_wait_elapsed += delta
	var cleared := get_tree().get_nodes_in_group(_wait_group).is_empty()
	if _wait_trains and not get_tree().get_nodes_in_group("train").is_empty():
		cleared = false
	var timed_out := _wait_timeout > 0.0 and _wait_elapsed >= _wait_timeout
	if cleared or timed_out:
		_waiting = false
		if timed_out and not cleared and _wait_retreat:
			_retreat_waiting_enemies()
		if debug_log:
			print("[Stage] 待機終了 (%s)" % ("全滅" if cleared else "タイムアウト"))
		_record_checkpoint()

# ---------------------------------------------------------------- スクロール・演出

func _collect_parallax() -> void:
	_parallax.clear()
	for layer in parallax_layers:
		if layer: # 消したノードの空欄は飛ばす
			_parallax.append(layer)
	if _parallax.is_empty():
		var root := get_tree().current_scene if get_tree().current_scene else owner
		if root:
			for node in root.find_children("*", "Parallax2D", true, false):
				_parallax.append(node as Parallax2D)
	_base_autoscroll.clear()
	for layer in _parallax:
		_base_autoscroll.append(layer.autoscroll)

## スクロール速度を、元の速度の multiplier 倍にする(duration 秒かけて変える)
func set_scroll_speed(multiplier : float, duration : float) -> void:
	# BackgroundScroller は scroll_multiplier を毎フレーム読むので、Parallax2D がなくても倍率は変える
	if _parallax.is_empty() and get_tree().get_nodes_in_group("background_scroller").is_empty():
		push_warning("StageRunner: スクロールする Parallax2D / BackgroundScroller が見つかりません")
	if _scroll_tween:
		_scroll_tween.kill()
	if duration <= 0.0:
		_apply_scroll(multiplier)
		return
	_scroll_tween = create_tween()
	_scroll_tween.tween_method(_apply_scroll, scroll_multiplier, multiplier, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _apply_scroll(multiplier : float) -> void:
	scroll_multiplier = multiplier
	for i in _parallax.size():
		_parallax[i].autoscroll = _base_autoscroll[i] * multiplier

func emit_stage_signal(signal_name : String, text : String) -> void:
	if debug_log:
		print("[Stage] シグナル %s %s" % [signal_name, text])
	stage_signal.emit(signal_name, text)

## 体力が大きい敵(小ボス級)は、雑魚の体力の調整から外す
## 二周目(全難易度)の体力と撃ち方: 雑魚は柔らかく。4面の小ボス(大型機・ピンクの母艦。銀の戦車は除く)は硬くして、長く居座らせる。
## 4面の飛んでいる敵は、画面の下のほうまで来たら撃たない
func _apply_loop2_hp(enemy : Node, event : SpawnEvent, base_hp : int) -> void:
	if RunConfig.loop < 2 or event.is_boss:
		return
	var scene := get_tree().current_scene
	var stage4 := scene != null and scene.scene_file_path.get_file() == "stage4.tscn"
	if stage4 and not GroundUnit.is_ground(enemy):
		enemy.set_meta(&"hold_fire_low", true)
	var scale := 1.0
	if enemy.scene_file_path.get_file() in DifficultyTuning.LOOP2_HP_KEPT:
		return
	if base_hp >= DifficultyTuning.LOOP2_SUB_BOSS_HP_FROM:
		if stage4:
			scale = DifficultyTuning.LOOP2_STAGE4_SUB_BOSS_HP
	elif not event.mini_boss:
		scale = DifficultyTuning.LOOP2_ZAKO_HP
	var hp := enemy.get_node_or_null("HPComponent")
	if hp == null or is_equal_approx(scale, 1.0):
		return
	hp.max_hp = maxi(roundi(hp.max_hp * scale), 1)
	hp.hp = hp.max_hp

func _zako_sized(enemy : Node) -> bool:
	var hp := enemy.get_node_or_null("HPComponent")
	return hp != null and hp.max_hp < 400
