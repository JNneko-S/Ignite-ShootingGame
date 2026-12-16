extends Node
## レーザーを撃つ敵の動き。敵(Enemy)の子に置く。
## 画面の中の決めた場所へ入ってきて、子の BeamShooter を撃つ。
##   ・Volleys が 1 以上: その回数だけ撃って、来た方へ帰る
##   ・Volleys が 0: 倒されるまで居座る(ビームは BeamShooter が自分でくり返す)
## 出る場所は、画面の大きさに対する割合(0〜1)。隊列(SpawnEvent の Count)は、Slot Step ずつずれる。

@export var slot : Vector2 = Vector2(0.5, 0.2)
@export var slot_step : Vector2 = Vector2.ZERO
## 入ってくる前の位置(出る場所からのずれ。px)
@export var from : Vector2 = Vector2(0, -200)
@export var enter_time : float = 0.8
@export var volleys : int = 2

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var enemy := get_parent() as Enemy
	if enemy == null or not is_inside_tree():
		return
	var view := CameraView.visible_rect(enemy)
	var target := view.position + view.size * (slot + slot_step * enemy.unit_index)
	enemy.global_position = target + from
	var tween := enemy.create_tween()
	tween.tween_property(enemy, "global_position", target, enter_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	if volleys <= 0:
		return
	var beams := enemy.find_children("*", "BeamShooter", true, false)
	for i in volleys:
		var wait := 0.0
		for beam : BeamShooter in beams:
			beam.start_beam()
			wait = maxf(wait, beam.warn_time + beam.fire_time + beam.rest_time)
		await get_tree().create_timer(wait, false).timeout
	var leave := enemy.create_tween()
	leave.tween_property(enemy, "global_position", target + from, enter_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await leave.finished
	enemy.queue_free()
