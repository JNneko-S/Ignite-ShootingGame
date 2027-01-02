extends Node2D
class_name GameManager
## 共有の状態をまとめて戻す場所(エディタがクラス名を覚える前でも動くように、ファイルを直接読み込む)
const _RunState := preload("res://Component/Settings/run_state.gd")
const _PracticeRun := preload("res://Component/Practice/practice_run.gd")
const _PracticeDirector := preload("res://Component/Practice/practice_director.gd")
## イグナイトの効果音: レベルアップ(ジッポを開ける)と、発動(ボッと火が点く)
const IGNITE_LEVEL_UP_SOUND := preload("res://Assets/Sounds/Ignite/AS_1522323_ジッポライターを開ける.mp3")
const IGNITE_USE_SOUND := preload("res://Assets/Sounds/Ignite/AS_1375401_ボッと炎が点く.mp3")
## ScrollTest(ステージのルート)にアタッチする配線役。
## ゲージ(体力)・難易度・イグナイトの発動・スコアをまとめて管理する。
##
## イグナイト:
##   ボタンを単押しすると、レベルを1つ消費して発動する。
##   長押し(1.5秒)すると、そのとき持っているレベルを全て消費して発動する。
##   消費したレベルの数で、効果の範囲・時間・連鎖が決まる。
##   発動中は、グレイズしてもゲージが増えない。

enum Difficulty { EASY, NORMAL, HARD }

signal score_changed(score : int)

## 未設定なら "player" グループから探す
@export var player : Player
## 未設定なら子の "UI" を使う
@export var ui : IgniteUI
## 残機を表示するラベル(任意)
@export var lives_label : LivesLabel

@export var difficulty : Difficulty = Difficulty.NORMAL

@export_group("難易度別(EASY, NORMAL, HARD, ANOTHER の順。足りない分は、最後の値を使う)")
## 開始・復活時のレベル
@export var start_levels : Array[int] = [5, 3, 0, 1]
## 被弾1回で減るレベル。1ならレベルの数 = 耐えられる被弾回数。減らした結果が0未満なら死亡
@export var miss_penalties : Array[int] = [1, 1, 1]
## Lv1 に到達するのに必要なグレイズ量(Lv n に上がるには n 倍)。
## 20 なら累計 20, 60, 120, 200, 300。12 なら累計 12, 36, 72, 120, 180
@export var graze_per_levels : Array[float] = [12.0, 16.0, 20.0]
## グレイズ範囲の倍率(初心者ほど大きい。仮の値)
@export var graze_radius_scales : Array[float] = [1.5, 1.25, 1.0]

@export_group("ゲージ")
@export var density_bonus : float = 0.05

@export_group("イグナイト(消費したレベル 1〜5 の順)")
## 焼却範囲が一瞬だけ広がる最大半径(px)。0 なら画面全体
@export var burn_max_radius : Array[float] = [50.0, 75.0, 100.0, 125.0, 0.0]
## 縮んだあとの半径(px)。0 なら最大半径の半分
@export var burn_final_radius : Array[float] = [0.0, 0.0, 0.0, 0.0, 150.0]
## ゆっくり動いている(止まっている)あいだの半径(px)。速く動くと、上の「縮んだあとの半径」に戻る。
## 速い = 跡(鏡)が長くて円は小さい / ゆっくり = 円が大きくて跡は短い。0 なら広がらない
@export var burn_slow_radius : Array[float] = [64.0, 84.0, 104.0, 124.0, 124.0]
## 効果の時間(秒)
@export var ignite_durations : Array[float] = [1.3, 2.6, 3.9, 5.2, 6.5]
## 連鎖が使える、消費したレベルの数
@export var chain_min_level : int = 5
## 効果が時間切れで終わったあとの無敵時間(秒)。死亡で終わったときは付かない
@export var post_ignite_invincible_time : float = 1.0
## 焼いた弾1発ごとに、効果の残り時間をこれだけ延ばす(秒)。焼くほど、イグナイトの消費が遅くなる
@export var burn_extend_time : float = 0.02
## 1回の発動で延ばせる時間の上限(元の効果時間に対する割合。1.0 なら最大で2倍の長さ)
@export var burn_extend_max_ratio : float = 1.0
## 画面演出のシーン(衝撃波・ヒットストップ・画面のふちの光)。空なら演出なし
@export var screen_effect_scene : PackedScene = preload("res://GameScene/Effect/ignite_screen_effect.tscn")

@export_group("ゲームオーバー・ポーズ")
## 残機が尽きたときに出す画面(ルートが GameOverScreen)。空なら何も出さない
@export var game_over_scene : PackedScene = preload("res://GameScene/UI/game_over.tscn")
## ポーズ画面(ルートが PauseMenu)。空ならポーズできない
@export var pause_scene : PackedScene = preload("res://GameScene/UI/pause_menu.tscn")
## オンなら、まだイグナイトを使ったことがないプレイヤーに、弾が迫ったときボタンを一度だけ教える(IgniteHint)
@export var show_ignite_hint : bool = true
## ヒントを出し始めてよいステージの時間(秒)。1面は、グレイズを覚える最初の場面では出さない
@export var ignite_hint_after : float = 0.0
## オンなら、EASY のときに遊び方の案内(グレイズ・レベル・被弾・イグナイト)を出す(EasyGuide)
@export var show_easy_guide : bool = true
## このステージで最初のイグナイトだけ、焼いた弾が落とすスコアアイテムをこの倍(数も点も)にする。
## 1 ならふつう。1面で、初めて押したときのご褒美を大きくする
@export var first_ignite_item_scale : int = 1

@export_group("被弾時の補給アイテム")
## 散らばるアイテムのシーン(ルートが IgniteItem)。見た目はこのシーンの Sprite2D で変える
@export var hit_item_scene : PackedScene = preload("res://GameScene/Item/ignite_item.tscn")
## 被弾したときのレベル内の進捗(%)のうち、アイテムで取り戻せる割合。
## 0.5 なら、Lv2 の 80% で被弾 → Lv1 の 0% に下がり、全部拾うと Lv1 の 40% まで戻る
@export_range(0.0, 1.0, 0.05) var hit_item_recover_rate : float = 0.5
## 被弾したときのレベルがこれより低いと、アイテムは出ない(2 なら、Lv1 以下で被弾したときは出ない)
@export_range(0, 5) var hit_item_min_level : int = 2
## 被弾したときの進捗がこれ以下なら、アイテムは出ない(0 なら、進捗による制限なし)
@export_range(0.0, 1.0, 0.05) var hit_item_min_progress : float = 0.0
## アイテム1個あたりの、取り戻せる進捗(0.05 = 5%)。合計をこれで割った数だけ出す
@export_range(0.01, 1.0, 0.01) var hit_item_progress_each : float = 0.05
## 一度に出るアイテムの最大数(合計の量は変わらず、1個あたりが増える)
@export var hit_item_max_count : int = 6

