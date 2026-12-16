extends CanvasLayer
class_name IntroTutorial
## 出撃のときの操作チュートリアル。はじめて出撃したときだけ(難易度を問わない)、雲の上で行う(StageIntro が置く)。
## 母艦が自機を切り離して去ったあと、雲が晴れる前に、実際に操作させて覚えてもらう:
##   1. 操縦        … 移動と、低速移動
##   2. ショット    … 出てきた的を3つ壊す
##   3. グレイズ    … 弾をかすめて炎(体力)をためる
##   4. 焼く        … 止まったままイグナイトして、まわりの弾を燃やす
##   5. 跡は鏡      … 動きながらイグナイトして、通った跡で弾を跳ね返す
##   6. 長押し      … 全レベルを使う MAXイグナイト
##   (COMPASS は 4〜6 のかわりに、ソナーと MAXソナー)
##   最後に、ピンチのかわし方と稼ぎ方を読んでもらう(ショットで次へ)
## 説明の文は、最後に触ったのがキーボードかコントローラーかで切り替わる。
## ポーズのボタン(Esc / START)で、いつでもスキップできる。終えたか飛ばしたら、次からは出さない(TutorialProgress)。
## 練習で増えたゲージ・スコア・ショット強化と、イグナイトを使った回数は、終わったら元に戻す。

signal finished

## 動いているあいだ true(ポーズ画面は開かない。ポーズのボタンはスキップに使う)
static var active : bool = false

const SKIP_ACTION : StringName = &"UI_Pause"
## コントローラーの、ボタンの呼び方
const PAD := {"UI_Focus": "X / LB / LT", "UI_Shoot": "A / RB", "UI_Ignite": "B / Y / RT", "UI_Pause": "START"}
const PRACTICE_BULLET : PackedScene = preload("res://GameScene/Bullet/E_Red_Normal.tscn")
## このチュートリアルで教える、EASY の案内
const TUTORED_TIPS := ["graze", "level", "ignite"]
const OK_SOUND : AudioStream = preload("res://Assets/Sounds/Score/AS_897229_ポチン（報酬獲得・クーポン・エントリー）.mp3")

## 移動で動く距離(px)、低速で動く時間(秒)、壊す的の数と体力、グレイズする回数
@export var move_goal : float = 350.0
@export var focus_goal : float = 1.0
@export var target_count : int = 3
@export var target_hp : int = 40
@export var graze_goal : int = 8
## 焼く弾と、鏡で返す弾の数
@export var burn_goal : int = 6
@export var reflect_goal : int = 8
## グレイズとイグナイトの練習の長さの上限(秒)。できなくても、これで次へ進む
@export var graze_timeout : float = 25.0
@export var ignite_timeout : float = 35.0
## 読むだけの説明を出しておく秒数の上限(ショットで次へ進める)
@export var read_time : float = 14.0

var player : Player
## 練習の弾を撃つ場所。空なら、画面の上の真ん中から撃つ
var mothership : Node2D

var _pad : bool = false
var _skipped : bool = false
var _step_title : String = ""
var _progress : String = ""
var _panel : PanelContainer
var _title : Label
var _body : RichTextLabel
var _status : Label
var _skip_label : Label
var _ok_player : AudioStreamPlayer
var _targets : Array[Node2D] = []
var _grazes : int = 0
var _ignited : bool = false
## 長押し(全レベル)のイグナイトを出せたか
var _max_ignited : bool = false
## 焼いた弾と、鏡で返した弾の数
var _burned : int = 0
var _reflected : int = 0
var _step_number : int = 0
var _step_total : int = 0
var _was_invincible : bool = false
## 練習の前の状態(終わったら戻す)
var _saved : Dictionary = {}

## このプレイで、チュートリアルをするか(まだ終えていない。どの難易度でも)
static func should_run() -> bool:
	return not TutorialProgress.intro_done()

func _ready() -> void:
	layer = 27
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_pad = not Input.get_connected_joypads().is_empty()
	_build()

