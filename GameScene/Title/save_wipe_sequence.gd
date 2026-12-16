extends CanvasLayer
## セーブデータを消すときの演出: シャッターが閉まる → シャッターの裏で大爆発 → 白い光 → タイトルへフェードイン。
## 爆発はシャッターより奥で起こす。見えるのは、揺れて歪むシャッター、こじ開いた隙間の炎、羽根の間から漏れる光と、吹き出す煙。
## ルートに置くので、タイトルを読み直しても消えない。セーブデータは、白い光で画面が隠れているあいだに消す。
## 画面の揺れと光の強さは、OPTION の SHAKE / FLASH に合わせる。文字は出さない。

const SHUTTER : PackedScene = preload("res://GameScene/UI/shutter.tscn")
const BOOM_SMALL : AudioStream = preload("res://Assets/Sounds/Explosive/AS_1634288_ボン！爆発音_中_01.mp3")
const TITLE := "res://title.tscn"

## 爆発の時刻(秒)と数、光って画面が隠れるまでの時間
## 爆発が続く時間(秒)と、大爆発が起きる位置(割合)、光って画面が隠れるまでの時間
const BLAST_TIME : float = 2.2
const BIG_AT : float = 0.6
const WHITE_TIME : float = 0.5
const FADE_TIME : float = 1.4

var _shutter : ShutterTransition
var _behind : Inferno
var _front : Leak
var _white : ColorRect
var _black : ColorRect

static func play(tree : SceneTree) -> void:
	var sequence : CanvasLayer = load("res://GameScene/Title/save_wipe_sequence.gd").new()
	tree.root.add_child(sequence)

func _ready() -> void:
	layer = 122 # いちばん手前(漏れる光・煙・白い光)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()

func _run() -> void:
	var view := get_viewport().get_visible_rect().size
	# 画面の下の操作は、演出のあいだ止める
	var blocker := Control.new()
	blocker.size = view
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(blocker)
	_shutter = SHUTTER.instantiate() as ShutterTransition
	_shutter.layer = layer - 1
	add_child(_shutter)
	_shutter.layout_open()
	await _shutter.close(0.55)
	await _wait(0.6) # 閉まったあとの、一瞬の静けさ
	# シャッターの裏(1つ奥の層)に、爆発を置く
	var back := CanvasLayer.new()
	back.layer = layer - 2
	add_child(back)
	_behind = Inferno.new()
	_behind.view = view
	back.add_child(_behind)
	_front = Leak.new()
	_front.view = view
	add_child(_front)
	_white = _cover(Color(1.0, 0.97, 0.9, 0.0), view)
	_black = _cover(Color(0.0, 0.0, 0.0, 0.0), view)
	await _explode(view)
	# 画面が隠れているあいだに、データを消してタイトルを読み直す
	var flash := create_tween()
	flash.tween_property(_white, "color:a", 1.0, WHITE_TIME * 0.4)
	flash.tween_property(_black, "color:a", 1.0, WHITE_TIME)
	await flash.finished
	SaveData.delete_all(get_tree())
	back.queue_free()
	_front.queue_free()
	_white.queue_free()
	_shutter.queue_free()
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE)
	await _wait(0.6)
	var fade := create_tween()
	fade.tween_property(_black, "color:a", 0.0, FADE_TIME).set_trans(Tween.TRANS_SINE)
	await fade.finished
	queue_free()

func _cover(color : Color, view : Vector2) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.size = view
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect

