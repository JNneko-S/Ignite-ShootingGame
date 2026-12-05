@tool
extends RefCounted
class_name ShotMath
## ShotPattern の弾の撃ち方と動きを計算する。
## ゲーム(EnemyShooter / EnemyBullet)とエディタのプレビュー(ShotPreview / StagePreview)が、
## 同じ関数を使うので、プレビューと実際の弾幕が一致する。

## 1パターンあたりの発射回数の上限(無限ループ防止)
const MAX_SHOTS : int = 5000

# ---------------------------------------------------------------- 撃ち方

## 撃ち始めてから until 秒までの発射を、{"time": 発射時刻, "index": 何発目か} の並びで返す。
## 時刻は、撃ち始め(敵の出現)からの秒数。
## seconds_per_beat は、Timing Unit が BEATS のパターンで、1拍を何秒にするか
static func shot_times(pattern : ShotPattern, until : float, seconds_per_beat : float = 0.5) -> Array[Dictionary]:
	var shots : Array[Dictionary] = []
	var unit := time_unit(pattern, seconds_per_beat)
	var interval := pattern.interval * unit
	# 予告線(Warning Time)より待ちが短いと、ゲームでは予告のぶん長く待つので、それに合わせる
	var t := maxf(pattern.start_delay * unit, pattern.warning_time)
	var index := 0
	while t <= until + 0.000001 and index < MAX_SHOTS:
		for i in maxi(pattern.shot_count, 1):
			var fire_time := t + interval * i
			if fire_time > until + 0.000001:
				return shots
			shots.append({"time": fire_time, "index": index})
			index += 1
		if not pattern.loop:
			return shots
		t += interval * maxi(pattern.shot_count, 1) + maxf(pattern.pause * unit, pattern.warning_time)
		if pattern.interval <= 0.0 and pattern.pause <= 0.0:
			return shots # 時間が進まない設定で、無限ループしないように
	return shots

## パターンのタイミングの1単位が何秒か(秒なら 1、拍なら seconds_per_beat)
static func time_unit(pattern : ShotPattern, seconds_per_beat : float) -> float:
	return seconds_per_beat if pattern.timing_unit == ShotPattern.TimingUnit.BEATS else 1.0

## 隙間(Gap Size)の真ん中が、何番目の弾の位置か(0 〜 count-1)。
## Gap Position(-1 = 左端 / 0 = 真ん中 / 1 = 右端)を、Gap Wave で左右に揺らすか、Gap Random でばらばらにする
static func gap_center(pattern : ShotPattern, shot_index : int, count : int) -> float:
	var pos := pattern.gap_position
	if pattern.gap_random:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([pattern.random_seed, shot_index, "gap"])
		pos = rng.randf_range(-1.0, 1.0)
	elif pattern.gap_wave_amplitude != 0.0:
		pos += pattern.gap_wave_amplitude * sin(TAU * shot_index / maxf(pattern.gap_wave_shots, 1.0))
	pos = clampf(pos, -1.0, 1.0)
	return (count - 1) * (pos + 1.0) * 0.5

