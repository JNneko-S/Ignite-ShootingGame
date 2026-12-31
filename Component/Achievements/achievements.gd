extends Node
const _PracticeRun := preload("res://Component/Practice/practice_run.gd")
const _PracticeRecords := preload("res://Component/Practice/practice_records.gd")
const _WebBuild := preload("res://Component/Settings/web_build.gd")
## 実績(自動読み込み: Achievements)。user://achievements.cfg に保存する。
## 解除すると、画面の右上に小さく知らせる。デバッグ機能を使ったプレイ(DebugTools.used)では解除しない。
##
## 実績を足すときは、LIST に [id, 名前, 説明, 隠す(解除するまで条件(説明)だけ伏せる。名前は見える)] を足して、
## 条件を満たしたところで Achievements.unlock("id") を呼ぶ。

const PATH : String = "user://achievements.cfg"

## [id, 名前, 説明, 隠す, (完全に隠す)]
## 完全に隠す(5つ目が true): 解除するまで、一覧に行そのものを出さず、実績の数(分母)にも入れない。解除すると現れて、数も増える
const LIST : Array = [
	["first_ignite", "点火", "イグナイトを初めて発動する", false],
	["full_ignite", "全開放", "Lv5 のイグナイトを長押しで全て解き放つ", false],
	["stage1", "初陣", "ステージ1 をクリアする", false],
	["stage2", "線路の果て", "ステージ2 をクリアする", false],
	["stage3", "黒鳥を越えて", "ステージ3 をクリアする", false],
	["stage4", "中枢突破", "ラストステージをクリアする", false],
	["no_miss", "無傷の帰還", "一度もミスせずにステージをクリアする", false],
	["graze_1000", "紙一重", "1つのステージで 1000 回グレイズする", false],
	["score_10m", "一千万", "スコア 10,000,000 点に到達する", false],
	["score_30m", "三千万", "スコア 30,000,000 点に到達する", false],
	["hard_clear", "地獄帰り", "HARD でラストステージをクリアする", false],
	["rookie", "ルーキーはもう居ない！", "EASY をノーコンティニューでクリアする", false],
	["secret_mission", "極秘任務完了", "NORMAL をノーコンティニューでクリアする", false],
	["excite", "エキサイト", "HARD をノーコンティニューでクリアする", false],
	["another_clear", "アナザースペシャル", "ANOTHER をクリアする", true],
	["another_dimension", "アナザーディメンション", "ANOTHER をノーコンティニューでクリアする", true],
	["limit_break", "リミットブレイク", "ANOTHER で条件を満たして、BLACK ANOTHER に突入する", true],
	["ignite_only_vespa", "イグナイトオンリーヴェスパ", "VESPA で、ショットを敵に当てずにクリアする(イグナイトだけで戦う)", false],
	["ignite_only_bastion", "イグナイトオンリーバスティオン", "BASTION で、ショットを敵に当てずにクリアする(イグナイトだけで戦う)", false],
	["ignite_only_phoenix", "イグナイトオンリーフェニックス", "PHOENIX で、ショットを敵に当てずにクリアする(イグナイトだけで戦う)", false],
	["boss_only", "今日はボスだけでいいよ", "雑魚を1体も倒さずに、ステージのボスを倒してクリアする", false],
	["hidden_gunner", "伏兵、見つかる", "タンクの副砲を破壊する", false],
	["one_more", "ワンモアチャレンジ", "ボス戦で撃墜される", false],
	["hidden_boss_met", "目覚める災厄", "隠しボスに出会う", true],
	["hidden_boss_down", "共鳴", "隠しボスを倒す", true],
	["phantom_ship", "捻じ曲げられた幻影", "隠し機体を解放する", true],
	["extra_reach", "出航する時", "Extra ステージに到達する", true],
	["extra_clear", "好奇心こそ私の羅針盤", "Extra ステージをクリアする", true],
	["fiction_to_reality", "虚構は現実へ", "隠し機体で隠しボスを倒す", true],
	["normal_round", "NORMAL ROUND CLEAR", "一周目をクリアする", false],
	["another_round", "ANOTHER ROUND CLEAR", "二周目をクリアする", true],
	["congratulation", "congratulation!", "隠しボスを倒して、二周目をクリアする", true],
	["b_end", "もうひとつの結末", "Bエンドを見る", true],
	["perfect_ignite", "パーフェクトイグナイト", "一回のイグナイトで、敵を 10 体以上倒す", false],
	["max_phoenix", "MAX・ザ・フェニックス", "Lv MAX になってから、一度も被弾せずに 5 分以上生き残る", false],
	["phoenix_revival", "不死鳥、起死回生。", "一度のゲームで、Lv0 から Lv MAX まで戻した回数が 10 回以上になる", false],
	["flame_flash", "焔の一閃", "PHOENIX のレーザーで敵のレーザーを打ち消しつつ、ボスにとどめを刺す", false],
	["mirror_castle", "鏡の城", "BASTION の反射バリア1回で、敵の弾を 100 発以上はね返す", false],
	["third_strike", "三段目の一撃", "VESPA の赤(3段目)のチャージショット1発で、敵を 5 体以上倒す", false],
	["pure_skill", "完全地力主義", "子機を一度も取らずに、NORMAL 以上で一周をノーミスでクリアする", false],
	["crystal", "クリスタルは砕けない", "一周を、一度も被弾せず(ノーダメージ・ノーミス)にクリアする", false],
	["daioujou", "大往生", "二周目をノーダメージで進み、隠しボスを撃破する", true],
	["title_wait_10", "ここで何を待っているの？", "タイトル画面で 10 分間、何も操作しない", true, true],
	["title_wait_30", "だから何を待っているの？", "タイトル画面で 30 分間、何も操作しない", true, true],
]

