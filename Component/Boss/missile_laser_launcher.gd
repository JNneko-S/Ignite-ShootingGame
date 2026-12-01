extends Node
class_name MissileLaserLauncher
## ボスの主な砲口が、名前が Trigger Prefix で始まる弾幕(目印)を撃ち始めたら、ミサイルレーザー(MissileLaser)を何発か撃ち出す。
## ボス(Enemy)の子に置く。

## 目印の弾幕の名前(ファイル名の始まり)
@export var trigger_prefix : String = "fin_hydra_missile"
## 撃ち出す位置(ボスから見たずれ)。順に使う
@export var muzzles : Array[Vector2] = [Vector2(-70, 30), Vector2(70, 30), Vector2(-130, 0), Vector2(130, 0), Vector2(0, 50)]
## 難易度(EASY, NORMAL, HARD, ANOTHER)ごとの数と、1発ごとの間(秒)
@export var counts : Array[int] = [2, 3, 4, 5]
@export var gap : float = 0.35

var _enemy : Enemy

func _ready() -> void:
	_enemy = get_parent() as Enemy
	_connect.call_deferred()

func _connect() -> void:
	if _enemy == null:
		return
	var main := _enemy.get_node_or_null("EnemyShooterComponent") as EnemyShooter
	if main:
		main.pattern_started.connect(_on_pattern)

func _on_pattern(pattern : ShotPattern) -> void:
	if pattern == null or not pattern.resource_path.get_file().begins_with(trigger_prefix):
		return
	_launch()

func _launch() -> void:
	var count : int = counts[clampi(DifficultyTuning.chosen(), 0, counts.size() - 1)]
	var scale := _enemy.global_scale.x
	for i in count:
		if i > 0:
			await get_tree().create_timer(gap, false).timeout
		if not is_instance_valid(_enemy) or _enemy._is_dead:
			return
		var offset : Vector2 = muzzles[i % muzzles.size()] * scale
		var from := _enemy.global_position + offset
		# 外向き・やや下へ撃ち出し、左側は反時計回り、右側は時計回りに巻く
		var side := -1.0 if offset.x < 0.0 else 1.0
		var dir := Vector2(side * 0.8, 0.6).normalized() if absf(offset.x) > 1.0 else Vector2.DOWN
		MissileLaser.launch(get_tree(), from, dir, _enemy, -side)
		Explosion.spawn(get_tree(), Explosion.WAVE, from, 0.8) # 撃ち出したところの光
