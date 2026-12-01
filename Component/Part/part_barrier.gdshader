shader_type canvas_item;
// バリアの膜(六角形の板)。UV の真ん中が中心、端が六角形の縁。
//   ・蜂の巣の網目(六角形のセル)。セルの中には、小さな六角形か五角形が、ゆっくり回りながら浮かぶ
//   ・縁が強く光る(内側へにじむ)。中心から波紋が外へ流れ、セルが順に明るくなる
//   ・斜めに光の帯が走る。flash で全体が白く光る

uniform vec4 tint : source_color = vec4(0.45, 0.9, 1.0, 1.0);
uniform float flash = 0.0;
uniform float alpha = 1.0;
uniform float cells = 4.5;
uniform float seed = 0.0;
// 0 より大きければ、縁までの割合がこれより内側は描かない(重ねた外の膜は、内の膜の外側だけを描く)
uniform float hollow = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

// 先がとがった向き(上下が頂点)の六角形の縁までの割合(0 = 中心, 1 = 縁)
float hex_edge(vec2 p) {
	p = abs(p);
	return max(p.x, p.x * 0.5 + p.y * 0.8660254) / 0.8660254;
}

float sd_hexagon(vec2 p, float r) {
	const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
	p = abs(p);
	p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
	p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
	return length(p) * sign(p.y);
}

float sd_pentagon(vec2 p, float r) {
	const vec3 k = vec3(0.809016994, 0.587785252, 0.726542528);
	p.x = abs(p.x);
	p -= 2.0 * min(dot(vec2(-k.x, k.y), p), 0.0) * vec2(-k.x, k.y);
	p -= 2.0 * min(dot(vec2(k.x, k.y), p), 0.0) * vec2(k.x, k.y);
	p -= vec2(clamp(p.x, -r * k.z, r * k.z), r);
	return length(p) * sign(p.y);
}

mat2 rot(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

void fragment() {
	// 膜の濃さ(modulate。張ってから消えていくときに下げる)。COLOR を上書きするので、先に取っておく
	float fade = COLOR.a;
	vec2 p = (UV - 0.5) * 2.0; // -1〜1
	float edge = hex_edge(p);
	if (edge > 1.0 || edge < hollow) {
		discard;
	}
	// 蜂の巣のセル
	vec2 uv = p * cells;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = uv - gv;
	float rnd = hash(id);
	// セルの縁(六角形の網目)
	float cell_d = max(abs(gv.x), dot(abs(gv), vec2(0.5, 0.8660254)));
	float grid = smoothstep(0.42, 0.5, cell_d);
	// セルの中の形: 六角形か五角形(セルごとに決まる)。ゆっくり回る
	vec2 q = rot(TIME * (rnd - 0.5) * 1.6 + rnd * 6.28) * gv;
	float inner_r = 0.2 + 0.08 * sin(TIME * 2.0 + rnd * 6.28);
	float sd = rnd < 0.5 ? sd_hexagon(q, inner_r) : sd_pentagon(q, inner_r);
	float inner = 1.0 - smoothstep(0.0, 0.035, abs(sd));
	// 中心から外へ流れる波紋(セルごとに明るくなる)
	float wave = pow(0.5 + 0.5 * sin(edge * 9.0 - TIME * 4.0), 6.0);
	// 斜めに走る光の帯
	float sweep = smoothstep(0.15, 0.0, abs(fract((p.x + p.y) * 0.35 - TIME * 0.45) - 0.5));
	// 縁の光(内側へにじむ)
	float rim = pow(edge, 7.0);
	float rim_line = smoothstep(0.93, 0.99, edge);
	float twinkle = step(0.82, fract(rnd * 7.0 + TIME * 0.35)) * 0.6;
	float lum = 0.06
		+ grid * (0.28 + 0.4 * wave)
		+ inner * (0.35 + 0.35 * wave + twinkle)
		+ rim * 0.7 + rim_line * 0.9
		+ sweep * 0.25;
	vec3 col = mix(tint.rgb, vec3(1.0), clamp(rim_line * 0.5 + inner * 0.25 + flash, 0.0, 1.0));
	COLOR = vec4(col, clamp(lum + flash * 0.5, 0.0, 1.0) * alpha * fade);
}
