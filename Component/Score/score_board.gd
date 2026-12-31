extends RefCounted
class_name ScoreBoard
const _RunState := preload("res://Component/Settings/run_state.gd")
const _PracticeRun := preload("res://Component/Practice/practice_run.gd")
const _Rating := preload("res://Component/Practice/practice_rating.gd")
## スコアボード(過去 MAX_ENTRIES 回のプレイの記録)。user://scores.cfg に保存する。シーンを切り替えても残る(static)。
##
## 記録するとき:
##   ・ゲームオーバーになったとき(GameManager)
##   ・最後のステージをクリアしたとき(StageTransition の Next Stage が空のとき)
## 出撃(機体選択)で begin_run()、次のステージへ移るとき(StageCarry.save)に carry_stage() を呼んで、
## ステージをまたいだ被弾数・イグナイト(ボム)の回数・撃破数を足していく。
## Slow Mode(処理落ち)をオンにして遊んだプレイは、記録しない。
##
## レート(0〜100 点と、S / A / B / C / D):
##   スコア        : RATE_SCORE_WEIGHT 点(RATE_SCORE_TARGET で満点)
##   撃破数        : RATE_KILL_WEIGHT 点(RATE_KILL_TARGET で満点)
##   被弾数        : RATE_HIT_WEIGHT 点(0 回で満点。1 回ごとに RATE_HIT_PENALTY 点ずつ減る)
##   ボム使用数    : RATE_BOMB_WEIGHT 点(0 回で満点。1 回ごとに RATE_BOMB_PENALTY 点ずつ減る)
## この点数は「プレイの評価」(S〜D)に使う(実績や ANOTHER の解禁の条件)。スコアはレートには使わない。
##
## 技術点(0〜100。ステージごとに出す。ステージクリアのボーナスと同じ、プレイの腕前だけを見る):
##   ノーミス      : SKILL_MISS_WEIGHT 点(ミス 1 回ごとに SKILL_MISS_PENALTY 点ずつ減る)
##   ノーダメージ  : SKILL_HIT_WEIGHT 点(被弾 1 回ごとに、難易度ごとの SKILL_HIT_PENALTY 点ずつ減る)
##   グレイズ      : SKILL_GRAZE_WEIGHT 点(難易度ごとの SKILL_GRAZE_TARGET 回で満点)
##   イグナイト    : SKILL_IGNITE_WEIGHT 点(使うほど増える。難易度ごとの SKILL_IGNITE_HALF 回で半分、そのあとも少しずつ増える)
## ステージのランク(S〜D)は、そのステージの技術点を、難易度ごとの境目(GRADE_LINES)で分ける。EASY は甘め
## (被弾 3 回以内で、イグナイトを少し使えば S)。
## プレイ全体の技術点は、遊んだステージの技術点の平均。全体のランク(スコアボードの評価)もこれで決める。
## プレイのレート(0〜16。プラクティスのレートと同じ基準・同じ色の段階):
##   どこまで進んだか(難易度・周回・到達ステージ。クリアすると +PLAY_CLEAR_BONUS)× 全体の技術点の倍率(PLAY_PERF_MIN〜1)
##   2nd ANOTHER(BLACK ANOTHER)を全部クリアして満点なら 16
## ゲームレート: 直近 GAME_RATE_SLOTS 回(RECENT)と、スコアの上位 GAME_RATE_SLOTS 回(HIGH SCORE)のプレイのレートの平均。
##   ふつうは下がらない(上がったときだけ更新)。オプションの RATE DOWN をオンにすると、
##   RECENT のうち RATE_DOWN_COUNT 回以上が、今のゲームレートより低かったとき、下がる

const PATH : String = "user://scores.cfg"
const MAX_ENTRIES : int = 20
const DIFFICULTY_NAMES : Array[String] = ["EASY", "NORMAL", "HARD", "ANOTHER"]

