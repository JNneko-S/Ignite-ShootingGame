extends Node
class_name DeathExplosion
const _ImpactFrame := preload("res://Component/Effect/impact_frame.gd")
## 倒されたときの爆発の部品。持ち主(親の Node2D)の子に置いて、await play() する。終わったら持ち主を消してよい。
##
## big がオフ: その場で1回爆発して、すぐ終わる(雑魚)
## big がオン : 撃つのをやめ、全ての爆発エフェクトを順番に体中で起こしてから、大爆発する(中型・ボス)

@export_group("爆発")
## その場に出す爆発。空なら爆発しない
@export var explosion_scene : PackedScene = Explosion.ZAKO
@export var explosion_scale : float = 1.0
## 効果音(シーンに置いた AudioStreamPlayer。音量・高さはノードで決める)。空なら鳴らさない
@export var sound : AudioStreamPlayer
## その場の爆発に加えて、周りにばらまく小さな爆発の数(0 なら出さない)
@export var extra_count : int = 4
## ばらまく範囲の半径(px)と、小さな爆発の大きさ
@export var extra_radius : float = 26.0
@export var extra_scale : float = 0.65
## 小さな爆発を出していく間隔(秒)
@export var extra_interval : float = 0.03

@export_group("連鎖爆発 → 大爆発")
## オンなら、連鎖爆発 → 大爆発してから終わる。ボスは StageRunner が is_boss の敵をオンにする
@export var big : bool = false
## 大爆発のはじめに、一瞬だけ時間を止める長さ(秒)
@export var big_stop_time : float = 0.3
## 連鎖爆発を出す範囲(持ち主の位置からのずれ)。大きさが 0 なら、持ち主の Sprite2D の見た目の範囲を使う
@export var area : Rect2 = Rect2()
## 連鎖爆発の回数と、かける時間(秒)
@export var count : int = 15
@export var duration : float = 2.2
## オンなら、連鎖爆発の始めに画面の敵弾を燃やして消す(ボス用)。中型機はオフにして、弾は残す
@export var burn_bullets : bool = true
## 連鎖爆発のあいだに、この距離(px)だけ流されていく(力尽きて落ちていく感じ)。0 ならその場で爆発
@export var drift : Vector2 = Vector2.ZERO
## 揺れの強さの倍率(中型機は小さめにする)
@export var shake_scale : float = 1.0
## オンなら、大爆発のあとに持ち主を透明にして消えたように見せる。
## オフなら、光るだけで姿は残す(列車のボスが、壊れたまま走り去るとき。WreckExit がオフにする)
@export var fade_out_body : bool = true
## オンなら、ボスを倒してもスクロールを止めない(背景は流れたまま。列車のボスが、その場で止まるとき)
@export var keep_scroll : bool = false
## 0 より大きいと、連鎖爆発が終わったところで、この長さ(秒)だけ止めてから大爆発する
@export var finish_hold_stop : float = 0.0
## 大爆発の効果音(AudioStreamPlayer)
@export var big_sound : AudioStreamPlayer
## ボスの最期の締めくくり方(連鎖爆発のあと)
##   NORMAL        : そのまま大爆発
##   LIGHT_BEAMS   : 中心から光線が増えながら伸び、内部から光エネルギーが放たれてから大爆発(1面・Extra のボス)
##   WHITE_RECT_SINK : 中心から白い矩形が広がり、壊れて止まった体が画面の下へ沈んでいく(2面の列車)
##   RECOIL_FALL   : 部位が次々に爆発し、その爆風の反動で体が揺さぶられながら墜ちていく(3面のボス)
enum Finale { NORMAL, LIGHT_BEAMS, WHITE_RECT_SINK, RECOIL_FALL }
@export var finale : Finale = Finale.NORMAL
## LIGHT_BEAMS: 光線が増えていく秒数
@export var beam_time : float = 1.6
## RECOIL_FALL: 爆風1回の反動の強さ(px/秒)と、墜ちる重さ(px/秒²)
@export var recoil_strength : float = 70.0
@export var fall_gravity : float = 40.0