## チュートリアルをする。終わる(か、飛ばす)まで await できる
func run() -> void:
	active = true
	_was_invincible = DebugTools.invincible
	DebugTools.invincible = true # 練習の弾に当たっても、やられない(グレイズはできる)
	# EASY の案内(グレイズ・レベル・イグナイト)は、ここで教えるので出さない(飛ばしたら、元どおり出す)
	for tip in TUTORED_TIPS:
		EasyGuide._shown[tip] = true
	_save_state()
	if player:
		player.graze_hit.connect(_on_graze)
		player.ignite_toggled.connect(_on_ignite_toggled)
		if player.ignite_aura:
			player.ignite_aura.burned.connect(_on_burned)
			player.ignite_aura.reflected.connect(_on_reflected)
	var steps : Array[Callable] = [_step_move, _step_shoot, _step_graze]
	if player is CompassPlayer:
		steps.append_array([_step_sonar, _step_max_ignite])
	else:
		steps.append_array([_step_burn, _step_mirror, _step_max_ignite])
	steps.append_array([_step_pinch, _step_reward])
	_step_total = steps.size()
	for i in steps.size():
		if _skipped:
			break
		_step_number = i + 1
		await steps[i].call()
	if not _skipped:
		_show_step("準備完了!", "機体ごとの操作は、機体を選ぶ画面で\n[color=#ffd060]{ignite}[/color] を押すと、いつでも見られる\n健闘を祈る!")
		_ok()
		await _wait(2.6)
	_cleanup()

# ---------------------------------------------------------------- 手順

func _step_move() -> void:
	_show_numbered("操縦", "[color=#ffd060]{move}[/color] で自機を動かそう")
	var moved := 0.0
	var last := player.global_position
	while not _skipped and moved < move_goal:
		await get_tree().process_frame
		moved += player.global_position.distance_to(last)
		last = player.global_position
		_set_progress("%d%%" % mini(int(moved / move_goal * 100.0), 100))
	if _skipped:
		return
	_ok()
	_show_numbered("低速移動", "[color=#ffd060]{focus}[/color] を押しながら動こう\nゆっくり動けて、[color=#ff8080]当たり判定の点[/color]が見える\n当たるのは、この小さな点だけだ")
	var held := 0.0
	while not _skipped and held < focus_goal:
		await get_tree().process_frame
		var moving := player.global_position.distance_to(last) > 0.2
		last = player.global_position
		if moving and Input.is_action_pressed(&"UI_Focus"):
			held += get_process_delta_time()
		_set_progress("%d%%" % mini(int(held / focus_goal * 100.0), 100))
	await _done_step()

func _step_shoot() -> void:
	_show_numbered("ショット", "[color=#ffd060]{shoot}[/color] を押して撃つ\n的を %d つ壊そう" % target_count)
	_spawn_targets()
	while not _skipped:
		var left := _targets.filter(func(t) -> bool: return is_instance_valid(t)).size()
		_set_progress("のこり %d" % left)
		if left == 0:
			break
		await get_tree().process_frame
	await _done_step()

func _step_graze() -> void:
	_show_numbered("グレイズ", "弾をギリギリでかすめる([color=#7fe0ff]グレイズ[/color])と\n画面の{corner}の[color=#ffc04d]炎[/color]がたまる\n炎は[color=#ff8080]体力[/color]。当たると1つ減り、0で当たると撃墜\n炎が多いほど、[color=#ffd060]ショットも強くなる[/color]\n(練習では、当たってもやられない)")
	_grazes = 0
	await _practice(func() -> bool: return _grazes >= graze_goal, graze_timeout, 0.9, 5, 46.0, 120.0,
		func() -> String: return "%d / %d" % [mini(_grazes, graze_goal), graze_goal])
	await _done_step()

func _step_burn() -> void:
	_show_numbered("イグナイト: 焼く", "炎を使うのが[color=#ffc04d]イグナイト[/color]\n[color=#ffd060]止まったまま {ignite}[/color] を押そう\nまわりの弾が燃えて、[color=#ffd060]スコアアイテム[/color]になる")
	_burned = 0
	await _practice(func() -> bool: return _burned >= burn_goal, ignite_timeout, 1.3, 15, 120.0, 90.0,
		func() -> String: return "焼いた弾 %d / %d" % [mini(_burned, burn_goal), burn_goal], _ensure_ignite_level)
	await _done_step()

