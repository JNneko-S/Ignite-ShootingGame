extends Node
class_name SwanUsurper
## (ANOTHER)3面ボスの追加ギミック。ブラックスワン -改- の子に置く。
## -改- が第二形態に入ろうとすると、ブラックスワン -亜- が割り込む:
##   1. -改- は撃つのも動くのもやめ、弾が当たらなくなる(画面の弾は消える)
##   2. 自機の後ろ(画面の下)から、-亜- の姿(当たり判定なし。見た目だけ)が上がってくる
##   3. -亜- がミサイルを大量に -改- へ撃ち込む。-改- は連鎖して爆発し、大爆発して消える
##      (倒した扱いにはしない: ステージはクリアしない。-改- は隠すだけで、-亜- が出るまで残す)
##   4. -亜- の姿は、そのまま画面の上へ上がって、その場で本物の -亜- に入れ替わる
##   5. そこから -亜- との戦闘(-亜- がこのステージの最後のボス。倒すとクリア)

## この段階(0 から)に入ろうとしたら割り込む
@export var trigger_phase : int = 1
## 割り込んでくるボスのシーン(-亜- は -改- を元にしたシーンなので、preload すると読み込みが循環する。使うときに読む)
@export_file("*.tscn") var usurper_scene_path : String = "res://GameScene/Enemy/Sky/blackswan_a.tscn"
@export var usurper_name : String = "ブラックスワン -亜-"
@export var usurper_thresholds : Array[float] = [0.66, 0.33]
## 撃ち込むミサイルの数・撃ち続ける時間(秒)
@export var missiles : int = 64
@export var missile_time : float = 1.8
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
	EnemyBullet.vanish_all(tree, _boss.global_position, 0.35, true)
	var camera := StageCamera.of(_boss)
	var view := CameraView.visible_rect(_boss)
	# 2. 自機の後ろ(画面の下の外)から、-亜- の姿が上がってくる
	var ghost := _make_ghost()
	if ghost == null:
		_spawn_usurper(Vector2.INF)
		_boss.queue_free()
		return
	tree.current_scene.add_child(ghost)
	var stand := Vector2(clampf(_boss.global_position.x, view.position.x + 90.0, view.end.x - 90.0), view.end.y - 70.0)
	ghost.global_position = Vector2(stand.x, view.end.y + 140.0)
	var rise := ghost.create_tween()
	rise.tween_property(ghost, "global_position", stand, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await rise.finished
	# 3. ミサイルを大量に撃ち込む(翼の左右から、扇のように広がって -改- へ集まる)
	var step := missile_time / maxi(missiles, 1)
	for i in missiles:
		if not is_instance_valid(_boss) or not is_instance_valid(ghost):
			break
		var side := -1.0 if i % 2 == 0 else 1.0
		_missile(ghost.global_position + Vector2(side * (34.0 + (i % 5) * 18.0), 10.0),
			_boss.global_position + Vector2(randf_range(-110, 110), randf_range(-45, 45)), side)
		if camera and i % 8 == 0:
			camera.shake(3.0, 0.2)
		await tree.create_timer(step, false).timeout
	# 4. 当たり続けて、-改- が連鎖して爆発する
	var center := Vector2.ZERO
	for i in 18:
		if not is_instance_valid(_boss):
			break
		_boom(Explosion.EXPLOSIVE, _boss.global_position + Vector2(randf_range(-120, 120), randf_range(-55, 55)), randf_range(1.2, 2.2))
		SpriteShake.shake(_boss, 6.0)
		if camera:
			camera.shake(5.0, 0.1)
		await tree.create_timer(0.06, false).timeout
	if not is_instance_valid(_boss):
		_leave(ghost)
		return
	# 5. 大爆発
	center = _boss.global_position
	for i in 12:
		_boom(Explosion.EXPLOSIVE, center + Vector2.from_angle(TAU * i / 12.0) * (60.0 if i % 2 == 0 else 120.0), 3.0)
	_boom(Explosion.EXPLOSIVE, center, 6.0)
	_boom(Explosion.WAVE, center, 3.0)
	_boom(Explosion.WAVE, center, 1.8)
	if camera:
		camera.shake(18.0, 1.2)
	ScreenFlash.play(tree, 0.35)
	HitStop.flash(tree)
	# 倒した扱いにしない(died を出さない)。この部品は -改- の子なので、ここで消すと続きが動かず、
	# ボスがいなくなってステージがクリアになる。隠すだけにして、-亜- が出てから消す
	_boss.remove_from_group("enemy")
	_boss.visible = false
	# 6. -亜- の姿が、そのまま上へ上がって、本物に入れ替わる
	await tree.create_timer(0.5, false).timeout
	var at := Vector2.INF
	if is_instance_valid(ghost):
		var top := CameraView.visible_rect(ghost)
		at = Vector2(top.get_center().x, top.position.y + _arrive_y())
		var go := ghost.create_tween().set_parallel(true)
		go.tween_property(ghost, "global_position", at, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		go.tween_property(ghost, "modulate", Color.WHITE, 0.6).set_delay(0.7) # 本物の色へ
		await go.finished
	_spawn_usurper(at)
	if is_instance_valid(ghost):
		ghost.queue_free()
	_boss.queue_free()

## -亜- が上がりきる高さ(画面の上から px)。-改- の登場で止まる高さと同じ
func _arrive_y() -> float:
	for child in _boss.get_children():
		if child is BossShadowRush:
			return child.arrive_y
	return 125.0

## 本物の -亜- を呼ぶ。at が決まっていれば、影と突入の登場はせず、その場に出る
func _spawn_usurper(at : Vector2) -> void:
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
	BossShadowRush.appear_at = at
	runner.spawn(event, 0)
	BossShadowRush.appear_at = Vector2.INF

## -亜- の姿(-改- の絵を写して、-亜- の色にする。当たり判定なし)。上を向いて飛ぶ
func _make_ghost() -> Node2D:
	var root := Node2D.new()
	root.z_as_relative = false
	root.z_index = -2 # 自機・弾より奥(自機の後ろを飛ぶ)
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

## この演出の爆発は、-改- に当たっている絵なので、機体(z 2)より手前に出す(ふつうの爆発は機体の下)
func _boom(scene : PackedScene, at : Vector2, size : float) -> void:
	var effect := Explosion.spawn(get_tree(), scene, at, size)
	if effect:
		effect.z_as_relative = false
		effect.z_index = 7 # 撃ち込むミサイル(6)より上

## ミサイルを1発撃つ(見た目だけ): 横へふくらみながら、だんだん速く飛んで、当たったところで爆発する
func _missile(from : Vector2, to : Vector2, side : float) -> void:
	var missile := _MissileFx.new()
	missile.z_as_relative = false
	missile.z_index = 6
	get_tree().current_scene.add_child(missile)
	missile.global_position = from
	var bulge := Vector2(side * randf_range(40.0, 150.0), randf_range(-20.0, 60.0))
	var time := randf_range(0.5, 0.75)
	var tween := missile.create_tween()
	tween.tween_method(func(k : float) -> void:
		missile.move_to(from.lerp(to, k) + bulge * sin(k * PI)), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_boom(Explosion.EXPLOSIVE if randf() < 0.5 else Explosion.ZAKO, missile.global_position, randf_range(0.8, 1.3))
		if is_instance_valid(_boss):
			SpriteShake.shake(_boss, 3.0)
		missile.queue_free())

## 撃ち込むミサイルの見た目(進む向きへ頭を向けて、後ろに火と煙の尾を引く)
class _MissileFx extends Node2D:
	var _sprite : Sprite2D
	var _trail : Array[Vector2] = []
	var _t := 0.0
	func _ready() -> void:
		_sprite = Sprite2D.new()
		_sprite.texture = MissileLaser.TEX
		_sprite.hframes = MissileLaser.FRAMES
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.scale = Vector2.ONE * 0.6
		_sprite.rotation = PI # 絵は下向き。撃ち出しは上向き
		add_child(_sprite)
	func move_to(at : Vector2) -> void:
		var d := at - global_position
		if d.length() > 0.5:
			_sprite.rotation = d.angle() - PI / 2.0
		global_position = at
		_trail.append(at)
		if _trail.size() > 10:
			_trail.remove_at(0)
	func _process(delta : float) -> void:
		_t += delta
		_sprite.frame = int(_t * 22.0) % MissileLaser.FRAMES
		queue_redraw()
	func _draw() -> void:
		for i in range(1, _trail.size()):
			var k := float(i) / _trail.size()
			draw_line(_trail[i - 1] - global_position, _trail[i] - global_position, Color(1.0, 0.6, 0.3, 0.45 * k), 2.0 + 4.0 * k)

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
	_boss.set_meta(&"counter_spell", true) # 大技は始めない
	for node in _boss.find_children("*", "", true, false):
		if node is EnemyShooter:
			node.stop()
			node.enabled = false
		elif node is CollisionShape2D or node is CollisionPolygon2D:
			node.set_deferred("disabled", true)
		elif node.name in ["StateMachine", "FighterMover", "AfterburnerDive", "BossPhaseController"]:
			node.process_mode = Node.PROCESS_MODE_DISABLED