## 裏で小さい爆発が続いてシャッターが叩かれ、最後の大爆発で真ん中がこじ開く
func _explode(view : Vector2) -> void:
	var shake := float(GameSettings.shake_percent) / 100.0
	var top := _shutter.get_node("ShutterTop") as ColorRect
	var bottom := _shutter.get_node("ShutterBottom") as ColorRect
	var half := top.size.y
	var elapsed := 0.0
	var next := 0.0
	var kick := 0.0 # 爆風で叩かれた勢い(px)。すぐ戻る
	var gap := 0.0 # 真ん中がこじ開いた幅(px)
	var big := false
	while elapsed < BLAST_TIME:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		elapsed += delta
		next -= delta
		if next <= 0.0 and not big:
			next = lerpf(0.34, 0.1, elapsed / (BLAST_TIME * BIG_AT))
			var at := Vector2(randf_range(0.1, 0.9) * view.x, view.y * 0.5 + randf_range(-0.28, 0.28) * view.y)
			_behind.burst(at, randf_range(50.0, 100.0))
			_front.hit(at, 0.55)
			kick = randf_range(5.0, 11.0)
			_boom(-9.0, randf_range(0.6, 0.85))
		if not big and elapsed >= BLAST_TIME * BIG_AT:
			big = true
			_behind.burst(view * 0.5, 360.0)
			_front.hit(view * 0.5, 1.0)
			kick = 30.0
			for pitch in [0.45, 0.65, 0.95]:
				_boom(-1.0, pitch)
		kick = move_toward(kick, 0.0, delta * (60.0 if big else 45.0))
		if big:
			gap = move_toward(gap, 46.0, delta * 150.0)
		var jolt := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * kick * shake
		# 上下の板は、別々に叩かれる(叩かれるたびに、真ん中に隙間ができて炎がのぞく)
		top.position = Vector2(jolt.x, -gap - kick * (0.35 + 0.65 * shake) + minf(jolt.y, 0.0))
		bottom.position = Vector2(-jolt.x, half + gap + kick * (0.35 + 0.65 * shake) + maxf(jolt.y, 0.0))
		_front.gap_top = top.position.y + half
		_front.gap_bottom = bottom.position.y
		_front.heat = clampf(elapsed / (BLAST_TIME * BIG_AT), 0.0, 1.0)

func _boom(volume : float, pitch : float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = BOOM_SMALL
	player.volume_db = volume
	player.pitch_scale = pitch
	player.bus = &"SFX"
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)

func _wait(seconds : float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

## シャッターの裏: 暗い中の炎と爆発(隙間からだけ見える)
class Inferno extends Node2D:
	var view : Vector2
	var _balls : Array[Dictionary] = []
	var _time : float = 0.0

	func burst(at : Vector2, radius : float) -> void:
		_balls.append({"p": at, "r": radius, "age": 0.0, "life": 0.6 + radius / 500.0})

	func _process(delta : float) -> void:
		_time += delta
		for ball in _balls:
			ball["age"] += delta
		_balls = _balls.filter(func(b : Dictionary) -> bool: return b["age"] < b["life"])
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(-view * 0.5, view * 2.0), Color(0.12, 0.02, 0.0))
		# 燃え広がる炎
		for i in 14:
			var at := Vector2(fposmod(i * 71.0, view.x), view.y * 0.5 + sin(_time * 7.0 + i) * 26.0)
			draw_circle(at, 34.0 + sin(_time * 11.0 + i * 2.0) * 9.0, Color(1.0, 0.35, 0.02, 0.55))
			draw_circle(at, 15.0, Color(1.0, 0.75, 0.2, 0.7))
		for ball in _balls:
			var k : float = ball["age"] / ball["life"]
			var r : float = ball["r"] * (1.0 - pow(1.0 - k, 3.0))
			var fade := 1.0 - k * k
			draw_circle(ball["p"], r, Color(1.0, 0.3, 0.02, 0.85 * fade))
			draw_circle(ball["p"], r * 0.65, Color(1.0, 0.7, 0.15, 0.95 * fade))
			draw_circle(ball["p"], r * 0.35, Color(1.0, 1.0, 0.85, fade))

