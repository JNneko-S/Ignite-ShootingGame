shader_type canvas_item;
// イグナイトの焔(IgniteFlame が使う)。円の縁から外へ、ゆらめく焔の舌が立ちのぼり、内側はぼんやり熱を帯びる。
// 縁には、範囲が分かるくっきりした芯の線を描く。色は機体ごと(ShipData の ignite_color / ignite_hot_color)。
// ドット絵に合わせて、pixel ごとのマス目に丸め、色は数段階に分け、動きはコマ送り(fps)にする。

// 描く四角の大きさ(px)と、焼却範囲の半径(px)
uniform vec2 rect_size = vec2(256.0, 256.0);
uniform float radius = 60.0;
// 縁から外へ伸びる焔の長さ(px)
uniform float flame_len = 18.0;
// 焔の色(ふちの暗い色 → 機体の色 → 熱い芯の色)
uniform vec4 base_color : source_color = vec4(1.0, 0.32, 0.06, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);
// 明るさ(レベルで上がる)・円周上の焔の舌の数(整数)・ゆらめく速さ
uniform float intensity = 1.0;
uniform float tongues = 14.0;
uniform float speed = 1.0;
// 1 なら、内側も焔で満たす(通った跡に残るフレア)
uniform float fill = 0.0;
// 鏡の面(自機が進んだ向き)と強さ(0 = 普通の円、1 = 鏡面ラインを描く)、反射時の閃き(0〜1)
uniform vec2 mirror_axis = vec2(1.0, 0.0);
uniform float mirror_strength = 0.0;
uniform float mirror_flash = 0.0;
uniform float seed = 0.0;
// ドットの大きさ(px)と、コマ送りの速さ(コマ/秒)
uniform float pixel = 2.0;
uniform float fps = 12.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// x 方向に period で繰り返すノイズ(円周をつなぎ目なく回るため)
float noise_p(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	float a = hash(vec2(x0, i.y));
	float b = hash(vec2(x1, i.y));
	float c = hash(vec2(x0, i.y + 1.0));
	float d = hash(vec2(x1, i.y + 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p, float period) {
	float v = 0.0;
	float amp = 0.5;
	for (int k = 0; k < 4; k++) {
		v += amp * noise_p(p, period);
		p *= 2.0;
		period *= 2.0;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec4 tint = COLOR; // modulate(消えるときのフェード・終わり際の点滅)
	vec2 p = (UV - 0.5) * rect_size;
	p = (floor(p / pixel) + 0.5) * pixel; // ドットのマス目に丸める
	float r = length(p);
	float a = atan(p.y, p.x) / TAU + 0.5;
	float t = floor(TIME * fps) / fps * speed; // コマ送り
	// 舌の形: 円周に沿ったノイズで、舌ごとの高さを決める(ゆっくり外へ流れて、形が変わる)
	float n1 = fbm(vec2(a * tongues, r / 26.0 - t * 1.7), tongues);
	// 細かいゆらめき(速く外へ流れる)
	float n2 = fbm(vec2(a * tongues * 2.5 + 3.1, r / 6.0 - t * 4.2), tongues * 2.5);
	float flick = n1 * 0.6 + n2 * 0.4;
	float d = (r - radius) / max(flame_len, 1.0);
	float hgt = 0.12 + pow(n1, 1.7) * 2.3 + (n2 - 0.5) * 0.35;
	// 外側の焔: くっきりした舌の形。根元ほど熱い
	float body = (1.0 - smoothstep(hgt - 0.22, hgt, d)) * step(-0.05, d);
	float grad = 1.0 - clamp(d / max(hgt, 0.05), 0.0, 1.0);
	float outer = body * (0.3 + 0.85 * grad * grad) * (0.8 + 0.35 * n2);
	// 縁の芯(範囲が分かる線)
	float core = exp(-abs(r - radius) / 1.8) * (0.75 + 0.35 * flick);
	// 内側: 縁に近いほど熱い。フレアは、内側も焔で満たす
	float inside = 1.0 - step(radius, r);
	float depth = clamp((radius - r) / max(radius, 1.0), 0.0, 1.0);
	// 円の中は、縁の近くだけ熱を帯びて、奥はうすく色づくだけ(弾が見えるように)
	float inner = inside * (exp(-depth * 9.0) * 0.55 + 0.13);
	// フレアは、まん中まで焔(中心で角度が乱れないよう、ふつうの座標のノイズを使う)
	float blob = fbm(p / 7.0 - vec2(0.0, t * 3.0), 4096.0);
	float filled = inside * (0.3 + 0.8 * blob) * (1.0 - depth * 0.4) + inside * exp(-depth * 4.0) * 0.3;
	inner = mix(inner, filled, fill);
	float heat = clamp(max(max(outer, core), inner) * intensity, 0.0, 1.2);
	// 色を段階に分ける(ドット絵のパレット): 暗い機体色 → 機体色 → 明るい機体色 → 熱い芯
	vec3 dark = base_color.rgb * 0.5;
	vec3 mid = base_color.rgb;
	vec3 light = mix(base_color.rgb, hot_color.rgb, 0.5);
	vec3 col = dark;
	float alpha = 0.0;
	if (heat > 0.9) { col = hot_color.rgb; alpha = 1.0; }
	else if (heat > 0.62) { col = light; alpha = 1.0; }
	else if (heat > 0.36) { col = mid; alpha = 0.95; }
	else if (heat > 0.2) { col = dark; alpha = 0.8; }
	else if (heat > 0.1) { col = mid; alpha = 0.16; } // 内側の、うすい熱
	// 鏡面の記号: 跡の向き(mirror_axis)に沿った白銀〜黄金の鏡面ラインと、走る光沢
	if (mirror_strength > 0.01) {
		vec2 ax = normalize(mirror_axis);
		vec2 nm = vec2(-ax.y, ax.x);
		float along = dot(p, ax);
		float perp = abs(dot(p, nm));
		float span = 1.0 - smoothstep(radius * 1.05, radius * 1.55, abs(along));
		// 鏡の芯(白銀の細い線) + 表面を走るきらめき
		float slit = (1.0 - smoothstep(1.0, 2.5 + mirror_flash * 1.6, perp)) * span * mirror_strength;
		float sheen = pow(0.5 + 0.5 * sin(along * 0.16 - t * 9.0 + seed * 3.0), 4.0);
		float bevel = (1.0 - smoothstep(2.6, 5.2, perp)) * span * mirror_strength * (0.28 + 0.45 * sheen + 0.6 * mirror_flash);
		vec3 mirror_col = mix(vec3(1.0, 0.96, 0.82), vec3(0.92, 0.98, 1.0), 0.38 + 0.45 * sheen + 0.3 * mirror_flash);
		float m_mix = clamp(slit * (0.9 + 0.4 * mirror_flash) + bevel * 0.55, 0.0, 1.0);
		col = mix(col, mirror_col * (1.1 + 0.45 * mirror_flash), m_mix);
		alpha = max(alpha, clamp(slit * 0.98 + bevel * 0.7, 0.0, 1.0));
	}
	COLOR = vec4(col, alpha) * tint;
}
