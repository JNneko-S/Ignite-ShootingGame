extends Node
class_name AfterburnerDive
## 大型機のボスの技「アフターバーナー上昇」。ボス(Enemy)の子に置く。
##   1. 少し上へ身構えてから、画面の一番下まで、だんだん速く突っ込んでくる(体当たり。撃つのをやめる)
##   2. 一番下で、エンジンが点火する(炎がちらつき、画面が揺れる。ここではまだ炎は当たらない)
##   3. 炎を下へ噴き出しながら、元の位置へ、だんだん速く上がる。炎に触れるとやられる
##   4. 上がりきったら、少しして炎が消え、また撃ち始める
## ときどきフェイントを入れる(Feint Chance):
##   ・ためらい  … 途中で一度止まり、それから一番下まで突っ込む
##   ・空ぶかし  … 点火しかけて火が消え、少し遅れて本当に点火する
##   ・見せかけ  … 途中まで突っ込んで、そのまま戻る(攻撃しない)。少しあとで本当に突っ込む
##
## 炎は、Engines に入れた Marker2D(噴射口)の位置から出る。噴射口は絵(Sprite2D)の子に置くと、絵の大きさに合わせて動く。
## 体当たりの当たりは、Ram Hitbox(ContactHitbox)の形。突っ込んでいる間だけ当たる。
##
## ボスの移動パターンは、登場して止まったら、最後のステップの Wait After を長くして待たせておく
## (移動パターンが動いている間に、この技を始めない)。

enum Feint {
	HESITATE,      ## ためらい: 途中で止まってから突っ込む
	FAKE_IGNITION, ## 空ぶかし: 点火しかけて消え、遅れて本当に点火する
	BACK_OFF,      ## 見せかけ: 途中まで突っ込んで戻る
}

## 噴射口(Marker2D)。いくつでも
@export var engines : Array[Node2D] = []
## 体当たりの当たり(ContactHitbox)。突っ込んでいる間だけ当たる
@export var ram_hitbox : ContactHitbox
## 出現してから、最初にこの技を使うまでの時間(秒)
## false なら、自分では技を始めない(ボスのステート BossDiveState が perform() を呼ぶ)
@export var auto_run : bool = true
@export var start_delay : float = 8.0
## 次にこの技を使うまでの時間(秒、上がりきってから数える)。0 なら1回だけ
@export var repeat_interval : float = 18.0
## この段階(0 = 第一形態)から使う。BossPhaseController がなければ、いつでも使う
@export var from_phase : int = 0

@export_group("動き")
## 一番下まで下がったときの、ボスの位置(画面の下の端から、上へ何 px か)
@export var bottom_offset : float = 70.0
## 機体の下の端の目印(Marker2D)。設定すると Bottom Offset の代わりに、この目印が画面の下の端に来るところで止まる。
## 絵(Sprite2D)の子に置けば、絵の大きさを変えても止まる位置がずれない
@export var tail_marker : Node2D
## 目印を、画面の下の端からさらに下へ出す量(px)
@export var tail_overhang : float = 4.0
## 突っ込む前に、上へ身構える距離(px)と時間(秒)
@export var windup_distance : float = 16.0
@export var windup_time : float = 0.45
## 突っ込むのにかける時間(秒)と、そのイージング(Ease In なら、だんだん速くなる)
@export var descend_time : float = 1.6
@export var descend_trans : Tween.TransitionType = Tween.TRANS_CUBIC
@export var descend_ease : Tween.EaseType = Tween.EASE_IN
## 一番下で、点火してから上がり始めるまでの時間(秒)。炎がちらつく予告の時間
@export var ignite_time : float = 1.0
## 上がるのにかける時間(秒)と、そのイージング
@export var rise_time : float = 1.6
@export var rise_trans : Tween.TransitionType = Tween.TRANS_QUAD
@export var rise_ease : Tween.EaseType = Tween.EASE_IN
## true なら、上がっている間も体当たりが当たる
@export var ram_while_rising : bool = false
## 上がりきってから、炎が消え始めるまでの時間(秒)と、消えるのにかける時間(秒)
@export var flame_hold : float = 0.8
@export var flame_out_time : float = 0.5