const RATE_SCORE_TARGET : float = 30000000.0
const RATE_SCORE_WEIGHT : float = 50.0
const RATE_KILL_TARGET : float = 1500.0
const RATE_KILL_WEIGHT : float = 20.0
const RATE_HIT_WEIGHT : float = 20.0
const RATE_HIT_PENALTY : float = 4.0
const RATE_BOMB_WEIGHT : float = 10.0
const RATE_BOMB_PENALTY : float = 0.5
## 難易度ごとの、レートの倍率(EASY, NORMAL, HARD, ANOTHER)
const RATE_DIFFICULTY_SCALES : Array[float] = [0.8, 1.0, 1.1, 1.2]
## プレイのレート: 到達ステージ1つごとに足す量と、クリアしたときに足す量。評価の点数が 0 のときの倍率
const PLAY_STAGE_STEP : float = 0.5
const PLAY_CLEAR_BONUS : float = 3.0
const PLAY_PERF_MIN : float = 0.55
## 技術点の配分
const SKILL_MISS_WEIGHT : float = 35.0
const SKILL_MISS_PENALTY : float = 12.0
const SKILL_HIT_WEIGHT : float = 25.0
const SKILL_GRAZE_WEIGHT : float = 25.0
const SKILL_IGNITE_WEIGHT : float = 15.0
## 難易度(EASY, NORMAL, HARD, ANOTHER)ごとの: 被弾 1 回の減点 / グレイズの満点の回数 / イグナイトで半分の点になる回数
const SKILL_HIT_PENALTY : Array[float] = [3.0, 5.0, 5.0, 5.0]
const SKILL_GRAZE_TARGET : Array[float] = [120.0, 250.0, 400.0, 500.0]
const SKILL_IGNITE_HALF : Array[float] = [1.0, 1.5, 2.0, 2.5]
## 難易度ごとの、ランクの境目(この点数以上で S, A, B, C。届かなければ D)
const GRADE_LINES : Array = [[70.0, 55.0, 40.0, 25.0], [85.0, 70.0, 55.0, 35.0], [88.0, 72.0, 57.0, 38.0], [90.0, 75.0, 60.0, 40.0]]
const GRADE_NAMES : Array[String] = ["S", "A", "B", "C"]
## ゲームレートに使う、RECENT と HIGH SCORE の枠の数
const GAME_RATE_SLOTS : int = 15
## RECENT のうち、この数が今のゲームレートより低いと、ゲームレートが下がる(オプションの RATE DOWN がオンのとき)
const RATE_DOWN_COUNT : int = 5
## この点数以上で、その評価(S, A, B, C。届かなければ D)
const GRADES : Array = [["S", 90.0], ["A", 75.0], ["B", 60.0], ["C", 40.0]]

## ゲームレートが上がった記録 [前, 後](タイトル画面が、段階が上がっていれば RateTierUp を見せて空にする)
static var pending_rate_change : Array = []

## 前のステージまでに足した数
static var carried_hits : int = 0
static var carried_bombs : int = 0
static var carried_kills : int = 0
static var carried_misses : int = 0
static var carried_grazes : int = 0
## クリアしたステージごとの数({misses, hits, grazes, ignites})。プレイ全体のランクを出すのに使う
static var carried_stages : Array = []
## このプレイ中に Slow Mode(処理落ち)が効いたか
static var slow_used : bool = false

## 新しいプレイを始める(出撃したとき)
static func begin_run() -> void:
	carried_hits = 0
	carried_bombs = 0
	carried_kills = 0
	carried_misses = 0
	carried_grazes = 0
	carried_stages = []
	slow_used = false

## 次のステージへ移るとき: 今のステージの数を足しておく
static func carry_stage(tree : SceneTree) -> void:
	var stats := _stage_stats(tree)
	carried_hits += stats["hits"]
	carried_bombs += stats["bombs"]
	carried_kills += stats["kills"]
	carried_misses += stats["misses"]
	carried_grazes += stats["grazes"]
	carried_stages.append(_stage_record(stats))

## 記録の結果の種類(スコアボードに出す)
const FAILED : String = "FAILED"
const CLEAR : String = "CLEAR"
const ALL_CLEAR : String = "ALL CLEAR"

## プレイが終わった: result(FAILED / CLEAR / ALL CLEAR)で記録して、次のプレイの準備をする。記録したら true
static func finish_run(tree : SceneTree, result : String) -> bool:
	var saved := false
	if not slow_used and not GameSettings.slow_mode and not DebugTools.used and not _PracticeRun.active: # デバッグ機能を使ったプレイ・プラクティスは記録しない
		var stats := _stage_stats(tree)
		var entry := {
			"time": Time.get_unix_time_from_system(),
			"date": Time.get_datetime_string_from_system(false, true),
			"score": stats["score"],
			"hits": carried_hits + stats["hits"],
			"bombs": carried_bombs + stats["bombs"],
			"kills": carried_kills + stats["kills"],
			"misses": carried_misses + stats["misses"],
			"grazes": carried_grazes + stats["grazes"],
			"difficulty": stats["difficulty"],
			"legacy": RunConfig.legacy_difficulty and RunConfig.has_selection, # 旧難易度(↑↑↓↓←→←→BA)で遊んだ記録。OLD-E などと出す
			"assist": RunConfig.assisted(), # アシスト(子機フル・ゲージ MAX・無敵・フルパワー)を使った記録。ASSIST CLEAR と出し、レートに数えない
			"ship": RunConfig.ship.ship_name if RunConfig.ship else "---",
			"stage": _stage_name(tree),
			"cleared": result != FAILED,
			"result": result,
			"loop": RunConfig.loop,
			"play_time": _RunState.run_clock, # クリアタイム(出撃してからの、プレイしている時間の合計。秒)
			"stages": carried_stages + [_stage_record(stats)], # ステージごとの数(全体のランク)
		}
		record(entry)
		Achievements.on_run_recorded(entry) # RATE A の回数と、ANOTHER の解禁
		saved = true
	begin_run()
	return saved

