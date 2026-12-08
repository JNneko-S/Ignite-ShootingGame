extends Node
## EMERALD DOOM のビットを動かし、本体の弾幕に合わせて撃たせる。ボス(Enemy)の子に置く。
## 本体の順番に撃つ弾幕で、「本体だけ」「ビットだけ」「両方同時」の3種類の番を切り替える:
##   本体だけ   … ATTACKS にない弾幕。ビットは本体に寄って暗くなり、撃たない
##   ビットだけ … 目印の弾幕(ed_turn_*。本体は撃たない)。ビットが開いて光り、本体は少し暗くなる
##   両方同時   … ATTACKS にある本体の弾幕。本体もビットも光る
## 時間は物理フレームで数える(リプレイで同じ動きになる)。
## 並び方。ORBIT: 本体のまわりを回る / WIDE: 左右に2機ずつ開く / ROW: 本体の少し下に横一列 / DOCK: 本体に寄せて休む / LISSAJOUS: 本体の下で 2:3 のリサージュ曲線を描く
enum Form { ORBIT, WIDE, ROW, DOCK, LISSAJOUS }

const DIR := "res://Resources/ShotPatterns/EmeraldDoom/"
## 本体の弾幕のファイル名 → [並び方, 回る速さ(度/秒), 回る半径, 1・3機目の弾幕, 2・4機目の弾幕]
## (WIDE のときは、左の2機が前の弾幕、右の2機が後の弾幕)
const ATTACKS := {
	"ed_hibachi_cross": [Form.ORBIT, 45.0, 112.0, "ed_bit_needle_a", "ed_bit_needle_b"],
	"ed_hibachi_bloom": [Form.WIDE, 0.0, 0.0, "ed_bit_rain_a", "ed_bit_rain_b"],
	"ed_turn_needle": [Form.ORBIT, 55.0, 112.0, "ed_bit_fan_a", "ed_bit_fan_b"],
	"ed_turn_cross": [Form.WIDE, 0.0, 0.0, "ed_bit_cross_l", "ed_bit_cross_r"],
	"ed_turn_cage": [Form.ORBIT, 36.0, 112.0, "ed_bit_cage_a", "ed_bit_cage_b"],
	"ed_turn_sudare": [Form.ROW, 0.0, 0.0, "ed_bit_sudare_a", "ed_bit_sudare_b"],
	"ed_turn_lissajous": [Form.LISSAJOUS, 52.0, 0.0, "ed_bit_lissajous", "ed_bit_lissajous_b"],
	"ed_scatter": [Form.ORBIT, 40.0, 96.0, "ed_bit_needle_a", "ed_bit_needle_b"],
	"ed_cross_core": [Form.WIDE, 0.0, 0.0, "ed_bit_cross_l", "ed_bit_cross_r"],
	"ed_cage_core": [Form.ORBIT, 36.0, 108.0, "ed_bit_cage_a", "ed_bit_cage_b"],
	"ed_doom": [Form.ORBIT, 90.0, 100.0, "ed_bit_rain_a", "ed_bit_rain_b"],
	"ed_sudare": [Form.ROW, 0.0, 0.0, "ed_bit_sudare_a", "ed_bit_sudare_b"],
}
const WIDE_SPOTS : Array[Vector2] = [Vector2(-150, 6), Vector2(-88, 56), Vector2(88, 56), Vector2(150, 6)]
const ROW_SPOTS : Array[Vector2] = [Vector2(-150, 34), Vector2(-62, 66), Vector2(62, 66), Vector2(150, 34)]
const DOCK_SPOTS : Array[Vector2] = [Vector2(-62, -34), Vector2(-42, 50), Vector2(42, 50), Vector2(62, -34)]

@export var main_shooter : EnemyShooter
## ビット(子に EnemyShooter を持つ Node2D)
@export var bits : Array[Node2D] = []
## 息継ぎ: 攻撃を Breath Every 秒撃つごとに、本体とビットがそろって Breath Length 秒だけ撃たない。
## 弾の帯に太い切れ目ができて、低速移動を使わなくても抜けられる(Breath Length が 0 なら入れない)
@export var breath_every : float = 2.9
@export var breath_length : float = 0.45
## ビットが画面の左右からはみ出さないための余白(px)
@export var screen_margin : float = 20.0

