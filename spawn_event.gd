@tool
extends StageEvent
class_name SpawnEvent
## 敵を出現させる。同じ敵を count 体、interval 秒おきに出せる(隊列)。
## 移動・弾幕・HP は、敵シーンの設定をそのまま使うか、ここで上書きできる。

@export_group("敵")
## 出現させる敵のシーン(ルートが enemy.gd の CharacterBody2D)
@export var enemy_scene : PackedScene
## 空なら、敵シーンの Pattern を使う
@export var move_pattern : MovePattern
## 空でなければ、敵の EnemyShooter の Patterns をこれで置き換える
@export var shot_patterns : Array[ShotPattern] = []
## 0 より大きければ、敵のHPをこの値にする
@export var hp_override : int = 0
## 0 以上なら、この敵がパワーアップを落とす確率(0〜1)を、敵のシーンの値の代わりに使う。1 なら確定で落とす。
## -1 なら、敵のシーンのまま(パワーアップを落とさない敵には効かない)
@export_range(-1.0, 1.0, 0.05) var power_drop_chance : float = -1.0
## 待機イベントで「この敵が全滅するまで待つ」と指定するための名前(例: midboss, boss)
@export var tag : String = ""

@export_group("ボス")
## オンにすると、この敵のHPゲージ(BossGauge)が出る
@export var is_boss : bool = false
## ゲージの上に出す名前
@export var boss_name : String = ""
## フェーズの目印にするHPの割合。例: [0.66, 0.33] なら、HPが2/3と1/3を切ったときに目印を割る
@export var boss_phase_thresholds : Array[float] = []
## HPの割合で切り替える弾幕(HPの多い順に並べる)。空なら切り替えない。
## 設定すると、Shot Patterns の代わりに、最初の段階の弾幕を使う
@export var phases : Array[BossPhase] = []
## オンにすると、倒したときの点を「ボスの時間ボーナス」にする(ScoreSystem の Boss Bonus を参照)。
## ステージの最後のボスでオンにする。中ボスはオフのまま(敵シーンの Score Value を使う)
@export var boss_time_bonus : bool = false

@export_group("数と並べ方")
@export var count : int = 1
## 隊列の、1体ごとの出現間隔(秒)
@export var interval : float = 0.3
## 全体のずれ(移動パターンの出現位置と目標が、この分だけずれる)
@export var offset : Vector2 = Vector2.ZERO
## 1体ごとに加算するずれ。例: (60, 0) で、横に60pxずつずらして出す
@export var offset_step : Vector2 = Vector2.ZERO
## 左右反転して動く
@export var mirror_x : bool = false
## オンにすると、出てくる位置の横を、出る瞬間の自機の横位置に合わせる(自機の上から出てくる)。ずれる量は Follow Player Max まで
@export var follow_player_x : bool = false
@export var follow_player_max : float = 130.0
## true なら、1体おきに左右反転する(左右対称のペアになる)
@export var alternate_mirror : bool = false
## true なら、左右対称の2機ずつを同時に出す(1機目と2機目が組で、2機目は左右反転)。Interval は、組と組の間。Count は偶数にする。
## Formation と一緒に使うと、片側の隊形(Count の半分)と、その鏡写しになる
@export var mirror_pairs : bool = false
## カメラが横に動くステージ(StageCamera)で、どの画面の座標として出すか。
## -1 なら今カメラに映っている画面。0 以上なら、そのレーン(0 = 左、1 = 中央、2 = 右)の画面(ボスが呼び寄せる援護など)
@export var camera_lane : int = -1
## 隊列を1体残らず倒したときのボーナス点(0 ならなし)。最後に倒した場所に「全滅 +点」と出る。
## 1体でも画面の外へ逃げたら出ない(Count が 2 以上のときだけ)
@export var formation_bonus : int = 0

