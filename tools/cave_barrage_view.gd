extends Node
## 開発用: 初代・大往生・大復活・ケツイ風の弾幕(Resources/ShotPatterns/Cave)を、自機で避けながら確かめるシーン。
## tools/cave_barrage_view.tscn を開いて F6(現在のシーンを実行)。既存の面・ボスは使わない。
##   Page Up / Page Down … 弾幕を替える    1〜4 … EASY / NORMAL / HARD / ANOTHER
##   I … 無敵の入り切り    G … イグナイトのゲージを最大にする
## コマンドで選ぶとき: -- --barrage=番号 --level=0〜3 --invincible

const DIR := "res://Resources/ShotPatterns/Cave/"
const STAGE := "res://tools/cave_barrage_stage.tscn"
## [名前, 弾幕のファイル名(空なら蛇行編隊), 元の場面]
const LIST := [
	["押し寄せる赤い塊", "cv_red_mass", "試作 / 黄流"],
	["手から垂れる赤い鎖", "cv_red_chains", "試作 / 5面ボス"],
	["蛇行編隊の針", "", "試作 / 雑魚"],
	["2発組の輪と針束", "cv_pair_ring", "1面ボス"],
	["しなる2本の鎖", "cv_whip_chains", "2面ボス"],
	["三つ玉のばらまき", "cv_scatter", "2面ボス"],
	["青い壁と赤いうねり", "cv_blue_walls", "3面ボス"],
	["巻きつく鎖", "cv_coil_chain", "4面ボス"],
	["歯車ビットの針", "cv_gear_main", "4面ボス"],
	["たわむ弧と回る針", "cv_bent_arc", "5面ボス"],
	["二色の降り積もり", "cv_two_tone", "5面ボス"],
	["一本渦", "cv_kouryu_spiral", "黄流"],
	["Y字の高速弾", "cv_hibachi_branch", "火蜂"],
	["三つ玉の滝", "cv_hibachi_fall", "火蜂"],
	["逆に回る腕", "cv_hibachi_arms", "火蜂"],
	["洗濯機と赤い十字", "cv_hibachi_washer", "火蜂"],
	["加速する青い輪", "dfk_accel_ring", "大復活 / 1面ボス"],
	["居座るレンガの塊(アレンジ)", "dfk_brick", "大復活 / 2面ボス"],
	["レンガの塊(実測)", "dfk_brick_true", "大復活 / 2面ボス"],
	["三角の塊", "dfk_wedge", "大復活 / 2面ボス"],
	["桃の格子", "dfk_lattice", "大復活 / 3面ボス"],
	["2本の腕", "dfk_rope_arms", "大復活 / 火蜂"],
	["棒弾の輪", "dfk_bar_ring", "大復活 / 火蜂"],
	["広がる棒", "dfk_fan_bars", "大復活 / 火蜂"],
	["鎖のカーテン", "dfk_rope_curtain", "大復活 / 1面裏"],
	["弧と桃の針", "dfk_arc_bars", "大復活 / 1面裏"],
	["青い絨毯", "dfk_carpet", "大復活 / 2面裏"],
	["数珠の輪", "dfk_bead_rings", "大復活 / 2面裏"],
	["青い網", "dfk_spiral_net", "大復活 / 2面裏"],
	["青いレンガの扇", "dfk_brick_fan", "大復活 / 3面裏"],
	["針の門", "dfk_needle_gate", "大復活 / 3面裏"],
	["紫の柱雨", "dfk_column_rain", "大復活 / 3面裏"],
	["巨大な桃の塊", "dfk_giant_block", "大復活 / 3面裏"],
	["輪と針の扇", "dfk_needle_loops", "大復活 / 4面裏"],
	["弾の列の扇", "dfk_string_fan", "大復活 / 4面裏"],
	["櫛", "dfk_comb_sweep", "大復活 / 4面裏"],
	["輪の地雷", "dfk_ring_mines", "大復活 / 4面裏"],
	["桃のレンガ", "dfk_pink_bricks", "大復活 / 5面裏"],
	["触手と横棒", "dfk_tentacles", "大復活 / 5面裏"],
	["砲の花", "dfk_gun_flower", "大復活 / 5面裏"],
	["蛇の群れ", "dfk_serpents", "大復活 / 黄金"],
	["蛇と桃の弧", "dfk_serpent_arcs", "大復活 / 黄金"],
	["鉄球と青い霧", "dfk_iron_rain", "大復活 / 黄金"],
	["二つの速さの輪", "dfk_twin_rings", "大復活 / ザツザ"],
	["樽と桃の奔流", "dfk_barrels", "大復活 / ザツザ"],
	["壁の針", "dfk_side_walls", "大復活 / ザツザ"],
	["孔雀の羽", "dfk_peacock", "大復活 / ザツザ"],
	["発狂(孔雀の羽+雨)", "dfk_peacock_rain", "大復活 / ザツザ"],
	["2段の弧", "ddp_d1_stacked_arcs", "初代 / 1面"],
	["ねじれる輪", "ddp_d1_twisted_ring", "初代 / 1面"],
	["青針の嵐", "ddp_d2_needle_storm", "初代 / 2面"],
	["伸びる柱", "ddp_d2_columns", "初代 / 2面"],
	["逆回りの2本の渦", "ddp_d3_paired_ring", "初代 / 3面"],
	["両翼の桃吹雪", "ddp_d3_side_spray", "初代 / 3面"],
	["青と赤の交互の輪", "ddp_d4_two_color_rings", "初代 / 4面"],
	["数珠の放射", "ddp_d4_ray_fan", "初代 / 4面"],
	["三重の雨", "ddp_d5_triple_rain", "初代 / 5面"],
	["巨大な火の玉", "ddp_d5_fireballs", "初代 / 5面"],
	["紫のはさみ", "ddp_d6_violet_curtain", "初代 / 6面"],
	["巻き鎖", "ddp_d6_curling_ropes", "初代 / 6面"],
	["青い花飾り", "ddp_d6_blue_garland", "初代 / 6面"],
	["双子の渦", "ddp_d6_square_swirl", "初代 / 6面"],
	["赤い針の網", "ddp_d6_needle_web", "初代 / 6面"],
	["羽の鎖", "ddp_d7_wing_chains", "初代 / 最終鬼畜兵器"],
	["三種混合", "ddp_d8_washer", "初代 / 火蜂1"],
	["青い霧", "ddp_d8_mist", "初代 / 火蜂2"],
	["垂れ幕", "ddp_d8_swags", "初代 / 火蜂3"],
	["紫の腕", "ddp_d8_violet_arms", "初代 / 火蜂4"],
	["花びらの輪(最終段階)", "ddp_d8_final_petals", "初代 / 火蜂5"],
	["青い輪と赤い針", "ktk_k1_oval_rings", "ケツイ / 1面"],
	["四つ葉の群れ", "ktk_k1_clusters", "ケツイ / 1面"],
	["針の網", "ktk_k2_net", "ケツイ / 2面"],
	["斜めの赤い雨", "ktk_k2_slant_rain", "ケツイ / 2面"],
	["青い鎖と赤い三つ組", "ktk_k3_chains_blocks", "ケツイ / 3面"],
	["赤い車線と青い帯", "ktk_k3_lane_arcs", "ケツイ / 3面"],
	["2色の大輪", "ktk_k3_core_burst", "ケツイ / 3面"],
	["赤いむち", "ktk_k4_whips", "ケツイ / 4面中"],
	["青い爪", "ktk_k4_claws", "ケツイ / 4面中"],
	["赤い散弾塊", "ktk_k4_shotgun", "ケツイ / 4面中"],
	["舞い落ちる子機", "ktk_k4_falling_leaves", "ケツイ / 4面"],
	["青い尾と赤い塊", "ktk_k4_tails", "ケツイ / 4面"],
	["からむ赤い縄", "ktk_k4_twin_ropes", "ケツイ / 4面"],
	["青と赤のつる", "ktk_k5_tendrils", "ケツイ / 5面中"],
	["青い渦と赤い幕", "ktk_k5_vortex", "ケツイ / 5面中"],
	["青い十字と戻る鎖", "ktk_k5_cross", "ケツイ / 5面中"],
	["皿と赤い弓", "ktk_k6_dish", "ケツイ / 最終"],
	["赤い稲妻", "ktk_k6_zigzag", "ケツイ / 最終"],
	["二粒の弧", "ktk_k6_bead_shower", "ケツイ / 最終"],
	["青い羽", "ktk_k7_wing_ropes", "ケツイ / ドゥーム"],
	["波紋", "ktk_k7_ripples", "ケツイ / ドゥーム"],
	["赤い星", "ktk_k7_star", "ケツイ / ドゥーム"],
	["赤青の円盤", "ktk_k7_twin_discs", "ケツイ / ドゥーム"],
	["赤青の流れ(発狂)", "ktk_k7_streamers", "ケツイ / ドゥーム"],
	["掃く針の塊", "dfk_block_sweep", "大復活 / 4面裏"],
	["巨大な火の玉", "dfk_golden_fireballs", "大復活 / ゴールデンディザスター"],
	["縦の光の幕", "dfk_laser_curtain", "大復活 / ザツザ"],
	["凍る鏡扇 (横払い返し)", "igf_frozen_mirror_fan", "IGNITE融合 / 試作1"],
	["交差車線と横帯 (縦駆けL字)", "igf_cross_lane_pinch", "IGNITE融合 / 試作2"],
	["ねじれ檻の花 (大円/鏡二択)", "igf_twist_cage_bloom", "IGNITE融合 / 試作3"],
	["居座る砲台レンガ (焼き撃ち貫通)", "igf_brick_pierce_pods", "IGNITE融合 / 試作4"],
	["収束する二連鞭 (斜め鏡返し)", "igf_whip_converge", "IGNITE融合 / 試作5"],
]
const LEVEL_NAMES := ["EASY", "NORMAL", "HARD", "ANOTHER"]
const CONGA := ["res://Resources/SpawnEvents/Cave/cv_conga_left.tres", "res://Resources/SpawnEvents/Cave/cv_conga_right.tres"]
const BOSS_HOME := Vector2(240, 120)
## 次の編隊を出すまでの秒数
const CONGA_GAP := 4.2