func _step_mirror() -> void:
	_show_numbered("イグナイト: 跡は鏡", "イグナイトして、[color=#ffd060]そのまま左右に動こう[/color]\n通った跡の炎は[color=#ffc04d]鏡[/color]。当たった弾が跳ね返る\n跡の向きで、返る向きが決まる\n跡を通したショットは、敵を貫通する")
	_reflected = 0
	_spawn_targets()
	await _practice(func() -> bool: return _reflected >= reflect_goal, ignite_timeout, 0.9, 11, 80.0, 100.0,
		func() -> String: return "返した弾 %d / %d" % [mini(_reflected, reflect_goal), reflect_goal], _ensure_ignite_level)
	await _done_step()
	for target in _targets:
		if is_instance_valid(target):
			target.queue_free() # 残った的は、次の手順に持ち越さない

## COMPASS はイグナイトのかわりにソナー
func _step_sonar() -> void:
	_show_numbered("ソナー", "この機体は、イグナイトのかわりに[color=#7fe0ff]ソナー[/color]\n[color=#ffd060]{ignite}[/color] を押すと、敵弾が隠れて当たらなくなる\n隠れた弾に触れて集めると、\nソナーが切れたとき、全部はね返る")
	_ignited = false
	await _practice(func() -> bool: return _ignited, ignite_timeout, 1.2, 9, 90.0, 90.0,
		func() -> String: return "", _ensure_ignite_level)
	if not _skipped:
		await _wait(3.5) # はね返すところを見せる
	await _done_step()

func _step_max_ignite() -> void:
	var name := "MAXイグナイト"
	var result := "長いあいだ、イグナイトが続く"
	if player is CompassPlayer:
		name = "MAXソナー"
		result = "無敵のまま弾を集めて、被弾を防ぐバリアにする"
	elif player is VespaPlayer:
		result = "発動中は、ショットを長押しして離すと大きな弾"
	elif player is BastionPlayer:
		result = "自機の前に、弾をはね返すバリアを張る"
	elif player.max_ignite_laser:
		result = "まっすぐ伸びるレーザーが撃てる"
	_show_numbered(name, "[color=#ffd060]{ignite} を長押し[/color]すると、持っている%sを全部使う\n%s\n輪が一周するまで押し続けよう" % ["ゲージ" if player is CompassPlayer else "炎", result])
	_max_ignited = false
	await _practice(func() -> bool: return _max_ignited, ignite_timeout, 1.4, 15, 120.0, 90.0,
		func() -> String: return "", _fill_ignite_gauge)
	if not _skipped:
		await _wait(2.0) # MAXイグナイトを見せる
	await _done_step()

## 受付が一瞬なので、練習はさせず、読んでもらうだけ
func _step_pinch() -> void:
	if player is VespaPlayer:
		await _read("ピンチ: カウンター", "弾が当たる瞬間に [color=#ffd060]{ignite}[/color] を押すと\n[color=#ffc04d]カウンター[/color]で被弾を防げる\n炎は減らない")
	else:
		await _read("ピンチ: 喰らいイグナイト", "弾に当たった[color=#ffd060]その瞬間[/color]に [color=#ffd060]{ignite}[/color] を押すと\n被弾せずに切り返せる\n炎を1つ使う。受付は一瞬だけ")

## 読むだけ: 稼ぎ方と、炎の取り戻し方
func _step_reward() -> void:
	await _read("稼ぎ方", "[color=#ffc04d]イグナイト中[/color]にザコを倒すと\nその敵が撃った弾が、全部[color=#ffd060]スコアアイテム[/color]に\n返した弾やイグナイトで倒すと、\n[color=#ff8080]炎を取り戻すアイテム[/color]も落ちる")

## 説明を読んでもらう。ショットを押すか、read_time 秒で次へ
func _read(title : String, body : String) -> void:
	_show_numbered(title, body + "\n[color=#9aa8c0]{shoot}: 次へ[/color]")
	var elapsed := 0.0
	while not _skipped and elapsed < read_time:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if elapsed > 1.2 and Input.is_action_just_pressed(&"UI_Shoot"):
			break

## 練習の弾を撃ちながら、done が true になるか limit 秒たつまで待つ。keep は毎フレーム呼ぶ(ゲージの補充)
func _practice(done : Callable, limit : float, interval : float, count : int, spread : float, speed : float,
		progress : Callable, keep : Callable = Callable()) -> void:
	var elapsed := 0.0
	var next_volley := 0.4
	while not _skipped and not done.call() and elapsed < limit:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		elapsed += delta
		next_volley -= delta
		if next_volley <= 0.0:
			next_volley = interval
			_fire_practice(count, spread, speed)
		if keep.is_valid() and not player.is_igniting:
			keep.call()
		_set_progress(progress.call())

