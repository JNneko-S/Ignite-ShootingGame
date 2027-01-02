extends Hitbox
class_name ContactHitbox
## 触れているあいだ当たり続ける Hitbox(ボスの体当たり・噴射の炎など)。
## 子の CollisionShape2D が全部、当たりの形になる(1つは "CollisionShape2D" という名前にしておく)。
## Active を切り替えると、全ての形が一緒に入/切される。
## 触れたままでも、自機の無敵が切れたらまた当たる。
## 敵の弾ではないので、Damage Source Type を Trap にすると、グレイズにならず、イグナイトでも消えない。

## はじめから当たるか(ボスの技で使うときは、オフにしておいて、技の間だけ部品がオンにする)
@export var start_active : bool = true
## 触れ続けているときに、何秒ごとに当てるか
@export var hit_interval : float = 0.1
## true なら、イグナイト中やゲージ残量に関係なく接触で即撃破にする(ディザスター・Union・ヌクレオの高速撃破対策)
@export var lethal_contact : bool = false

## ボスに接触即死用の ContactHitbox を簡単に取り付けるヘルパー(撃破時に自動で無効化)
static func attach_lethal(enemy : Enemy, shape : Shape2D, offset : Vector2 = Vector2.ZERO, active_immediately : bool = true) -> ContactHitbox:
	if enemy == null or shape == null:
		return null
	var box := ContactHitbox.new()
	box.name = "LethalContactHitbox"
	box.collision_layer = 32
	box.collision_mask = 16
	box.damage = 1
	box.damage_source_type = Hitbox.DamageSourceType.Trap
	box.start_active = active_immediately
	box.lethal_contact = true
	var col := CollisionShape2D.new()
	col.name = "CollisionShape2D"
	col.position = offset
	col.shape = shape
	box.add_child(col)
	enemy.add_child.call_deferred(box)
	enemy.died.connect(func(_e : Enemy) -> void:
		if is_instance_valid(box):
			box.set_active(false))
	return box

var _active : bool = false
var _hit_timer : float = 0.0

var _applied : bool = false

func _ready() -> void:
	set_active(start_active)

## 当たりを入/切する
func set_active(on : bool) -> void:
	if on == _active and _applied:
		return
	_active = on
	_applied = true
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", not on)

func is_hitting() -> bool:
	return _active

func _physics_process(delta : float) -> void:
	_hit_timer -= delta
	if not _active or _hit_timer > 0.0:
		return
	_hit_timer = hit_interval
	for area in HitOrder.sorted(get_overlapping_areas()): # 順番を決める(実行するたびに変わらないように)
		if area is Hurtbox:
			area._apply_damage(self)