## 見ている弾幕と難易度(難易度を替えるとシーンを読み直すので、static で持つ)
static var index : int = 0
static var level : int = 1
static var _args_read : bool = false

@export var is_launcher : bool = false

var _gm : GameManager
var _runner : StageRunner
var _boss : Enemy
var _label : Label
var _time : float = 0.0
var _conga_time : float = 0.0
var _conga_turn : int = 0
var _hits : int = 0

func _ready() -> void:
	if is_launcher:
		_read_args()
		_open_stage.call_deferred()
		return
	_gm = get_parent() as GameManager
	_runner = _gm.get_node("StageRunner") as StageRunner
	_gm.child_entered_tree.connect(func(node : Node) -> void:
		if node is PlayTelemetry:
			node.set_script(null)) # 確認用の遊びを、難易度調査の記録に混ぜない
	_gm.player.damaged.connect(func(_a = null, _b = null) -> void: _hits += 1)
	_make_label()
	_runner.stage_started.connect(_show_barrage)

func _read_args() -> void:
	if _args_read:
		return
	_args_read = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--barrage="):
			index = clampi(int(arg.get_slice("=", 1)), 0, LIST.size() - 1)
		elif arg.begins_with("--level="):
			level = clampi(int(arg.get_slice("=", 1)), 0, 3)
		elif arg == "--invincible":
			DebugTools.invincible = true