@export_group("復活")
## 復活してから、敵が弾を撃たない時間(秒)。死んでから復活するまでのあいだも撃たない
@export var respawn_ceasefire_time : float = 3.0

@export_group("レベルによる能力(Lv0〜Lv5の順)")
## 移動速度の倍率。高レベルほど速い
@export var move_speed_scales : Array[float] = [1.0, 1.05, 1.1, 1.15, 1.2, 1.25]
## ショットの威力の倍率。高レベルほど強い(全ステージ共通)
@export var shot_power_scales : Array[float] = [1.0, 1.1, 1.2, 1.3, 1.4, 1.45]

@export_group("エンディング条件(エンドB)")
## 裏ボス Union が出る条件(二周目の HARD か ANOTHER で、RETRY を使っていないときだけ)。次の全部を満たすこと:
##   ① この周で、イグナイトを全開放した(Lv5 を長押しで使い切った)回数がこれ以上
@export var end_b_use_count_required : int = 8
##   ② この周の被弾がこれ以下
@export var end_b_max_hits : int = 3
##   ③ 一周目をノーミス(撃墜なし)で進めている
##   ④ イグナイトを使わず、ショットだけでクリアしたステージが END_B_SHOT_ONLY_STAGES 以上(一周目・二周目を通して数える)
##   ⑤ 隠しステージ(Sea Ice Stage)を通っている
const END_B_SHOT_ONLY_STAGES : int = 2
##   ⑥ この周で、イグナイトを使って倒した中ボス・ボスがこれ以上
const END_B_IGNITE_BOSS_KILLS : int = 2
##   ⑦ ポーズの RETRY(ステージのやり直し)を使っていない

@export_group("スコア")
## 点数の計算をする ScoreSystem。未設定なら "score_system" グループから探す(なければスコアなし)
@export var score_system : ScoreSystem

## true なら、発動・被弾の結果を出力する
@export var debug_ignite : bool = false

var ignite : IgniteGauge = IgniteGauge.new()
## 最後に知らせたイグナイトのレベル(上がったときだけ LEVEL UP を出すため)
var _shown_level : int = 99
## 復活でレベルを戻しているところか(LEVEL UP を出さない)
var _respawning : bool = false
## 今のスコア(ScoreSystem の値を写したもの)
var score : int = 0
## 今の発動で消費したレベルの数(発動中でなければ 0)。スコアの倍率に使う
var ignite_level_in_use : int = 0
## 直近のイグナイト発動で消費したレベル数（終了後も保持し、反射弾の遅延カウンター命中時の返還に使う）
var last_ignite_used_levels : int = 0
## 発動した回数(単押しも長押しも数える)。ステージクリアのボーナスに使う
var ignite_activation_count : int = 0
## イグナイトの払い戻し: 発動中に焼いた弾・倒した敵の数に応じて、ゲージが少し戻る(うまく使うほど、損が小さい)。
## 1回の発動で戻るのは、その発動で使ったゲージの Refund Max Ratio まで
@export var refund_per_burn : float = 0.3
## 鏡で弾を1発返すたびに戻る量(戻る総量は、下の Refund Max Ratio の上限まで)
@export var refund_per_reflect : float = 0.15
@export_range(0.0, 1.0, 0.05) var refund_max_ratio : float = 0.4
## イグナイトで倒すと(発動中の撃破・返した弾での撃破)、その数だけ回復アイテムを落とす。
## 1個の量(発動で消費した量に対する割合)
@export_range(0.0, 1.0, 0.05) var kill_item_ratio : float = 0.2
## 焼く・返す・撃破のアイテムを合わせて、戻る量の上限(消費に対する割合)。稼ぎ放題を防ぐ
@export_range(1.0, 2.0, 0.05) var refund_total_ratio : float = 1.2
var _refund_left : float = 0.0
## 回復の残り(焼く・返す・撃破アイテムの合計)と、撃破アイテム1個の量。次の発動まで残る(返した弾は、終了後にも当たる)
var _total_left : float = 0.0
var _kill_item_amount : float = 0.0
## 被弾した回数(死亡に至らなかったものも含む)
var hit_count : int = 0
## 死亡した回数(ノーデスの判定用)
var death_count : int = 0
## Lv5を長押しで全消費した回数(点火の使用回数)
var full_use_count : int = 0

var _ignite_time_left : float = 0.0
## 今のイグナイトの全体の長さ(秒。延びたら足す)。ゲージに、残り時間の割合を出すのに使う
var _ignite_total : float = 0.0
## 今の発動で、まだ延ばせる時間(秒)
var _extend_left : float = 0.0
## このフレームで延びたか(演出の残り時間を、1フレームに1回だけ合わせ直す)
var _extended : bool = false
## 今のイグナイトが MAXイグナイト(長押しで全レベル)なら、使ったレベル。そうでなければ 0
var _max_levels : int = 0
const MAX_IGNITE_SECONDS_PER_LEVEL := 1.0
const MAX_IGNITE_RANGE_LEVEL := 4
var _screen_effect : IgniteScreenEffect

