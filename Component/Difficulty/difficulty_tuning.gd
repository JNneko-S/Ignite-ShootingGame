extends RefCounted
class_name DifficultyTuning
## 難易度で、弾幕を自動で調整する。作ってある弾幕(.tres)は HARD の弾幕として、そのまま使う。
## NORMAL と EASY では、撃つ直前に、弾幕の写しを作って、数や速さを変える(元の .tres は変えない)。
##   HARD   … そのまま
##   NORMAL … 弾の数を少しだけ減らす(多い扇・輪・列弾・連射だけ)。間を少しあける
##   EASY   … 弾の数を大きく減らし、遅くし、ばらつきを減らして、見て分かりやすくする。間を広くあける。
##            雑魚の弾は、ボス(中ボス・援護を含む)の弾より、さらに遅くする
## 弾幕ごとの例外:
##   ShotPattern の Min Difficulty … この難易度より下では撃たない(その弾幕を消す)
##   ShotPattern の Skip Auto Tuning … 自動の調整をしない(EASY 用に作った弾幕など)
##   ShotPattern の Normal Version / Easy Version … その難易度のときは、手で作った別の弾幕に差し替える
##   ShooterPhase / EnemyShooter の Easy Patterns … EASY のときだけ、別の弾幕に差し替える
## 1つの砲口が、いくつもの弾幕を同時に撃つ(Patterns に2つ以上ある)ときは、前から MAX_LAYERS 個までにする
## (HARD は全部、NORMAL は2つまで、EASY は1つまで。いちばん上の弾幕が、その砲口の主な弾幕)
## 難易度は GameManager が、ステージが始まるときに level へ入れる。GameManager がない場面(プレビューなど)は HARD。

enum { EASY, NORMAL, HARD }

static var level : int = HARD
## プレイヤーが選んだ難易度(EASY / NORMAL / HARD)。弾幕だけ一段上に扱うステージ(最終面)でも変わらない。
## 限定弾幕(ShotPattern の Max Difficulty が 3 より小さい弾幕)を撃つかどうかは、こちらで決める
static var chosen_level : int = HARD
## HARD を選んで、弾幕を一段上に扱うステージ(最終面)に来たときと、二周目で HARD の弾幕を撃つとき、true(GameManager が決める)。
## NORMAL も HARD の弾幕になるので、HARD はさらに撃つ間を詰めて速くし、NORMAL との差を残す
static var hard_plus : bool = false
const HARD_PLUS_RATE := 1.18
## 雑魚の撃つ間の倍率(ステージの Zako Fire Interval Scale。1 ならそのまま。GameManager が入れる)
static var zako_interval_scale : float = 1.0
const HARD_PLUS_SPEED := 1.06

## 同時に撃つ弾幕の数の上限(EASY, NORMAL, HARD の順。0 なら上限なし)
const MAX_LAYERS : Array[int] = [1, 2, 0]

## EASY・NORMAL の弾の速さの倍率(ボスと、雑魚)
const EASY_SPEED_BOSS := 0.8
const EASY_SPEED_ZAKO := 0.65
const NORMAL_SPEED_BOSS := 0.86
## 道中の雑魚の弾を、全体に少し緩める(EASY, NORMAL, HARD の順。ANOTHER は変えない)。
## 撃つ間をこの倍にのばし、弾をこの倍の速さにする
const ZAKO_RELAX_INTERVAL : Array[float] = [1.15, 1.28, 1.15]
const ZAKO_RELAX_SPEED : Array[float] = [0.94, 0.88, 0.94]