func _open_stage() -> void:
	DebugTools.used = true # スコア・実績・解禁を保存しない
	DebugTools.skip_intro_once = true
	RunConfig.has_selection = true
	RunConfig.difficulty = level
	RunConfig.loop = 1
	if RunConfig.ship == null:
		RunConfig.ship = load("res://Resources/Ships/phoenix.tres")
	get_tree().change_scene_to_file(STAGE)

func _make_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	_label = Label.new()
	_label.position = Vector2(6, 48)
	_label.add_theme_font_size_override("font_size", 9)
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_label)
	add_child(layer)

func _show_barrage() -> void:
	EnemyBullet.vanish_all(get_tree(), BOSS_HOME, 0.2, true)
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy != _boss:
			enemy.queue_free()
	_time = 0.0
	_conga_time = 0.0
	_hits = 0
	var file : String = LIST[index][1]
	if file == "":
		if is_instance_valid(_boss):
			_boss.queue_free()
		_boss = null
		return
	if not is_instance_valid(_boss):
		_boss = (load("res://GameScene/Enemy/Cave/cave_trial_boss.tscn") as PackedScene).instantiate() as Enemy
		_boss.position = BOSS_HOME
		_runner.enemy_parent.add_child(_boss)
	var sequence : Array[ShotPattern] = [load(DIR + file + ".tres") as ShotPattern]
	var none : Array[ShotPattern] = []
	(_boss.get_node("EnemyShooterComponent") as EnemyShooter).set_patterns(none, sequence)

func _physics_process(delta : float) -> void:
	if is_launcher or _label == null:
		return
	_time += delta
	if is_instance_valid(_boss):
		# 撃ちながら、ゆっくり漂う
		_boss.position = BOSS_HOME + Vector2(sin(_time * 0.5) * 26.0, sin(_time * 0.8) * 7.0)
		var hp := _boss.hp_component
		if hp.hp < hp.max_hp / 2:
			hp.hp = hp.max_hp
	elif LIST[index][1] == "" and _runner.stage_time > 0.0:
		_conga_time -= delta
		if _conga_time <= 0.0:
			_conga_time = CONGA_GAP
			_spawn_conga(load(CONGA[_conga_turn % 2]) as SpawnEvent)
			_conga_turn += 1
	_label.text = "%d/%d %s(%s)\n%s  被弾 %d%s\nPgUp/PgDn 弾幕  1-4 難易度  I 無敵  G ゲージ" % [index + 1, LIST.size(), LIST[index][0], LIST[index][2],
		LEVEL_NAMES[level], _hits, "  無敵" if DebugTools.invincible else ""]

func _spawn_conga(event : SpawnEvent) -> void:
	var shown := index
	for i in event.unit_count():
		if shown != index or not is_inside_tree():
			return
		event.execute(_runner, i)
		await get_tree().create_timer(event.interval, false, true).timeout

func _unhandled_key_input(event : InputEvent) -> void:
	var key := event as InputEventKey
	if is_launcher or key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_PAGEDOWN:
			index = (index + 1) % LIST.size()
			_show_barrage()
		KEY_PAGEUP:
			index = (index - 1 + LIST.size()) % LIST.size()
			_show_barrage()
		KEY_1, KEY_2, KEY_3, KEY_4:
			level = key.keycode - KEY_1
			_open_stage()
		KEY_I:
			DebugTools.invincible = not DebugTools.invincible
		KEY_G:
			_gm.ignite.add_value(_gm.ignite.max_value())