@export_group("ANOTHER: 一番下での前方攻撃")
## 難易度 ANOTHER のとき、一番下まで突っ込んだところで止まり、この砲口から、段階ごとの弾幕(Bottom Patterns)を撃つ。
## 撃ち終わってから点火して上がる。空なら撃たない
@export var bottom_shooter : EnemyShooter
## 段階ごとの弾幕(第一形態から。足りなければ最後のもの)
@export var bottom_patterns : Array[ShotPattern] = []
## 一番下で撃っている時間(秒)
@export var bottom_fire_time : float = 2.6

@export_group("下から戻ってくる攻撃(炎の代わり)")
## 設定すると、体当たりはそのまま画面の下の外まで抜けて見えなくなる。外で画面の真ん中へ移り、このノードの
## run(この技, 高さ) の攻撃をしながら戻ってくる(前方攻撃と点火はしない)
@export var bottom_attack : Node

@export_group("フェイント")
## フェイントを入れる確率(0〜1)
@export var feint_chance : float = 0.5
## 使うフェイント(この中から選ぶ)
@export var feints : Array[Feint] = [Feint.HESITATE, Feint.FAKE_IGNITION, Feint.BACK_OFF]
## ためらい・見せかけで、どこまで突っ込んでから止まるか(一番下までの割合)と、止まっている時間(秒)
@export var feint_depth : float = 0.45
@export var feint_pause : float = 0.6
## 空ぶかしで、火が消えてから本当に点火するまでの時間(秒)
@export var fake_ignition_pause : float = 0.8
## 見せかけのあと、本当に突っ込むまでの時間(秒)
@export var back_off_retry : float = 1.5

@export_group("炎")
## 伸びきった炎の長さ(px)と太さ(px)
@export var flame_length : float = 460.0
@export var flame_width : float = 46.0
## 点火のときの画面の揺れ(px)
@export var shake_strength : float = 6.0
## 点火の効果音(シーンに置いた AudioStreamPlayer)
@export var sound : AudioStreamPlayer

var _enemy : Enemy
var _flames : Array[AfterburnerFlame] = []
var _warning : DiveWarning = null
## 移動の上の位置(横揺れのずれを除いた、ボスの位置)
var _pos : Vector2
## 技の最中か(FighterMover などの、ほかの動きを止めるのに使う)
var _diving : bool = false

func is_diving() -> bool:
	return _diving

## 技を取りやめて、元の位置へ戻る(カウンター大技が始まったとき)
var _cancelled : bool = false
var _home : Vector2

