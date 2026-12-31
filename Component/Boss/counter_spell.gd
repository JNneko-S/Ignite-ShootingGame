extends Node
class_name CounterSpell
const _PracticeCatalog := preload("res://Component/Practice/practice_catalog.gd")
const _ImpactFrame := preload("res://Component/Effect/impact_frame.gd")
## カウンター大技(耐久)。ボス(Enemy)の子に置く。
## 決まったきっかけで始まると、ボスのHPゲージが紫の「耐久ゲージ」になって満タンになり、ボスはいつもの攻撃をやめて「大技」を撃つ:
##   ・残留弾をばらまく(自分からグレイズしにいって、イグナイトのゲージをためる)
##   ・避けられるくらいの軽い攻撃
##   ・カウンター弾(ShotPattern の Counter Hp Ratio)。イグナイトで返して当てると(COUNTER BREAK)、耐久ゲージを大きく削れる
## 耐久ゲージは Duration 秒(60秒)で空になる。ショットを当て続けても、少し早まるだけ。大技のあいだ、ボスの本当のHPは減らない。
## COUNTER BREAK を1回以上決めて、一度も被弾せずに終えると、自機のまわりにイグナイトの回復アイテム(Lv2ぶん)が出る。
## きっかけ:
##   Trigger Hp Ratio … HPの割合がこれ以下になったら(1回だけ)
##   Trigger Phase    … ボスの段階(0 から)がこれになったら(1回だけ)
##   Lethal           … 倒れる直前(HP が 0 になるところ)で止まって始め、大技が終わったら倒れる

signal started
signal finished

## 大技の名前(始まるときに出す)
@export var spell_name : String = "COUNTER"
@export_range(-1.0, 1.0, 0.01) var trigger_hp_ratio : float = -1.0
@export var trigger_phase : int = -1
@export var lethal : bool = false
## 耐久ゲージが空になるまでの時間(秒)と、名前が出てから撃ち始めるまでの時間(秒)
@export var duration : float = 60.0
@export var start_delay : float = 1.4
## 大技で撃つ弾幕(同時に撃つ)
@export var patterns : Array[ShotPattern] = []
## 撃つ位置の目安にする砲口。空なら、ボスの EnemyShooterComponent の位置。
## 大技は、この位置に置いた大技専用の砲口から撃つ(ボスのステートが、いつもの砲口を動かしても、大技は邪魔されない)
@export var shooter : EnemyShooter
## 0 以上なら、大技の砲口を、ボスではなく画面のこの位置(見えている範囲の割合。(0.5, 0.4) なら真ん中の少し上)に置いたままにする。
## ボスが大技のあいだも動く(列車が車両を移るなど)ときに、大技の形が崩れたり、画面の外から撃ったりしないように
@export var screen_anchor : Vector2 = Vector2(-1.0, -1.0)
## 大技のあいだ止めておくもの(ボスを動かすステートや、移動の部品など)
@export var freeze_nodes : Array[Node] = []
## 大技のあいだにイグナイトで焼いた弾1発あたり、最後に落ちるスコアアイテムの点(0 なら落とさない)と、アイテムの数の上限
@export var burn_reward_points : int = 400
@export var burn_reward_max_items : int = 60

## オンなら、二周目(ANOTHER 以外)の大技は、一周目の NORMAL の弾幕(EASY は EASY の弾幕)に、薙ぎ払うレーザーを足したものにする
@export var loop2_normal_with_lasers : bool = false
## 0 より大きければ、COUNTER BREAK 1回で、耐久ゲージをこの割合だけ削る(0 なら、与えたダメージで決まる 10〜15%)
@export_range(0.0, 1.0, 0.01) var break_share : float = 0.0
## 大技の弾の量の倍率(1 でそのまま)。EASY / NORMAL / HARD だけに効く(ANOTHER は変えない)
@export_range(0.1, 1.0, 0.05) var density : float = 1.0

## HARD だけ: 大技の弾幕を、Hard Fire Time 秒撃って Hard Rest Time 秒休む、のくり返しにする(画面が弾で埋まらないように)。
## Hard Rest Time が 0 なら、撃ちっぱなし
@export var hard_fire_time : float = 2.5
@export var hard_rest_time : float = 0.0

const _SHOOTER_SCENE := preload("res://Component/Shooter/enemy_shooter_component.tscn")

var _enemy : Enemy
var _hp : HPComponent
## 大技専用の砲口(大技のあいだだけ、ボスの子に置く)
var _spell_shooter : EnemyShooter
var _done : bool = false
var _active : bool = false
var _burned_at_start : int = 0

