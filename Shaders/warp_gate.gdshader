shader_type canvas_item;
// A×B 融合：重力前兆 → 空間亀裂 → 黒蝕・重力レンズアパーチャー
// hint_screen_texture を使って実背景の雲を本当に重力レンズで歪ませながら、
// 亀裂から漆黒の事象の地平線（黒い太陽）が厳粛に展開する。

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
// 0.00..0.35: 重力前兆＋空間亀裂 / 0.35..1.00: 黒蝕・重力レンズ展開
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float squash = 0.82;
uniform vec4 ring_color : source_color = vec4(0.98, 0.96, 0.91, 1.0);
uniform vec4 accent_color : source_color = vec4(0.84, 0.20, 0.14, 1.0);
uniform vec4 core_color : source_color = vec4(0.02, 0.02, 0.03, 1.0);
uniform vec4 deep_color : source_color = vec4(0.01, 0.01, 0.018, 1.0);
uniform float spin = 0.45;
uniform float pixel_size = 1.0;
uniform vec2 rect_size = vec2(256.0, 256.0);

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// ギザギザの空間亀裂距離（放射状のひび割れ）
float crack_field(vec2 p, float r, float a) {
	float sectors = 7.0;
	float id = floor((a + 3.14159265) / 6.2831853 * sectors);
	float base_a = (id + 0.5) / sectors * 6.2831853 - 3.14159265;
	// 放射方向に折れ曲がる硝子亀裂
	float kink = sin(r * 19.0 + id * 4.3) * 0.07 + sin(r * 37.0 + id * 9.1) * 0.03;
	float da = abs(a - base_a - kink);
	float thin = smoothstep(0.028 / max(r + 0.18, 0.18), 0.004 / max(r + 0.18, 0.18), da);
	float len_limit = 0.42 + hash11(id * 13.7) * 0.36;
	return thin * smoothstep(len_limit, len_limit * 0.45, r);
}

