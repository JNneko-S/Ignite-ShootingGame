extends Node2D
class_name CompassSonar
## COMPASS:32 のソナー(イグナイトの単押しの代わり)。自機(CompassPlayer)の子に置く。
##   ・効いているあいだ、画面の敵弾は全部「隠れる」: 海に潜ったように暗い影になり、自機に当たらず、グレイズもできない
##     (ソナーのあいだに新しく撃たれた弾も、すぐに隠れる)
##   ・隠れているあいだに自機に触れた弾は、その場で止まって、赤く光る
##   ・ソナーが切れたら、止まっていた赤い弾が、そこから全部はね返る。ほかの弾は浮かび上がって、元に戻る
## 自機のまわりに、ソナーの波(輪)が、くり返し広がる。ソナーのあいだは、画面が緑のソナー画面になり(弾より奥に描く)、
## 隠れた弾は、その上に緑の点として見える。

## 隠れた弾の色(ソナー画面の緑の点)と、しるしの付いた弾の色(その場で止まって、赤く光る)
const HIDDEN_COLOR : Color = Color(0.35, 1.5, 0.55, 0.8)
const MARKED_COLOR : Color = Color(2.4, 0.45, 0.35, 1.0)
const MARKED_BLIP : Color = Color(1.0, 0.25, 0.2)
const PING_COLOR : Color = Color(0.35, 1.0, 0.5)
const SCREEN_SHADER : Shader = preload("res://GameScene/Player/compass_sonar_screen.gdshader")

## 自機に「触れた」とみなす距離(px)
@export var touch_radius : float = 22.0 # 自機に GrazeArea がないときだけ使う(ふだんはグレイズの範囲と同じ)
## ソナーの波を出す間隔(秒)と、広がる速さ(px/秒)
@export var ping_interval : float = 0.5
@export var ping_speed : float = 480.0
## はね返した弾が、ほかの敵弾にも燃え移れる時間(ミリ秒)
@export var chain_window_msec : int = 600

var player : Player
var _active : bool = false
var _ping_wait : float = 0.0
var _pings : Array[Vector2] = [] # x = 半径, y = 濃さ
var _marked : int = 0

## チェインボーナス: ソナー中に弾に触れるたび、Chain Points × 倍率の点が入る。
## 倍率は触れるたびに小数で上がり(1 回目 1.00 倍 → 1000 回目 100.00 倍)、1000 を超えると、また 1 回目(1 倍)から
@export var chain_points : int = 100
const CHAIN_MAX : int = 1000
## CHAIN_MAX 回目の倍率
const CHAIN_MAX_MULT : float = 100.0
var chain : int = 0
## ソナーが終わったとき、自機からこの半径(px)の中にある敵弾を、全部消す(弾消し。消した弾はスコアアイテムになる)
@export var finish_item_radius : float = 48.0
const CHAIN_COLOR : Color = Color(0.45, 1.0, 0.6)
## スコアアイテムに変えた範囲を、一瞬だけ光る輪で見せる
var _item_ring : float = 0.0
var _item_ring_r : float = 0.0
## ソナー画面(弾より奥・敵より手前に、画面を覆う四角)と、その濃さ(0〜1)
var _screen : Node2D
var _screen_rect : ColorRect
var _screen_mat : ShaderMaterial
var _screen_k : float = 0.0
## ソナー画面に描く、隠れた弾の点と、しるしの付いた弾の点(世界の位置)
var _blips : PackedVector2Array = []
var _marked_blips : PackedVector2Array = []

func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 7
	tree_exiting.connect(_remove_screen)

func is_active() -> bool:
	return _active

## ソナーを出す(止めるのは finish。時間は GameManager が数える)
func start() -> void:
	_active = true
	_ping_wait = 0.0
	_marked = 0
	# チェインは、ソナーを何回出しても続く(1000 回で 100 倍まで育てられるように)。被弾すると、0 に戻る
	if player and not player.damaged.is_connected(_reset_chain):
		player.damaged.connect(_reset_chain)