## ショットを当てているあいだ、耐久ゲージが早く減る割合(当て続けても、60秒が55秒ほどになるだけ)
const SHOT_BONUS : float = 0.08
## COUNTER BREAK 1回で削る割合の下限と上限
const BREAK_MIN : float = 0.10
const BREAK_MAX : float = 0.15
## 同じ一斉射の弾が続けて当たっても、削るのは1回(秒)
const BREAK_COOLDOWN : float = 1.5
## ごほうびの回復アイテムの数と、回復するレベルの数（ANOTHER ノーミス時は2倍）
const REWARD_ITEMS : int = 8
const REWARD_LEVELS : int = 2
## COUNTER BREAK 時のレベル還元に上乗せする追加回復量（HARD以下=+0.5、ANOTHER=+0.25）
const BREAK_BONUS_LEVELS_NORMAL : float = 0.5
const BREAK_BONUS_LEVELS_ANOTHER : float = 0.25
## カウンター大技終了後の弾消し→再攻撃までの猶予(秒)
const FINISH_CEASEFIRE_TIME : float = 0.2
const _ITEM_SCENE := preload("res://GameScene/Item/ignite_item.tscn")

## 耐久ゲージの残り(秒)
var endurance_left : float = 0.0
## 耐久ゲージが減っている最中
var _running : bool = false
var _breaks : int = 0
var _missed : bool = false
var _shot_time : float = 0.0
var _break_wait : float = 0.0
## 同じイグナイト発動で消費レベルを二重還元しないための記録
var _refunded_activation : int = -1

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		return
	_hp = _enemy.get_node_or_null("HPComponent") as HPComponent # ボスより先に準備されるので、直接探す
	if _hp == null:
		return
	if shooter == null:
		shooter = _enemy.get_node_or_null("EnemyShooterComponent") as EnemyShooter
	if lethal:
		_hp.hp_floor = 1 # 倒れる直前で止める
		_hp.floor_reached.connect(_start)
	if trigger_hp_ratio > 0.0:
		_hp.hp_changed.connect(_on_hp_changed)
	if trigger_phase >= 0:
		var controller := _controller()
		if controller:
			controller.phase_started.connect(func(index : int) -> void:
				if index == trigger_phase:
					_start())

func is_active() -> bool:
	return _active

func _on_hp_changed() -> void:
	if _done or _active or _hp.max_hp <= 0 or _hp.hp <= 0:
		return
	if _hp.hp_floor > 0 and _hp.hp <= _hp.hp_floor:
		return # 倒れる直前で止まった: そこで始まる大技(Lethal)を先にする
	if float(_hp.hp) / _hp.max_hp <= trigger_hp_ratio:
		_start()

func _controller() -> BossPhaseController:
	for child in _enemy.get_children():
		if child is BossPhaseController:
			return child
	return null

func _start() -> void:
	if _done or _active or not is_inside_tree():
		return
	# ほかのカウンター大技が動いていたら、重ねない
	if _enemy.get_meta(&"counter_spell", false):
		return
	_active = true
	_enemy.set_meta(&"counter_spell", true)
	_begin_endurance()
	started.emit()
	_PracticeCatalog.note_spell(_enemy, spell_name) # プラクティスの解禁(カウンター大技を受けた)
	var tree := get_tree()
	EnemyBullet.vanish_all(tree, _enemy.global_position, 0.35, true)
	_announce()
	# いつもの攻撃と動きを止める(ワインダー等の予告線 AimWarning も即消去)
	if tree.current_scene:
		for node in tree.current_scene.find_children("*", "", true, false):
			if node is AimWarning:
				node.queue_free()
	for node in _enemy.find_children("*", "", true, false):
		if node is EnemyShooter:
			(node as EnemyShooter).suppressed = true
			(node as EnemyShooter).stop()
		elif node is BeamShooter:
			(node as BeamShooter).set_silenced(true)
	# 突撃の途中で大技が始まっても、そのまま降りてこないように、元の高さへ戻す
	for child in _enemy.get_children():
		if child is AfterburnerDive:
			(child as AfterburnerDive).cancel()
	for node in freeze_nodes:
		if is_instance_valid(node):
			node.process_mode = Node.PROCESS_MODE_DISABLED
	await tree.create_timer(start_delay, false).timeout
	if not _still_alive():
		return
	# 大技専用の砲口から撃つ(いつもの砲口は黙ったまま。ボスのステートがいつもの砲口に命令しても、大技は止まらない)
	_spell_shooter = _SHOOTER_SCENE.instantiate() as EnemyShooter
	_spell_shooter.autostart = false
	_spell_shooter.name = "CounterSpellShooter"
	_enemy.add_child(_spell_shooter)
	_spell_shooter.global_position = shooter.global_position if is_instance_valid(shooter) else _enemy.global_position
	if _anchored():
		_spell_shooter.top_level = true # ボスが動いても、ついていかない
		_spell_shooter.global_position = _anchor_point()
	var second := loop2_normal_with_lasers and RunConfig.second_round()
	_spell_shooter.set_patterns(_thinned(_loop2_patterns() if second else patterns), [], false, true) # どの難易度でも、残留弾・軽い攻撃・カウンター弾をそろえて撃つ
	_spell_shooter.set_meta(&"spell_lock", true)
	_burst_left = hard_fire_time
	_resting = false
	_bursts = hard_rest_time > 0.0 and not second and DifficultyTuning.chosen() == 2
	if second:
		_add_lasers()
	_burned_at_start = EnemyBullet.burned_total
	_running = true # ここから耐久ゲージが減る(空になったら _finish)