signal unlocked(id : String)

var _unlocked : Dictionary = {}
var _toast_layer : CanvasLayer
var _toast_queue : Array = []
var _toasting : bool = false
var _check_left : float = 0.0
## 難易度 ANOTHER を解禁したか・RATE A 以上を取った回数(achievements.cfg の [progress] に保存)
var another_unlocked : bool = false
var rate_a_count : int = 0
## 裏ボス Union のプラクティスの解禁に使う記録(achievements.cfg の [progress])
##   RATE S を取った回数 / ANOTHER を二周目までクリアしたか / NORMAL 以上でクリアした機体の名前
var rate_s_count : int = 0
var another_loop2_cleared : bool = false
var ships_cleared : Array = []
## 二周目をクリアした難易度(0〜2)。プラクティスの「2nd ○○」を出すのに使う
var loop2_cleared : Array = []
## 二周目に入った難易度(0〜3)。プラクティスの Union の条件「二周目までクリア」を見せるかに使う
var loop2_entered : Array = []
## RATE B 以上を取った回数(HARD の Union の条件)
var rate_b_count : int = 0
## イグナイトでボス(中ボスも)を倒した回数(HARD の Union の条件)
var ignite_boss_kills : int = 0
## 解禁した隠し機体(ShipData.unlock_id)。achievements.cfg の [progress]
var ships_unlocked : Array = []
## 解禁したが、まだ機体選択で「お披露目」をしていない隠し機体(次に機体選択を開いたときに、1回だけ演出する)
var ship_reveals_pending : Array = []
## B エンドの匂わせ(二周目をクリアしたが、裏ボスの条件を満たせなかったときのひと幕)を見た回数。条件を明かす数に使う
var b_hint_views : int = 0
## クリアした難易度(0〜3。周は問わない。アシストを使ったクリアは数えない)。アシストの解禁に使う
var cleared_levels : Array = []
## 裏ボス Union に出会った難易度(2 = HARD・3 = ANOTHER)。タイトルの Union モードの解禁に使う
var union_met : Array = []
## ANOTHER の解禁に要る、RATE A の回数と、実績の数
const ANOTHER_RATE_A_NEEDED : int = 5
const ANOTHER_ACHIEVEMENTS_NEEDED : int = 8

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if SaveCrypto.load_config(config, PATH) == OK:
		for id in config.get_section_keys("unlocked") if config.has_section("unlocked") else []:
			_unlocked[id] = config.get_value("unlocked", id)
		another_unlocked = config.get_value("progress", "another_unlocked", false)
		rate_a_count = config.get_value("progress", "rate_a_count", 0)
		rate_s_count = config.get_value("progress", "rate_s_count", 0)
		another_loop2_cleared = config.get_value("progress", "another_loop2_cleared", false)
		ships_cleared = config.get_value("progress", "ships_cleared", [])
		loop2_cleared = config.get_value("progress", "loop2_cleared", [])
		loop2_entered = config.get_value("progress", "loop2_entered", [])
		rate_b_count = config.get_value("progress", "rate_b_count", 0)
		ignite_boss_kills = config.get_value("progress", "ignite_boss_kills", 0)
		ships_unlocked = config.get_value("progress", "ships_unlocked", [])
		ship_reveals_pending = config.get_value("progress", "ship_reveals_pending", [])
		b_hint_views = config.get_value("progress", "b_hint_views", 0)
		cleared_levels = config.get_value("progress", "cleared_levels", [])
		# (前の "union_met" は、昔の実績から推し量って埋めていたので使わない。遭遇した記録だけを "union_encountered" に残す)
		union_met = config.get_value("progress", "union_encountered", [])
		# 実績「捻じ曲げられた幻影」より前に隠し機体を解放していたセーブにも、黙って付けておく
		if not ships_unlocked.is_empty() and not _unlocked.has("phantom_ship"):
			_unlocked["phantom_ship"] = Time.get_datetime_string_from_system(false, true)
			_save()
	_fill_old_progress()