## shot_index 回目の発射で出る、全ての弾。
## 1発ごとに {"angle": 向き(ラジアン), "speed_scale": 速さの倍率, "offset": 砲口からの出現位置} を返す。
## aim_angle は、砲口から自機への角度(aim_at_player のときだけ使う)。
## mirror なら左右反転する(左右反転して出た敵の弾幕。基準の向きからのずれを、全て逆回りにする)
static func bullets(pattern : ShotPattern, shot_index : int, aim_angle : float, mirror : bool = false) -> Array[Dictionary]:
	var sign := -1.0 if mirror else 1.0
	var base := aim_angle if pattern.aim_at_player else Vector2.DOWN.angle()
	base += deg_to_rad(pattern.base_angle + rotation_degrees(pattern, shot_index)) * sign
	if pattern.random_shot_angle > 0.0:
		# 発射ごとに、弾幕全体の向きをランダムにずらす(列や扇の形は崩さない。砲身が暴れる弾幕)
		var shot_rng := RandomNumberGenerator.new()
		shot_rng.seed = hash([pattern.random_seed, shot_index, "shot"])
		base += deg_to_rad(shot_rng.randf_range(-pattern.random_shot_angle, pattern.random_shot_angle)) * sign
	var count := maxi(pattern.bullet_count, 1)
	var lines := maxi(pattern.line_count, 1)
	var is_ring := pattern.spread_angle >= 360.0
	var has_random := pattern.random_angle > 0.0 or pattern.random_speed_ratio > 0.0
	var result : Array[Dictionary] = []
	var gap := gap_center(pattern, shot_index, count)
	for i in count:
		if pattern.gap_size > 0 and absf(i - gap) < pattern.gap_size * 0.5:
			continue # 隙間(Gap): ここには弾を出さない
		var spread := 0.0
		if count > 1:
			if is_ring:
				spread = 360.0 * i / count
			else:
				spread = -pattern.spread_angle / 2.0 + pattern.spread_angle * i / (count - 1)
		# 平行に並べる(Parallel Spacing): 撃つ向きに直角に、横へずらす
		var lateral := 0.0
		if pattern.parallel_spacing > 0.0 and count > 1:
			lateral = (i - (count - 1) / 2.0) * pattern.parallel_spacing
		# 片側だけ曲がりを反転する(Mirror Curve By Side): 広がり・横のずれがマイナスの側
		var flip := pattern.mirror_curve_by_side and (spread < 0.0 or lateral < 0.0)
		for line in lines:
			var angle := base + deg_to_rad(spread) * sign
			var speed_scale := 1.0 + pattern.line_speed_ratio * line
			if is_ring and count > 1:
				speed_scale *= shape_scale(pattern, deg_to_rad(spread))
			if pattern.spiral_speed_ratio != 0.0 and count > 1:
				# 渦巻き: 並びの順に少しずつ速くして、止まったときに、輪ではなく渦巻きの形になるようにする
				speed_scale *= 1.0 + pattern.spiral_speed_ratio * float(i) / (count - 1)
			if has_random:
				var rng := RandomNumberGenerator.new()
				rng.seed = hash([pattern.random_seed, shot_index, i, line])
				angle += deg_to_rad(rng.randf_range(-pattern.random_angle, pattern.random_angle)) * sign
				speed_scale *= 1.0 + rng.randf_range(-pattern.random_speed_ratio, pattern.random_speed_ratio)
			result.append({
				"angle": angle,
				"speed_scale": speed_scale,
				# 撃ち出すときだけの速さの倍率(発射ごとに Launch Speed Step ずつ増える。Motion の速度にはかからない)。
				# 1回の連射(Shot Count)ごとに数え直す(数え直さないと、繰り返すたびに速くなり続け、画面を一瞬で横切る弾になる)
				"launch_scale": 1.0 + pattern.launch_speed_step * (shot_index % maxi(pattern.shot_count, 1)),
				"flip": flip,
				# 並びの何番目か・何列目か(遅延発射の順番に使う)
				"index": i,
				"count": count,
				"line": line,
				"offset": Vector2.from_angle(angle) * pattern.spawn_radius + Vector2.from_angle(base + PI / 2.0) * lateral * sign})
	return result

## 輪の中の向き rel(ラジアン。撃つ向きからのずれ)の弾の、速さの倍率。多角形(Polygon Sides)・花(Petal Count)の形にする
static func shape_scale(pattern : ShotPattern, rel : float) -> float:
	var k := 1.0
	if pattern.polygon_sides >= 3:
		# 正多角形の外周までの距離(角が 1、辺の真ん中が cos(π/n))。b は角から測った向き
		var seg := TAU / float(pattern.polygon_sides)
		var b := fposmod(rel - deg_to_rad(pattern.polygon_phase), seg)
		k *= cos(seg * 0.5) / maxf(cos(b - seg * 0.5), 0.05)
	if pattern.petal_count >= 1:
		k *= 1.0 + pattern.petal_depth * cos(pattern.petal_count * rel)
	return k

## shot_index 回目の発射での、基準角度の回転量(度)。渦巻き・反転・回転の加速・揺れを合わせたもの
static func rotation_degrees(pattern : ShotPattern, shot_index : int) -> float:
	var k := float(rotation_steps(pattern, shot_index))
	var degrees := pattern.rotate_per_shot * k + 0.5 * pattern.rotate_accel * k * k
	if pattern.angle_wave_amplitude != 0.0 and pattern.angle_wave_shots > 0:
		degrees += angle_wave_degrees(pattern, shot_index)
	return degrees