func _show_numbered(title : String, body : String) -> void:
	_show_step("%d/%d  %s" % [_step_number, _step_total, title], body)

## 1つの手順ができた: 合図を出して、少し待つ
func _done_step() -> void:
	if _skipped:
		return
	_set_progress("OK!")
	_ok()
	await _wait(0.7)

# ---------------------------------------------------------------- 練習の的と弾

func _spawn_targets() -> void:
	var view := CameraView.visible_rect(player)
	for i in target_count:
		var target := Node2D.new()
		target.z_as_relative = false
		target.z_index = 30 # 母艦の絵より手前に出す
		var sprite := TargetMark.new() # 赤白の輪の的(一目で「的」と分かるように)
		target.add_child(sprite)
		var hurtbox := (load("res://Component/Hurtbox/hurtbox.tscn") as PackedScene).instantiate() as Hurtbox
		hurtbox.collision_layer = 64 # 敵の当たり(自機の弾が当たる)
		hurtbox.collision_mask = 8
		var shape := CircleShape2D.new()
		shape.radius = 16.0
		hurtbox.get_node("CollisionShape2D").shape = shape
		target.add_child(hurtbox)
		target.set_meta("hp", target_hp)
		hurtbox.recieved_damage.connect(func(damage) -> void: _hit_target(target, sprite, int(damage)))
		get_tree().current_scene.add_child(target)
		target.global_position = Vector2(view.position.x + view.size.x * (0.25 + 0.25 * i), view.position.y + view.size.y * 0.32)
		# ふわふわ浮かぶ
		var bob := target.create_tween().set_loops()
		bob.tween_property(sprite, "position:y", -6.0, 0.6 + 0.1 * i).set_trans(Tween.TRANS_SINE)
		bob.tween_property(sprite, "position:y", 6.0, 0.6 + 0.1 * i).set_trans(Tween.TRANS_SINE)
		_targets.append(target)

func _hit_target(target : Node2D, sprite : Node2D, damage : int) -> void:
	if not is_instance_valid(target):
		return
	var hp : int = target.get_meta("hp", 0) - damage
	target.set_meta("hp", hp)
	if hp > 0:
		sprite.modulate = Color(2.0, 2.0, 2.0)
		sprite.create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.08)
		return
	Explosion.spawn(get_tree(), Explosion.ZAKO, target.global_position, 1.2)
	target.queue_free()

## 母艦から、ゆっくりの弾を自機へ撃つ(count 発を spread 度に広げて)
func _fire_practice(count : int, spread : float, speed : float) -> void:
	if not is_instance_valid(player):
		return
	var from := mothership.global_position + Vector2(0.0, 40.0) if is_instance_valid(mothership) \
		else CameraView.visible_rect(player).position + Vector2(CameraView.visible_rect(player).size.x * 0.5, 60.0)
	var pattern := ShotPattern.new()
	pattern.bullet_scene = PRACTICE_BULLET
	pattern.bullet_count = count
	pattern.spread_angle = spread
	pattern.aim_at_player = true
	pattern.bullet_speed = speed
	var aim := (player.global_position - from).angle()
	EnemyShooter.spawn_bullets(pattern, 0, aim, from, get_tree().current_scene, PRACTICE_BULLET)

func _on_graze(_at : Vector2, _density : int) -> void:
	_grazes += 1

func _on_ignite_toggled(on : bool) -> void:
	if on:
		_ignited = true
		if player.ignite_shot_level > 0: # 長押し(全レベル)で出したときだけ入る
			_max_ignited = true

func _on_burned(_at : Vector2) -> void:
	_burned += 1

func _on_reflected(_at : Vector2) -> void:
	_reflected += 1

## イグナイトの練習: ゲージのレベルを1以上にしておく
func _ensure_ignite_level() -> void:
	var manager := _manager()
	if manager and manager.ignite.level < 1:
		manager.ignite.add_value(manager.ignite.threshold(1) - manager.ignite.value + 0.1)