## 読み込んである実績と進み具合を、初期状態に戻す(セーブデータを消したときに SaveData が呼ぶ。ファイルは書かない)
func reset_all() -> void:
	_unlocked.clear()
	_toast_queue.clear()
	another_unlocked = false
	rate_a_count = 0
	rate_b_count = 0
	rate_s_count = 0
	another_loop2_cleared = false
	ships_cleared = []
	loop2_cleared = []
	loop2_entered = []
	ignite_boss_kills = 0
	ships_unlocked = []
	ship_reveals_pending = []
	b_hint_views = 0
	cleared_levels = []
	union_met = []

## 実績・進み具合を残さないプレイか(デバッグ機能を使った・アシストを使った)
func _no_progress() -> bool:
	return DebugTools.used or RunConfig.assisted()

## アシストの記録より前のセーブ: スコアボードのクリアの記録・二周目のクリアから、埋めておく(Union モードは、遭遇した記録と難易度が分かるときだけ)
func _fill_old_progress() -> void:
	var changed := false
	for entry in ScoreBoard.load_entries():
		var result := ScoreBoard.result_of(entry)
		var d := int(entry.get("difficulty", -1))
		if (result == ScoreBoard.CLEAR or result == ScoreBoard.ALL_CLEAR) and not bool(entry.get("assist", false)) 				and d >= 0 and d <= 3 and not d in cleared_levels:
			cleared_levels.append(d)
			changed = true
	for d in loop2_cleared:
		if not d in cleared_levels:
			cleared_levels.append(d)
			changed = true
	if another_loop2_cleared and not 3 in cleared_levels:
		cleared_levels.append(3)
		changed = true
	if _fill_old_union():
		changed = true
	if changed:
		_save()

