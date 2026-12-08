extends Node2D
## ネクサニア・ディザスターの羽と背中の輪。胴(ボスの Sprite2D)の子に置くと、胴より下の層に描く。
## 羽は付け根を軸にはばたき、形態が進むと、外側に刃の羽が重なって大きく、速く、赤く光るようになる。

const _DIR := "res://Assets/EmeraldDoom/butterfly/"
const HALO := preload(_DIR + "halo.png")
const WINGS := {
	"up_l": preload(_DIR + "wing_up_l.png"),
	"up_r": preload(_DIR + "wing_up_r.png"),
	"low_l": preload(_DIR + "wing_low_l.png"),
	"low_r": preload(_DIR + "wing_low_r.png"),
}

## 絵(401px四方)の中の、胴の核と、左の羽の付け根(右は左右対称)
const CENTER := Vector2(200.5, 200.5)
const CORE := Vector2(200.5, 180.8)
const HINGE_UP := Vector2(144.0, 167.0)
const HINGE_LOW := Vector2(144.0, 205.0)

## 形態ごとの、はばたきの速さ(回/秒)と大きさ
const BEAT := [1.2, 1.6, 2.2]
const SIZE := [1.0, 1.08, 1.16]
## 重ねる羽(0 = もとの羽、1 = 第2形態から、2 = 第3形態から): 大きさ・開く角度・色・はばたきの遅れ
const LAYERS := [
	{"scale": 1.0, "tilt": 0.0, "color": Color(1, 1, 1), "lag": 0.0},
	{"scale": 1.12, "tilt": 0.23, "color": Color(0.9, 0.55, 0.6), "lag": 0.7},
	{"scale": 1.24, "tilt": 0.45, "color": Color(0.62, 0.3, 0.5), "lag": 1.4},
]
## 光る重ね(加算)の強さ
const GLOW := [0.0, 0.12, 0.2]

var _boss : Node2D
var _phases : Node
var _halo : Sprite2D
## [{node, glow, layer, side, upper}]
var _wings : Array = []
var _beat_angle : float = 0.0
var _time : float = 0.0
## 重ねる羽が開き切る度合い(0〜1)
var _open : Array[float] = [1.0, 0.0, 0.0]
var _size : float = 1.0
var _glow : float = 0.0

func _ready() -> void:
	show_behind_parent = true
	_boss = get_parent().get_parent() as Node2D
	_phases = _boss.get_node_or_null("BossPhaseController") if _boss else null
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo = _sprite(HALO, CORE)
	add_child(_halo)
	# 外側の羽ほど先に足して、奥に描く
	for layer in [2, 1, 0]:
		for upper in [false, true]:
			for side in [-1, 1]:
				var key := ("up" if upper else "low") + ("_l" if side < 0 else "_r")
				var hinge : Vector2 = HINGE_UP if upper else HINGE_LOW
				if side > 0:
					hinge.x = CENTER.x * 2.0 - hinge.x
				var wing := _sprite(WINGS[key], hinge)
				var glow := Sprite2D.new()
				glow.texture = wing.texture
				glow.centered = false
				glow.offset = wing.offset
				glow.material = additive
				glow.modulate = Color(1.0, 0.35, 0.15, 0.0)
				wing.add_child(glow)
				add_child(wing)
				_wings.append({"node": wing, "glow": glow, "layer": layer, "side": side, "upper": upper})
	_animate(0.0)

## 絵の中の pivot を軸にした Sprite2D(胴の核がノードの原点に来るように置く)
func _sprite(texture : Texture2D, pivot : Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -pivot
	sprite.position = pivot - CORE
	return sprite

func _physics_process(delta : float) -> void:
	_animate(delta)

func _animate(delta : float) -> void:
	var form : int = clampi(_phases.current_phase(), 0, 2) if _phases else 0
	_time += delta
	_beat_angle = fmod(_beat_angle + delta * TAU * BEAT[form], TAU)
	_size = move_toward(_size, SIZE[form], delta * 0.12)
	_glow = move_toward(_glow, GLOW[form], delta * 0.4)
	for i in _open.size():
		_open[i] = move_toward(_open[i], 1.0 if form >= i else 0.0, delta * 1.2)
	var pulse := 0.65 + 0.35 * sin(_time * 7.0)
	for entry in _wings:
		var layer : int = entry["layer"]
		var data : Dictionary = LAYERS[layer]
		var wing : Sprite2D = entry["node"]
		var open : float = ease(_open[layer], 0.4)
		wing.visible = open > 0.0
		if not wing.visible:
			continue
		var upper : bool = entry["upper"]
		var side : float = entry["side"]
		var angle : float = _beat_angle - data["lag"] - (0.0 if upper else 0.55)
		# 0 = 開ききり、1 = 打ち下ろして細く見える。打つときは速く、戻りはゆっくり
		var fold := pow(0.5 - 0.5 * cos(angle), 1.4)
		var scale_k : float = _size * lerpf(0.7, data["scale"], open)
		wing.scale = Vector2(scale_k * (1.0 - 0.3 * fold), scale_k * (1.0 + 0.05 * fold))
		var swing := (0.13 if upper else -0.09) * (fold - 0.35)
		var tilt : float = data["tilt"] * open * (1.0 if upper else -0.8)
		# side * (正) = 外側の先端が下がる向き
		wing.rotation = side * (swing - tilt)
		var color : Color = data["color"]
		color.a = open
		wing.self_modulate = color
		(entry["glow"] as Sprite2D).modulate.a = _glow * pulse * open
	_halo.scale = Vector2.ONE * _size * (1.0 + 0.025 * sin(_time * 3.0))
	_halo.self_modulate = Color(1, 1, 1).lerp(Color(1.4, 0.8, 0.8), _glow * 3.0 * pulse)