void fragment() {
	if (open <= 0.002) {
		discard;
	}
	vec2 uv = UV * 2.0 - 1.0;
	vec2 p = vec2(uv.x, uv.y / max(squash, 0.25));
	float r = length(p);
	float a = atan(p.y, p.x);

	// 段階カーブ：
	//   pre_u  (0.00..0.40): 重力歪み前兆＋天球儀ライン＋縦亀裂が走る
	//   body_u (0.28..1.00): 亀裂の中心から黒蝕（事象の地平線）が押し広がる
	float pre_u = smoothstep(0.0, 0.40, open);
	float body_u = smoothstep(0.26, 1.0, open);
	float body_ease = 1.0 - pow(1.0 - body_u, 2.6);
	float rad = body_ease * 0.48;

	// 1) 重力レンズ歪み（実背景の雲を中心周囲へ曲げ・吸い込む!）
	float lens_zone = smoothstep(0.96, 0.05, r);
	float lens_power = (0.018 * pre_u + 0.042 * body_ease) * lens_zone;
	// 縁の近くほど強く歪むアインシュタインリング風の屈折
	float ring_pull = exp(-pow((r - max(rad, 0.06)) / 0.18, 2.0));
	vec2 dir = r > 0.001 ? normalize(p) : vec2(0.0);
	vec2 warp_uv = SCREEN_UV - dir * lens_power * (0.45 + 1.35 * ring_pull);
	// 縁にわずかな色収差（光の屈折スペクトル）
	vec3 bg_r = texture(screen_tex, warp_uv + dir * 0.0035 * ring_pull * pre_u).rgb;
	vec3 bg_g = texture(screen_tex, warp_uv).rgb;
	vec3 bg_b = texture(screen_tex, warp_uv - dir * 0.0035 * ring_pull * pre_u).rgb;
	vec3 lensed_bg = vec3(bg_r.r, bg_g.g, bg_b.b);
	// 事象の地平線の外周が重力でわずかに暗く沈み、光冠が際立つ
	lensed_bg *= 1.0 - smoothstep(rad + 0.34, rad, r) * 0.32 * pre_u;

	// 2) 初期の縦・斜め空間亀裂（前兆フェーズで空がピキッと割れる!）
	float fault_x = sin(p.y * 14.0) * 0.025 + sin(p.y * 31.0) * 0.012;
	float fault_line = smoothstep(0.014, 0.002, abs(p.x - fault_x)) * smoothstep(0.58 * pre_u, 0.15 * pre_u, abs(p.y));
	float radial_cracks = crack_field(p, r, a) * smoothstep(0.12, 0.65, open) * smoothstep(rad - 0.02, rad + 0.08, r);

	// 3) 静かに回る天球儀アストロラーベ極細リング（前兆からうっすら現れる）
	float astro_r = 0.68 * (0.65 + 0.35 * body_ease);
	float astro_ring = smoothstep(0.007, 0.0015, abs(r - astro_r)) * 0.55 * pre_u;
	float astro_ticks = step(0.92, abs(sin(a * 12.0 + TIME * spin))) * smoothstep(0.032, 0.0, abs(r - astro_r)) * 0.65 * pre_u;
	float astro_ring2 = smoothstep(0.006, 0.0015, abs(r - astro_r * 1.14)) * step(0.25, sin(a * 4.0 - TIME * spin * 0.7)) * 0.38 * body_ease;

	// 4) 漆黒の黒蝕（事象の地平線）— 内部に微かな幾何学断層線が沈む虚無
	float inside = smoothstep(rad + 0.012, rad - 0.012, r) * step(0.01, rad);
	float void_grid = smoothstep(0.95, 0.995, abs(sin(a * 6.0 + TIME * 0.25))) * smoothstep(0.05, rad, r) * 0.12;
	vec3 void_col = deep_color.rgb + ring_color.rgb * void_grid;

	// 5) 日食の極細白金光冠＋朱のコロナ弧＋横一文字の降着光線
	float corona_d = abs(r - rad);
	float corona_core = smoothstep(0.022, 0.002, corona_d) * body_ease;
	float corona_halo = smoothstep(0.11, 0.0, corona_d) * 0.32 * body_ease;
	float red_arc = smoothstep(0.024, 0.003, abs(r - (rad + 0.032)))
		* smoothstep(0.15, 0.85, sin(a * 2.0 + TIME * 0.9)) * 0.88 * body_ease;
	// 水平降着光（日食のダイヤモンドリングのような一文字光）
	float h_ray = smoothstep(0.016, 0.001, abs(p.y)) * smoothstep(0.92 * pre_u, 0.0, abs(p.x)) * (0.35 * pre_u + 0.65 * body_ease);

	// 合成
	vec3 col = lensed_bg;
	// 亀裂（漆黒の裂け目＋白縁＋微かな朱の応力線）
	col = mix(col, deep_color.rgb, clamp(fault_line * 0.92 + radial_cracks * 0.78, 0.0, 1.0));
	col += ring_color.rgb * (radial_cracks * 0.45 + fault_line * 0.35);
	col += accent_color.rgb * fault_line * (1.0 - body_ease * 0.6) * 0.95;

	// 天球儀ライン（暗色＋白の繊細な線）
	col = mix(col, vec3(0.06, 0.06, 0.08), clamp(astro_ring + astro_ticks + astro_ring2, 0.0, 0.7));

	// 黒蝕本体
	col = mix(col, void_col, inside);

	// 光冠・朱コロナ・一文字光
	col += ring_color.rgb * (corona_core * 1.15 + corona_halo + h_ray * 0.85);
	col += accent_color.rgb * red_arc * 1.15;

	// 外周を滑らかに実背景へ溶け込ませるマスク（矩形の境目が一切出ない!）
	float mask = smoothstep(0.98, 0.68, r) * clamp(pre_u * 1.15, 0.0, 1.0);
	float effect_a = clamp(max(mask, max(inside, max(corona_core, max(fault_line, h_ray)))), 0.0, 1.0);
	COLOR = vec4(col, effect_a);
}
