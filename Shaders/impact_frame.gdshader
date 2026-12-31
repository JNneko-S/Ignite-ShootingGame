shader_type canvas_item;
// 画面全体の高コントラスト白黒インパクトフレーム（庵野・斑鳩・トリガー風）
// 実ゲームの自機・母艦・ボス・弾幕をそのまま漆黒／和紙白シルエットへ強制反転＋一点の朱斬線！

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
// 0 = 通常, 1 = 白地・黒影（第1コマ）, 2 = 黒地・白影（第2コマ）
uniform int mode = 0;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// 衝撃の中心（画面UV 0..1）
uniform vec2 center_uv = vec2(0.5, 0.45);
// 朱色の斜め斬撃ライン（太さ 0 なら出さない）
uniform float slash_width = 0.0;
uniform float slash_angle = -0.22;
// 放射集中線の強さ
uniform float speedlines = 0.0;
// 1.0 で「白黒＋紅蓮1色」モード（赤い炎・警告灯・機体の朱だけ鮮烈に残す！）
uniform float crimson_keep : hint_range(0.0, 1.0) = 0.0;
// 色収差衝撃波リング（撃破後の余韻用）
uniform float wave_radius = 0.0;
uniform float wave_strength = 0.0;
uniform float u_time = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 delta = uv - center_uv;
	vec2 aspect_delta = vec2(delta.x * 0.75, delta.y);
	float dist = length(aspect_delta);

	// 1) 色収差衝撃波（インパクト明けのスローモーション中）
	if (wave_strength > 0.001) {
		float ring = exp(-pow((dist - wave_radius) / 0.045, 2.0));
		vec2 dir = dist > 0.001 ? normalize(aspect_delta) : vec2(0.0, 1.0);
		vec2 shift = dir * ring * wave_strength;
		float r = texture(screen_tex, uv + shift * 1.4).r;
		float g = texture(screen_tex, uv + shift * 0.4).g;
		float b = texture(screen_tex, uv - shift * 1.4).b;
		vec3 col = vec3(r, g, b);
		// シアン＆朱の二重エッジ光
		float edge1 = smoothstep(0.018, 0.0, abs(dist - wave_radius));
		float edge2 = smoothstep(0.014, 0.0, abs(dist - wave_radius * 0.94));
		col += vec3(0.32, 0.88, 1.0) * edge1 * wave_strength * 22.0;
		col += vec3(1.0, 0.34, 0.20) * edge2 * wave_strength * 24.0;
		COLOR = vec4(col, clamp(ring * 1.2 + edge1 + edge2, 0.0, 1.0));
	} else if (strength <= 0.001 || mode == 0) {
		COLOR = vec4(0.0);
	} else {
		// 2) 白黒インパクトフレーム本体（実画面の輝度から二値シルエットを生成）
		vec3 src = texture(screen_tex, uv).rgb;
		float lum = dot(src, vec3(0.299, 0.587, 0.114));
		// 明るい部分（機体ハイライト・弾・炎・母艦）と暗い背景をくっきり二極化
		float bw = smoothstep(0.22, 0.48, lum);

		vec3 paper = vec3(0.955, 0.935, 0.898);
		vec3 ink = vec3(0.032, 0.030, 0.044);
		vec3 col;
		if (mode == 1) {
			// 第1コマ：和紙白の背景に、機体・ボス・集中線が漆黒で焼き付く!
			col = mix(paper, ink, bw);
		} else {
			// 第2コマ：漆黒の背景に、機体・閃光・輪郭が真っ白に浮かび上がる!
			col = mix(ink, paper, bw);
		}

		// 白黒＋紅蓮1色モード：元画面の赤・朱の彩度が高いピクセル（紅蓮バーナー・隔壁の核・火花）だけを真紅で焼き残す!
		if (crimson_keep > 0.01) {
			float redness = clamp((src.r - max(src.g, src.b)) * 2.6, 0.0, 1.0) * smoothstep(0.22, 0.55, src.r);
			col = mix(col, vec3(0.95, 0.14, 0.12), redness * crimson_keep);
		}

		// 放射集中線（アニメのインパクト感）
		if (speedlines > 0.01) {
			float ang = atan(aspect_delta.y, aspect_delta.x);
			float ray_id = floor(ang * 22.0 + floor(u_time * 30.0) * 1.7);
			float ray = step(0.68, hash11(ray_id)) * smoothstep(0.10, 0.38, dist);
			vec3 line_col = (mode == 1) ? ink : paper;
			col = mix(col, line_col, ray * speedlines * 0.72);
		}

		// 一点の朱斬線（斜めに画面を断ち切る赤い閃光）
		if (slash_width > 0.0005) {
			vec2 rot_d = vec2(
				delta.x * cos(slash_angle) - delta.y * sin(slash_angle),
				delta.x * sin(slash_angle) + delta.y * cos(slash_angle)
			);
			float slash = smoothstep(slash_width, slash_width * 0.25, abs(rot_d.y));
			col = mix(col, vec3(0.88, 0.15, 0.11), slash);
			float core = smoothstep(slash_width * 0.28, 0.0, abs(rot_d.y));
			col = mix(col, vec3(1.0, 0.95, 0.90), core * 0.65);
		}

		COLOR = vec4(col, strength);
	}
}
