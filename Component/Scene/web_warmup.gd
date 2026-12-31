extends RefCounted
class_name WebWarmup
## WebGL2(HTML5) 向けの事前ウォームアップ。
## ブラウザの WebGL2 では、シェーダー・GPUParticles2D・加算マテリアル・効果音などが
## 「初めて画面に描かれた／鳴らされた瞬間」に同期コンパイル・デコードされてカクつく
## (特に出撃直後の stage_intro や、初めてグレイズした瞬間の GrazeEffect)。
## ロード画面(LoadingOverlay)の黒幕の裏で、本物のシェーダーとパーティクルを数フレームずつ
## 実際に描画して GPU キャッシュを温めておくことで、本編開始後の引っかかりをなくす。

const _WebBuild := preload("res://Component/Settings/web_build.gd")

## Web 版で使用するシェーダー一式(ステージ開始・字幕・弾・エフェクトを網羅)
const SHADERS : Array[String] = [
	"res://GameScene/Player/ignite_flame.gdshader",
	"res://GameScene/Player/ignite_laser.gdshader",
	"res://GameScene/Effect/ignite_edge_glow.gdshader",
	"res://GameScene/Effect/fire_pierce.gdshader",
	"res://GameScene/Effect/attack_fx.gdshader",
	"res://Component/Motion/bank_tilt.gdshader",
	"res://Component/Beam/enemy_beam.gdshader",
	"res://Component/Part/part_barrier.gdshader",
	"res://Component/Score/gold_armor.gdshader",
	"res://Component/UI/logo_gradient_text.gdshader",
	"res://GameScene/UI/shutter.gdshader",
	"res://GameScene/UI/game_over_screen_fx.gdshader",
	"res://CPlus/bullet_anim.gdshader",
	"res://Shaders/chapter_caption_fx.gdshader",
	"res://Shaders/impact_frame.gdshader",
	"res://Shaders/fog_band.gdshader",
	"res://Shaders/scrolling_clouds.gdshader",
	"res://Shaders/sky_clouds.gdshader",
	"res://Shaders/sky_projection.gdshader",
	"res://Shaders/warning_glitch.gdshader",
	"res://Shaders/warp_gate.gdshader",
]

## 本物の ParticleProcessMaterial を含む GPUParticles2D シーン一式
const PARTICLE_SCENES : Array[String] = [
	"res://GameScene/Player/GrazeEffect.tscn",
	"res://GameScene/Intro/stage_intro.tscn",
	"res://GameScene/Intro/warp_gate.tscn",
	"res://GameScene/Effect/Particles/mist.tscn",
	"res://GameScene/Effect/Particles/orb_burst.tscn",
	"res://GameScene/Effect/Particles/orb_float.tscn",
	"res://GameScene/Effect/Particles/orb_gather.tscn",
	"res://GameScene/Effect/Particles/sparkle.tscn",
	"res://GameScene/Effect/Particles/streak.tscn",
	"res://GameScene/Effect/Particles/thruster.tscn",
	"res://GameScene/Effect/Particles/wind.tscn",
]

## 初回再生時のデコードスパイクを防ぐ主要効果音(出撃演出・グレイズ・ショット・爆発)
const WARM_SOUNDS : Array[String] = [
	"res://Assets/Sounds/Graze/AS_151526_シャッ（ライターを使って火を付ける）.mp3",
	"res://Assets/Sounds/Shot/AS_277791_ショットガンの銃声＿その４.mp3",
	"res://Assets/Sounds/Rockon/AS_119891_コックピットなどの細かい電子音_10.mp3",
	"res://Assets/Sounds/Explosive/AS_8381_ドカーンという爆発音.mp3",
	"res://Assets/Sounds/Explosive/AS_1474525_爆発01-1（短）.mp3",
	"res://Assets/Sounds/Start/AS_75293_敵ユニット出現.mp3",
	"res://Assets/Sounds/Start/AS_1432437_ワイヤー打ち出し＿バンヂリヂリヂリ.mp3",
	"res://Assets/Sounds/Warn/AS_816725_アラーム_警告音（ループ） (1).mp3",
	"res://Assets/Sounds/Music/AS_1240332_勇壮なプログレッシブブレイクス.mp3",
	"res://Assets/Sounds/Music/AS_951085_ハードコア＆DANCE：EDM【ループ】.mp3",
]

static var _done : bool = false

## ロード画面 1 つぶんのウォームアップ進行状態
var _stage_layer : CanvasLayer
var _holder : Node2D
var _white_tex : ImageTexture
var _tasks : Array[Callable] = []
var _task_index : int = 0
var _wait_frames : int = 0
var _active_nodes : Array[Node] = []
var _audio_players : Array[AudioStreamPlayer] = []