func _enter_tree() -> void:
	# 機体選択の画面を通って出撃したときは、そこで選んだ難易度にする。
	# 敵の砲口(子)の _ready より先に、弾幕の難易度を決めておく
	if RunConfig.has_selection:
		difficulty = clampi(RunConfig.difficulty, 0, 2) as Difficulty
	# 前のステージから残ると困る共有の状態(「全員撃つな」・ヒットストップ・弾幕の調整の記憶など)を、まとめて戻す
	_RunState.begin_stage()
	DifficultyTuning.level = int(difficulty)
	DifficultyTuning.chosen_level = int(difficulty) # 限定弾幕は、選んだ難易度で決める
	DifficultyTuning.hard_plus = false
	DifficultyTuning.zako_interval_scale = 1.0
	DifficultyTuning.calm_stage = false
	# 作り直した EASY / NORMAL / HARD か(機体選択から出撃した一周目で、旧難易度でないとき)
	DifficultyTuning.revised = RunConfig.has_selection and not RunConfig.legacy_difficulty 		and RunConfig.difficulty < RunConfig.ANOTHER and RunConfig.loop < 2
	# ステージによっては、弾幕だけ一段上の難易度として扱う(最終面など。ゲージなどは選んだ難易度のまま)
	var runner := get_node_or_null("StageRunner")
	# 作り直した難易度の、最後のステージ(4面)と隠しステージ: 体力は前の難易度と同じ・弾幕は少し強く
	DifficultyTuning.finale = DifficultyTuning.revised and scene_file_path.get_file() in ["stage4.tscn", "stage_sea_ice.tscn"]
	HazardRank.small_bullet_hitbox = true
	# 2面の雑魚は、画面の外へ出てもすぐには消さず、3画面ぶん離れてから消す
	Enemy.linger_screens = 3.0 if scene_file_path.get_file() in ["stage2.tscn", "stage2_mirror.tscn"] else 0.0
	PauseMenu.union_mode = false # Union 戦のポーズ(RESUME / CONTINUE だけ)を、ほかのステージに持ち越さない
	# ANOTHER: ANOTHER 用のタイムラインがあれば、それにする(一周目だけ軽くしたステージでも、ANOTHER は元のまま)
	var another := RunConfig.has_selection and RunConfig.difficulty == RunConfig.ANOTHER
	if runner and runner.get("stage") and another and runner.stage.another_timeline:
		runner.stage = runner.stage.another_timeline
	# 二周目(ANOTHER 以外): 作り直した二周目用のタイムラインに差し替える(雑魚の数・並び・弾)
	elif runner and runner.get("stage") and RunConfig.second_round() and runner.stage.second_loop:
		runner.stage = runner.stage.second_loop
	# 作り直した EASY / NORMAL: 雑魚の多い、作り直したタイムラインにする
	elif runner and runner.get("stage") and DifficultyTuning.revised and difficulty <= Difficulty.NORMAL and runner.stage.revised_timeline:
		runner.stage = runner.stage.revised_timeline
	# 作り直した HARD: 1・2面は雑魚が柔らかく、3・4面は少し間引いてイージングで来る、HARD の版にする
	elif runner and runner.get("stage") and DifficultyTuning.revised and difficulty == Difficulty.HARD and runner.stage.revised_hard_timeline:
		runner.stage = runner.stage.revised_hard_timeline
	if runner and runner.get("stage"):
		# HARD を選んだとき、ステージによっては ANOTHER と同じく敵弾の当たり判定を半分にする
		HazardRank.small_bullet_hitbox = true # 全難易度で、敵弾の当たり判定を半分にする(ANOTHER・HARD の最終面と同じ)
		DifficultyTuning.level = mini(DifficultyTuning.level + int(runner.stage.difficulty_step), DifficultyTuning.HARD)
		DifficultyTuning.hard_plus = runner.stage.difficulty_step > 0 and difficulty == Difficulty.HARD
		DifficultyTuning.zako_interval_scale = runner.stage.zako_fire_interval_scale
		DifficultyTuning.calm_stage = runner.stage.no_zako_rage
	# 二周目(Another Round): 弾幕を一段上の難易度として撃つ。もう HARD なら、HARD+(撃つ間を詰めて速く)にする
	if RunConfig.loop >= 2 and not (RunConfig.has_selection and RunConfig.difficulty == RunConfig.ANOTHER):
		if DifficultyTuning.level >= DifficultyTuning.HARD:
			DifficultyTuning.hard_plus = true
		else:
			DifficultyTuning.level += 1
	# 隠し難易度 ANOTHER: 弾幕は HARD を元に、ハザードランクで強くなる
	HazardRank.active = RunConfig.has_selection and RunConfig.difficulty == RunConfig.ANOTHER
	# ステージ×難易度の調整(難易度調査でそろえた指数)。二周目は対象外
	DifficultyTuning.set_stage_calib(scene_file_path.get_file().get_basename(), DifficultyTuning.chosen(), RunConfig.loop >= 2)
	# プラクティス: ステージは最後まで進んでもクリアにしない。ミッションを進める部品(PracticeDirector)を置く
	if _PracticeRun.active and runner:
		runner.auto_finish = false
		var director := Node.new()
		director.set_script(_PracticeDirector)
		director.name = "PracticeDirector"
		add_child.call_deferred(director)