## Union モードの記録より前のセーブ: 実際に遭遇した記録(実績「目覚める災厄」)があるときだけ、難易度の分かる記録から埋める(埋めたら true)
##   ・プラクティスの解禁の記録: ふつうのプレイで Union の攻撃を受けた難易度(プラクティス中・デバッグ機能を使ったプレイでは付かない)
##   ・リプレイ(直前・保存したもの)に「隠しボス撃破」が残っていれば、その難易度
##   ・実績を解除してから1時間以内に記録された、二周目のプレイ(HARD 以上・アシストなし)の難易度
func _fill_old_union() -> bool:
	if not _unlocked.has("hidden_boss_met") and not _unlocked.has("hidden_boss_down"):
		return false
	var found : Array = []
	var records := ConfigFile.new()
	if SaveCrypto.load_config(records, _PracticeRecords.PATH) == OK and records.has_section("unlocked"):
		for key in records.get_section_keys("unlocked"):
			var parts : PackedStringArray = key.split("|")
			if parts.size() >= 5 and parts[4] == "union_boss" and bool(records.get_value("unlocked", key, false)):
				found.append(int(parts[2]))
	for slot in [ReplayFile.LAST] + range(ReplayFile.SLOT_COUNT).map(func(i : int) -> String: return ReplayFile.slot_name(i)):
		var data := ReplayFile.load_slot(slot)
		if bool(data.get("result", {}).get("hidden_boss", false)):
			found.append(int(data.get("difficulty", -1)))
	var entries := ScoreBoard.load_entries()
	for id in ["hidden_boss_met", "hidden_boss_down"]:
		if not _unlocked.has(id):
			continue
		var when := Time.get_unix_time_from_datetime_string(str(_unlocked[id]).replace(" ", "T"))
		for entry in entries:
			var at := float(entry.get("time", 0.0))
			if at >= when and at <= when + 3600.0 and int(entry.get("loop", 1)) >= 2 and not bool(entry.get("assist", false)):
				found.append(int(entry.get("difficulty", -1)))
	var changed := false
	for d in found:
		if d >= 2 and d <= 3 and not d in union_met:
			union_met.append(d)
			changed = true
	return changed

## アシストを解禁しているか(RunConfig.ASSIST_*)
func assist_unlocked(bit : int) -> bool:
	if DebugTools.unlocked:
		return true
	match bit:
		RunConfig.ASSIST_LOOP2: return not loop2_cleared.is_empty() or another_loop2_cleared
		RunConfig.ASSIST_OPTIONS: return 0 in cleared_levels
		RunConfig.ASSIST_IGNITE_MAX: return 1 in cleared_levels
		RunConfig.ASSIST_INVINCIBLE: return 2 in cleared_levels
		RunConfig.ASSIST_FULL_POWER: return 3 in cleared_levels
	return false

## アシストを1つでも解禁しているか(1つもなければ、アシストのメニューは開けない)
func any_assist_unlocked() -> bool:
	for bit in RunConfig.ASSIST_BITS:
		if assist_unlocked(bit):
			return true
	return false

## Union モード(タイトル)で選べる難易度
func union_mode_levels() -> Array:
	if DebugTools.unlocked:
		return [2, 3]
	var out := union_met.duplicate()
	out.sort()
	return out

## B エンドの匂わせを1回見た(見た回数を返す)。デバッグ機能を使ったプレイでは、数えるだけで保存しない
func count_b_hint() -> int:
	if _no_progress() or _PracticeRun.active:
		return b_hint_views + 1
	b_hint_views += 1
	_save()
	return b_hint_views

func is_unlocked(id : String) -> bool:
	return _unlocked.has(id)

## 解除した日時(なければ空)
func unlocked_date(id : String) -> String:
	return str(_unlocked.get(id, ""))

## 解除するまで、名前も「？？？」にする実績(完全に隠す実績は、そもそも一覧に出ないので、念のため)
const NAME_HIDDEN : Array[String] = ["title_wait_10", "title_wait_30"]

## 完全に隠す実績か(LIST の 5 つ目)
static func is_secret(entry : Array) -> bool:
	return entry.size() > 4 and bool(entry[4])

## 一覧に出す実績(完全に隠す実績は、解除したものだけ)
func visible_list() -> Array:
	return LIST.filter(func(entry : Array) -> bool: return not is_secret(entry) or _unlocked.has(entry[0]))

## 一覧に出す実績のうち、解除した数(一覧の「解除した数 / 全体」の左)
func visible_unlocked_count() -> int:
	return visible_list().filter(func(entry : Array) -> bool: return _unlocked.has(entry[0])).size()

func unlocked_count() -> int:
	return _unlocked.size()

