extends Node
## Sea Ice Stage(Extra ステージ)の、隠し機体 COMPASS:32 の解禁。ステージに置く。
## ステージの最後のボス(レピド)を、ボス戦のあいだ一度も撃墜されずに倒したら、解禁する(Achievements.unlock_ship)。
## Extra ステージに着いたら、実績「出航する時」も解除する。
## ボス戦の始まり = 最後に出てきたボス(中ボスのあとに出るレピド)。そこからの撃墜の数を見る。

## ShipData.unlock_id と、知らせに出す名前
@export var ship_id : String = "compass"
@export var ship_label : String = "COMPASS:32"

var _deaths_at_boss : int = -1
## このステージで、一度でも無敵(デバッグの無敵・アシストの無敵)にしたか。したら解禁しない
var _invincible_used : bool = false

func _process(_delta : float) -> void:
	if not _invincible_used and Player.no_damage():
		_invincible_used = true

func _ready() -> void:
	Achievements.unlock("extra_reach") # Extra ステージに着いた(実績「出航する時」)
	_connect.call_deferred()

func _connect() -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner == null:
		return
	runner.boss_spawned.connect(func(_enemy : Enemy, _name : String, _thresholds : Array[float]) -> void:
		_deaths_at_boss = _deaths())
	runner.final_boss_defeated.connect(_on_final_boss_defeated)

func _deaths() -> int:
	var gm := get_tree().current_scene as GameManager
	return gm.death_count if gm else -1

func _on_final_boss_defeated() -> void:
	if _invincible_used or Player.no_damage():
		return # 無敵を使ったプレイでは、解禁しない
	if _deaths_at_boss < 0 or _deaths() != _deaths_at_boss:
		return
	Achievements.unlock_ship(ship_id, ship_label)
