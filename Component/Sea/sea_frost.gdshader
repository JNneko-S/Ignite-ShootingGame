shader_type canvas_item;
// 画面の縁を、凍てつくように白くする(Sea Ice Stage)。縁から、霜の結晶のような、ぎざぎざの白が伸びる。
//   ・縁に近いほど白く濃い。奥へは、ぎざぎざの筋(結晶)になって伸びて、消える
//   ・霜の筋は、ほかより白く光る。ときどき、きらっと光る粒が出る
//   ・縁のすぐ内側に、冷たい青白い光(にじみ)がうっすら乗る
uniform float edge_width : hint_range(0.02, 0.4) = 0.028;
uniform float intensity : hint_range(0.0, 1.5) = 1.0;
uniform float view_ratio = 0.75; // 画面の 幅 / 高さ
uniform vec4 frost_color : source_color = vec4(0.9, 0.97, 1.0, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float dx = min(uv.x, 1.0 - uv.x) * view_ratio;
	float dy = min(uv.y, 1.0 - uv.y);
	// 角は、2辺の縁が重なって、濃く伸びる
	float d = pow(pow(max(dx, 0.0001), -4.0) + pow(max(dy, 0.0001), -4.0), -0.25);
	vec2 p = uv * vec2(view_ratio, 1.0) * 14.0;
	float ridge = 1.0 - abs(fbm(p * 1.5) * 2.0 - 1.0); // 結晶の筋
	float n = fbm(p * 3.0 + 7.0);
	float reach = edge_width * (0.45 + 0.9 * ridge * ridge + 0.4 * n);
	float m = 1.0 - smoothstep(reach * 0.3, reach, d);
	float veins = smoothstep(0.76, 0.95, ridge) * (1.0 - smoothstep(0.0, reach * 1.3, d));
	float sparkle = pow(vnoise(p * 6.0 + floor(TIME * 2.5)), 14.0) * 4.0 * m;
	vec3 glow_col = vec3(0.62, 0.86, 1.0);
	float glow = (1.0 - smoothstep(0.0, edge_width * 2.4, d)) * 0.08;
	vec3 col = mix(frost_color.rgb * 0.93, vec3(1.0), clamp(veins + sparkle, 0.0, 1.0));
	float alpha = clamp(m * 0.8 * intensity + veins * 0.2 * intensity, 0.0, 0.7);
	vec3 outc = mix(glow_col, col, clamp(alpha * 1.6, 0.0, 1.0));
	COLOR = vec4(outc, clamp(alpha + glow * intensity * (1.0 - alpha), 0.0, 0.97));
}
