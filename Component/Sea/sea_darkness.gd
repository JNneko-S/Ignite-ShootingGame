extends Node
class_name SeaDarkness
## Sea Ice Stage 道中後半の「深海の闇」。ステージのシグナルで、画面が暗くなる・明るく戻る。
##   ・自機のまわりだけ、ぼんやり明るい。イグナイト中は、炎で明るい円が大きくなる
##   ・敵は、それぞれ小さな灯をともしていて、暗がりでも、どこにいるか分かる
##   ・暗がりの弾は、うっすらとしか見えない(完全には黒くしない)
##   ・COMPASS:32 のソナー中は、ソナーの効果で、暗がりが晴れて明るくなる(終わると、また暗くなる)
## シグナル: "dark_on"(Text に暗くなる秒数。空なら 1.5 秒)/ "dark_off"(Text に明るく戻る秒数。空なら 1.2 秒)
## 描き方は、レピドの深海(LepidoAbyss)と同じシェーダー。ゲームの世界の中(弾より手前の Z)に描くので、HUD は暗くならない。

const SHADER : Shader = preload("res://Component/Sea/lepido_abyss.gdshader")
const LAMP_MAX : int = 24

## 自機のまわりの明るい円の半径(px)と、イグナイト中の倍率
@export var player_radius : float = 105.0
@export var ignite_scale : float = 1.8
## 敵の灯の半径(px。敵の大きさで少し変わる)
@export var enemy_lamp : float = 40.0
## 暗がりの深さ(1 = 真っ黒)。レピドの深海より、少しだけ浅い
@export_range(0.0, 1.0, 0.01) var max_dark : float = 0.86

var _runner : StageRunner
var _layer : Node2D
var _rect : ColorRect
var _mat : ShaderMaterial
var _target : float = 0.0
var _dark : float = 0.0
var _fade_in : float = 1.5
var _fade_out : float = 1.2
var _radius : float = 105.0
## COMPASS:32 のソナー中は、ソナーの効果で、暗がりが晴れる(0 = 暗いまま、1 = ソナーで明るい)
@export_range(0.0, 1.0, 0.05) var sonar_clear : float = 0.85
var _sonar_lit : float = 0.0

func _ready() -> void:
	_connect.call_deferred()

func _connect() -> void:
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if _runner:
		_runner.stage_signal.connect(_on_signal)

func _on_signal(signal_name : String, text : String) -> void:
	if signal_name == "dark_on":
		_fade_in = float(text) if text.is_valid_float() else 1.5
		_target = 1.0
		_make_layer()
	elif signal_name == "dark_off":
		_fade_out = float(text) if text.is_valid_float() else 1.2
		_target = 0.0

func _make_layer() -> void:
	if _layer:
		return
	_layer = Node2D.new()
	_layer.z_as_relative = false
	_layer.z_index = 40 # 弾(36〜39)より手前
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	_layer.add_child(_rect)
	get_tree().current_scene.add_child(_layer)

func _physics_process(delta : float) -> void:
	if _layer == null:
		return
	_dark = move_toward(_dark, _target, delta / maxf(_fade_in if _target > _dark else _fade_out, 0.05))
	if _dark <= 0.0 and _target <= 0.0:
		_layer.queue_free()
		_layer = null
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var want := player_radius
	if player and bool(player.get("is_igniting")):
		want *= ignite_scale # イグナイトの炎で、まわりが明るくなる
	_radius = move_toward(_radius, want, delta * 260.0)
	# ソナー中は、暗がりが晴れていく(終わったら、また暗くなる)
	var sonar_on := player != null and player.has_method("is_sonar_active") and bool(player.call("is_sonar_active"))
	_sonar_lit = move_toward(_sonar_lit, 1.0 if sonar_on else 0.0, delta / (0.25 if sonar_on else 0.6))
	var view := CameraView.visible_rect(player if player else _layer).grow(24.0)
	_layer.global_position = view.position
	_rect.size = view.size
	_mat.set_shader_parameter("rect_size", view.size)
	_mat.set_shader_parameter("darkness", _dark * (1.0 - sonar_clear * _sonar_lit))
	_mat.set_shader_parameter("max_dark", max_dark)
	_mat.set_shader_parameter("light", 0.0)
	_mat.set_shader_parameter("cone_origin", Vector2(-99999, -99999))
	_mat.set_shader_parameter("player_pos", player.global_position - view.position if player else Vector2(-9999, -9999))
	_mat.set_shader_parameter("player_radius", _radius)
	_mat.set_shader_parameter("time", GameClock.msec() / 1000.0)
	# 敵の灯: 画面の中の敵(近い順に LAMP_MAX 個まで)
	var lamps := PackedVector3Array()
	var inner := view.grow(40.0)
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node2D
		if enemy == null or not inner.has_point(enemy.global_position):
			continue
		if enemy is Enemy and (enemy as Enemy)._is_dead:
			continue
		var local := enemy.global_position - view.position
		lamps.append(Vector3(local.x, local.y, enemy_lamp * clampf(enemy.global_scale.x, 0.8, 1.6)))
		if lamps.size() >= LAMP_MAX:
			break
	var count := lamps.size()
	while lamps.size() < LAMP_MAX:
		lamps.append(Vector3.ZERO)
	_mat.set_shader_parameter("lamps", lamps)
	_mat.set_shader_parameter("lamp_count", count)