## 実績を解除する(もう解除していたら、何もしない)
func unlock(id : String) -> void:
	if _WebBuild.is_web():
		return
	if DebugTools.used and not _unlocked.has(id) and OS.is_debug_build():
		print("[Achievements] 条件を満たした(デバッグ機能を使ったので解除しない): %s" % id)
	if _unlocked.has(id) or _no_progress() or _PracticeRun.active: # プラクティス中は、実績を解除しない
		return
	var entry := _entry(id)
	if entry.is_empty():
		push_warning("Achievements: 知らない実績 %s" % id)
		return
	_unlocked[id] = Time.get_datetime_string_from_system(false, true)
	_save()
	unlocked.emit(id)
	_toast_queue.append(["実績解除", entry[1]])
	_check_another()
	if not _toasting:
		_show_toasts()

func _save() -> void:
	var config := ConfigFile.new()
	for key in _unlocked:
		config.set_value("unlocked", key, _unlocked[key])
	config.set_value("progress", "another_unlocked", another_unlocked)
	config.set_value("progress", "rate_a_count", rate_a_count)
	config.set_value("progress", "rate_s_count", rate_s_count)
	config.set_value("progress", "another_loop2_cleared", another_loop2_cleared)
	config.set_value("progress", "ships_cleared", ships_cleared)
	config.set_value("progress", "loop2_cleared", loop2_cleared)
	config.set_value("progress", "loop2_entered", loop2_entered)
	config.set_value("progress", "rate_b_count", rate_b_count)
	config.set_value("progress", "ignite_boss_kills", ignite_boss_kills)
	config.set_value("progress", "ships_unlocked", ships_unlocked)
	config.set_value("progress", "ship_reveals_pending", ship_reveals_pending)
	config.set_value("progress", "b_hint_views", b_hint_views)
	config.set_value("progress", "cleared_levels", cleared_levels)
	config.set_value("progress", "union_encountered", union_met)
	SaveCrypto.save_config(config, PATH)

# ---------------------------------------------------------------- 難易度 ANOTHER の解禁
## 次のどれかで解禁する:
##   ・NORMAL の二周目を、ノーコンティニューで RATE A 以上でクリア
##   ・HARD の一周目を、ノーコンティニューでクリア(最終面をクリアした時点で解禁)
##   ・RATE A 以上を合わせて 5 回取り、実績を 8 個解除している
## 解禁したら、機体選択の画面で HARD のときに右を何回も押すと、ANOTHER が出る。デバッグ機能が使えるときは、いつでも出る
func can_choose_another() -> bool:
	return another_unlocked or DebugTools.unlocked

## スコアボードに記録したとき(ScoreBoard が呼ぶ)
func on_run_recorded(entry : Dictionary) -> void:
	if _WebBuild.is_web() or _no_progress():
		return
	var grade := ScoreBoard.grade(entry)
	var rate_a := grade == "S" or grade == "A"
	if rate_a:
		rate_a_count += 1
	if grade == "S":
		rate_s_count += 1
	if grade in ["S", "A", "B"]:
		rate_b_count += 1
	var all_clear := ScoreBoard.result_of(entry) == ScoreBoard.ALL_CLEAR
	var no_continue := RunConfig.no_continue()
	var difficulty := int(entry.get("difficulty", 1))
	if all_clear and no_continue and difficulty == 1 and rate_a:
		_unlock_another()
	_check_another()
	_save()

func _check_another() -> void:
	if rate_a_count >= ANOTHER_RATE_A_NEEDED and _unlocked.size() >= ANOTHER_ACHIEVEMENTS_NEEDED:
		_unlock_another()

func _unlock_another() -> void:
	if another_unlocked or _no_progress():
		return # デバッグ機能を使ったプレイでは、解禁しない(セーブを汚さない)
	another_unlocked = true
	_save()
	_toast_queue.append(["解禁", "難易度 ANOTHER"])
	if not _toasting:
		_show_toasts()

func _entry(id : String) -> Array:
	for entry in LIST:
		if entry[0] == id:
			return entry
	return []

# ---------------------------------------------------------------- 条件(ほかの部品から呼ぶ)