@export_group("隊形")
enum Formation {
	NONE,    ## 使わない(Offset Step の、等間隔の列)
	VEE,     ## V字。先頭が前(下)で、左右に下がっていく
	WEDGE,   ## 逆V字。両端が前に出る
	ECHELON, ## 斜め(階段)。左から右へ、Size.y ずつ前へ。Size.y が 0 なら横一列
	RING,    ## 輪。Size が横・縦の半径
}
## 隊形。NONE 以外なら Offset Step の代わりに使う。難易度で数が減っても、幅と形は Count のときと同じに保つ
@export var formation : Formation = Formation.NONE
## 隣の機体との間隔(px)。RING なら半径
@export var formation_size : Vector2 = Vector2(44, 28)
## 空でなければ、隊列のうち何機が弾を撃つか(EASY / NORMAL / HARD / ANOTHER の順)。隊列の中で均等に散らす。
## 機数の多い隊列を、弾を増やさずに飛ばすのに使う
@export var shooting_units : Array[int] = []

@export_group("難易度")
## EASY / NORMAL / HARD のときに出す数。-1 なら Count のまま。0 ならこの敵は出ない。
## ANOTHER のときは、いつも Count の数が出る(道中の雑魚を、HARD 以下だけ減らすのに使う)
@export var count_below_another : int = -1
## 空でなければ、EASY / NORMAL / HARD のときに出す数(選んだ難易度の順に3つ)。Count Below Another より先。
## ANOTHER のときは Count のまま。二周目のタイムラインで、難易度ごとに隊列の数を決めるのに使う
@export var count_by_difficulty : Array[int] = []
## オンなら、選んだ難易度が HARD か ANOTHER のときだけ出す(隠しボスなど)。EASY / NORMAL では、この敵は出ない
@export var hard_and_above_only : bool = false
## オンなら、作り直した EASY / NORMAL で「小ボス」として扱う(体力が多く、怒らない。長く撃ち合って、その弾をグレイズしてゲージを稼ぐ)。
## revised_stages.py が付ける
@export var mini_boss : bool = false
## 0 より大きければ、倒したときに、イグナイトの補給アイテムをこのゲージ段数ぶん落とす
@export var ignite_drop_levels : float = 0.0
## オンなら、拾うとイグナイトの Lv が 1 上がる補給(ignite_item_lv.tscn)を、1個だけ落とす。隊列なら、最初に倒された1機だけ。
## イグナイトが答えになる場面の少し前の、すぐ倒せる敵に付ける(ゲージが無くて試せない人を出さない)
@export var ignite_level_item : bool = false
## オンなら、選んだ難易度が EASY か NORMAL のときだけ出す(HARD・ANOTHER では、ほかの敵(Hard And Above Only の敵)に置き換えるときに使う)
@export var normal_and_below_only : bool = false

@export_group("背景から出てくる")
## 0: ふつうに出る / 1: 背景から近づいてくる(小さく暗い姿から大きく濃くなって前に出る) /
## 2: 背景の下から上へ飛び去ってから、上から入り直す /
## 3: 格納庫(背景の床)から、アフターバーナーを噴いて緊急発進し、反転して襲ってくる(BackgroundEmerge)
@export_enum("ふつう", "近づいてくる", "上へ抜けて入り直す", "格納庫から発進する") var emerge : int = 0
## 背景から出てくるまでの時間(秒)
@export var emerge_time : float = 1.2

@export_group("数式の飛び方")
## 設定すると、移動パターンの代わりに、この曲線(円・バラ曲線・星形など)に沿って飛ぶ。
## 何機かで出して Phase Step で曲線の上に等間隔に並べると、編隊で図形を描ける
@export var flight_curve : FlightCurve

func unit_count() -> int:
	if hard_and_above_only and DifficultyTuning.chosen() < 2:
		return 0
	if normal_and_below_only and DifficultyTuning.chosen() >= 2:
		return 0
	if not count_by_difficulty.is_empty() and not HazardRank.active:
		return clampi(count_by_difficulty[clampi(DifficultyTuning.chosen(), 0, count_by_difficulty.size() - 1)], 0, maxi(count, 1))
	if count_below_another >= 0 and not HazardRank.active:
		return mini(count_below_another, maxi(count, 1)) # 0 なら、この敵は出ない
	return maxi(count, 1)

