extends CanvasLayer
## ネクサニア・ディザスターが第3形態に入ったときの波動: ボスから輪が広がり、通ったところの画面が歪む。
## 同時に、画面全体が一瞬ゆらぐ。揺れの強さ・明るさは、設定の Shake / Flash に合わせる。

const TIME : float = 1.1

const _CODE := "
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 center = vec2(0.5);
uniform float progress = 0.0; // 0 → 1
uniform float wobble = 1.0;
uniform float glow = 1.0;

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 from = SCREEN_UV * size - center * size;
	float dist = length(from);
	vec2 dir = from / max(dist, 0.001);
	float reach = length(size) * 1.1;
	float radius = reach * (1.0 - pow(1.0 - progress, 2.0));
	float width = size.x * 0.11;
	float x = (dist - radius) / width;
	float ring = exp(-x * x);
	float fade = 1.0 - progress;
	// 輪の歪み(外へ押し出す)
	vec2 offset = dir * sin(x * 3.0) * ring * size.x * 0.055 * fade;
	// はじめの一瞬は、画面全体が横にゆらぐ
	float jolt = wobble * pow(max(1.0 - progress * 2.2, 0.0), 2.0);
	offset.x += sin(SCREEN_UV.y * 38.0 + progress * 60.0) * size.x * 0.022 * jolt;
	offset.y += sin(SCREEN_UV.x * 23.0 + progress * 45.0) * size.x * 0.008 * jolt;
	vec2 uv = SCREEN_UV - offset * SCREEN_PIXEL_SIZE;
	vec2 split = dir * SCREEN_PIXEL_SIZE * (ring * 9.0 + jolt * 7.0) * fade;
	vec3 color = vec3(texture(screen_texture, uv + split).r, texture(screen_texture, uv).g,
			texture(screen_texture, uv - split).b);
	color += vec3(1.0, 0.5, 0.15) * ring * ring * fade * 0.7 * glow;
	COLOR = vec4(color, 1.0);
}
"

static var _shader : Shader

var _material : ShaderMaterial

## boss の位置から波動を出す
static func spawn(boss : Node2D) -> void:
	var tree := boss.get_tree()
	if tree == null or tree.current_scene == null:
		return
	var wave = load("res://Component/Boss/doom_wave.gd").new()
	var viewport := boss.get_viewport()
	var at := viewport.get_final_transform() * boss.get_global_transform_with_canvas().origin
	tree.current_scene.add_child(wave)
	wave._start(at / Vector2(viewport.get_texture().get_size()))
	var camera := StageCamera.of(boss)
	if camera:
		camera.shake(18.0, 0.7)

func _start(center : Vector2) -> void:
	layer = 4 # ゲームの画面を歪ませる。点数やボスのゲージなどの文字(15 以上)は歪ませない
	if _shader == null:
		_shader = Shader.new()
		_shader.code = _CODE
	_material = ShaderMaterial.new()
	_material.shader = _shader
	_material.set_shader_parameter("center", center)
	_material.set_shader_parameter("wobble", GameSettings.shake_scale())
	_material.set_shader_parameter("glow", GameSettings.flash_scale())
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.material = _material
	add_child(rect)
	var tween := create_tween()
	tween.tween_method(func(v : float) -> void: _material.set_shader_parameter("progress", v), 0.0, 1.0, TIME)
	tween.tween_callback(queue_free)
