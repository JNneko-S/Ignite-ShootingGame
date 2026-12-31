shader_type canvas_item;

// A×C『墨韻・光陰』章タイトル背景シェーダー
// 斜め白光カーテン（陰陽反転）＋有機的な墨霧＋極細フィルム粒子

uniform float ink_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float light_cut : hint_range(0.0, 1.0) = 0.0;
uniform float inv_amount : hint_range(0.0, 1.0) = 0.0;
uniform float exit_dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float u_time = 0.0;
uniform vec3 paper_color : source_color = vec3(0.957, 0.933, 0.898);
uniform vec3 ink_color : source_color = vec3(0.028, 0.024, 0.036);
uniform float diag_top_x = 0.69;
uniform float diag_bot_x = 0.60;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 31.7);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float n = fbm(uv * vec2(4.2, 5.4) + vec2(0.0, u_time * 0.07));
	float grain = (hash21(floor(FRAGCOORD.xy) + fract(u_time * 24.0) * 97.0) - 0.5) * 0.045;

	// 斜めの境界線（右側の題字帯と左側の縦書口上を分ける）
	float seam_x = mix(diag_top_x, diag_bot_x, uv.y);
	float on_right = smoothstep(seam_x - 0.004, seam_x + 0.004, uv.x);

	// 1) 左側の有機的な墨霧（縦書口上の視認性を確保しつつ四角い枠感をなくす）
	float d_left = length((uv - vec2(0.36, 0.42)) * vec2(1.15, 1.05));
	float d_mid  = length((uv - vec2(0.56, 0.48)) * vec2(1.25, 1.15));
	float cloud = smoothstep(0.62, 0.14, d_left + (n - 0.5) * 0.24) * 0.56
	            + smoothstep(0.55, 0.12, d_mid + (n - 0.5) * 0.22) * 0.40;
	cloud = clamp(cloud, 0.0, 0.64);

	// 2) 右側の斜め墨帯（退場時はノイズで煙のように上へ溶ける）
	float dissolve_mask = smoothstep(exit_dissolve * 1.15 - 0.15, exit_dissolve * 1.15 + 0.22, n * 0.72 + (1.0 - uv.y) * 0.28);
	float right_ink = on_right * 0.76 * dissolve_mask;
	float left_ink = (1.0 - on_right) * cloud * dissolve_mask;

	// 周辺減光（ごく薄く画面を締める）
	float vig = smoothstep(0.42, 0.92, length((uv - 0.5) * vec2(1.05, 0.92))) * 0.28 * dissolve_mask;

	float base_a = clamp(max(right_ink, left_ink) + vig, 0.0, 0.84) * ink_alpha;
	vec3 col = ink_color + vec3(grain);

	// 3) 斜め白光カーテン（和紙のような生成り白が上から切り裂き、墨滲みで反転消滅）
	float cut_mask = smoothstep(light_cut + 0.02, light_cut - 0.02, uv.y);
	float bleed_mask = smoothstep(1.0 - inv_amount - 0.18, 1.0 - inv_amount + 0.16, n * 0.65 + 0.35);
	float white_a = on_right * cut_mask * bleed_mask * clamp(inv_amount * 1.35, 0.0, 1.0) * 0.94;

	vec3 final_col = mix(col, paper_color + vec3(grain * 0.7), white_a);
	float final_a = clamp(max(base_a, white_a), 0.0, 0.95);

	COLOR = vec4(final_col, final_a);
}
