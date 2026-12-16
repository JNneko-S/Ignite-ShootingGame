extends BossState
class_name CrossFireState
## 翼の両方の大砲から CrossFire を撃つステート。ほかの弾幕とは一緒に撃たない(入ったときに全ての砲口を止める)。
##
## CrossFire: 多方向への高速弾を、切れ目なく連射し続ける。弾はまっすぐ飛ぶので、画面に何本もの直線ができる。
## Shift Interval(2秒)ごとに、発射の角度が少しずつ変わり、直線の位置がずれる。
## 自機は、ずれるたびに、直線のすき間へ移り直すことになる(自機を揺らす)。
##
## ずらす向き:
##   決まった向き … 同じ向きへ少しずつずらし、端まで行ったら逆へ(第一形態の前半)
##   自機で決める … 自機が画面のどちら側にいるかで、ずらす向きとタイミングが変わる
##                  (1回の後半(Track After)と、Track From Phase 以降の段階はずっと):
##                  ・自機のいる側へずらす(直線が自機の方へ寄ってくる)
##                  ・自機が反対側へ移ると、次を待たずに少し早く(Track Reaction 秒後に)そちらへずらす
##
## 段階ごとの撃ち方:
##   第一形態           … CrossFire を1回
##   Aimed From Phase〜  … CrossFire → AimedCrossFire(自機狙い。両方の大砲の弾が自機で交わる)
##   Random From Phase〜 … Random Volleys 回続けて撃つ。1回ごとに CrossFire と AimedCrossFire をランダムに選ぶ
## 第一形態・第二形態は、撃つ前に画面の敵弾が消えるのを待つ(BossState の Wait Clear Before Phase)。
## 撃ち終わったら Next State へ移る。

## 撃つ砲口(翼の両方の大砲)
@export var shooters : Array[EnemyShooter] = []
@export var cross_fire : ShotPattern
@export var aimed_cross_fire : ShotPattern
## AimedCrossFire を使い始める段階(0 = 第一形態)
@export var aimed_from_phase : int = 1
## CrossFire と AimedCrossFire をランダムに切り替える段階
@export var random_from_phase : int = 2
## そのとき、続けて撃つ回数
@export var random_volleys : int = 4
## 1回撃ってから、次を撃つまでの間(秒)
@export var volley_gap : float = 0.8

@export_group("角度をずらす")
## 発射の角度を変える間隔(秒)
@export var shift_interval : float = 2.0
## 1回にずらす角度(度)。段階ごと(第一形態から)。足りなければ最後の値。
## 弾と弾の間の角度(CrossFire は 12°)の半分くらいだと、直線がちょうどすき間に来る
@export var shift_steps : Array[float] = [6.0, 10.0, 15.0]
## 正面から、これ以上はずらさない(度)。段階ごと
@export var shift_max : Array[float] = [30.0, 40.0, 50.0]
## ずらすのにかける時間(秒)。短いほど、直線がパッと切り替わる。
## 長めにして、直線がゆっくり動くのを見てから、すき間へ移れるようにする(いきなり変わると避けにくい)
@export var shift_time : float = 1.0

## 空でなければ、同じ名前のグループの仲間(ブラックスワンズなど)のうち、ワインダーを撃つのは1機ずつにする。
## ほかの機が撃っているあいだは、撃たずに次のステートへ移る
@export var exclusive_group : StringName = &""

## グループごとに、今ワインダーを撃っている機
static var _firing : Dictionary = {}

@export_group("フェイント")
## この段階(0 から)から、ずらす向きのフェイントを混ぜる(片側へずれ始めて、途中で逆へ一気にずれる)。-1 ならしない
@export var feint_from_phase : int = -1
## ずらすたびに、フェイントにする確率
@export_range(0.0, 1.0, 0.05) var feint_chance : float = 0.35
## フェイントで、見せかけの向きへずらす量(1回にずらす角度に対する割合)
@export var feint_ratio : float = 0.6
## 見せかけの向きで止まっている時間(秒)。このあと逆へずれる
@export var feint_hold : float = 0.3

