extends Node2D
class_name BossRushBits
## ボスラッシュ試作用の自律オービタルビット(子機)。ボス(Enemy)の子に置く。
## 形態(BossPhaseController)に合わせてフォーメーションと弾幕を切り替える:
##   Phase 0 (ORBIT)     … 本体の周囲を楕円軌道で周回
##   Phase 1 (WIDE)      … 左右に3基ずつ展開して挟み撃ち
##   Phase 2 (LISSAJOUS) … 2:3 リサージュ軌道で高速包囲
## カウンター大技(counter_spell)中や撃破時は自動で停止・収納する。

@export var bit_count : int = 6
## 何形態目(0始まり)から展開するか。0 なら最初から展開(3体目ボス用)、1〜2 なら後半から展開
@export var from_phase : int = 0
@export var bit_texture : Texture2D = preload("res://Assets/Full Shmup Asset Pack/Medium tiny enemies Asset pack/pp_1.png")
@export var bit_scale : float = 0.72
## 形態ごとのビット弾幕(Phase 0, 1, 2)
@export var phase_patterns : Array[ShotPattern] = []
@export var orbit_radius : float = 104.0
@export var orbit_spin : float = 46.0
@export var screen_margin : float = 22.0

const _SHOOTER := preload("res://Component/Shooter/enemy_shooter_component.tscn")
const WIDE_OFFSETS : Array[Vector2] = [
	Vector2(-146, 12), Vector2(-106, 48), Vector2(-68, 20),
	Vector2(68, 20), Vector2(106, 48), Vector2(146, 12),
]

var _bits : Array[Node2D] = []
var _shooters : Array[EnemyShooter] = []
var _offsets : Array[Vector2] = []
var _phase : int = 0
var _angle : float = 0.0
var _deploy : float = 0.0
var _silenced : bool = false
var _active_pattern : ShotPattern = null

func _ready() -> void:
	for i in bit_count:
		var bit := Node2D.new()
		var sprite := Sprite2D.new()
		sprite.texture = bit_texture
		sprite.scale = Vector2.ONE * bit_scale
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bit.add_child(sprite)
		var shooter := _SHOOTER.instantiate() as EnemyShooter
		shooter.autostart = false
		bit.add_child(shooter)
		add_child(bit)
		_bits.append(bit)
		_shooters.append(shooter)
		_offsets.append(Vector2.ZERO)
	var boss := get_parent()
	if boss:
		for child in boss.get_children():
			if child is BossPhaseController:
				(child as BossPhaseController).phase_started.connect(_on_phase_started)
	_apply_phase.call_deferred(0)

func _on_phase_started(index : int) -> void:
	_apply_phase(index)

func _apply_phase(index : int) -> void:
	_phase = index
	var active := _phase >= from_phase and not _silenced
	var pat : ShotPattern = null
	if active and not phase_patterns.is_empty():
		var idx := clampi(_phase - from_phase, 0, phase_patterns.size() - 1)
		pat = phase_patterns[idx]
	_active_pattern = pat
	var pats : Array[ShotPattern] = []
	if pat:
		pats.append(pat)
	for shooter in _shooters:
		if is_instance_valid(shooter):
			shooter.set_patterns(pats)

func _physics_process(delta : float) -> void:
	var boss := get_parent() as Enemy
	if boss == null:
		return
	if boss._is_dead:
		visible = false
		for s in _shooters:
			if is_instance_valid(s):
				s.stop()
		return
	var in_spell : bool = boss.get_meta(&"counter_spell", false)
	if in_spell != _silenced:
		_silenced = in_spell
		_apply_phase(_phase)
	var active := _phase >= from_phase and not _silenced
	_deploy = move_toward(_deploy, 1.0 if active else 0.0, delta / 0.85)
	visible = _deploy > 0.01
	var spin_mult := 1.0 if _phase == 0 else (1.35 if _phase == 1 else 1.65)
	_angle = fmod(_angle + deg_to_rad(orbit_spin * spin_mult) * delta, TAU)
	var view := CameraView.visible_rect(boss)
	var follow := 1.0 - exp(-7.0 * delta)
	var ease_d := smoothstep(0.0, 1.0, _deploy)
	for i in _bits.size():
		var target : Vector2
		if not active:
			target = Vector2.ZERO
		elif _phase <= 0:
			var a := _angle + TAU * float(i) / maxf(float(_bits.size()), 1.0)
			target = Vector2(cos(a) * orbit_radius, sin(a) * orbit_radius * 0.62 + 12.0)
		elif _phase == 1:
			var base := WIDE_OFFSETS[i % WIDE_OFFSETS.size()]
			target = base + Vector2(0.0, sin(_angle * 2.0 + float(i)) * 10.0)
		else:
			var t := _angle + TAU * float(i) / maxf(float(_bits.size()), 1.0)
			target = Vector2(sin(t * 2.0) * 148.0, 34.0 + sin(t * 3.0) * 44.0)
		_offsets[i] = _offsets[i].lerp(target, follow)
		var world_pos := boss.global_position + _offsets[i] * ease_d
		world_pos.x = clampf(world_pos.x, view.position.x + screen_margin, view.end.x - screen_margin)
		_bits[i].global_position = world_pos
		_bits[i].scale = Vector2.ONE * lerpf(0.3, 1.0, ease_d)
		# 回転演出でビットの存在感を出す
		var spr := _bits[i].get_child(0) as Sprite2D
		if spr:
			spr.rotation = _angle * (1.5 if i % 2 == 0 else -1.5)
