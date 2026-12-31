extends Node
class_name TankTrainComboView
## 戦車(主砲＋破壊可能左右副砲＋レーザー)＆列車(2面実寸等間隔・ソケット一致砲台・下から順パージ落下＋左右線路援護)
## コンビネーション弾幕 6セットの実機確認ツール。
## tools/tank_train_combo_test.tscn を F6 で実行:
##   PgUp / PgDn / F1-F6 : 6セット切替(1-3 戦車 / 4-6 列車)
##   N                   : 列車モード時、今の最下車両を即破壊(W2パージ→W1パージ→W0全体落下)
##   R                   : 壊した副砲・車両を復活
##   1-4                 : 難易度切替(EASY / NORMAL / HARD / ANOTHER)
##   I                   : 無敵オンオフ / G : ゲージ MAX

const STAGE := "res://tools/tank_train_combo_stage.tscn"
const DIR := "res://Resources/ShotPatterns/TankTrain/"
const LEVEL_NAMES := ["EASY", "NORMAL", "HARD", "ANOTHER"]

const ENEMY_BASE := preload("res://GameScene/Enemy/Enemy.tscn")
const SHOOTER_SCENE := preload("res://Component/Shooter/enemy_shooter_component.tscn")
const HURTBOX_SCENE := preload("res://Component/Hurtbox/hurtbox.tscn")
const ITEM_SCENE := preload("res://GameScene/Item/ignite_item.tscn")

# 戦車スプライト
const TEX_TANK_BODY := preload("res://Assets/Full Shmup Asset Pack/Tank Boss/Body_strip4.png")
const TEX_TANK_HEAD := preload("res://Assets/Full Shmup Asset Pack/Tank Boss/Head.png")
const TEX_TANK_LIL := preload("res://Assets/Full Shmup Asset Pack/Tank Boss/Lil_Cannon_L&R.png")
const TEX_TANK_SIDE_L := preload("res://Assets/Full Shmup Asset Pack/Tank Boss/SidePart_L_strip4.png")
const TEX_TANK_SIDE_R := preload("res://Assets/Full Shmup Asset Pack/Tank Boss/SidePart_R_strip4.png")

# 2面本編列車ボススプライト(train_limited.tscn と完全同一の等間隔・砲台ソケット座標で配置)
const TEX_WGN_MAIN := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_Main_strip7.png")
const TEX_WGN_3 := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_3.png")
const TEX_WGN_2 := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wagon_2.png")
const TEX_TR_MAIN2 := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Main_Cannon_2_strip7.png")
const TEX_TR_MAIN1 := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Main_Cannon_strip7.png")
const TEX_TR_DOUBLE := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wgn_Turret_DoubleCannon_strip6.png")
const TEX_TR_SMALL := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Train Boss/Wgn_Turret_Small_strip6.png")

# 左右線路から進入する援護小列車スプライト
const TEX_SMALL_LOCO := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Small Train/SmallTrain_Wgn00_Strip2.png")
const TEX_SMALL_WGN := preload("res://Assets/Full Shmup Asset Pack/Backgrounds/Train Stage/Small Train/SmallTrain_Wgn21.png")

## train_limited.tscn 実測の車両中心 Y(等間隔・重なりゼロ)と描画オフセット
const WAGON_Y := [216.5, 586.0, 879.5] # [0]=Main(先頭), [1]=W3(中段), [2]=W2(最下貨物)
const WAGON_OFF := [Vector2(4.0, 0.0), Vector2(5.5, 0.0), Vector2(4.25, 0.0)]
## 中央列車のスケール(2面実寸比率を保ちつつ、左右線路 x=52 / x=428 に援護列車が入る余裕を確保)
const TRAIN_SCALE := 1.25