## シーンを読み込んだ直後(まだツリーに入る前)に、選んだ機体へ入れ替える
func _notification(what : int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED:
		_swap_player_ship()

## 機体選択で選んだ機体が、ステージに置いてある自機と違えば、入れ替える。
## シーンがツリーに入る前なので、ほかの部品は入れ替えたあとの自機を見つける
func _swap_player_ship() -> void:
	var ship := RunConfig.ship
	if not is_instance_valid(player):
		player = get_node_or_null("Player") as Player
	if not RunConfig.has_selection or ship == null or ship.player_scene == null or player == null:
		return
	if player.scene_file_path == ship.player_scene.resource_path:
		return
	var old := player
	var fresh := ship.player_scene.instantiate() as Player
	if fresh == null:
		push_warning("GameManager: 機体 %s の自機のシーンのルートが Player ではありません" % ship.ship_name)
		return
	# 置き場所と、ステージの決まり(復活の待ち時間・撃墜時の弾消し・残機)は、元の自機から引き継ぐ
	fresh.name = old.name
	fresh.position = old.position
	fresh.respawn_delay = old.respawn_delay
	fresh.clear_bullets_on_death = old.clear_bullets_on_death
	fresh.lives = old.lives
	var parent := old.get_parent()
	var index := old.get_index()
	parent.remove_child(old)
	old.free()
	parent.add_child(fresh)
	parent.move_child(fresh, index)
	fresh.owner = self
	player = fresh

const _WebBuild := preload("res://Component/Settings/web_build.gd")
## C++ の弾の入れ物(BulletServer を持つ)
var _bullet_host : BulletServerHost

## 難易度ごと(EASY / NORMAL / HARD)の Lv0 リカバリ追い風倍率(ANOTHER は常に 1.0)
@export var lv0_recovery_scales : Array[float] = [1.55, 1.4, 1.25]
## イグナイトで弾を焼く・返して Lv0 で終わったときの種火保証(Lv1 しきい値に対する割合。ANOTHER は 0.0)
@export var lv0_ember_floor_ratios : Array[float] = [0.4, 0.35, 0.15]

var _ignite_engaged : bool = false

func _ready() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if ui == null:
		ui = get_node_or_null("UI") as IgniteUI
	if score_system == null:
		score_system = get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score_system:
		score_system.score_changed.connect(_on_score_changed)
	if not _WebBuild.is_web():
		add_child.call_deferred(PlayTelemetry.new()) # 遊んだ記録(研究用。user://telemetry に書く)

	_show_loop_mark()
	# 二周目の一面など、霧を抜けずに始まるステージでも、前の周の自機と点数を引き継ぐ
	if StageCarry.pending and not StageCarry.arriving:
		StageCarry.apply.call_deferred(get_tree())

	ignite.graze_per_level = _by_difficulty(graze_per_levels)
	ignite.density_bonus = density_bonus
	ignite.lv0_recovery_scale = 1.0 if HazardRank.active else float(_by_difficulty(lv0_recovery_scales))
	ignite.level_changed.connect(_on_level_changed)
	ignite.configure(_by_difficulty(start_levels), _by_difficulty(miss_penalties))

	if screen_effect_scene:
		_screen_effect = screen_effect_scene.instantiate() as IgniteScreenEffect
		add_child(_screen_effect)

	if ui and player and "gauge_name" in player:
		ui.head_text = str(player.get("gauge_name")) # COMPASS:32 は「SONAR」
	if ui and player and player.has_method("start_sonar"):
		ui.sonar_style = true # COMPASS:32 は、緑のソナー画面風の、マス目のゲージ
	if ui:
		ui.bind(ignite)
	else:
		push_warning("GameManager: IgniteUI が見つかりません")

	if player == null:
		push_warning("GameManager: Player が見つかりません")
		return
	# イグナイトのレベルが見て分かるオーラ(Lv0 では出ない)
	IgniteLevelAura.attach(player, ignite)
	# C++ の弾(BulletServer)の入れ物を置いて、自機につなぐ
	if BulletServerHost.enabled: # スイッチが OFF のときは、ホストを作らない(ノードを足すだけでも、物理の順番が変わるため)
		_bullet_host = BulletServerHost.new()
		add_child(_bullet_host)
		player.connect_bullet_server(_bullet_host.server)
		if score_system and _bullet_host.server:
			_bullet_host.server.connect(&"grazed", func(at : Vector2, _density : int) -> void: score_system.add_points(score_system.graze_points, at))

	player.graze_radius_scale = _by_difficulty(graze_radius_scales)
	player.graze_hit.connect(_on_player_graze_hit)
	player.damaged.connect(_on_player_damaged)
	player.lethal_damaged.connect(_on_player_lethal_damaged)
	player.respawned.connect(_on_player_respawned)
	player.game_over.connect(_on_game_over)
	if show_ignite_hint and not TutorialProgress.ignite_used():
		var hint := IgniteHint.new()
		hint.player = player
		hint.show_after = ignite_hint_after
		add_child(hint)
	if show_easy_guide and difficulty == Difficulty.EASY:
		var guide := EasyGuide.new()
		guide.player = player
		# イグナイトの案内は、イグナイトのヒントと同じ時間から(決まっていなければ 12 秒)
		guide.ignite_time = ignite_hint_after if ignite_hint_after > 0.0 else 12.0
		add_child(guide)
	if pause_scene:
		var pause := pause_scene.instantiate() as PauseMenu
		pause.player = player
		add_child(pause)
	# デバッグパネル(ポーズ画面の隠しコマンドで解放すると、F1 で開く)
	var debug_panel := DebugPanel.new()
	debug_panel.game_manager = self
	add_child(debug_panel)
	player.ignite_requested.connect(_on_ignite_requested)
	# ステージの最後のボスを倒したら、クリアの演出が終わるまでイグナイトを使えない
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner:
		runner.final_boss_defeated.connect(_record_boss_kill_gauge) # イグナイトを止めるより先に、撃破の瞬間のゲージを覚える
		runner.final_boss_defeated.connect(_lock_ignite)
		runner.stage_cleared.connect(_lock_ignite)
		# エンドBの記録: 中ボス・ボスをイグナイトで倒したか、イグナイトを使わずに(ショットだけで)ステージをクリアしたか
		runner.boss_spawned.connect(func(enemy : Enemy, _name : String, _thresholds : Array[float]) -> void: _track_boss(enemy))
		runner.final_boss_defeated.connect(RunConfig.note_stage_clear)
		runner.stage_cleared.connect(RunConfig.note_stage_clear)
	if player.has_signal("counter_requested"):
		player.connect("counter_requested", _on_counter_requested)
	player.ignite_toggled.connect(_on_ignite_toggled)
	if player.ignite_aura:
		player.ignite_aura.burned.connect(_on_bullet_burned)
		player.ignite_aura.reflected.connect(func(_at : Vector2) -> void:
			if score_system:
				score_system.on_mirror_reflected()
			if player.is_igniting:
				_ignite_engaged = true
				refund_ignite(refund_per_reflect)) # 鏡で返すと、ゲージが少し戻る(戻る総量は、払い戻しの上限まで)
	if lives_label:
		lives_label.bind(player)
	_apply_start_assist.call_deferred()
	if HazardRank.active:
		var hazard := HazardRank.new()
		hazard.name = "HazardRank"
		hazard.player = player
		add_child(hazard)
		if runner:
			runner.final_boss_defeated.connect(HazardRank.on_boss_killed)
			# ボス・中ボスと戦っているあいだは、グレイズでイグナイトが溜まりにくい
			runner.boss_spawned.connect(func(enemy : Enemy, _name : String, _thresholds : Array[float]) -> void:
				_hazard_bosses.append(enemy))
	player.boost_changed.connect(_apply_level_stats)
	_apply_level_stats()

func _by_difficulty(values : Array):
	return values[clampi(int(difficulty), 0, values.size() - 1)]

func _at_level(values : Array, index : int):
	return values[clampi(index, 0, values.size() - 1)]

func _physics_process(delta : float) -> void:
	_RunState.tick(delta) # クリアタイム(ポーズ中は進まない)
	if player == null:
		return
	if RunConfig.has_assist(RunConfig.ASSIST_FULL_POWER):
		# アシスト(フルパワー): いつも POWER MAX・SPEED MAX
		if player.rate_boost < Player.BOOST_MAX or player.power_boost < Player.BOOST_MAX:
			player.rate_boost = Player.BOOST_MAX
			player.power_boost = Player.BOOST_MAX
			_apply_level_stats()
	# 発動の効果時間を数える。終わったら効果を止める
	if player.is_igniting and _ignite_time_left > 0.0:
		if _extended:
			_extended = false
			_apply_extension()
		_ignite_time_left -= delta
		if _ignite_time_left <= 0.0:
			player.set_igniting(false) # → _on_ignite_toggled(false) で効果が止まる
	if ui:
		ui.set_ignite_time(maxf(_ignite_time_left, 0.0) if player.is_igniting else 0.0, _ignite_total)
	# Lv1以上で、効果中でなければ、発動できる(Player が入力を受け付ける)
	player.ignite_available = ignite.level >= 1 and not player.is_igniting

# ---------------------------------------------------------------- グレイズ・被弾

## 黒い弾をグレイズしたときの、ゲージの溜まりの倍率
const BLACK_GRAZE_SCALE : float = 2.0

func _on_player_graze_hit(_bullet_position : Vector2, density : int) -> void:
	# イグナイトの効果中は、グレイズしてもゲージが増えない
	if player.is_igniting:
		return
	ignite.graze_gain_scale = _graze_scale_now()
	var black := BLACK_GRAZE_SCALE if player.last_graze_black else 1.0 # 黒い弾は、ゲージが早く溜まる
	ignite.add_graze(density)
	if black > 1.0:
		ignite.add_graze(density)
	# 機体によっては、グレイズで入るゲージが多い(BASTION の被弾後など)
	var gain := player.graze_gain_scale()
	if gain > 1.0:
		ignite.add_value((gain - 1.0) * (1.0 + density_bonus * maxi(density - 1, 0)) * ignite.graze_gain_scale * black)

## ANOTHER でボス・中ボスが生きているあいだのグレイズの溜まり方(1 より小さいほど、レベルを上げるのに多くのグレイズが要る)。ほかは 1
const HAZARD_BOSS_GRAZE_SCALE : float = 0.6
var _hazard_bosses : Array = []

func _graze_scale_now() -> float:
	if not HazardRank.active:
		# 作り直した HARD: イグナイトが主役なので、ゲージが溜まりやすい
		return DifficultyTuning.REVISED_HARD_GRAZE if DifficultyTuning.revised_hard() else 1.0
	_hazard_bosses = _hazard_bosses.filter(func(e) -> bool: return is_instance_valid(e) and not e._is_dead)
	return HAZARD_BOSS_GRAZE_SCALE if not _hazard_bosses.is_empty() else 1.0

## アシスト: 出撃の最初のステージで、子機フル・イグナイトゲージ MAX にする(二周目の引き継ぎより後に)
func _apply_start_assist() -> void:
	if player == null:
		return
	player.assist_max_shot = RunConfig.has_assist(RunConfig.ASSIST_FULL_POWER)
	if not RunConfig.assist_start_pending:
		return
	RunConfig.assist_start_pending = false
	if RunConfig.has_assist(RunConfig.ASSIST_OPTIONS):
		while player.add_option():
			pass
	if RunConfig.has_assist(RunConfig.ASSIST_IGNITE_MAX):
		ignite.add_value(ignite.max_value())

## 被弾: ゲージ(体力)が減る。0未満になったら死亡
func _on_player_damaged() -> void:
	if RunConfig.has_assist(RunConfig.ASSIST_INVINCIBLE):
		return # アシスト(無敵): 当たっても、ゲージは減らず、撃墜されない
	hit_count += 1
	RunConfig.loop_hits += 1
	Achievements.on_player_hit()
	player.reset_shot_power()
	var level_before := ignite.level
	var progress_before := ignite.ratio() # 被弾したときのレベル内の進捗(アイテムの量に使う)
	var dead := ignite.on_miss()
	if debug_ignite:
		print("[Ignite] 被弾 Lv%d → %s" % [level_before, "死亡" if dead else "Lv%d" % ignite.level])
	if score_system:
		score_system.on_player_hit(dead) # 被弾で倍率が下がる。撃墜なら倍率がなくなる
	if dead:
		death_count += 1
		RunConfig.loop_misses += 1
		if RunConfig.loop == 1:
			RunConfig.loop1_missed = true
		Achievements.on_player_died(get_tree())
		# 復活するまで(と、復活して少しのあいだ)、敵に撃たせない
		EnemyShooter.hold_fire(player.respawn_delay + respawn_ceasefire_time)
		player.die() # 発動中なら、効果も止まる
	else:
		_scatter_items(level_before, progress_before)

## 接触即死(ディザスター・Union・ヌクレオ本体への接触): ゲージ残量やイグナイト中に関係なく即撃破
func _on_player_lethal_damaged() -> void:
	if RunConfig.has_assist(RunConfig.ASSIST_INVINCIBLE):
		return
	hit_count += 1
	RunConfig.loop_hits += 1
	Achievements.on_player_hit()
	player.reset_shot_power()
	ignite.value = 0.0
	ignite.level = IgniteGauge.MIN_LEVEL
	ignite.level_changed.emit(ignite.level)
	ignite.progress_changed.emit(0.0)
	if score_system:
		score_system.on_player_hit(true)
	death_count += 1
	RunConfig.loop_misses += 1
	if RunConfig.loop == 1:
		RunConfig.loop1_missed = true
	EnemyShooter.hold_fire(player.respawn_delay + respawn_ceasefire_time)
	player.die()

## 被弾の位置から、ゲージの補給アイテムを散らばらせる。
## 量は「被弾したときの進捗 × hit_item_recover_rate」を、下がったあとのレベルの幅で換算したもの
func _scatter_items(level_before : int, progress_before : float) -> void:
	# 機体ごとの決まりがあれば、そちらを使う
	var min_level := player.hit_item_min_level_override if player.hit_item_min_level_override >= 0 else hit_item_min_level
	var recover_rate := player.hit_item_recover_override if player.hit_item_recover_override >= 0.0 else hit_item_recover_rate
	if level_before < min_level:
		return
	if progress_before <= 0.0 or progress_before <= hit_item_min_progress:
		return
	var recover := progress_before * recover_rate
	var span := ignite.threshold(mini(ignite.level + 1, IgniteGauge.MAX_LEVEL)) - ignite.threshold(ignite.level)
	var total := recover * span
	var count := clampi(ceili(recover / hit_item_progress_each - 0.0001), 1, maxi(hit_item_max_count, 1))
	if debug_ignite:
		print("[Ignite] 補給アイテム %d個 / 合計 %.1f (Lv%d の %.0f%%)" % [count, total, ignite.level, recover * 100.0])
	for i in count:
		var item := hit_item_scene.instantiate() as IgniteItem if hit_item_scene else IgniteItem.new()
		var angle := TAU * (float(i) + randf() * 0.6) / count
		item.setup(player, total / count, Vector2.from_angle(angle) * randf_range(160.0, 340.0))
		item.collected.connect(ignite.add_value)
		get_tree().current_scene.add_child(item)
		item.global_position = player.global_position

## 空でなければ、残機が尽きたときに、ゲームオーバーの画面の代わりに、これを呼ぶ(裏ボス戦で負けたら A エンドで終えるなど)
var game_over_handler : Callable

## 残機が尽きた: ゲームオーバーの画面を出す
func _on_game_over() -> void:
	if game_over_handler.is_valid():
		var handler := game_over_handler
		game_over_handler = Callable()
		handler.call()
		return
	# スコアボードに記録する(コンティニューしたあとのゲームオーバーは記録しない。Slow Mode で遊んだときも記録しない)
	if RunConfig.continues_used == 0:
		ScoreBoard.finish_run(get_tree(), ScoreBoard.FAILED)
	if game_over_scene == null:
		return
	var screen := game_over_scene.instantiate() as GameOverScreen
	add_child(screen)
	screen.play(score_system.score if score_system else score, int(difficulty))

## 復活: ゲージは開始レベルに戻る(アシスト IGNITE MAX なら MAX に、子機フルなら子機も最大に戻す)
func _on_player_respawned() -> void:
	_respawning = true # 開始のレベルに戻るときは、LEVEL UP を出さない
	ignite.reset_to_start()
	if RunConfig.has_assist(RunConfig.ASSIST_IGNITE_MAX):
		ignite.add_value(ignite.max_value())
	_respawning = false
	if RunConfig.has_assist(RunConfig.ASSIST_OPTIONS) and is_instance_valid(player):
		while player.add_option():
			pass
	# 復活の瞬間に残っている敵弾を消して、しばらく撃たせない
	get_tree().call_group("enemy_bullet", "queue_free")
	BulletServerHost.clear_in(get_tree())
	EnemyShooter.hold_fire(respawn_ceasefire_time)

## イグナイトのレベル(体力)が to_level より低ければ、to_level まで戻す(回復アイテム)。戻したら true
func refill_ignite(to_level : int) -> bool:
	to_level = clampi(to_level, IgniteGauge.MIN_LEVEL, IgniteGauge.MAX_LEVEL)
	if ignite.level >= to_level:
		return false
	ignite.value = ignite.threshold(to_level)
	ignite._update()
	return true

## イグナイトの Lv を 1 上げる(最大なら、ゲージを満タンにする)
func raise_ignite_level() -> void:
	var to_level := mini(ignite.level + 1, IgniteGauge.MAX_LEVEL)
	ignite.value = maxf(ignite.value, ignite.threshold(to_level))
	ignite._update()

func _on_level_changed(level : int) -> void:
	_apply_level_stats()
	Achievements.on_ignite_level(level)
	# レベルが上がったら、自機の後ろに「LEVEL UP!!!」を出す(下がったときは出さない)
	# 最大(Lv5)になったときは「LEVEL MAX」。復活でレベルが戻ったときは出さない
	if level > _shown_level and not _respawning and is_instance_valid(player) and player.visible:
		var texture : Texture2D = load(LevelUpPopup.LEVEL_MAX_PATH) if level >= IgniteGauge.MAX_LEVEL else null
		LevelUpPopup.show_image(get_tree(), player.global_position, texture)
		_play_ignite_sound(IGNITE_LEVEL_UP_SOUND, 0.94 + 0.04 * level, -4.0 + 1.0 * level) # レベルが上がるほど少し高く・大きく
	_shown_level = level

## レベルに応じて、移動速度とショットの威力を変える
func _apply_level_stats() -> void:
	if player == null:
		return
	var stat_level := IgniteGauge.MAX_LEVEL if RunConfig.has_assist(RunConfig.ASSIST_FULL_POWER) else ignite.level # フルパワー: いつも Lv5 の強さ
	player.level_move_scale = _at_level(move_speed_scales, stat_level) if player.use_level_scales else 1.0
	player.level_power_scale = (_at_level(shot_power_scales, mini(stat_level, player.power_level_cap)) if player.use_level_scales else 1.0) * player.boost_power_scale()
	player.shot_look_level = mini(ignite.level, player.power_level_cap) # ショットの見た目(Lv1〜5)。VESPA・BASTION は威力もこのレベル

# ---------------------------------------------------------------- イグナイト

var _ignite_sound_node : AudioStreamPlayer

## イグナイトの効果音を鳴らす(SoundManager で、重なっても途切れないように)
func _play_ignite_sound(stream : AudioStream, pitch : float, volume_db : float) -> void:
	if _ignite_sound_node == null:
		_ignite_sound_node = AudioStreamPlayer.new()
		add_child(_ignite_sound_node)
	_ignite_sound_node.stream = stream
	_ignite_sound_node.volume_db = volume_db
	SoundManager.play(_ignite_sound_node, pitch)

## 発動の要求。単押し(full=false)は1レベル、長押し(full=true)は全レベルを消費する
func _on_ignite_requested(full : bool) -> void:
	if player.ignite_blocked():
		return # 演出中は使えない
	# 発動できてもできなくても、先に C++ の弾をノードの弾にする(できなければ0.5秒後に戻る。発動すればずっとノードの弾)
	var bullet_host := BulletServerHost.find(get_tree())
	if bullet_host:
		bullet_host.set_nodes_only(true)
		bullet_host.set_nodes_only(false)
	if player.is_igniting or ignite.level < 1:
		if debug_ignite:
			print("[Ignite] 発動できません: 発動中=%s / レベル=%d" % [player.is_igniting, ignite.level])
		return
	var before := ignite.value
	var just_ignite := _has_just_ignite_bullet()
	var used := ignite.consume_levels(ignite.level if full else 1)
	if used <= 0:
		return
	last_ignite_used_levels = used
	var spent := maxf(before - ignite.value, 0.0)
	_refund_left = spent * refund_max_ratio
	_total_left = spent * refund_total_ratio
	_kill_item_amount = spent * kill_item_ratio
	HazardRank.on_ignite(full)
	if full and used >= IgniteGauge.MAX_LEVEL:
		full_use_count += 1
		RunConfig.loop_full_uses += 1
	player.ignite_shot_level = mini(used, player.power_level_cap) if full else 0
	_max_levels = used if full else 0 # 長押し(全レベル)は MAXイグナイト
	_start_ignite_effect(used, just_ignite)
	# Lv5 のイグナイト(全部使った)で、ショットが1段階強くなる(被弾すると失う)
	if used >= IgniteGauge.MAX_LEVEL:
		player.power_up_shot(true)

## ステージの最後のボスを倒した瞬間のゲージ(リザルトの GAUGE に使う)。まだ倒していなければ -1
var boss_kill_gauge : float = -1.0

## ボスを倒した瞬間の、ゲージのレベル(+ 進捗)を覚える。
## MAXイグナイトを撃っている最中に倒したなら、そのMAXイグナイトのレベル(Lv5 で撃っていたら Lv5)にする
func _record_boss_kill_gauge() -> void:
	var gauge := minf(float(ignite.level) + ignite.ratio(), float(IgniteGauge.MAX_LEVEL))
	if is_instance_valid(player) and player.is_igniting and _max_levels > 0:
		gauge = maxf(gauge, float(mini(_max_levels, IgniteGauge.MAX_LEVEL)))
	boss_kill_gauge = gauge

## リザルトの GAUGE: ボスを倒した瞬間の値。ボスのいないステージでは、クリアした時の値
func result_gauge() -> float:
	if boss_kill_gauge >= 0.0:
		return boss_kill_gauge
	return minf(float(ignite.level) + ignite.ratio(), float(IgniteGauge.MAX_LEVEL))

## 演出に入った: これ以降、イグナイトを使えない(溜めている途中なら取り消す)
func _lock_ignite() -> void:
	if is_instance_valid(player):
		player.ignite_locked = true
		player._cancel_ignite_hold()

## カウンター型(VESPA)のカウンターが決まった: ゲージを使わずに Lv1 のイグナイトを出す(発動中なら、そのまま)
func _on_counter_requested() -> void:
	if player.ignite_blocked():
		return
	if player.is_igniting:
		return
	last_ignite_used_levels = 0
	_max_levels = 0
	_start_ignite_effect(1)

## ジャストイグナイト判定半径(px): 敵弾がこの距離以内のギリギリで発動すると高倍率アイテム化
const JUST_IGNITE_RADIUS : float = 34.0
const JUST_IGNITE_SOUND := preload("res://Assets/Sounds/Ignite/AS_1522323_ジッポライターを開ける.mp3")

func _has_just_ignite_bullet() -> bool:
	if player == null or not is_instance_valid(player) or not player._is_alive:
		return false
	var center := player.global_position
	var r2 := JUST_IGNITE_RADIUS * JUST_IGNITE_RADIUS
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		if not is_instance_valid(node):
			continue
		var b := node as EnemyBullet
		if b != null and b.is_normal() and center.distance_squared_to(b.global_position) <= r2:
			return true
	for at in BulletServerHost.positions_in(get_tree()):
		if center.distance_squared_to(at) <= r2:
			return true
	return false

func _start_ignite_effect(levels : int, just_ignite : bool = false) -> void:
	# MAXイグナイト: 範囲は Lv4 より大きくしない(Lv5 は、画面全体ではなく Lv4 と同じ)
	var range_level := mini(levels, MAX_IGNITE_RANGE_LEVEL) if _max_levels > 0 else levels
	var max_radius : float = _at_level(burn_max_radius, range_level - 1)
	if max_radius <= 0.0:
		max_radius = CameraView.visible_rect(self).size.length() # 画面(Camera2D に映っている範囲)全体を覆う半径
	var final_radius : float = _at_level(burn_final_radius, range_level - 1)
	if final_radius <= 0.0:
		final_radius = max_radius * 0.5
	var duration : float = _at_level(player.ignite_durations_override if not player.ignite_durations_override.is_empty() else ignite_durations, levels - 1)
	if _max_levels > 0:
		duration = levels * MAX_IGNITE_SECONDS_PER_LEVEL * player.max_ignite_time_scale # MAXイグナイト: 使ったレベル 1 につき 1 秒
	if debug_ignite:
		print("[Ignite] 発動 %dレベル消費 → 残りLv%d / 範囲%.0f→%.0f / %.1f秒" % [
			levels, ignite.level, max_radius, final_radius, duration])

	_ignite_time_left = duration
	_ignite_total = duration
	_extend_left = duration * burn_extend_max_ratio
	if _max_levels > 0:
		_extend_left = 0.0 # MAXイグナイトは、弾を焼いても延びない(決まった時間、ずっとイグナイト)
	_extended = false
	ignite_level_in_use = levels
	ignite_activation_count += 1
	# 発動の音: 単押しは軽く高め、レベルが大きいほど低く太く。MAXイグナイトは一番低く大きく
	if _max_levels > 0:
		_play_ignite_sound(IGNITE_USE_SOUND, 0.8, 3.0)
	else:
		_play_ignite_sound(IGNITE_USE_SOUND, 1.12 - 0.05 * levels, -3.0 + 1.0 * levels)
	TutorialProgress.mark_ignite_used()
	if score_system:
		score_system.begin_burn() # 焼いた弾の数を、0 から数え直す
		score_system.burn_item_scale = first_ignite_item_scale if ignite_activation_count == 1 else 1
		if just_ignite:
			score_system.just_ignite_active = true
			_play_ignite_sound(JUST_IGNITE_SOUND, 1.15, -5.0)
			FloatingText.spawn(get_tree(), player.global_position + Vector2(0, -34), "JUST IGNITE! x2.5", Color(1.0, 0.92, 0.42), 14)
	EnemyBullet.set_chain_allowed(false) # 連鎖はなし(鏡で返した向きを、そのまま読めるように)
	player.set_igniting(true)
	player.set_max_ignite(_max_levels if player.is_igniting else 0)
	if player.has_method("start_sonar"):
		# COMPASS:32: イグナイトの代わりにソナー(単押し)・弾のバリア(長押し)。弾は焼かない
		player.call("start_sonar", levels, duration, _max_levels > 0)
		return
	if player.ignite_aura:
		player.ignite_aura.apply_level(levels, max_radius, final_radius, duration, _at_level(burn_slow_radius, range_level - 1))
	if _screen_effect:
		_screen_effect.start(player.global_position, max_radius, duration)

## 効果の開始・終了。終了(時間切れ、または死亡)で、焼却範囲とフレアを止める
func _on_ignite_toggled(on : bool) -> void:
	if on:
		_ignite_engaged = false
		RunConfig.stage_ignite_used = true # このステージは、ショットだけのクリアにならない
		Achievements.on_ignite_started()
		return
	var was_engaged := _ignite_engaged
	_ignite_engaged = false
	_ignite_time_left = 0.0
	_extend_left = 0.0
	ignite_level_in_use = 0
	_refund_left = 0.0
	_max_levels = 0
	player.set_max_ignite(0)
	player.ignite_shot_level = 0
	if score_system:
		score_system.end_burn() # 「238 BURN!」の表示を締める
	EnemyBullet.set_chain_allowed(false)
	if player.ignite_aura:
		player.ignite_aura.stop()
	if _screen_effect:
		_screen_effect.stop()
	if player._is_alive:
		player.start_invincibility(post_ignite_invincible_time) # 終わった直後に、弾に当たらないように
		if was_engaged and ignite.level == IgniteGauge.MIN_LEVEL and not HazardRank.active:
			ignite.ensure_ember_floor(float(_by_difficulty(lv0_ember_floor_ratios))) # 積極イグナイト後の種火保証
	if debug_ignite:
		print("[Ignite] 終了")

## イグナイトの払い戻し: ゲージを amount だけ戻す(この発動で戻せる残りの分まで。ANOTHER のボス戦やラスボス後半などで制限があるときは下げる)
func refund_ignite(amount : float) -> void:
	if _refund_left <= 0.0 or ignite == null:
		return
	var boss_scale := _boss_ignite_refund_scale()
	var add := minf(minf(amount * ignite.graze_gain_scale * boss_scale, _refund_left), _total_left)
	_refund_left -= add
	_total_left -= add
	ignite.add_value(add)

func _boss_ignite_refund_scale() -> float:
	var scale := 1.0
	for node in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(node) and node.has_meta(&"ignite_refund_scale"):
			scale = minf(scale, float(node.get_meta(&"ignite_refund_scale", 1.0)))
	return scale

## イグナイトで敵を倒した: 回復アイテムを1個落とす(戻る量の合計が上限に届いたら、もう出ない)
func drop_ignite_reward(enemy : Enemy) -> void:
	if ignite == null or player == null or _total_left <= 0.01:
		return
	var amount := minf(_kill_item_amount * ignite.graze_gain_scale, _total_left)
	if amount <= 0.0:
		return
	_total_left -= amount # 落とした時点で、上限から引く
	var item := hit_item_scene.instantiate() as IgniteItem if hit_item_scene else IgniteItem.new()
	item.setup(player, amount, Vector2.from_angle(randf() * TAU) * randf_range(60.0, 140.0))
	item.collected.connect(ignite.add_value)
	var at := enemy.global_position
	var scene := get_tree().current_scene
	scene.add_child.call_deferred(item) # 当たり判定の処理の途中で呼ばれる
	item.set_deferred(&"global_position", at)

## イグナイト中に雑魚・小ボスを倒すと、その敵が撃った弾が、敵に近いものから順に燃えてスコアアイテムになる。
## アイテムの価値は、MAXイグナイトなら使ったレベル、ふつうのイグナイトなら Lv1 の分。ゲージは戻らない
const CANCEL_WAVE_SPEED : float = 900.0 # 波が広がる速さ(px/秒)
const CANCEL_WAVE_MAX : float = 0.25 # いちばん遠い弾でも、この秒数で変わる

func cancel_bullets_of(enemy : Enemy) -> void:
	if score_system == null or ignite_level_in_use <= 0:
		return
	var id := enemy.get_instance_id()
	var from := enemy.global_position
	var level := _max_levels if _max_levels > 0 else 1
	BulletServerHost.hatch_all_in(get_tree()) # C++ の弾も、撃った敵がわかるまま、ノードの弾にして焼く
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or bullet.source_id != id or not bullet.is_normal():
			continue
		var wait := minf(bullet.global_position.distance_to(from) / CANCEL_WAVE_SPEED, CANCEL_WAVE_MAX)
		var ref : WeakRef = weakref(bullet)
		# 物理フレームで数える列に入れる(ポーズで止まり、リプレイでも同じになる)
		DelayedFireQueue.add(get_tree(), wait, func() -> void:
			var b : EnemyBullet = ref.get_ref()
			if b == null or not b.is_inside_tree():
				return
			var at := b.global_position
			if b.burn() and score_system:
				score_system.spawn_burn_item(at, level))

## 焼いた弾は、その場でスコアアイテムになる(点数は ScoreSystem が決める)。
## 発動中なら、焼いた分だけ効果の残り時間が延びる(イグナイトの消費が遅くなる)
func _on_bullet_burned(bullet_position : Vector2) -> void:
	if score_system:
		score_system.spawn_burn_item(bullet_position, ignite_level_in_use)
	if player.is_igniting:
		_ignite_engaged = true
		refund_ignite(refund_per_burn) # 焼くと、ゲージが少し戻る
	if player.is_igniting and _extend_left > 0.0 and player.burn_extends_ignite:
		var add := minf(burn_extend_time, _extend_left)
		_extend_left -= add
		_ignite_time_left += add
		_ignite_total += add
		_extended = true

## 延びた残り時間に、画面のふちの光とオーラの点滅(終わり際の合図)を合わせ直す
func _apply_extension() -> void:
	if _screen_effect:
		_screen_effect.extend_to(_ignite_time_left)
	if player.ignite_aura and player.ignite_aura.visual:
		player.ignite_aura.visual.reschedule_blink(_ignite_time_left)

## 点数を足す(倍率なし)
func add_score(amount : int) -> void:
	if score_system:
		score_system.add_points(amount)

func _on_score_changed(value : int) -> void:
	score = value
	score_changed.emit(score)

# ---------------------------------------------------------------- ストーリー連動

## ゲージを消費している状態か(発動の効果中)。炎弾・とどめの判定に使う
func is_consuming() -> bool:
	return player != null and player.is_igniting

## 点火の使用回数(Lv5を長押しで全消費した回数)
func ignite_use_count() -> int:
	return full_use_count

## とどめの瞬間のステートがイグナイトか。ボスを倒した瞬間に呼ぶ
func is_finisher_state() -> bool:
	return is_consuming()

## エンドBの条件のうち、満たしているもの(①全開放の回数 ②被弾数 ③一周目ノーミス ④ショットだけのステージ ⑤隠しステージ)
func end_b_condition_flags() -> Array[bool]:
	return [
		RunConfig.loop_full_uses >= end_b_use_count_required,
		RunConfig.loop_hits <= end_b_max_hits,
		not RunConfig.loop1_missed,
		RunConfig.shot_only_stage_count() >= END_B_SHOT_ONLY_STAGES, # 最終面も、ここまでイグナイトを使っていなければ数える
		RunConfig.secret_stage_passed,
		RunConfig.loop_ignite_boss_kills >= END_B_IGNITE_BOSS_KILLS,
		not RunConfig.retry_used,
	]

## 最終兵器を倒した瞬間に呼ぶ。エンドBの条件(難易度・イグナイトでのボス撃破・選択条件)を満たすか
func end_b_conditions_met() -> bool:
	_count_dead_bosses() # 倒したばかりのラスボスも、ここで数える
	# 裏ボス Union は、二周目(Another Round)だけに出る。一周目は、条件を満たしても A エンド
	# ポーズの RETRY を使った出撃・アシスト(二周目からスタートのほか)を使った出撃は、隠しボスへ進めない
	return RunConfig.loop >= 2 \
		and not RunConfig.retry_used \
		and not RunConfig.assisted() \
		and DifficultyTuning.chosen() >= 2 \
		and not end_b_condition_flags().has(false)

# ---------------------------------------------------------------- エンドBの記録

## 出てきた中ボス・ボス(イグナイトで倒したかを数える)
var _tracked_bosses : Array[Enemy] = []

func _track_boss(enemy : Enemy) -> void:
	if enemy == null or _tracked_bosses.has(enemy):
		return
	_tracked_bosses.append(enemy)
	enemy.died.connect(func(_e : Enemy) -> void: _count_boss_kill(enemy))

## 倒されている中ボス・ボスのうち、まだ数えていないものを数える
func _count_dead_bosses() -> void:
	for enemy in _tracked_bosses:
		if is_instance_valid(enemy) and enemy._is_dead:
			_count_boss_kill(enemy)

func _count_boss_kill(enemy : Enemy) -> void:
	if not is_instance_valid(enemy) or enemy.has_meta(&"end_b_counted"):
		return
	enemy.set_meta(&"end_b_counted", true)
	if _killed_by_ignite(enemy):
		RunConfig.loop_ignite_boss_kills += 1

## イグナイトで倒したか: 発動中に倒した、または、とどめが返した弾(イグナイトの反射弾)
func _killed_by_ignite(enemy : Enemy) -> bool:
	if is_finisher_state():
		return true
	var last : Hurtbox = null
	for node in enemy.find_children("*", "", true, false):
		if node is Hurtbox and (last == null or node.last_hit_msec > last.last_hit_msec):
			last = node
	return last != null and is_instance_valid(last.last_hitbox) and last.last_hitbox is EnemyBullet \
		and last.last_hitbox.damage_source_type == Hitbox.DamageSourceType.Player

## 二周目の目印: 画面の左上(残機の下)に「2nd:難易度」と出す
func _show_loop_mark() -> void:
	if RunConfig.loop < 2:
		return
	var names := ["EASY", "NORMAL", "HARD", "ANOTHER"]
	var chosen := RunConfig.difficulty if RunConfig.has_selection else int(difficulty)
	var layer := CanvasLayer.new()
	layer.layer = 10
	var label := Label.new()
	label.text = "%s:%s" % [_ordinal(RunConfig.loop), names[clampi(chosen, 0, names.size() - 1)]]
	label.position = Vector2(6.0, 74.0) if GameSettings.ui_style == GameSettings.UiStyle.OLD else Vector2(6.0, 118.0) # 新しい配置は、クリスタル(縦に3つ。ボスのゲージで下がる分も)の下
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.22))
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.0))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label)
	add_child(layer)

func _ordinal(n : int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
	return "%dth" % n