## 耐久ゲージを出して、ダメージをそちらで受ける
func _begin_endurance() -> void:
	endurance_left = duration
	_running = false
	_breaks = 0
	_missed = false
	_shot_time = 0.0
	_break_wait = 0.0
	_refunded_activation = -1
	_hp.absorber = _absorb
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and not player.damaged.is_connected(_on_player_damaged):
		player.damaged.connect(_on_player_damaged)
	get_tree().call_group("boss_gauge", "begin_endurance", _enemy)

func _on_player_damaged() -> void:
	_missed = true

func _absorb(amount : int, counter : bool) -> void:
	if not _running:
		return
	if not counter:
		_shot_time = 0.2
		return
	_breaks += 1
	if _break_wait > 0.0:
		return
	_break_wait = BREAK_COOLDOWN
	_ImpactFrame.play(get_tree(), _enemy.global_position, _ImpactFrame.Style.COUNTER_BREAK)
	_recover_ignite_on_break()
	var fraction := break_share if break_share > 0.0 else clampf(2.0 * amount / maxf(_hp.max_hp, 1.0), BREAK_MIN, BREAK_MAX)
	endurance_left = maxf(endurance_left - duration * fraction, 0.0)

## ANOTHER 難易度か（ANOTHER 専用ルール判定）
func _is_another() -> bool:
	return HazardRank.active or DifficultyTuning.chosen() >= 3

## COUNTER BREAK 成功時：消費したイグナイトレベルを還元し、さらに追加回復（HARD以下 +0.5 / ANOTHER +0.25）
func _recover_ignite_on_break() -> void:
	var gm := StageCarry._game_manager(get_tree())
	if gm == null or gm.ignite == null:
		return
	var bonus := BREAK_BONUS_LEVELS_ANOTHER if _is_another() else BREAK_BONUS_LEVELS_NORMAL
	var returned := 0.0
	if gm.ignite_activation_count != _refunded_activation:
		_refunded_activation = gm.ignite_activation_count
		returned = float(maxi(gm.last_ignite_used_levels, 0))
	var add := returned + bonus
	if add > 0.0:
		gm.ignite.add_levels(add)

## 被弾せずに、COUNTER BREAK を決めて耐えきった: 自機のまわりに回復アイテムをばらまく（ANOTHER は HARD の2倍）
func _drop_endurance_reward() -> void:
	var tree := get_tree()
	var player := tree.get_first_node_in_group("player") as Player
	var game_manager := StageCarry._game_manager(tree)
	if player == null or game_manager == null or _missed or _breaks <= 0:
		return
	var gauge := game_manager.ignite
	var reward_levels := REWARD_LEVELS * 2 if _is_another() else REWARD_LEVELS
	var item_count := REWARD_ITEMS * 2 if _is_another() else REWARD_ITEMS
	var total := gauge.threshold(mini(gauge.level + reward_levels, IgniteGauge.MAX_LEVEL)) - gauge.threshold(gauge.level)
	if total <= 0.0:
		total = gauge.threshold(IgniteGauge.MAX_LEVEL) - gauge.threshold(maxi(IgniteGauge.MAX_LEVEL - reward_levels, 0))
	var view := CameraView.visible_rect(_enemy).grow(-24.0)
	for i in item_count:
		var item := _ITEM_SCENE.instantiate() as IgniteItem
		var out := Vector2.from_angle(TAU * i / item_count)
		item.setup(player, total / item_count, out * 60.0)
		item.collected.connect(gauge.add_value)
		tree.current_scene.add_child(item)
		item.global_position = (player.global_position + out * 48.0).clamp(view.position, view.end)
	FloatingText.spawn(tree, player.global_position + Vector2(0, -60), "ENDURANCE BONUS", Color(0.85, 0.6, 1.0), 16)