const COMBOS := [
	{
		"mode": "tank", "name": "戦車1: 鉄壁クロスゲート [1面基準]",
		"note": "1面ボス想定: ゆったり青紫カーテンで稼ぎ、長い凍結赤扇を横払い鏡で返す!",
		"main": "tc1_main", "sub_l": "tc1_sub_l", "sub_r": "tc1_sub_r", "lasers": false,
	},
	{
		"mode": "tank", "name": "戦車2: 重装ビヨンド・レイヤー",
		"note": "大復活6面風・遅ピンク曼荼羅(大円稼ぎ)＋高速赤くさび＆壊せる地雷(貫通!)",
		"main": "tc2_main", "sub_l": "tc2_sub_l", "sub_r": "tc2_sub_r", "lasers": false,
	},
	{
		"mode": "tank", "name": "戦車3: レーザー圧殺＆逆流砲撃",
		"note": "左右ハの字レーザーで圧縮＋赤い塊＆スナップ紫(大円相殺で踏み込め!)",
		"main": "tc3_main", "sub_l": "tc3_sub_l", "sub_r": "tc3_sub_r", "lasers": true,
	},
	{
		"mode": "train", "name": "列車1: 上空ブーメラン花火＆挟み撃ち",
		"note": "下貨物パージ! 上空Uターン花火(W2)＋挟み撃ち(W1)＋左右援護小列車",
		"w2_l": "tr1_w2_l", "w2_r": "tr1_w2_r",
		"w1_l": "tr1_w1_l", "w1_r": "tr1_w1_r",
		"w0_main": "tr1_w0_main", "w1_lasers": false, "w1_center_laser": false,
		"side_mode": "support_shot",
	},
	{
		"mode": "train", "name": "列車2: 上空折り返しスナップ＆交差レーザー",
		"note": "上空スナップ急降下(W2)＋ハの字レーザー(W1)＋左右通過レーザー列車!",
		"w2_l": "tr2_w2_l", "w2_r": "tr2_w2_r",
		"w1_mid": "tr2_w1_mid",
		"w0_main": "tr2_w0_main", "w1_lasers": true, "w1_center_laser": false,
		"side_mode": "laser_pass",
	},
	{
		"mode": "train", "name": "列車3: 暴走特急＆三線路総力戦",
		"note": "壊せる花火＋挟み撃ち(W2)→8の字＆レーザー(W1)→凍結扇＆主砲レーザー(W0)＋左右Xレーザー!",
		"w2_l": "tr3_w2_l", "w2_r": "tr3_w2_r",
		"w2_sub_l": "tr3_w2_sub_l", "w2_sub_r": "tr3_w2_sub_r",
		"w1_l": "tr3_w1_l", "w1_r": "tr3_w1_r",
		"w0_main": "tr3_w0_main", "w1_lasers": false, "w1_center_laser": true, "w0_lasers": true,
		"side_mode": "dual_raid",
	},
]

static var index : int = 0
static var level : int = 1
static var _args_read : bool = false

@export var is_launcher : bool = false

var _gm : GameManager
var _runner : StageRunner
var _label : Label
var _spawned : Array[Node] = []
var _tank : Enemy = null
var _train : Enemy = null
var _train_wagons : Array[Dictionary] = [] # [0]=W0(Main), [1]=W1(W3), [2]=W2(W2最下貨物)
var _active_wagon : int = 2 # 一番下(W2=2) → 中段(W1=1) → 先頭(W0=0)
var _train_target_y : float = 0.0
var _train_entering : bool = false
var _train_dying : bool = false
var _wagon_bracket : WagonBracket = null
var _side_serial : int = 0
var _t : float = 0.0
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
			node.set_script(null))
	_gm.player.damaged.connect(func(_a = null, _b = null) -> void: _hits += 1)
	_make_label()
	_runner.stage_started.connect(_show_combo)

func _read_args() -> void:
	if _args_read:
		return
	_args_read = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--combo="):
			index = clampi(int(arg.get_slice("=", 1)), 0, COMBOS.size() - 1)
		elif arg.begins_with("--level="):
			level = clampi(int(arg.get_slice("=", 1)), 0, 3)
		elif arg == "--invincible":
			DebugTools.invincible = true

func _open_stage() -> void:
	DebugTools.used = true
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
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
	_label.position = Vector2(6, 52)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_label)
	add_child(layer)

func _clear_entities() -> void:
	_side_serial += 1
	EnemyBullet.vanish_all(get_tree(), Vector2(240, 260), 0.2, true)
	BulletServerHost.clear_in(get_tree())
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	_tank = null
	_train = null
	_train_wagons.clear()
	_wagon_bracket = null
	_train_dying = false

func _load_pat(fname : String) -> ShotPattern:
	return load(DIR + fname + ".tres") as ShotPattern

func _show_combo() -> void:
	_clear_entities()
	_t = 0.0
	_hits = 0
	var cfg : Dictionary = COMBOS[index]
	if cfg["mode"] == "tank":
		_spawn_tank(cfg)
	else:
		_spawn_train(cfg)

# ================================================================ 戦車

