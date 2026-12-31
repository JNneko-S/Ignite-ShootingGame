extends Node
class_name EndingSequence
## ラストステージのエンディング。ステージのシーンに置く(StageRunner の Final Boss Clear Delay は大きくしておき、
## ステージクリアは、このノードが最後に出す)。文字は出さない(演出は光・音・爆発だけ)。
##
##   1. ラスボスの最期(NucleoFinale)が終わるのを待つ
##   2. 緊急事態: 警報が鳴り、画面が赤く明滅し、ステージのあちこちが爆発しはじめる。自機が反転する(下を向く)
##   3. 脱出: 背景が、来た道を逆に流れて、ステージの最初まで戻っていく。追ってきた敵が後ろ(画面の上)から来るので、
##      弾幕を避けながら、オプション(と自機のショット)で撃ち落とす
##   4. ステージの最初(地上の出口)を抜けると雲の上へ。自機は上を向き直し、上から降りてきた母艦のアームに回収される
##   5. 母艦と一緒に飛び去って、白くなり、ゲームクリア(タイトルへ)
##   二周目(全難易度)は、2・3(緊急事態と脱出)の代わりに、ネクサニア・ディザスター戦(_disaster)。倒すと 4 へ。
##   Bエンドの条件を満たしているときは、Union が優先(ディザスターは出ず、2・3 から)
##   Bエンド(GameManager.end_b_conditions_met)のときは、回収されようとした瞬間に、変化が起きる(_b_end_event)

const STAFF_ROLL := "res://GameScene/Ending/staff_roll.tscn"
const _PracticeRun := preload("res://Component/Practice/practice_run.gd")
const INTRO_SCENE := preload("res://GameScene/Intro/stage_intro.tscn")
const ALARM_SOUND := preload("res://Assets/Sounds/Warn/AS_816725_アラーム_警告音（ループ） (1).mp3")
const BEE := preload("res://GameScene/Enemy/Stage4/bee_worker.tscn")
const FORMATION := preload("res://GameScene/Enemy/Stage4/formation_kai.tscn")
const GUNSHIP := preload("res://GameScene/Enemy/Stage4/gunship_kai.tscn")
const BOMBER := preload("res://GameScene/Enemy/Stage4/bomber_kai.tscn")
const M_STRIKE := preload("res://Resources/MovePatterns/Stage4/m4_scramble_strike.tres")
const M_HOLD := preload("res://Resources/MovePatterns/Stage4/m4_scramble_hold.tres")
const M_BOMBER := preload("res://Resources/MovePatterns/Stage4/m4_bomber_down.tres")
## 裏ボス Union(Bエンド)。重い(3D のモデル)ので、Bエンドのときだけ、ラスボスを倒したところで読み込む
const UNION_SCENE := "res://GameScene/Enemy/SECRET/union_boss.tscn"
## 二周目の脱出の代わりに出る、ネクサニア・ディザスターと、その背景
const DISASTER_SCENE := "res://GameScene/Enemy/EmeraldDoom/emerald_doom_v2.tscn"
const _ShaftScroll := preload("res://Component/Stage/shaft_scroll.gd")
## ディザスター戦の背景の速さ(ステージの背景の速さの何倍か)
## ディザスター戦のデバフ: 攻撃力は、イグナイトのこのレベルより上がらない
const DISASTER_POWER_LEVEL_CAP : int = 3
## ディザスターが飛び出すのは撃破の何秒後か・弧を描いて上へ戻る時間(秒)
const DISASTER_EMERGE_AT : float = 1.2
const DISASTER_ARC_TIME : float = 1.8
const DISASTER_SCROLL_SCALE : float = 6.0
const WARNING_SCENE := preload("res://GameScene/UI/warning_display.tscn")
const _BlackWave := preload("res://GameScene/Effect/black_wave.gd")
const _FireFx := preload("res://GameScene/Effect/fire_fx.gd")
const ROAR_SOUNDS : Array[AudioStream] = [
	preload("res://Assets/Sounds/Explosive/AS_833264_フィルターが掛かったような爆破音.mp3"),
	preload("res://Assets/Sounds/Explosive/AS_1373492_爆発／攻撃／破壊／爆破／ドカーン.mp3"),
]
## Union の登場(UnionScene のフォルダ): 母艦が砕ける爆発、噛みつく金属音、叫び声(幼児の叫びを加工したもの + 断末魔)
const MOTHERSHIP_BLAST_SOUND : AudioStream = preload("res://Assets/Sounds/UnionScene/AS_40934_ドーン（リバーヴ長め）破壊系.mp3")
const BITE_SOUNDS : Array[AudioStream] = [
	preload("res://Assets/Sounds/UnionScene/AS_1424516_金属の衝撃音_03.mp3"),
	preload("res://Assets/Sounds/UnionScene/AS_1424517_金属の衝撃音_04.mp3"),
]
const SCREAM_SOUND : AudioStream = preload("res://Assets/Sounds/UnionScene/AS_398219_幼児の叫び.mp3")
const DEATH_CRY_SOUND : AudioStream = preload("res://Assets/Sounds/UnionScene/AS_1041319_シリアス＿断末魔の叫びテイスト.mp3")

## 脱出(ステージの最初まで戻る)にかける時間(秒)
@export var escape_time : float = 40.0
## 緊急事態から、反転して逃げ出すまでの時間(秒)
@export var emergency_time : float = 2.6
## ステージの爆発の間隔(秒)
@export var quake_interval : float = 0.18
## タイトル画面(ゲームクリアのあと)
@export_file("*.tscn") var title_scene : String = "res://title.tscn"
## 裏ボス Union 戦の曲
@export var union_music : AudioStream = preload("res://Assets/Sounds/Music/BGM/Union - Manabu Namiki - Zatsuza Secret.mp3")
## 二周目真ボス ネクサニア・ディザスター戦の曲(登場時に再生、StageBGM側で +4dB 補正＋無空白ループ)
@export var disaster_music : AudioStream = preload("res://Assets/Sounds/Music/BGM/Stage4Round2Boss - Ketsui Original Soundtrack_ NO REMORSE TrueLastBoss.mp3")

var _runner : StageRunner
var _player : Player
var _b_end : bool = false
var _quaking : bool = false
var _alarm_layer : CanvasLayer
var _alarm_rect : ColorRect
var _siren : AudioStreamPlayer
var _intro : Node2D
var _cloud_material : ShaderMaterial
var _cloud_scroll : float = 0.0
var _cloud_speed : float = 0.0
var _cables : Array[Line2D] = []
var _anchors : Array[Node2D] = []
var _cable_reach : float = 0.0
## 自機がアームにぶら下がる度合い(0 = その場、1 = アームの付け根のすぐ下。出撃のときと同じ吊られ方)
var _hang : float = -1.0
var _hang_from : Vector2
## アームの付け根から自機までの長さ(出撃演出の hold_gap と同じ)
const HANG_GAP := 22.0
var _union_scene : PackedScene
## 裏ボス戦が終わった(勝ったら true。負けたら false で、A エンドで終える)
signal union_battle_over(won : bool)
var _union_over : bool = false
## 脱出で自機が下を向いているか(ディザスター戦のあとは、上を向いたまま)
var _flipped : bool = true
var _shaft : Node2D

func _ready() -> void:
	PauseMenu.union_mode = false
	_connect.call_deferred()

func _connect() -> void:
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if _runner:
		_runner.final_boss_defeated.connect(_on_final_boss_defeated, CONNECT_ONE_SHOT)

func _process(delta : float) -> void:
	if _cloud_material:
		_cloud_scroll += _cloud_speed * delta
		_cloud_material.set_shader_parameter("scroll", _cloud_scroll)
	if not _cables.is_empty() and is_instance_valid(_player):
		if _hang >= 0.0 and _anchors.size() == 2 and is_instance_valid(_anchors[0]):
			var below := (_anchors[0].global_position + _anchors[1].global_position) * 0.5 + Vector2(0.0, HANG_GAP)
			_player.global_position = _hang_from.lerp(below, _hang)
		for i in _cables.size():
			var side := -1.0 if i == 0 else 1.0
			var top := _anchors[i].global_position
			var hook := _player.global_position + Vector2(6.0 * side, -8.0) * absf(_player.scale.x)
			_cables[i].points = PackedVector2Array([top, top.lerp(hook, _cable_reach)])

func _on_final_boss_defeated() -> void:
	_dismiss_zako()
	_bullets_to_score() # StageRunner が弾を消すより先に呼ばれる
	var gm := get_tree().current_scene as GameManager
	# Bエンド(裏ボス Union)は、二周目の HARD と ANOTHER だけ。一周目と、EASY・NORMAL は、条件を満たしても A エンド
	_b_end = (gm != null and gm.end_b_conditions_met() and DifficultyTuning.chosen() >= 2) or DebugTools.force_b_end
	DebugTools.force_b_end = false
	_player = get_tree().get_first_node_in_group("player") as Player
	if DebugTools.union_direct:
		# デバッグ: 裏ボス Union 戦へすぐ(緊急事態・脱出を飛ばす)。ラスボスの最期は短くして(NucleoFinale が
		# union_direct を見て縮める)、それが終わるまで、母艦は出さずに待つ
		_b_end = true
		_union_scene = load(UNION_SCENE) as PackedScene
		_quiet_alarm()
		var quick_finale : NucleoFinale = null
		for node in get_tree().current_scene.find_children("*", "", true, false):
			if node is NucleoFinale:
				quick_finale = node
		while is_instance_valid(quick_finale) and not quick_finale.done:
			await get_tree().process_frame
		DebugTools.union_direct = false
		if gm and gm.ignite:
			gm.ignite.value = gm.ignite.max_value() # 脱出のあとと同じく、ゲージは最大
			gm.ignite._update(true)
		if is_instance_valid(_player):
			_player.rotation_degrees = 180.0 # 脱出のあとと同じ向き(回収の場面で、上を向き直す)
		await get_tree().create_timer(1.5, false).timeout
		await _pickup()
		return
	# 1. ラスボスの最期を待つ
	var finale : NucleoFinale = null
	for node in get_tree().current_scene.find_children("*", "", true, false):
		if node is NucleoFinale:
			finale = node
	if _b_end:
		_union_scene = load(UNION_SCENE) as PackedScene # 裏ボスを先に読み込んでおく(画面が揺れている今のうちに)
	# ネクサニア・ディザスターは、二周目なら全難易度で出る。裏ボス Union の条件を満たしていたら、Union が優先
	var disaster := RunConfig.loop >= 2 and not _b_end and not _PracticeRun.active
	if DebugTools.force_disaster:
		DebugTools.force_disaster = false
		disaster = true
		_b_end = false
	if finale and disaster:
		finale.quick = true
	if finale and not finale.done:
		await finale.finished
	else:
		await get_tree().create_timer(5.0, false).timeout
	if disaster:
		await _disaster(finale)
	else:
		await _emergency()
		await _escape()
	await _pickup()