static func _stage_stats(tree : SceneTree) -> Dictionary:
	var stats := {"score": 0, "hits": 0, "bombs": 0, "kills": 0, "misses": 0, "grazes": 0, "difficulty": RunConfig.difficulty}
	var score_system := tree.get_first_node_in_group(&"score_system") as ScoreSystem
	if score_system:
		stats["score"] = score_system.score
		stats["kills"] = score_system.kill_count
	var game_manager := _game_manager(tree)
	if game_manager:
		stats["hits"] = game_manager.hit_count
		stats["bombs"] = game_manager.ignite_activation_count
		stats["misses"] = game_manager.death_count
		if is_instance_valid(game_manager.player):
			stats["grazes"] = game_manager.player.graze_count
		if not RunConfig.has_selection:
			stats["difficulty"] = int(game_manager.difficulty)
	return stats

## ステージ 1 つ分の数(ランクに使うものだけ)
static func _stage_record(stats : Dictionary) -> Dictionary:
	return {"misses": int(stats["misses"]), "hits": int(stats["hits"]), "grazes": int(stats["grazes"]), "ignites": int(stats["bombs"])}

## 今のステージの数(ステージクリアのリザルト画面で、そのステージのランクを出す)
static func current_stage(tree : SceneTree) -> Dictionary:
	return _stage_record(_stage_stats(tree))

## 出撃してから今までのステージごとの数(今のステージも入れる。ゲームクリアのリザルト画面で、全体のランクを出す)
static func current_stages(tree : SceneTree) -> Array:
	return carried_stages + [current_stage(tree)]

static func _game_manager(tree : SceneTree) -> GameManager:
	if tree.current_scene is GameManager:
		return tree.current_scene
	for node in tree.current_scene.find_children("*", "GameManager", true, false) if tree.current_scene else []:
		return node
	return null

static func _stage_name(tree : SceneTree) -> String:
	if tree.current_scene == null:
		return "---"
	var file := tree.current_scene.scene_file_path.get_file().get_basename().to_upper()
	return file.replace("STAGE", "STAGE ") if file != "" else "---"

# ---------------------------------------------------------------- 保存

## 記録を足す(新しい順に MAX_ENTRIES 件まで)。スコアの上位 GAME_RATE_SLOTS 件は、古くなっても別に残す。
## そのあと、ゲームレートを更新する
static func record(entry : Dictionary) -> void:
	var config := ConfigFile.new()
	SaveCrypto.load_config(config, PATH)
	var entries := load_entries()
	entries.push_front(entry)
	if entries.size() > MAX_ENTRIES:
		entries.resize(MAX_ENTRIES)
	var high := load_high_scores()
	high.append(entry)
	high = _top_scores(high)
	config.set_value("scores", "entries", entries)
	config.set_value("scores", "high", high)
	var before := float(config.get_value("rate", "game", -1.0))
	if before < 0.0:
		before = computed_game_rate(entries.slice(1), _top_scores(load_high_scores()))
	var after := _next_game_rate(float(config.get_value("rate", "game", -1.0)), entries, high)
	config.set_value("rate", "game", after)
	SaveCrypto.save_config(config, PATH)
	if after > before + 0.001:
		pending_rate_change = [before, after] # タイトルへ戻ったときに、段階が上がっていれば演出を見せる

## 記録(新しい順)
static func load_entries() -> Array:
	var config := ConfigFile.new()
	if SaveCrypto.load_config(config, PATH) != OK:
		return []
	var entries = config.get_value("scores", "entries", [])
	return entries if entries is Array else []

## スコアの上位 GAME_RATE_SLOTS 件(スコアの高い順)。前の版の記録しかなければ、今の記録から選ぶ
static func load_high_scores() -> Array:
	var config := ConfigFile.new()
	if SaveCrypto.load_config(config, PATH) != OK:
		return []
	if config.has_section_key("scores", "high"):
		var high = config.get_value("scores", "high", [])
		if high is Array:
			return high
	return _top_scores(load_entries())

