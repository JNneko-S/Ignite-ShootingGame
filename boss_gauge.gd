extends CanvasLayer
class_name BossGauge
## ボスのHPゲージ。シーン(GameScene/UI/boss_gauge.tscn)をステージのシーンに置いて使う。
## 見た目(色・位置・大きさ)は、シーンの中で変える。バーの幅と高さは Root/Back の大きさで決まる。Root は普段は非表示。
##
## 使い方:
##   ・SpawnEvent の is_boss をオンにすると、StageRunner の合図で、自動でボスに繋がる
##   ・手動なら bind(enemy.hp_component, "ボス名", [0.66, 0.33], enemy) を呼ぶ
##
## 動き(全てTween):
##   出現    : 上から滑り込み、ゲージが 0 → 満タン まで伸びる
##   被ダメージ: 赤いバーが素早く下がり、黄色いバーが遅れて追いかける。白く光り、軽く揺れる
##   フェーズ  : 目印(縦線)を割ると、大きく光って揺れ、phase_changed が出る
##   HPが少ない: バーが赤く脈打つ
##   撃破    : 黄色いバーが落ち切ってから、光って消える

## 目印(縦線)を割ったときに出る。0 から数える。弾幕の切り替えなどに使える
signal phase_changed(index : int)

## HPの割合がこれ以下になると、バーが脈打つ
const LOW_HP_RATIO : float = 0.3


## 未設定なら、"stage_runner" グループから探す
@export var stage_runner : StageRunner

@onready var _root : Control = $Root
@onready var _damage_bar : ColorRect = $Root/DamageBar
@onready var _main_bar : ColorRect = $Root/MainBar
@onready var _flash : ColorRect = $Root/Flash
@onready var _pulse : ColorRect = $Root/Pulse
@onready var _name_label : Label = $Root/NameLabel
## ゲージの元の位置と大きさ(シーンの Root と Back で決まる)
var _root_base : Vector2
var _bar_width : float = 260.0
var _bar_height : float = 14.0
var _ticks : Array[ColorRect] = []

var _hp : HPComponent
var _boss : Node
var _thresholds : Array[float] = []
var _target_ratio : float = 1.0 # HPの本当の割合
var _main_ratio : float = 0.0   # 赤いバーに出ている割合
var _damage_ratio : float = 0.0 # 黄色いバーに出ている割合
var _intro_ratio : float = 1.0
var _active : bool = false
var _intro_playing : bool = false
var _outro_started : bool = false
var _last_shake_msec : int = 0

var _intro_tween : Tween
var _main_tween : Tween
var _damage_tween : Tween
var _flash_tween : Tween
var _shake_tween : Tween
var _pulse_tween : Tween
var _outro_tween : Tween
## 次に出るボスのゲージを、すぐには出さずに待たせる(裏ボス Union: 登場の演出と咆哮が終わってから出す)。
## 待たせたゲージは、release_intro() で出る
static var hold_next_intro : bool = false
var _intro_held : bool = false
## カウンター大技の耐久ゲージを出しているあいだ(紫。HPの変化は映さない)
var _endurance : bool = false
var _endurance_ratio : float = 1.0
var _normal_colors : Array[Color] = []
const ENDURANCE_COLOR := Color(0.66, 0.25, 1.0)

func begin_endurance(enemy : Node) -> void:
	if not _active or _boss != enemy:
		return
	for t in [_intro_tween, _main_tween, _damage_tween, _pulse_tween]:
		_kill(t)
	_intro_playing = false
	_pulse.color.a = 0.0
	_endurance = true
	_endurance_ratio = 1.0
	_normal_colors = [_main_bar.color, _damage_bar.color]
	_main_bar.color = ENDURANCE_COLOR
	_damage_bar.color = ENDURANCE_COLOR.darkened(0.45)
	_set_main(1.0)
	_set_damage(1.0)
	_flash_hit(1.0, 0.4)
	_shake(8.0, true)

func set_endurance(ratio : float) -> void:
	if not _endurance or _outro_started:
		return
	if _endurance_ratio - ratio > 0.05: # COUNTER BREAK で大きく削れた
		_flash_hit(1.0, 0.35)
		_shake(10.0, true)
	_endurance_ratio = ratio
	_set_main(ratio)
	_set_damage(ratio)