## density の分だけ弾を減らした写し。撃ち続ける弾は間をあけ(撃っている時間は同じ)、数回で撃つ弾は1回の本数を減らす
func _thinned(list : Array[ShotPattern]) -> Array[ShotPattern]:
	if density >= 1.0 or DifficultyTuning.chosen() >= 3:
		return list
	var result : Array[ShotPattern] = []
	for p in list:
		var copy := p.duplicate(false) as ShotPattern
		if p.shot_count >= 4:
			copy.shot_count = maxi(roundi(p.shot_count * density), 1)
			copy.interval = p.interval * p.shot_count / copy.shot_count
		elif p.bullet_count > 1:
			copy.bullet_count = maxi(roundi(p.bullet_count * density), 1)
		result.append(copy)
	return result

## 二周目の大技の弾幕: 一周目の NORMAL(EASY を選んでいれば EASY)の段の弾幕を、選んだ難易度に関係なく撃てる写しにする
func _loop2_patterns() -> Array[ShotPattern]:
	var tier := mini(DifficultyTuning.chosen(), 1)
	var list : Array[ShotPattern] = []
	for p in patterns:
		if p and p.min_difficulty == tier and p.max_difficulty == tier:
			var copy := p.duplicate(false) as ShotPattern
			copy.min_difficulty = 0
			copy.max_difficulty = 3
			list.append(copy)
	return list if not list.is_empty() else patterns

## 二周目の大技のレーザー: ボスの左右から、外側から内側へゆっくり薙ぐ。左右が交互に撃つ(同時には閉じない)
var _lasers : Array[BeamShooter] = []

func _add_lasers() -> void:
	for side in [-1.0, 1.0]:
		var beam := BeamShooter.new()
		beam.position = Vector2(90.0 * side, 20.0)
		beam.start_angle_deg = 90.0 - 40.0 * side
		beam.sweep_deg = 28.0
		beam.clockwise = side > 0.0
		beam.width = 18.0
		beam.warn_time = 1.2
		beam.fire_time = 1.8
		beam.rest_time = 3.6
		beam.start_delay = 2.0 if side < 0.0 else 5.3
		beam.color = Color(1.0, 0.62, 0.2)
		_enemy.add_child(beam)
		_lasers.append(beam)

func _remove_lasers() -> void:
	for beam in _lasers:
		if is_instance_valid(beam):
			beam.stop_beam()
			beam.queue_free()
	_lasers.clear()

## 大技のあいだにイグナイトで焼いた弾の数だけ、最後にボスからスコアアイテムが落ちる(たくさん焼くほど、たくさん落ちる)
func _drop_burn_reward() -> void:
	var burned := maxi(EnemyBullet.burned_total - _burned_at_start, 0)
	if burned <= 0 or burn_reward_points <= 0:
		return
	var score_system := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score_system == null:
		return
	var count := clampi(ceili(burned / 3.0), 4, burn_reward_max_items)
	score_system.spawn_items(_enemy.global_position, burned * burn_reward_points, count, 2.4)

func _anchored() -> bool:
	return screen_anchor.x >= 0.0 and screen_anchor.y >= 0.0

## HARD の撃つ・休むの切り替え。撃ち直すたびに、弾幕は最初(Start Delay)から
var _bursts : bool = false
var _resting : bool = false
var _burst_left : float = 0.0

func _update_burst(delta : float) -> void:
	if not _bursts or not is_instance_valid(_spell_shooter):
		return
	_burst_left -= delta
	if _burst_left > 0.0:
		return
	_resting = not _resting
	_burst_left = hard_rest_time if _resting else hard_fire_time
	_spell_shooter.remove_meta(&"spell_lock")
	if _resting:
		_spell_shooter.stop()
	else:
		_spell_shooter.set_patterns(_thinned(patterns), [], false, true)
	_spell_shooter.set_meta(&"spell_lock", true)

## Screen Anchor の、今の画面での位置
func _anchor_point() -> Vector2:
	var view := CameraView.visible_rect(_enemy)
	return view.position + view.size * screen_anchor

