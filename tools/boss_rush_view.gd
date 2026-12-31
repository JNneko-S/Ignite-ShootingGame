extends Node
class_name BossRushView
## テスト用ボスラッシュ(新ボス3体 × 3形態 × カウンター大技)の進行・確認ツール。
## tools/boss_rush_test.tscn を F6 で実行すると、ボス1 → ボス2 → ボス3 を連続で戦える。
##   PgUp / PgDn / F1-F3 : ボス切替(1〜3)
##   N                   : 次の形態 / カウンター大技へ即スキップ(動作確認用)
##   1-4                 : 難易度切替(EASY / NORMAL / HARD / ANOTHER)
##   I                   : 無敵のオンオフ
##   G                   : イグナイトゲージ MAX

const STAGE := "res://tools/boss_rush_stage.tscn"
const LEVEL_NAMES := ["EASY", "NORMAL", "HARD", "ANOTHER"]
const BOSS_HOME := Vector2(240, 128)

## [表示名, シーンパス, カウンター配置メモ, 特徴メモ]
const BOSSES := [
	[
		"重装甲戦略爆撃機 ガルーダ・フォートレス",
		"res://GameScene/Enemy/BossRush/boss_rush_01_garuda.tscn",
		"第2形態突入前",
		"凍結・レンガ・砲台 / 後半歯車ビット6基",
	],
	[
		"超高速殲滅機動翼 クリムゾン・ヴァルキリー",
		"res://GameScene/Enemy/BossRush/boss_rush_02_valkyrie.tscn",
		"第3形態突入前",
		"赤いむち・稲妻 / 後半レーザー＆歯車ビット8基",
	],
	[
		"自律子機母艦 セラフ・オービタル",
		"res://GameScene/Enemy/BossRush/boss_rush_03_seraph.tscn",
		"第3形態突破後(撃破直前)",
		"初期展開オービタル6ビット(周回→挟み→リサージュ)",
	],
	[
		"終焉機神 アポカリプス [ラスボス]",
		"res://GameScene/Enemy/BossRush/boss_rush_04_apocalypse.tscn",
		"第2形態中＋撃破直前(異色紫弾×2)",
		"各形態4弾幕×3形態＋6子機＋紫ブーメラン/ヘアピンカウンター",
	],
]

static var start_boss : int = 0
static var level : int = 1
static var _args_read : bool = false

@export var is_launcher : bool = false
@export var default_boss : int = 0

var _gm : GameManager
var _runner : StageRunner
var _boss : Enemy
var _label : Label
var _boss_idx : int = 0
var _time : float = 0.0
var _sway_t : float = 0.0
var _hits : int = 0
var _entering : bool = false
var _transitioning : bool = false
var _cleared_all : bool = false

func _ready() -> void:
	if is_launcher:
		start_boss = default_boss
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
	_boss_idx = clampi(start_boss, 0, BOSSES.size() - 1)
	_runner.stage_started.connect(func() -> void: _spawn_boss(_boss_idx))

func _read_args() -> void:
	if _args_read:
		return
	_args_read = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--boss="):
			start_boss = clampi(int(arg.get_slice("=", 1)), 0, BOSSES.size() - 1)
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
	_label.position = Vector2(6, 56)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_label)
	add_child(layer)

func _spawn_boss(idx : int) -> void:
	_boss_idx = clampi(idx, 0, BOSSES.size() - 1)
	_cleared_all = false
	_transitioning = false
	_time = 0.0
	_sway_t = 0.0
	EnemyBullet.vanish_all(get_tree(), BOSS_HOME, 0.25, true)
	BulletServerHost.clear_in(get_tree())
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e):
			e.queue_free()
	_boss = null
	var entry : Array = BOSSES[_boss_idx]
	var packed := load(str(entry[1])) as PackedScene
	if packed == null:
		push_error("BossRushView: failed to load %s" % str(entry[1]))
		return
	var boss := packed.instantiate() as Enemy
	boss.position = BOSS_HOME + Vector2(0.0, -180.0)
	_runner.enemy_parent.add_child(boss)
	_boss = boss
	boss.died.connect(_on_boss_died)
	var thresholds : Array[float] = [0.66, 0.33]
	_runner.boss_spawned.emit(boss, str(entry[0]), thresholds)
	FloatingText.spawn(get_tree(), BOSS_HOME + Vector2(0, 70), "BOSS %d / %d" % [_boss_idx + 1, BOSSES.size()], Color(1.0, 0.78, 0.3), 16)
	FloatingText.spawn(get_tree(), BOSS_HOME + Vector2(0, 92), str(entry[0]), Color(1.0, 0.96, 0.88), 12)
	_entering = true
	EnemyShooter.hold_fire(1.05)
	var tw := boss.create_tween()
	tw.tween_property(boss, "position", BOSS_HOME, 0.95).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await tw.finished
	_entering = false