## 揺れ(Angle Wave)の角度(度)。Angle Wave Step があれば、その刻みで段々に行って戻る(三角波)
static func angle_wave_degrees(pattern : ShotPattern, shot_index : int) -> float:
	var amp := pattern.angle_wave_amplitude
	if pattern.angle_wave_step <= 0.0:
		return amp * sin(TAU * shot_index / pattern.angle_wave_shots)
	var steps := maxi(roundi(absf(amp) * 2.0 / pattern.angle_wave_step), 1) # 端から端までの段の数
	var cycle := steps * 2
	var hold := maxi(roundi(float(pattern.angle_wave_shots) / cycle), 1)
	var k := floori(float(shot_index) / hold) % cycle
	var pos := k if k <= steps else cycle - k
	return signf(amp) * (-absf(amp) + pos * pattern.angle_wave_step)

static func rotation_steps(pattern : ShotPattern, shot_index : int) -> int:
	var n := pattern.reverse_every_shots
	if n <= 0:
		return shot_index
	var k := shot_index % (n * 2)
	return k if k < n else n * 2 - k

# ---------------------------------------------------------------- 弾の動き

## 区間の始めに、向きを変える。mirror なら回す向きを逆にする
static func turned_heading(step : BulletStep, heading : float, position : Vector2, player : Vector2, mirror : bool = false) -> float:
	var turn := deg_to_rad(step.turn_angle) * (-1.0 if mirror else 1.0)
	match step.turn_mode:
		BulletStep.TurnMode.ADD:
			return heading + turn
		BulletStep.TurnMode.AIM_PLAYER, BulletStep.TurnMode.AIM_GROUP:
			return (player - position).angle() + turn # AIM_GROUP では、position に群れの真ん中が来る
		BulletStep.TurnMode.ABSOLUTE:
			return Vector2.DOWN.angle() + turn
		BulletStep.TurnMode.RANDOM:
			if step.turn_angle == 0.0:
				return randf() * TAU
			return heading + randf_range(-absf(turn), absf(turn))
	return heading

## 区間の曲がる速さ(ラジアン/秒)。mirror なら逆回り
static func angular_velocity(step : BulletStep, mirror : bool = false) -> float:
	return deg_to_rad(step.angular_velocity) * (-1.0 if mirror else 1.0)

## 区間の始めから t 秒後の速さ(速さの倍率をかける前)
static func step_speed(step : BulletStep, from_speed : float, t : float) -> float:
	if not step.change_speed:
		return from_speed
	if step.duration <= 0.0 or t >= step.duration:
		return step.target_speed
	return Tween.interpolate_value(from_speed, step.target_speed - from_speed, t, step.duration, step.speed_trans, step.speed_ease)

## プレビュー用に、Motion の各区間の軌跡を前もって計算する(ゲームの物理フレームと同じ刻み)。
## 区間の始めの向きを 0、速さの倍率を 1 とした、区間内の移動量の表。Motion が空なら空
## mirror なら、曲がる向きを逆にした表になる
static func motion_table(pattern : ShotPattern, mirror : bool = false) -> Array[Dictionary]:
	var table : Array[Dictionary] = []
	var dt := 1.0 / Engine.physics_ticks_per_second
	var speed := pattern.bullet_speed
	for step in pattern.motion:
		if step == null:
			continue
		var points := PackedVector2Array([Vector2.ZERO])
		var position := Vector2.ZERO
		var heading := 0.0
		var ticks := ceili(maxf(step.duration, 0.0) / dt - 0.0001)
		for i in range(1, ticks + 1):
			var current := step_speed(step, speed, minf(i * dt, step.duration))
			heading += angular_velocity(step, mirror) * dt
			position += Vector2.from_angle(heading) * current * dt
			points.append(position)
		speed = step_speed(step, speed, step.duration)
		table.append({"step": step, "points": points, "duration": ticks * dt,
				"end_heading": heading, "end_speed": speed})
	return table

