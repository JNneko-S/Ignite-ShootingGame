extends Node
class_name SwanUsurper
## (ANOTHER)3面ボスの追加ギミック。ブラックスワン -改- の子に置く。
## -改- が第三形態に入ろうとすると、ブラックスワン -亜- が割り込む:
##   1. -改- は撃つのも動くのもやめ、弾が当たらなくなる(画面の弾は消える)
##   2. 自機の後ろ(画面の下)から、-亜- の姿(当たり判定なし。見た目だけ)が上がってくる
##   3. -亜- が機雷を無数に -改- へ撃ち込み、続けてレーザーで撃ち抜く。-改- は連鎖して爆発し、大爆発して消える
##      (倒した扱いにはしない: ステージはクリアしない)
##   4. -亜- の姿は画面の下へ抜けて消え、本物の -亜- が呼ばれる(BossShadowRush で影が走ってから、上から突っ込んでくる)
##   5. そこから -亜- との戦闘(-亜- がこのステージの最後のボス。倒すとクリア)

## この段階(0 から)に入ろうとしたら割り込む
@export var trigger_phase : int = 2
## 割り込んでくるボスのシーン(-亜- は -改- を元にしたシーンなので、preload すると読み込みが循環する。使うときに読む)
@export_file("*.tscn") var usurper_scene_path : String = "res://GameScene/Enemy/Sky/blackswan_a.tscn"
@export var usurper_name : String = "ブラックスワン -亜-"
@export var usurper_thresholds : Array[float] = [0.66, 0.33]
## 機雷の数・撃ち込む時間(秒)
@export var mines : int = 40
@export var mine_time : float = 1.6
## レーザーで撃ち抜く時間(秒)
@export var laser_time : float = 0.9
## -亜- の姿の色(-亜- のシーンの modulate と同じ)
@export var usurper_tint : Color = Color(1, 0.62, 0.62, 1)

var _boss : Enemy
var _done : bool = false

func _ready() -> void:
	_boss = get_parent() as Enemy
	if _boss == null or not HazardRank.active:
		return
	_connect.call_deferred()

func _connect() -> void:
	for child in _boss.get_children():
		if child is BossPhaseController:
			child.phase_started.connect(_on_phase_started)

func _on_phase_started(index : int) -> void:
	if _done or index < trigger_phase or not is_instance_valid(_boss):
		return
	_done = true
	_run()

