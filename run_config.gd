extends RefCounted
class_name RunConfig
## 機体選択の画面で選んだ内容を、ステージへ渡す入れ物。シーンを切り替えても残る(static)。
## GameManager は、Has Selection がオンなら、シーンに書いてある難易度の代わりに、ここの難易度を使う。
## ゲームオーバーからやり直したときも、同じ選択のまま。

## 機体選択の画面を通って出撃したか(通っていなければ、シーンの設定のまま)
static var has_selection : bool = false
## 選んだ難易度(0 = EASY, 1 = NORMAL, 2 = HARD, 3 = ANOTHER)
static var difficulty : int = 1
## 旧難易度(機体選択の難易度で ↑↑↓↓←→←→BA を入れると出る)。オンなら、EASY / NORMAL / HARD を、作り直す前の版で遊ぶ
## (作り直す前のタイムライン・弾幕の調整。雑魚の「怒り」も、HARD のイグナイトの強化もない)。機体の選択に戻ると、オフに戻る
static var legacy_difficulty : bool = false
## 隠し難易度 ANOTHER の番号(弾幕は HARD を元に、ハザードランクで強くなる)
const ANOTHER : int = 3
## 選んだ機体
static var ship : ShipData = null
## 続けてゲームオーバーになった回数(ステージをクリアするか、機体選択から出撃し直すと 0 に戻る)
static var consecutive_game_overs : int = 0
## 何周目か(1 = 一周目)。ノーコンティニューで最終面をクリアすると 2 になり、二周目(Another Round)に入る
static var loop : int = 1
## この出撃で、コンティニュー(ゲームオーバーからのやり直し)をした回数
static var continues_used : int = 0
## この出撃で、ポーズの RETRY(ステージのやり直し。1面は数えない)を使ったか。使うと、ノーコンティニューのクリア・二周目・隠しボスの対象外になる
static var retry_used : bool = false
## この出撃で、イグナイトのチャンス(おとりの雑魚)を、イグナイトで返して倒した数(エンドBの選択条件)
static var ignite_counter_kills : int = 0

## 隠しボスを倒したか(二周目をこれで終えると、クリアの合図が congratulation! になる)。隠しボスが倒されたときに true にする
static var hidden_boss_defeated : bool = false

## この出撃で、ショット(自機・子機の弾)で敵にダメージを与えたか。与えていなければ「イグナイトだけ」で戦っている(実績)
static var shot_damage_used : bool = false

## ---- エンドB(裏ボス Union)の条件に使う、1周ぶんの記録(二周目に入ると、周の記録は数え直す) ----
## この周で、イグナイトを使って(発動中、または返した弾のとどめで)倒した中ボス・ボスの数
static var loop_ignite_boss_kills : int = 0
## この周で、イグナイトを全消費した(Lv5 を長押しで使い切った)回数
static var loop_full_uses : int = 0
## この周の被弾数
static var loop_hits : int = 0
## この出撃で、イグナイトを使わずに(ショットだけで)クリアしたステージの数。二周目に入っても数え続ける
## (エンドBの選択条件⑤。ステージのボスを倒すか、ステージをクリアしたら数える。1ステージ1回)
static var run_shot_only_stages : int = 0
## 今のステージで、イグナイトを発動したか(カウンターも含む)と、今のステージをもう数えたか(ステージが始まるたびに戻す)
static var stage_ignite_used : bool = false
static var stage_shot_only_counted : bool = false
## 一周目で、ミス(撃墜)したか(二周目に入っても残す)
static var loop1_missed : bool = false
## 今のステージで、ショットで敵にダメージを与えたか(ステージが始まるたびに戻す)
static var stage_shot_damage_used : bool = false
## この周のミス(撃墜)の数(実績「完全地力主義」「クリスタルは砕けない」)
static var loop_misses : int = 0
## この周で、中ボスを倒さずに帰らせた回数(どのステージでも。時間切れで帰らせた・自分で飛び去った。隠しステージ Sea Ice の出現条件。周は問わない)
static var timeout_retreats : int = 0
## この出撃で、隠しステージ(Sea Ice Stage)へ進んだときの、そのシーン(空なら進んでいない)と、隠しステージをクリアして通り抜けたか
## (エンドBの条件。周が変わっても残す)
static var secret_stage_scene : String = ""
static var secret_stage_passed : bool = false
## この出撃で、子機(オプション)のアイテムを取ったか(実績「完全地力主義」。周が変わっても残す)
static var option_taken : bool = false

