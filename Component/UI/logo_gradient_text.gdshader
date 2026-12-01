shader_type canvas_item;
// 文字を、タイトルのロゴ(焼赫 IGNITE)と同じ、上が赤く下が暗い縦のグラデーションにする。
// 文字の色(font_color)が白い部分だけを塗り替え、縁取り(暗い色)はそのまま残す。

uniform vec4 top_color : source_color = vec4(1.0, 0.36, 0.16, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.42, 0.07, 0.04, 1.0);
// 文字の上端・下端(ノードの中の y、px)
uniform float top_y = 2.0;
uniform float bottom_y = 16.0;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	if (COLOR.r > 0.6 && COLOR.g > 0.6 && COLOR.b > 0.6) {
		float t = clamp((local_y - top_y) / max(bottom_y - top_y, 1.0), 0.0, 1.0);
		c.rgb = mix(top_color.rgb, bottom_color.rgb, t);
	}
	COLOR = c;
}
