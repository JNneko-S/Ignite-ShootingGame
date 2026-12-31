extends Node
class_name PlayTelemetry
## 遊んだ記録(計測)。ステージ作りの研究用。画面には何も出さず、ゲームの動きにも影響しない(読むだけ)。
##   - 保存先: user://telemetry/ステージ名_日時.jsonl(1行1件の JSON。自分のパソコンの中だけ。外には送らない)
##   - リプレイの再生中は記録しない(同じ内容が重なるため)
##   - 一定間隔の記録(k:"s") と、出来事の記録(hit / ign / boss / end)を、ステージの時間(t)つきで書く
## 集計は tools/telemetry_report.gd(コマンドは、そのファイルの先頭にある)。
## 切るとき: GameManager の add_child(PlayTelemetry.new()) をコメントにする。

const SAMPLE_FRAMES : int = 30 # 0.5秒ごと
const NEAR_R1 : float = 50.0
const NEAR_R2 : float = 100.0
const DIR : String = "user://telemetry"

var player : Player
var runner : StageRunner
var game_manager : GameManager
var _file : FileAccess
var _frame : int = 0
var _graze_since : int = 0
var _reflect_since : int = 0
var _hits : int = 0
var _grazes : int = 0
## 敵の instance id → シーン名。撃った敵が倒れたあとに弾が当たっても、原因が分かるように覚えておく
var _shooters : Dictionary = {}

func _ready() -> void:
	if Replay.is_playing() or DebugTools.pending_start_time > 0.0:
		return # リプレイと、途中からの練習は記録しない
	player = get_tree().get_first_node_in_group("player") as Player
	runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	game_manager = get_parent() as GameManager
	if player == null:
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	var stage_name := "stage"
	if runner and runner.stage:
		stage_name = runner.stage.resource_path.get_file().get_basename()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	_file = FileAccess.open("%s/%s_%s.jsonl" % [DIR, stage_name, stamp], FileAccess.WRITE)
	if _file == null:
		return
	_write({
		"k": "start", "stage": stage_name, "difficulty": DifficultyTuning.chosen(),
		"lives": player.lives, "version": ProjectSettings.get_setting("application/config/version", ""),
		"layout": _layout_id(runner),
	})
	player.damaged.connect(_on_damaged)
	player.grazed.connect(func(_n : int) -> void:
		_graze_since += 1
		_grazes += 1)
	player.ignite_toggled.connect(_on_ignite_toggled)
	player.game_over.connect(func() -> void: _write({"k": "game_over"}))
	player.respawned.connect(func() -> void: _write({"k": "respawn"}))
	if player.ignite_aura:
		player.ignite_aura.reflected.connect(func(_at : Vector2) -> void: _reflect_since += 1)
	if runner:
		runner.boss_spawned.connect(func(_enemy : Enemy, boss_name : String, _th : Array[float]) -> void:
			_write({"k": "boss", "name": boss_name}))

func _physics_process(_delta : float) -> void:
	if _file == null or not is_instance_valid(player):
		return
	_frame += 1
	if _frame % 6 == 0:
		_remember_shooters()
	if _frame % SAMPLE_FRAMES != 0:
		return
	var near := _near_counts(player.global_position)
	_write({
		"k": "s", "x": snappedf(player.global_position.x, 1.0), "y": snappedf(player.global_position.y, 1.0),
		"lives": player.lives, "ign": player.is_igniting, "bul": near[0], "n1": near[1], "n2": near[2],
		"en": get_tree().get_nodes_in_group("enemy").size(),
		"gz": _graze_since, "rf": _reflect_since,
		"score": game_manager.score if game_manager else 0,
	})
	_graze_since = 0
	_reflect_since = 0

## [画面の敵弾の数(ノード+C++), 自機から 50px 以内, 100px 以内]
func _near_counts(at : Vector2) -> Array:
	var all := get_tree().get_nodes_in_group("enemy_bullet")
	var n1 := 0
	var n2 := 0
	for node in all:
		var d := (node as Node2D).global_position.distance_to(at)
		if d <= NEAR_R2:
			n2 += 1
			if d <= NEAR_R1:
				n1 += 1
	var cpp_positions := BulletServerHost.positions_in(get_tree())
	for pos in cpp_positions:
		var d := pos.distance_to(at)
		if d <= NEAR_R2:
			n2 += 1
			if d <= NEAR_R1:
				n1 += 1
	return [all.size() + cpp_positions.size(), n1, n2]

func _on_damaged() -> void:
	_hits += 1
	var near := _near_counts(player.global_position)
	var cause := _hit_cause()
	_write({
		"k": "hit", "x": snappedf(player.global_position.x, 1.0), "y": snappedf(player.global_position.y, 1.0),
		"lives": player.lives, "ign": player.is_igniting, "bul": near[0], "n1": near[1], "n2": near[2], "cause": cause,
	})

func _on_ignite_toggled(on : bool) -> void:
	_write({"k": "ign", "on": on, "lv": game_manager.ignite_level_in_use if game_manager else 0,
		"gauge": snappedf(game_manager.ignite.ratio(), 0.01) if game_manager and game_manager.ignite else 0.0})

func _exit_tree() -> void:
	if _file == null:
		return
	_write({"k": "end", "hits": _hits, "grazes": _grazes, "score": game_manager.score if game_manager else 0})
	_file.close()
	_file = null

func _write(data : Dictionary) -> void:
	if _file == null:
		return
	data["t"] = snappedf(runner.stage_time, 0.01) if runner else 0.0
	data["f"] = GameClock.frames()
	_file.store_line(JSON.stringify(data))
	_file.flush()

## ステージ構成の版(ステージ資源ファイルの MD5 の先頭 8 桁)。構成を変えたあとの記録と、前の記録を分けて集計できる
func _layout_id(stage_runner : StageRunner) -> String:
	if stage_runner == null or stage_runner.stage == null:
		return ""
	return FileAccess.get_md5(stage_runner.stage.resource_path).substr(0, 8)

func _remember_shooters() -> void:
	for node in get_tree().get_nodes_in_group("enemy"):
		if node is Node and (node as Node).scene_file_path != "":
			_shooters[node.get_instance_id()] = (node as Node).scene_file_path.get_file()

## 被弾の原因: 「撃った敵のシーン<弾のシーン」。撃った敵が分からない弾(撃ち返し・分裂)は「?<弾のシーン」
func _hit_cause() -> String:
	var bullet : Node = null
	var hurtbox := player.get_node_or_null("Hurtbox") as Hurtbox
	if hurtbox and is_instance_valid(hurtbox.last_hitbox):
		bullet = hurtbox.last_hitbox
	if bullet == null: # 当たった弾が消えていたら、自機にいちばん近い弾
		var best := 40.0
		for node in get_tree().get_nodes_in_group("enemy_bullet"):
			var d := (node as Node2D).global_position.distance_to(player.global_position)
			if d < best:
				best = d
				bullet = node
	if bullet == null:
		if not BulletServerHost.positions_in(get_tree()).is_empty():
			return "cpp_bullet"
		return ""
	var shooter := "?"
	var id : int = int(bullet.get("source_id")) if bullet.get("source_id") != null else 0
	if id != 0:
		if is_instance_valid(instance_from_id(id)) and (instance_from_id(id) as Node).scene_file_path != "":
			shooter = (instance_from_id(id) as Node).scene_file_path.get_file()
		elif _shooters.has(id):
			shooter = String(_shooters[id])
	var scene_name : String = bullet.scene_file_path.get_file() if bullet.scene_file_path != "" else String(bullet.name)
	return "%s<%s" % [shooter, scene_name]
