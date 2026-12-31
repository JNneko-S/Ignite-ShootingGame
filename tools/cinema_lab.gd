extends Node2D
## 演出テスト実験場（tools/cinema_lab.tscn）。
## Godot エディタで F6 実行し、キー 1〜6 / T / Tab / R で全シネマティック演出を実機操作しながら確認できる。

const _StageCaption := preload("res://Component/Stage/stage_caption.gd")
const _ImpactFrame := preload("res://Component/Effect/impact_frame.gd")
const _Pixel3DBackdrop := preload("res://Component/Stage/pixel_3d_backdrop.gd")
const _Pseudo3DDirector := preload("res://Component/Stage/pseudo3d_director.gd")
const _TrainApproach3D := preload("res://Component/Rail/train_approach_3d.gd")
const _BlackSwan3DStage := preload("res://Component/Boss/blackswan_3d_stage.gd")
const _SwansTex : Texture2D = preload("res://Assets/Full Shmup Asset Pack/RFJet Style Boss/makebead-256x256.png")
const _IntroScene : PackedScene = preload("res://GameScene/Intro/stage_intro.tscn")
const _BossTankScene : PackedScene = preload("res://GameScene/Enemy/BOSS_TANK.tscn")
const _BossTankEnterPattern : MovePattern = preload("res://Resources/MovePatterns/Stage1/m1_boss_enter.tres")
const _TankCrushProps := preload("res://Component/Boss/tank_crush_props.gd")
const _Stage2TunnelCinema := preload("res://Component/Rail/stage2_tunnel_cinema.gd")
const _LepidoGreatThing := preload("res://Component/Sea/lepido_great_thing.gd")
const _LepidoScene : PackedScene = preload("res://GameScene/Enemy/Sea/lepido.tscn")
const _FormationScene : PackedScene = preload("res://GameScene/Enemy/Zako/formation.tscn")
const _FontJa : Font = preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf")

@onready var _player : Player = $Player
@onready var _camera : Camera2D = $Camera2D
@onready var _buildings = $Pixel3DBackdrop
@onready var _director = $Pseudo3DDirector
@onready var _actors : Node2D = $Actors
@onready var _hud_label : Label = $HUD/Panel/Label

var _current_demo : int = 3
var _caption_keys : Array[String] = ["stage1", "stage2", "stage3", "stage4", "stage_sea_ice"]
var _caption_idx : int = 0
var _bldg_theme_idx : int = 0
var _swan_alt_idx : int = 0
var _active_intro : Node = null
var _active_train_3d : Node = null
var _active_swan_3d : Node = null
var _active_great_thing : Node = null

func _ready() -> void:
	DebugTools.used = true
	if _player:
		var hb := _player.get_node_or_null("Hurtbox") as Area2D
		if hb:
			hb.monitoring = false
			hb.monitorable = false
	_director.backdrop = _buildings
	_director.keep_external_backdrop = true
	_director.raid_arrived.connect(_on_raid_arrived)
	_hud_label.add_theme_font_override("font", _FontJa)
	# 起動時は疑似3D立体建物の上を自由に飛べる状態から開始
	run_demo(3)