func _on_boss_died(_enemy : Enemy) -> void:
	if _transitioning:
		return
	_transitioning = true
	EnemyBullet.vanish_all(get_tree(), BOSS_HOME, 0.35, true)
	BulletServerHost.clear_in(get_tree())
	if _boss_idx + 1 >= BOSSES.size():
		_cleared_all = true
		FloatingText.spawn(get_tree(), Vector2(240, 260), "BOSS RUSH ALL CLEAR!", Color(1.0, 0.92, 0.4), 20)
		return
	# 次のボスへ進む前にイグナイトを1レベル分サービス回復
	if _gm:
		_gm.raise_ignite_level()
	FloatingText.spawn(get_tree(), Vector2(240, 250), "BOSS %d DEFEATED!" % (_boss_idx + 1), Color(0.6, 1.0, 0.8), 16)
	await get_tree().create_timer(2.2, false).timeout
	if is_inside_tree() and _transitioning:
		_spawn_boss(_boss_idx + 1)

func _physics_process(delta : float) -> void:
	if is_launcher or _label == null:
		return
	_time += delta
	var phase_idx := 0
	var in_spell := false
	if is_instance_valid(_boss) and not _boss._is_dead:
		in_spell = bool(_boss.get_meta(&"counter_spell", false))
		for c in _boss.get_children():
			if c is BossPhaseController:
				phase_idx = (c as BossPhaseController).current_phase()
				break
		if not _entering and not in_spell:
			_sway_t += delta
			var target := BOSS_HOME + Vector2(sin(_sway_t * 0.55) * 44.0, sin(_sway_t * 0.9) * 10.0)
			_boss.position = _boss.position.lerp(target, 1.0 - exp(-5.0 * delta))
		elif in_spell:
			_boss.position = _boss.position.lerp(BOSS_HOME, 1.0 - exp(-4.0 * delta))
	var entry : Array = BOSSES[_boss_idx]
	var state_str := "ALL CLEAR!" if _cleared_all else ("COUNTER" if in_spell else "第%d形態/3" % (phase_idx + 1))
	_label.text = "BOSS %d/%d [%s] %s 被弾%d%s (CS:%s)\nF1-F4 ボス  N 次形態/CS  1-4 難  I 無敵  G 満" % [
		_boss_idx + 1, BOSSES.size(), state_str,
		LEVEL_NAMES[level], _hits, " 無敵" if DebugTools.invincible else "", str(entry[2])
	]

## N キー: テスト用に次の形態(またはカウンター大技)へスキップ
func _skip_phase() -> void:
	if not is_instance_valid(_boss) or _boss._is_dead:
		return
	# カウンター大技中なら残り耐久を0にして即突破
	for c in _boss.get_children():
		if c is CounterSpell and (c as CounterSpell).is_active():
			(c as CounterSpell).endurance_left = 0.0
			return
	var hp := _boss.hp_component
	if hp == null or hp.max_hp <= 0:
		return
	var ratio := float(hp.hp) / float(hp.max_hp)
	# 未発動の HP 閾値カウンター(第2形態中 0.50 など)があればそこへ先にスキップ!
	var next_cs_ratio := -1.0
	for c in _boss.get_children():
		if c is CounterSpell:
			var cs := c as CounterSpell
			if cs.trigger_hp_ratio > 0.0 and not cs._done and ratio > cs.trigger_hp_ratio + 0.01:
				next_cs_ratio = maxf(next_cs_ratio, cs.trigger_hp_ratio)
	var target_hp := 0
	if ratio > 0.67:
		target_hp = int(hp.max_hp * 0.65)
	elif next_cs_ratio > 0.34 and ratio > next_cs_ratio + 0.01:
		target_hp = int(hp.max_hp * (next_cs_ratio - 0.01))
	elif ratio > 0.34:
		target_hp = int(hp.max_hp * 0.32)
	else:
		target_hp = 0
	var dmg := maxi(hp.hp - target_hp, 1)
	hp.apply_damage(dmg)

func _unhandled_key_input(event : InputEvent) -> void:
	var key := event as InputEventKey
	if is_launcher or key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_PAGEDOWN:
			_spawn_boss((_boss_idx + 1) % BOSSES.size())
		KEY_PAGEUP:
			_spawn_boss((_boss_idx - 1 + BOSSES.size()) % BOSSES.size())
		KEY_F1:
			_spawn_boss(0)
		KEY_F2:
			_spawn_boss(1)
		KEY_F3:
			_spawn_boss(2)
		KEY_F4:
			_spawn_boss(3)
		KEY_N:
			_skip_phase()
		KEY_1, KEY_2, KEY_3, KEY_4:
			level = key.keycode - KEY_1
			start_boss = _boss_idx
			_open_stage()
		KEY_I:
			DebugTools.invincible = not DebugTools.invincible
		KEY_G:
			_gm.ignite.add_value(_gm.ignite.max_value())