func _physics_process(delta : float) -> void:
	if _running and _still_alive():
		_update_burst(delta)
		_shot_time = maxf(_shot_time - delta, 0.0)
		_break_wait = maxf(_break_wait - delta, 0.0)
		endurance_left = maxf(endurance_left - delta * (1.0 + (SHOT_BONUS if _shot_time > 0.0 else 0.0)), 0.0)
		get_tree().call_group("boss_gauge", "set_endurance", endurance_left / maxf(duration, 0.01))
		if endurance_left <= 0.0:
			_finish()
			return
	if _active and _anchored() and is_instance_valid(_spell_shooter):
		_spell_shooter.global_position = _anchor_point() # 画面が動いても(縦に流れるステージなど)、画面の同じ位置に

func _still_alive() -> bool:
	return is_inside_tree() and is_instance_valid(_enemy) and not _enemy._is_dead

func _finish() -> void:
	_remove_lasers()
	_running = false
	_hp.absorber = Callable()
	var tree := get_tree()
	var player := tree.get_first_node_in_group("player") as Player
	if player and player.damaged.is_connected(_on_player_damaged):
		player.damaged.disconnect(_on_player_damaged)
	tree.call_group("boss_gauge", "end_endurance")
	_drop_endurance_reward()
	_active = false
	_done = true
	if is_instance_valid(_spell_shooter):
		_spell_shooter.remove_meta(&"spell_lock")
		_spell_shooter.stop()
		_spell_shooter.queue_free()
		_spell_shooter = null
	_enemy.remove_meta(&"counter_spell")
	finished.emit()
	_drop_burn_reward()

	# 終了後: 全敵弾をスコアアイテムへ変換 ＋ 0.2秒間撃たない ＋ 画面内アイテムを自動回収!
	EnemyBullet.vanish_all(tree, _enemy.global_position, 0.10, true)
	EnemyShooter.hold_fire(FINISH_CEASEFIRE_TIME)
	var score_system := tree.get_first_node_in_group("score_system") as ScoreSystem
	if score_system:
		score_system.collect_all_items.call_deferred()

	if lethal:
		if score_system:
			score_system.collect_everything.call_deferred()
		# 大技を撃ちきって、力尽きる
		_hp.hp_floor = 0
		_hp.apply_damage(_hp.hp + 1)
		return

	# 0.14s で弾消し変換完了直後のアイテム全体を自動回収し、計 0.20s 経過後に通常攻撃へ復帰!
	await tree.create_timer(0.14, false).timeout
	if not is_inside_tree():
		return
	if is_instance_valid(score_system):
		score_system.collect_everything()
	await tree.create_timer(maxf(FINISH_CEASEFIRE_TIME - 0.14, 0.01), false).timeout
	if not _still_alive():
		return
	if is_instance_valid(score_system):
		score_system.collect_everything()

	for node in freeze_nodes:
		if is_instance_valid(node):
			node.process_mode = Node.PROCESS_MODE_INHERIT
	var controller := _controller()
	if controller:
		controller.resume_after_counter_spell()
	else:
		for node in _enemy.find_children("*", "", true, false):
			if node is EnemyShooter:
				(node as EnemyShooter).suppressed = false
				if (node as EnemyShooter).has_phases():
					(node as EnemyShooter).set_phase(0, true)
			elif node is BeamShooter:
				(node as BeamShooter).set_silenced(false)
	_advance_state_machine()

## ステートで動くボス(ブラックスワンなど)は、大技のあいだに止まっていた攻撃のステートの続きではなく、
## 次のステートへすぐ移る(続きだと、撃ち損ねたまま、残りの時間だけ何もしなくなる)
func _advance_state_machine() -> void:
	var machine := _enemy.get_node_or_null("StateMachine") as StateMachine
	if machine == null or not machine.current_state is BossState:
		return
	var current := machine.current_state as BossState
	var next_name := current.another_next_state if HazardRank.active and current.another_next_state != "" else current.next_state
	if next_name == "":
		return
	machine.on_child_transition(current, next_name)

## 大技の名前を、ボスの下に大きく出す
func _announce() -> void:
	var tree := get_tree()
	ScreenFlash.play(tree, 0.3)
	var at := _enemy.global_position + Vector2(0, 70)
	FloatingText.spawn(tree, at, "COUNTER CHANCE", Color(1.0, 0.6, 0.2), 16)
	FloatingText.spawn(tree, at + Vector2(0, 20), spell_name, Color(1.0, 0.95, 0.85), 13)