## 二周目(全難易度)の雑魚の体力の倍率。体力が LOOP2_SUB_BOSS_HP_FROM 以上の敵は小ボスとして扱い、
## 4面では LOOP2_STAGE4_SUB_BOSS_HP を掛ける。LOOP2_HP_KEPT の敵(銀の戦車・ブラッドスワンの翼)は、変えない
const LOOP2_ZAKO_HP : float = 0.75
const LOOP2_SUB_BOSS_HP_FROM : int = 900
const LOOP2_STAGE4_SUB_BOSS_HP : float = 1.2
const LOOP2_HP_KEPT : Array[String] = ["tank_heavy_kai.tscn", "tank_parked_kai.tscn", "blood_swan_wing.tscn"]
## 二周目の中枢防衛艦(4面)の弾幕を間引く。弾の数・撃つ回数に掛ける倍率(EASY, NORMAL, HARD の順)
const LOOP2_GUARD_RATE : Array[float] = [0.6, 0.65, 0.75]
const LOOP2_GUARD_DIRS : Array[String] = ["res://Resources/ShotPatterns/Stage4/Guard/", "res://Resources/ShotPatterns/Loop2/g1_",
	"res://Resources/ShotPatterns/Loop2/g2_", "res://Resources/ShotPatterns/Loop2/g3_", "res://Resources/ShotPatterns/Stage4/s4_final_"]

## NORMAL の雑魚戦のコンセプト: 隙間を縫うのではなく、弾幕の外を大きく回って、グレイズで稼ぎながら倒す。
## そのために、NORMAL を選んだときの雑魚の弾は(_graze_shape):
##   ・さらに遅くする(回り込みながら、弾のそばをかすめられる)
##   ・広い扇・輪の、弾と弾の間を広げる(細かい隙間をくぐらせない。数を減らす)
##   ・ばらつきをなくす(弾の流れが読めて、沿って動ける)
##   ・列弾の重ねを2列までにする(厚い壁にしない)
##   ・壁の隙間(Gap Size)を広げる
const NORMAL_ZAKO_SPEED := 0.82
## 広い扇(広がりがこれ以上)は、弾と弾の間がこの角度より狭ければ、数を減らす(度)
const NORMAL_WIDE_FAN := 45.0
const NORMAL_FAN_STEP := 18.0
## 輪(全方位)の、弾と弾の間の最小(度)
const NORMAL_RING_STEP := 24.0
## EASY・NORMAL では、ウィップ弾(しなり: Whip Speed Step / Whip Turn Deg)を使わない。ラスボスの弾幕だけは例外
const FINAL_BOSS_DIRS : Array[String] = [
	"res://Resources/ShotPatterns/Stage4/Nucleo/",
	"res://Resources/ShotPatterns/Stage4/Final/",
]

## ---- 作り直した EASY / NORMAL / HARD(2026-12。旧難易度は RunConfig.legacy_difficulty) ----
## 作り直した難易度で遊んでいるか(機体選択から出撃した一周目で、旧難易度でないとき。GameManager が決める)。
##   EASY / NORMAL … 自機が撃つ気持ちよさが主役。雑魚は多くて柔らかく、撃ち始めは HARD より遅い。
##                   ただし放っておくと「怒って」撃つ間が詰まり、弾幕の嵐になる(倒す順番が大事)。下の RAGE_*
##   HARD          … イグナイトが主役。グレイズでゲージが溜まりやすく(REVISED_HARD_GRAZE)、焼くと点が多い。
##                   ステージの Hard Events(焼くための弾の厚い雑魚の波)が足される
static var revised : bool = false
## 作り直した難易度(ANOTHER 以外)の、最後のステージ(4面)と隠しステージ(Sea Ice)か(GameManager が決める)。
## ここでは、雑魚・小ボス・中ボスの体力を前の難易度と同じにして(StageRunner)、弾幕を少し強くする(下の FINALE_*)
static var finale : bool = false
## 作り直した HARD の、グレイズで溜まるゲージの倍率と、イグナイトで焼いた弾の点の倍率
const REVISED_HARD_GRAZE := 1.2
## 作り直した HARD: ボス・中ボスの弾幕を少し強く(撃つ頻度と弾の速さの倍率。雑魚の弾は変えない)
const REVISED_HARD_BOSS_RATE := 1.1
const REVISED_HARD_BOSS_SPEED := 1.05
const REVISED_HARD_BURN_POINTS := 2.0
## 作り直した EASY / NORMAL: 小ボス(SpawnEvent の Mini Boss)と中ボスの体力の倍率(長く撃ち合い、その弾をグレイズしてゲージを稼ぐ)
const REVISED_MINIBOSS_HP := 1.6
const REVISED_MIDBOSS_HP := 1.4
## 雑魚の「怒り」(EASY, NORMAL の順)。出てから RAGE_AT 秒までは落ち着いていて、撃つ間が RAGE_CALM 倍(のんびり)。
## そこから RAGE_RAMP 秒かけて、撃つ間が RAGE_STORM 倍まで詰まる(嵐)。撃ち始めの待ちは RAGE_FIRST 倍 + RAGE_FIRST_ADD 秒
const RAGE_AT : Array[float] = [4.5, 4.2]
const RAGE_RAMP : Array[float] = [3.0, 3.0]
const RAGE_CALM : Array[float] = [1.45, 1.35]
const RAGE_STORM : Array[float] = [0.45, 0.5]
const RAGE_FIRST : Array[float] = [1.5, 1.4]
const RAGE_FIRST_ADD : Array[float] = [0.45, 0.4]