## 被弾した: チェインが切れる
func _reset_chain() -> void:
	chain = 0
	_chain_show = 0.0

func _physics_process(delta : float) -> void:
	if player == null or not is_instance_valid(player):
		return
	global_position = player.global_position
	for i in _pings.size():
		_pings[i] = Vector2(_pings[i].x + ping_speed * delta, _pings[i].y - delta * 0.8)
	_pings = _pings.filter(func(p : Vector2) -> bool: return p.y > 0.0)
	if _active:
		_ping_wait -= delta
		if _ping_wait <= 0.0:
			_ping_wait = ping_interval
			_pings.append(Vector2(_touch_radius(), 1.0))
		_hide_bullets()
	_update_screen(delta)
	_item_ring = maxf(_item_ring - delta * 2.5, 0.0)
	_chain_pop = maxf(_chain_pop - delta * 6.0, 0.0)
	if not _active:
		_chain_show = maxf(_chain_show - delta * 1.2, 0.0) # ソナーが終わったら、少し残って消える
	if _active or not _pings.is_empty() or _item_ring > 0.0 or _chain_show > 0.0:
		queue_redraw()

## 画面の敵弾を隠す。自機に触れた弾には、しるしを付ける
func _hide_bullets() -> void:
	var center := player.global_position
	var reach := _touch_radius() * _touch_radius()
	_blips.clear()
	_marked_blips.clear()
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal() or bullet.is_unreflectable():
			continue
		if not bullet.has_meta(&"sonar_hidden"):
			bullet.set_meta(&"sonar_hidden", bullet.modulate) # 元の色を覚えておく
			bullet.modulate = HIDDEN_COLOR
		if bullet.monitorable:
			bullet.set_deferred("monitorable", false) # ほかの仕掛け(エコーで浮かぶなど)が戻しても、隠れたまま
		if not bullet.has_meta(&"sonar_marked") and bullet.global_position.distance_squared_to(center) <= reach:
			bullet.set_meta(&"sonar_marked", bullet.global_position) # 触れた所で止まる
			bullet.modulate = MARKED_COLOR
			bullet.speed = 0.0
			bullet.accel = 0.0
			bullet._motion.clear()
			bullet._split_in = -1.0
			_marked += 1
			_add_chain(bullet.global_position)
		if bullet.has_meta(&"sonar_marked"):
			bullet.global_position = bullet.get_meta(&"sonar_marked") # ほかの仕掛けが動かしても、止まったまま
		# ソナー画面の点(弾の絵の色に関係なく、緑の点で見せる)
		if bullet.has_meta(&"sonar_marked"):
			_marked_blips.append(bullet.global_position)
		else:
			_blips.append(bullet.global_position)

## ソナーが切れた: しるしの付いた弾をはね返し、ほかの弾は浮かび上がらせる
func finish() -> void:
	if not _active:
		return
	_active = false
	var params : IgniteParams = player.ignite_aura.params if player and player.ignite_aura else null
	var until := GameClock.msec() + chain_window_msec
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.has_meta(&"sonar_hidden"):
			continue
		var color : Color = bullet.get_meta(&"sonar_hidden")
		bullet.remove_meta(&"sonar_hidden")
		var marked := bullet.has_meta(&"sonar_marked")
		if marked:
			bullet.remove_meta(&"sonar_marked")
		if not bullet.is_normal():
			continue
		bullet.modulate = color
		if not bullet.has_meta(&"echo_dived"): # レピドのエコーで潜っている弾は、潜ったまま
			bullet.set_deferred("monitorable", true)
		if marked and params:
			bullet.ignite(params, until, false)
		else:
			var tween := bullet.create_tween()
			tween.tween_property(bullet, "modulate", Color(1.6, 2.0, 2.2, color.a), 0.05)
			tween.tween_property(bullet, "modulate", color, 0.2)
	_pings.append(Vector2(_touch_radius(), 1.4)) # 最後に大きな波
	_items_around()

