shader_type canvas_item;
render_mode blend_add;
// BASTION の MAXイグナイトのバリア。横に広い三日月の盾(両端が自機の方へ曲がる)。
// 板(Polygon2D)の大きさ size(px)の中に描く。中心は (0, 0)、曲がりの大きさは bend(px)。
//   ・本体の帯: 真ん中ほど厚く、白い芯と緑の光。光の脈が、真ん中から両端へ流れる
//   ・後ろに重なる飾りの弧(羽のように、少しずつずれて薄くなる)と、帯にそって並ぶ鱗の模様
//   ・真ん中の紋章(ひし形と輪)

uniform vec2 size = vec2(480.0, 120.0);
uniform float half_width = 240.0;
uniform float bend = 30.0;
uniform float thickness = 9.0;
uniform float intensity = 1.0;
uniform float flash = 0.0;
uniform vec4 tint : source_color = vec4(0.3, 1.0, 0.55, 1.0);

float band(float d, float t) {
	return 1.0 - smoothstep(t * 0.4, t, abs(d));
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float u = clamp(abs(p.x) / max(half_width, 1.0), 0.0, 1.0); // 0 = 真ん中、1 = 端
	float curve = bend * u * u;
	float d = p.y - curve;
	float t = thickness * (1.0 - 0.55 * u * u);
	// 本体の帯
	float main = band(d, t);
	float core = band(d, t * 0.35);
	float glow = exp(-abs(d) / (t * 2.6)) * 0.7;
	// 真ん中から両端へ流れる光の脈
	float pulse = pow(0.5 + 0.5 * sin(abs(p.x) * 0.045 - TIME * 7.0), 10.0);
	// 後ろの飾りの弧(上へずれて、薄く・細く)
	float deco = 0.0;
	for (int i = 1; i <= 3; i++) {
		float fi = float(i);
		float off = -fi * (t * 1.6 + 3.0);
		float w = t * (0.5 - fi * 0.08);
		float shrink = 1.0 - fi * 0.12; // 後ろの弧ほど短い
		float fade = 1.0 - smoothstep(shrink * 0.85, shrink, u);
		deco += band(d - off, w) * fade * (0.8 - fi * 0.15);
	}
	// 帯にそって並ぶ鱗(半円の連なり)
	float scale_x = fract(p.x / 22.0 + TIME * 0.4) - 0.5;
	float scales = band(length(vec2(scale_x * 22.0, d + t * 1.4)) - 7.0, 1.6) * (1.0 - u) * 0.6;
	// 帯の後ろ(上)に立つ、羽のようなとげ。真ん中ほど高い
	float fx = fract(p.x / 18.0 + 0.5);
	float spike_h = (1.0 - abs(fx - 0.5) * 2.0) * t * (3.2 + 1.2 * sin(TIME * 4.0 + p.x * 0.02)) * (1.0 - u * 0.8);
	float feather = (d < 0.0 && -d < spike_h) ? 0.45 * (1.0 - (-d / max(spike_h, 0.001))) : 0.0;
	// 真ん中の紋章: ひし形と輪
	vec2 c = vec2(p.x, d + t * 0.2);
	float diamond = band(abs(c.x) * 0.9 + abs(c.y) * 1.3 - 15.0 - 2.0 * sin(TIME * 5.0), 2.2);
	float ring = band(length(c) - (24.0 + 3.0 * sin(TIME * 3.0)), 1.8) * 0.7;
	// 端は、ふわっと消える
	float ends = 1.0 - smoothstep(0.9, 1.0, u);
	float a = (main * (0.85 + 0.7 * pulse) + glow + deco + scales + feather + diamond + ring) * ends;
	vec3 col = mix(tint.rgb, vec3(1.0), clamp(core * 0.8 + pulse * main * 0.3 + flash, 0.0, 1.0));
	COLOR = vec4(col * intensity, clamp(a, 0.0, 1.0) * intensity);
}