## 最後のステージと隠しステージ(finale)の、弾幕の強化。
##   雑魚の弾: 道中の「のんびり」の緩め(ZAKO_RELAX_*)をやめる。EASY / NORMAL の怒りは、早く・詰まりやすく(RAGE_* の FINALE 版)
##   ボスの弾: EASY / NORMAL は撃つ頻度・速さを少し上げる。作り直した HARD は、HARD のボス強化をさらに上げる
const FINALE_ZAKO_RELAX_INTERVAL := 1.0
const FINALE_ZAKO_RELAX_SPEED := 1.0
## 雑魚の体力(旧難易度に対する倍率): 地上・空中
const FINALE_ZAKO_HP_GROUND := 0.5
const FINALE_ZAKO_HP_AIR := 0.7
const FINALE_BOSS_RATE := 1.05
const FINALE_BOSS_SPEED := 1.02
const FINALE_HARD_BOSS_RATE := 1.2
const FINALE_HARD_BOSS_SPEED := 1.08
const FINALE_RAGE_AT : Array[float] = [3.5, 3.6]
const FINALE_RAGE_RAMP : Array[float] = [2.6, 2.6]
const FINALE_RAGE_CALM : Array[float] = [1.2, 1.2]
const FINALE_RAGE_STORM : Array[float] = [0.4, 0.45]
const FINALE_RAGE_FIRST : Array[float] = [1.25, 1.25]
const FINALE_RAGE_FIRST_ADD : Array[float] = [0.3, 0.3]

## 作り直した HARD か
static func revised_hard() -> bool:
	return revised and chosen_level == HARD and not HazardRank.active

## ステージが雑魚を怒らせない(StageData.no_zako_rage。GameManager が毎ステージ入れる)
static var calm_stage : bool = false

## 雑魚の「怒り」を使うか(作り直した EASY / NORMAL)
static func rage_enabled() -> bool:
	return revised and chosen_level <= NORMAL and not HazardRank.active

## 出てから age 秒たった雑魚の、撃つ間の倍率(落ち着き → 嵐)
static func rage_interval_scale(age : float) -> float:
	var d := clampi(chosen_level, 0, 1)
	var at := (FINALE_RAGE_AT if finale else RAGE_AT)[d]
	var ramp := (FINALE_RAGE_RAMP if finale else RAGE_RAMP)[d]
	var t := clampf((age - at) / ramp, 0.0, 1.0)
	return lerpf(rage_calm(), rage_storm(), t * t * (3.0 - 2.0 * t))

## 怒る前ののんびり(撃つ間の倍率)と、嵐のとき(同)
static func rage_calm() -> float:
	return (FINALE_RAGE_CALM if finale else RAGE_CALM)[clampi(chosen_level, 0, 1)]

static func rage_storm() -> float:
	return (FINALE_RAGE_STORM if finale else RAGE_STORM)[clampi(chosen_level, 0, 1)]

## 出てから age 秒たった雑魚が、怒っているか(見た目の印を出す)
static func is_raging(age : float) -> bool:
	return age >= (FINALE_RAGE_AT if finale else RAGE_AT)[clampi(chosen_level, 0, 1)]

## 雑魚の撃ち始めの待ち(秒)
static func rage_first_delay(seconds : float) -> float:
	var d := clampi(chosen_level, 0, 1)
	return seconds * (FINALE_RAGE_FIRST if finale else RAGE_FIRST)[d] + (FINALE_RAGE_FIRST_ADD if finale else RAGE_FIRST_ADD)[d]