func _draw() -> void:
	if _item_ring > 0.0:
		# スコアアイテムに変えた範囲: 金色がかった緑の輪が、少し広がりながら消える
		var k := 1.0 - _item_ring
		draw_arc(Vector2.ZERO, _item_ring_r * (1.0 + 0.25 * k), 0.0, TAU, 48, Color(0.8, 1.0, 0.5, 0.8 * _item_ring), 2.0)
		draw_circle(Vector2.ZERO, _item_ring_r, Color(0.6, 1.0, 0.5, 0.15 * _item_ring))
	_draw_chain()
	for p in _pings:
		var a := clampf(p.y, 0.0, 1.0)
		# ソナーの波動: 明るい縁と、うしろへ尾を引く帯
		draw_arc(Vector2.ZERO, p.x, 0.0, TAU, 96, Color(1.0, 1.0, 1.0, 0.5 * a), 1.5)
		draw_arc(Vector2.ZERO, maxf(p.x - 2.0, 1.0), 0.0, TAU, 96, Color(PING_COLOR, 0.8 * a), 3.0)
		draw_arc(Vector2.ZERO, maxf(p.x - 9.0, 1.0), 0.0, TAU, 96, Color(PING_COLOR, 0.3 * a), 10.0)
		draw_arc(Vector2.ZERO, maxf(p.x - 24.0, 1.0), 0.0, TAU, 96, Color(PING_COLOR, 0.12 * a), 20.0)
	if _active:
		var pulse_b := 0.75 + 0.25 * sin(GameClock.msec() / 1000.0 * 12.0)
		for at in _blips:
			var local := at - global_position
			draw_circle(local, 5.0, Color(PING_COLOR, 0.25))
			draw_circle(local, 2.6, Color(0.6, 1.0, 0.7, 0.9 * pulse_b))
		for at in _marked_blips:
			var local := at - global_position
			draw_circle(local, 9.0 * pulse_b, Color(MARKED_BLIP, 0.3))
			draw_circle(local, 3.8, Color(1.0, 0.55, 0.45, 0.95))
	if _active:
		# 触れる範囲(しるしが付く範囲)を、うっすら見せる
		var pulse := 0.5 + 0.5 * sin(GameClock.msec() / 1000.0 * 9.0)
		draw_arc(Vector2.ZERO, _touch_radius(), 0.0, TAU, 40, Color(PING_COLOR, 0.35 + 0.25 * pulse), 1.5)

# ---------------------------------------------------------------- ソナー画面

func _update_screen(delta : float) -> void:
	_screen_k = move_toward(_screen_k, 1.0 if _active else 0.0, delta / (0.2 if _active else 0.35))
	if _screen_k <= 0.0:
		_remove_screen()
		return
	if _screen == null:
		_screen = Node2D.new()
		_screen.z_as_relative = false
		_screen.z_index = 3 # 敵より手前、弾(4〜6)より奥: 弾は、緑の画面の上に見える
		_screen_rect = ColorRect.new()
		_screen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screen_mat = ShaderMaterial.new()
		_screen_mat.shader = SCREEN_SHADER
		_screen_rect.material = _screen_mat
		_screen.add_child(_screen_rect)
		get_tree().current_scene.add_child(_screen)
	var view := CameraView.visible_rect(player).grow(24.0)
	_screen.global_position = view.position
	_screen_rect.size = view.size
	_screen_mat.set_shader_parameter("rect_size", view.size)
	_screen_mat.set_shader_parameter("center", player.global_position - view.position)
	_screen_mat.set_shader_parameter("intensity", _screen_k)
	_screen_mat.set_shader_parameter("time", GameClock.msec() / 1000.0)

func _remove_screen() -> void:
	if _screen and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	_screen_mat = null