@export_group("イグナイト中の撃破(大きめの爆発)")
## 持ち主の ignite_kill がオンのとき(イグナイトの発動中に倒したとき)は、爆発が大きめになる:
##   ・真ん中の爆発が Ignite Scale Boost 倍になる
##   ・周りにばらまく爆発が増えて、広がる(Ignite Extra Count 個、半径 Ignite Extra Radius)
@export var ignite_scale_boost : float = 1.9
@export var ignite_extra_count : int = 10
@export var ignite_extra_radius : float = 58.0
@export var ignite_extra_scale : float = 1.0

@export_group("近距離撃破(並んだ爆発)")
## 持ち主の close_kill がオンのとき(近づいて撃って倒したとき)は、いつもの爆発に加えて、
## 曲線・円・渦巻きのどれかに並んだ爆発が起こる。イグナイトの発動中なら、大きめの爆発と両方起こる
## 形の大きさの倍率(1 で、半径・長さが約 50〜110px)
@export var close_chain_size : float = 1.0
## 爆発と爆発の間隔(秒)。小さいほど速く並ぶ
@export var close_chain_interval : float = 0.025
## 爆発1つの大きさ
@export var close_chain_scale : float = 1.1


## 爆発させる。big のときは、大爆発と持ち主のフェードが終わるまで待てる
func play() -> void:
	var body := get_parent() as Node2D
	if body == null:
		return
	var close : bool = body.get("close_kill") == true
	var ignite : bool = body.get("ignite_kill") == true
	if close:
		Explosion.random_chain(get_tree(), body.global_position, close_chain_size,
			close_chain_interval, close_chain_scale, sound, -6.0)
	if not big:
		if explosion_scene:
			var effect_scale := explosion_scale * (ignite_scale_boost if ignite else 1.0)
			Explosion.spawn(get_tree(), explosion_scene, body.global_position, effect_scale)
			if ignite:
				Explosion.burst(get_tree(), body.global_position, ignite_extra_count,
					ignite_extra_radius * explosion_scale, ignite_extra_scale * explosion_scale, extra_interval)
			else:
				Explosion.burst(get_tree(), body.global_position, extra_count,
					extra_radius * explosion_scale, extra_scale * explosion_scale, extra_interval)
		if sound:
			SoundManager.play(sound, SoundManager.vary()) # 雑魚が続けて倒れても、同じ音に聞こえないように
		return
	await _play_big(body)

## 大爆発の演出の途中か(StageRunner が、ステージクリアをこれが終わるまで待つ)
var playing : bool = false

func _play_big(body : Node2D) -> void:
	playing = true
	await _play_big_body(body)
	playing = false

