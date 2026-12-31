extends Node
class_name ForbiddenDirector
## 「倒してはいけない敵」を、ステージの途中に足す(全難易度: EASY / NORMAL / HARD / ANOTHER・二周目・旧難易度も)。StageRunner が付ける。
##   BAIT   … 撃つと追尾弾がばらまかれる敵。作り直した EASY / NORMAL は、タイムラインに入っているので、ここでは足さない
##   BOMB   … 敵が多いところ(画面に雑魚が一定数いるとき)の真ん中に紛れて出る。撃つと、大きな爆弾が散らばって、少しして破裂して輪になる(イグナイトの反射弾が当たっても撃ち返す)
##   HUNTER … 自機の近くの壁際に居座る。眠っているあいだは動かず、目覚めると自機を追いかけて、遅い鞭弾を撃つ。しばらくすると帰る。
##            撃つと、輪が広がって止まり、全方位から自機へ狭まる(追い詰める撃ち返し)
## 出す間隔と数は、難易度で変わる(下の表。EASY, NORMAL, HARD, ANOTHER の順)。ボス・中ボス・小ボスがいるあいだ、ボスの警告のあとは出さない。
## 乱数は使わない(リプレイで同じように出るように)。自機・敵の位置と、時間だけで決める

const _PracticeRun := preload("res://Component/Practice/practice_run.gd")
const SCENE_BAIT := "res://GameScene/Enemy/Zako/forbidden.tscn"
const SCENE_BOMB := "res://GameScene/Enemy/Zako/forbidden_bomb.tscn"
const SCENE_HUNTER := "res://GameScene/Enemy/Zako/forbidden_hunter.tscn"
const MOVE_BAIT := "res://Resources/MovePatterns/Revised/rv_forbidden_drift.tres"
## 出す面(シーンのファイル名)
const STAGES : Array[String] = ["stage2.tscn", "stage3.tscn", "stage4.tscn"]

## 最初に出すまで・次に出すまでの間隔(秒)。EASY, NORMAL, HARD, ANOTHER の順
const FIRST_AT : Array[float] = [34.0, 30.0, 26.0, 22.0]
const BAIT_EVERY : Array[float] = [0.0, 0.0, 52.0, 42.0] # EASY / NORMAL は、作り直したタイムラインに入っている
const BOMB_EVERY : Array[float] = [75.0, 62.0, 50.0, 40.0]
const HUNTER_EVERY : Array[float] = [95.0, 78.0, 62.0, 48.0]
## 1つの面で出す数の上限
const BOMB_MAX : Array[int] = [1, 2, 2, 3]
const HUNTER_MAX : Array[int] = [1, 1, 2, 3]
## 爆弾を出すのに要る、画面の雑魚の数
const CROWD_NEEDED := 6
## ボスの警告より、この秒数前までしか出さない
const BEFORE_BOSS := 12.0

var runner : StageRunner
var _t : float = 0.0
var _next_bait : float = 0.0
var _next_bomb : float = 0.0
var _next_hunter : float = 0.0
var _bombs : int = 0
var _hunters : int = 0
var _d : int = 0
var _warning_at : float = -1.0
## 二周目の4面に足す、撃ち返しの敵を出す時刻(ステージの秒)と、次に出す番号
const LOOP2_STAGE4_BAIT_AT : Array[float] = [16.0, 30.0, 44.0, 58.0, 72.0, 86.0, 100.0, 124.0, 160.0, 182.0]
## 出る横の位置のずれ(画面の中央から。左右に散らす)
const LOOP2_BAIT_X : Array[float] = [-96.0, 72.0, -40.0, 108.0, -120.0, 36.0, -72.0, 96.0, -24.0, 60.0]
var _extra : int = 0
var _extra_ready_at : float = 0.0
var _stage4_loop2 : bool = false

## この場面で使うか(出撃したゲームの、2〜4 面。プラクティスと、プレビューなどは使わない)
static func applies(tree : SceneTree) -> bool:
	var scene := tree.current_scene
	if scene == null or not scene is GameManager or scene.scene_file_path.get_file() not in STAGES:
		return false
	return not _PracticeRun.active

func _ready() -> void:
	_d = clampi(DifficultyTuning.chosen(), 0, 3)
	var loop_bump := 0.85 if RunConfig.loop >= 2 else 1.0
	var first := FIRST_AT[_d] * loop_bump
	_next_bait = first + 6.0
	_next_bomb = first
	_next_hunter = first + 12.0
	_stage4_loop2 = RunConfig.loop >= 2 and get_tree().current_scene.scene_file_path.get_file() == "stage4.tscn"
	if runner:
		_warning_at = runner.signal_time("warning")

func _physics_process(delta : float) -> void:
	if runner == null or not is_instance_valid(runner):
		return
	_t = runner.stage_time
	if _t <= 0.0 or get_tree().paused:
		return
	if _warning_at > 0.0 and _t > _warning_at - BEFORE_BOSS:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var enemies := _zako()
	if _boss_present():
		return
	# 二周目の4面: 撃ち返しの敵を、決まった時刻に 10 体足す(ボスがいて出せなかったぶんは、間をあけて順に出す)
	if _stage4_loop2 and _extra < LOOP2_STAGE4_BAIT_AT.size() and _t >= maxf(LOOP2_STAGE4_BAIT_AT[_extra], _extra_ready_at):
		var event := _event(SCENE_BAIT, load(MOVE_BAIT) as MovePattern)
		event.offset = Vector2(LOOP2_BAIT_X[_extra], 0.0)
		_spawn(event, SCENE_BAIT)
		_extra += 1
		_extra_ready_at = _t + 3.0
		return
	if BAIT_EVERY[_d] > 0.0 and _t >= _next_bait and not DifficultyTuning.rage_enabled():
		_next_bait = _t + BAIT_EVERY[_d]
		_spawn_bait(player)
		return
	if _bombs < BOMB_MAX[_d] and _t >= _next_bomb and enemies.size() >= CROWD_NEEDED:
		_next_bomb = _t + BOMB_EVERY[_d]
		_bombs += 1
		_spawn_bomb(enemies)
		return
	if _hunters < HUNTER_MAX[_d] and _t >= _next_hunter:
		_next_hunter = _t + HUNTER_EVERY[_d]
		_hunters += 1
		_spawn_hunter(player)