## 撃ってから age 秒後の弾の位置。origin は弾の出現位置(砲口 + offset)、table は motion_table の結果
static func bullet_position(pattern : ShotPattern, table : Array[Dictionary], angle : float, speed_scale : float,
		age : float, origin : Vector2, player : Vector2, mirror : bool = false) -> Vector2:
	if table.is_empty():
		return origin + Vector2.from_angle(angle) * distance(pattern, age) * speed_scale
	var dt := 1.0 / Engine.physics_ticks_per_second
	var position := origin
	var heading := angle
	var remaining := age
	var speed := pattern.bullet_speed
	for entry in table:
		heading = turned_heading(entry["step"], heading, position, player, mirror)
		var points : PackedVector2Array = entry["points"]
		var duration : float = entry["duration"]
		var f := clampf(minf(remaining, duration) / dt, 0.0, points.size() - 1.0)
		var i := mini(int(f), points.size() - 2)
		var local := points[0] if points.size() < 2 else points[i].lerp(points[i + 1], f - i)
		position += local.rotated(heading) * speed_scale
		if remaining <= duration:
			return position
		heading += entry["end_heading"]
		speed = entry["end_speed"]
		remaining -= duration
	# 最後の区間のあとは、まっすぐ飛ぶ
	return position + Vector2.from_angle(heading) * speed * speed_scale * remaining

## Motion がないときの、撃ってから age 秒後の砲口からの距離(加速度で止まったら、そこで止まる)
static func distance(pattern : ShotPattern, age : float) -> float:
	var v := pattern.bullet_speed
	var a := pattern.bullet_accel
	if a < 0.0:
		var stop := v / -a
		if age > stop:
			return v * stop + 0.5 * a * stop * stop
	return v * age + 0.5 * a * age * age

# ---------------------------------------------------------------- 分裂

## 分裂は何段階まで(割れた弾がまた割れる回数の上限。弾が増えすぎないように)
const MAX_SPLIT_DEPTH : int = 3

## pattern の弾が、この深さで割れるか
static func splits(pattern : ShotPattern, depth : int = 0) -> bool:
	return (pattern.split_pattern != null or pattern.split_vanish) and pattern.split_time > 0.0 and depth < MAX_SPLIT_DEPTH

## 割れた弾幕を、どれだけ回すか(ラジアン)。heading は割れる前の弾の進む向き
static func split_turn(pattern : ShotPattern, heading : float) -> float:
	if pattern.split_pattern and pattern.split_follow_direction and not pattern.split_pattern.aim_at_player:
		return heading - Vector2.DOWN.angle()
	return 0.0

## プレビュー用。撃ってから age 秒後の、弾(割れていれば、割れた弾の全部)の位置。
## 引数は bullet_position と同じ
static func split_positions(pattern : ShotPattern, table : Array[Dictionary], angle : float, speed_scale : float,
		age : float, origin : Vector2, player : Vector2, mirror : bool = false, depth : int = 0) -> PackedVector2Array:
	if pattern.split_vanish and splits(pattern, depth) and age >= pattern.split_time:
		return PackedVector2Array() # 光って消えた
	if not splits(pattern, depth) or age < pattern.split_time:
		return PackedVector2Array([bullet_position(pattern, table, angle, speed_scale, age, origin, player, mirror)])
	# 割れる瞬間の位置と、進む向き(少し前の位置との差)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var at := bullet_position(pattern, table, angle, speed_scale, pattern.split_time, origin, player, mirror)
	var before := bullet_position(pattern, table, angle, speed_scale, maxf(pattern.split_time - dt, 0.0), origin, player, mirror)
	var heading := (at - before).angle() if at != before else angle
	var child := pattern.split_pattern
	var turn := split_turn(pattern, heading)
	var child_table := motion_table(child, mirror)
	var result := PackedVector2Array()
	for bullet in bullets(child, 0, (player - at).angle(), mirror):
		var offset : Vector2 = bullet["offset"]
		result.append_array(split_positions(child, child_table, bullet["angle"] + turn, bullet["speed_scale"],
				age - pattern.split_time, at + offset.rotated(turn), player, mirror, depth + 1))
	return result
