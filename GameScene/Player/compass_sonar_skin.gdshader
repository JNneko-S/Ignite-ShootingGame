shader_type canvas_item;
// COMPASS:32 の機体の見た目: 潜水艦のソナー画面のような、緑のノイズ。
//   ・機体の色を、明るさに合わせた緑へ寄せる
//   ・細かいノイズが、ざらざらとちらつく / 横の走査線
//   ・ソナーの帯が、上から下へ、くり返し通る
//   ・ときどき、横の列がずれる(電波が乱れたように)
// modulate / self_modulate(被弾で光るなど)は、そのまま効く。

uniform vec4 sonar_color : source_color = vec4(0.25, 1.0, 0.45, 1.0);
// 緑へ寄せる強さ
uniform float tint : hint_range(0.0, 1.0) = 0.6;
// ノイズの強さと、細かさ(テクスチャの UV あたりのマスの数)
uniform float noise_amount : hint_range(0.0, 1.0) = 0.35;
uniform vec2 noise_cells = vec2(160.0, 32.0);
// 走査線の数と、流れる速さ
uniform float scan_lines = 48.0;
uniform float scan_speed = 6.0;
// ソナーの帯が通る間隔(秒)
uniform float sweep_period = 1.6;
// 横の列がずれる強さ(0 でずれない)と、ずれの幅(UV)
uniform float glitch : hint_range(0.0, 1.0) = 0.6;
uniform float glitch_shift = 0.012;
// 幻から本物へ(Bエンド): 上から下へ、この割合まで、ソナーの緑が消えて元の色になる(境目は明るい緑の線)
uniform float reveal : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	// 電波の乱れ: ときどき、ある列だけ横にずれる
	float row = floor(uv.y * 36.0);
	float hit = step(0.94, hash(vec2(row, floor(t * 10.0)))) * glitch;
	uv.x += (hash(vec2(row, floor(t * 24.0))) - 0.5) * 2.0 * glitch_shift * hit;
	vec4 c = texture(TEXTURE, uv);
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 green = sonar_color.rgb * (0.3 + 1.15 * lum);
	vec3 col = mix(c.rgb, green, tint);
	// ざらざらのノイズ
	float n = hash(floor(uv * noise_cells) + vec2(floor(t * 18.0), floor(t * 18.0) * 1.7));
	col += (n - 0.5) * noise_amount * sonar_color.rgb;
	// 走査線
	col *= 0.86 + 0.14 * sin(uv.y * scan_lines * 6.2832 + t * scan_speed);
	// ソナーの帯(上から下へ)
	float sweep = fract(t / max(sweep_period, 0.05)) * 1.4 - 0.2;
	float band = exp(-pow((uv.y - sweep) * 12.0, 2.0));
	col += sonar_color.rgb * band * 0.55;
	// 乱れた列は、少し明るく
	col += sonar_color.rgb * hit * 0.25;
	// 幻から本物へ: 境目より上は、乱れもノイズもない元の色
	float edge = reveal * 1.3 - 0.15;
	float real = smoothstep(edge + 0.04, edge - 0.04, UV.y);
	vec4 plain = texture(TEXTURE, UV);
	col = mix(col, plain.rgb, real);
	col += sonar_color.rgb * exp(-pow((UV.y - edge) * 30.0, 2.0)) * 1.6 * step(0.001, reveal) * step(reveal, 0.999);
	COLOR = vec4(col, mix(c.a, plain.a, real)) * COLOR;
}