func _play_big_body(body : Node2D) -> void:
	_disable(body)
	var is_boss : bool = body.get("boss_reach_time") != null and float(body.get("boss_reach_time")) >= 0.0
	var is_midboss : bool = body.get("is_midboss") == true
	if is_boss:
		_ImpactFrame.play(get_tree(), body.global_position, _ImpactFrame.Style.BOSS_KILL) # ボス撃破の白黒2コマ反転＋0.28xスロー＋色収差衝撃波
	elif is_midboss:
		HitStop.apply(get_tree(), HitStop.MIDBOSS_KILL)
	if is_boss or is_midboss:
		_shake_screen(body, SHAKE_SMALL) # 倒した瞬間(爆発し始め)に、画面が小さく揺れる
	if is_boss:
		# スクロールをゆっくり止める(止まってから大爆発する。連鎖爆発のあいだに止まりきる)
		var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
		if runner and not keep_scroll:
			runner.set_scroll_speed(0.0, clampf(duration * 0.7, 0.4, 1.5))
	if burn_bullets:
		if is_boss or is_midboss:
			EnemyBullet.vanish_all(get_tree(), body.global_position, 0.35, true) # ボスの弾幕は、スコアアイテムになる
		else:
			BulletServerHost.hatch_all_in(get_tree())
			get_tree().call_group("enemy_bullet", "burn") # 画面の敵弾は燃えて消える
	if drift != Vector2.ZERO:
		# 力尽きて、連鎖爆発のあいだ流されていく
		var move := body.create_tween()
		move.tween_property(body, "position", body.position + drift, duration)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	var tree := get_tree()
	var rect := _visible_area(body, _area_of(body)) # 画面に映っているところだけで爆発させる(長い列車など)
	var recoil_points : Array[Node2D] = []
	var crash : CrashFall = null
	if finale == Finale.RECOIL_FALL:
		recoil_points = _part_points(body)
		for child in body.get_children():
			if child is CrashFall:
				crash = child
		if crash == null:
			BossWreck._stop_everything(body, self) # 動き・ステート・アニメを止める(墜ちる動きは、こちらで付ける)
			_fall(body, duration + 1.2)
	# 大爆発の大きさは、見た目の大きさに合わせる(中ボスは小さめ、ボスは大きめ)
	var big_scale := clampf(rect.size.length() / 90.0, 2.0, 6.0)
	var interval := duration / maxi(count, 1)
	for i in count:
		var offset := rect.position + Vector2(randf() * rect.size.x, randf() * rect.size.y)
		if not recoil_points.is_empty():
			# 部位が順に爆発し、その爆風の反動で体が押される
			var part := recoil_points[i % recoil_points.size()]
			if is_instance_valid(part):
				offset = part.global_position - body.global_position
				var push := (body.global_position - part.global_position).normalized()
				if push == Vector2.ZERO:
					push = Vector2.from_angle(randf() * TAU)
				var spin := signf(push.x if absf(push.x) > 0.05 else randf() - 0.5) * randf_range(0.04, 0.09)
				if crash:
					crash.kick(push * recoil_strength * randf_range(0.8, 1.2), spin * 6.0) # 墜ちる部品(CrashFall)に反動を渡す
				else:
					_recoil += push * recoil_strength * randf_range(0.8, 1.2)
					_spin += spin
		var scene : PackedScene = Explosion.ALL[i % Explosion.ALL.size()]
		var effect_scale := randf_range(1.2, 2.0) * (0.6 if scene == Explosion.WAVE else 1.0) # 衝撃波は白く大きいので控えめ
		Explosion.spawn(tree, scene, body.global_position + offset, effect_scale)
		Explosion.burst(tree, body.global_position + offset, 3, 30.0, 0.8, 0.03) # 1回ごとに、周りにも小さな爆発
		if sound:
			SoundManager.play(sound, randf_range(0.9, 1.1), -4.0) # 連鎖の音は少し小さく、高さをばらす
		SpriteShake.shake(body, 4.0 * shake_scale)
		await tree.create_timer(interval, false).timeout

	var center := body.global_position + rect.get_center()
	# 締めくくりの前の演出
	match finale:
		Finale.LIGHT_BEAMS:
			await _light_beams(body, center, rect, big_scale)
		Finale.WHITE_RECT_SINK:
			# 画面の真ん中(体の左右の真ん中)から広がる。縦は画面のいちばん上から下まで。
			# 体には付けない(列車が動いても、四角は画面に対してずれない)。揺れても端が見えないよう、上下に少し余らせる
			var view := CameraView.visible_rect(body)
			var at := Vector2(center.x, view.get_center().y)
			BossFinaleFx.white_rect(tree, at, Vector2(maxf(rect.size.x * 2.0, view.size.x * 0.75), view.size.y + 40.0), 1.1)
			HitStop.apply(tree, 0.08)
			await tree.create_timer(0.3, false).timeout
	if finish_hold_stop > 0.0:
		# ぐっと止めてから、大爆発
		HitStop.apply(tree, finish_hold_stop)
		while HitStop.is_active():
			await tree.physics_frame
	# 大爆発: 中心に大きな爆発と衝撃波、周りに小さな爆発
	Explosion.spawn(tree, Explosion.EXPLOSIVE, center, big_scale)
	if big_sound:
		SoundManager.play_important(big_sound)
	if is_boss:
		SoundManager.duck_bgm(-10.0, 0.9, 1.2)
		HitStop.apply(tree, HitStop.BOSS_FINISH)
		HitStop.flash(tree) # 画面が白く光る(ボスだけ)
		_shake_screen(body, SHAKE_BIG) # 大爆発で、画面が大きく揺れる
	Explosion.spawn(tree, Explosion.WAVE, center, big_scale * 0.8)
	for i in 8:
		Explosion.spawn(tree, Explosion.ZAKO, center + Vector2.from_angle(TAU * i / 8.0) * rect.size.length() * 0.25, big_scale * 0.5)
	SpriteShake.shake(body, 12.0 * shake_scale)
	var fade := body.create_tween()
	var after := body.modulate
	fade.tween_property(body, "modulate", Color(3.0, 3.0, 3.0, 1.0), 0.08)
	if finale == Finale.WHITE_RECT_SINK:
		# 壊れて止まった体が、焼けた色になって、画面の下へ沈んでいく
		fade.tween_property(body, "modulate", Color(0.45, 0.4, 0.4, 1.0), 0.4)
		await fade.finished
		await _sink(body)
		return
	if fade_out_body:
		fade.tween_property(body, "modulate", Color(1.0, 1.0, 1.0, 0.0), 0.35)
	else:
		fade.tween_property(body, "modulate", after, 0.35) # 光って元に戻る(姿は残す)
	await fade.finished

