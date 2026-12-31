shader_type canvas_item;
// 金色の装甲(イグナイトの出番の目印)。絵の明るさだけを使って、暗い金 → 金 → 白っぽい金に塗り替える。
// 元の絵の色に関係なく金色になるので、どの背景の上でも、ほかの雑魚と見分けられる
uniform vec3 dark : source_color = vec3(0.36, 0.17, 0.03);
uniform vec3 mid : source_color = vec3(0.93, 0.62, 0.12);
uniform vec3 light : source_color = vec3(1.0, 0.95, 0.66);
// 元の絵がこの明るさで、いちばん明るい金になる(暗い絵ほど小さくする)
uniform float white_point : hint_range(0.1, 1.0) = 0.55;

varying vec4 tint; // self_modulate(ショットを弾いたときの青白い光など)

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float l = clamp(dot(tex.rgb, vec3(0.3, 0.59, 0.11)) / white_point, 0.0, 1.0);
	vec3 gold = mix(mix(dark, mid, smoothstep(0.0, 0.45, l)), light, smoothstep(0.45, 1.0, l));
	COLOR = vec4(gold, tex.a) * tint;
}