# ---------------------------------------------------------------- 二周目: ネクサニア・ディザスター戦

## ラスボスが爆発した下から、ディザスターが飛び出して、弧を描いて画面の上へ。背景は鉄の通路が下へ高速で流れ続ける。
## 倒すまで続く
func _disaster(finale : NucleoFinale) -> void:
	var tree := get_tree()
	_cap_power(DISASTER_POWER_LEVEL_CAP) # ゲージが最大になる前に掛ける
	_dismiss_zako() # このあと撃てるようになるので、その前に、残った雑魚がいないようにする
	_bullets_to_score()
	_flipped = false
	_quiet_alarm() # 回収の場面が、静める相手
	var view := CameraView.visible_rect(tree.current_scene as CanvasItem)
	var from := Vector2(view.get_center().x, view.position.y + view.size.y * 0.3)
	if is_instance_valid(finale) and finale.get_parent() is Node2D:
		from = (finale.get_parent() as Node2D).global_position
	from.x = clampf(from.x, view.position.x + 80.0, view.end.x - 80.0)
	from.y = clampf(from.y, view.position.y + 120.0, view.position.y + view.size.y * 0.55)
	_white_flash() # 倒した瞬間のフラッシュ。明けたときには、もう通路が流れている
	_start_shaft()
	# 爆発(このあとヌクレオは、NucleoFinale が爆発させ続ける)
	var camera := StageCamera.of(tree.current_scene)
	if camera:
		camera.shake(14.0, 1.0)
	Explosion.spawn(tree, Explosion.WAVE, from, 3.2)
	# ラスボスで止めたイグナイトと射撃を戻して、ゲージは最大から
	var gm := tree.current_scene as GameManager
	if gm and gm.ignite:
		gm.ignite.value = gm.ignite.max_value()
		gm.ignite._update(true)
	if is_instance_valid(_player):
		_player.ignite_locked = false
	EnemyShooter.release_fire()
	# ヌクレオが爆発している最中に、その下から飛び出す
	await tree.create_timer(DISASTER_EMERGE_AT, false).timeout
	var boss := _spawn_disaster()
	if is_instance_valid(boss) and is_instance_valid(_shaft):
		_shaft.follow = boss # ディザスターが動くと、背景も少し動く
	if boss == null:
		return
	# ディザスターが出てきた瞬間に専用曲(他のBGMを確実に止めて単独再生・無空白ループ)を鳴らす
	if disaster_music:
		var started := false
		for node in tree.current_scene.find_children("*", "StageBGM", true, false):
			var bgm := node as StageBGM
			if not started:
				started = true
				bgm.play_special_music(disaster_music)
			else:
				bgm._kill_fade()
				bgm.stop()
	var died := [false]
	boss.died.connect(func(_e : Enemy) -> void:
		_bullets_to_score() # 爆発が弾を消すより先に、アイテムに変える
		died[0] = true, CONNECT_ONE_SHOT)
	var side := -1.0 if from.x > view.get_center().x else 1.0
	var out := from + Vector2(side * 130.0, 150.0)
	out.y = minf(out.y, view.position.y + view.size.y * 0.62) # 自機のいる下のほうまでは行かない
	var full_scale := boss.scale
	var z := boss.z_index
	var burn_left := 0.0
	var nucleo : Node2D = null
	if is_instance_valid(finale):
		nucleo = finale.get_parent() as Node2D
		burn_left = maxf(finale.quick_burn_time - DISASTER_EMERGE_AT, 0.0)
	# ヌクレオより奥(下)に描いて、下からくぐり出るように
	if nucleo and nucleo.get_parent() == boss.get_parent():
		boss.z_index = nucleo.z_index
		boss.get_parent().move_child(boss, nucleo.get_index())
	# 撃ち始め(と、体力が削れ始めるの)は、上に着いてから
	for child in boss.get_children():
		if child.get(&"start_after") != null:
			child.set(&"start_after", burn_left + DISASTER_ARC_TIME + 0.5)
	boss.global_position = from
	boss.scale = full_scale * 0.4
	Explosion.spawn(tree, Explosion.WAVE, from, 2.4)
	if camera:
		camera.shake(10.0, 0.5)
	var burst := boss.create_tween().set_parallel(true)
	burst.tween_property(boss, "global_position", out, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst.tween_property(boss, "scale", full_scale * 0.8, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# ヌクレオが爆発し終わるまで、そこで待つ
	while is_instance_valid(finale) and not finale.burned:
		await tree.process_frame
	# 爆発し終わった: 横へふくらむ弧を描いて、画面の上部の中央へ
	if is_instance_valid(boss):
		burst.kill()
		var home := Vector2(view.get_center().x, view.position.y + 150.0)
		var start := boss.global_position
		var bend_a := start + Vector2(side * 220.0, 40.0)
		var bend_b := home + Vector2(side * 240.0, -20.0)
		boss.z_index = z
		boss.get_parent().move_child(boss, -1)
		var fly := boss.create_tween().set_parallel(true)
		fly.tween_method(func(t : float) -> void:
			if is_instance_valid(boss):
				boss.global_position = start.bezier_interpolate(bend_a, bend_b, home, t), 0.0, 1.0, DISASTER_ARC_TIME)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fly.tween_property(boss, "scale", full_scale, DISASTER_ARC_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# ラスボスの撃破のごほうび(少し遅れて出る)も、自動で回収する
	CinematicSafety.collect_items(tree)
	while not died[0] and is_instance_valid(boss):
		await tree.process_frame
	# 倒した: すぐに曲を止めて、通路を抜けてステージの最初の場所へ
	for node in tree.current_scene.find_children("*", "AudioStreamPlayer", true, false):
		if node is StageBGM:
			(node as StageBGM)._kill_fade()
			(node as StageBGM).stop()
	BulletServerHost.hatch_all_in(tree)
	tree.call_group("enemy_bullet", "vanish", 0.2)
	if gm:
		gm._lock_ignite()
	_cap_power(IgniteGauge.MAX_LEVEL)
	await _arrive_at_start()
	while is_instance_valid(boss):
		await tree.process_frame

## 自機の攻撃力に使うイグナイトのレベルの上限を変える
func _cap_power(level : int) -> void:
	if not is_instance_valid(_player):
		return
	_player.power_level_cap = level
	var gm := get_tree().current_scene as GameManager
	if gm:
		gm._apply_level_stats()

## ラスボスを倒した: ラスボス戦で呼ばれた雑魚は、もう撃たずに消える。
## まだ "enemy" グループに入っていない(出てきたばかりの)雑魚は StageRunner の片付けから漏れて、撃ち続けるので、ここで全部拾う
func _dismiss_zako() -> void:
	for node in get_tree().current_scene.find_children("*", "Enemy", true, false):
		var enemy := node as Enemy
		if enemy == null or enemy._is_dead or enemy.boss_reach_time >= 0.0:
			continue
		for shooter in enemy.find_children("*", "", true, false):
			if shooter is EnemyShooter or shooter is BeamShooter:
				shooter.process_mode = Node.PROCESS_MODE_DISABLED
				shooter.queue_free()
		enemy.remove_from_group("enemy")
		var fade := enemy.create_tween()
		fade.tween_property(enemy, "modulate:a", 0.0, 0.6)
		fade.tween_callback(enemy.queue_free)

## ラスボスを倒した: 残っている敵弾を全部スコアアイテムに変えて、落ちているアイテムも自動で回収する
func _bullets_to_score() -> void:
	CinematicSafety.bullets_to_items(get_tree())
	CinematicSafety.collect_items(get_tree())

## 画面全体の白いフラッシュ
func _white_flash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color(1.0, 1.0, 1.0, GameSettings.flash_scale())
	layer.add_child(rect)
	var fade := layer.create_tween()
	fade.tween_interval(0.05)
	fade.tween_property(rect, "color:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_callback(layer.queue_free)

## 通路の終わりが上から下へ抜けて、ステージの最初の場所が、流れてきて止まる
func _arrive_at_start() -> void:
	var scroller := get_tree().get_first_node_in_group("background_scroller") as BackgroundScroller
	if scroller == null or not is_instance_valid(_shaft):
		return
	var height := CameraView.visible_rect(scroller).size.y
	var time := 2.0 * height / maxf(_shaft.target_speed, 1.0) # 通路と同じ速さで入ってきて、止まる
	scroller.external_control = true
	scroller._looping = false
	var origin := scroller._origin_y
	scroller.position.y = origin - height
	var arrive := create_tween().set_parallel(true)
	arrive.tween_method(func(v : float) -> void:
		scroller.position.y = origin - height + v
		if is_instance_valid(_shaft):
			_shaft.reveal = v, 0.0, height, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arrive.tween_property(_shaft, "target_speed", 0.0, time)
	await arrive.finished
	if is_instance_valid(_shaft):
		_shaft.queue_free()

func _spawn_disaster() -> Enemy:
	if _runner == null or not is_instance_valid(_runner):
		return null
	var scene := load(DISASTER_SCENE) as PackedScene
	var event := SpawnEvent.new()
	event.enemy_scene = scene
	event.is_boss = true
	event.boss_name = "ネクサニア・ディザスター"
	event.boss_phase_thresholds = [0.537, 0.28] as Array[float]
	event.boss_time_bonus = true
	var found : Array = []
	var on_spawn := func(enemy : Enemy, _name : String, _thresholds : Array[float]) -> void: found.append(enemy)
	_runner.boss_spawned.connect(on_spawn)
	_runner.spawn(event, 0)
	_runner.boss_spawned.disconnect(on_spawn)
	if found.is_empty():
		return null
	var boss := found[0] as Enemy
	# 体力は、戦闘曲に合わせたシーンの値のまま(ステージの倍率は掛けない)
	var base := scene.instantiate()
	var base_hp := (base.get_node("HPComponent") as HPComponent).max_hp
	base.free()
	var hp := boss.get_node("HPComponent") as HPComponent
	hp.max_hp = base_hp
	hp.hp = base_hp
	return boss

## 背景: ステージの背景の上(敵や自機より下)に、鉄の通路を重ねて、下へ流し始める
func _start_shaft() -> void:
	var scroller := get_tree().get_first_node_in_group("background_scroller") as BackgroundScroller
	_shaft = _ShaftScroll.new()
	_shaft.z_index = 0 # Scroller のすぐ後ろに置くので、背景の全部より手前、敵や自機より下
	if scroller:
		_shaft.target_speed = scroller.scroll_speed * DISASTER_SCROLL_SCALE
		scroller.get_parent().add_child(_shaft)
		scroller.get_parent().move_child(_shaft, scroller.get_index() + 1)
	else:
		get_tree().current_scene.add_child(_shaft)

# ---------------------------------------------------------------- 2. 緊急事態

## 警報の画面と音を、鳴らさずに用意する(緊急事態を飛ばしたとき。回収の場面が、これを静める)
func _quiet_alarm() -> void:
	_alarm_layer = CanvasLayer.new()
	_alarm_layer.layer = 9
	add_child(_alarm_layer)
	_alarm_rect = ColorRect.new()
	_alarm_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alarm_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_alarm_rect.color = Color(0.9, 0.05, 0.02, 0.0)
	_alarm_layer.add_child(_alarm_rect)
	_siren = AudioStreamPlayer.new()
	_siren.volume_db = -60.0
	add_child(_siren)

func _emergency() -> void:
	var tree := get_tree()
	# 警報と、赤い明滅
	_alarm_layer = CanvasLayer.new()
	_alarm_layer.layer = 9
	add_child(_alarm_layer)
	_alarm_rect = ColorRect.new()
	_alarm_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alarm_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_alarm_rect.color = Color(0.9, 0.05, 0.02, 0.0)
	_alarm_layer.add_child(_alarm_rect)
	var pulse := create_tween().set_loops()
	pulse.tween_property(_alarm_rect, "color:a", 0.28, 0.35).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_alarm_rect, "color:a", 0.04, 0.35).set_trans(Tween.TRANS_SINE)
	_siren = AudioStreamPlayer.new()
	_siren.stream = ALARM_SOUND
	_siren.volume_db = -6.0
	_siren.bus = &"SFX"
	add_child(_siren)
	_siren.play()
	_siren.finished.connect(_siren.play)
	# ステージが爆発しはじめる
	_quaking = true
	_quake()
	var camera := StageCamera.of(get_tree().current_scene)
	if camera:
		camera.shake(8.0, emergency_time)
	await tree.create_timer(emergency_time * 0.6, false).timeout
	# 自機が反転する(下を向いて、逃げる向きへ)
	if is_instance_valid(_player):
		var turn := create_tween()
		turn.tween_property(_player, "rotation_degrees", 180.0, 0.5).from(0.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tree.create_timer(emergency_time * 0.4, false).timeout

## ステージのあちこちが爆発し続ける(画面の中のランダムな所。ときどき大きいもの)
func _quake() -> void:
	var tree := get_tree()
	while _quaking and is_inside_tree():
		var view := CameraView.visible_rect(get_tree().current_scene as CanvasItem)
		var at := Vector2(randf_range(view.position.x, view.end.x), randf_range(view.position.y, view.end.y))
		if is_instance_valid(_player) and at.distance_to(_player.global_position) < 60.0:
			at.y -= 120.0 # 自機に重ねない(見えにくくしない)
		var big := randf() < 0.12
		Explosion.spawn(tree, Explosion.WAVE if big else (Explosion.EXPLOSIVE if randf() < 0.4 else Explosion.ZAKO), at, randf_range(1.6, 2.4) if big else randf_range(0.9, 1.6))
		if big:
			var camera := StageCamera.of(get_tree().current_scene)
			if camera:
				camera.shake(6.0, 0.3)
		await tree.create_timer(quake_interval * randf_range(0.6, 1.4), false).timeout

# ---------------------------------------------------------------- 3. 脱出

func _escape() -> void:
	var tree := get_tree()
	EnemyShooter.release_fire() # 追ってくる敵は撃ってくる
	# 脱出のあいだは、イグナイトを思いきり使えるように、ゲージを最大にする
	var gm := tree.current_scene as GameManager
	if gm and gm.ignite:
		gm.ignite.value = gm.ignite.max_value()
		gm.ignite._update(true)
	# ラスボスを倒したところで止めていたイグナイトを、脱出のあいだだけ使えるようにする
	if is_instance_valid(_player):
		_player.ignite_locked = false
	var scroller := tree.get_first_node_in_group("background_scroller") as BackgroundScroller
	var back : Tween = scroller.run_back(escape_time) if scroller else null
	# 追ってくる敵(後ろ = 画面の上から)
	var waves : Array = [
		[2.0, BEE, null, 8, 0.12, Vector2(-150, 0), Vector2(42, 0), 0],
		[6.0, FORMATION, M_STRIKE, 8, 0.16, Vector2(-30, 0), Vector2(20, 4), 3],
		[10.0, GUNSHIP, M_HOLD, 2, 0.4, Vector2(-130, 0), Vector2(260, 0), 3],
		[13.0, BEE, null, 10, 0.1, Vector2(160, 0), Vector2(-36, 0), 0],
		[17.0, BOMBER, M_BOMBER, 4, 0.0, Vector2(-180, 0), Vector2(120, 0), 0],
		[21.0, FORMATION, M_STRIKE, 10, 0.13, Vector2(-160, 0), Vector2(35, 3), 3],
		[25.0, BEE, null, 12, 0.09, Vector2(-170, 0), Vector2(31, 0), 0],
		[28.0, GUNSHIP, M_HOLD, 2, 0.4, Vector2(-130, 0), Vector2(260, 0), 3],
		[31.0, BEE, null, 10, 0.1, Vector2(160, 0), Vector2(-36, 0), 0],
	]
	# ANOTHER: 追っ手を増やして、すき間をふさぐ(そこそこ難しく)
	if HazardRank.active:
		waves += [
			[4.0, BEE, null, 10, 0.1, Vector2(170, 0), Vector2(-34, 0), 0],
			[8.5, FORMATION, M_STRIKE, 8, 0.14, Vector2(150, 0), Vector2(-24, 4), 3],
			[11.5, BOMBER, M_BOMBER, 3, 0.0, Vector2(-120, 0), Vector2(120, 0), 0],
			[15.0, GUNSHIP, M_HOLD, 2, 0.4, Vector2(-100, 0), Vector2(200, 0), 3],
			[19.0, BEE, null, 14, 0.08, Vector2(-170, 0), Vector2(26, 0), 0],
			[23.0, FORMATION, M_STRIKE, 12, 0.11, Vector2(160, 0), Vector2(-30, 3), 3],
			[26.5, BOMBER, M_BOMBER, 4, 0.0, Vector2(-180, 0), Vector2(120, 0), 0],
			[33.0, GUNSHIP, M_HOLD, 2, 0.4, Vector2(-130, 0), Vector2(260, 0), 3],
			[35.0, BEE, null, 12, 0.08, Vector2(-160, 0), Vector2(30, 0), 0],
		]
	for wave in waves:
		_spawn_later(wave)
	if back:
		await back.finished
	else:
		await tree.create_timer(escape_time, false).timeout
	# 雲の上へ出たら(回収の演出)、また使えなくする
	if gm:
		gm._lock_ignite()
	elif is_instance_valid(_player):
		_player.ignite_locked = true

func _spawn_later(wave : Array) -> void:
	await get_tree().create_timer(wave[0], false).timeout
	if _runner == null or not is_instance_valid(_runner):
		return
	var event := SpawnEvent.new()
	event.enemy_scene = wave[1]
	event.move_pattern = wave[2]
	event.count = wave[3]
	event.interval = wave[4]
	event.offset = wave[5]
	event.offset_step = wave[6]
	event.emerge = wave[7]
	event.alternate_mirror = wave[1] == FORMATION
	for i in event.unit_count():
		if i > 0:
			await get_tree().create_timer(event.interval, false).timeout
		_runner.spawn(event, i)

# ---------------------------------------------------------------- 4. 雲の上へ・母艦に回収

func _pickup() -> void:
	var tree := get_tree()
	_quaking = false
	# 残っている敵は去る(消える)
	for node in tree.get_nodes_in_group("enemy"):
		if node is Node2D:
			var fade := (node as Node2D).create_tween()
			fade.tween_property(node, "modulate:a", 0.0, 0.6)
			fade.tween_callback(node.queue_free)
	BulletServerHost.hatch_all_in(tree)
	tree.call_group("enemy_bullet", "vanish", 0.2)
	EnemyShooter.hold_fire(60.0)
	# 警報が止む
	var calm := create_tween().set_parallel(true)
	calm.tween_property(_alarm_rect, "modulate:a", 0.0, 1.2)
	calm.tween_property(_siren, "volume_db", -60.0, 1.5)
	# 雲の上へ(出撃のときの雲と母艦を、もう一度出す)
	_build_sky()
	var view := CameraView.visible_rect(get_tree().current_scene as CanvasItem)
	_cloud_speed = 0.9
	if HazardRank.active:
		_darken_sky(0.4, false) # ANOTHER: 雲が黒い
	var sky := create_tween().set_parallel(true)
	sky.tween_method(_set_cloud.bind("sky_alpha"), 0.0, 1.0, 1.6)
	sky.tween_method(_set_cloud.bind("coverage"), 0.0, 0.55, 2.0)
	# 自機は操作をやめ、上を向き直して、画面の下のほうへ
	if is_instance_valid(_player):
		_player.set_physics_process(false)
		var settle := create_tween().set_parallel(true)
		if _flipped:
			settle.tween_property(_player, "rotation_degrees", 360.0, 0.6).from(180.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		settle.tween_property(_player, "global_position", Vector2(view.get_center().x, view.end.y - view.size.y * 0.22), 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tree.create_timer(1.8, false).timeout
	if is_instance_valid(_shaft):
		_shaft.queue_free() # 空に隠れたので、片付ける
	if _b_end:
		HudFader.cinematic(tree, true, 0.6) # Bエンド: 母艦が来るところから、Union が咆哮し終わるまで、UI を全部隠す
	# 母艦が上から降りてくる
	var mothership := _intro.get_node("Mothership") as Node2D
	var stop := Vector2(view.get_center().x, view.position.y + view.size.y * 0.25)
	mothership.global_position = stop + Vector2(0.0, -view.size.y * 0.7)
	mothership.visible = true
	var descend := create_tween()
	descend.tween_property(mothership, "global_position", stop, 2.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await descend.finished
	# アームが伸びて、自機をつかむ
	for cable in _cables:
		cable.visible = true
	var reach := create_tween()
	reach.tween_property(self, "_cable_reach", 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await reach.finished
	ScreenFlash.play(tree, 0.25)
	if _b_end:
		await _b_end_event(mothership)
		return
	# 自機を引き上げて、母艦と一緒に飛び去る
	# (アームの付け根のすぐ下まで巻き上げ、そのあとは母艦にぶら下がったまま動く)
	_hang_from = _player.global_position
	_hang = 0.0
	var lift := create_tween()
	lift.tween_property(self, "_hang", 1.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await lift.finished
	var away := create_tween().set_parallel(true)
	away.tween_property(mothership, "global_position:y", stop.y - view.size.y * 1.3, 2.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	away.tween_property(self, "_cloud_speed", 4.0, 2.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	if RunConfig.loop == 1:
		_a_end_caption()
	# 雲の上で、リザルト画面(ボーナスの集計もここ。スコアボードへの記録も)。機体が上へ抜けたところで出す
	await _show_result(1.8)
	# 5. 白くなって、ゲームクリア
	var white := ColorRect.new()
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.color = Color(1.0, 1.0, 1.0, 0.0)
	_alarm_layer.layer = 90
	_alarm_layer.add_child(white)
	var fade_white := create_tween()
	fade_white.tween_property(white, "color:a", 1.0, 2.0)
	await fade_white.finished
	await tree.create_timer(1.0, false).timeout
	_set_banner()
	_enter_second_loop_if_allowed()
	_to_staff_roll()

## ノーコンティニューの一周目なら、二周目(Another Round)へ: 自機と点数を覚えて、タイトルで合図を見せてから一面へ(A エンド)
func _enter_second_loop_if_allowed() -> void:
	if RunConfig.can_enter_second_loop():
		StageCarry.save(get_tree())
		Achievements.on_loop2_entered(RunConfig.difficulty)
		RunConfig.loop = 2
		RunConfig.reset_loop_stats(false) # エンドBの条件は、周ごとに数え直す
		if HazardRank.active:
			HazardRank.start_black_loop() # ANOTHER の二周目は BLACK ANOTHER
		TitleScreen.another_round_pending = true

## 一周目の A エンド: 母艦で帰るとき、画面の右下に「A END...任務を遂行し、記録は抹消される。」。
## リザルト画面(95)の下、白くなる幕(90)の上に出す(リザルトが閉じたあと、白くなる中にも残る)
const A_END_CAPTION := "A END...任務を遂行し、記録は抹消される。"
func _a_end_caption() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 94
	add_child(layer)
	var label := Label.new()
	var settings := LabelSettings.new()
	settings.font = preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")
	settings.font_size = 12
	settings.font_color = Color(0.1, 0.07, 0.07)
	settings.outline_size = 5
	settings.outline_color = Color(1.0, 0.98, 0.94)
	label.label_settings = settings
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.text = ""
	layer.add_child(label)
	var view := get_viewport().get_visible_rect().size
	label.size = Vector2(view.x - 12.0, 20.0)
	label.position = Vector2(0.0, view.y - 30.0)
	# 1文字ずつ打ち出す(右下に、記録を書き残すように)
	var typing := create_tween()
	typing.tween_method(func(n : int) -> void: label.text = A_END_CAPTION.substr(0, n), 0, A_END_CAPTION.length(), 1.6)

## Bエンド: 回収されようとした瞬間、画面の横から裏ボス Union が母艦を貫いて壊す。
## Union は弧を描いて戻り、画面の上の真ん中で止まる → 黒い WARNING → 口を開いて叫ぶ(画面が揺れ、黒い波動) → 裏ボス戦。
## 倒すと、クリア(ボーナスの集計 → スタッフロール)
func _b_end_event(mothership : Node2D) -> void:
	var tree := get_tree()
	var view := CameraView.visible_rect(get_tree().current_scene as CanvasItem)
	BossGauge.hold_next_intro = true # ボスのゲージは、咆哮が終わってから出す
	var union := _spawn_union()
	if union == null:
		BossGauge.hold_next_intro = false
		HudFader.cinematic(tree, false, 0.3)
		push_warning("EndingSequence: Union を出せませんでした")
		await _plain_b_end()
		return
	Achievements.on_hidden_boss_appeared()
	var ub := union.get_node_or_null("UnionBoss")
	var uview := union.get_node_or_null("UnionView")
	var height := mothership.global_position.y + 10.0
	union.global_position = Vector2(view.position.x - 240.0, height)
	_darken_sky(0.9) # Union が来る: 空が一気に暗く、禍々しくなる
	# 一瞬の静けさ: 母艦が赤く明滅する
	var flicker := create_tween().set_loops(2)
	flicker.tween_property(mothership, "modulate", Color(2.0, 0.3, 0.3), 0.04)
	flicker.tween_property(mothership, "modulate", Color.WHITE, 0.04)
	await tree.create_timer(0.18, false).timeout
	# 1. 横向きになって、残像を引きながら超高速で何度も突っ込み、母艦を一瞬で食い荒らす(最後のひと噛みで母艦が砕け散る)
	var bites := [
		[-1.0, 0.0, 0.0], # [来る側(-1 = 左から), 入る高さのずれ, 出る高さのずれ]
		[1.0, -26.0, -10.0],
		[-1.0, 46.0, -34.0],
		[1.0, 18.0, 30.0],
		[-1.0, -8.0, 6.0],
	]
	var union_z := union.z_index
	union.z_index = 8 # 母艦より手前で噛みつく
	for i in bites.size():
		var bite : Array = bites[i]
		await _union_bite(union, uview, mothership, view, float(bite[0]), float(bite[1]), float(bite[2]), i == bites.size() - 1)
	union.z_index = union_z
	var maw_glow := union.get_node_or_null("MawGlow")
	if maw_glow:
		maw_glow.queue_free()
	if is_instance_valid(_intro):
		_intro.z_index = -1 # 雲の空を Union の後ろへ(ステージの背景と同じ高さ。あとから足したので、地面よりは手前)
	await tree.create_timer(0.10, false).timeout
	# 2. 正面を向き直し、口を閉じて素早く弧を描いて画面の上の真ん中で止まる
	var home := Vector2(view.get_center().x, view.position.y + view.size.y * 0.24)
	var from := Vector2(view.end.x + 200.0, view.position.y + view.size.y * 0.55)
	var bend := Vector2(view.end.x - view.size.x * 0.05, view.position.y - view.size.y * 0.15)
	union.global_position = from
	if uview:
		uview.set_facing(-90.0)
		uview.set_facing(0.0, 0.45)
		uview.play(&"Close", 0.12)
	var arc := create_tween()
	arc.tween_method(func(t : float) -> void:
		if is_instance_valid(union):
			union.global_position = from.lerp(bend, t).lerp(bend.lerp(home, t), t), 0.0, 1.0, 0.55)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await arc.finished
	# 3. 黒い WARNING(破壊の勢いのまま手短に出す)
	await _black_warning()
	# 4. 通常速度に戻って口を開き、叫ぶ → 叫び終わった瞬間に曲が流れて即戦闘!
	await _roar(union, uview)
	get_tree().call_group("boss_gauge", "release_intro")
	HudFader.cinematic(tree, false, 0.22)
	# 5. 裏ボス戦。負けたら(残機が尽きたら)、ゲームオーバーにせず A エンドで終える
	var gm := get_tree().current_scene as GameManager
	if gm:
		gm.game_over_handler = _on_union_lost.bind(union)
	union.died.connect(func(_e : Enemy) -> void:
		if not _union_over:
			_union_over = true
			PauseMenu.union_mode = false
			for node in tree.current_scene.find_children("*", "AudioStreamPlayer", true, false):
				if node is StageBGM or node is MusicClock or node.is_in_group(&"bgm"):
					if node is StageBGM:
						(node as StageBGM)._kill_fade()
					(node as AudioStreamPlayer).stop()
			union_battle_over.emit(true), CONNECT_ONE_SHOT)
	_start_union_fight(union, ub, home)
	var won : bool = await union_battle_over
	if gm:
		gm.game_over_handler = Callable()
	if won:
		Achievements.unlock("b_end")
		Achievements.on_hidden_boss_defeated()
		# Union は倒れない。不死鳥を品定めし終えて、共鳴し、どこかへ飛び去る。
		# 不死鳥は、母艦(組織)にも記録にも縛られず、炎をまとって自由に飛び立つ
		await _union_departs(union)
		await _phoenix_unbound()
	else:
		await tree.create_timer(2.5, false).timeout
	if _runner:
		_runner.stage_cleared.emit()
	await tree.create_timer(4.0, false).timeout
	var white := ColorRect.new()
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.color = Color(1.0, 1.0, 1.0, 0.0)
	_alarm_layer.layer = 90
	_alarm_layer.add_child(white)
	var fade_white := create_tween()
	fade_white.tween_property(white, "color:a", 1.0, 2.0)
	await fade_white.finished
	await tree.create_timer(1.0, false).timeout
	_set_banner()
	if not won:
		_enter_second_loop_if_allowed() # 負けたら A エンドと同じ
	_to_staff_roll()

## 裏ボス戦で負けた(残機が尽きた): Union は去り、ゲームオーバーにはせず、A エンドとしてクリアにする
func _on_union_lost(union : Enemy) -> void:
	if _union_over:
		return
	_union_over = true
	var tree := get_tree()
	EnemyShooter.hold_fire(60.0)
	BulletServerHost.hatch_all_in(tree)
	tree.call_group("enemy_bullet", "vanish", 0.2)
	if is_instance_valid(union) and not union._is_dead:
		var hp := union.get_node_or_null("HPComponent") as HPComponent
		if hp:
			hp.damage_lock = true
		for node in union.find_children("*", "", true, false):
			if node is EnemyShooter:
				(node as EnemyShooter).suppressed = true
				(node as EnemyShooter).stop()
		var ub := union.get_node_or_null("UnionBoss")
		if ub:
			ub.set_physics_process(false)
		var leave := union.create_tween().set_parallel(true)
		leave.tween_property(union, "global_position:y", union.global_position.y - 520.0, 2.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		leave.tween_property(union, "modulate:a", 0.0, 2.2)
		leave.chain().tween_callback(union.queue_free)
	PauseMenu.union_mode = false
	union_battle_over.emit(false)

## Bエンドの結末(1): Union は倒れない。不死鳥を見つめ、共鳴して(同じ"コア"から生まれた双子)、
## 品定めを終えたように正面を向き直し、空を明るく戻して、どこかへ飛び去る
func _union_departs(union : Enemy) -> void:
	var tree := get_tree()
	EnemyShooter.hold_fire(60.0)
	BulletServerHost.hatch_all_in(tree)
	tree.call_group("enemy_bullet", "vanish", 0.3)
	HudFader.cinematic(tree, true, 0.8)
	if is_instance_valid(_player):
		_player.set_physics_process(false) # ここからは演出(自機は動かさない)
		_player.ignite_locked = true
	if not is_instance_valid(union):
		return
	var ub := union.get_node_or_null("UnionBoss")
	if ub:
		ub.set_physics_process(false)
	var uview := union.get_node_or_null("UnionView")
	# 撃ち負けて、止まる(黒い波動は UnionBoss._on_died が出す)。それから、不死鳥のほうを見る
	var drift := union.create_tween()
	drift.tween_property(union, "global_position:y", union.global_position.y - 18.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tree.create_timer(1.8, false).timeout
	if uview and is_instance_valid(union) and is_instance_valid(_player):
		uview.face_screen((_player.global_position - union.global_position).normalized(), 1.0)
	await tree.create_timer(1.3, false).timeout
	# 共鳴: 炎の輪と黒い輪が、だんだん同じ拍で広がる。最後に、ひとつに重なって光る
	await _resonate(union)
	if not is_instance_valid(union):
		return
	# 認めた: 正面を向き直す。空が明るく戻る
	if uview:
		uview.face_screen(Vector2.ZERO, 0.8)
		uview.play(&"Idle", 0.3)
	_restore_sky(3.5)
	await tree.create_timer(1.2, false).timeout
	# 飛び去る: 少し沈んでから、弧を描いて右上の空へ(残像を引いて)
	var view := CameraView.visible_rect(tree.current_scene as CanvasItem)
	var from := union.global_position
	var bend := Vector2(from.x - view.size.x * 0.12, from.y + 40.0)
	var to := Vector2(view.end.x + 280.0, view.position.y - 280.0)
	if uview:
		uview.face_screen((to - bend).normalized(), 0.7)
	_play_sfx(ROAR_SOUNDS[0], 0.75, -10.0)
	var fly := create_tween()
	fly.tween_method(func(t : float) -> void:
		if is_instance_valid(union):
			union.global_position = from.lerp(bend, t).lerp(bend.lerp(to, t), t), 0.0, 1.0, 3.0)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var t := 0.0
	while fly.is_running() and is_instance_valid(union):
		if t > 0.5 and uview:
			_spawn_ghost(uview.snapshot(), uview.sprite_scale(), union.global_position, uview.sprite_rotation())
		await tree.create_timer(0.06, false).timeout
		t += 0.06
	if is_instance_valid(union):
		union.queue_free()

## 不死鳥と Union の共鳴(イグナイトのたびに起きていたもの)
func _resonate(union : Enemy) -> void:
	var tree := get_tree()
	if not is_instance_valid(_player):
		return
	# 二つをつなぐ、細い光の糸(炎の色 → 紫)
	var thread := Line2D.new()
	thread.width = 0.0
	thread.z_as_relative = false
	thread.z_index = 39
	thread.begin_cap_mode = Line2D.LINE_CAP_ROUND
	thread.end_cap_mode = Line2D.LINE_CAP_ROUND
	var grad := Gradient.new()
	grad.set_color(0, Color(1.6, 0.7, 0.2, 0.9))
	grad.set_color(1, Color(0.8, 0.2, 1.2, 0.9))
	thread.gradient = grad
	tree.current_scene.add_child(thread)
	var beats : Array[float] = [1.0, 0.8, 0.6, 0.45]
	for i in beats.size():
		if not is_instance_valid(union) or not is_instance_valid(_player):
			break
		var last := i == beats.size() - 1
		var size := 1.0 + 0.35 * i
		_FlameRing.spawn(tree, _player.global_position, (130.0 + 40.0 * i) * (2.0 if last else 1.0), 0.9, Color(1.6, 0.6, 0.15))
		_BlackWave.spawn(tree, union.global_position, (150.0 + 40.0 * i) * (2.0 if last else 1.0), 0.9, 18.0 + 6.0 * i)
		_FireFx.flame_burst(tree, _player.global_position, size)
		_play_sfx(MOTHERSHIP_BLAST_SOUND, 1.5 + 0.12 * i, -16.0 + 3.0 * i)
		if last:
			ScreenFlash.play(tree, 0.6)
			var camera := StageCamera.of(tree.current_scene)
			if camera:
				camera.shake(6.0, 0.5)
		var pulse := create_tween()
		pulse.tween_method(func(k : float) -> void:
			if is_instance_valid(thread) and is_instance_valid(union) and is_instance_valid(_player):
				thread.points = PackedVector2Array([_player.global_position, union.global_position])
				thread.width = (2.0 + 4.0 * i) * (1.0 - k) + 1.0, 0.0, 1.0, beats[i])
		await pulse.finished
	var gone := thread.create_tween()
	gone.tween_property(thread, "modulate:a", 0.0, 0.6)
	gone.tween_callback(thread.queue_free)

## Bエンドの結末(2): 不死鳥は、記録にも組織にも縛られない、本当の意味での「不死鳥」になる。
## 炎の翼を広げて、空の上へ飛び立つ。隠し機体(COMPASS:32)なら、その前に、緑のソナーの幻が消えて、本物の機体になる
func _phoenix_unbound() -> void:
	var tree := get_tree()
	if not is_instance_valid(_player):
		await tree.create_timer(2.0, false).timeout
		return
	var view := CameraView.visible_rect(tree.current_scene as CanvasItem)
	var spot := Vector2(view.get_center().x, view.end.y - view.size.y * 0.3)
	var settle := create_tween()
	settle.tween_property(_player, "global_position", spot, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await settle.finished
	await tree.create_timer(0.4, false).timeout
	if _player is CompassPlayer:
		await _compass_becomes_real()
	# 炎が噴き上がり、翼のかたちに広がる
	ScreenFlash.play(tree, 0.45)
	_play_sfx(ROAR_SOUNDS[1], 1.3, -8.0)
	_FlameRing.spawn(tree, _player.global_position, 300.0, 1.2, Color(1.8, 0.75, 0.2))
	for i in 16:
		if not is_instance_valid(_player):
			return
		var k := float(i) / 15.0
		for side in [-1.0, 1.0]:
			# 翼: 横へ広がりながら、先は上へ反り上がる
			var wing := Vector2(side * (14.0 + 70.0 * k), 6.0 - 40.0 * k * k + 18.0 * sin(k * PI))
			_FireFx.flame_burst(tree, _player.global_position + wing, 1.0 + k)
		await tree.create_timer(0.03, false).timeout
	await tree.create_timer(0.7, false).timeout
	# 飛び立つ: 加速して、炎の尾を引きながら、空の上へ
	var rise := create_tween().set_parallel(true)
	rise.tween_property(_player, "global_position:y", view.position.y - 160.0, 1.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	rise.tween_property(self, "_cloud_speed", 4.5, 1.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	while rise.is_running() and is_instance_valid(_player):
		_FireFx.flame_burst(tree, _player.global_position + Vector2(randf_range(-5.0, 5.0), 14.0), 1.2)
		await tree.create_timer(0.035, false).timeout
	await tree.create_timer(0.8, false).timeout

## 隠し機体: 緑のソナーの幻が、上から下へ消えていき、本物の機体の色になる
func _compass_becomes_real() -> void:
	var tree := get_tree()
	var sprite := _player.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null or not (sprite.material is ShaderMaterial):
		return
	var mat := (sprite.material as ShaderMaterial).duplicate() as ShaderMaterial # 共有の素材は書き換えない
	sprite.material = mat
	# 乱れが強くなり、ソナーの輪が何度も広がる
	var shake := create_tween()
	shake.tween_method(func(v : float) -> void: mat.set_shader_parameter("glitch", v), 0.6, 1.0, 1.0)
	for i in 3:
		_FlameRing.spawn(tree, _player.global_position, 90.0 + 30.0 * i, 0.7, Color(0.35, 1.4, 0.55))
		await tree.create_timer(0.35, false).timeout
	# 本物へ: 明るい緑の線が、上から下へ通り抜ける
	var reveal := create_tween()
	reveal.tween_method(func(v : float) -> void: mat.set_shader_parameter("reveal", v), 0.0, 1.0, 1.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await reveal.finished
	sprite.material = null
	ScreenFlash.play(tree, 0.35)
	_FlameRing.spawn(tree, _player.global_position, 200.0, 0.8, Color(1.6, 1.6, 1.6))
	await tree.create_timer(0.6, false).timeout

## 空の色を、ふつう(暗くする前)へ戻す
func _restore_sky(time : float) -> void:
	if _cloud_material == null:
		return
	var defaults := {
		"sky_color": Color(0.17, 0.21, 0.23),
		"cloud_color": Color(0.94, 0.95, 0.97),
		"shadow_color": Color(0.42, 0.46, 0.5),
	}
	var tween := create_tween().set_parallel(true)
	for param in defaults:
		var current = _cloud_material.get_shader_parameter(param)
		if not current is Color:
			continue
		tween.tween_method(func(c : Color) -> void: _cloud_material.set_shader_parameter(param, c),
			current, defaults[param], time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## 広がって消える、光の輪(共鳴・炎の翼・ソナー)
class _FlameRing extends Node2D:
	var max_radius : float = 150.0
	var life : float = 0.9
	var color : Color = Color.WHITE
	var _t : float = 0.0

	static func spawn(tree : SceneTree, at : Vector2, radius : float, time : float, tint : Color) -> void:
		if tree == null or tree.current_scene == null:
			return
		var ring := _FlameRing.new()
		ring.max_radius = radius
		ring.life = time
		ring.color = tint
		ring.z_as_relative = false
		ring.z_index = 40
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		ring.material = mat
		tree.current_scene.add_child(ring)
		ring.global_position = at

	func _process(delta : float) -> void:
		_t += delta
		if _t >= life:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_t / life, 0.0, 1.0)
		var r := max_radius * (1.0 - pow(1.0 - k, 3.0))
		var fade := 1.0 - k
		draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, 0.08 * fade))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(color.r, color.g, color.b, 0.8 * fade), 3.0 + 9.0 * fade, true)
		draw_arc(Vector2.ZERO, r * 0.92, 0.0, TAU, 64, Color(color.r, color.g, color.b, 0.35 * fade), 2.0, true)

## Union を出す(StageRunner から、ボスとして出す。HP のゲージが出る)
func _spawn_union() -> Enemy:
	if _union_scene == null:
		_union_scene = load(UNION_SCENE) as PackedScene
	if _union_scene == null or _runner == null:
		return null
	var event := SpawnEvent.new()
	event.enemy_scene = _union_scene
	event.is_boss = true
	event.boss_name = "UNION"
	event.boss_phase_thresholds = [0.66, 0.33]
	event.tag = "union"
	var spawned : Array[Enemy] = []
	var grab := func(enemy : Enemy, _boss_name : String, _t : Array[float]) -> void: spawned.append(enemy)
	_runner.boss_spawned.connect(grab)
	_runner.spawn(event, 0)
	_runner.boss_spawned.disconnect(grab)
	if spawned.is_empty():
		for node in get_tree().get_nodes_in_group("enemy"):
			if node is Enemy and node.scene_file_path == UNION_SCENE:
				spawned.append(node)
	if spawned.is_empty():
		return null
	var union := spawned[0]
	# 倒しても爆発しない(Bエンドでは、品定めを終えて飛び去る: _union_departs)
	union.keep_after_death = true
	var boom := DeathExplosion.of(union)
	if boom:
		union.remove_child(boom)
		boom.queue_free()
	# ボスの登場の演出(ふつうのボス用)は使わない
	for child in union.get_children():
		if child is BossEntranceFx:
			child.queue_free()
	return union

## Union が横向きで、残像を引きながら画面を横切り、通りがけに母艦を噛みちぎる(1回分)。
## side: -1 なら左から右へ、1 なら右から左へ。dy_in / dy_out: 入る・出る高さ(母艦からのずれ)。
## final: 最後のひと噛み(母艦が砕けて墜ちる)
func _union_bite(union : Enemy, uview : Node, mothership : Node2D, view : Rect2, side : float,
		dy_in : float, dy_out : float, final : bool) -> void:
	var tree := get_tree()
	if not is_instance_valid(union):
		return
	var center := mothership.global_position
	var start := Vector2(view.position.x - 220.0 if side < 0.0 else view.end.x + 220.0, center.y + dy_in)
	var finish := Vector2(view.end.x + 220.0 if side < 0.0 else view.position.x - 220.0, center.y + dy_out)
	union.global_position = start
	if uview:
		uview.set_facing(90.0 if side < 0.0 else -90.0) # 進む向きに、口を向ける
		uview.set_jaw(1.0, 0.75)
	# 向きを変えた姿が描かれるのを待ってから、残像の絵を撮る
	await tree.process_frame
	await tree.process_frame
	var ghost : Texture2D = uview.snapshot() if uview else null
	var ghost_scale : Vector2 = uview.sprite_scale() if uview else Vector2.ONE
	var travel := (finish - start).normalized()
	var maw := _maw_glow(union)
	maw.position = travel * 42.0
	var time := 0.30 if final else 0.22 # 破壊行動を超高速化!
	var t := 0.0
	var bitten := false
	var ghost_wait := 0.0
	var snap_wait := 0.05
	while t < time and is_instance_valid(union):
		var delta := get_process_delta_time()
		t += delta
		var k := clampf(t / time, 0.0, 1.0)
		var e := 0.5 - 0.5 * cos(PI * k) # 真ん中(母艦)で、いちばん速い
		union.global_position = start.lerp(finish, e)
		if uview:
			if e < 0.42:
				uview.set_jaw(1.0, 0.75) # 大きく開いて迫る
			elif e < 0.5:
				uview.set_jaw(1.0, lerpf(0.75, 0.0, (e - 0.42) / 0.08)) # 噛む
			else:
				uview.set_jaw(1.0, 0.32 * absf(sin(t * 48.0))) # 噛み砕きながら去る
			maw.modulate.a = clampf(uview.jaw().y / 0.75, 0.0, 1.0)
		if not bitten and e >= 0.5:
			bitten = true
			_bite_hit(mothership, union.global_position, travel, final)
		# 残像
		ghost_wait -= delta
		snap_wait -= delta
		if ghost_wait <= 0.0:
			ghost_wait = 0.015
			if snap_wait <= 0.0 and uview:
				snap_wait = 0.05
				ghost = uview.snapshot()
			_spawn_ghost(ghost, ghost_scale, union.global_position)
		await tree.process_frame

## 口の奥の光: 開いたあごのすき間から、深紅の光がのぞく(黒い太陽の上、Union の姿の下)
func _maw_glow(union : Enemy) -> Sprite2D:
	var glow := union.get_node_or_null("MawGlow") as Sprite2D
	if glow:
		return glow
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.25, 0.2, 1.0))
	gradient.set_color(1, Color(0.5, 0.0, 0.15, 0.0))
	gradient.add_point(0.45, Color(0.85, 0.05, 0.15, 0.75))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	glow = Sprite2D.new()
	glow.name = "MawGlow"
	glow.texture = texture
	glow.scale = Vector2(1.1, 0.8)
	glow.modulate.a = 0.0
	union.add_child(glow) # 黒い太陽(UnionAura)より後に足すので、その上。Union の姿(z 1)の下
	var view := union.get_node_or_null("UnionView")
	if view:
		union.move_child(glow, view.get_index())
	return glow

## 残像: 黒紫に沈んだ Union の姿が、その場に残って薄れていく
func _spawn_ghost(texture : Texture2D, scale : Vector2, at : Vector2, spin : float = 0.0) -> void:
	var tree := get_tree()
	if texture:
		var g := Sprite2D.new()
		g.texture = texture
		g.scale = scale
		g.rotation = spin
		g.z_index = 7 # 母艦より手前、Union の姿より後ろ
		g.modulate = Color(0.85, 0.25, 1.1, 0.6)
		tree.current_scene.add_child(g)
		g.global_position = at
		var fade := g.create_tween().set_parallel(true)
		fade.tween_property(g, "modulate", Color(0.35, 0.0, 0.5, 0.0), 0.36)
		fade.tween_property(g, "scale", scale * 1.06, 0.32)
		fade.chain().tween_callback(g.queue_free)
	else:
		_BlackWave.spawn(tree, at, 60.0, 0.25, 10.0) # 姿が撮れないとき(画面のない実行など)は、黒い波動で代わりに

## 噛まれた: 母艦が揺れて、噛まれたところが爆発し、破片が進む向きへ飛び散る。だんだん黒ずむ
func _bite_hit(mothership : Node2D, at : Vector2, travel : Vector2, final : bool) -> void:
	var tree := get_tree()
	var count := int(mothership.get_meta(&"bitten", 0)) + 1
	mothership.set_meta(&"bitten", count)
	if count == 1:
		# 最初のひと噛みで、自機をつかんでいたアームがちぎれる
		for cable in _cables:
			cable.visible = false
		_cables.clear()
	HitStop.apply(tree, 0.03 if not final else 0.06)
	if not final:
		_play_sfx(BITE_SOUNDS[count % BITE_SOUNDS.size()], randf_range(0.95, 1.15), -2.0) # 金属を噛み砕く音
	var camera := StageCamera.of(get_tree().current_scene)
	if camera:
		camera.shake(9.0 if not final else 15.0, 0.22)
	var ship := mothership.global_position
	for i in 3:
		Explosion.spawn(tree, Explosion.EXPLOSIVE if i == 0 else Explosion.ZAKO,
			ship.lerp(at, 0.5) + Vector2(randf_range(-60.0, 60.0), randf_range(-22.0, 22.0)), randf_range(1.0, 1.7))
	_spray_fragments(ship.lerp(at, 0.4), travel, 70 if final else 26, 1.5 if final else 1.0)
	if final:
		ScreenFlash.play(tree, 0.35)
		_spray_fragments(ship, Vector2.UP, 40, 1.2) # 砕けた破片が、四方へ
		_spray_fragments(ship, Vector2.DOWN, 30, 1.0)
		_destroy_mothership(mothership)
		return
	# 噛まれた勢いで、母艦が押されて傾き、赤く光ってから黒ずむ
	var dark := clampf(1.0 - 0.13 * count, 0.4, 1.0)
	var jolt := mothership.create_tween()
	jolt.tween_property(mothership, "global_position", ship + travel * 16.0, 0.03)
	jolt.parallel().tween_property(mothership, "rotation_degrees", randf_range(-7.0, 7.0), 0.03)
	jolt.parallel().tween_property(mothership, "modulate", Color(2.0, 0.4, 0.35), 0.03)
	jolt.tween_property(mothership, "global_position", ship, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	jolt.parallel().tween_property(mothership, "rotation_degrees", randf_range(-3.0, 3.0) * count, 0.12)
	jolt.parallel().tween_property(mothership, "modulate", Color(dark, dark * 0.9, dark * 0.9), 0.12)

## 母艦の破片: 金属の欠片(と、焼けた欠片)が、dir の向きへ広がって飛び、回りながら落ちて消える
func _spray_fragments(at : Vector2, dir : Vector2, count : int, power : float) -> void:
	var tree := get_tree()
	var colors := [Color(0.42, 0.44, 0.5), Color(0.28, 0.29, 0.34), Color(0.66, 0.64, 0.6), Color(1.0, 0.55, 0.2)]
	for i in count:
		var shard := Polygon2D.new()
		var size := randf_range(3.0, 9.0) * power
		var points := PackedVector2Array()
		var corners := 3 + randi() % 2
		for c in corners:
			points.append(Vector2.from_angle(TAU * c / corners + randf_range(-0.4, 0.4)) * size * randf_range(0.5, 1.2))
		shard.polygon = points
		shard.color = colors[randi() % colors.size()]
		shard.z_index = 25
		tree.current_scene.add_child(shard)
		var from := at + Vector2(randf_range(-40.0, 40.0), randf_range(-16.0, 16.0))
		shard.global_position = from
		var velocity := dir.rotated(randf_range(-1.1, 1.1)) * randf_range(140.0, 420.0) * power + Vector2(0.0, -randf_range(0.0, 140.0))
		var spin := randf_range(-14.0, 14.0)
		var life := randf_range(0.8, 1.5)
		var fly := shard.create_tween().set_parallel(true)
		fly.tween_method(func(s : float) -> void:
			if is_instance_valid(shard):
				shard.global_position = from + velocity * s + Vector2(0.0, 420.0) * s * s * 0.5
				shard.rotation = spin * s, 0.0, life, life)
		fly.tween_property(shard, "modulate:a", 0.0, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.chain().tween_callback(shard.queue_free)

## 母艦が貫かれて、爆発しながら墜ちていく。アームはちぎれる
func _destroy_mothership(mothership : Node2D) -> void:
	var tree := get_tree()
	for cable in _cables:
		cable.visible = false
	_cables.clear()
	ScreenFlash.play(tree, 0.65)
	HitStop.apply(tree, 0.06)
	_play_sfx(MOTHERSHIP_BLAST_SOUND, 0.95, 4.0) # ドーン…と、長く響く爆発
	_play_sfx(ROAR_SOUNDS[1], 0.75, -2.0)
	var camera := StageCamera.of(get_tree().current_scene)
	if camera:
		camera.shake(14.0, 0.75)
	var at := mothership.global_position
	Explosion.spawn(tree, Explosion.WAVE, at, 2.6)
	for i in 6:
		Explosion.spawn(tree, Explosion.EXPLOSIVE, at + Vector2(randf_range(-90.0, 90.0), randf_range(-30.0, 30.0)), randf_range(1.2, 2.0))
	var fall := create_tween().set_parallel(true)
	fall.tween_property(mothership, "global_position", at + Vector2(-40.0, 520.0), 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(mothership, "rotation_degrees", -28.0, 0.95)
	fall.tween_property(mothership, "modulate", Color(0.35, 0.2, 0.2, 0.0), 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.chain().tween_callback(mothership.hide)
	_mothership_blasts(mothership)

func _mothership_blasts(mothership : Node2D) -> void:
	var tree := get_tree()
	for i in 12:
		if not is_instance_valid(mothership) or not mothership.visible:
			return
		var at := mothership.global_position + Vector2(randf_range(-110.0, 110.0), randf_range(-40.0, 40.0))
		Explosion.spawn(tree, Explosion.EXPLOSIVE if randf() < 0.6 else Explosion.ZAKO, at, randf_range(0.9, 1.6))
		await tree.create_timer(0.06, false).timeout

## 黒い WARNING(いつもの WARNING を、黒と深紅の色にして出す)
func _black_warning() -> void:
	var warning := WARNING_SCENE.instantiate() as WarningDisplay
	warning.paper_color = Color(0.03, 0.0, 0.04)
	warning.ink_color = Color(0.0, 0.0, 0.0)
	warning.accent_color = Color(0.78, 0.0, 0.12)
	warning.flood_colors = [Color(0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0), Color(0.6, 0.0, 0.1), Color(0.3, 0.0, 0.3)]
	warning.clear_bullets = false
	warning.glitch = true # 裏ボスの WARNING は、ノイズとグリッチで壊れる
	warning.duration = 1.8
	get_tree().current_scene.add_child(warning)
	warning.show_warning("WARNING")
	await warning.finished
	warning.queue_free()

## 口を開いて叫ぶ: 通常速度で画面が揺れ、黒い波動が何度も広がる → 叫び終わりと同時に即戦闘へ!
func _roar(union : Enemy, uview : Node) -> void:
	var tree := get_tree()
	if uview:
		uview.play(&"Open", 0.05)
	await tree.create_timer(0.35, false).timeout
	# 叫び: 幼児の叫びを低く・歪ませ・長く響かせて怖くし、断末魔の叫びを同時に鳴らす
	_play_sfx(SCREAM_SOUND, 0.82, 4.0, _scream_bus())
	_play_sfx(DEATH_CRY_SOUND, 1.0, 0.0)
	var camera := StageCamera.of(get_tree().current_scene)
	if camera:
		camera.shake(16.0, 2.4)
	var dark := ColorRect.new()
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.color = Color(0.0, 0.0, 0.0, 0.0)
	_alarm_layer.add_child(dark)
	var pulse := create_tween().set_loops(3)
	pulse.tween_property(dark, "color:a", 0.45, 0.2)
	pulse.tween_property(dark, "color:a", 0.1, 0.4)
	for i in 6:
		if is_instance_valid(union):
			_BlackWave.spawn(tree, union.global_position, 360.0 + 60.0 * i, 1.1, 40.0 + 6.0 * i)
		await tree.create_timer(0.38, false).timeout
	pulse.kill()
	var clear := create_tween()
	clear.tween_property(dark, "color:a", 0.0, 0.25)
	clear.tween_callback(dark.queue_free)
	if uview:
		uview.play(&"Close", 0.08) # 叫び終わったらすぐ口を閉じて曲＆戦闘開始!

## 効果音を1回鳴らす(鳴り終わったら消える)
func _play_sfx(stream : AudioStream, pitch : float = 1.0, volume_db : float = 0.0, bus : StringName = &"SFX") -> void:
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.bus = bus
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)

## Union の叫び用のバス(なければ作る): 声を低くし、歪ませ、長く響かせる。出力は SFX(音量の設定が効く)
const SCREAM_BUS : StringName = &"UnionScream"
func _scream_bus() -> StringName:
	if AudioServer.get_bus_index(SCREAM_BUS) >= 0:
		return SCREAM_BUS
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, SCREAM_BUS)
	AudioServer.set_bus_send(index, &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")
	var shift := AudioEffectPitchShift.new()
	shift.pitch_scale = 0.62 # 速さは変えずに、声だけ低く(化け物の声に)
	AudioServer.add_bus_effect(index, shift)
	var distortion := AudioEffectDistortion.new()
	distortion.mode = AudioEffectDistortion.MODE_OVERDRIVE
	distortion.drive = 0.45
	distortion.post_gain = -6.0
	AudioServer.add_bus_effect(index, distortion)
	var chorus := AudioEffectChorus.new() # 何人もの声が重なったように
	chorus.wet = 0.45
	AudioServer.add_bus_effect(index, chorus)
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.9
	reverb.damping = 0.3
	reverb.wet = 0.45
	reverb.dry = 0.85
	AudioServer.add_bus_effect(index, reverb)
	return SCREAM_BUS

## 裏ボス戦を始める: 自機を動かせるようにして、イグナイトを使えるようにし、Union が撃ち始める
func _start_union_fight(union : Enemy, ub : Node, home : Vector2) -> void:
	PauseMenu.union_mode = true # Union 戦のあいだ、ポーズは RESUME と CONTINUE だけ
	if is_instance_valid(_player):
		_player.set_physics_process(true)
		_player.ignite_locked = false
		_player.start_invincibility(2.0)
	EnemyShooter.release_fire()
	_cloud_speed = 1.4
	var started_u := false
	for node in get_tree().current_scene.find_children("*", "StageBGM", true, false):
		var bgm := node as StageBGM
		if not started_u:
			started_u = true
			bgm.play_special_music(union_music)
		else:
			bgm._kill_fade()
			bgm.stop()
	if ub:
		ub.begin_fight(home)

## プラクティスの Union 戦: 本番と同じ、暗くした雲の空だけを用意する(母艦・演出はなし)
func practice_union_backdrop() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	_build_sky()
	_set_cloud(1.0, "sky_alpha")
	_set_cloud(0.55, "coverage")
	_darken_sky(0.01)
	_cloud_speed = 1.4 # 曲は、プラクティスの戦闘曲のまま
	if is_instance_valid(_intro):
		_intro.z_index = -1 # 雲の空を Union の後ろへ(本番の B エンドと同じ。しないと雲が Union に重なって、オーラが欠けて見える)

## Union モードの登場の前ぶれ: 黒い波動が、左・右・真ん中の順に3回広がり、最後に画面の上(home)で大きく広がる。
## 終わったら、Union を出してよい
func union_mode_entrance(home : Vector2) -> void:
	var tree := get_tree()
	var view := CameraView.visible_rect(tree.current_scene as CanvasItem)
	var camera := StageCamera.of(tree.current_scene)
	var spots := [0.25, 0.75, 0.5]
	for i in spots.size():
		var at := Vector2(view.position.x + view.size.x * spots[i], view.position.y + view.size.y * 0.5)
		_BlackWave.spawn(tree, at, 240.0 + 40.0 * i, 0.9)
		_play_sfx(ROAR_SOUNDS[0], 0.7 + 0.08 * i, -10.0 + 2.0 * i)
		if camera:
			camera.shake(3.0 + 1.5 * i, 0.35)
		await tree.create_timer(0.6, false).timeout
	await tree.create_timer(0.35, false).timeout
	_BlackWave.spawn(tree, home, 460.0, 1.2)
	_BlackWave.spawn(tree, home, 260.0, 0.8, 30.0)
	_play_sfx(MOTHERSHIP_BLAST_SOUND, 0.9, 0.0)
	_play_sfx(ROAR_SOUNDS[1], 0.7, -6.0)
	if camera:
		camera.shake(8.0, 0.8)

## Union を出せなかったとき(読み込めないなど): 前の B エンド(暗転して終わる)
func _plain_b_end() -> void:
	var tree := get_tree()
	for cable in _cables:
		cable.visible = false
	_cables.clear()
	var black := ColorRect.new()
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0.0, 0.0, 0.0, 0.0)
	_alarm_layer.layer = 90
	_alarm_layer.add_child(black)
	var dark := create_tween()
	dark.tween_property(black, "color:a", 1.0, 1.5)
	await dark.finished
	if _runner:
		_runner.stage_cleared.emit()
	await tree.create_timer(2.0, false).timeout
	_set_banner()
	_to_staff_roll()

## クリアの合図: 一周目は NORMAL ROUND CLEAR!(黄)、二周目は ANOTHER ROUND CLEAR!(赤)、
## 隠しボスを倒して二周目を終えたら congratulation!
func _set_banner() -> void:
	if RunConfig.loop >= 2:
		StaffRoll.banner = "congratulation!" if RunConfig.hidden_boss_defeated else "ANOTHER ROUND CLEAR!"
		StaffRoll.banner_color = Color(0.85, 0.08, 0.05)
	else:
		StaffRoll.banner = "NORMAL ROUND CLEAR!"
		StaffRoll.banner_color = Color(0.86, 0.62, 0.0)
	Achievements.on_round_clear()
	_set_epilogue()

## スタッフロールのあとの、ひと幕を決める(二周目へ進むかを決める前に呼ぶ)
##   二周目の NORMAL 以下をクリア → Union の影と「HARD に挑戦し、二周目をクリアしてみよう...」
##   一周目を、コンティニュー(か RETRY)してクリア → 「一周目をノーコンティニューでクリアすると...？」
##   二周目の HARD 以上をクリアしたが、裏ボスの条件を満たさず、裏ボスをまだ一度も倒していない → B エンドの条件を明かす
func _set_epilogue() -> void:
	StaffRoll.epilogue = EndingEpilogue.Kind.NONE
	StaffRoll.with_loop_hint = false
	if _PracticeRun.active:
		return
	if RunConfig.assisted():
		# アシストを使ったクリア: Union の影も B エンドの条件も見せず、アシストを外して挑むよう背中を押す
		StaffRoll.epilogue = EndingEpilogue.Kind.ASSIST_HINT
		return
	if RunConfig.loop >= 2 and DifficultyTuning.chosen() <= 1:
		# 二周目の NORMAL 以下(EASY・NORMAL): Union の影を見せて、HARD の二周目へ誘う
		StaffRoll.epilogue = EndingEpilogue.Kind.HARD_HINT
		StaffRoll.b_skippable = true
		return
	if RunConfig.loop == 1 and not RunConfig.can_enter_second_loop():
		StaffRoll.epilogue = EndingEpilogue.Kind.LOOP_HINT
		return
	var gm := get_tree().current_scene as GameManager
	if RunConfig.loop >= 2 and DifficultyTuning.chosen() >= 2 and not _b_end and gm 			and not RunConfig.hidden_boss_defeated and not Achievements.is_unlocked("hidden_boss_down"):
		var views := Achievements.count_b_hint()
		StaffRoll.epilogue = EndingEpilogue.Kind.B_HINT
		StaffRoll.b_conditions = [
			"イグナイトを全開放する (この周で%d回以上)" % gm.end_b_use_count_required,
			"被弾を%d回以下に抑える (この周)" % gm.end_b_max_hits,
			"一周目をノーミスで進む",
			"ショットだけでステージを%dつ越える" % GameManager.END_B_SHOT_ONLY_STAGES,
			"隠されたステージを通る",
			"イグナイトでボスを%d体以上倒す (この周)" % GameManager.END_B_IGNITE_BOSS_KILLS,
			"ポーズの RETRY を使わない",
		]
		StaffRoll.b_met.assign(gm.end_b_condition_flags())
		# 5回見ると、全部の条件が明かされる
		StaffRoll.b_revealed = mini(ceili(views * StaffRoll.b_conditions.size() / 5.0), StaffRoll.b_conditions.size())
		StaffRoll.b_skippable = views > 1 # 初めて見るときは、飛ばせない

## エンディング(スタッフロール)へ。終わったらタイトルへ(二周目へ進むときは、タイトルが合図を見せて一面へ)
func _to_staff_roll() -> void:
	StaffRoll.next_scene = title_scene
	SceneSwitcher.change(STAFF_ROLL, 1.0)

## 出撃の演出のシーンを、スクリプト抜きで借りて、雲・母艦・アームだけを使う
func _build_sky() -> void:
	_intro = INTRO_SCENE.instantiate() as Node2D
	_intro.set_script(null)
	var scene := get_tree().current_scene
	scene.add_child(_intro)
	if is_instance_valid(_player):
		scene.move_child(_intro, _player.get_index()) # 背景より手前、自機より奥
	for name in ["Gate", "GateSparkle", "GateStreak", "DetachSparks", "DetachTwinkle"]:
		var node := _intro.get_node_or_null(name)
		if node:
			node.queue_free()
	var view := CameraView.visible_rect(get_tree().current_scene as CanvasItem)
	var clouds := _intro.get_node("Clouds") as ColorRect
	clouds.global_position = view.position
	clouds.size = view.size
	_cloud_material = clouds.material as ShaderMaterial
	if _cloud_material:
		_cloud_material = _cloud_material.duplicate() as ShaderMaterial
		clouds.material = _cloud_material
		_cloud_material.set_shader_parameter("aspect", view.size.x / view.size.y)
		_cloud_material.set_shader_parameter("rect_size", view.size)
		_cloud_material.set_shader_parameter("sky_alpha", 0.0)
		_cloud_material.set_shader_parameter("coverage", 0.0)
	var mothership := _intro.get_node("Mothership") as Node2D
	mothership.visible = false
	mothership.scale = Vector2.ONE
	mothership.modulate = Color.WHITE
	_anchors.assign([mothership.get_node("CableAnchorL"), mothership.get_node("CableAnchorR")])
	_cables.assign([_intro.get_node("CableL"), _intro.get_node("CableR")])
	for cable in _cables:
		cable.visible = false
	_cable_reach = 0.0

func _set_cloud(value : float, param : String) -> void:
	if _cloud_material:
		_cloud_material.set_shader_parameter(param, value)

## 雲の空を、暗く禍々しい色へ変える(Bエンド。Union が来たところから)。空は黒に近い紫、雲は墨色、雲の陰は暗い深紅
func _darken_sky(time : float, whole_sky : bool = true) -> void:
	if _cloud_material == null:
		return
	var targets := {
		"sky_color": Color(0.065, 0.03, 0.085), # 黒い弾が沈みきらない暗さ
		"cloud_color": Color(0.27, 0.21, 0.3),
		"shadow_color": Color(0.11, 0.04, 0.09),
	}
	if not whole_sky:
		# ANOTHER のクリア: 空はそのままで、雲だけが黒くなる
		targets = {
			"cloud_color": Color(0.13, 0.11, 0.15),
			"shadow_color": Color(0.04, 0.03, 0.05),
		}
	var defaults := {
		"sky_color": Color(0.17, 0.21, 0.23),
		"cloud_color": Color(0.94, 0.95, 0.97),
		"shadow_color": Color(0.42, 0.46, 0.5),
	}
	var tween := create_tween().set_parallel(true)
	for param in targets:
		var current = _cloud_material.get_shader_parameter(param)
		var from : Color = current if current is Color else defaults[param] # 未設定ならシェーダーの初期値
		tween.tween_method(func(c : Color) -> void: _cloud_material.set_shader_parameter(param, c),
			from, targets[param], time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# ---------------------------------------------------------------- リザルト画面

## ステージクリアの集計をして(ボーナスの点が入り、スコアボードに記録される)、wait 秒あとに、ゲームクリアのリザルト画面を出す。
## リザルト画面が終わる(10 秒たつか、Space で飛ばす)まで待つ
func _show_result(wait : float) -> void:
	var tree := get_tree()
	var score_system := tree.get_first_node_in_group("score_system") as ScoreSystem
	var gm := tree.current_scene as GameManager
	var bonus := {"lines": [], "total": 0}
	var on_bonus := func(lines : Array, total : int) -> void:
		bonus["lines"] = lines
		bonus["total"] = total
	if score_system:
		score_system.stage_bonus.connect(on_bonus, CONNECT_ONE_SHOT)
	# 評価(RANK)は、スコアボードと同じ決まりで出す(集計で、持ち越しの数が数え直される前に覚えておく)。
	# 全体のランク = ステージごとの技術点の平均
	var stages := ScoreBoard.current_stages(tree)
	var entry := {
		"hits": ScoreBoard.carried_hits + (gm.hit_count if gm else 0),
		"bombs": ScoreBoard.carried_bombs + (gm.ignite_activation_count if gm else 0),
		"kills": ScoreBoard.carried_kills + (score_system.kill_count if score_system else 0),
		"difficulty": RunConfig.difficulty,
		"legacy": RunConfig.legacy_difficulty and RunConfig.has_selection,
	}
	ScoreUI.suppress_stage_bonus = true # いつものステージクリアの表示は出さない
	if _runner:
		_runner.stage_cleared.emit()
	ScoreUI.suppress_stage_bonus = false
	if score_system and score_system.stage_bonus.is_connected(on_bonus):
		score_system.stage_bonus.disconnect(on_bonus)
	entry["score"] = score_system.score if score_system else 0
	await tree.create_timer(wait, false).timeout
	var banner := "NORMAL ROUND CLEAR!"
	if RunConfig.loop >= 2:
		banner = "congratulation!" if RunConfig.hidden_boss_defeated else "ANOTHER ROUND CLEAR!"
	var data := {
		"score": entry["score"],
		"hi_score": score_system.hi_score if score_system else 0,
		"lines": bonus["lines"],
		"bonus": bonus["total"],
		"kills": entry["kills"],
		"misses": entry["hits"],
		"ignites": entry["bombs"],
		"grade": ScoreBoard.grade_of(ScoreBoard.stages_skill(stages, RunConfig.difficulty), RunConfig.difficulty),
		"difficulty": ScoreBoard.difficulty_name(entry),
		"ship": RunConfig.ship.ship_name if RunConfig.ship else "",
		"banner": banner,
	}
	var screen := ResultScreen.show_result(tree, data)
	await screen.finished