# ---------------------------------------------------------------- 締めくくりの演出

var _recoil : Vector2 = Vector2.ZERO
var _spin : float = 0.0

## LIGHT_BEAMS: 体が白く明滅し、中心から光線が増えながら伸びる。最後に光が一気に放たれる
func _light_beams(body : Node2D, center : Vector2, rect : Rect2, big_scale : float) -> void:
	var tree := get_tree()
	var length := clampf(rect.size.length() * 0.9, 160.0, 420.0)
	BossFinaleFx.beams(tree, center, beam_time, length)
	var blink := body.create_tween().set_loops(maxi(int(beam_time / 0.14), 1))
	blink.tween_property(body, "modulate", Color(1.8, 1.7, 1.4, 1.0), 0.07)
	blink.tween_property(body, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.07)
	var left := beam_time
	while left > 0.0 and is_instance_valid(body):
		# 光が漏れ出しているあいだも、小さな爆発が続く
		var at := center + Vector2(randf_range(-0.4, 0.4) * rect.size.x, randf_range(-0.4, 0.4) * rect.size.y)
		Explosion.spawn(tree, Explosion.ZAKO, at, randf_range(0.6, 1.1))
		SpriteShake.shake(body, 2.0 * shake_scale)
		await tree.create_timer(0.12, false).timeout
		left -= 0.12
	blink.kill()
	if not is_instance_valid(body):
		return
	body.modulate = Color(1, 1, 1, 1)
	# 内部の光エネルギーが放たれる
	BossFinaleFx.release(tree, center, length * 1.3, 0.8)
	HitStop.apply(tree, 0.12)
	ScreenFlash.play(tree, 0.5)
	_shake_screen(body, SHAKE_SMALL)
	await tree.create_timer(0.18, false).timeout

