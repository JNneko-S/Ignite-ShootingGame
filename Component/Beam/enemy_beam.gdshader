shader_type canvas_item;
render_mode blend_add;
// 敵のレーザー。UV.x が長さ(0 = 撃つところ、1 = 先)、UV.y が横(0〜1、真ん中が芯)。
//   白い芯と、color の光のふち。ふちは揺らぎながら先へ流れ、芯の中を光の粒が速く走る。全体が小さく脈打つ

uniform vec4 color : source_color = vec4(1.0, 0.35, 0.2, 1.0);
uniform float intensity = 1.0;
uniform float length_px = 900.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float y = abs(UV.y - 0.5) * 2.0; // 0 = 芯、1 = ふち
	float along = UV.x * length_px; // px
	float n = noise(vec2(along * 0.018 - TIME * 9.0, UV.y * 1.6)) * 0.65 + noise(vec2(along * 0.045 - TIME * 14.0, UV.y * 3.2 + 7.0)) * 0.35;
	float width = 0.62 + 0.3 * n;
	float body = 1.0 - smoothstep(width * 0.7, width, y);
	float glow = exp(-y * 3.0) * 0.5;
	float pulse = 0.9 + 0.1 * sin(TIME * 50.0) + 0.08 * sin(along * 0.05 - TIME * 20.0);
	float core = 1.0 - smoothstep(0.12, 0.3 + 0.08 * n, y);
	float sparks = pow(noise(vec2(along * 0.05 - TIME * 30.0, UV.y * 5.0)), 7.0) * 2.5 * (1.0 - y);
	// 撃つところは、光の玉にとけこむ
	float start = smoothstep(0.0, 18.0, along);
	vec3 col = mix(color.rgb, vec3(1.0), clamp(core + sparks, 0.0, 1.0));
	float a = clamp(body * (0.6 + 0.4 * n) + glow + core + sparks, 0.0, 1.0) * mix(0.6, 1.0, start);
	COLOR = vec4(col * pulse * intensity, a * intensity);
}
