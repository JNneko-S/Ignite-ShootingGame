extends Node
class_name TrainCarryOver
## 2面: 通過する大型列車で壊したレーザー砲台を、ボス戦の列車へ持ち越す部品。列車(Enemy)の子に置く。
##   RESET  : ステージの最初に、壊した記録を消す(ステージのシーンに置く)
##   RECORD : 通過する列車に置く。Part Names の部位が壊れたら記録する(壊れたあと、煙を出し続ける)
##   APPLY  : ボス戦の列車に置く。記録のある部位は、最初から壊れていて、段階が変わっても直らない
##            (その部位のレーザーは、持ち主が壊れているので撃たない)
## 記録は static なので、リプレイの再生でも、同じ遊び方なら同じになる。

enum Mode { RESET, RECORD, APPLY }
@export var mode : Mode = Mode.RECORD
## 持ち越す部位(列車の VisualRoot の中の EnemyPart の名前)
@export var part_names : PackedStringArray = ["Part_m_mid", "Part_w3_l", "Part_w3_r"]
## RECORD のとき、列車の通常の砲口(弾を撃つもの)を止める。レーザーだけで戦う通過列車にする
@export var silence_guns : bool = false
## レーザー砲台のHP(PartsDefeat の倍率をかけたあとに、この値にそろえる。0 なら変えない)
@export var laser_part_hp : int = 4000

## 壊した部位の名前 → true
static var broken : Dictionary = {}

static func broken_count() -> int:
	return broken.size()

func _ready() -> void:
	match mode:
		Mode.RESET:
			broken.clear()
		Mode.RECORD:
			_set_hp.call_deferred()
			_record.call_deferred()
		Mode.APPLY:
			_set_hp.call_deferred()
			_apply.call_deferred()

func _set_hp() -> void:
	if laser_part_hp <= 0:
		return
	for part_name in part_names:
		var part := _find_part(part_name)
		if part:
			part.max_hp = laser_part_hp
			part.hp = laser_part_hp

func _find_part(part_name : String) -> EnemyPart:
	return get_parent().find_child(part_name, true, false) as EnemyPart

func _record() -> void:
	if silence_guns:
		for node in get_parent().find_children("*", "EnemyShooter", true, false):
			node.enabled = false
			node.stop()
	for part_name in part_names:
		var part := _find_part(part_name)
		if part == null:
			continue
		part.destroyed_look = EnemyPart.DestroyedLook.DARKEN
		part.destroyed.connect(func(p : EnemyPart) -> void:
			broken[part_name] = true
			_add_smoke(p))

func _apply() -> void:
	await get_tree().create_timer(0.4, false).timeout # 部位や、ボスの段階の管理が、準備できるのを待つ
	if not is_inside_tree():
		return
	for part_name in part_names:
		if not broken.has(part_name):
			continue
		var part := _find_part(part_name)
		if part == null or part.is_destroyed():
			continue
		part.set_meta(&"permanent_break", true)
		part.destroyed_look = EnemyPart.DestroyedLook.DARKEN
		part.break_explosion_scale = 0.0 # 最初から壊れている: 爆発もスコアも出さない
		part.break_score = 0
		part.call("_destroy")
		_add_smoke(part)

## 壊れた部位から、煙が昇り続ける(光が消えて、煙だけが残る)
static func _add_smoke(part : Node2D) -> void:
	if not is_instance_valid(part):
		return
	var smoke := CPUParticles2D.new()
	smoke.z_index = 6
	smoke.amount = 10
	smoke.lifetime = 1.6
	smoke.local_coords = false
	smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 6.0
	smoke.direction = Vector2(0, -1)
	smoke.spread = 25.0
	smoke.gravity = Vector2.ZERO
	smoke.initial_velocity_min = 14.0
	smoke.initial_velocity_max = 30.0
	smoke.scale_amount_min = 0.12
	smoke.scale_amount_max = 0.26
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.7))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = ramp
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	smoke.texture = tex
	var fade := Gradient.new()
	fade.set_color(0, Color(0.35, 0.33, 0.33, 0.75))
	fade.set_color(1, Color(0.12, 0.12, 0.12, 0.0))
	smoke.color_ramp = fade
	part.add_child(smoke)