## ---- ステージ×難易度の調整(難易度調査 tools/difficulty_survey で、ステージごとの難易度指数をそろえるため) ----
## STAGE_CALIB[ステージのシーン名][EASY, NORMAL, HARD, ANOTHER の順] = [雑魚の頻度, 雑魚の弾の速さ, ボスの頻度, ボスの弾の速さ]
## 倍率(1 ならそのまま。頻度が 1 より大きいと、撃つ間が詰まる)。一周目だけ(二周目・シーンが表にないステージは 1 倍)
const STAGE_CALIB : Dictionary = {
	"stage2": [[1.0, 1.0, 1.0, 1.0], [0.88, 0.94, 0.88, 0.94], [1.0, 1.0, 1.0, 1.0], [0.76, 0.95, 0.76, 0.95]],
	"stage3": [[1.35, 1.1, 1.35, 1.1], [1.5, 1.08, 1.5, 1.08], [1.08, 1.0, 1.08, 1.0], [1.55, 1.1, 1.55, 1.1]],
	"stage4": [[1.3, 1.06, 1.6, 1.1], [1.4, 1.08, 1.9, 1.15], [1.6, 1.12, 2.2, 1.22], [1.5, 1.1, 2.0, 1.18]],
}
## 難易度を通らない、コードで作った弾幕(ボスの doom_script・ketsui_layer など)に、ステージ×難易度の調整(ボスの列)をかけた写し。
## 弾の速さにボスの速さの倍率を、弾の数(3 発以上のとき)に、ボスの頻度の倍率の半分の増減を、かける。調整がなければ pattern のまま
static func calibrated_copy(pattern : ShotPattern) -> ShotPattern:
	if pattern == null or stage_calib.is_empty():
		return pattern
	var rate : float = stage_calib[2]
	var speed : float = stage_calib[3]
	if is_equal_approx(rate, 1.0) and is_equal_approx(speed, 1.0):
		return pattern
	var p := _scale_pattern(pattern, 1.0, speed)
	if p.bullet_count >= 3:
		p.bullet_count = maxi(roundi(p.bullet_count * (1.0 + (rate - 1.0) * 0.5)), 3)
	return p

## 今のステージの調整([雑魚の頻度, 雑魚の速さ, ボスの頻度, ボスの速さ]。空なら調整なし。GameManager が、ステージが始まるときに決める)
static var stage_calib : Array = []

## ステージのシーン名(拡張子なし)と難易度(ANOTHER は 3)から、調整を決める
static func set_stage_calib(stage_name : String, difficulty_index : int, second_round : bool) -> void:
	stage_calib = []
	if second_round or not STAGE_CALIB.has(stage_name):
		return
	var table : Array = STAGE_CALIB[stage_name]
	stage_calib = table[clampi(difficulty_index, 0, table.size() - 1)]

## 自機を追うレーザー(2面の列車の砲台。BeamShooter の Track Deg Per Sec)の、難易度ごとの調整(EASY, NORMAL, HARD, ANOTHER の順)。
## 追う速さにこの倍率を掛けて、遅いほど、レーザーの先を見て動けば避けられる
const BEAM_TRACK_SCALE : Array[float] = [0.4, 0.45, 0.75, 0.85]
## 追うレーザーの、撃っている時間(Fire Time)と休み(Rest Time)の倍率。易しいほど短く撃って、長く休む
const BEAM_FIRE_SCALE : Array[float] = [0.4, 0.55, 0.9, 0.95]
const BEAM_REST_SCALE : Array[float] = [2.0, 1.6, 1.1, 1.0]

## 追うレーザーの、追う速さの倍率(選んだ難易度で決まる。ANOTHER は 3)
static func beam_track_scale() -> float:
	return BEAM_TRACK_SCALE[clampi(chosen(), 0, BEAM_TRACK_SCALE.size() - 1)]

static func beam_fire_scale() -> float:
	return BEAM_FIRE_SCALE[clampi(chosen(), 0, BEAM_FIRE_SCALE.size() - 1)]