static func is_done() -> bool:
	return _done or not _WebBuild.is_web()

## ウォームアップの準備(LoadingOverlay の _ready から呼ぶ)
func begin(tree : SceneTree) -> void:
	_tasks.clear()
	_task_index = 0
	_wait_frames = 0
	if is_done():
		return
	if DisplayServer.get_name() == "headless":
		_done = true
		return

	_stage_layer = CanvasLayer.new()
	_stage_layer.name = "WebWarmupStage"
	_stage_layer.layer = 118 # LoadingOverlay(120) の黒幕の真裏
	tree.root.add_child(_stage_layer)

	_holder = Node2D.new()
	_holder.position = Vector2(168.0, 224.0)
	_stage_layer.add_child(_holder)

	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_white_tex = ImageTexture.create_from_image(img)

	# 1. 基本ブレンドモード・線描画(GrazeSparks 等)・CPUParticles2D・フォントアトラス
	_tasks.append(_warm_canvas_basics)

	# 2. シェーダーを 3 個ずつバッチ描画して WebGL2 コンパイルを確実に発火
	for i in range(0, SHADERS.size(), 3):
		var batch : Array[String] = []
		for j in range(i, mini(i + 3, SHADERS.size())):
			batch.append(SHADERS[j])
		_tasks.append(_warm_shader_batch.bind(batch))

	# 3. 各シーンから本物の GPUParticles2D を 2 シーンずつ確実に描画(Transform Feedback コンパイル)
	for i in range(0, PARTICLE_SCENES.size(), 2):
		var pbatch : Array[String] = []
		for j in range(i, mini(i + 2, PARTICLE_SCENES.size())):
			pbatch.append(PARTICLE_SCENES[j])
		_tasks.append(_warm_particle_batch.bind(pbatch))

	# 4. 主要効果音・SoundManager チャンネル・BGM の無音プリデコード
	_tasks.append(_warm_sounds)

## 1 フレーム進める。進み具合(0.0〜1.0)を返す。1.0 で完了
func step() -> float:
	if is_done():
		return 1.0
	if _wait_frames > 0:
		_wait_frames -= 1
		return _progress()
	_clear_active()
	if _task_index >= _tasks.size():
		_finish()
		return 1.0
	var task : Callable = _tasks[_task_index]
	_task_index += 1
	task.call()
	_wait_frames = 2 # 最低 2 フレーム GPU に確実に描画・Transform Feedback を完了させる
	return _progress()

func _progress() -> float:
	if _tasks.is_empty():
		return 1.0
	return clampf(float(_task_index) / float(_tasks.size()), 0.0, 0.99)

func _clear_active() -> void:
	for node in _active_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_active_nodes.clear()

func _finish() -> void:
	_clear_active()
	for p in _audio_players:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	_audio_players.clear()
	if is_instance_valid(_stage_layer):
		_stage_layer.queue_free()
		_stage_layer = null
	_done = true

## 中断時の後始末
func cleanup() -> void:
	_clear_active()
	for p in _audio_players:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	_audio_players.clear()
	if is_instance_valid(_stage_layer):
		_stage_layer.queue_free()
		_stage_layer = null

# ---------------------------------------------------------------- 各ウォームアップ処理

