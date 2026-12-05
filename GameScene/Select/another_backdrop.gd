extends Control
class_name AnotherBackdrop
## 機体選択で ANOTHER を選んでいるあいだの背景(紙と白い紗の上、板や文字の下に置く)。
##   ・下から湧き上がる、赤黒い煙
##   ・画面を這う血管のような赤い筋が、心臓の鼓動に合わせて光る
##   ・選択の輪を中心に、ゆっくり回る魔法陣と、鼓動ごとに広がる波
##   ・下から舞い上がる火の粉と、四隅の闇
## show_backdrop(true / false) で、ふわっと出す・消す

## 魔法陣の中心(画面の割合。選択の輪の位置)
@export var focus : Vector2 = Vector2(0.72, 0.43)

const SHADER := """
shader_type canvas_item;
uniform vec2 focus = vec2(0.72, 0.43);
uniform float aspect = 0.75;
uniform float intensity = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}
// 鼓動: どくん、どくん(2回打って休む)
float beat(float t) {
	float c = fract(t / 1.3);
	return exp(-c * 18.0) + 0.6 * exp(-max(c - 0.18, 0.0) * 18.0) * step(0.18, c);
}

void fragment() {
	vec2 uv = UV;
	vec2 p = vec2(uv.x, uv.y / aspect);
	float t = TIME;
	float b = beat(t);
	// 赤黒い煙(下から上へ流れ、揺らぐ)
	vec2 q = vec2(fbm(p * 2.2 + vec2(0.0, t * 0.12)), fbm(p * 2.2 + vec2(5.2, t * 0.1)));
	float smoke = fbm(p * 3.0 + q * 1.6 + vec2(0.0, t * 0.25));
	vec3 col = mix(vec3(0.02, 0.0, 0.0), vec3(0.42, 0.03, 0.02), smoke * smoke * 1.6);
	col += vec3(0.35, 0.04, 0.01) * smoothstep(0.35, 1.0, uv.y) * (0.5 + 0.5 * smoke);
	// 血管: 歪めた模様の細い筋が、鼓動で光る
	float n = fbm(p * 4.0 + q * 2.5 + vec2(t * 0.03, 0.0));
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(n - 0.5));
	float vein2 = 1.0 - smoothstep(0.0, 0.02, abs(fbm(p * 7.0 - q * 1.5) - 0.5));
	col += vec3(1.0, 0.08, 0.04) * vein * (0.45 + 0.9 * b);
	col += vec3(0.7, 0.03, 0.02) * vein2 * (0.25 + 0.5 * b);
	// 魔法陣(選択の輪のまわり、ゆっくり回る)と、鼓動で広がる波
	vec2 d = vec2(uv.x - focus.x, (uv.y - focus.y) / aspect);
	float r = length(d);
	float ang = atan(d.y, d.x);
	float ring = 0.0;
	for (int k = 0; k < 3; k++) {
		float rr = 0.19 + float(k) * 0.06;
		ring += (1.0 - smoothstep(0.0, 0.006, abs(r - rr))) * (0.5 + 0.5 * step(0.5, fract((ang + t * (0.15 - float(k) * 0.12)) * (6.0 + float(k) * 3.0) / 6.2832)));
	}
	// 星形(六芒の線)
	float star = 0.0;
	for (int k = 0; k < 6; k++) {
		float a = float(k) * 1.0472 + t * 0.08;
		vec2 dir = vec2(cos(a), sin(a));
		float dist = abs(dot(d, vec2(-dir.y, dir.x)) - 0.19 * 0.5);
		star += (1.0 - smoothstep(0.0, 0.004, dist)) * step(r, 0.19) * step(0.13, r);
	}
	col += vec3(1.0, 0.1, 0.06) * (ring + star * 0.7) * (0.5 + 0.8 * b);
	float wave = fract(t / 1.3) * 0.9;
	col += vec3(0.7, 0.03, 0.02) * (1.0 - smoothstep(0.0, 0.025, abs(r - wave))) * (1.0 - fract(t / 1.3)) * 0.6;
	col += vec3(0.4, 0.0, 0.0) * exp(-r * 6.0) * (0.4 + 0.6 * b);
	// 走査線と、四隅の闇
	col *= 0.9 + 0.1 * sin(uv.y * 900.0);
	float vig = smoothstep(1.05, 0.35, length((uv - 0.5) * vec2(1.1, 1.0)));
	col *= mix(0.3, 1.0, vig);
	COLOR = vec4(col * 0.78, intensity);
}
"""

var _rect : ColorRect
var _embers : CPUParticles2D
var _tween : Tween

func _ready() -> void:
	# 置き場所(Root)は大きさ 0 のことがあるので、画面の大きさをそのまま使う
	var view := get_viewport_rect().size
	position = Vector2.ZERO
	size = view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false
	_rect = ColorRect.new()
	_rect.size = view
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("focus", focus)
	material.set_shader_parameter("aspect", view.x / maxf(view.y, 1.0))
	_rect.material = material
	add_child(_rect)
	# 火の粉: 下から舞い上がる
	_embers = CPUParticles2D.new()
	_embers.position = Vector2(view.x * 0.5, view.y + 8.0)
	_embers.amount = 48
	_embers.lifetime = 4.0
	_embers.preprocess = 4.0
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.emission_rect_extents = Vector2(view.x * 0.55, 4.0)
	_embers.direction = Vector2(0.0, -1.0)
	_embers.spread = 18.0
	_embers.gravity = Vector2(0.0, -12.0)
	_embers.initial_velocity_min = 30.0
	_embers.initial_velocity_max = 75.0
	_embers.scale_amount_min = 1.0
	_embers.scale_amount_max = 2.6
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.8, 0.4, 0.0), Color(1.0, 0.45, 0.15, 0.9), Color(0.9, 0.1, 0.05, 0.6), Color(0.5, 0.0, 0.0, 0.0)])
	_embers.color_ramp = ramp
	_embers.emitting = false
	add_child(_embers)

## 出す(on)・消す(off)
func show_backdrop(on : bool) -> void:
	if _tween:
		_tween.kill()
	if not on:
		# 消すときは、ほかの色(板・文字・紙)と同じく、すぐに消す(残ると HARD に ANOTHER の背景が見える)
		modulate.a = 0.0
		visible = false
		_embers.emitting = false
		_embers.restart()
		_embers.emitting = false
		return
	visible = true
	_embers.emitting = true
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.5)