func _run() -> void:
	var tree := get_tree()
	# 1. -改- を止める
	_freeze()
	EnemyBullet.vanish_all(tree, _boss.global_position)
	var camera := StageCamera.of(_boss)
	var view := CameraView.visible_rect(_boss)
	# 2. 自機の後ろ(画面の下の外)から、-亜- の姿が上がってくる
	var ghost := _make_ghost()
	if ghost == null:
		_spawn_usurper()
		return
	tree.current_scene.add_child(ghost)
	var stand := Vector2(clampf(_boss.global_position.x, view.position.x + 90.0, view.end.x - 90.0), view.end.y - 70.0)
	ghost.global_position = Vector2(stand.x, view.end.y + 140.0)
	var rise := ghost.create_tween()
	rise.tween_property(ghost, "global_position", stand, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await rise.finished
	# 3. 機雷を無数に撃ち込む
	var step := mine_time / maxi(mines, 1)
	for i in mines:
		if not is_instance_valid(_boss) or not is_instance_valid(ghost):
			break
		var side := -1.0 if i % 2 == 0 else 1.0
		_mine(ghost.global_position + Vector2(side * randf_range(30.0, 60.0), -20.0),
			_boss.global_position + Vector2(randf_range(-80, 80), randf_range(-40, 40)), side)
		await tree.create_timer(step, false).timeout
	if camera:
		camera.shake(4.0, 0.3)
	# 4. レーザーで撃ち抜く
	if is_instance_valid(_boss) and is_instance_valid(ghost):
		await _laser(ghost, camera)
	if not is_instance_valid(_boss):
		_leave(ghost)
		return
	var center := _boss.global_position
	for i in 6:
		Explosion.spawn(tree, Explosion.EXPLOSIVE, center + Vector2.from_angle(TAU * i / 6.0) * 50.0, 2.0)
	Explosion.spawn(tree, Explosion.WAVE, center, 3.0)
	if camera:
		camera.shake(12.0, 0.8)
	HitStop.flash(tree)
	# 倒した扱いにしない(died を出さない)ので、ステージはクリアしない。消すだけ
	_boss.remove_from_group("enemy")
	_boss.queue_free()
	# 5. -亜- の姿は画面の下へ抜けて、本物が影と一緒に上から来る
	await tree.create_timer(0.5, false).timeout
	await _leave(ghost)
	_spawn_usurper()

## 本物の -亜- を呼ぶ(BossShadowRush で、影が通り過ぎてから、上から突っ込んでくる)
func _spawn_usurper() -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	var usurper_scene := load(usurper_scene_path) as PackedScene if usurper_scene_path != "" else null
	if runner == null or usurper_scene == null:
		return
	var event := SpawnEvent.new()
	event.enemy_scene = usurper_scene
	event.tag = "boss"
	event.is_boss = true
	event.boss_name = usurper_name
	event.boss_phase_thresholds = usurper_thresholds
	event.boss_time_bonus = true
	runner.spawn(event, 0)

## -亜- の姿(-改- の絵を写して、-亜- の色にする。当たり判定なし)。上を向いて飛ぶ
func _make_ghost() -> Node2D:
	var root := Node2D.new()
	root.z_as_relative = false
	root.z_index = -2 # 自機・弾より奥(自機の後ろを飛ぶ)
	root.rotation = PI
	root.modulate = usurper_tint
	var count := 0
	for child in _boss.get_children():
		var sprite := child as Sprite2D
		if sprite == null or sprite.texture == null:
			continue
		var copy := Sprite2D.new()
		copy.texture = sprite.texture
		copy.hframes = sprite.hframes
		copy.vframes = sprite.vframes
		copy.frame = sprite.frame
		copy.offset = sprite.offset
		copy.centered = sprite.centered
		copy.position = sprite.position
		copy.rotation = sprite.rotation
		copy.scale = sprite.scale
		copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(copy)
		count += 1
	if count == 0:
		root.free()
		return null
	return root

## 機雷を1つ撃つ(見た目だけ): 横へふくらみながら飛んで、当たったところで爆発する
func _mine(from : Vector2, to : Vector2, side : float) -> void:
	var mine := _MineFx.new()
	mine.z_as_relative = false
	mine.z_index = 6
	get_tree().current_scene.add_child(mine)
	mine.global_position = from
	var bulge := Vector2(side * randf_range(60.0, 140.0), randf_range(-40.0, 40.0))
	var time := randf_range(0.45, 0.7)
	var tween := mine.create_tween()
	tween.tween_method(func(k : float) -> void:
		mine.global_position = from.lerp(to, k) + bulge * sin(k * PI), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		Explosion.spawn(get_tree(), Explosion.EXPLOSIVE if randf() < 0.5 else Explosion.ZAKO, mine.global_position, randf_range(0.7, 1.2))
		if is_instance_valid(_boss):
			SpriteShake.shake(_boss, 3.0)
		mine.queue_free())

## 撃ち込む機雷の見た目(暗い赤の玉に、点滅する光)
class _MineFx extends Node2D:
	var _t := 0.0
	func _process(delta : float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 6.0, Color(0.25, 0.05, 0.08))
		draw_arc(Vector2.ZERO, 6.0, 0.0, TAU, 16, Color(1.0, 0.4, 0.4), 1.5)
		if int(_t * 16.0) % 2 == 0:
			draw_circle(Vector2.ZERO, 2.5, Color(1.0, 0.9, 0.6))

## レーザーで -改- を撃ち抜く(太い光が伸びて、当たったところが爆発し続ける)
func _laser(ghost : Node2D, camera : StageCamera) -> void:
	var tree := get_tree()
	var line := Line2D.new()
	line.z_as_relative = false
	line.z_index = 7
	line.width = 0.0
	line.default_color = Color(1.0, 0.45, 0.4, 0.95)
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var core := Line2D.new()
	core.width = 0.0
	core.default_color = Color(1.0, 0.95, 0.9, 1.0)
	line.add_child(core)
	tree.current_scene.add_child(line)
	var open := line.create_tween().set_parallel(true)
	open.tween_property(line, "width", 26.0, 0.12)
	open.tween_property(core, "width", 10.0, 0.12)
	if camera:
		camera.shake(6.0, laser_time)
	var t := 0.0
	while t < laser_time and is_instance_valid(_boss) and is_instance_valid(ghost):
		var from := ghost.global_position + Vector2(0, -40)
		var to := _boss.global_position
		line.points = PackedVector2Array([from, to])
		core.points = line.points
		line.width = 26.0 + sin(t * 50.0) * 4.0
		Explosion.spawn(tree, Explosion.EXPLOSIVE, to + Vector2(randf_range(-50, 50), randf_range(-25, 25)), randf_range(0.9, 1.5))
		SpriteShake.shake(_boss, 5.0)
		await tree.create_timer(0.08, false).timeout
		t += 0.08
	var close := line.create_tween().set_parallel(true)
	close.tween_property(line, "width", 0.0, 0.2)
	close.tween_property(core, "width", 0.0, 0.2)
	close.chain().tween_callback(line.queue_free)

## -亜- の姿が、画面の下へ抜けて消える
func _leave(ghost : Node2D) -> void:
	if not is_instance_valid(ghost):
		return
	var view := CameraView.visible_rect(ghost)
	var go := ghost.create_tween()
	go.tween_property(ghost, "global_position:y", view.end.y + 200.0, 0.7).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	go.tween_callback(ghost.queue_free)
	await go.finished

## 撃つのも動くのもやめて、弾が当たらなくなる
func _freeze() -> void:
	_boss.set_meta(&"hold_position", true)
	for node in _boss.find_children("*", "", true, false):
		if node is EnemyShooter:
			node.stop()
			node.enabled = false
		elif node is CollisionShape2D or node is CollisionPolygon2D:
			node.set_deferred("disabled", true)
		elif node.name in ["StateMachine", "FighterMover", "AfterburnerDive", "BossPhaseController"]:
			node.process_mode = Node.PROCESS_MODE_DISABLED

## 画面の上の外から刺さる光線(見た目だけ)
func _beam(from : Vector2, to : Vector2) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([from, to])
	line.width = 6.0
	line.default_color = Color(1.0, 0.35, 0.3, 0.95)
	line.z_as_relative = false
	line.z_index = 6
	get_tree().current_scene.add_child(line)
	var tween := line.create_tween()
	tween.tween_property(line, "width", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(line.queue_free)