func cancel() -> void:
	if not _diving or _cancelled or not is_instance_valid(_enemy):
		return
	_cancelled = true # 動きかけの Tween は、_set_pos が無視する
	_shake_power = 0.0
	if is_instance_valid(_camera):
		_camera.offset = _camera_base
	_stop_attack()
	var back := _enemy.create_tween()
	back.tween_method(func(value : Vector2) -> void:
		_pos = value
		_enemy.global_position = value + _enemy._applied_sway, _pos, _home, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
var _shake_power : float = 0.0
var _camera_base : Vector2
var _camera : Camera2D

func _ready() -> void:
	_enemy = get_parent() as Enemy
	if _enemy == null:
		push_warning("AfterburnerDive: 親が Enemy ではありません")
		return
	for engine in engines:
		var flame := AfterburnerFlame.new()
		flame.length = flame_length
		flame.width = flame_width
		_enemy.add_child.call_deferred(flame)
		_enemy.move_child.call_deferred(flame, 0) # ボスの絵より先に並べて、絵の下に描く
		_flames.append(flame)
	if ram_hitbox:
		ram_hitbox.set_active.call_deferred(false)
	_enemy.died.connect(func(_e : Enemy) -> void: _stop_attack()) # 倒されたら、炎と体当たりはすぐ消す
	_run.call_deferred()

func _process(delta : float) -> void:
	# 炎を、噴射口の位置に合わせる
	for i in _flames.size():
		if is_instance_valid(_flames[i]) and is_instance_valid(engines[i]):
			_flames[i].global_position = engines[i].global_position
	if is_instance_valid(_warning) and is_instance_valid(_enemy):
		_warning.lane_x = _enemy.global_position.x
		_warning.start_y = _enemy.global_position.y + 12.0
	# 画面の揺れ
	if _shake_power > 0.0 and is_instance_valid(_camera):
		_shake_power = maxf(_shake_power - shake_strength * delta * 1.5, 0.0)
		_camera.offset = _camera_base + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_power * GameSettings.shake_scale()
		if _shake_power <= 0.0:
			_camera.offset = _camera_base

func _run() -> void:
	if not auto_run:
		return # ボスのステート(BossDiveState)が perform() を呼ぶ
	await _wait(start_delay)
	while _alive():
		if not _phase_ok():
			await _wait(1.0)
			continue
		await perform()
		if repeat_interval <= 0.0:
			return
		await _wait(repeat_interval)

## 技を1回する(フェイントの見せかけのときは、少しあとで本当に突っ込むまで)。終わるまで await できる
func perform() -> void:
	if not _alive():
		return
	_diving = true
	_cancelled = false
	var attacked := await _dive(_pick_feint())
	if not attacked:
		# 見せかけだった: 少しあとで、本当に突っ込む
		await _wait(back_off_retry)
		if _alive():
			await _dive(-1)
	_diving = false

## フェイントを選ぶ。入れないときは -1
func _pick_feint() -> int:
	if feints.is_empty() or randf() >= feint_chance:
		return -1
	return feints.pick_random()

## 突っ込んで、上がる。feint は Feint の値か -1。見せかけで戻ったときは false を返す
func _dive(feint : int) -> bool:
	var shooters := _stop_shooters()
	_pos = _enemy.global_position - _enemy._applied_sway
	var home := _pos
	_home = home
	var view := CameraView.visible_rect(_enemy)
	var bottom := Vector2(home.x, view.end.y - bottom_offset)
	if is_instance_valid(tail_marker):
		bottom.y = view.end.y + tail_overhang - (tail_marker.global_position.y - _enemy.global_position.y)
	if bottom_attack:
		bottom.y = view.end.y + _reach_above() + 8.0 # 見えなくなるところまで
	# 身構える(少し上へ) + 突進軌道の赤い警告帯を表示
	var lane_end_y := view.end.y if bottom_attack else minf(view.end.y, bottom.y + 42.0)
	_show_warning(home.x, _enemy.global_position.y, lane_end_y, false)
	await _move(home + Vector2(0.0, -windup_distance), windup_time, Tween.TRANS_SINE, Tween.EASE_OUT)
	if not _alive():
		return _abort()
	_set_ram(true)
	_show_warning(home.x, _enemy.global_position.y, lane_end_y, true)
	# 突っ込む(ためらい・見せかけは、途中で一度止まる)
	if feint == Feint.HESITATE or feint == Feint.BACK_OFF:
		var middle := _pos.lerp(bottom, feint_depth)
		await _move(middle, descend_time * feint_depth, descend_trans, descend_ease)
		if not _alive():
			return _abort()
		await _wait(feint_pause)
		if not _alive():
			return _abort()
		if feint == Feint.BACK_OFF:
			_set_ram(false)
			_hide_warning()
			await _move(home, descend_time, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			_resume_shooters(shooters)
			return false
		await _move(bottom, descend_time * (1.0 - feint_depth) + 0.2, descend_trans, descend_ease)
	else:
		await _move(bottom, descend_time, descend_trans, descend_ease)
	_hide_warning()
	if not _alive():
		return _abort()
	if bottom_attack:
		# 画面の外で、横の位置を真ん中へ移してから、攻撃しながら戻ってくる
		_set_ram(false)
		_set_pos(Vector2(view.get_center().x, _pos.y))
		await bottom_attack.run(self, _pos.y)
		if not _alive():
			return _abort()
		await _move(home, rise_time, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_resume_shooters(shooters)
		return true
	await _fire_at_bottom()
	if not _alive():
		return _abort()
	# 点火(ちらつく予告。まだ炎は当たらない)
	await _ignite()
	if not _alive():
		return _abort()
	if feint == Feint.FAKE_IGNITION:
		# 空ぶかし: 火が消えて、少し遅れて本当に点火する
		var cut := _enemy.create_tween()
		cut.tween_method(_set_power, 0.4, 0.0, 0.15)
		await cut.finished
		await _wait(fake_ignition_pause)
		if not _alive():
			return _abort()
		await _ignite()
		if not _alive():
			return _abort()
	# 炎を一気に伸ばして、元の位置へ上がる
	if not ram_while_rising:
		_set_ram(false)
	var grow := _enemy.create_tween()
	grow.tween_method(_set_power, 0.45, 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _move(home, rise_time, rise_trans, rise_ease)
	_set_ram(false)
	if not _alive():
		return _abort()
	# 少しして、炎が消える
	await _wait(flame_hold)
	if not _alive():
		return _abort()
	var fade := _enemy.create_tween()
	fade.tween_method(_set_power, 1.0, 0.0, flame_out_time)
	await fade.finished
	_resume_shooters(shooters)
	return true

## 本体の絵が、中心から上へどこまで伸びているか(px)。これだけ下げれば、画面の外に隠れる
func _reach_above() -> float:
	var reach := 0.0
	for node in _enemy.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if sprite.texture and sprite.is_visible_in_tree():
			var rect : Rect2 = sprite.get_global_transform() * sprite.get_rect()
			reach = maxf(reach, _enemy.global_position.y - rect.position.y)
	return reach

## ANOTHER: 一番下で止まって、前方攻撃(段階ごとの弾幕)を撃つ。体当たりの当たりは、止まっているあいだは消す
func _fire_at_bottom() -> void:
	if not HazardRank.active or bottom_patterns.is_empty() or not is_instance_valid(bottom_shooter):
		return
	_set_ram(false)
	var controller := _controller()
	var index := clampi(controller.current_phase() if controller else 0, 0, bottom_patterns.size() - 1)
	var pattern := bottom_patterns[index]
	if pattern:
		bottom_shooter.set_patterns([pattern])
	await _wait(bottom_fire_time)
	if is_instance_valid(bottom_shooter):
		bottom_shooter.stop()

## 点火: 音と揺れ、炎が小さくちらつく
func _ignite() -> void:
	if sound:
		SoundManager.play(sound)
	_start_shake()
	var tween := _enemy.create_tween()
	tween.tween_method(_set_power, 0.0, 0.3, ignite_time * 0.4)
	tween.tween_method(func(p : float) -> void: _set_power(p + randf_range(-0.08, 0.08)), 0.3, 0.45, ignite_time * 0.6)
	await tween.finished

func _abort() -> bool:
	_stop_attack()
	return true

func _stop_attack() -> void:
	_set_power(0.0)
	_set_ram(false)
	_hide_warning()

func _show_warning(lane_x : float, start_y : float, end_y : float, locked : bool) -> void:
	if _cancelled or not is_instance_valid(_enemy):
		return
	var scene := _enemy.get_tree().current_scene
	if scene == null:
		return
	if not is_instance_valid(_warning):
		_warning = DiveWarning.new()
		_warning.lane_width = _ram_width()
		scene.add_child(_warning)
	_warning.lane_x = lane_x
	_warning.start_y = start_y + 12.0
	_warning.end_y = end_y
	_warning.locked = locked

func _hide_warning() -> void:
	if is_instance_valid(_warning):
		_warning.queue_free()
	_warning = null

func _ram_width() -> float:
	if is_instance_valid(ram_hitbox):
		var col := ram_hitbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col and col.shape:
			var sx := absf(col.global_scale.x)
			if col.shape is RectangleShape2D:
				return clampf((col.shape as RectangleShape2D).size.x * sx, 48.0, 190.0)
			if col.shape is CircleShape2D:
				return clampf((col.shape as CircleShape2D).radius * 2.0 * sx, 48.0, 190.0)
			if col.shape is CapsuleShape2D:
				return clampf((col.shape as CapsuleShape2D).radius * 2.0 * sx, 48.0, 190.0)
	return 88.0

func _set_ram(on : bool) -> void:
	if is_instance_valid(ram_hitbox):
		ram_hitbox.set_active(on and not _cancelled)

func _move(target : Vector2, duration : float, trans : Tween.TransitionType, ease_type : Tween.EaseType) -> void:
	if not _alive():
		return
	var tween := _enemy.create_tween()
	tween.tween_method(_set_pos, _pos, target, maxf(duration, 0.01)).set_trans(trans).set_ease(ease_type)
	await tween.finished

func _set_pos(value : Vector2) -> void:
	if not _alive():
		return
	_pos = value
	_enemy.global_position = value + _enemy._applied_sway # 横揺れのずれは、そのまま保つ

## 当たり判定のない炎を、見た目だけ出す(登場・退場の演出用)。power は 0〜1。0 で消える
func show_flame(power : float) -> void:
	for flame in _flames:
		if is_instance_valid(flame):
			flame.hurt_power = 99.0 if power > 0.0 else 0.7 # 見た目だけのあいだは、どれだけ強くても当たらない
	_set_power(power)

func _set_power(value : float) -> void:
	for flame in _flames:
		if is_instance_valid(flame):
			flame.power = 0.0 if _cancelled and _diving else clampf(value, 0.0, 1.0)

## 撃つのをやめさせて、やめさせた砲口を返す
func _stop_shooters() -> Array[EnemyShooter]:
	var shooters : Array[EnemyShooter] = []
	for node in _enemy.find_children("*", "", true, false):
		if node is EnemyShooter:
			shooters.append(node)
			node.stop()
	return shooters

## 今の段階の弾幕で、また撃ち始める
func _resume_shooters(shooters : Array[EnemyShooter]) -> void:
	if not auto_run:
		return # 撃たせるのはボスのステートに任せる
	if not _alive():
		return
	var controller := _controller()
	for shooter in shooters:
		if not is_instance_valid(shooter) or not shooter.enabled:
			continue
		if shooter.has_phases():
			shooter.set_phase(controller.current_phase() if controller else 0)
		else:
			shooter.set_patterns(shooter.patterns, shooter.sequence)

func _controller() -> BossPhaseController:
	for child in _enemy.get_children():
		if child is BossPhaseController:
			return child
	return null

func _phase_ok() -> bool:
	var controller := _controller()
	return controller == null or controller.current_phase() >= from_phase

func _start_shake() -> void:
	if shake_strength <= 0.0:
		return
	if not is_instance_valid(_camera):
		_camera = _enemy.get_viewport().get_camera_2d()
		if _camera:
			_camera_base = _camera.offset
	_shake_power = shake_strength

func _wait(seconds : float) -> void:
	if seconds <= 0.0 or not _alive():
		return
	await _enemy.get_tree().create_timer(seconds, false).timeout

func _alive() -> bool:
	# 大技中(counter_spell)は突っ込まない: ステートを止めても、動きかけの順番は進むので、ここで断る
	# 帰るあいだ(retreating)は動かさない(帰る動きと取り合わない)
	return not _cancelled and is_instance_valid(_enemy) and _enemy.is_inside_tree() and not _enemy._is_dead \
		and not _enemy.has_meta(&"retreating") and not _enemy.has_meta(&"counter_spell")

## 突進(体当たり)の軌道を事前に示す赤い警告帯(ボスの下から画面下端まで下向きシェブロンが流れる)
class DiveWarning extends Node2D:
	var lane_x : float = 240.0
	var start_y : float = 120.0
	var end_y : float = 640.0
	var lane_width : float = 88.0
	var locked : bool = false
	var _t : float = 0.0

	func _ready() -> void:
		top_level = true
		z_as_relative = false
		z_index = 28

	func _process(delta : float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var h := end_y - start_y
		if h <= 8.0:
			return
		var half := lane_width * (0.48 if locked else 0.52)
		var blink := 0.5 + 0.5 * sin(_t * (26.0 if locked else 18.0))
		var fill_a := (0.20 + 0.12 * blink) if locked else (0.11 + 0.09 * blink)
		var rail_a := (0.78 + 0.22 * blink) if locked else (0.48 + 0.34 * blink)
		var rect := Rect2(lane_x - half, start_y, half * 2.0, h)
		draw_rect(rect, Color(1.0, 0.16, 0.12, fill_a))
		# 両端の警告レール
		var rail_col := Color(1.0, 0.85, 0.55, rail_a) if locked else Color(1.0, 0.32, 0.18, rail_a)
		draw_line(Vector2(lane_x - half, start_y), Vector2(lane_x - half, end_y), rail_col, 2.5 if locked else 2.0)
		draw_line(Vector2(lane_x + half, start_y), Vector2(lane_x + half, end_y), rail_col, 2.5 if locked else 2.0)
		# 下向きに流れるシェブロン(「ここに突っ込んでくる」を一目で伝える)
		var step := 50.0
		var scroll := fmod(_t * (240.0 if locked else 150.0), step)
		var chev_w := half * 0.62
		var chev_h := 13.0
		var chev_col := Color(1.0, 0.92, 0.65, 0.55 + 0.35 * blink) if locked else Color(1.0, 0.42, 0.22, 0.40 + 0.35 * blink)
		var y := start_y + scroll
		while y + chev_h < end_y:
			draw_line(Vector2(lane_x - chev_w, y), Vector2(lane_x, y + chev_h), chev_col, 2.2)
			draw_line(Vector2(lane_x, y + chev_h), Vector2(lane_x + chev_w, y), chev_col, 2.2)
			y += step