## 二周目に入った(EndingSequence が呼ぶ)
func on_loop2_entered(difficulty : int) -> void:
	if _no_progress() or _PracticeRun.active or difficulty in loop2_entered:
		return
	loop2_entered.append(difficulty)
	_save()

## ステージをクリアした(ScoreSystem が呼ぶ)
func on_stage_cleared(tree : SceneTree) -> void:
	var file := tree.current_scene.scene_file_path.get_file() if tree.current_scene else ""
	for n in 4:
		if file == "stage%d.tscn" % (n + 1):
			unlock("stage%d" % (n + 1))
	if file == "stage_sea_ice.tscn":
		unlock("extra_clear")
	var gm := tree.current_scene as GameManager
	if gm and gm.death_count == 0:
		unlock("no_miss")
	if file == "stage4.tscn" and RunConfig.has_selection:
		if RunConfig.difficulty == RunConfig.ANOTHER:
			unlock("another_clear")
		elif RunConfig.difficulty == 2:
			unlock("hard_clear")
		_on_game_clear()
	# 雑魚を1体も倒さずに、ステージのボスを倒した
	var score_system := tree.get_first_node_in_group(&"score_system") as ScoreSystem
	if score_system and score_system.zako_kill_count == 0:
		unlock("boss_only")

## ラストステージをクリアした: ノーコンティニューの難易度別・ANOTHER・イグナイトだけ
func _on_game_clear() -> void:
	var no_continue := RunConfig.no_continue()
	if no_continue:
		match RunConfig.difficulty:
			0: unlock("rookie")
			1: unlock("secret_mission")
			2:
				unlock("excite")
				if RunConfig.loop == 1:
					_unlock_another() # HARD の一周目をノーコンティニューでクリア: ANOTHER を解禁
			RunConfig.ANOTHER: unlock("another_dimension")
	if not RunConfig.shot_damage_used and RunConfig.ship and RunConfig.ship.unlock_id == "":
		unlock("ignite_only_" + RunConfig.ship.ship_name.to_lower())
	# Union のプラクティスの解禁: NORMAL 以上でクリアした機体を覚える
	if RunConfig.ship and RunConfig.difficulty >= 1 and not _no_progress() and not _PracticeRun.active:
		var ship_name := RunConfig.ship.ship_name
		if not ship_name in ships_cleared:
			ships_cleared.append(ship_name)
			_save()

## 自機が撃墜された(GameManager が呼ぶ): ボス・中ボスがいる(ボス戦の)ときなら
func on_player_died(tree : SceneTree) -> void:
	for node in tree.get_nodes_in_group(&"enemy"):
		if node is Enemy and (node.is_midboss or node.boss_reach_time >= 0.0) and node.hp_component and node.hp_component.hp > 0:
			unlock("one_more")
			return

## 隠しボス(HiddenBoss)が出てきた・倒された
func on_hidden_boss_appeared() -> void:
	unlock("hidden_boss_met")
	var d := DifficultyTuning.chosen()
	if not _no_progress() and not _PracticeRun.active and d >= 2 and not d in union_met:
		union_met.append(d) # タイトルの Union モードを、この難易度で解禁
		_save()

func on_hidden_boss_defeated() -> void:
	RunConfig.hidden_boss_defeated = true
	unlock("hidden_boss_down")
	if RunConfig.ship and RunConfig.ship.unlock_id == "compass":
		unlock("fiction_to_reality") # 隠し機体 COMPASS:32 で、隠しボスを倒した
	if RunConfig.loop >= 2 and RunConfig.loop_hits == 0:
		unlock("daioujou") # 二周目を一度も被弾せずに進み、隠しボスを倒した

# ---------------------------------------------------------------- イグナイトとレベルの実績

## 今のイグナイト(いちばん最近の発動)で倒した敵の数
var _ignite_kills : int = 0
## Lv MAX になってから、被弾せずに生き残っている時間(秒)。マイナスなら数えていない(Lv MAX になったら数え始め、被弾で止まる)
var _max_survive : float = -1.0
## Lv0 まで落ちたことがあるか(このあと Lv MAX まで戻したら、起死回生を1回と数える)と、その回数
var _was_zero : bool = false
var _revivals : int = 0

