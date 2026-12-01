shader_type canvas_item;
render_mode blend_add;
// PHOENIX のイグナイトレーザー(フレア)。UV.x が横(0〜1、真ん中が芯)、UV.y が長さ(0 = 先、1 = 砲口)。
//   ・白く燃える芯 → 黄 → 橙 → 赤の炎のふち。ふちは炎のように揺らぎ、上へ流れる
//   ・芯の中を、光の筋が速く昇っていく。全体が小さく明滅する
//   ・砲口に近いほど太く明るく、先へ行くほど少し細く薄くなる

uniform float intensity = 1.0;
// 芯の太さ(ふちに対する割合)
uniform float core = 0.32;
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.62, 0.12, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.18, 0.04, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0; // 0 = 芯、1 = いちばん外
	float along = UV.y; // 1 = 砲口
	// 炎は上へ流れる(y が小さい方へ)
	vec2 flow = vec2(UV.x * 4.0, UV.y * 9.0 + TIME * 7.5);
	float n = fbm(flow);
	float n2 = fbm(vec2(UV.x * 9.0 + 3.1, UV.y * 18.0 + TIME * 13.0));
	// 先へ行くほど細く
	float taper = mix(0.78, 1.0, smoothstep(0.0, 0.6, along));
	float width = (0.58 + 0.34 * n) * taper;
	float body = 1.0 - smoothstep(width * 0.75, width, x);
	// 外の光(にじみ)
	float glow = exp(-x * 3.2) * 0.55;
	// 芯
	float flicker = 0.9 + 0.1 * sin(TIME * 47.0) + 0.06 * sin(TIME * 23.0 + UV.y * 30.0);
	float c = 1.0 - smoothstep(core * 0.5 * taper, core * taper * (1.0 + 0.25 * n2), x);
	// 昇っていく光の筋
	float streak = pow(noise(vec2(UV.x * 26.0, UV.y * 3.0 + TIME * 16.0)), 6.0) * 2.2 * (1.0 - x);
	vec3 col = mix(rim.rgb, mid.rgb, smoothstep(0.15, 0.75, body * (0.6 + 0.6 * n)));
	col = mix(col, hot.rgb, clamp(c + streak, 0.0, 1.0));
	float a = clamp(body * (0.55 + 0.45 * n) + glow + c + streak, 0.0, 1.0);
	// 先の端は、ぼかして消す
	a *= smoothstep(0.0, 0.06, along);
	COLOR = vec4(col * flicker * intensity, a * intensity);
}
