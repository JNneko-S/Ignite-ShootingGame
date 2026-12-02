shader_type canvas_item;
// 水のエフェクト(SubMarine_WatterEffect)の、船のまわりのふち(波・泡)だけを残す。
// 絵の外側の、広い半透明の青緑(アルファ 0.52 くらい)は消す(島の氷の上に、四角いふちが出ないように)。
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a > 0.45 && tex.a < 0.6) {
		tex.a = 0.0;
	}
	COLOR = tex * COLOR;
}