@export_group("自機で決める")
## この段階から、1回の最初から自機でずらす向きを決める(それより前の段階は、後半だけ)
@export var track_from_phase : int = 1
## 1回の、この割合から先は自機で決める(後半)
@export_range(0.0, 1.0, 0.05) var track_after : float = 0.5
## 自機が反対側へ移ったとき、この時間(秒)のあとにずらす(次の間隔を待たない)。段階ごと
@export var track_reaction : Array[float] = [0.8, 0.6, 0.4]
## 画面の真ん中から、これだけ離れたら「その側にいる」とみなす(px)
@export var track_margin : float = 16.0

@export_group("EASY")
## オフなら、EASY では自機でずらす向きを決めない(直線が自機の方へ寄ってこない。決まった向きにだけずれる)
@export var easy_tracking : bool = true
## EASY では、ずらすのにかける時間をこの倍にする(直線がゆっくり動く)
@export var easy_shift_time_scale : float = 1.0
## 0 以上なら、EASY では1回撃ってから次を撃つまでの間(秒)をこれにする(青の直線が流れきってから、紫を撃つ)
@export var easy_volley_gap : float = -1.0


func _init() -> void:
	hold_position = true # ワインダーの間は、ボスは動かない

func _run(token : int) -> void:
	if not running(token):
		return
	if not _claim():
		finish(token) # 仲間が撃っている: 今回は撃たない
		return
	for volley in _plan():
		await wait_bullets_clear(token) # 第一・第二形態は、前の弾が消えてから撃つ
		if not running(token):
			_release()
			return
		await _volley(token, volley)
		if not running(token):
			_release()
			return
		stop_shooters(shooters)
		await wait(easy_volley_gap if easy_volley_gap >= 0.0 and DifficultyTuning.level == DifficultyTuning.EASY else volley_gap)
		if not running(token):
			_release()
			return
	_release()
	finish(token)

## ワインダーを撃ってよいか(同じグループの、ほかの機が撃っていなければ、自分の番にする)
func _claim() -> bool:
	if exclusive_group == &"":
		return true
	var holder = _firing.get(exclusive_group)
	if holder != null and is_instance_valid(holder) and holder != boss and holder.is_inside_tree() and holder.hp_component and holder.hp_component.hp > 0:
		return false
	_firing[exclusive_group] = boss
	return true

func _release() -> void:
	if exclusive_group != &"" and _firing.get(exclusive_group) == boss:
		_firing.erase(exclusive_group)

func _exit_tree() -> void:
	_release()

## 今の段階で撃つ順番(ShotPattern の並び)
func _plan() -> Array[ShotPattern]:
	var p := phase()
	var plan : Array[ShotPattern] = []
	if p >= random_from_phase:
		for i in maxi(random_volleys, 1):
			plan.append(aimed_cross_fire if aimed_cross_fire != null and randf() < 0.5 else cross_fire)
	elif p >= aimed_from_phase:
		plan.append(cross_fire)
		plan.append(aimed_cross_fire)
	else:
		plan.append(cross_fire)
	var result : Array[ShotPattern] = []
	for pattern in plan:
		if pattern != null:
			result.append(pattern)
	return result

## 予備の砲台(SwanSpareTurrets)用の、弱いワインダー: 本数が少なく、遅く、しならない
func _weaker(pattern : ShotPattern) -> ShotPattern:
	var copy := pattern.duplicate(false) as ShotPattern
	copy.bullet_count = 3
	copy.spread_angle = pattern.spread_angle * 0.55
	copy.bullet_speed = pattern.bullet_speed * 0.6
	copy.interval = pattern.interval * 1.4
	copy.shot_count = maxi(roundi(pattern.shot_count / 1.4), 1) # 撃っている時間は変えない
	copy.bullet_delay = 0.0
	copy.whip_speed_step = 0.0
	copy.another_version = null
	copy.black_version = null
	return copy