## 出撃し直したとき(RunState.begin_run が呼ぶ): 一回のゲームの記録を戻す
func reset_run() -> void:
	_ignite_kills = 0
	_max_survive = -1.0
	_was_zero = false
	_revivals = 0

## イグナイトを発動した(GameManager が呼ぶ)
func on_ignite_started() -> void:
	_ignite_kills = 0

## 敵を倒した(ScoreSystem が呼ぶ)。イグナイトで倒したなら数える(発動中、またはとどめが返した弾)
func on_enemy_killed(enemy : Enemy, gm : GameManager) -> void:
	# VESPA の3段目のチャージショット: 弾が倒した数を、弾に覚えさせて数える(三段目の一撃)
	var area : Area2D = enemy.hurtbox.current_area if enemy.hurtbox else null
	if is_instance_valid(area) and area.has_meta(&"charge_kills"):
		var n := int(area.get_meta(&"charge_kills")) + 1
		area.set_meta(&"charge_kills", n)
		if n >= 5:
			unlock("third_strike")
	# イグナイトでボスを倒した(発動中に倒した、またはとどめが返した弾): HARD の Union の条件に数える
	if gm and enemy.has_meta(&"boss") and not _no_progress() and not _PracticeRun.active 			and (gm._killed_by_ignite(enemy) or (is_instance_valid(gm.player) and gm.player.is_igniting)):
		ignite_boss_kills += 1
		_save()
	if gm == null or not gm._killed_by_ignite(enemy):
		return
	_ignite_kills += 1
	if _ignite_kills >= 10:
		unlock("perfect_ignite")

## イグナイトのレベルが変わった(GameManager が呼ぶ)
func on_ignite_level(level : int) -> void:
	if level <= 0:
		_was_zero = true
	if level >= IgniteGauge.MAX_LEVEL:
		if _max_survive < 0.0:
			_max_survive = 0.0
		if _was_zero:
			_was_zero = false
			_revivals += 1
			if _revivals >= 10:
				unlock("phoenix_revival")

## 被弾した(GameManager が呼ぶ): Lv MAX からの生き残りの時間は、数え直し(また Lv MAX になってから)
func on_player_hit() -> void:
	_max_survive = -1.0

## Lv MAX からの生き残りの時間を進める(ステージで、ポーズしていないあいだ)
func _tick_max_survive(delta : float) -> void:
	if _max_survive < 0.0 or get_tree().paused or not (get_tree().current_scene is GameManager):
		return
	_max_survive += delta
	if _max_survive >= 300.0:
		unlock("max_phoenix")

## 周をクリアした(EndingSequence が呼ぶ)
func on_round_clear() -> void:
	if RunConfig.has_selection and not _no_progress() and not _PracticeRun.active and not RunConfig.difficulty in cleared_levels:
		cleared_levels.append(RunConfig.difficulty) # アシストの解禁(周は問わない)
		_save()
	var another_run := RunConfig.has_selection and RunConfig.difficulty == RunConfig.ANOTHER
	if RunConfig.loop >= 2 and another_run and not _no_progress() and not another_loop2_cleared:
		another_loop2_cleared = true # Union のプラクティスの解禁: ANOTHER を二周目までクリアした
		_save()
	if RunConfig.loop >= 2 and RunConfig.has_selection and not another_run and not _no_progress() and not RunConfig.difficulty in loop2_cleared:
		loop2_cleared.append(RunConfig.difficulty) # プラクティスの「2nd ○○」を出す
		_save()
	# この周をノーミスで: 子機なしで NORMAL 以上なら「完全地力主義」、被弾もなければ「クリスタルは砕けない」
	if RunConfig.loop_misses == 0 and RunConfig.no_continue():
		if not RunConfig.option_taken and RunConfig.has_selection and RunConfig.difficulty >= 1:
			unlock("pure_skill")
		if RunConfig.loop_hits == 0:
			unlock("crystal")
	if RunConfig.loop >= 2:
		unlock("another_round")
		if RunConfig.hidden_boss_defeated:
			unlock("congratulation")
	else:
		unlock("normal_round")