static func beam_rest_scale() -> float:
	return BEAM_REST_SCALE[clampi(chosen(), 0, BEAM_REST_SCALE.size() - 1)]

static var _cache : Dictionary = {}

## 同時に撃つ弾幕のうち、この難易度で撃つもの(前から上限の数まで)
## no_cap: オンなら、数を絞らない(限定弾幕の振り分けだけをする。二周目の弾幕・カウンター大技)
static func layers(list : Array[ShotPattern], no_cap : bool = false) -> Array[ShotPattern]:
	# 限定弾幕: この難易度で撃たない限定弾幕は、枠を使わない。撃つ限定弾幕が「差し替え」(Replaces Others)なら、それだけを撃つ
	var replacing : Array[ShotPattern] = []
	var kept : Array[ShotPattern] = []
	for p in list:
		if p and (p.max_difficulty < 3 or p.another_only):
			if not allows(p):
				continue
			if p.replaces_others:
				replacing.append(p)
		kept.append(p)
	list = replacing if not replacing.is_empty() else kept
	if no_cap:
		return list
	var cap : int = MAX_LAYERS[clampi(level, 0, MAX_LAYERS.size() - 1)]
	if cap <= 0 or list.size() <= cap:
		return list
	return list.slice(0, cap)

static func is_easy() -> bool:
	return level == EASY

## この難易度で、pattern を撃つか(Min Difficulty より下なら撃たない)
static func allows(pattern : ShotPattern) -> bool:
	if pattern == null:
		return false
	if pattern.another_only:
		return chosen() == 3 # ANOTHER 用の限定弾幕
	if pattern.max_difficulty < 3:
		# 限定弾幕: 選んだ難易度が Min 〜 Max のときだけ撃つ(ANOTHER は 3 として扱うので撃たない)
		var c := chosen()
		if c == 3 and pattern.also_another and pattern.max_difficulty == 2:
			return true # HARD 用の限定弾幕を、ANOTHER でも撃つ
		return c >= pattern.min_difficulty and c <= pattern.max_difficulty
	return level >= pattern.min_difficulty

## 選んだ難易度(ANOTHER なら 3)
static func chosen() -> int:
	return 3 if HazardRank.active else chosen_level

## この難易度用に調整した pattern(HARD や、調整しない弾幕なら、そのまま)
## zako: 雑魚の弾か(EASY で、さらに遅くする)
static func tune(pattern : ShotPattern, zako : bool = false) -> ShotPattern:
	return _calibrate(_tune_core(pattern, zako), zako)

## ステージ×難易度の調整(STAGE_CALIB)をかけた写し。調整が 1 倍(または対象外)なら、そのまま
static func _calibrate(pattern : ShotPattern, zako : bool) -> ShotPattern:
	if pattern == null or stage_calib.is_empty() or pattern.has_meta("stage_calib"):
		return pattern
	var rate : float = stage_calib[0 if zako else 2]
	var speed : float = stage_calib[1 if zako else 3]
	if is_equal_approx(rate, 1.0) and is_equal_approx(speed, 1.0):
		return pattern
	var key := "C:%d:%.3f:%.3f" % [pattern.get_instance_id(), rate, speed]
	if not _cache.has(key):
		var p := _scale_pattern(pattern, rate, speed)
		if p.bullet_count >= 3: # 撃つ頻度だけでなく、1回に出る弾も、頻度の倍率の 4 割ぶん増減させる
			p.bullet_count = maxi(roundi(p.bullet_count * (1.0 + (rate - 1.0) * 0.4)), 3)
		p.set_meta("difficulty_tuned", pattern.get_meta("difficulty_tuned", level))
		p.set_meta("stage_calib", true)
		_cache[key] = p
	return _cache[key]