## 両方の大砲から pattern を1回撃つ。CrossFire なら、Shift Interval ごとに発射の角度を少しずつずらす
func _volley(token : int, pattern : ShotPattern) -> void:
	var length := _length(pattern)
	_set_turn(0.0)
	for shooter in shooters:
		if is_instance_valid(shooter) and shooter.enabled:
			shooter.set_patterns([_weaker(pattern) if shooter.has_meta(&"spare") else pattern])
	if pattern != cross_fire:
		await wait(length)
		return
	var p := phase()
	var step : float = _at(shift_steps, p)
	var limit : float = _at(shift_max, p)
	var reaction : float = _at(track_reaction, p)
	var easy := DifficultyTuning.level == DifficultyTuning.EASY
	var rate := step / maxf(shift_time * (easy_shift_time_scale if easy else 1.0), 0.01) # 度/秒
	var turn := 0.0
	var target := 0.0
	var direction := 1.0 if randf() < 0.5 else -1.0
	var seen_side := _player_side()
	var timer := 0.0
	var elapsed := 0.0
	var feint_left := -1.0 # フェイント中: 逆へずれるまでの残り時間(秒)。-1 ならフェイントしていない
	var feint_to := 0.0
	var feint := feint_from_phase >= 0 and p >= feint_from_phase
	while elapsed < length and running(token):
		# 1フレームずつ進める(ポーズ中は進めない)
		await get_tree().physics_frame
		if not is_inside_tree():
			return # ポーズからやり直したときなど、ステージごと消えた
		if get_tree().paused:
			continue
		var dt := get_physics_process_delta_time()
		elapsed += dt
		timer += dt
		var tracking := (p >= track_from_phase or elapsed >= length * track_after) and (easy_tracking or not easy)
		if tracking:
			var side := _player_side()
			if side != 0.0 and side != seen_side:
				# 自機が反対側へ移った: 次の間隔を待たず、少し早くずらす
				seen_side = side
				timer = maxf(timer, shift_interval - reaction)
		if feint_left >= 0.0:
			feint_left -= dt
			if feint_left < 0.0:
				target = feint_to # 見せかけの向きから、逆へ一気にずらす
				direction = -direction
		elif timer >= shift_interval:
			timer = 0.0
			if tracking and seen_side != 0.0:
				direction = seen_side # 自機のいる側へずらす
			if absf(target + direction * step) > limit + 0.01:
				direction = -direction # 端まで行ったら逆へ
			if feint and randf() < feint_chance and absf(target - direction * step) <= limit + 0.01:
				# フェイント: direction へ少しずれ始めて、Feint Hold 秒止まってから、逆へ1回分ずらす
				feint_to = clampf(target - direction * step, -limit, limit)
				target = clampf(target + direction * step * feint_ratio, -limit, limit)
				feint_left = feint_hold + step * feint_ratio / maxf(rate, 0.01)
			else:
				target = clampf(target + direction * step, -limit, limit)
		turn = move_toward(turn, target, rate * dt)
		_set_turn(turn)

## 自機が画面のどちら側にいるか。発射の向きの符号で返す(左 = +1、右 = -1、真ん中 = 0)
func _player_side() -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or boss == null:
		return 0.0
	var center := CameraView.visible_rect(boss).get_center().x
	var dx := player.global_position.x - center
	if absf(dx) < track_margin:
		return 0.0
	return 1.0 if dx < 0.0 else -1.0

func _set_turn(degrees : float) -> void:
	for shooter in shooters:
		if is_instance_valid(shooter):
			shooter.turn_degrees = degrees

func _at(values : Array[float], index : int) -> float:
	if values.is_empty():
		return 0.0
	return values[clampi(index, 0, values.size() - 1)]

## 1回撃ち終わるまでの時間(秒): 撃つ前の待ち(予告線があればその長さ)+ 連射の長さ
func _length(pattern : ShotPattern) -> float:
	var before := maxf(pattern.start_delay, pattern.warning_time)
	return before + pattern.interval * maxi(pattern.shot_count, 1)
