extends RefCounted
## レート(プラクティスとゲームで共通の基準。0〜16、段階は 緑・青・赤・銅・銀・金・プラチナ・虹)。
##   推奨レート       … ミッションの難しさの目安。難易度・周回・ステージ・種類(道中/攻撃/大技/Union)・形態で決まる
##   プラクティスレート … ミッションをどれだけ埋めたか(達成度)で、地道に上がる
##       達成度 = 埋めたミッションの推奨レートの合計 ÷ 全部のミッションの推奨レートの合計(難しいミッションほど重い)
##       CLEAR と PLUS CLEAR は同じ(プラクティス+ はレートに関係しない)。ASSIST は半分だけ数える
##       虹に届く達成度(下の「虹の条件」のミッションを全部埋めた達成度)を R として、
##         銅 … R/8(わりとすぐ)、銀 … R/4、金 … R/2(虹の半分)、プラチナ … 金と虹のあいだ、虹 … R、16 … 全部
##       虹は「虹の条件」を全部埋めないと届かない(それまでは 13.0 止まり)。16 は全部のミッションを埋めたときだけ(👑)
##       虹の条件: 一周目の EASY〜ANOTHER と、二周目の EASY〜HARD の全部、二周目 ANOTHER の STAGE 1(Union は含まない)
##   ゲームレート     … スコアボード(ScoreBoard)の記録から出す。ScoreBoard.game_rate() を見る
## 推奨レートはミッションの key だけから出す(前の版で付けたクリアの記録も、そのまま数える)。

const _Records := preload("res://Component/Practice/practice_records.gd")
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")

## 最大のレート
const MAX_RATE := 16.0
## 難易度(EASY〜ANOTHER)ごとの、もとのレート。[一周目, 二周目(2nd ANOTHER は BLACK ANOTHER)]
const BASE : Array = [[1.0, 4.5], [3.0, 7.0], [5.5, 10.0], [8.5, 13.0]]
## ステージが1つ進むごとに足す
const STAGE_STEP := 0.4
## 種類ごとに足す(攻撃は、形態が1つ進むごとに ATTACK_PHASE_STEP も足す)
const KIND_BONUS : Dictionary = {"zako": 0.0, "atk": 0.4, "spell": 0.8}
const ATTACK_PHASE_STEP := 0.3
## 裏ボス Union のもとのレート(難易度ごと。二周目のラスボスより難しいので、HARD でも 10、ANOTHER は 15 から)
const UNION_BASE : Dictionary = {0: 6.0, 1: 8.0, 2: 10.0, 3: 15.0}
## クリアの種類ごとの、埋めた量(プラクティス+ は CLEAR と同じ)
const CLEAR_FILL : Dictionary = {"plus": 1.0, "clear": 1.0, "assist": 0.5}
## 生存時間の標準(秒)。これより長い秒数を選ぶと、記録に残る
const STANDARD_TIME := 120.0
## 選べる難易度と周回(プラクティスの一覧と同じ)
const MODES : Array = [[0, 1], [1, 1], [2, 1], [3, 1], [0, 2], [1, 2], [2, 2], [3, 2]]

## 全部のミッション(key → [推奨レート, 虹の条件か])。一覧を作るのは重いので、一度だけ
static var _missions : Dictionary = {}

## ミッションの推奨レート(0.1 きざみ)
static func recommended(key : String) -> float:
	var parts := key.split("|")
	if parts.size() < 4:
		return 0.0
	var stage := int(parts[0])
	var loop := clampi(int(parts[1]), 1, 2)
	var difficulty := clampi(int(parts[2]), 0, 3)
	var kind := parts[3]
	var rate : float = BASE[difficulty][loop - 1] + STAGE_STEP * maxi(stage - 1, 0)
	rate += float(KIND_BONUS.get(kind, 0.0))
	if is_union(key):
		rate = float(UNION_BASE[difficulty]) + (0.4 if kind == "spell" else 0.0)
	if kind == "atk" and parts.size() >= 6:
		rate += ATTACK_PHASE_STEP * int(parts[5])
	return snappedf(rate, 0.1)

static func is_union(key : String) -> bool:
	var parts := key.split("|")
	return parts.size() >= 5 and parts[4] == "union_boss"

## 虹の条件に入るミッションか
static func rainbow_required(key : String) -> bool:
	var parts := key.split("|")
	if parts.size() < 4 or is_union(key):
		return false
	var stage := int(parts[0])
	var loop := int(parts[1])
	var difficulty := int(parts[2])
	return loop == 1 or difficulty <= 2 or stage == 1

