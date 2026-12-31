shader_type canvas_item;
// 炎の跡(鏡)をくぐって貫通火炎弾になった自機ショットのシェーダー。
// 元の弾の色に関係なく、白熱の芯 + 燃えさかる金〜深紅の縁に塗り替えて、
// 「通常ショット」と「焼き撃ち貫通弾」が一目で別格に見えるようにする。

uniform vec3 core_color : source_color = vec3(1.0, 0.99, 0.86);
uniform vec3 mid_color : source_color = vec3(1.0, 0.62, 0.14);
uniform vec3 edge_color : source_color = vec3(0.95, 0.16, 0.04);
uniform float pulse_speed = 22.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a <= 0.01) {
		discard;
	}
	// ドット絵に合わせたコマ送り脈動
	float t = floor(TIME * 16.0) / 16.0;
	float l = dot(tex.rgb, vec3(0.3, 0.59, 0.11));
	// 弾の先端(UV.y が小さい側)と中心ほど白熱させる
	float center_x = 1.0 - abs(UV.x - 0.5) * 2.0;
	float tip = 1.0 - UV.y * 0.45;
	float flick = 0.08 * sin(UV.y * 18.0 + t * pulse_speed);
	float heat = clamp(l * 0.72 + center_x * 0.35 + tip * 0.18 + flick, 0.0, 1.0);
	vec3 col = edge_color;
	if (heat > 0.72) {
		col = core_color;
	} else if (heat > 0.42) {
		col = mid_color;
	}
	COLOR = vec4(col * 1.25, tex.a) * tint;
}