## 画面の中の雑魚
func _zako() -> Array[Enemy]:
	var out : Array[Enemy] = []
	var view := CameraView.visible_rect(get_tree().current_scene as CanvasItem)
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Enemy
		if e == null or e._is_dead or e.is_midboss or e.boss_reach_time >= 0.0 or e.has_meta(&"mini_boss") \
				or e.has_meta(&"forbidden") or GroundUnit.is_ground(e) or not view.grow(-12.0).has_point(e.global_position):
			continue
		out.append(e)
	return out

## ボス・中ボス・小ボスか、イグナイトの場面の敵がいるか(1つずつ見せたいので、重ねない)
func _boss_present() -> bool:
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Enemy
		if e and not e._is_dead and (e.is_midboss or e.boss_reach_time >= 0.0 or e.has_meta(&"mini_boss") or e.has_meta(&"ignite_scene")):
			return true
	return false

func _event(scene_path : String, pattern : MovePattern) -> SpawnEvent:
	var event := SpawnEvent.new()
	event.enemy_scene = load(scene_path) as PackedScene
	event.move_pattern = pattern
	event.power_drop_chance = 0.0
	event.tag = "forbidden" # 名前を付けると、作り直した EASY / NORMAL でも「怒らない」
	return event

func _step(target : Vector2, duration : float, wait_after : float = 0.0, relative : bool = false) -> MoveStep:
	var step := MoveStep.new()
	step.target = target
	step.relative = relative
	step.duration = duration
	step.wait_after = wait_after
	step.x_trans = Tween.TRANS_SINE
	step.y_trans = Tween.TRANS_SINE
	return step

# ---------------------------------------------------------------- 基本型

func _spawn_bait(player : Node2D) -> void:
	var event := _event(SCENE_BAIT, load(MOVE_BAIT) as MovePattern)
	# 自機の反対側から降りてくる(ふらふら漂って、自機の近くを通る)
	event.offset = Vector2(60.0 if player.global_position.x < CameraView.visible_rect(get_tree().current_scene as CanvasItem).get_center().x else -60.0, 0.0)
	_spawn(event, SCENE_BAIT)

# ---------------------------------------------------------------- 爆弾型

## 敵の群れの重心に、にじむように出て、ゆっくり下がり、やがて消える
func _spawn_bomb(enemies : Array[Enemy]) -> void:
	var sum := Vector2.ZERO
	for e in enemies:
		sum += e.global_position
	var view := CameraView.visible_rect(get_tree().current_scene as CanvasItem)
	var at := sum / enemies.size()
	at.x = clampf(at.x, view.position.x + 36.0, view.end.x - 36.0)
	at.y = clampf(at.y, view.position.y + 50.0, view.position.y + view.size.y * 0.55)
	var pattern := MovePattern.new()
	pattern.start_position = at
	pattern.steps.assign([_step(Vector2(0.0, 36.0), 7.0, 0.0, true), _step(Vector2(0.0, 60.0 + view.size.y), 9.0, 0.0, true)])
	var enemy := _spawn(_event(SCENE_BOMB, pattern), SCENE_BOMB)
	_fade_in(enemy)

# ---------------------------------------------------------------- 追跡型

## 自機のいる側の壁際、自機より少し上に居座る(逃げ場を狭める)。眠って、目覚めたら追いかけ、やがて帰る
func _spawn_hunter(player : Node2D) -> void:
	var view := CameraView.visible_rect(get_tree().current_scene as CanvasItem)
	var left := player.global_position.x < view.get_center().x
	var x := view.position.x + 26.0 if left else view.end.x - 26.0
	var y := clampf(player.global_position.y - 150.0, view.position.y + 70.0, view.position.y + view.size.y * 0.6)
	var pattern := MovePattern.new()
	pattern.start_position = Vector2(x, view.position.y - 24.0)
	var chase := MoveStep.new()
	chase.mode = MoveStep.Mode.CHASE
	chase.duration = 16.0
	chase.chase_speed = [52.0, 56.0, 62.0, 70.0][_d]
	chase.chase_turn_rate = [45.0, 50.0, 58.0, 66.0][_d]
	pattern.steps.assign([_step(Vector2(x, y), 1.6, 3.0), chase, _step(Vector2(x, view.position.y - 80.0), 3.5)])
	_spawn(_event(SCENE_HUNTER, pattern), SCENE_HUNTER)

# ---------------------------------------------------------------- 共通

## 出して、出てきた敵を返す(StageRunner.spawn は返さないので、数の増えた敵から探す)
func _spawn(event : SpawnEvent, scene_path : String) -> Enemy:
	var before := get_tree().get_nodes_in_group("enemy")
	runner.spawn(event, 0)
	for node in get_tree().get_nodes_in_group("enemy"):
		if node is Enemy and not before.has(node) and node.scene_file_path == scene_path:
			node.set_meta(&"forbidden", true)
			return node
	return null

func _fade_in(enemy : Enemy) -> void:
	if enemy == null:
		return
	enemy.modulate.a = 0.0
	var tween := enemy.create_tween()
	tween.tween_property(enemy, "modulate:a", 1.0, 0.8)