func _unhandled_input(event : InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_1: run_demo(1)
		KEY_2: run_demo(2)
		KEY_3: run_demo(3)
		KEY_4: run_demo(4)
		KEY_5: run_demo(5)
		KEY_6: run_demo(6)
		KEY_7: run_demo(7)
		KEY_8:
			if _current_demo == 8 and is_instance_valid(_active_swan_3d):
				_swan_alt_idx = (_swan_alt_idx + 1) % 3
				_active_swan_3d.set_forced_stage(_swan_alt_idx, false)
				_update_hud("[8] ブラックスワン3D高度切替: %s（8/Tで切替）" % _swan_stage_name(_swan_alt_idx))
			else:
				_swan_alt_idx = 0
				run_demo(8)
		KEY_9: run_demo(9)
		KEY_0: run_demo(10)
		KEY_B: run_demo(11)
		KEY_G: run_demo(12)
		KEY_V: run_demo(13)
		KEY_X: run_demo(14)
		KEY_R: run_demo(_current_demo)
		KEY_S:
			if _current_demo == 8 and is_instance_valid(_active_swan_3d):
				_active_swan_3d.start_ocean_splashdown(Vector2(240, 210))
				_update_hud("[8] 海上撃墜デモ：じゃぼーん… → どっかーーん!! → 雲上へ上昇")
		KEY_T:
			if _current_demo == 8 and is_instance_valid(_active_swan_3d):
				_swan_alt_idx = (_swan_alt_idx + 1) % 3
				_active_swan_3d.set_forced_stage(_swan_alt_idx, false)
				_update_hud("[8] ブラックスワン3D高度切替: %s（8/Tで切替）" % _swan_stage_name(_swan_alt_idx))
			else:
				_bldg_theme_idx = (_bldg_theme_idx + 1) % 3
				_buildings.set_style(_bldg_theme_idx)
				_update_hud("立体建物テーマ切替: %d/3" % (_bldg_theme_idx + 1))
		KEY_TAB:
			var key := _caption_keys[_caption_idx]
			_caption_idx = (_caption_idx + 1) % _caption_keys.size()
			_spawn_caption(key)
			_update_hud("章タイトル単体テスト: %s" % key)

func _clear_actors() -> void:
	_director.stop_all()
	if is_instance_valid(_active_intro):
		_active_intro.queue_free()
		_active_intro = null
	if is_instance_valid(_active_train_3d):
		_active_train_3d.stop()
		_active_train_3d.queue_free()
		_active_train_3d = null
	if is_instance_valid(_active_swan_3d):
		_active_swan_3d.queue_free()
		_active_swan_3d = null
	if is_instance_valid(_active_great_thing):
		_active_great_thing.call("stop")
		_active_great_thing.queue_free()
		_active_great_thing = null
	_buildings.visible = true
	_buildings.scroll_speed = 15.0
	if _buildings.has_method("set_rail_corridor_mode"):
		_buildings.set_rail_corridor_mode(false)
	if _buildings.has_method("set_arctic_breach_mode"):
		_buildings.set_arctic_breach_mode(false)
	if _buildings.has_method("set_shaft_dive_mode"):
		_buildings.set_shaft_dive_mode(false, false)
	for c in _actors.get_children():
		c.queue_free()
	EnemyBullet.vanish_all(get_tree(), Vector2(240, 304), 0.01, true)
	if _camera:
		_camera.zoom = Vector2(0.75, 0.75)
		_camera.offset = Vector2.ZERO
	if _player:
		_player.visible = true
		_player.scale = Vector2.ONE
		_player.modulate = Color.WHITE
		_player.set_physics_process(true)
		_player.global_position = Vector2(240, 520)

func run_demo(num : int) -> void:
	_current_demo = num
	_clear_actors()
	match num:
		1:
			# 1面開幕完全版：異次元断層ゲート → 上空母艦 → 白黒パージインパクト → 雲抜け降下 → 実敵迎撃編隊 → 『STAGE I 渡牙』
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.CITY_INDUSTRIAL)
			_buildings.set_camera_pose(90.0, 0.0)
			_update_hud("[1] 1面開幕：黒蝕ゲート → 白黒パージ → 雲抜け → 敵飛来 → 渡牙")
			var intro := _IntroScene.instantiate() as StageIntro
			intro.player = _player
			intro.ready_time = 0.45
			intro.cloud_coverage = 8.0
			add_child(intro)
			_active_intro = intro
			intro.finished.connect(func() -> void:
				if _current_demo != 1:
					return
				_spawn_caption("stage1")
				_director.play_vanguard_pursuit(2.5))
		2:
			# 疑似3D開幕：真横飛行 → 巨大ビル旋回 → 横流れで雲海突入＆突き抜けてトップダウン → 『STAGE III 玄丸』
			_buildings.intensity = 1.0
			_buildings.set_style(_bldg_theme_idx)
			_update_hud("[2] 真横飛行 → ビル旋回 → 横流れ雲突入＆突破 → 真上（Tでテーマ）")
			_director.play_side_to_topdown(_player, _bldg_theme_idx, 4.95)
			get_tree().create_timer(4.4, false).timeout.connect(func() -> void:
				if _current_demo == 2:
					_spawn_caption("stage3"))
		3:
			# 336x448 実3Dドット立体建物：実ドット素材ビル群＆鉄橋が自機移動でリアルタイム3Dパース!
			_buildings.intensity = 1.0
			_buildings.set_style(_bldg_theme_idx)
			_buildings.set_camera_pose(90.0, 0.0)
			_update_hud("[3] 実3Dドット建物（移動でパース体感 / Tでテーマ切替）")
		4:
			# 横視点から実敵ドット編隊が飛来→カメラがぐるっとトップダウンへ回ってバトル開始!
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.SKY_TOWERS)
			_update_hud("[4] 横視点バトル飛来（横から敵飛来→トップダウン旋回→交戦開始）")
			_director.play_side_intercept(_player, _SwansTex, 3, _Pixel3DBackdrop.Style.SKY_TOWERS, 3.4, 0.52, true)
		5:
			# ボス撃破白黒インパクト：実戦 BOSS_TANK へ撃破インパクト＋スロー衝撃波を発火!
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.FORTRESS_CRIMSON)
			_buildings.set_camera_pose(90.0, 0.0)
			_update_hud("[5] ボス撃破インパクト（白黒2コマ反転＋0.28xスロー＋色収差衝撃波）")
			var boss := _BossTankScene.instantiate() as Enemy
			boss.boss_reach_time = 0.0
			boss.pattern = null
			_actors.add_child(boss)
			boss.global_position = Vector2(240, 145)
			get_tree().create_timer(0.85, false).timeout.connect(func() -> void:
				if _current_demo != 5 or not is_instance_valid(boss):
					return
				# 本番の DeathExplosion 経由で ImpactFrame.BOSS_KILL が自動発火することをそのまま検証!
				var de := boss.get_node_or_null("DeathExplosion") as DeathExplosion
				if de:
					de.big = true
				boss.hp_component.hp_floor = 0
				boss.hp_component.absorber = Callable()
				boss.hp_component.apply_damage(boss.hp_component.hp + 9999))
		6:
			# カウンターブレイクの極短斬撃インパクト（0.14秒白黒斬線＋ズームパンチ）
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.FORTRESS_CRIMSON)
			_buildings.set_camera_pose(90.0, 0.0)
			_update_hud("[6] カウンター／形態移行：0.14秒白黒斬撃インパクト＋ズーム")
			var boss := _BossTankScene.instantiate() as Enemy
			boss.boss_reach_time = 0.0
			boss.pattern = null
			_actors.add_child(boss)
			boss.global_position = Vector2(240, 145)
			get_tree().create_timer(0.75, false).timeout.connect(func() -> void:
				if _current_demo != 6 or not is_instance_valid(boss):
					return
				_ImpactFrame.play(get_tree(), boss.global_position, _ImpactFrame.Style.COUNTER_BREAK)
				EnemyBullet.vanish_all(get_tree(), _player.global_position, 0.25, true))
		7:
			# 2面ボス3Dパース列車接近：低角度線路パースから3D装甲特急が猛進→真上チルトアップ!
			_buildings.visible = false
			_update_hud("[7] 2面ボス3D列車接近（低角度線路パース→装甲特急突進→真上）")
			_active_train_3d = _TrainApproach3D.play(get_tree(), 3.2)
		8:
			# ブラックスワン戦専用・上空→雲の中→海上 斜め3Dドッグファイト背景!
			_buildings.visible = false
			_active_swan_3d = _BlackSwan3DStage.new()
			_active_swan_3d.forced_stage = _swan_alt_idx
			add_child(_active_swan_3d)
			_update_hud("[8] ブラックスワン3D: %s（8/Tで高度切替 / Sで海上撃墜）" % _swan_stage_name(_swan_alt_idx))
		9:
			# 2面開幕専用：左側斜めカメラ・雲の中から降下→架線門・電線・線路＆都市シルエット→トップダウン!
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.CITY_INDUSTRIAL)
			_update_hud("[9] 2面開幕：左斜め雲降下 → 架線門・電線・都市の影 → 真上")
			_director.play_stage2_rail_descent(_player, 4.6)
			get_tree().create_timer(4.1, false).timeout.connect(func() -> void:
				if _current_demo == 9:
					_spawn_caption("stage2"))
		10:
			# 4面開幕（案A）：静寂の縦穴ダイブ → 底部ハッチ開放＆紅蓮再点火 → 『STAGE IV 流牙』
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.FORTRESS_CRIMSON)
			_update_hud("[0] 4面開幕(案A)：静寂の縦穴ダイブ → ハッチ開放＆紅蓮再点火 → 流牙")
			_director.play_stage4_shaft_dive(_player, 4.9)
			get_tree().create_timer(4.4, false).timeout.connect(func() -> void:
				if _current_demo == 10:
					_spawn_caption("stage4"))
		11:
			# 4面中盤（案B改）：疑似3D隔壁ブチ破り突破（3連シャッター粉砕＋第3隔壁で白黒紅蓮カット!）
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.FORTRESS_CRIMSON)
			_update_hud("[B] 4面中盤(案B改)：疑似3D隔壁シャッター3連ブチ破り → 白黒＋紅蓮1色カット!")
			_director.play_stage4_breach(_player, 3.6)
		12:
			# 1面ボス戦車ディステス：下端砂煙予兆 → 背景路面に固定された地上構造物を履帯の下で次々踏み砕き → 360°ドリフト急停止!
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.CITY_INDUSTRIAL)
			_buildings.set_camera_pose(90.0, 0.0)
			_buildings.scroll_speed = 5.5 # 1面戦車戦に合う地上スクロール速度（構造物もこの3D路面へ完全固定で流れる!）
			_update_hud("[G] 1面ボス戦車：背景固定の地上構造物を下から粉砕突撃 → 360°ドリフト急停止!")
			var crush = _TankCrushProps.new()
			_actors.add_child(crush)
			# 1.2秒の砂煙予兆中に構造物が背景路面に乗って上から自然に流れ込み、突撃経路へちょうど揃う!
			crush.begin_warning_prelude(1.2)
			get_tree().create_timer(1.2, false).timeout.connect(func() -> void:
				if _current_demo != 12:
					return
				var boss := _BossTankScene.instantiate() as Enemy
				boss.pattern = _BossTankEnterPattern
				boss.boss_reach_time = 0.0
				for n in boss.find_children("*", "", true, false):
					if n is EnemyShooter:
						n.enabled = false
				_actors.add_child(boss))
		13:
			# 2面中盤：ドット絵高架トンネル通過＋背景固定の頭上架線青白スパーク!
			_buildings.intensity = 1.0
			_buildings.set_style(_Pixel3DBackdrop.Style.CITY_INDUSTRIAL)
			_buildings.set_rail_corridor_mode(true)
			_buildings.set_camera_pose(90.0, 0.0)
			_buildings.scroll_speed = 22.0
			_update_hud("[V] 2面中盤：ドット絵鉄道トンネル通過＆頭上架線スパーク（自機・弾幕の視認性維持!）")
			var tun = _Stage2TunnelCinema.new()
			tun.set("auto_wire_sparks", false)
			_actors.add_child(tun)
			tun.call("trigger_tunnel", 920.0)
			for t_sp in [0.4, 1.5, 2.8, 4.1]:
				get_tree().create_timer(t_sp, false).timeout.connect(func() -> void:
					if _current_demo == 13 and is_instance_valid(tun):
						tun.call("trigger_wire_spark", -1, t_sp > 2.0))
		14:
			# EX面ボス：ダライアス外伝 GREAT THING 風「UI退避 → 3D氷海急浮上 → 着水＆出港 → UI復帰」!
			_buildings.visible = false
			_update_hud("[X] EX面 GREAT THING風：UI退避 → 3Dレピド急浮上 → 着水出港 → UI復帰!")
			var gt = _LepidoGreatThing.new()
			gt.set("hold_y", 125.0)
			gt.set("hide_hud", true)
			add_child(gt)
			_active_great_thing = gt
			gt.connect("sail_out_handoff", func(pos : Vector2) -> void:
				if _current_demo != 14:
					return
				var lep := _LepidoScene.instantiate() as Enemy
				var dock := lep.get_node_or_null("LepidoDock")
				if dock:
					dock.set("use_great_thing_entry", false)
				var atk := lep.get_node_or_null("LepidoAttacks")
				if atk:
					atk.set_process(false)
				lep.global_position = pos
				_actors.add_child(lep)
				lep.visible = true
				lep.modulate.a = 0.0
				var tw := lep.create_tween()
				tw.tween_property(lep, "modulate:a", 1.0, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				tw.tween_callback(func() -> void:
					if is_instance_valid(lep):
						lep.set_meta(&"wake", 1.0)))
			gt.call("start")

func _swan_stage_name(idx : int) -> String:
	match idx:
		0: return "第1段階: 上空"
		1: return "第2段階: 雲の中"
		_: return "第3段階: 海上低空"

func _on_raid_arrived(positions : Array[Vector2]) -> void:
	for p in positions:
		var e := _FormationScene.instantiate() as Enemy
		e.pattern = null
		_actors.add_child(e)
		e.global_position = p
		Explosion.spawn(get_tree(), Explosion.WAVE, p, 0.7)

func _spawn_caption(key : String) -> void:
	if not _StageCaption.CHAPTERS.has(key):
		return
	var cap = _StageCaption.new()
	cap.setup(_StageCaption.CHAPTERS[key])
	add_child(cap)

func _update_hud(status : String) -> void:
	if _hud_label:
		_hud_label.text = "%s\n[1]1面 [G]戦車 [2]3面海塔 [4]横戦 [7]列車3D [8]スワン [9]2面 [V]2面トンネル [0]4面縦穴 [B]4面壁 [X]EX浮上 [R]再生" % status