static func _tune_core(pattern : ShotPattern, zako : bool = false) -> ShotPattern:
	if pattern == null or pattern.has_meta("difficulty_tuned"):
		return pattern
	if HazardRank.active:
		return _tune_another(pattern, zako)
	var tuned := _tune_hard_or_below(pattern, zako)
	# 最後のステージ・隠しステージ(作り直した EASY / NORMAL): ボス・中ボスの弾を少し強くする(ラスボスの弾幕は、もともと強いのでそのまま)
	if finale and not zako and chosen_level <= NORMAL and not tuned.skip_auto_tuning and not _is_final_boss(pattern):
		var buff_key := "FB:%d:%d:%d" % [pattern.get_instance_id(), level, chosen_level]
		if not _cache.has(buff_key):
			var buffed := _scale_pattern(tuned, FINALE_BOSS_RATE, FINALE_BOSS_SPEED)
			buffed.set_meta("difficulty_tuned", level)
			_cache[buff_key] = buffed
		tuned = _cache[buff_key]
	tuned = _thin_guard(pattern, tuned)
	# EASY・NORMAL: ウィップ弾をやめる(ラスボスは例外)
	if chosen() > NORMAL or _is_final_boss(pattern) or not _has_whip(tuned):
		return tuned
	var key := "W:%d:%d:%d:%d" % [pattern.get_instance_id(), level, chosen_level, int(zako)]
	if not _cache.has(key):
		var p := _strip_whip(tuned)
		p.set_meta("difficulty_tuned", level)
		_cache[key] = p
	return _cache[key]

## 二周目の中枢防衛艦の弾幕は、弾の数・列・撃つ回数を減らして、休みをのばす(翼と煙突の砲口は、さらに間をあける)
static func _thin_guard(source : ShotPattern, tuned : ShotPattern) -> ShotPattern:
	if not RunConfig.second_round():
		return tuned
	var path := source.resource_path
	if not LOOP2_GUARD_DIRS.any(func(dir : String) -> bool: return path.begins_with(dir)):
		return tuned
	var key := "G:%d:%d:%d" % [source.get_instance_id(), level, chosen_level]
	if not _cache.has(key):
		var rate : float = LOOP2_GUARD_RATE[clampi(chosen_level, 0, LOOP2_GUARD_RATE.size() - 1)]
		var p := tuned.duplicate(false) as ShotPattern
		if p.bullet_count >= 4:
			p.bullet_count = maxi(roundi(p.bullet_count * rate), 3)
		if p.line_count >= 3:
			p.line_count -= 1
		if p.shot_count >= 6:
			p.shot_count = roundi(p.shot_count * (rate + 0.1))
		var side_gun := path.contains("/g_wing_") or path.contains("/g_stack_")
		p.pause *= 1.5 if side_gun else 1.2
		if side_gun:
			p.interval *= 1.25
		p.set_meta("difficulty_tuned", level)
		_cache[key] = p
	return _cache[key]

static func _is_final_boss(pattern : ShotPattern) -> bool:
	for dir in FINAL_BOSS_DIRS:
		if pattern.resource_path.begins_with(dir):
			return true
	return false

static func _has_whip(p : ShotPattern) -> bool:
	if p == null:
		return false
	return p.whip_speed_step != 0.0 or p.whip_turn_deg != 0.0 or _has_whip(p.split_pattern)

## ウィップ(しなり)を外した写し(割れたあとの弾幕も)
static func _strip_whip(source : ShotPattern) -> ShotPattern:
	var p := source.duplicate(false) as ShotPattern
	p.whip_speed_step = 0.0
	p.whip_turn_deg = 0.0
	if _has_whip(p.split_pattern):
		p.split_pattern = _strip_whip(p.split_pattern)
	return p

## NORMAL の雑魚の弾を、回り込んでグレイズできる形にする(上の NORMAL_* の説明。p は写し)
static func _graze_shape(p : ShotPattern) -> void:
	var n := p.bullet_count
	if p.spread_angle >= 360.0:
		if n > 1 and 360.0 / n < NORMAL_RING_STEP:
			p.bullet_count = maxi(floori(360.0 / NORMAL_RING_STEP), 6)
	elif p.spread_angle >= NORMAL_WIDE_FAN and n >= 3:
		if p.spread_angle / (n - 1) < NORMAL_FAN_STEP:
			p.bullet_count = clampi(floori(p.spread_angle / NORMAL_FAN_STEP) + 1, 3, n)
	p.random_angle = 0.0
	p.random_speed_ratio = 0.0
	p.line_count = mini(p.line_count, 2)
	if p.gap_size > 0:
		p.gap_size *= 2