func end_endurance() -> void:
	if not _endurance:
		return
	_endurance = false
	_main_bar.color = _normal_colors[0]
	_damage_bar.color = _normal_colors[1]
	if _hp:
		_target_ratio = _ratio_of(_hp)
		_animate_to(_target_ratio)
		_update_low_hp()

func _ready() -> void:
	_root.visible = false
	add_to_group("boss_gauge")
	if GameSettings.ui_style == GameSettings.UiStyle.OLD:
		_apply_old_style()
	_root_base = _root.position
	var back := $Root/Back as ColorRect
	_bar_width = back.size.x
	_bar_height = back.size.y
	_connect_runner.call_deferred() # 全ノードの準備が終わってから探す

func _connect_runner() -> void:
	if stage_runner:
		stage_runner.boss_spawned.connect(_on_boss_spawned)
		return
	for node in get_tree().get_nodes_in_group("stage_runner"):
		(node as StageRunner).boss_spawned.connect(_on_boss_spawned)

func _on_boss_spawned(enemy : Enemy, boss_name : String, thresholds : Array[float]) -> void:
	# 何機かでまとめて出てくるボスは、全機の HP の合計(SquadHP)につなぐ
	if enemy.has_meta(&"squad_hp"):
		var squad := enemy.get_meta(&"squad_hp") as SquadHP
		if is_instance_valid(squad):
			bind(squad, boss_name, thresholds, squad)
			return
	bind(enemy.hp_component, boss_name, thresholds, enemy)

# ---------------------------------------------------------------- 組み立て

func _rect(color : Color, pos : Vector2, rect_size : Vector2) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.position = pos
	rect.size = rect_size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(rect)
	return rect

func _make_ticks() -> void:
	for tick in _ticks:
		tick.queue_free()
	_ticks.clear()
	for t in _thresholds:
		_ticks.append(_rect(Color(1.0, 0.97, 0.92, 0.95),
			Vector2(_bar_width * t - 0.5, -3.0), Vector2(1.0, _bar_height + 6.0)))
		_root.move_child(_name_label, -1)

# ---------------------------------------------------------------- 接続

## hp: ボスのHPComponent / thresholds: フェーズの目印にするHPの割合(例 [0.66, 0.33])
func bind(hp : HPComponent, boss_name : String = "", thresholds : Array[float] = [], boss : Node = null) -> void:
	_unbind()
	_hp = hp
	_boss = boss
	_thresholds = thresholds.duplicate()
	_name_label.text = boss_name
	_target_ratio = _ratio_of(hp)
	hp.hp_changed.connect(_on_hp_changed)
	hp.is_dead.connect(_on_dead)
	if boss:
		boss.tree_exiting.connect(_on_boss_gone)
	_make_ticks()
	_play_intro()

func _unbind(kill_outro : bool = true) -> void:
	end_endurance()
	if _hp and is_instance_valid(_hp):
		if _hp.hp_changed.is_connected(_on_hp_changed):
			_hp.hp_changed.disconnect(_on_hp_changed)
		if _hp.is_dead.is_connected(_on_dead):
			_hp.is_dead.disconnect(_on_dead)
	if _boss and is_instance_valid(_boss) and _boss.tree_exiting.is_connected(_on_boss_gone):
		_boss.tree_exiting.disconnect(_on_boss_gone)
	_hp = null
	_boss = null
	for t in [_intro_tween, _main_tween, _damage_tween, _flash_tween, _shake_tween, _pulse_tween]:
		_kill(t)
	if kill_outro:
		_kill(_outro_tween) # 退場の最後(自分のコールバック内)から呼ぶときは、止めない
	_pulse.color.a = 0.0
	_flash.color.a = 0.0
	_active = false
	_intro_playing = false
	_outro_started = false

func _ratio_of(hp : HPComponent) -> float:
	return clampf(float(hp.hp) / float(maxi(hp.max_hp, 1)), 0.0, 1.0)

func _kill(tween : Tween) -> void:
	if tween and tween.is_valid():
		tween.kill()

# ---------------------------------------------------------------- 値の反映

func _set_main(ratio : float) -> void:
	_main_ratio = ratio
	var width := _bar_width * ratio
	_main_bar.size.x = width
	_pulse.size.x = width
	_flash.size.x = width

func _set_damage(ratio : float) -> void:
	_damage_ratio = ratio
	_damage_bar.size.x = _bar_width * ratio