static func _top_scores(list : Array) -> Array:
	var unique := {}
	for e in list:
		if e is Dictionary and not bool(e.get("assist", false)): # アシストの記録は、HIGH SCORE(レート)に入れない
			unique["%s|%s" % [str(e.get("time", "")), str(e.get("score", 0))]] = e
	var sorted : Array = unique.values()
	sorted.sort_custom(func(a : Dictionary, b : Dictionary) -> bool: return int(a.get("score", 0)) > int(b.get("score", 0)))
	if sorted.size() > GAME_RATE_SLOTS:
		sorted.resize(GAME_RATE_SLOTS)
	return sorted

# ---------------------------------------------------------------- ゲームレート

## プレイのレート(0〜16、0.01 きざみ)
static func play_rate(entry : Dictionary) -> float:
	var difficulty := clampi(int(entry.get("difficulty", 1)), 0, 3)
	var loop := clampi(int(entry.get("loop", 1)), 1, 2)
	var result := result_of(entry)
	var reach : float = _Rating.BASE[difficulty][loop - 1]
	var cleared := result == ALL_CLEAR or (loop == 1 and result == CLEAR)
	if cleared:
		reach += PLAY_CLEAR_BONUS
	else:
		reach += PLAY_STAGE_STEP * maxi(stage_number(entry) - 1, 0)
	var perf := lerpf(PLAY_PERF_MIN, 1.0, skill_value(entry) / 100.0)
	return snappedf(clampf(reach * perf, 0.0, _Rating.MAX_RATE), 0.01)

## ステージ 1 つの技術点(0〜100)。stage = {misses, hits, grazes, ignites}
static func stage_skill(stage : Dictionary, difficulty : int) -> float:
	var d := clampi(difficulty, 0, 3)
	var miss := maxf(SKILL_MISS_WEIGHT - SKILL_MISS_PENALTY * float(stage.get("misses", 0)), 0.0)
	var hit := maxf(SKILL_HIT_WEIGHT - SKILL_HIT_PENALTY[d] * float(stage.get("hits", 0)), 0.0)
	var graze := SKILL_GRAZE_WEIGHT * clampf(float(stage.get("grazes", 0)) / SKILL_GRAZE_TARGET[d], 0.0, 1.0)
	# イグナイト: 使うほど増える(1 - 0.5^(回数 / 半分の回数))。使わなければ 0
	var ignite := SKILL_IGNITE_WEIGHT * (1.0 - pow(0.5, float(stage.get("ignites", 0)) / SKILL_IGNITE_HALF[d]))
	return clampf(miss + hit + graze + ignite, 0.0, 100.0)

## ステージ 1 つのランク
static func stage_grade(stage : Dictionary, difficulty : int) -> String:
	return grade_of(stage_skill(stage, difficulty), difficulty)

## 技術点を、難易度の境目でランクにする
static func grade_of(skill : float, difficulty : int) -> String:
	var lines : Array = GRADE_LINES[clampi(difficulty, 0, 3)]
	for i in lines.size():
		if skill >= float(lines[i]) - 0.001:
			return GRADE_NAMES[i]
	return "D"

## ステージのリストの技術点の平均
static func stages_skill(stages : Array, difficulty : int) -> float:
	if stages.is_empty():
		return 0.0
	var total := 0.0
	for st in stages:
		total += stage_skill(st, difficulty)
	return total / stages.size()

## プレイ全体の技術点(0〜100): ステージごとの技術点の平均。
## ステージごとの数がない前の版の記録は、合計をステージの数で割って、1 ステージ分として出す(ミス・グレイズがなければ、その項目は半分)
static func skill_value(entry : Dictionary) -> float:
	var difficulty := int(entry.get("difficulty", 1))
	var stages = entry.get("stages", null)
	if stages is Array and not stages.is_empty():
		return stages_skill(stages, difficulty)
	var n := float(4 if result_of(entry) != FAILED else stage_number(entry))
	var avg := {"misses": float(entry.get("misses", 0)) / n, "hits": float(entry.get("hits", 0)) / n,
		"grazes": float(entry.get("grazes", 0)) / n, "ignites": float(entry.get("bombs", 0)) / n}
	var value := stage_skill(avg, difficulty)
	if not entry.has("misses"):
		value -= SKILL_MISS_WEIGHT * 0.5 # 分からない: ノーミスの点を半分に
	if not entry.has("grazes"):
		value += SKILL_GRAZE_WEIGHT * 0.5 # 分からない: グレイズの点を半分に
	return clampf(value, 0.0, 100.0)

