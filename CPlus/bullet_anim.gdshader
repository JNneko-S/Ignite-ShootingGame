shader_type canvas_item;

varying flat vec2 frame_info;   // x: いまのコマ番号, y: 横のコマ数

void vertex() {
	frame_info = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 uv = vec2((UV.x + frame_info.x) / frame_info.y, UV.y);
	COLOR = texture(TEXTURE, uv);
}