# ---------------------------------------------------------------- 出現

func _play_intro() -> void:
	if hold_next_intro:
		hold_next_intro = false
		_intro_held = true
		_active = true
		_root.visible = false
		return
	_intro_held = false
	_active = true
	_outro_started = false
	_intro_playing = true
	_intro_ratio = _target_ratio
	_root.visible = true
	_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_push_hud(true)
	_root.position = _root_base + Vector2(0.0, -36.0)
	_set_main(0.0)
	_set_damage(0.0)

	_intro_tween = create_tween()
	_intro_tween.tween_property(_root, "modulate:a", 1.0, 0.25)
	_intro_tween.parallel().tween_property(_root, "position", _root_base, 0.45)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# ゲージが 0 から伸びる
	_intro_tween.tween_method(_fill_intro, 0.0, 1.0, 1.1)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_callback(_end_intro)

func _fill_intro(progress : float) -> void:
	var ratio := progress * _intro_ratio
	_set_main(ratio)
	_set_damage(ratio)

func _end_intro() -> void:
	_intro_playing = false
	# 出現中にダメージを受けていたら、ここで追いつく
	if not is_equal_approx(_main_ratio, _target_ratio):
		_animate_to(_target_ratio)
	_update_low_hp()

# ---------------------------------------------------------------- HPの変化

func _on_hp_changed() -> void:
	if not _active or _hp == null or _outro_started or _endurance:
		return
	var old_ratio := _target_ratio
	var new_ratio := _ratio_of(_hp)
	_target_ratio = new_ratio
	if _intro_playing:
		return
	if new_ratio < old_ratio:
		_on_damaged(old_ratio, new_ratio)
	elif new_ratio > old_ratio:
		_animate_to(new_ratio) # 回復

func _on_damaged(old_ratio : float, new_ratio : float) -> void:
	# 赤いバー: 素早く下がる
	_kill(_main_tween)
	_main_tween = create_tween()
	_main_tween.tween_method(_set_main, _main_ratio, new_ratio, 0.12)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 黄色いバー: 攻撃が止まってから、遅れて追いつく(当たるたびに待ち直す)
	_kill(_damage_tween)
	_damage_tween = create_tween()
	_damage_tween.tween_interval(0.45)
	_damage_tween.tween_method(_set_damage, _damage_ratio, new_ratio, 0.5)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	_flash_hit(0.55, 0.18)
	_shake(clampf((old_ratio - new_ratio) * 40.0 + 2.0, 2.0, 8.0), false)
	for i in _thresholds.size():
		if old_ratio > _thresholds[i] and new_ratio <= _thresholds[i]:
			_phase_crossed(i)
	_update_low_hp()

## 赤と黄色のバーを、同時に目標まで動かす(回復や、出現中の遅れを取り戻すとき)
func _animate_to(ratio : float) -> void:
	_kill(_main_tween)
	_kill(_damage_tween)
	_main_tween = create_tween()
	_main_tween.tween_method(_set_main, _main_ratio, ratio, 0.3)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_damage_tween = create_tween()
	_damage_tween.tween_interval(0.2)
	_damage_tween.tween_method(_set_damage, _damage_ratio, ratio, 0.4)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

## フェーズの目印を割った: 大きく光って、強く揺れて、目印とボス名が弾む
func _phase_crossed(index : int) -> void:
	_flash_hit(1.0, 0.4)
	_shake(10.0, true)
	var tick := _ticks[index]
	tick.modulate = Color(3.0, 3.0, 1.2)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(tick, "modulate", Color.WHITE, 0.5)
	_name_label.scale = Vector2(1.35, 1.35)
	tween.tween_property(_name_label, "scale", Vector2.ONE, 0.4)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	phase_changed.emit(index)

# ---------------------------------------------------------------- 演出

## バーが白く光って、すぐ消える
func _flash_hit(alpha : float, time : float) -> void:
	_kill(_flash_tween)
	_flash.color.a = alpha
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## だんだん小さくなる揺れ。連続で当たっても、揺れすぎないよう間引く
func _shake(amplitude : float, force : bool) -> void:
	var now := GameClock.msec()
	if not force and now - _last_shake_msec < 70:
		return
	_last_shake_msec = now
	_kill(_shake_tween)
	_shake_tween = create_tween()
	var steps := 6
	for i in steps:
		var power := amplitude * (1.0 - float(i) / steps)
		var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * power
		_shake_tween.tween_property(_root, "position", _root_base + offset, 0.04)
	_shake_tween.tween_property(_root, "position", _root_base, 0.04)

