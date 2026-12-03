shader_type canvas_item;
// レピド第三形態の深海の暗さ。自機のまわりだけ明るく、潜水艦のサーチライトの中も明るい。

uniform vec2 rect_size = vec2(672.0, 896.0);
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float light : hint_range(0.0, 1.0) = 0.0;
uniform float caught : hint_range(0.0, 1.0) = 0.0;
uniform vec2 player_pos = vec2(-9999.0);
uniform float player_radius = 95.0;
uniform vec2 cone_origin = vec2(0.0);
uniform float cone_angle = 1.5708;
uniform float cone_half = 0.23;
uniform float cone_length = 1000.0;
uniform float time = 0.0;
// 小さな灯(敵の灯など)。xy = 位置、z = 半径。lamp_count 個だけ使う
uniform vec3 lamps[24];
uniform int lamp_count = 0;
// 暗がりの深さ(弾がうっすら見えるくらいに、完全には黒くしない)
uniform float max_dark = 0.9;


float cone_mask(vec2 p) {
	vec2 to = p - cone_origin;
	float d = length(to);
	if (d < 1.0) return 1.0;
	float diff = abs(atan(sin(atan(to.y, to.x) - cone_angle), cos(atan(to.y, to.x) - cone_angle)));
	float edge = smoothstep(cone_half + 0.06, cone_half - 0.02, diff);
	float reach = smoothstep(cone_length, cone_length * 0.55, d);
	return edge * reach;
}

void fragment() {
	vec2 p = UV * rect_size;
	// 自機のまわり: まん中は明るく、外へいくほどゆっくり暗く(すこし揺らぐ)
	float wob = 1.0 + 0.04 * sin(time * 2.3 + atan(p.y - player_pos.y, p.x - player_pos.x) * 5.0);
	float pd = length(p - player_pos) / (player_radius * wob);
	float near = 1.0 - smoothstep(0.55, 1.0, pd);
	// 明るい円のすぐ外は、いちばん濃い闇(輪)
	float ring = smoothstep(1.0, 1.25, pd) * (1.0 - smoothstep(1.25, 2.6, pd));
	float c = cone_mask(p) * light;
	float lit = max(near, c * 0.92);
	for (int i = 0; i < lamp_count; i++) {
		float ld = length(p - lamps[i].xy) / max(lamps[i].z, 1.0);
		lit = max(lit, (1.0 - smoothstep(0.35, 1.0, ld)) * 0.8);
	}
	float a = darkness * max_dark * (1.0 - lit);
	a = min(a + darkness * ring * 0.08 * (1.0 - c), 0.97);
	// 深い海の色(真っ黒より、ほんの少し青い)
	vec3 col = vec3(0.0, 0.015, 0.04);
	// ライトの光(つかまると強く)
	vec3 beam = vec3(0.75, 0.95, 1.0) * c * (0.10 + 0.14 * caught) * darkness;
	// 船首のライトの灯
	float lamp = (1.0 - smoothstep(0.0, 22.0, length(p - cone_origin))) * light * darkness;
	COLOR = vec4(col + beam + vec3(lamp), max(a, max(length(beam) * 0.6, lamp)));
}