## 到達ステージの番号("STAGE 3" → 3。分からなければ 1)
static func stage_number(entry : Dictionary) -> int:
	var digits := str(entry.get("stage", "")).to_upper().replace("STAGE", "").strip_edges()
	return maxi(int(digits), 1) if digits.is_valid_int() else 1

## RECENT と HIGH SCORE から出した、今のゲームレート(下がらない決まりを入れる前)
static func computed_game_rate(entries : Array, high : Array) -> float:
	entries = entries.filter(func(e) -> bool: return not (e is Dictionary and bool(e.get("assist", false)))) # アシストの記録は数えない
	high = high.filter(func(e) -> bool: return not (e is Dictionary and bool(e.get("assist", false))))
	var total := 0.0
	for i in mini(entries.size(), GAME_RATE_SLOTS):
		total += play_rate(entries[i])
	for i in mini(high.size(), GAME_RATE_SLOTS):
		total += play_rate(high[i])
	return snappedf(total / (GAME_RATE_SLOTS * 2), 0.01)

## 新しい記録を足したあとのゲームレート。上がったら更新、下がるのは RATE DOWN がオンで、RECENT の多くが低いときだけ
static func _next_game_rate(current : float, entries : Array, high : Array) -> float:
	var now := computed_game_rate(entries, high)
	if current < 0.0 or now >= current:
		return now
	if not GameSettings.rate_can_drop:
		return current
	var below := 0
	for i in mini(entries.size(), GAME_RATE_SLOTS):
		if play_rate(entries[i]) < current:
			below += 1
	return now if below >= RATE_DOWN_COUNT else current

## 今のゲームレート(保存したもの。前の版の記録しかなければ、記録から出す)
static func game_rate() -> float:
	var config := ConfigFile.new()
	if SaveCrypto.load_config(config, PATH) != OK:
		return 0.0
	var stored := float(config.get_value("rate", "game", -1.0))
	return stored if stored >= 0.0 else computed_game_rate(load_entries(), load_high_scores())

# ---------------------------------------------------------------- 評価

## レートの点数(0〜100)
static func rate_value(entry : Dictionary) -> float:
	var score := RATE_SCORE_WEIGHT * clampf(float(entry.get("score", 0)) / RATE_SCORE_TARGET, 0.0, 1.0)
	var kills := RATE_KILL_WEIGHT * clampf(float(entry.get("kills", 0)) / RATE_KILL_TARGET, 0.0, 1.0)
	var hits := maxf(RATE_HIT_WEIGHT - RATE_HIT_PENALTY * int(entry.get("hits", 0)), 0.0)
	var bombs := maxf(RATE_BOMB_WEIGHT - RATE_BOMB_PENALTY * int(entry.get("bombs", 0)), 0.0)
	var difficulty := clampi(int(entry.get("difficulty", 1)), 0, RATE_DIFFICULTY_SCALES.size() - 1)
	return clampf((score + kills + hits + bombs) * RATE_DIFFICULTY_SCALES[difficulty], 0.0, 100.0)

## プレイ全体のランク(S / A / B / C / D)。全体の技術点を、難易度の境目で分ける(スコアは使わない)
static func grade(entry : Dictionary) -> String:
	return grade_of(skill_value(entry), int(entry.get("difficulty", 1)))

## 記録の結果(古い記録は cleared から決める)
## 結果の表示: アシストを使ったクリアは ASSIST CLEAR
static func result_text(entry : Dictionary) -> String:
	var result := result_of(entry)
	if bool(entry.get("assist", false)) and result != FAILED:
		return "ASSIST CLEAR"
	return result

static func result_of(entry : Dictionary) -> String:
	if entry.has("result"):
		return str(entry["result"])
	return CLEAR if entry.get("cleared", false) else FAILED

## 記録を、記録しないで終える(続きの周へ進むときなど)。持ち越した数だけ残す
static func discard_run() -> void:
	begin_run()

## 難易度の名前。旧難易度で遊んだ記録は OLD-E / OLD-N / OLD-H
static func difficulty_name(entry : Dictionary) -> String:
	var d := clampi(int(entry.get("difficulty", 1)), 0, DIFFICULTY_NAMES.size() - 1)
	if bool(entry.get("legacy", false)) and d < RunConfig.ANOTHER:
		return "OLD-" + DIFFICULTY_NAMES[d].left(1)
	return DIFFICULTY_NAMES[d]
