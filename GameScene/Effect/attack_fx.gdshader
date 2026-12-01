shader_type canvas_item;
render_mode blend_add;
// ボスの発射の炎(マズルフラッシュ)。撃つ向きが +x(右)。UV の左端の真ん中が砲口。
// 一瞬だけ出る、ギザギザの炎: 前へ鋭く伸びる炎と、斜め横へ短く出る炎。撃つたびに形が変わる(seed)。

uniform float progress = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float seed = 0.0;

float hash(float n) {
	return fract(sin(n * 91.7 + seed * 13.1) * 43758.5453);
}

// 先がとがった炎(向き a、長さ len、太さ w)の中か(0〜1)
float spike(vec2 p, float a, float len, float w) {
	vec2 d = vec2(cos(a), sin(a));
	float along = dot(p, d);
	float side = abs(dot(p, vec2(-d.y, d.x)));
	float edge = w * (1.0 - along / max(len, 0.001));
	return (along > 0.0 && along < len) ? smoothstep(edge, edge * 0.4, side) : 0.0;
}

void fragment() {
	// 砲口(左端の真ん中)からの位置。横 0〜1、縦 -0.5〜0.5
	vec2 p = vec2(UV.x, UV.y - 0.5);
	float t = clamp(progress, 0.0, 1.0);
	float grow = 0.75 + 0.25 * t;
	float f = 0.0;
	// 前へ伸びる炎(長さが撃つたびに変わる)
	f = max(f, spike(p, 0.0, (0.75 + 0.25 * hash(1.0)) * grow, 0.2));
	f = max(f, spike(p, (hash(2.0) - 0.5) * 0.35, (0.45 + 0.25 * hash(3.0)) * grow, 0.13));
	// 斜め横へ短く出る炎
	f = max(f, spike(p, 0.9 + hash(4.0) * 0.3, (0.22 + 0.15 * hash(5.0)) * grow, 0.09));
	f = max(f, spike(p, -0.9 - hash(6.0) * 0.3, (0.22 + 0.15 * hash(7.0)) * grow, 0.09));
	// 砲口の白い芯
	float core = smoothstep(0.16, 0.0, length(p - vec2(0.04, 0.0)));
	float a = clamp(f + core, 0.0, 1.0) * (1.0 - smoothstep(0.55, 1.0, t));
	vec3 col = mix(color.rgb, vec3(1.0, 0.97, 0.85), clamp(core + (1.0 - length(p) * 1.6), 0.0, 1.0));
	COLOR = vec4(col, a);
}