func _spawn_tank(cfg : Dictionary) -> void:
	var tank := ENEMY_BASE.instantiate() as Enemy
	tank.pattern = null
	tank.position = Vector2(240.0, 148.0)
	var spr := tank.get_node_or_null("Sprite2D") as Sprite2D
	if spr:
		spr.visible = false
	var hb := tank.get_node_or_null("Hurtbox/CollisionShape2D") as CollisionShape2D
	if hb:
		var rect := RectangleShape2D.new()
		rect.size = Vector2(180, 140)
		hb.shape = rect
	var hp_c := tank.get_node("HPComponent") as HPComponent
	hp_c.max_hp = 800000
	hp_c.hp = 800000

	var vis := Node2D.new()
	vis.name = "VisualRoot"
	vis.scale = Vector2(2.6, 2.6)
	vis.z_index = 2
	tank.add_child(vis)

	var body := Sprite2D.new()
	body.texture = TEX_TANK_BODY
	body.hframes = 4
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vis.add_child(body)

	var side_l := Sprite2D.new()
	side_l.texture = TEX_TANK_SIDE_L
	side_l.position = Vector2(-28, 8)
	side_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vis.add_child(side_l)

	var side_r := Sprite2D.new()
	side_r.texture = TEX_TANK_SIDE_R
	side_r.position = Vector2(29, 8)
	side_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vis.add_child(side_r)

	var head := Sprite2D.new()
	head.texture = TEX_TANK_HEAD
	head.position = Vector2(0, -10)
	head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vis.add_child(head)

	var main_sh := tank.get_node("EnemyShooterComponent") as EnemyShooter
	main_sh.position = Vector2(0, 26)
	var mp : Array[ShotPattern] = [_load_pat(str(cfg["main"]))]
	main_sh.patterns = mp

	for side_cfg in [[-1, "sub_l", Vector2(-68, 12)], [1, "sub_r", Vector2(68, 12)]]:
		var s : int = side_cfg[0]
		var key : String = side_cfg[1]
		var pos : Vector2 = side_cfg[2]
		var sub_sh := SHOOTER_SCENE.instantiate() as EnemyShooter
		sub_sh.position = pos
		var sp : Array[ShotPattern] = [_load_pat(str(cfg[key]))]
		sub_sh.patterns = sp
		tank.add_child(sub_sh)

		var part := EnemyPart.new()
		part.position = pos / 2.6
		part.max_hp = 2600
		part.damage_to_body = 0.5
		part.break_score = 5000
		part.destroyed_look = EnemyPart.DestroyedLook.DARKEN
		var sh_arr : Array[EnemyShooter] = [sub_sh]
		part.shooters = sh_arr
		var pspr := Sprite2D.new()
		pspr.texture = TEX_TANK_LIL
		pspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		part.add_child(pspr)
		var phb := HURTBOX_SCENE.instantiate() as Hurtbox
		phb.collision_layer = 64
		phb.collision_mask = 8
		var pshape := CircleShape2D.new()
		pshape.radius = 12.0
		phb.get_node("CollisionShape2D").shape = pshape
		part.add_child(phb)
		vis.add_child(part)

		if bool(cfg["lasers"]):
			var beam := BeamShooter.new()
			beam.position = pos
			beam.part = part
			beam.start_angle_deg = 114.0 if s < 0 else 66.0
			beam.sweep_deg = 22.0
			beam.clockwise = s < 0
			beam.alternate_direction = true
			beam.width = 20.0
			beam.warn_time = 1.2
			beam.fire_time = 2.4
			beam.rest_time = 2.6
			beam.start_delay = 1.4
			beam.graze_interval = 0.14
			beam.color = Color(1.0, 0.28, 0.2)
			tank.add_child(beam)

	_runner.enemy_parent.add_child(tank)
	_tank = tank
	_spawned.append(tank)

# ================================================================ 列車(2面実寸等間隔・ソケット一致砲台・形態別パージ落下＋左右援護)

## 今のアクティブ車両(W2=2 / W1=1 / W0=0)が画面上の狙いやすい高さに来るための列車ルート Y を計算
func _train_root_y_for(wagon_idx : int) -> float:
	var focus_y := 215.0 if wagon_idx == 2 else (210.0 if wagon_idx == 1 else 195.0)
	return focus_y - WAGON_Y[wagon_idx] * TRAIN_SCALE