## シャッターの手前: 隙間と羽根の間から漏れる光・上下の端と隙間から吹き出す煙と火の粉
class Leak extends Node2D:
	const SLAT : float = 14.0 # shutter.tscn の羽根の高さ
	var view : Vector2
	var gap_top : float = 0.0
	var gap_bottom : float = 0.0
	var heat : float = 0.0
	var _glows : Array[Dictionary] = []
	var _puffs : Array[Dictionary] = []
	var _sparks : Array[Dictionary] = []
	var _time : float = 0.0

	## 裏の at で爆発した: そのあたりの羽根の間が光り、端から煙が吹き出す
	func hit(at : Vector2, power : float) -> void:
		_glows.append({"p": at, "power": power, "age": 0.0, "life": 0.45 + power * 0.6})
		for i in int(10 + power * 30):
			var side := 1.0 if i % 2 == 0 else -1.0
			var from := Vector2(randf() * view.x, view.y * 0.5)
			_sparks.append({"p": from, "v": Vector2(randf_range(-90.0, 90.0), side * randf_range(90.0, 380.0) * (0.5 + power)),
				"age": 0.0, "life": randf_range(0.3, 0.8)})
			if i % 2 == 0:
				var edge := Vector2(randf() * view.x, 0.0 if randf() < 0.5 else view.y)
				_puffs.append({"p": edge, "v": Vector2(randf_range(-20.0, 20.0), randf_range(-50.0, -10.0)),
					"r": randf_range(10.0, 26.0) * (0.7 + power), "age": 0.0, "life": randf_range(0.8, 1.6)})

	func _process(delta : float) -> void:
		_time += delta
		for list in [_glows, _puffs, _sparks]:
			for item in list:
				item["age"] += delta
		for item in _puffs + _sparks:
			item["p"] += item["v"] * delta
		_glows = _glows.filter(func(b : Dictionary) -> bool: return b["age"] < b["life"])
		_puffs = _puffs.filter(func(b : Dictionary) -> bool: return b["age"] < b["life"])
		_sparks = _sparks.filter(func(b : Dictionary) -> bool: return b["age"] < b["life"])
		queue_redraw()

	func _draw() -> void:
		var light := 0.35 + 0.65 * float(GameSettings.flash_percent) / 100.0
		# 羽根の間の筋が、爆発した所の近くから赤く光る
		for glow in _glows:
			var fade : float = 1.0 - glow["age"] / glow["life"]
			var at : Vector2 = glow["p"]
			var reach : float = 70.0 + 260.0 * glow["power"]
			var y := fposmod(view.y * 0.5, SLAT)
			while y < view.y:
				var near := 1.0 - absf(y - at.y) / reach
				if near > 0.0:
					var half_width : float = reach * near
					draw_line(Vector2(at.x - half_width, y), Vector2(at.x + half_width, y), Color(1.0, 0.45, 0.05, fade * near * light), 2.0 + 2.0 * glow["power"])
					draw_line(Vector2(at.x - half_width * 0.45, y), Vector2(at.x + half_width * 0.45, y), Color(1.0, 0.9, 0.55, fade * near * light), 1.0)
				y += SLAT
			draw_circle(at, reach * 0.55, Color(1.0, 0.35, 0.0, 0.12 * fade * light))
		# 真ん中の隙間の縁が、炎に照らされる(上下へにじむ光)
		var open := maxf(gap_bottom - gap_top, 0.0)
		var strength := heat * light * clampf(0.25 + open / 30.0, 0.0, 1.0) * (0.85 + 0.15 * sin(_time * 31.0))
		for i in 5:
			var spread := 5.0 + i * 9.0
			var color := Color(1.0, 0.55, 0.1, strength * (0.32 - i * 0.05))
			draw_rect(Rect2(-40.0, gap_top - spread, view.x + 80.0, spread), color)
			draw_rect(Rect2(-40.0, gap_bottom, view.x + 80.0, spread), color)
		for puff in _puffs:
			var k : float = puff["age"] / puff["life"]
			draw_circle(puff["p"], puff["r"] * (0.5 + k), Color(0.16, 0.12, 0.1, 0.55 * (1.0 - k)))
		for spark in _sparks:
			var fade : float = 1.0 - spark["age"] / spark["life"]
			draw_line(spark["p"], spark["p"] - spark["v"] * 0.03, Color(1.0, 0.75, 0.25, fade), 2.0)
