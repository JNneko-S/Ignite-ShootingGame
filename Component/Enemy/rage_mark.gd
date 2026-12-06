extends Node2D
class_name RageMark
## 雑魚が「怒った」印(作り直した EASY / NORMAL)。放っておいた雑魚の撃つ間が詰まり始めたら、EnemyShooter が敵の子に付ける。
##   ・敵の体から、ドット絵の赤い炎が燃え上がる: この敵は怒っている
##   ・怒りが進むほど、炎が大きく濃くなる(満タンで、弾幕の嵐。もう詰まらない)。満タンになると、激しく燃えて黄色い芯が出る

## 輪の大きさ(px)と色
@export var radius : float = 15.0
@export var color : Color = Color(1.0, 0.18, 0.12)

var _age : float = 0.0
var _enemy : Enemy

func _ready() -> void:
	show_behind_parent = true # 敵の絵の後ろ
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # ドットのまま拡大する
	_enemy = get_parent() as Enemy

func _process(delta : float) -> void:
	_age += delta
	queue_redraw()

## どれだけ怒りが進んだか(0 〜 1。1 で弾幕の嵐)
func progress() -> float:
	if _enemy == null or not is_instance_valid(_enemy):
		return 0.0
	var scale_now := DifficultyTuning.rage_interval_scale(_enemy.alive_time)
	return clampf((DifficultyTuning.rage_calm() - scale_now) / (DifficultyTuning.rage_calm() - DifficultyTuning.rage_storm()), 0.0, 1.0)

func _draw() -> void:
	var t := progress()
	# 付いた瞬間は、ぱっと明るくなる。満タンになると、黄色い芯の混じる炎が激しくちらつく
	var pop := maxf(0.0, 1.0 - _age * 3.0)
	var flicker := 0.85 + 0.15 * sin(_age * (24.0 if t >= 0.99 else 12.0))
	var tone := Color(1.0, 0.75, 0.2) if t >= 0.99 else color
	MarkAura.draw(self, MarkAura.frames("rage", tone, t, true), _age * (1.5 if t >= 0.99 else 1.0), minf(flicker * (0.65 + 0.35 * t) + pop, 1.2))
