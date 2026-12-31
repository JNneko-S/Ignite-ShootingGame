shader_type canvas_item;

// 目への負担軽減（0.0 = OFF, 0.35 = SOFT, 0.80 = MAX）
// 高彩度の蛍光発色・眩しい純白ピーク・高周波点滅を穏やかに抑え、見やすさを保ったまま目の疲れを軽減する
uniform float eye_care : hint_range(0.0, 1.0) = 0.0;

varying flat vec2 frame_info;   // x: いまのコマ番号, y: 横のコマ数

void vertex() {
	frame_info = INSTANCE_CUSTOM.xy;
}

void fragment() {
	// MAX モード(>= 0.65)では高速コマ送り点滅を停止して光刺激を抑える!
	float frame_idx = (eye_care >= 0.65) ? 0.0 : frame_info.x;
	vec2 uv = vec2((UV.x + frame_idx) / max(frame_info.y, 1.0), UV.y);
	vec4 tex = texture(TEXTURE, uv);
	if (eye_care > 0.01 && tex.a > 0.01) {
		// 過飽和な蛍光紫・赤・青をわずかに落ち着かせ、眩しい純白芯を暖色寄りの目に優しい白へ丸める
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		vec3 calm = mix(tex.rgb, vec3(luma), eye_care * 0.24);
		vec3 warm_cap = vec3(1.0 - eye_care * 0.07, 1.0 - eye_care * 0.11, 1.0 - eye_care * 0.16);
		tex.rgb = min(calm * warm_cap, vec3(0.95 - eye_care * 0.12));
	}
	COLOR = tex;
}