## unit_index 体目の位置のずれ。HARD 以下で数を減らしたときは、元の列の両端に合わせて、間を広げて並べる
func unit_offset(unit_index : int) -> Vector2:
	var full := maxi(count, 1)
	var now := unit_count()
	if formation != Formation.NONE:
		return offset # 隊形の中の位置は formation_offset(移動しながら、広げたり回したりできる)
	if now >= full or now <= 0:
		return offset + offset_step * unit_index
	if now == 1:
		return offset + offset_step * (full - 1) * 0.5 # 1体だけなら、列の真ん中
	return offset + offset_step * (float(unit_index) * (full - 1) / (now - 1))

## 隊形の中での、unit_index 体目の位置(隊形の中心から)。Formation が NONE なら ZERO
func formation_offset(unit_index : int) -> Vector2:
	var full := maxi(count, 1)
	var now := maxi(unit_count(), 1)
	if mirror_pairs: # 片側の半分だけで隊形を作る(もう片側は、出すときに左右反転する)
		full = (full + 1) / 2
		now = (now + 1) / 2
		unit_index /= 2
	var i := mini(unit_index, now - 1)
	match formation:
		Formation.VEE, Formation.WEDGE:
			var across := _across(i, now)
			var stretch := float(full - 1) / maxf(now - 1, 1.0) # 数が減ったら、間を広げて同じ幅にする
			var back := -1.0 if formation == Formation.VEE else 1.0
			return Vector2(across * formation_size.x, back * absf(across) * formation_size.y) * stretch
		Formation.ECHELON:
			var at := i - (now - 1) * 0.5
			var stretch := float(full - 1) / maxf(now - 1, 1.0)
			return Vector2(at * formation_size.x, at * formation_size.y) * stretch
		Formation.RING:
			return Vector2.UP.rotated(TAU * i / now) * formation_size
	return Vector2.ZERO

## V字の中での、横の位置(真ん中が 0)。真ん中の機体から順に、左右へ交互に広がる。偶数なら真ん中を空けて、いつも左右対称にする
func _across(i : int, now : int) -> float:
	if now % 2 == 1:
		return float((i + 1) / 2) * (-1.0 if i % 2 == 1 else 1.0)
	return (float(i / 2) + 0.5) * (-1.0 if i % 2 == 0 else 1.0)

## unit_index 体目を、左右反転して出すか
func unit_mirrored(unit_index : int) -> bool:
	return mirror_x != ((alternate_mirror or mirror_pairs) and unit_index % 2 == 1)

## unit_index 体目が弾を撃つか(Shooting Units)。撃つ機体も左右対称に、両端から等間隔に選ぶ
func unit_shoots(unit_index : int) -> bool:
	if shooting_units.is_empty():
		return true
	var now := maxi(unit_count(), 1)
	var guns := shooting_units[clampi(DifficultyTuning.chosen(), 0, shooting_units.size() - 1)]
	if guns <= 0:
		return false
	var at := unit_index
	if mirror_pairs:
		now = (now + 1) / 2
		guns = maxi(guns / 2, 1)
		at /= 2
	elif formation == Formation.RING:
		return (at * guns) / now != ((at + 1) * guns) / now # 輪は、ぐるりと等間隔
	elif formation == Formation.VEE or formation == Formation.WEDGE:
		at = roundi(_across(at, now) + (now - 1) * 0.5)
	if guns >= now:
		return true
	if guns == 1:
		return at == (now - 1) / 2
	at = mini(at, now - 1 - at) # 右半分は、左半分の鏡写し
	if at * 2 == now - 1:
		return guns % 2 == 1 # 真ん中の機体は、撃つ数が奇数のときだけ
	for k in guns / 2:
		if at == roundi(float(k) * (now - 1) / (guns - 1)):
			return true
	return false

func unit_time(unit_index : int) -> float:
	return time + interval * (unit_index / 2 if mirror_pairs else unit_index)

func execute(runner : StageRunner, unit_index : int) -> void:
	runner.spawn(self, unit_index)
