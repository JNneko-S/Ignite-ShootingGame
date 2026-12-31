extends RefCounted
class_name PreloadCache
const _WebBuild := preload("res://Component/Settings/web_build.gd")
## ゲームで使う重いリソース(全ステージ・敵・弾幕・ボス・Union・エンディング)を、決まった場所でまとめて読み込んでおく。
## 読み込んだものはここで持ち続けるので、ステージの切り替えやボスの登場のときに、読み込みの引っかかりが起きない。
##
## 読み込むのは、ロード画面(LoadingOverlay)のあいだだけ。ステージが動いていないところで、
## 同じスレッドで少しずつ読み込む(別スレッドで読み込むと、動いているステージと同じリソースを取り合って壊れることがある)。
##
##   PreloadCache.is_warm()      … もう全部読み込んだか
##   PreloadCache.begin()        … 読み込む順番を作る(ROOTS から依存をたどり、依存されるものから先に)
##   PreloadCache.step(usec)     … 決めた時間だけ読み込みを進め、進み具合(0〜1)を返す

## ここから依存をたどって、全部読み込む(タイトル→機体選択のあいだに本編の全ステージ・演出・BGMを一括プリロード)
const ROOTS : Array[String] = [
	"res://GameScene/Select/ship_select.tscn",
	"res://stage1.tscn",
	"res://stage2.tscn",
	"res://stage3.tscn",
	"res://stage4.tscn",
	"res://stage_sea_ice.tscn",
	"res://GameScene/Enemy/SECRET/union_boss.tscn", # 裏ボス(エンディングで、名前で読み込む)
	"res://GameScene/Ending/staff_roll.tscn",
]
## Web 版はカクつき防止のため、ゲーム開始前に 1・2 面・自機・弾・爆発・演出をすべて事前読み込みする
const WEB_ROOTS : Array[String] = [
	"res://GameScene/Select/ship_select.tscn",
	"res://player.tscn",
	"res://stage1.tscn",
	"res://stage2.tscn",
	"res://GameScene/Bullet/player_bullet.tscn",
	"res://GameScene/Player/GrazeEffect.tscn",
	"res://GameScene/Intro/stage_intro.tscn",
	"res://GameScene/Intro/warp_gate.tscn",
	"res://GameScene/UI/score_ui.tscn",
	"res://GameScene/UI/result_screen.tscn",
]

static var _held : Dictionary = {}       # path → Resource(持ち続ける)
static var _queue : PackedStringArray = []
static var _queue_index : int = 0
static var _total : int = 0
static var _warm : bool = false
## 依存を調べている途中(調べるのも少しずつ進める。一度に全部調べると、ロード画面が出る前に 1 秒近く止まるため)
static var _collecting : bool = false
static var _roots_left : Array[String] = []
static var _seen : Dictionary = {}
## 調べている途中の道筋: [path, 依存の一覧, 次に見る依存の番号]
static var _stack : Array = []

## 依存を調べる時間のぶん、ゲージを先に進めておく割合
const COLLECT_SHARE : float = 0.2

static func is_warm() -> bool:
	return _warm

## 読み込む順番を作りはじめる(実際に調べるのは step の中で、少しずつ)
static func begin() -> void:
	_queue.clear()
	_queue_index = 0
	_seen.clear()
	_stack.clear()
	_roots_left.assign(WEB_ROOTS if _WebBuild.is_web() else ROOTS)
	_total = 0
	_collecting = true

## 依存されるものが先に来るように並べる(後で読む親は、もう読んだものを使うので速い)。
## 再帰の代わりに、自分で道筋(_stack)を持って、決めた時刻まで進める
static func _collect_until(deadline : int) -> void:
	while Time.get_ticks_usec() < deadline:
		if _stack.is_empty():
			if _roots_left.is_empty():
				_collecting = false
				_total = _queue.size()
				return
			_enter(_roots_left.pop_front())
			continue
		var top : Array = _stack.back()
		var deps : PackedStringArray = top[1]
		if top[2] < deps.size():
			var dep := deps[top[2]]
			top[2] += 1
			_enter(dep)
		else:
			_stack.pop_back()
			_queue.append(top[0])

static func _enter(path : String) -> void:
	if path == "" or _seen.has(path) or not ResourceLoader.exists(path):
		return
	if path.get_extension() in ["gd", "gdshader", "gdshaderinc"]:
		return # スクリプトとシェーダーは、使うシーンと一緒に読み込まれる(名前で別に読むと、同じクラスが2つできることがある)
	_seen[path] = true
	var deps := PackedStringArray()
	for dep in ResourceLoader.get_dependencies(path):
		var dep_path : String = dep.get_slice("::", 2) if dep.contains("::") else dep
		if dep_path.begins_with("uid://"):
			var id := ResourceUID.text_to_id(dep_path)
			dep_path = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
		if dep_path != "":
			deps.append(dep_path)
	_stack.append([path, deps, 0])

## usec マイクロ秒ぶん読み込みを進める。進み具合(0〜1)を返す。全部読み終わったら 1
static func step(usec : int) -> float:
	var start := Time.get_ticks_usec()
	if _collecting:
		_collect_until(start + usec)
		if _collecting:
			return COLLECT_SHARE * float(_seen.size()) / (_seen.size() + 400.0) # 全部の数はまだ分からない
		return COLLECT_SHARE
	while _queue_index < _queue.size() and Time.get_ticks_usec() - start < usec:
		var path := _queue[_queue_index]
		_queue_index += 1
		if _held.has(path):
			continue
		var res := ResourceLoader.load(path)
		if res:
			_held[path] = res
	if _queue_index >= _queue.size():
		_queue.clear()
		_queue_index = 0
		_warm = true
		return 1.0
	var remaining := _queue.size() - _queue_index
	return COLLECT_SHARE + (1.0 - COLLECT_SHARE) * (1.0 - float(remaining) / maxf(_total, 1))

## 持っているリソース(シーンなら、すぐに切り替えに使える)
static func get_cached(path : String) -> Resource:
	return _held.get(path)