## 触れた弾を止める(跳ね返す)範囲: グレイズの範囲と同じ(低速中や、グレイズの範囲が変わったときも、それに合わせる)
func _touch_radius() -> float:
	if player and is_instance_valid(player.graze_area):
		return player.graze_area.current_radius()
	return touch_radius

# ---------------------------------------------------------------- 点

## 弾に触れた: チェインが1つ進み、Chain Points × 倍率(1 回目 1.00 倍から、触れるたびに小数で上がり、1000 回目で 100.00 倍)の点が入る。1000 を超えたら 1 回目から
func _add_chain(at : Vector2) -> void:
	chain += 1
	# 1000 を超えたヒットは、いちばん高い倍率のまま点が入り、そのあと 1 から数え直す(次のヒットが CHAIN 1)
	var overflow := chain > CHAIN_MAX
	var mult := CHAIN_MAX_MULT if overflow else chain_multiplier()
	var score_system := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	if score_system:
		score_system.add_points(roundi(chain_points * mult), at)
	if overflow:
		chain = 0
	# 表示は、自機の上の1か所を書き換える(文字が重ならないように)。増えた瞬間に、少し弾む
	_chain_pop = 1.0
	_chain_show = 1.0

## チェインの表示(自機の上、ソナー画面風の文字): 「CHAIN 37」と、倍率「x4.27」
const CHAIN_FONT : Font = preload("res://Assets/Fonts/DIGITEK.TTF")
## 倍率(小数)の字体: DIGITEK には小数点がないので、HUD の数字と同じ字体
const CHAIN_MULT_FONT : Font = preload("res://Assets/Fonts/micronian.ttf")
var _chain_pop : float = 0.0
var _chain_show : float = 0.0

func _draw_chain() -> void:
	if chain <= 0 or _chain_show <= 0.0:
		return
	var mult := chain_multiplier()
	var a := clampf(_chain_show * 2.0, 0.0, 1.0)
	var color := CHAIN_COLOR.lerp(Color(1.0, 1.0, 0.55), (mult - 1.0) / (CHAIN_MAX_MULT - 1.0))
	var size := 11 + roundi(4.0 * _chain_pop)
	var text := "CHAIN %d" % chain
	var mult_text := "x%.2f" % mult
	var w := CHAIN_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var mw := CHAIN_MULT_FONT.get_string_size(mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var x := -(w + 4.0 + mw) / 2.0
	var y := -34.0
	# 暗い帯(背景の上でも読めるように)と、文字
	draw_rect(Rect2(Vector2(x - 4.0, y - size), Vector2(w + mw + 12.0, size + 4.0)), Color(0.0, 0.08, 0.04, 0.6 * a))
	draw_string(CHAIN_FONT, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color.lerp(Color.WHITE, 0.5 * _chain_pop), a))
	draw_string(CHAIN_MULT_FONT, Vector2(x + w + 4.0, y), mult_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(color, 0.9 * a))

## 今のチェインの倍率(1.00〜100.00): 1 回目は 1 倍、触れるたびに 99/999(約 0.1)ずつ上がり、1000 回目で 100 倍
func chain_multiplier() -> float:
	return clampf(1.0 + (CHAIN_MAX_MULT - 1.0) * float(chain - 1) / float(CHAIN_MAX - 1), 1.0, CHAIN_MAX_MULT)

## ソナーが終わった: 自機のまわり(Finish Item Radius px)の敵弾を、全部消す(弾消し)。消した弾は、スコアアイテムになる。
## (はね返した弾は、もう燃えているので変わらない)
func _items_around() -> void:
	if player == null:
		return
	var center := player.global_position
	var reach := finish_item_radius
	var score_system := get_tree().get_first_node_in_group("score_system") as ScoreSystem
	var count := 0
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or bullet.global_position.distance_to(center) > reach:
			continue
		var at := bullet.global_position
		if bullet.burn():
			count += 1
			if score_system:
				score_system.spawn_burn_item(at, 1)
	_item_ring = 1.0 if count > 0 else 0.0
	_item_ring_r = reach
