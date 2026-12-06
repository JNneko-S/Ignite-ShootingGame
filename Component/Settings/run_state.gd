extends RefCounted
class_name RunState
const _PracticeRun := preload("res://Component/Practice/practice_run.gd")
## シーンを切り替えても残る「共有の状態」(static)を、まとめて戻す場所。
## 状態を足したら、ここの戻す処理にも足す(戻し忘れると、前のプレイ・前のステージの状態が次に残る不具合になる)。
##   begin_run()   … 出撃したとき(機体選択から)。一回のプレイの状態を、全部まっさらにする
##   begin_stage() … ステージのシーンが始まるとき(GameManager)。ステージをまたいで残ると困るものを戻す
##   to_title()    … タイトルに戻ったとき。二周目へ入る途中でなければ、引き継ぎなどを捨てる
## クリアタイムの時計(プレイしている時間)も、ここで持つ。

## 一回のプレイの、プレイしている時間(秒。ポーズ中は進まない)と、今のステージの時間(秒)
static var run_clock : float = 0.0
static var stage_clock : float = 0.0

## コンティニューで始め直す場所(StageData の Continue Checkpoint Tag の待機を越えたところ)。
## checkpoint_scene が空なら、記録はない(ステージの最初から)
static var checkpoint_scene : String = ""
static var checkpoint_time : float = 0.0
## コンティニューで、記録したところから始め直しているところか(StageRunner が使ったら false に戻す)
static var checkpoint_restart : bool = false

## 記録したところを捨てる(ステージをクリアしたとき・出撃し直したとき・タイトルに戻ったとき)
static func clear_checkpoint() -> void:
	checkpoint_scene = ""
	checkpoint_time = 0.0
	checkpoint_restart = false

static func begin_run() -> void:
	RunConfig.loop = 1
	RunConfig.continues_used = 0
	RunConfig.retry_used = false
	RunConfig.ignite_counter_kills = 0
	RunConfig.reset_loop_stats(true)
	Achievements.reset_run()
	RunConfig.consecutive_game_overs = 0
	HazardRank.reset_run()
	ScoreBoard.begin_run()
	_clear_carry()
	clear_checkpoint()
	_PracticeRun.abort()
	TitleScreen.another_round_pending = false
	run_clock = 0.0
	stage_clock = 0.0

## 機体選択の画面から出撃したとき(リプレイの再生も、同じ状態から始める)。難易度と機体を決めて、一回のプレイの状態をまっさらにする
static func begin_sortie(difficulty : int, ship : ShipData, legacy : bool = false, assist : int = 0) -> void:
	RunConfig.has_selection = true
	RunConfig.legacy_difficulty = legacy and difficulty < RunConfig.ANOTHER
	begin_run()
	RunConfig.consecutive_game_overs = 0
	RunConfig.loop = 1 # 出撃し直したら、一周目から
	RunConfig.hidden_boss_defeated = false
	RunConfig.shot_damage_used = false
	RunConfig.continues_used = 0
	RunConfig.retry_used = false
	RunConfig.ignite_counter_kills = 0
	RunConfig.difficulty = difficulty
	HazardRank.reset_run() # ANOTHER のランクは、出撃するたびに 0 から
	ScoreBoard.begin_run() # スコアボードの記録(被弾数など)も 0 から
	RunConfig.ship = ship
	RunConfig.assist = assist
	RunConfig.assist_start_pending = (assist & (RunConfig.ASSIST_OPTIONS | RunConfig.ASSIST_IGNITE_MAX)) != 0
	if assist & RunConfig.ASSIST_LOOP2:
		RunConfig.loop = 2 # 二周目からスタート(一周目は遊んでいないので、二周目へ進む合図はない)
		if difficulty == RunConfig.ANOTHER:
			HazardRank.start_black_loop() # ANOTHER の二周目は BLACK ANOTHER
	StageIntro.skip_next = false
	BastionPlayer._last_blast_msec = 0 # GameClock は出撃ごとに同じ値から数え直すので、前のプレイの値を残さない

static func begin_stage() -> void:
	EnemyShooter.release_fire() # 前のステージの「全員撃つな」を残さない
	StageIntro.hold_scroll = false # チュートリアルの途中でやめたときの「背景を止める」を残さない
	HitStop.reset()
	Engine.time_scale = 1.0
	DifficultyTuning._cache.clear()
	DifficultyTuning.hard_plus = false
	DifficultyTuning.revised = false # GameManager が決め直す
	DifficultyTuning.finale = false
	DifficultyTuning.zako_interval_scale = 1.0
	EnemyBullet.set_chain_allowed(false)
	BossDiveState._diving.clear()
	CrossFireState._firing.clear()
	ItemDrop.enabled = true
	stage_clock = 0.0
	RunConfig.stage_shot_damage_used = false
	RunConfig.stage_ignite_used = false
	RunConfig.stage_shot_only_counted = false

static func to_title() -> void:
	clear_checkpoint()
	_PracticeRun.abort() # プラクティスを途中でやめた
	if TitleScreen.another_round_pending:
		return # 二周目へ入る途中: 引き継ぎは、まだ使う
	_clear_carry()
	RunConfig.assist = 0 # アシストの効き目は、出撃のあいだだけ(選んだもの assist_choice は残す)
	EnemyShooter.release_fire()
	HitStop.reset()
	Engine.time_scale = 1.0

static func _clear_carry() -> void:
	StageCarry.pending = false
	StageCarry.arriving = false
	StageCarry.through_clouds = false

## プレイしている時間を進める(GameManager が、ポーズしていないあいだ毎フレーム呼ぶ)
static func tick(delta : float) -> void:
	run_clock += delta
	stage_clock += delta

## 秒を「分:秒.百分の一」の文字にする
static func format_time(seconds : float) -> String:
	var total := maxf(seconds, 0.0)
	var m := int(total / 60.0)
	var s := fmod(total, 60.0)
	return "%d:%05.2f" % [m, s]
