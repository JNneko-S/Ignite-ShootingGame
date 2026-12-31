shader_type canvas_item;
// 「ぼふっ!!」出現パフ：元の sky_clouds.gdshader と同じ 5色・2px 積雲こぶ画風!
// COLOR.r = 個体シード(0..1), COLOR.g = 明るさ寄り(0..1), COLOR.b = 残り寿命(1→0)

uniform vec4 highlight_color : source_color = vec4(0.99, 0.76, 0.60, 1.0);
uniform vec4 cloud_color : source_color = vec4(0.96, 0.66, 0.52, 1.0);
uniform vec4 mid_color : source_color = vec4(0.85, 0.55, 0.50, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.69, 0.50, 0.53, 1.0);
uniform vec4 deep_color : source_color = vec4(0.48, 0.29, 0.36, 1.0);

varying vec4 v_data;

void vertex() {
	v_data = COLOR;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float seed = v_data.r * 37.0;
	float tone_bias = v_data.g;
	float life = clamp(v_data.b, 0.0, 1.0);

	// 元の sky_clouds と同じ 2px 相当の細かいドット絵格子で、大小のこぶを重ねた自然な積雲パフ!
	vec2 uv = (floor(UV * 26.0) + 0.5) / 26.0;
	vec2 light = normalize(vec2(0.75, -0.55));
	float scale = 0.28 + 0.72 * pow(life, 0.55);

	vec4 best = vec4(-1.0, 0.0, 0.0, 0.0);
	for (int k = 0; k < 5; k++) {
		float fk = float(k);
		vec2 off = (k == 0)
			? vec2(0.0)
			: vec2(cos(fk * 1.57 + seed), sin(fk * 1.57 + seed)) * (0.14 + hash(vec2(fk, seed)) * 0.10);
		vec2 center = vec2(0.5) + off * scale;
		float rad = ((k == 0) ? 0.30 : (0.18 + hash(vec2(seed, fk + 3.1)) * 0.08)) * scale;
		vec2 d = uv - center;
		float dist = length(d);
		if (dist >= rad) {
			continue;
		}
		float top = (1.0 - fk * 0.12) + (1.0 - dist / rad) * 0.08;
		if (top <= best.x) {
			continue;
		}
		float lit = clamp(dot(off + d * 0.4, light) * 2.4 + 0.55 + (tone_bias - 0.5) * 0.3, 0.0, 1.0);
		float rim = (dist / rad > 0.80 && dot(d / max(dist, 0.0001), light) < -0.35) ? 1.0 : 0.0;
		best = vec4(top, lit, rim, 1.0);
	}

	if (best.w < 0.5) {
		discard;
	}
	float level = max(floor(best.y * 4.99), 1.0) - best.z;
	vec3 col = deep_color.rgb;
	if (level >= 4.0) {
		col = highlight_color.rgb;
	} else if (level >= 3.0) {
		col = cloud_color.rgb;
	} else if (level >= 2.0) {
		col = mid_color.rgb;
	} else if (level >= 1.0) {
		col = shadow_color.rgb;
	}
	COLOR = vec4(col, clamp(life * 1.5, 0.0, 0.94));
}