static func _tune_hard_or_below(pattern : ShotPattern, zako : bool) -> ShotPattern:
	if zako:
		# 雑魚の弾: 難易度の調整(手で作った版への差し替えも)をしてから、写しを作って、
		# 撃つ間をのばし(道中の弾が多いステージは、さらに)、少し遅くする。
		# 調整しない弾幕(Skip Auto Tuning)は、ステージの撃つ間の倍率だけ
		var key := "Z:%d:%d:%d:%.2f:%d:%d" % [pattern.get_instance_id(), level, chosen_level, zako_interval_scale, int(hard_plus), int(finale)]
		if not _cache.has(key):
			var lv := clampi(level, 0, ZAKO_RELAX_INTERVAL.size() - 1)
			var relax := not pattern.skip_auto_tuning
			var graze := relax and chosen_level == NORMAL # NORMAL のコンセプト(グレイズで稼ぐ雑魚戦)
			var relax_interval := FINALE_ZAKO_RELAX_INTERVAL if finale else ZAKO_RELAX_INTERVAL[lv]
			var relax_speed := FINALE_ZAKO_RELAX_SPEED if finale else ZAKO_RELAX_SPEED[lv]
			var stretch := zako_interval_scale * (relax_interval if relax else 1.0)
			var speed := (relax_speed if relax else 1.0) * (NORMAL_ZAKO_SPEED if graze else 1.0)
			var tuned := _tune_level(pattern, zako)
			var p := _scale_pattern(tuned, 1.0, speed) # 写し(元の .tres は変えない)
			p.interval *= stretch
			p.pause *= stretch
			p.start_delay *= stretch
			if graze:
				_graze_shape(p)
			p.set_meta("difficulty_tuned", level)
			_cache[key] = p
		return _cache[key]
	return _tune_level(pattern, zako)

## 難易度(EASY / NORMAL / HARD)の調整だけをする
static func _tune_level(pattern : ShotPattern, zako : bool) -> ShotPattern:
	if level >= HARD:
		if hard_plus and not pattern.skip_auto_tuning:
			var key := "H+:%d:%d" % [pattern.get_instance_id(), int(zako)]
			if not _cache.has(key):
				var p := _scale_pattern(pattern, HARD_PLUS_RATE, HARD_PLUS_SPEED)
				p.set_meta("difficulty_tuned", HARD)
				_cache[key] = p
			return _cache[key]
		if not zako and revised_hard() and not pattern.skip_auto_tuning:
			var key := "RH:%d:%d" % [pattern.get_instance_id(), int(finale)]
			if not _cache.has(key):
				var p := _scale_pattern(pattern, FINALE_HARD_BOSS_RATE if finale else REVISED_HARD_BOSS_RATE, FINALE_HARD_BOSS_SPEED if finale else REVISED_HARD_BOSS_SPEED)
				p.set_meta("difficulty_tuned", HARD)
				_cache[key] = p
			return _cache[key]
		return pattern
	# 手で作った、難易度ごとの弾幕があれば、それを使う
	if level == NORMAL and pattern.normal_version:
		return pattern.normal_version
	if level == EASY:
		if pattern.easy_version:
			return pattern.easy_version
		if pattern.normal_version:
			pattern = pattern.normal_version # NORMAL 用を元に、EASY 用に調整する
	if pattern.skip_auto_tuning:
		return pattern
	var key := "%d:%d:%d" % [pattern.get_instance_id(), level, int(zako)]
	if _cache.has(key):
		return _cache[key]
	var tuned := _make(pattern, level, zako)
	_cache[key] = tuned
	return tuned