func _spawn_train(cfg : Dictionary) -> void:
	var train := ENEMY_BASE.instantiate() as Enemy
	train.pattern = null
	train.add_to_group("no_lock")
	_train_dying = false
	_active_wagon = 2 # 一番下の貨物(W2)から破壊!
	_train_target_y = _train_root_y_for(2)
	# 下から進入して、一番下の貨物(W2)が画面中段(y≈265)に来る位置で停車
	train.position = Vector2(240.0, _train_target_y + 380.0)
	var mspr := train.get_node_or_null("Sprite2D") as Sprite2D
	if mspr: mspr.visible = false
	var mhb := train.get_node_or_null("Hurtbox/CollisionShape2D") as CollisionShape2D
	if mhb: mhb.disabled = true
	var mhp := train.get_node("HPComponent") as HPComponent
	mhp.max_hp = 800000
	mhp.hp = 800000
	var default_sh := train.get_node("EnemyShooterComponent") as EnemyShooter
	default_sh.autostart = false

	# VisualRoot は z_index=2(背景 Scroller z=0 より手前、自機弾 z=12 より奥に描かれる!)
	var vis := Node2D.new()
	vis.name = "VisualRoot"
	vis.scale = Vector2(TRAIN_SCALE, TRAIN_SCALE)
	vis.z_index = 2
	train.add_child(vis)

	var wagon_tex := [TEX_WGN_MAIN, TEX_WGN_3, TEX_WGN_2]
	var wagon_hf := [7, 1, 1]
	_train_wagons.clear()

	# 各車両を個別の WagonRoot にまとめる(パージ時に車両＋搭載砲台ごと下へ切り離せる!)
	for wi in 3:
		var wroot := Node2D.new()
		wroot.name = "WagonRoot_%d" % wi
		wroot.position = Vector2(0.0, WAGON_Y[wi])
		vis.add_child(wroot)

		var wspr := Sprite2D.new()
		wspr.texture = wagon_tex[wi]
		wspr.hframes = wagon_hf[wi]
		wspr.offset = WAGON_OFF[wi]
		wspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wspr.z_index = 0
		wroot.add_child(wspr)

		_train_wagons.append({
			"idx": wi, "root": wroot, "sprite": wspr,
			"parts": [], "beams": [], "destroyed": false,
		})

	# --- W2 (一番下の貨物・第1形態ターゲット): 4つの黒いソケット穴に完全一致配置! ---
	# train_limited.tscn 実測: (-20.75, -63.0), (+20.75, -63.0), (-20.75, -15.5), (+20.75, -15.5)
	_mount_socket_turret(2, Vector2(-20.75, -63.0), TEX_TR_DOUBLE, 6, Vector2(0, 7.5), str(cfg["w2_l"]), 1500)
	_mount_socket_turret(2, Vector2(20.75, -63.0), TEX_TR_DOUBLE, 6, Vector2(0, 7.5), str(cfg["w2_r"]), 1500)
	# 下段2つのソケットにも小型補助砲台をピッタリ搭載(w2_sub_* 指定時は2段役割分担!)
	var w2_sub_l := str(cfg.get("w2_sub_l", cfg["w2_l"]))
	var w2_sub_r := str(cfg.get("w2_sub_r", cfg["w2_r"]))
	_mount_socket_turret(2, Vector2(-20.75, -15.5), TEX_TR_SMALL, 6, Vector2(0, 5.0), w2_sub_l, 1200)
	_mount_socket_turret(2, Vector2(20.75, -15.5), TEX_TR_SMALL, 6, Vector2(0, 5.0), w2_sub_r, 1200)

	# --- W1 (中段貨物 W3・第2形態ターゲット): 4つの黒いソケット穴に完全一致配置! ---
	# train_limited.tscn 実測: (-19.5, -68.5), (+19.5, -68.5), (0, +8.5), (0, +65.0)
	if cfg.has("w1_mid"):
		var bl := _mount_socket_turret(1, Vector2(-19.5, -68.5), TEX_TR_DOUBLE, 6, Vector2(0, 7.5), "", 1600)
		var br := _mount_socket_turret(1, Vector2(19.5, -68.5), TEX_TR_DOUBLE, 6, Vector2(0, 7.5), "", 1600)
		_mount_socket_turret(1, Vector2(0.0, 8.5), TEX_TR_DOUBLE, 6, Vector2(0, 7.5), str(cfg["w1_mid"]), 1800)
		_mount_socket_turret(1, Vector2(0.0, 65.0), TEX_TR_SMALL, 6, Vector2(0, 5.0), str(cfg["w1_mid"]), 1400)
		if bool(cfg["w1_lasers"]):
			_mount_socket_beam(1, bl, 114.0, 24.0, true, 1.8)
			_mount_socket_beam(1, br, 66.0, 24.0, false, 1.8)
	else:
		_mount_socket_turret(1, Vector2(-19.5, -68.5), TEX_TR_DOUBLE, 6, Vector2(0, 7.5), str(cfg["w1_l"]), 1600)
		_mount_socket_turret(1, Vector2(19.5, -68.5), TEX_TR_DOUBLE, 6, Vector2(0, 7.5), str(cfg["w1_r"]), 1600)
		var c1 := _mount_socket_turret(1, Vector2(0.0, 8.5), TEX_TR_DOUBLE, 6, Vector2(0, 7.5), str(cfg["w1_l"]), 1500)
		_mount_socket_turret(1, Vector2(0.0, 65.0), TEX_TR_SMALL, 6, Vector2(0, 5.0), str(cfg["w1_r"]), 1300)
		if bool(cfg["w1_center_laser"]):
			_mount_socket_beam(1, c1, 90.0, 28.0, true, 1.4, 22.0, 1.05, 2.2, 1.9)

	# --- W0 (先頭機関車 Main・最終形態ターゲット): 主砲2ソケットに完全一致配置! ---
	# train_limited.tscn 実測: (-1.0, -111.5) と (-1.0, -6.5)
	var m_top := _mount_socket_turret(0, Vector2(-1.0, -111.5), TEX_TR_MAIN2, 7, Vector2(0, 2.5), str(cfg["w0_main"]), 2600)
	var m_bot := _mount_socket_turret(0, Vector2(-1.0, -6.5), TEX_TR_MAIN1, 7, Vector2(0, 11.5), str(cfg["w0_main"]), 2200)
	if bool(cfg.get("w0_lasers", false)):
		_mount_socket_beam(0, m_top, 110.0, 24.0, true, 1.3, 20.0, 1.05, 2.0, 2.1)
		_mount_socket_beam(0, m_bot, 70.0, 24.0, false, 1.3, 20.0, 1.05, 2.0, 2.1)

	# 照準枠(今狙う最下車両にオレンジ四隅枠、z_index=4 で自機弾 z=12 より奥!)
	_wagon_bracket = WagonBracket.new()
	vis.add_child(_wagon_bracket)

	_runner.enemy_parent.add_child(train)
	_train = train
	_spawned.append(train)
	_refresh_wagon_locks()

	# 下から進入して W2 を狙える高さで停車
	_train_entering = true
	EnemyShooter.hold_fire(0.85)
	var tw := train.create_tween()
	tw.tween_property(train, "position:y", _train_target_y, 0.85).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await tw.finished
	_train_entering = false

	# 左右の隣線路から来る援護小列車／通過レーザー列車ループ開始!
	_side_serial += 1
	_run_side_trains(_side_serial, str(cfg.get("side_mode", "")))