## 全部のミッション(一度だけ作る)
static func missions() -> Dictionary:
	if _missions.is_empty():
		for mode in MODES:
			for group in _Catalog.build(mode[0], mode[1]):
				for m in group["missions"]:
					var key : String = m["key"]
					_missions[key] = [recommended(key), rainbow_required(key)]
	return _missions

## ミッションを埋めた量(0〜1)
static func fill_of(key : String) -> float:
	return float(CLEAR_FILL.get(_Records.clear_of(key), 0.0))

## 達成度の目安: {"done": 達成度(0〜1), "rainbow": 虹に届く達成度, "rainbow_ok": 虹の条件を全部埋めた, "all": 全部埋めた}
static func progress() -> Dictionary:
	var total := 0.0
	var done := 0.0
	var required := 0.0
	var rainbow_ok := true
	var all := true
	var list := missions()
	for key in list:
		var weight : float = list[key][0]
		var fill := fill_of(key)
		total += weight
		done += weight * fill
		if list[key][1]:
			required += weight
			if fill < 1.0:
				rainbow_ok = false
		if fill < 1.0:
			all = false
	if total <= 0.0:
		return {"done": 0.0, "rainbow": 1.0, "rainbow_ok": false, "all": false}
	return {"done": done / total, "rainbow": required / total, "rainbow_ok": rainbow_ok, "all": all and not list.is_empty()}

## プラクティスレート(0.01 きざみ)。達成度を、段階の境目に合わせて線でつなぐ
static func overall() -> float:
	return rate_from_progress(progress())

static func rate_from_progress(p : Dictionary) -> float:
	var c : float = p["done"]
	var r : float = clampf(p["rainbow"], 0.05, 1.0)
	# [達成度, レート]。銅 R/8、銀 R/4、金 R/2、プラチナ 3R/4、虹 R、全部 16
	var points : Array = [[0.0, 0.0], [r / 8.0, 7.1], [r / 4.0, 9.1], [r / 2.0, 10.1], [r * 0.75, 11.1], [r, 13.1], [1.0, MAX_RATE]]
	var rate := MAX_RATE
	for i in range(1, points.size()):
		if c <= points[i][0]:
			var a : Array = points[i - 1]
			var b : Array = points[i]
			var t : float = 0.0 if b[0] <= a[0] else (c - a[0]) / (b[0] - a[0])
			rate = lerpf(float(a[1]), float(b[1]), t)
			break
	if not p["rainbow_ok"]:
		rate = minf(rate, 13.0) # 虹の条件を埋めるまでは、虹に届かない
	if not p["all"]:
		rate = minf(rate, MAX_RATE - 0.1) # 16 は全部埋めたときだけ
	return snappedf(rate, 0.01)

## 全部のミッションを埋めた(👑)
static func is_crowned() -> bool:
	return progress()["all"]

## レートの段階: [上限(この値まで), 名前, 色]。上から順に見る(上限は 0.1 きざみの表示で、3.0 までが緑、3.1 からが青…)
const TIERS : Array = [
	[3.0, "GREEN", Color(0.15, 0.55, 0.25)],
	[5.0, "BLUE", Color(0.15, 0.35, 0.75)],
	[7.0, "RED", Color(0.8, 0.12, 0.08)],
	[9.0, "COPPER", Color(0.72, 0.38, 0.17)],
	[10.0, "SILVER", Color(0.5, 0.55, 0.62)],
	[11.0, "GOLD", Color(0.8, 0.6, 0.08)],
	[13.0, "PLATINUM", Color(0.4, 0.68, 0.72)],
	[INF, "RAINBOW", Color(0.85, 0.2, 0.6)],
]

## レートの段階の番号(TIERS の何番目か)
static func tier_of(rate : float) -> int:
	var shown := snappedf(rate, 0.1) # 表示と同じ丸めで決める(3.04 は 3.0 なので緑)
	for i in TIERS.size():
		if shown <= float(TIERS[i][0]) + 0.0001:
			return i
	return TIERS.size() - 1

static func tier_name(rate : float) -> String:
	return str(TIERS[tier_of(rate)][1])

## レートの色。金属の段階(銅〜プラチナ)は光が流れ、虹は色が回る(time は秒。0 なら止まった色)
static func color_of(rate : float, time : float = 0.0) -> Color:
	var tier := tier_of(rate)
	var base : Color = TIERS[tier][2]
	if time == 0.0 or tier < 3:
		return base
	if tier == TIERS.size() - 1:
		return Color.from_hsv(fmod(time * 0.25, 1.0), 0.75, 0.85)
	# 金属: ときどき白っぽく光る(鈍く光ってから、すっと戻る)
	var shine := pow(maxf(sin(time * 2.2), 0.0), 6.0)
	return base.lerp(Color(1.0, 0.98, 0.9), shine * 0.55)