## 長押しの練習: ゲージを最大にしておく
func _fill_ignite_gauge() -> void:
	var manager := _manager()
	if manager and manager.ignite.level < IgniteGauge.MAX_LEVEL:
		manager.ignite.add_value(manager.ignite.max_value() - manager.ignite.value)

## 練習のイグナイトは、回数(リザルト・裏ボスの条件・ショットだけのクリア)に数えない
func _save_state() -> void:
	_saved = {
		"stage_used": RunConfig.stage_ignite_used,
		"loop_full": RunConfig.loop_full_uses,
		"shot_stage": player.shot_stage if player else 0,
	}
	var manager := _manager()
	if manager:
		_saved["activations"] = manager.ignite_activation_count
		_saved["full"] = manager.full_use_count
		_saved["consumed"] = manager.ignite.levels_consumed_total
		_saved["gauge"] = manager.ignite.value

func _restore_state() -> void:
	if _saved.is_empty():
		return
	if is_instance_valid(player):
		player.set_igniting(false) # MAXイグナイトの途中で飛ばしても、持ち越さない
		if player.shot_stage != _saved["shot_stage"]:
			player.shot_stage = _saved["shot_stage"]
			player.shot_stage_changed.emit(player.shot_stage)
	RunConfig.stage_ignite_used = _saved["stage_used"]
	RunConfig.loop_full_uses = _saved["loop_full"]
	var manager := _manager()
	if manager and _saved.has("activations"):
		manager.ignite_activation_count = _saved["activations"]
		manager.full_use_count = _saved["full"]
		manager.ignite.levels_consumed_total = _saved["consumed"]
		# イグナイトレベルも、始める前に戻す(イグナイトを止めたあとで戻すので、焼いた弾の分は残らない)
		manager.ignite.value = _saved["gauge"]
		manager.ignite._update(true)

func _manager() -> GameManager:
	var scene := get_tree().current_scene
	if scene is GameManager:
		return scene # 1面は、ステージのルートが GameManager(find_children は自分自身を探さない)
	for node in scene.find_children("*", "", true, false):
		if node is GameManager:
			return node
	return null

# ---------------------------------------------------------------- 終わり・スキップ

func _process(_delta : float) -> void:
	if active and not _skipped and InputMap.has_action(SKIP_ACTION) and Input.is_action_just_pressed(SKIP_ACTION):
		_skipped = true

## 最後に触ったのがキーボードかコントローラーかで、説明の文を切り替える
func _input(event : InputEvent) -> void:
	var pad := _pad
	if event is InputEventKey or event is InputEventMouseButton:
		pad = false
	elif event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5:
		pad = true
	if pad != _pad:
		_pad = pad
		_refresh()

func _cleanup() -> void:
	active = false
	if _skipped:
		for tip in TUTORED_TIPS:
			EasyGuide._shown.erase(tip)
	DebugTools.invincible = _was_invincible
	for target in _targets:
		if is_instance_valid(target):
			target.queue_free()
	if is_instance_valid(player):
		EnemyBullet.vanish_all(get_tree(), player.global_position)
		if player.graze_hit.is_connected(_on_graze):
			player.graze_hit.disconnect(_on_graze)
		if player.ignite_toggled.is_connected(_on_ignite_toggled):
			player.ignite_toggled.disconnect(_on_ignite_toggled)
		if player.ignite_aura and player.ignite_aura.burned.is_connected(_on_burned):
			player.ignite_aura.burned.disconnect(_on_burned)
			player.ignite_aura.reflected.disconnect(_on_reflected)
	# 練習で増えたゲージとスコアは、元に戻す
	_restore_state()
	var score := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score:
		score.score = 0
		score.graze_multiplier = 1.0
		score.score_changed.emit(0)
		score.multiplier_changed.emit(1.0, 1.0)
	TutorialProgress.mark_intro_done()
	var fade := create_tween()
	fade.tween_property(_panel, "modulate:a", 0.0, 0.25)
	fade.parallel().tween_property(_skip_label, "modulate:a", 0.0, 0.25)
	await fade.finished
	finished.emit()
	queue_free()

# ---------------------------------------------------------------- 表示

func _show_step(title : String, body : String) -> void:
	_step_title = title
	_body.set_meta("template", body)
	_progress = ""
	_refresh()
	_skip_label.reset_size()
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.2)