## WHITE_RECT_SINK: 画面の下へ、ゆっくり加速しながら沈む(体の上の端が画面の下に出るまで)
func _sink(body : Node2D) -> void:
	var tree := get_tree()
	var view := CameraView.visible_rect(body)
	var top := body.global_position.y + _area_of(body).position.y
	var distance := maxf(view.end.y - top + 40.0, 120.0)
	var speed := 0.0
	var moved := 0.0
	var next_blast := 0.0
	while moved < distance and is_instance_valid(body):
		var delta := get_process_delta_time()
		speed = minf(speed + 260.0 * delta, 520.0)
		var step := speed * delta
		body.global_position.y += step
		moved += step
		next_blast -= delta
		if next_blast <= 0.0:
			next_blast = 0.16
			var rect := _visible_area(body, _area_of(body))
			if rect.has_area():
				Explosion.spawn(tree, Explosion.ZAKO, body.global_position + rect.position + Vector2(randf() * rect.size.x, randf() * rect.size.y), randf_range(0.6, 1.0))
		await tree.process_frame

## RECOIL_FALL: 反動で揺さぶられながら、だんだん速く下へ墜ち、少しずつ小さく(遠く)なる
func _fall(body : Node2D, time : float) -> void:
	var start_scale := body.scale
	var fall := 0.0
	var elapsed := 0.0
	while is_instance_valid(body) and elapsed < time + 2.0:
		var delta := get_process_delta_time()
		elapsed += delta
		fall += fall_gravity * delta
		_recoil = _recoil.lerp(Vector2.ZERO, clampf(delta * 3.0, 0.0, 1.0))
		_spin = lerpf(_spin, 0.0, clampf(delta * 2.0, 0.0, 1.0))
		body.global_position += (_recoil + Vector2(0.0, fall)) * delta
		body.rotation += _spin * delta * 6.0
		body.scale = start_scale * lerpf(1.0, 0.82, clampf(elapsed / (time + 2.0), 0.0, 1.0))
		await get_tree().process_frame

## 爆発させる部位の位置(部位・砲口・印)。なければ空
func _part_points(body : Node2D) -> Array[Node2D]:
	var points : Array[Node2D] = []
	for node in body.find_children("*", "", true, false):
		if node is EnemyPart or node is Marker2D or (node is EnemyShooter and node.get_parent() != body):
			points.append(node)
	points.shuffle()
	return points

## rect(持ち主から見た範囲)のうち、画面に映っているところ。映っていなければ rect のまま
func _visible_area(body : Node2D, rect : Rect2) -> Rect2:
	var view := CameraView.visible_rect(body)
	var world := Rect2(body.global_position + rect.position, rect.size)
	var both := world.intersection(view.grow(-8.0))
	if not both.has_area():
		return rect
	return Rect2(both.position - body.global_position, both.size)

## 画面の揺れ: [強さ(px), おさまるまでの秒数]
const SHAKE_SMALL : Array[float] = [3.0, 0.35]
const SHAKE_BIG : Array[float] = [10.0, 0.9]

func _shake_screen(body : Node, shake : Array[float]) -> void:
	var camera := StageCamera.of(body)
	if camera:
		camera.shake(shake[0], shake[1], true) # ヒットストップ中も、実際の時間で揺れる

## 撃つのをやめ、当たり判定(部位も含めて)・砲台の追尾を止める
func _disable(body : Node) -> void:
	for node in body.find_children("*", "", true, false):
		if node is EnemyShooter:
			node.enabled = false
			node.stop()
		elif node is Hurtbox:
			node.set_deferred("monitoring", false)
			node.set_deferred("monitorable", false)
		elif node is Turret or node is TurretAim:
			node.set_physics_process(false)
			node.set_process(false)

## 連鎖爆発の範囲。area が空なら、持ち主の子の Sprite2D の見た目を全部囲む範囲
func _area_of(body : Node2D) -> Rect2:
	if area.has_area():
		return area
	var rect := Rect2()
	var first := true
	for child in body.get_children():
		if child is Sprite2D:
			var r : Rect2 = child.get_rect()
			r = Rect2(child.position + r.position * child.scale, r.size * child.scale)
			rect = r if first else rect.merge(r)
			first = false
	return rect if not first else Rect2(-24, -24, 48, 48)

## node の子の DeathExplosion。なければ null
static func of(node : Node) -> DeathExplosion:
	for child in node.get_children():
		if child is DeathExplosion:
			return child
	return null