func _warm_canvas_basics() -> void:
	for blend in [CanvasItemMaterial.BLEND_MODE_ADD, CanvasItemMaterial.BLEND_MODE_SUB, CanvasItemMaterial.BLEND_MODE_MUL]:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = blend
		var spr := Sprite2D.new()
		spr.texture = _white_tex
		spr.material = mat
		_add_active(spr)

		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(-16, 0), Vector2(16, 0)])
		line.width = 3.0
		line.material = mat
		_add_active(line)

	var cpu := CPUParticles2D.new()
	cpu.texture = _white_tex
	cpu.amount = 4
	cpu.lifetime = 0.2
	cpu.emitting = true
	_add_active(cpu)

	# GrazeSparks と同じ draw_line / draw_arc + 加算合成の 2D プリミティブパイプラインも温める
	var sparks_probe := _DrawProbe.new()
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sparks_probe.material = add_mat
	_add_active(sparks_probe)

	# 初回グレイズ時の CPUParticles2D(64x64_Aura_3) + 日本語フォント/数字アトラスも温めておく
	if ResourceLoader.exists("res://Assets/Effect/64x64_Aura_3.png"):
		var graze_cpu := CPUParticles2D.new()
		graze_cpu.texture = ResourceLoader.load("res://Assets/Effect/64x64_Aura_3.png") as Texture2D
		graze_cpu.amount = 6
		graze_cpu.lifetime = 0.25
		graze_cpu.one_shot = true
		graze_cpu.emitting = true
		_add_active(graze_cpu)

	var warm_label := Label.new()
	warm_label.text = "0123456789x.+-!% BURN! GRAZE IGNITE MAX 弾炎体力の回避"
	if ResourceLoader.exists("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf"):
		warm_label.add_theme_font_override("font", ResourceLoader.load("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf") as Font)
	warm_label.add_theme_font_size_override("font_size", 12)
	warm_label.add_theme_constant_override("outline_size", 3)
	_add_active(warm_label)

	var warm_sys := RichTextLabel.new()
	warm_sys.bbcode_enabled = true
	warm_sys.size = Vector2(240.0, 48.0)
	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray(["Yu Gothic UI", "Meiryo", "Hiragino Sans", "Noto Sans CJK JP", "MS Gothic"])
	sys_font.font_weight = 700
	warm_sys.add_theme_font_override("normal_font", sys_font)
	warm_sys.add_theme_font_size_override("normal_font_size", 11)
	warm_sys.add_theme_constant_override("outline_size", 3)
	warm_sys.text = "弾をギリギリで避ける(グレイズ)と炎がたまる！体力・被弾・イグナイト"
	_add_active(warm_sys)

func _warm_shader_batch(paths : Array[String]) -> void:
	for path in paths:
		if not ResourceLoader.exists(path):
			continue
		var shader := ResourceLoader.load(path) as Shader
		if shader == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = shader
		# Sprite2D 用と ColorRect 用の両バリアントをまとめて温める
		var spr := Sprite2D.new()
		spr.texture = _white_tex
		spr.material = mat
		_add_active(spr)

		var rect := ColorRect.new()
		rect.size = Vector2(24.0, 24.0)
		rect.position = Vector2(-12.0, -12.0)
		rect.material = mat
		_add_active(rect)

func _warm_particle_batch(paths : Array[String]) -> void:
	for path in paths:
		_warm_particle_scene(path)

func _warm_particle_scene(path : String) -> void:
	if not ResourceLoader.exists(path):
		return
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	if inst == null:
		return
	var found : Array[GPUParticles2D] = []
	_collect_gpu_particles(inst, found)
	for orig in found:
		var p := GPUParticles2D.new()
		p.process_material = orig.process_material
		p.texture = orig.texture if orig.texture else _white_tex
		p.material = orig.material
		p.self_modulate = orig.self_modulate
		p.amount = clampi(orig.amount, 1, 10)
		p.lifetime = clampf(orig.lifetime, 0.2, 0.5)
		p.one_shot = orig.one_shot
		p.explosiveness = orig.explosiveness
		p.fixed_fps = orig.fixed_fps
		p.draw_order = orig.draw_order
		p.emitting = true
		p.restart()
		_add_active(p)
	inst.free()

func _collect_gpu_particles(node : Node, out : Array[GPUParticles2D]) -> void:
	if node is GPUParticles2D:
		out.append(node as GPUParticles2D)
	for child in node.get_children():
		_collect_gpu_particles(child, out)

func _warm_sounds() -> void:
	# SoundManager の専用チャンネルを事前に無音で生成・デコードしておく(初回グレイズ・ショット時のスパイク防止)
	var sm := _stage_layer.get_tree().root.get_node_or_null("SoundManager")
	var channel_map := {
		"res://Assets/Sounds/Graze/AS_151526_シャッ（ライターを使って火を付ける）.mp3": &"player_graze",
		"res://Assets/Sounds/Shot/AS_277791_ショットガンの銃声＿その４.mp3": &"player_shot",
	}
	for path in WARM_SOUNDS:
		if not ResourceLoader.exists(path):
			continue
		var stream := ResourceLoader.load(path) as AudioStream
		if stream == null:
			continue
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -80.0
		_stage_layer.add_child(player)
		if sm and channel_map.has(path) and sm.has_method("play_on_channel"):
			sm.call("play_on_channel", channel_map[path], player, 1.0, 0.0)
		else:
			player.play()
		_audio_players.append(player)

func _add_active(node : Node) -> void:
	_holder.add_child(node)
	_active_nodes.append(node)

class _DrawProbe extends Node2D:
	func _draw() -> void:
		draw_line(Vector2(-12, -4), Vector2(12, 4), Color(0.5, 0.9, 1.0, 0.8), 2.5)
		draw_arc(Vector2.ZERO, 16.0, -0.7, 0.7, 14, Color.WHITE, 2.5)