## HPが少ないときは、バーが赤く脈打つ
func _update_low_hp() -> void:
	var low := _target_ratio > 0.0 and _target_ratio <= LOW_HP_RATIO
	if low:
		if _pulse_tween and _pulse_tween.is_valid():
			return
		_pulse_tween = create_tween().set_loops()
		_pulse_tween.tween_property(_pulse, "color:a", 0.45, 0.3)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulse_tween.tween_property(_pulse, "color:a", 0.0, 0.3)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_kill(_pulse_tween)
		_pulse.color.a = 0.0

# ---------------------------------------------------------------- 撃破・退場

func _on_dead() -> void:
	_play_outro()

## ボスが倒されずに消えたとき(画面外へ逃げたなど)
func _on_boss_gone() -> void:
	_play_outro()

func _play_outro() -> void:
	if not _active or _outro_started:
		return
	_outro_started = true
	_intro_playing = false
	_kill(_pulse_tween)
	_pulse.color.a = 0.0
	_animate_to(0.0) # 赤も黄色も、空まで落とす

	_outro_tween = create_tween()
	_outro_tween.tween_interval(0.9) # 黄色いバーが落ち切るまで待つ
	_outro_tween.tween_callback(func() -> void: _flash_hit(1.0, 0.3))
	_outro_tween.tween_interval(0.2)
	_outro_tween.tween_property(_root, "modulate:a", 0.0, 0.5)
	_outro_tween.parallel().tween_property(_root, "position", _root_base + Vector2(0.0, -24.0), 0.5)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_outro_tween.tween_callback(_finish_outro)

func _finish_outro() -> void:
	_push_hud(false)
	_root.visible = false
	_root.position = _root_base
	_unbind(false)

## 待たせていたゲージを出す(hold_next_intro で待たせたとき)
func release_intro() -> void:
	if not _intro_held:
		return
	_intro_held = false
	_target_ratio = _ratio_of(_hp) if _hp else _target_ratio
	_play_intro()

## 以前の配置(オプションの UI: OLD STYLE): 画面の上の真ん中に、幅 300 の太めのゲージ
func _apply_old_style() -> void:
	_set_offsets(_root, -150.0, 84.0, 150.0, 88.0)
	_set_offsets($Root/Frame, -6.0, 7.0, 300.0, 8.0)
	_set_offsets($Root/Back, 0.0, 0.0, 300.0, 4.0)
	for path in ["Root/DamageBar", "Root/MainBar", "Root/Pulse", "Root/Flash"]:
		var bar := get_node(path) as Control
		bar.offset_bottom = 4.0
	_set_offsets($Root/Mark, -6.0, -1.0, -3.0, 5.0)
	_set_offsets(_name_label, 0.0, -19.0, 300.0, -3.0)
	_name_label.pivot_offset = Vector2(300, 8)
	_name_label.add_theme_font_size_override("font_size", 12)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_old_style = true

func _set_offsets(control : Control, left : float, top : float, right : float, bottom : float) -> void:
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom

# ---------------------------------------------------------------- ほかの UI を押し下げる(新しい配置)

## ゲージが出ているあいだ、ほかの UI(残機・クリスタル・スコア)をこれだけ下げる(px)。ゲージと名前の高さ
const HUD_PUSH : float = 22.0
var _old_style : bool = false
var _push : float = 0.0
var _push_tween : Tween

## 新しい配置では、ゲージが画面のいちばん上に出るので、ほかの UI を下へ押し出す(消えたら戻す)。
## 受け取る側は "boss_push" グループに入り、set_boss_push(px) を持つ
func _push_hud(on : bool) -> void:
	if _old_style:
		return
	_kill(_push_tween)
	_push_tween = create_tween()
	_push_tween.tween_method(_apply_push, _push, HUD_PUSH if on else 0.0, 0.4 if on else 0.5)\
		.set_trans(Tween.TRANS_BACK if on else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN_OUT)

func _apply_push(value : float) -> void:
	_push = value
	get_tree().call_group("boss_push", "set_boss_push", value)
