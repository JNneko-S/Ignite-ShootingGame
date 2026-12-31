shader_type canvas_item;
// ステージ3中ボス「ブラックスワンズ」専用：左右からスクロール進入＆非フェードで画面外へ流れて去る雲
// （元の sky_clouds.gdshader と完全に同じ 2px ドット絵の積雲画風・5色パレット!）

uniform vec4 highlight_color : source_color = vec4(0.99, 0.76, 0.60, 1.0);
uniform vec4 cloud_color : source_color = vec4(0.96, 0.66, 0.52, 1.0);
uniform vec4 mid_color : source_color = vec4(0.85, 0.55, 0.50, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.69, 0.50, 0.53, 1.0);
uniform vec4 deep_color : source_color = vec4(0.48, 0.29, 0.36, 1.0);

uniform float side_sign = -1.0;
uniform float scroll = 0.0;
uniform float retract = 1.0;
uniform float reach_width = 0.42;
uniform float opacity = 1.0;
uniform float aspect = 0.75;
uniform float pixel_size = 2.0;
uniform vec2 rect_size = vec2(480.0, 640.0);
uniform float cloud_scale = 1.65;
uniform float puff_density = 10.5;
uniform float seed_offset = 0.0;
uniform vec2 light_dir = vec2(0.75, -0.55);

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash2(vec2 p) {
	return vec2(hash(p), hash(p + vec2(19.19, 7.31)));
}

vec2 grad_dir(vec2 c) {
	float a = hash(c) * 6.2831853;
	return vec2(cos(a), sin(a));
}

float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad_dir(i), f);
	float b = dot(grad_dir(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad_dir(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad_dir(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return 0.5 + 0.75 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float v = gnoise(p) * 0.55;
	p = rot * p * 2.03 + vec2(1.7, 9.2);
	v += gnoise(p) * 0.30;
	p = rot * p * 2.01 + vec2(5.3, 2.1);
	v += gnoise(p) * 0.15;
	return v;
}

float bank_fullness(vec2 c) {
	float slide_u = retract * (reach_width + 0.24) * side_sign;
	float u_x = c.x / max(aspect * cloud_scale, 0.0001) + slide_u;
	float dist_in = (side_sign < 0.0)
		? (u_x + retract * (reach_width + 0.24))
		: ((1.0 - u_x) + retract * (reach_width + 0.24));
	vec2 q = c + vec2(seed_offset, 0.0);
	float wave = (fbm3(q * 0.95) - 0.5) * 0.36;
	float edge_x = reach_width + wave;
	return clamp((edge_x - dist_in) / 0.26, 0.0, 1.0);
}

void puff_layer(vec2 p, float freq, float size, float lift, float min_full, float max_full, float seed, inout vec4 best) {
	vec2 i = floor(p * freq);
	vec2 light = normalize(light_dir);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = i + vec2(float(x), float(y));
			vec2 jitter = hash2(cell + seed);
			vec2 center = (cell + 0.12 + jitter * 0.76) / freq;
			float full = bank_fullness(center);
			if (full <= min_full || full > max_full) {
				continue;
			}
			float r = (0.50 + hash(cell + seed + 3.7) * 0.32) * size / freq;
			vec2 d = p - center;
			float dist = length(d);
			if (dist >= r) {
				continue;
			}
			float top = full * lift + hash(cell + seed + 8.1) * 0.18 + (1.0 - dist / r) * 0.04;
			if (top <= best.x) {
				continue;
			}
			float ahead = bank_fullness(center + light * 0.24);
			float behind = bank_fullness(center - light * 0.24);
			float lit = clamp((behind - ahead) * 2.4, -0.7, 1.0);
			float tone = 0.52 + lit * (0.48 + (1.0 - full) * 0.24) + (hash(cell + seed + 5.3) - 0.5) * 0.24;
			float rim = (dist / r > 0.80 && dot(d / max(dist, 0.0001), light) < -0.35) ? 1.0 : 0.0;
			best = vec4(top, clamp(tone, 0.0, 1.0), rim, 1.0);
		}
	}
}

void fragment() {
	vec2 px = (floor(UV * rect_size / pixel_size) + 0.5) * pixel_size;
	vec2 cell = px / max(rect_size, vec2(1.0));
	float slide_u = retract * (reach_width + 0.24) * side_sign;
	vec2 p = vec2((cell.x - slide_u) * aspect, cell.y) * cloud_scale + vec2(0.0, -scroll * cloud_scale);

	vec4 best = vec4(-1.0, 0.0, 0.0, 0.0);
	puff_layer(p, puff_density * 1.15, 0.98, 1.0, 0.38, 1.01, 0.0 + seed_offset, best);
	puff_layer(p, puff_density * 1.75, 1.10, 0.85, 0.14, 0.72, 11.0 + seed_offset, best);
	puff_layer(p, puff_density * 2.75, 1.05, 0.70, 0.05, 0.36, 23.0 + seed_offset, best);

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
	COLOR = vec4(col, opacity);
}
