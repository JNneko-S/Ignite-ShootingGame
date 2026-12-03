shader_type canvas_item;
// COMPASS:32 のソナー中の画面: 潜水艦のソナー画面のような、暗い緑。
//   ・画面を暗い緑で覆う(敵弾は、この上に緑の点として描かれる)
//   ・自機を中心にした、同心円の目盛りと、十字の線
//   ・自機を中心に回る、走査の光(通ったあとが、ゆっくり消える)
//   ・走査線と、ざらざらのノイズ
//   ・自機のまわりは、覆わない(自機が見えるように)
// 座標は、この四角の左上からの、世界の px。

uniform vec2 rect_size = vec2(672.0, 896.0);
uniform vec2 center = vec2(336.0, 700.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float time = 0.0;
uniform vec4 sonar_color : source_color = vec4(0.25, 1.0, 0.45, 1.0);
// 覆う濃さ
uniform float cover = 0.72;
// 目盛りの円の間隔(px)と、走査の光の回る速さ(回/秒)
uniform float ring_step = 90.0;
uniform float sweep_speed = 0.55;
// 自機のまわりの、覆わない半径(px)
uniform float clear_radius = 34.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * rect_size;
	vec2 to = p - center;
	float d = length(to);
	float ang = atan(to.y, to.x);
	// 暗い緑の地
	vec3 col = vec3(0.0, 0.09, 0.05);
	float a = cover;
	// 同心円の目盛り
	float ring = abs(fract(d / ring_step + 0.5) - 0.5) * ring_step;
	float rings = (1.0 - smoothstep(0.6, 1.8, ring)) * 0.35;
	// 十字の線
	float cross_line = (1.0 - smoothstep(0.5, 1.5, min(abs(to.x), abs(to.y)))) * 0.22;
	// 回る走査の光: 光の先は明るく、通ったあとは、ゆっくり消える
	float sweep = fract(time * sweep_speed) * 6.2832 - 3.1416;
	float behind = mod(sweep - ang + 6.2832, 6.2832);
	float trail = exp(-behind * 2.2) * 0.55;
	float edge = (1.0 - smoothstep(0.0, 0.03, behind)) * 0.6;
	// 走査線とノイズ
	float scan = 0.5 + 0.5 * sin(p.y * 1.6 + time * 9.0);
	float n = hash(floor(p / 3.0) + floor(time * 20.0));
	vec3 glow = sonar_color.rgb * (rings + cross_line + trail + edge);
	col += glow;
	col += sonar_color.rgb * (n - 0.5) * 0.08;
	col *= 0.9 + 0.1 * scan;
	// 自機のまわりは、覆わない
	float clear = smoothstep(clear_radius, clear_radius + 22.0, d);
	a *= clear;
	a = max(a, (trail + edge) * 0.5 * clear);
	COLOR = vec4(col, a * intensity);
}