var _form : Form = Form.DOCK
## ビットだけの番か(本体を少し暗くする)
var _body_resting : bool = false
var _spin : float = 30.0
var _radius : float = 96.0
var _angle : float = 0.0
## 出現してから本体を離れて広がるまでの割合(0〜1)
var _deploy : float = 0.0
var _offsets : Array[Vector2] = []
## 今の番が始まってからの時間(息継ぎの拍。番ごとに数え直すので、毎回同じ所に切れ目ができる)
var _turn_time : float = 0.0

func _ready() -> void:
	_offsets.resize(bits.size())
	_offsets.fill(Vector2.ZERO)
	if main_shooter:
		main_shooter.pattern_started.connect(_on_pattern_started)

func _on_pattern_started(pattern : ShotPattern) -> void:
	# 一緒に撃つ弾幕(With Patterns)では切り替えない。順番に撃つ弾幕が、番の区切り
	if not pattern in main_shooter.sequence:
		return
	var key := pattern.resource_path.get_file().get_basename()
	_body_resting = pattern.marker_only
	_turn_time = 0.0
	# 段階の切り替えが全部の砲口を止めたあとに撃たせる
	if ATTACKS.has(key):
		_attack.call_deferred(ATTACKS[key])
	else:
		_rest.call_deferred()

## 本体だけの番: ビットは撃つのをやめて、本体に寄る
func _rest() -> void:
	_form = Form.DOCK
	for bit in bits:
		var shooter := _shooter_of(bit)
		if shooter:
			shooter.set_patterns([])

func _attack(attack : Array) -> void:
	_form = attack[0]
	_spin = attack[1]
	if _form == Form.ORBIT:
		_radius = attack[2]
	for i in bits.size():
		var shooter := _shooter_of(bits[i])
		if shooter == null:
			continue
		var first := i < 2 if _form == Form.WIDE else i % 2 == 0
		var list : Array[ShotPattern] = [load(DIR + str(attack[3 if first else 4]) + ".tres") as ShotPattern]
		shooter.set_patterns(list)

func _shooter_of(bit : Node) -> EnemyShooter:
	for child in bit.get_children():
		if child is EnemyShooter:
			return child
	return null

## 息継ぎの間は、砲口を撃たせない(弾幕の時間と回転は進むので、切れ目のあとは続きから撃つ)
func _breathe(delta : float) -> void:
	_turn_time += delta
	var resting := breath_length > 0.0 and fmod(_turn_time, breath_every + breath_length) >= breath_every
	if main_shooter:
		main_shooter.suppressed = resting
	for bit in bits:
		var shooter := _shooter_of(bit)
		if shooter:
			shooter.suppressed = resting

func _physics_process(delta : float) -> void:
	var boss := get_parent() as Enemy
	if boss == null:
		return
	if boss._is_dead:
		for bit in bits:
			bit.visible = false
		return
	_deploy = minf(_deploy + delta / 2.5, 1.0)
	_angle = fmod(_angle + deg_to_rad(_spin) * delta, TAU)
	_breathe(delta)
	var view := CameraView.visible_rect(boss)
	var follow := 1.0 - exp(-6.0 * delta)
	# 番の見分け: ビットだけの番は、本体を少し暗くする(self_modulate なので、被弾の光や段階の色はそのまま)
	var body := boss.get_node_or_null("Sprite2D") as Sprite2D
	if body:
		var tone := 0.62 if _body_resting else 1.0
		body.self_modulate = body.self_modulate.lerp(Color(tone, tone, tone), follow)
	for i in bits.size():
		var target : Vector2
		match _form:
			Form.WIDE:
				target = WIDE_SPOTS[i % WIDE_SPOTS.size()]
			Form.ROW:
				target = ROW_SPOTS[i % ROW_SPOTS.size()]
			Form.LISSAJOUS:
				var t := _angle + TAU * i / bits.size()
				target = Vector2(sin(t * 2.0) * 150.0, 48.0 + sin(t * 3.0) * 52.0)
			Form.DOCK:
				target = DOCK_SPOTS[i % DOCK_SPOTS.size()]
			_:
				# 縦をつぶした楕円(画面の上にはみ出しにくくする)
				target = Vector2.from_angle(_angle + TAU * i / bits.size()) * Vector2(_radius, _radius * 0.72)
		_offsets[i] = _offsets[i].lerp(target, follow)
		var at := boss.global_position + _offsets[i] * smoothstep(0.0, 1.0, _deploy)
		at.x = clampf(at.x, view.position.x + screen_margin, view.end.x - screen_margin)
		bits[i].global_position = at
		bits[i].set("armed", _form != Form.DOCK)
