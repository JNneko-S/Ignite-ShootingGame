extends RefCounted
## いま遊んでいるプラクティスのミッション(シーンを切り替えても残る)。
## begin() でステージを読み込み、ステージの中の PracticeDirector が、これを見てミッションを進める。

const PRACTICE_MENU := "res://GameScene/Practice/practice_menu.tscn"
## タイトルの UNION モード(mission の "full")は、終わるとタイトルへ戻る
const TITLE := "res://title.tscn"
## 本編と同じ切り替え: シャッターが閉まる → ロード画面 → 新しいシーンの上でシャッターが開く
const SHUTTER := "res://GameScene/UI/shutter.tscn"
## プラクティスの戦闘曲(どのミッションでも、これだけを流す)
const BATTLE_MUSIC := "res://Assets/Sounds/Music/AS_1746358_シューティング・近未来＿戦闘曲＿激しい_プラクティス.mp3"

static var active : bool = false
## ミッション(PracticeCatalog が作る辞書)
static var mission : Dictionary = {}
## 残機(0 がふつう。変えるとアシストクリア)と、プラクティス+(イグナイトなし)
static var lives : int = 0
static var plus : bool = false
## ボスの攻撃を生き残る秒数(DURATIONS のどれか)。0 なら耐久(やられるまで続け、生き残った秒数を記録する)
static var duration : float = DEFAULT_DURATION
## ボスの攻撃を生き残る秒数の、はじめの値(2 分)と、Union の攻撃の決まった秒数(3 分。変えられない)
const DEFAULT_DURATION : float = 120.0
const UNION_DURATION : float = 180.0
## 一覧で最後に選んだ生き残る秒数(次に開いたとき、同じ秒数を選んでおく。Union の決まった秒数では変えない)
static var preferred_duration : float = DEFAULT_DURATION
## 選べる生き残る秒数(0 = 耐久)
const DURATIONS : Array[float] = [20.0, 30.0, 60.0, 120.0, 180.0, 240.0, 300.0, 0.0]
## 終わりが決まったボスのミッション(大技・Union の形態)で、決まった時間より短く選んだときの秒数。
## その秒数を生き残ったら終わるが、クリアにはならない(0 なら、決まった時間どおり)
static var cut_time : float = 0.0
## 決まった時間より短く選べる秒数
const SHORT_DURATIONS : Array[float] = [5.0, 10.0, 15.0, 20.0, 30.0, 60.0, 120.0]
## 一覧へ戻ったとき、同じ所を選ぶため
static var last_stage : int = 0
static var last_difficulty : int = 1
static var last_loop : int = 1
static var last_key : String = ""

## ミッションを始める(ステージのシーンへ)
static func begin(tree : SceneTree, m : Dictionary, start_lives : int, practice_plus : bool, ship : ShipData,
		survive_time : float = DEFAULT_DURATION) -> void:
	active = true
	mission = m
	lives = start_lives
	plus = practice_plus
	duration = survive_time
	last_key = m.get("key", "")
	RunConfig.has_selection = true
	RunConfig.legacy_difficulty = false # プラクティスは、いつも今の版
	RunConfig.difficulty = int(m["difficulty"])
	RunConfig.loop = int(m["loop"])
	RunConfig.continues_used = 1 # 二周目へは進まない
	RunConfig.consecutive_game_overs = 0
	if ship:
		RunConfig.ship = ship
	HazardRank.reset_run()
	StageBGM.override_music = load(BATTLE_MUSIC) as AudioStream
	HazardRank.carriers_off = str(m.get("kind", "")) != "zako" # ボスのミッションでは、ハザードキャリアを出さない
	if RunConfig.difficulty == 3 and RunConfig.loop >= 2:
		HazardRank.black_loop = true # 2nd ANOTHER は BLACK ANOTHER(ボス・中ボスは BLACK 用、雑魚は ANOTHER 用の弾幕)
	ScoreBoard.begin_run()
	DebugTools.pending_start_time = maxf(float(m.get("start_time", 0.0)), 0.1)
	DebugTools.skip_intro_once = true
	StageIntro.skip_next = true
	if bool(m.get("full", false)):
		SceneSwitcher.change(str(m["scene"]), 0.8) # タイトルの UNION モード: 暗転のまま、シャッターを出さずに入る
		return
	_shutter_to(tree, str(m["scene"]), true)