## スコア・グレイズ・イグナイトは、ステージのあいだ、ときどき見て調べる
func _process(delta : float) -> void:
	_tick_max_survive(delta)
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = 0.5
	var tree := get_tree()
	var score_system := tree.get_first_node_in_group(&"score_system") as ScoreSystem
	if score_system:
		if score_system.score >= 10000000:
			unlock("score_10m")
		if score_system.score >= 30000000:
			unlock("score_30m")
	var player := tree.get_first_node_in_group(&"player") as Player
	if player and player.graze_count >= 1000:
		unlock("graze_1000")
	var gm := tree.current_scene as GameManager
	if gm:
		if gm.ignite_activation_count > 0:
			unlock("first_ignite")
		if gm.full_use_count > 0:
			unlock("full_ignite")

# ---------------------------------------------------------------- 知らせ

## 画面の右上に、墨の帯に朱の線で「実績解除」と名前を出す。いくつかあれば順番に
func _show_toasts() -> void:
	_toasting = true
	if _toast_layer == null:
		_toast_layer = CanvasLayer.new()
		_toast_layer.layer = 120
		add_child(_toast_layer)
	while not _toast_queue.is_empty():
		var item : Array = _toast_queue.pop_front()
		var name : String = item[1]
		var view := get_viewport().get_visible_rect().size
		var panel := ColorRect.new()
		panel.color = Color(0.08, 0.05, 0.05, 0.85)
		panel.size = Vector2(170.0, 34.0)
		panel.position = Vector2(view.x + 4.0, 52.0)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_layer.add_child(panel)
		var line := ColorRect.new()
		line.color = Color(0.85, 0.16, 0.07)
		line.size = Vector2(3.0, 34.0)
		panel.add_child(line)
		var head := Label.new()
		head.text = item[0]
		head.position = Vector2(10.0, 1.0)
		head.add_theme_font_size_override("font_size", 9)
		head.add_theme_color_override("font_color", Color(1.0, 0.45, 0.25))
		panel.add_child(head)
		var body := Label.new()
		body.text = name
		body.position = Vector2(10.0, 13.0)
		body.add_theme_font_size_override("font_size", 13)
		body.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92))
		panel.add_child(body)
		var tween := create_tween()
		tween.tween_property(panel, "position:x", view.x - 176.0, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.tween_interval(2.4)
		tween.tween_property(panel, "position:x", view.x + 4.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(panel.queue_free)
		await tween.finished
	_toasting = false

# ---------------------------------------------------------------- 隠し機体の解禁

## 隠し機体を選べるか(解禁したか。デバッグパネルの C でも解禁できる)
func is_ship_unlocked(id : String) -> bool:
	return id in ships_unlocked

## 隠し機体を解禁する(label は知らせに出す名前)。デバッグ機能を使ったプレイ・プラクティスでは、解禁しない
func unlock_ship(id : String, label : String) -> void:
	if id in ships_unlocked or _no_progress() or _PracticeRun.active:
		return
	ships_unlocked.append(id)
	ship_reveals_pending.append(id)
	_save()
	_toast_queue.append(["解禁", "隠し機体 " + label])
	unlock("phantom_ship") # 隠し機体を解放した
	if not _toasting:
		_show_toasts()

## デバッグパネルから、隠し機体を解禁する(デバッグ機能を使っていても、解禁して保存する)
func debug_unlock_ship(id : String, label : String) -> void:
	if id in ships_unlocked:
		return
	ships_unlocked.append(id)
	ship_reveals_pending.append(id)
	_save()
	_toast_queue.append(["解禁", "隠し機体 " + label])
	if not _toasting:
		_show_toasts()

## 機体選択が、お披露目する隠し機体を受け取る(受け取ったら、もう演出しない)
func take_ship_reveals() -> Array:
	var ids := ship_reveals_pending.duplicate()
	if not ids.is_empty():
		ship_reveals_pending.clear()
		_save()
	return ids