## アシスト(クリアの報酬。機体選択・難易度選択で Tab / L スティック押し込みのメニューから選ぶ)。ビットの組み合わせ
##   LOOP2       … 二周目からスタート(二周目を一度クリアすると解禁。実績・スコアはふつうに残る)
##   OPTIONS     … 子機フルからスタート(EASY をクリアすると解禁)
##   IGNITE_MAX  … イグナイトゲージ MAX からスタート(NORMAL をクリアすると解禁)
##   INVINCIBLE  … 無敵(HARD をクリアすると解禁)
##   FULL_POWER  … いつも POWER MAX・SPEED MAX で、ふつうのショットが MAXイグナイトのショットになる(ANOTHER をクリアすると解禁)
## LOOP2 のほかを使った出撃は、実績を解除せず、スコアボードには ASSIST CLEAR と残る
const ASSIST_LOOP2 := 1
const ASSIST_OPTIONS := 2
const ASSIST_IGNITE_MAX := 4
const ASSIST_INVINCIBLE := 8
const ASSIST_FULL_POWER := 16
const ASSIST_BITS : Array[int] = [ASSIST_LOOP2, ASSIST_OPTIONS, ASSIST_IGNITE_MAX, ASSIST_INVINCIBLE, ASSIST_FULL_POWER]
## アシストのメニューで選んでいるもの(次の出撃に使う。タイトルへ戻っても残す)
static var assist_choice : int = 0
## この出撃で使っているアシスト(出撃のときに assist_choice から写す。リプレイは記録した値)
static var assist : int = 0
## 出撃の最初のステージで、子機フル・ゲージ MAX にするのが、まだか(GameManager が使って false にする)
static var assist_start_pending : bool = false

static func has_assist(bit : int) -> bool:
	return has_selection and (assist & bit) != 0

## アシスト(二周目からスタートのほか)を使った出撃か: 実績を解除せず、スコアボードには ASSIST CLEAR
static func assisted() -> bool:
	return has_selection and (assist & ~ASSIST_LOOP2) != 0

## 周の記録を戻す。whole_run なら、一周目のミスの記録も戻す(出撃し直したとき)
static func reset_loop_stats(whole_run : bool) -> void:
	loop_ignite_boss_kills = 0
	loop_full_uses = 0
	loop_hits = 0
	stage_shot_damage_used = false
	stage_ignite_used = false
	stage_shot_only_counted = false
	loop_misses = 0
	timeout_retreats = 0
	if whole_run:
		loop1_missed = false
		run_shot_only_stages = 0
		secret_stage_scene = ""
		secret_stage_passed = false
		option_taken = false

## 二周目の作り直し(二周目用のステージ・弾幕・雑魚の隊列)を使うか。二周目で、ANOTHER でないとき
## (ANOTHER の二周目は BLACK ANOTHER なので、ANOTHER の弾幕のまま)
static func second_round() -> bool:
	return loop >= 2 and not (has_selection and difficulty == ANOTHER)

## ノーコンティニューで、まだ一周目なら true(クリアしたら二周目に入れる)
static func can_enter_second_loop() -> bool:
	return loop == 1 and continues_used == 0 and not retry_used

## ノーコンティニュー(コンティニューも RETRY も使っていない)か
static func no_continue() -> bool:
	return continues_used == 0 and not retry_used

## この回数続けてゲームオーバーになったら、やり直しのときに難易度を1つ下げる
const EASE_AFTER_GAME_OVERS : int = 5

## ステージのボスを倒した・ステージをクリアした: イグナイトを使っていなければ、ショットだけでクリアしたステージとして数える
static func note_stage_clear() -> void:
	if stage_ignite_used or stage_shot_only_counted:
		return
	stage_shot_only_counted = true
	run_shot_only_stages += 1

## ショットだけでクリアしたステージの数(今のステージも、ここまでイグナイトを使っていなければ数える)
static func shot_only_stage_count() -> int:
	var count := run_shot_only_stages
	if not stage_ignite_used and not stage_shot_only_counted:
		count += 1
	return count