## 車両の黒いソケット穴(unscaled ローカル座標)へ砲台＋EnemyShooterを直接親子マウントする
func _mount_socket_turret(wagon_idx : int, socket_pos : Vector2, tex : Texture2D, hframes : int,
		spr_offset : Vector2, pat_name : String, part_hp : int) -> EnemyPart:
	var wroot : Node2D = _train_wagons[wagon_idx]["root"]
	var part := EnemyPart.new()
	part.position = socket_pos
	part.max_hp = part_hp
	part.damage_to_body = 0.0
	part.break_score = 3000
	part.destroyed_look = EnemyPart.DestroyedLook.DARKEN
	part.destroyed_color = Color(0.24, 0.20, 0.20, 1.0)
	part.z_index = 2

	var tspr := Sprite2D.new()
	tspr.texture = tex
	tspr.hframes = hframes
	tspr.offset = spr_offset
	tspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	part.add_child(tspr)

	var phb := HURTBOX_SCENE.instantiate() as Hurtbox
	phb.collision_layer = 64
	phb.collision_mask = 8
	var pshape := CircleShape2D.new()
	pshape.radius = 22.0
	phb.get_node("CollisionShape2D").shape = pshape
	part.add_child(phb)

	if pat_name != "":
		var sh := SHOOTER_SCENE.instantiate() as EnemyShooter
		sh.position = Vector2(0.0, 14.0) # 砲口先
		var pats : Array[ShotPattern] = [_load_pat(pat_name)]
		sh.patterns = pats
		part.add_child(sh) # 部位の子に置けば、車両がパージで離れても一緒に動く＆自動停止!

	wroot.add_child(part)
	_train_wagons[wagon_idx]["parts"].append(part)
	part.destroyed.connect(func(_p : EnemyPart) -> void: _on_train_part_destroyed(wagon_idx))
	return part

func _mount_socket_beam(wagon_idx : int, part : EnemyPart, start_deg : float, sweep_deg : float, cw : bool,
		delay : float, width : float = 18.0, warn_t : float = 1.25, fire_t : float = 2.0, rest_t : float = 3.2) -> void:
	var beam := BeamShooter.new()
	beam.position = Vector2(0.0, 14.0)
	beam.part = part
	beam.start_angle_deg = start_deg
	beam.sweep_deg = sweep_deg
	beam.clockwise = cw
	beam.alternate_direction = true
	beam.width = width
	beam.warn_time = warn_t
	beam.fire_time = fire_t
	beam.rest_time = rest_t
	beam.start_delay = delay
	beam.graze_interval = 0.14
	beam.color = Color(1.0, 0.3, 0.22)
	part.add_child(beam)
	_train_wagons[wagon_idx]["beams"].append(beam)

func _refresh_wagon_locks() -> void:
	for w in _train_wagons:
		var wi : int = int(w["idx"])
		var unlocked : bool = (wi == _active_wagon) and not bool(w["destroyed"])
		var wspr_v : Variant = w.get("sprite")
		if is_instance_valid(wspr_v):
			var wspr := wspr_v as Sprite2D
			if bool(w["destroyed"]):
				wspr.modulate = Color(0.32, 0.28, 0.28, 1.0)
			elif unlocked:
				wspr.modulate = Color.WHITE
			else:
				wspr.modulate = Color(0.62, 0.66, 0.76, 1.0)
		for part_v in w["parts"]:
			if not is_instance_valid(part_v):
				continue
			var part := part_v as EnemyPart
			if part == null or part.is_destroyed():
				continue
			part._breakable = unlocked
			if unlocked:
				part.add_to_group("lock_target")
			elif part.is_in_group("lock_target"):
				part.remove_from_group("lock_target")
	if is_instance_valid(_wagon_bracket):
		if _active_wagon >= 0 and _active_wagon < _train_wagons.size() and not _train_dying:
			_wagon_bracket.visible = true
			_wagon_bracket.target_y = WAGON_Y[_active_wagon]
			_wagon_bracket.locked_ys = PackedFloat32Array()
			for wi in range(0, _active_wagon):
				_wagon_bracket.locked_ys.append(WAGON_Y[wi])
		else:
			_wagon_bracket.visible = false

