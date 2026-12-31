shader_type canvas_item;
// ステージ2：中ボス列車のレーザーでトンネル天井が焼き切られ、ギザギザの破壊穴が開くシェーダー!
// holes[i] = vec4(local_x, local_y, radius_px, heat_01)

uniform int hole_count = 0;
uniform vec4 holes[32];
uniform float roof_alpha_boost = 1.45;

varying vec2 v_local;
varying vec4 v_modulate;

void vertex() {
	v_local = VERTEX;
	v_modulate = COLOR;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a <= 0.01) {
		discard;
	}
	// ドット絵らしく 2px グリッドにスナップした座標で破壊輪郭を計算!
	vec2 p = floor(v_local / 2.0) * 2.0;

	float min_signed = 1e6;
	float nearest_heat = 0.0;
	for (int i = 0; i < 32; i++) {
		if (i >= hole_count) {
			break;
		}
		vec4 h = holes[i];
		if (h.z <= 0.5) {
			continue;
		}
		vec2 d = p - h.xy;
		float dist = length(d);
		float ang = atan(d.y, d.x);
		float seed = fract(sin(float(i) * 12.9898 + h.x * 0.07) * 43758.5453) * 6.2831;
		// コンクリート爆砕らしいギザギザの不規則輪郭!
		float jag = sin(ang * 5.0 + seed) * 0.14
			+ sin(ang * 11.0 - seed * 2.1) * 0.08
			+ (hash12(floor(p / 4.0)) - 0.5) * 0.12;
		float signed_d = dist - h.z * (1.0 + jag);
		if (signed_d < min_signed) {
			min_signed = signed_d;
			nearest_heat = h.w;
		}
	}

	// 1) 破壊穴の内側：トンネル天井を完全にブチ抜き透過（下の列車・線路・レーザーが丸見え!!）
	if (min_signed < 0.0) {
		discard;
	}

	vec3 col = tex.rgb;
	// 天井コンクリートをほどよく濃く保つことで、レーザーでブチ抜いた穴のコントラストが劇的に際立つ!
	float alpha = clamp(tex.a * roof_alpha_boost, 0.0, 0.94);

	// 2) 焼き切られた穴の縁（0..5.5px）：焦げたコンクリート＋真っ赤〜白熱のレーザー溶断発光!
	if (min_signed < 5.5) {
		float lip_t = 1.0 - clamp(min_signed / 5.5, 0.0, 1.0);
		vec3 char_col = vec3(0.08, 0.07, 0.09);
		vec3 molten = mix(vec3(0.96, 0.28, 0.06), vec3(1.0, 0.95, 0.66), lip_t * nearest_heat);
		float glow = clamp(nearest_heat * (0.48 + 0.72 * lip_t), 0.0, 1.0);
		col = mix(char_col, molten, glow);
		alpha = max(alpha, 0.97);
	} else if (min_signed < 13.0) {
		// 3) 穴周囲の煤＆ひび割れ帯（5.5..13.0px）
		float crack_t = 1.0 - clamp((min_signed - 5.5) / 7.5, 0.0, 1.0);
		float speckle = hash12(floor(p / 4.0));
		float dark_k = crack_t * (0.58 + 0.34 * step(0.42, speckle));
		col = mix(col, vec3(0.11, 0.10, 0.13), dark_k);
		col += vec3(0.68, 0.20, 0.05) * nearest_heat * crack_t * 0.48;
		alpha = max(alpha, 0.88);
	}

	COLOR = vec4(col, alpha) * v_modulate;
}