func _set_progress(text : String) -> void:
	if text == _progress:
		return
	_progress = text
	_status.text = text

func _refresh() -> void:
	var words := {
		"move": "左スティック / 十字キー" if _pad else " ".join([_key("UI_Forward"), _key("UI_Left"), _key("UI_Back"), _key("UI_Right")]),
		"focus": _key("UI_Focus"), "shoot": _key("UI_Shoot"), "ignite": _key("UI_Ignite"), "skip": _key("UI_Pause"),
		"corner": "左上" if GameSettings.ui_style == GameSettings.UiStyle.OLD else "左下", # 炎のゲージがある場所
	}
	_title.text = _step_title
	_body.text = String(_body.get_meta("template", "")).format(words)
	_status.text = _progress
	_skip_label.text = "スキップ: %s" % words["skip"]

## ボタンの呼び方(キーボードは、キーコンフィグの今の割り当て)
func _key(action : String) -> String:
	if _pad:
		return String(PAD.get(action, ""))
	return GameSettings.key_name(action)

func _ok() -> void:
	if _ok_player:
		_ok_player.play()

func _wait(seconds : float) -> void:
	await get_tree().create_timer(seconds, false).timeout

func _build() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Yu Gothic UI", "Meiryo", "Hiragino Sans", "Noto Sans CJK JP", "MS Gothic"])
	font.font_weight = 700
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var view := get_viewport().get_visible_rect().size

	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.1, 0.85)
	style.border_color = Color(0.45, 0.85, 1.0, 0.9)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(3)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", style)
	_panel.position = Vector2(16.0, view.y * 0.5)
	_panel.custom_minimum_size = Vector2(view.x - 32.0, 0.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_panel.add_child(box)

	_title = Label.new()
	var title_settings := LabelSettings.new()
	title_settings.font = font
	title_settings.font_size = 14
	title_settings.font_color = Color(0.5, 0.9, 1.0)
	title_settings.outline_size = 3
	title_settings.outline_color = Color.BLACK
	_title.label_settings = title_settings
	box.add_child(_title)

	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.add_theme_font_override("normal_font", font)
	_body.add_theme_font_size_override("normal_font_size", 12)
	_body.add_theme_color_override("default_color", Color.WHITE)
	_body.add_theme_constant_override("outline_size", 3)
	_body.add_theme_color_override("font_outline_color", Color.BLACK)
	box.add_child(_body)

	_status = Label.new()
	var status_settings := LabelSettings.new()
	status_settings.font = font
	status_settings.font_size = 13
	status_settings.font_color = Color(0.6, 1.0, 0.6)
	status_settings.outline_size = 3
	status_settings.outline_color = Color.BLACK
	_status.label_settings = status_settings
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_status)
	add_child(_panel)

	_skip_label = Label.new()
	var skip_settings := LabelSettings.new()
	skip_settings.font = font
	skip_settings.font_size = 11
	skip_settings.font_color = Color(1.0, 1.0, 1.0, 0.75)
	skip_settings.outline_size = 3
	skip_settings.outline_color = Color.BLACK
	_skip_label.label_settings = skip_settings
	add_child(_skip_label)
	# 説明の枠のすぐ下、右寄せ(自機と重ならないように)
	_panel.resized.connect(func() -> void:
		_skip_label.position = Vector2(_panel.position.x + _panel.size.x - _skip_label.size.x, _panel.position.y + _panel.size.y + 4.0))

	_ok_player = AudioStreamPlayer.new()
	_ok_player.stream = OK_SOUND
	_ok_player.volume_db = -8.0
	add_child(_ok_player)

## 練習の的の見た目: 赤と白の輪
class TargetMark extends Node2D:
	const RADIUS : float = 17.0
	func _draw() -> void:
		draw_circle(Vector2.ZERO, RADIUS + 2.0, Color(0.0, 0.0, 0.0, 0.6))
		draw_circle(Vector2.ZERO, RADIUS, Color(0.95, 0.2, 0.2))
		draw_circle(Vector2.ZERO, RADIUS * 0.68, Color(1.0, 1.0, 1.0))
		draw_circle(Vector2.ZERO, RADIUS * 0.38, Color(0.95, 0.2, 0.2))