## ANOTHER: HARD の弾幕を元に、ハザードランクの段階で強くする。
## 弾幕の段階(HazardRank.barrage_tier)に応じて、手で作った ANOTHER 用(Another Version)か、
## BLACK ANOTHER 用(Black Version。なければ ANOTHER 用)に差し替える。
## 撃つ頻度(間・休み・最初の待ちが短くなる)と、弾の速さが上がる。ボス・中ボスは頻度の上がり方を控えめにする
static func _tune_another(source : ShotPattern, zako : bool) -> ShotPattern:
	var pattern := source
	var tier := HazardRank.barrage_tier(not zako)
	if tier == HazardRank.Tier.BLACK and source.black_version:
		pattern = source.black_version
	elif tier >= HazardRank.Tier.ANOTHER and source.another_version:
		pattern = source.another_version
	var step := HazardRank.step()
	if step <= 0:
		return pattern
	var key := "A:%d:%d:%d:%.2f:%d" % [pattern.get_instance_id(), step, int(zako), HazardRank.zako_rate_ratio, int(HazardRank.stage_force_black)]
	if _cache.has(key):
		return _cache[key]
	var rate := HazardRank.fire_rate_scale(not zako)
	if pattern != source or pattern.another_made:
		# 手で作った ANOTHER 用の弾幕は、もともと濃いので、頻度はボスでは上げず、雑魚では上がり方を半分にする
		rate = 1.0 if not zako else 1.0 + (rate - 1.0) * 0.5
	var p := _scale_pattern(pattern, rate, HazardRank.zako_bullet_speed_scale() if zako else HazardRank.bullet_speed_scale())
	p.set_meta("difficulty_tuned", HARD + step)
	_cache[key] = p
	return p

## 撃つ頻度を rate 倍、弾の速さを speed 倍にした写し(割れたあとの弾幕も、速さだけ同じように)
static func _scale_pattern(source : ShotPattern, rate : float, speed : float) -> ShotPattern:
	var p := source.duplicate(false) as ShotPattern
	if rate != 1.0:
		p.interval /= rate
		p.pause /= rate
		p.start_delay /= rate
	p.bullet_speed *= speed
	p.bullet_accel *= speed
	var steps : Array[BulletStep] = []
	for s in p.motion:
		if s == null:
			steps.append(s)
			continue
		var copy := s.duplicate(false) as BulletStep
		copy.target_speed *= speed
		copy.duration /= speed # 速くなったぶん、同じ距離で曲がる・止まる
		steps.append(copy)
	p.motion = steps
	if p.split_time > 0.0:
		p.split_time /= speed
	if p.split_pattern:
		p.split_pattern = _scale_pattern(p.split_pattern, 1.0, speed)
	return p

static func _make(source : ShotPattern, lvl : int, zako : bool = false) -> ShotPattern:
	var p := source.duplicate(false) as ShotPattern
	p.set_meta("difficulty_tuned", lvl)
	var speed := 1.0
	if lvl == NORMAL:
		if p.bullet_count >= 6:
			p.bullet_count = maxi(roundi(p.bullet_count * 0.7), 4)
		if p.line_count >= 3:
			p.line_count -= 1
		if p.shot_count >= 6:
			p.shot_count = maxi(roundi(p.shot_count * 0.75), 4)
		p.interval *= 1.12
		p.pause *= 1.25
		if not zako:
			speed = NORMAL_SPEED_BOSS
	else: # EASY
		if p.bullet_count >= 6:
			p.bullet_count = maxi(roundi(p.bullet_count * 0.45), 4)
		elif p.bullet_count >= 4:
			p.bullet_count -= 1
		if p.line_count >= 2:
			p.line_count = ceili(p.line_count * 0.5)
		if p.shot_count >= 4:
			p.shot_count = maxi(roundi(p.shot_count * 0.5), 2)
			p.interval *= 1.25
		else:
			p.interval *= 1.5 # 休みなく撃ち続ける弾幕(Pause が 0 の流し撃ちなど)も、間をあける
		p.pause *= 1.6
		p.random_angle *= 0.5
		p.random_speed_ratio *= 0.5
		speed = EASY_SPEED_ZAKO if zako else EASY_SPEED_BOSS
	if speed != 1.0:
		p.bullet_speed *= speed
		p.bullet_accel *= speed
		var steps : Array[BulletStep] = []
		for step in p.motion:
			if step == null:
				steps.append(step)
				continue
			var s := step.duplicate(false) as BulletStep
			s.target_speed *= speed
			steps.append(s)
		p.motion = steps
	# 割れたあとの弾幕も、同じように調整する
	if p.split_pattern and not p.split_pattern.skip_auto_tuning:
		p.split_pattern = _make(p.split_pattern, lvl, zako)
	return p