## 生き残る秒数を選べるミッションか(ボス・Union の攻撃。道中と大技は、終わりが決まっている)
static func has_duration(m : Dictionary) -> bool:
	return str(m.get("kind", "")) in ["boss", "midboss", "union"] and str(m.get("spell", "")) == ""

## 秒数が決まっていて、変えられないミッションなら、その秒数(Union の攻撃は 3 分)。変えられるなら 0
static func fixed_duration(m : Dictionary) -> float:
	if str(m.get("kind", "")) == "union" and str(m.get("spell", "")) == "":
		return UNION_DURATION
	return 0.0

## 終わりが決まったボスのミッションなら、その時間(大技はその長さ、Union の形態は 3 分)。ほかは 0
static func fixed_time(m : Dictionary) -> float:
	var kind := str(m.get("kind", ""))
	if str(m.get("spell", "")) != "" and kind in ["spell", "union"]:
		return float(m.get("spell_time", 0.0))
	return fixed_duration(m)

## 終わりが決まったボスのミッションで選べる秒数(決まった時間より短いもの、最後に決まった時間)
static func fixed_choices(m : Dictionary) -> Array[float]:
	var fixed := fixed_time(m)
	var out : Array[float] = []
	if fixed <= 0.0:
		return out
	for s in SHORT_DURATIONS:
		if s < fixed - 0.01:
			out.append(s)
	out.append(fixed)
	return out

## 秒数の表示(0 は耐久)
static func duration_text(seconds : float) -> String:
	if seconds <= 0.0:
		return "耐久"
	if seconds < 60.0:
		return "%d秒" % int(seconds)
	return "%d分" % int(seconds / 60.0)

## 同じミッションを、同じ設定(残機・プラクティス＋・機体・生き残る秒数)でやり直す(ポーズの RETRY)
static func retry(tree : SceneTree) -> void:
	if mission.is_empty():
		return
	Engine.time_scale = 1.0
	tree.paused = false
	begin(tree, mission, lives, plus, null, duration)

## ミッションを終える(一覧へ戻る)
static func finish(tree : SceneTree) -> void:
	active = false
	StageBGM.override_music = null
	HazardRank.carriers_off = false
	RunConfig.loop = 1
	RunConfig.continues_used = 0
	Engine.time_scale = 1.0
	tree.paused = false
	if bool(mission.get("full", false)):
		SceneSwitcher.change(TITLE, 0.8)
		return
	_shutter_to(tree, PRACTICE_MENU, false)

## シャッターを閉じてから、path へ切り替える(loading: 始めるときは、ロード画面も出す)
static func _shutter_to(tree : SceneTree, path : String, loading : bool) -> void:
	var packed := load(SHUTTER) as PackedScene
	if packed == null:
		SceneSwitcher.change(path)
		return
	var shutter := packed.instantiate() as ShutterTransition
	tree.root.add_child(shutter)
	shutter.layout_open()
	await shutter.close()
	await tree.create_timer(0.1, true).timeout
	shutter.change_scene_and_open(path, loading)

## タイトルなどへ戻った(ミッションを途中でやめた)。プラクティス中でなければ、何もしない
## (タイトルへ戻るたびに呼ばれるので、ふつうのプレイの周回を 1 に戻さないように。二周目へ入るときも、タイトルを通る)
static func abort() -> void:
	if not active:
		return
	active = false
	StageBGM.override_music = null
	HazardRank.carriers_off = false
	RunConfig.loop = 1
	RunConfig.continues_used = 0