func _on_train_part_destroyed(wagon_idx : int) -> void:
	if wagon_idx < 0 or wagon_idx >= _train_wagons.size() or _train_dying:
		return
	var w : Dictionary = _train_wagons[wagon_idx]
	if bool(w["destroyed"]):
		return
	for part_v in w["parts"]:
		if is_instance_valid(part_v) and not (part_v as EnemyPart).is_destroyed():
			return
	w["destroyed"] = true
	var wroot_v : Variant = w.get("root")
	var wroot : Node2D = (wroot_v as Node2D) if is_instance_valid(wroot_v) else null
	var at := wroot.global_position if wroot != null else _train.global_position
	Explosion.spawn(get_tree(), Explosion.EXPLOSIVE, at, 2.2)
	var cam := StageCamera.of(_train)
	if cam:
		cam.shake(8.0, 0.4)

	if _active_wagon > 0:
		# 第1形態(W2)・第2形態(W1): 壊れた一番下の貨物だけが爆発しながらだんだん下へ切り離されて落ちていく!
		_purge_wagon_drop(wroot, w["sprite"])
		_active_wagon -= 1
		var phase_txt := "第2形態: 中段貨物 解放!" if _active_wagon == 1 else "最終形態: 先頭機関車 解放!"
		FloatingText.spawn(get_tree(), at, "貨物パージ! " + phase_txt, Color(1.0, 0.84, 0.32), 14)
		_refresh_wagon_locks()
		_train_target_y = _train_root_y_for(_active_wagon)
		var tw := _train.create_tween()
		tw.tween_property(_train, "position:y", _train_target_y, 1.05).set_delay(0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		# 最終形態(W0 撃破): 列車全体が連続爆発しながら画面下へ落ちていく大撃破演出!
		_train_dying = true
		_side_serial += 1
		_active_wagon = -1
		_refresh_wagon_locks()
		EnemyBullet.vanish_all(get_tree(), at, 0.45, true)
		BulletServerHost.clear_in(get_tree())
		FloatingText.spawn(get_tree(), Vector2(240, 230), "TRAIN DESTROYED! (R で再戦)", Color(0.65, 1.0, 0.78), 16)
		_drop_whole_train(_train)

## 壊れた最下貨物(W2 / W1)だけを切り離し、連続爆発しながらだんだん下へ落として画面外へ消す
func _purge_wagon_drop(wroot : Node2D, wspr : Sprite2D) -> void:
	if not is_instance_valid(wroot):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	wspr.modulate = Color(0.32, 0.27, 0.27, 1.0)
	var gpos := wroot.global_position
	var gscale := wroot.global_scale
	wroot.get_parent().remove_child(wroot)
	scene.add_child(wroot)
	wroot.global_position = gpos
	wroot.global_scale = gscale
	wroot.z_index = 1 # 背景(0)より手前、現役列車(2)＆自機弾(12)より奥へ落ちていく!
	for child in wroot.get_children():
		if child is CanvasItem and child != wspr:
			(child as CanvasItem).z_index = 0
	_spawned.append(wroot)
	# 切り離された瞬間に下へグッと離れ、傾きながら加速落下していく(後続車両と重ならない!)
	var tw := wroot.create_tween().set_parallel(true)
	tw.tween_property(wroot, "global_position:y", gpos.y + 680.0, 1.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(wroot, "rotation", randf_range(-0.14, 0.14), 1.75).set_trans(Tween.TRANS_SINE)
	tw.tween_property(wroot, "modulate:a", 0.0, 0.45).set_delay(1.30)
	tw.chain().tween_callback(wroot.queue_free)
	# 落下中に3回ほど小爆発を重ねる
	for k in 3:
		await get_tree().create_timer(0.32, false).timeout
		if not is_instance_valid(wroot):
			return
		var off := Vector2(randf_range(-42.0, 42.0), randf_range(-56.0, 56.0))
		Explosion.spawn(get_tree(), Explosion.ZAKO, wroot.global_position + off, 1.6)

## 最終形態撃破: 残った列車全体が連続爆発しながら画面下へ落ちていく
func _drop_whole_train(train : Enemy) -> void:
	if not is_instance_valid(train):
		return
	for node in train.find_children("*", "EnemyShooter", true, false):
		(node as EnemyShooter).stop()
	for node in train.find_children("*", "BeamShooter", true, false):
		(node as BeamShooter).stop_beam()
	var start_y := train.position.y
	var tw := train.create_tween().set_parallel(true)
	tw.tween_property(train, "position:y", start_y + 620.0, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(train, "rotation", 0.09, 2.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(train, "modulate", Color(0.3, 0.25, 0.25, 0.0), 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for k in 6:
		await get_tree().create_timer(0.32, false).timeout
		if not is_instance_valid(train):
			return
		var at := train.global_position + Vector2(randf_range(-60.0, 60.0), WAGON_Y[0] * TRAIN_SCALE + randf_range(-90.0, 90.0))
		Explosion.spawn(get_tree(), Explosion.EXPLOSIVE, at, 1.8)

# ================================================================ 左右の隣線路から進入する援護小列車／通過レーザー列車

func _run_side_trains(serial : int, mode : String) -> void:
	if mode == "":
		return
	var turn := 0
	await get_tree().create_timer(1.5, false).timeout
	while serial == _side_serial and is_inside_tree() and is_instance_valid(_train) and not _train_dying:
		var side := -1 if turn % 2 == 0 else 1 # -1=左線路(x=52), +1=右線路(x=428)
		if mode == "dual_raid":
			if turn % 2 == 0:
				# 波A: 左右同時クロスレーザー挟撃(X字に斜めレーザー＋青弾カバー!)
				_spawn_side_car(-1, true, true)
				await get_tree().create_timer(0.45, false).timeout
				if serial != _side_serial or _train_dying:
					return
				_spawn_side_car(1, true, true)
			else:
				# 波B: 左右同時・高密度側面援護射撃(自機狙い赤＋斜め青弾幕!)
				_spawn_side_car(-1, false, true)
				_spawn_side_car(1, false, true)
			turn += 1
			await get_tree().create_timer(5.0, false).timeout
			continue
		elif mode == "laser_pass":
			_spawn_side_car(side, true, false)
		else:
			_spawn_side_car(side, false, false)
		turn += 1
		await get_tree().create_timer(6.8, false).timeout

## 左線路(x=52)または右線路(x=428)から下→中段へ滑り込み、側面支援射撃 or 横断レーザーを撃って上へ抜ける小列車
func _spawn_side_car(side : int, with_laser : bool, intense : bool = false) -> void:
	if not is_inside_tree():
		return
	var lane_x := 52.0 if side < 0 else 428.0
	var car := ENEMY_BASE.instantiate() as Enemy
	car.pattern = null
	car.position = Vector2(lane_x, 720.0)
	var spr := car.get_node_or_null("Sprite2D") as Sprite2D
	if spr: spr.visible = false
	var hb := car.get_node_or_null("Hurtbox/CollisionShape2D") as CollisionShape2D
	if hb:
		var r := RectangleShape2D.new()
		r.size = Vector2(44, 128)
		hb.shape = r
	var hp := car.get_node("HPComponent") as HPComponent
	hp.max_hp = 1800
	hp.hp = 1800
	var sh := car.get_node("EnemyShooterComponent") as EnemyShooter
	sh.autostart = false

	var vis := Node2D.new()
	vis.scale = Vector2(1.9, 1.9)
	vis.z_index = 2
	car.add_child(vis)
	var loco := Sprite2D.new()
	loco.texture = TEX_SMALL_LOCO
	loco.hframes = 2
	loco.position = Vector2(0, -34.0)
	loco.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vis.add_child(loco)
	var wgn := Sprite2D.new()
	wgn.texture = TEX_SMALL_WGN
	wgn.position = Vector2(0, 34.0)
	wgn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vis.add_child(wgn)

	# 倒すとイグナイト回復アイテムを落とすボーナス援護!
	car.died.connect(func(_e : Enemy) -> void:
		if _gm and is_instance_valid(_gm.player):
			var item := ITEM_SCENE.instantiate() as IgniteItem
			item.setup(_gm.player, _gm.ignite.graze_per_level * 0.55, Vector2(-side * 70.0, -40.0))
			item.collected.connect(_gm.ignite.add_value)
			get_tree().current_scene.add_child.call_deferred(item)
			item.set_deferred(&"global_position", car.global_position))

	_runner.enemy_parent.add_child(car)
	_spawned.append(car)

	# 下から進入して中段(y=220)に停車
	var enter := car.create_tween()
	enter.tween_property(car, "position:y", 220.0, 1.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await enter.finished
	if not is_instance_valid(car) or car._is_dead:
		return

	if with_laser:
		# 側面から斜め横断する青いレーザー(予告幅帯付き!)
		var beam := BeamShooter.new()
		beam.position = Vector2(-side * 16.0, 0.0)
		beam.start_angle_deg = (28.0 if intense else 22.0) if side < 0 else (152.0 if intense else 158.0)
		beam.sweep_deg = 28.0 if intense else 24.0
		beam.clockwise = side < 0
		beam.width = 18.0 if intense else 16.0
		beam.warn_time = 1.05 if intense else 1.25
		beam.fire_time = 2.0 if intense else 1.8
		beam.rest_time = 10.0
		beam.start_delay = 0.2
		beam.color = Color(0.32, 0.78, 1.0)
		car.add_child(beam)
		if intense:
			# レーザー発射と並行して側面から斜め青弾カバーも撒く!
			var cov := ShotPattern.new()
			cov.bullet_scene = load("res://GameScene/Bullet/E_Blue_Cian.tscn")
			cov.aim_at_player = false
			cov.base_angle = -54.0 if side < 0 else 54.0
			cov.bullet_count = 4
			cov.spread_angle = 36.0
			cov.shot_count = 3
			cov.interval = 0.55
			cov.pause = 4.0
			cov.bullet_speed = 155.0
			var cpats : Array[ShotPattern] = [cov]
			sh.set_patterns(cpats)
	else:
		# 側面から斜めに青い緩やか帯を撃つ(intense 時は自機狙い赤弾も重ねて高密度挟撃!)
		var p := ShotPattern.new()
		p.bullet_scene = load("res://GameScene/Bullet/E_Blue_Cian.tscn")
		p.aim_at_player = false
		p.base_angle = -58.0 if side < 0 else 58.0
		p.bullet_count = 5 if intense else 3
		p.spread_angle = 42.0 if intense else 26.0
		p.shot_count = 5 if intense else 3
		p.interval = 0.30 if intense else 0.42
		p.pause = 4.0
		p.bullet_speed = 175.0 if intense else 145.0
		var pats : Array[ShotPattern] = [p]
		if intense:
			var aim_p := ShotPattern.new()
			aim_p.bullet_scene = load("res://GameScene/Bullet/E_Red_Normal.tscn")
			aim_p.aim_at_player = true
			aim_p.aim_once_per_burst = true
			aim_p.bullet_count = 3
			aim_p.spread_angle = 24.0
			aim_p.shot_count = 3
			aim_p.interval = 0.48
			aim_p.pause = 4.0
			aim_p.bullet_speed = 215.0
			pats.append(aim_p)
		sh.set_patterns(pats)

	await get_tree().create_timer(3.6, false).timeout
	if not is_instance_valid(car) or car._is_dead:
		return
	sh.stop()
	var exit := car.create_tween()
	exit.tween_property(car, "position:y", -180.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	exit.tween_callback(car.queue_free)

## N キー: テスト用に今の最下車両を即破壊(W2パージ→W1パージ→W0全体落下)
func _break_active_wagon() -> void:
	if _train == null or not is_instance_valid(_train) or _active_wagon < 0 or _train_dying:
		return
	var w : Dictionary = _train_wagons[_active_wagon]
	for part_v in w["parts"]:
		if is_instance_valid(part_v):
			var part := part_v as EnemyPart
			if not part.is_destroyed():
				part._breakable = true
				part._on_damage(part.hp + 999)

func _physics_process(delta : float) -> void:
	if is_launcher or _label == null:
		return
	_t += delta
	if is_instance_valid(_tank):
		_tank.position = Vector2(240.0 + sin(_t * 0.65) * 62.0, 148.0 + sin(_t * 1.1) * 20.0)
		_tank.rotation = clampf(-cos(_t * 0.65) * 0.16, -0.22, 0.22)
		if _tank.hp_component.hp < _tank.hp_component.max_hp / 2:
			_tank.hp_component.hp = _tank.hp_component.max_hp
	if is_instance_valid(_train) and not _train_entering and not _train_dying:
		var target := _train_target_y + sin(_t * 0.9) * 10.0
		_train.position.y = lerpf(_train.position.y, target, 1.0 - exp(-5.0 * delta))

	var cfg : Dictionary = COMBOS[index]
	var extra := ""
	if cfg["mode"] == "train":
		if _train_dying or _active_wagon < 0:
			extra = " [全車両撃破!]"
		else:
			var pnames := ["最終形態(先頭W0)", "第2形態(中段W1)", "第1形態(最下W2)"]
			extra = " [%s]" % pnames[_active_wagon]
	_label.text = "%d/%d %s [%s]%s 被弾%d%s\n%s\nF1-F6 切替  N 形態パージ  R 復活  1-4 難  I 無敵  G 満" % [
		index + 1, COMBOS.size(), str(cfg["name"]), LEVEL_NAMES[level], extra, _hits,
		" 無敵" if DebugTools.invincible else "", str(cfg["note"])
	]

func _unhandled_key_input(event : InputEvent) -> void:
	var key := event as InputEventKey
	if is_launcher or key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_PAGEDOWN:
			index = (index + 1) % COMBOS.size()
			_show_combo()
		KEY_PAGEUP:
			index = (index - 1 + COMBOS.size()) % COMBOS.size()
			_show_combo()
		KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6:
			index = clampi(key.keycode - KEY_F1, 0, COMBOS.size() - 1)
			_show_combo()
		KEY_N:
			_break_active_wagon()
		KEY_R:
			_show_combo()
		KEY_1, KEY_2, KEY_3, KEY_4:
			level = key.keycode - KEY_1
			_open_stage()
		KEY_I:
			DebugTools.invincible = not DebugTools.invincible
		KEY_G:
			_gm.ignite.add_value(_gm.ignite.max_value())

## 今狙える最下車両のオレンジ照準枠(自機弾 z=12 より奥に描く)
class WagonBracket extends Node2D:
	var target_y : float = 879.5
	var locked_ys : PackedFloat32Array = PackedFloat32Array()
	var _t : float = 0.0

	func _ready() -> void:
		z_index = 3

	func _process(delta : float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.55 + 0.45 * sin(_t * 10.0)
		var col := Color(1.0, 0.80, 0.25, 0.65 + 0.35 * pulse)
		var hw := 56.0
		var hh := 136.0
		var c := 20.0
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var corner := Vector2(sx * hw, target_y + sy * hh)
				draw_line(corner, corner + Vector2(-sx * c, 0.0), col, 3.0)
				draw_line(corner, corner + Vector2(0.0, -sy * c), col, 3.0)
		var lcol := Color(0.55, 0.68, 0.85, 0.35)
		for ly in locked_ys:
			draw_rect(Rect2(-52.0, ly - 130.0, 104.0, 260.0), lcol, false, 2.0)
