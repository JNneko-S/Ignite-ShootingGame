extends Node2D
class_name Typhoon
## 台風(Sea Ice Stage)。画面の中を、ゆっくり動く渦。風を巻き込む、大きな渦巻き。
##   ・渦に入った敵の弾は、渦の向きに沿って曲がっていく(中心に近いほど強く)。弾の速さは変わらない
##   ・自機と自機の弾は、曲がらない
##   ・見た目: 渦巻きの雲の腕(濃い影つき)・巻き込まれて流れる風の筋(弧を描く)・氷のかけら・目のまわりの壁・ときどき走る稲光
## ステージの "typhoon_on" / "typhoon_off" シグナルで、湧く・消える(Text が空なら全部の台風、"A" "B" なら、その Typhoon Id の台風だけ)。
## 動き: 湧いたときの場所(ワールドの横位置。自機を追いかけない)のまわりを、ゆっくり回るように動く(リサージュ)。
##       縦は、画面に対して決まった高さ。湧くときは、画面の外から風を巻きながら入ってくる。
## 回る向きは、湧くたびに、時計回り・反時計回りのどちらかになる(見た目も、弾の曲がる向きも)。
## 自機のビーム(レーザー)は、渦で途切れず、曲がらない。

## 台風の名前(シグナルの Text で呼び分ける。同時に2つ出すときは、別の名前にする)
@export var typhoon_id : String = "A"
## 渦の半径(px)
@export var radius : float = 165.0
## 曲がる強さ(中心での、弾が1秒に曲がる角度。度/秒。+ が時計回り)
@export var swirl_deg : float = 110.0
## 動き回る幅(px)と、動く速さ(1秒に何周期か。小さいほどゆっくり)。Roam Phase で、2つの台風の動きをずらす
@export var roam : Vector2 = Vector2(130.0, 100.0)
@export var roam_speed : Vector2 = Vector2(0.055, 0.04)
@export var roam_phase : float = 0.0
## 湧くときに、入ってくる向き(画面の外の、カメラの真ん中からのずれ。px)
@export var approach_from : Vector2 = Vector2(620.0, -340.0)
## 最初から出しておくか
@export var start_active : bool = false
## 見た目の濃さ
@export_range(0.0, 1.0, 0.05) var opacity : float = 0.6

## 強さ(0 = 消えている、1 = 全開)。シグナルで、時間をかけて変わる
var intensity : float = 0.0
var _target : float = 0.0
var _time : float = 0.0
var _spin : float = 0.0
var _center : Vector2 = Vector2.ZERO
var _runner : StageRunner
## 渦のまわりを巻いて飛ぶ、風の粒(角度 a・半径 r・角速度 w・大きさ・長さ・種類)
var _specks : Array[Dictionary] = []
## 湧いたときに、画面の外から入ってくる(1 → 0)
var _approach : float = 0.0
## 画面の外から入ってくるのにかかる秒数(ステージのシグナルでは 8 秒。ボスが呼ぶときは、速く入ってこられる)
var _approach_time : float = 8.0
var _flash : float = 0.0
## 渦の真ん中の、ワールドの横位置(湧いたときに決める。NAN なら、まだ決まっていない → 画面の真ん中)
var _anchor_x : float = NAN
## 回る向き(1 = 時計回り、-1 = 反時計回り)。湧くたびに、ランダムに決める
var _dir : float = 1.0
var _flash_wait : float = 3.0
const SPECK_MAX : int = 190

func _ready() -> void:
	BulletServerHost.require_nodes(get_tree()) # 弾に触る仕掛けがいつも動くので、C++ の弾にしない
	add_to_group("typhoon")
	z_as_relative = false
	z_index = -4 # 地面より手前、敵や弾より奥
	_time = roam_phase / maxf(TAU * roam_speed.x, 0.001)
	if start_active:
		intensity = 1.0
		_target = 1.0
	_connect.call_deferred()

func _connect() -> void:
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if _runner:
		_runner.stage_signal.connect(_on_signal)

func _on_signal(signal_name : String, text : String) -> void:
	if text != "" and text != typhoon_id:
		return
	if signal_name == "typhoon_on":
		_target = 1.0
		_approach = 1.0 # 画面の外から、風を巻きながら入ってくる
		_approach_time = 8.0
		_begin(NAN)
	elif signal_name == "typhoon_off":
		_target = 0.0

## 出ているか(強さが少しでもあれば)
func is_active() -> bool:
	return intensity > 0.05

## ボスが台風を呼ぶ(approach_seconds 秒で、画面の外から入ってくる)。もう出ているなら、そのまま。
## at_x: 渦の真ん中にする、ワールドの横位置(NAN なら、今の画面の真ん中)
func call_in(approach_seconds : float = 8.0, at_x : float = NAN) -> void:
	if _target >= 1.0 and is_active():
		return
	_target = 1.0
	_approach = 1.0
	_approach_time = maxf(approach_seconds, 0.1)
	_begin(at_x)

## 湧く: 場所(横位置)と、回る向きを決める
func _begin(at_x : float) -> void:
	if not is_active():
		_dir = 1.0 if randf() < 0.5 else -1.0
	_anchor_x = at_x if not is_nan(at_x) else CameraView.visible_rect(self).get_center().x

## 回る向き(1 = 時計回り、-1 = 反時計回り)
func spin_direction() -> float:
	return _dir

## ボスが台風を消す(ゆっくり弱まって消える)
func dismiss() -> void:
	_target = 0.0

## 呼ばれてから、渦が強まって、画面の中まで入ってきたか
func is_ready() -> bool:
	return intensity > 0.7 and _approach < 0.3

## ワールドの位置 p が、渦の中でどのくらい強く効くか(0〜1)
func strength_at(p : Vector2) -> float:
	var d := p.distance_to(global_position)
	if d >= radius:
		return 0.0
	return (1.0 - d / radius) * intensity

func _physics_process(delta : float) -> void:
	_time += delta
	intensity = move_toward(intensity, _target, delta / 2.5)
	var view := CameraView.visible_rect(self)
	_center = view.get_center()
	if not is_nan(_anchor_x):
		_center.x = _anchor_x # 横は、湧いたところに留まる(自機を追いかけない)
	_approach = move_toward(_approach, 0.0, delta / _approach_time)
	var coming := approach_from * (_approach * _approach)
	global_position = _center + Vector2(sin(_time * roam_speed.x * TAU) * roam.x, cos(_time * roam_speed.y * TAU) * roam.y) + coming
	if intensity <= 0.001:
		return
	_spin += delta * 1.1
	var turn := deg_to_rad(swirl_deg) * delta * _dir
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or not bullet.is_normal():
			continue
		var k := strength_at(bullet.global_position)
		if k <= 0.0:
			continue
		bullet.direction = bullet.direction.rotated(turn * k)
		bullet.rotation = bullet.direction.angle() + PI / 2.0
	_bend_player_shots(delta)

## 自機の弾(ビームの見えない弾も)は、渦に入ると、弾ごとにばらばらな向き・強さで、でたらめに曲がる。
## ロックショット・VESPA のスナイパー・BASTION のショットガン(storm_proof / center_aim / life)は曲がらない。
## イグナイトで跳ね返した弾は EnemyBullet(IGNITED)なので、上の敵弾の処理でも曲がらない。
func _bend_player_shots(delta : float) -> void:
	for node in get_tree().get_nodes_in_group("player_shot"):
		var shot := node as Bullet
		if shot == null or shot.storm_proof or shot.center_aim or shot.life > 0.0:
			continue
		var shot_sprite := shot.get_node_or_null("Sprite2D") as CanvasItem
		if shot_sprite and not shot_sprite.visible:
			continue # ビーム(レーザー)の見えない弾は、曲げない
		var k := strength_at(shot.global_position)
		if k <= 0.0:
			continue
		if not shot.has_meta(&"storm_turn"):
			# はじめて渦に入った: この弾の曲がり方を決める(右へも左へも、強くも弱くも)
			var sign_ := -1.0 if randf() < 0.5 else 1.0
			shot.set_meta(&"storm_turn", deg_to_rad(randf_range(160.0, 520.0)) * sign_)
			shot.set_meta(&"storm_wobble", randf() * TAU)
			# ビームの見えない弾は、ビームが渦で途切れるので、ここから見えるようにする
			var sprite := shot.get_node_or_null("Sprite2D") as CanvasItem
			if sprite and not sprite.visible:
				sprite.visible = true
				shot.modulate = Color(1.3, 1.1, 0.9, 0.9)
		var base : float = shot.get_meta(&"storm_turn")
		var wobble : float = shot.get_meta(&"storm_wobble")
		# ときどき曲がる向きが揺れる(まっすぐな弧にならず、ふらふら変な方向へ流れる)
		var rate := base * (0.6 + 0.8 * sin(_time * 9.0 + wobble)) + sin(_time * 5.0 + wobble * 2.0) * 3.0
		shot.direction = shot.direction.rotated(rate * k * delta)
		shot.rotation = shot.direction.angle() + PI / 2.0

## 自機のビームが、渦にさえぎられるところ(PlayerBeam が聞く)。ビームは渦で途切れないので、いつも INF
func beam_entry_y(_beam_x : float, _from_y : float) -> float:
	return INF

func _process(delta : float) -> void:
	_update_specks(delta)
	_flash = maxf(_flash - delta * 3.0, 0.0)
	if intensity > 0.6:
		_flash_wait -= delta
		if _flash_wait <= 0.0:
			_flash = 1.0
			_flash_wait = randf_range(2.5, 5.5) # ときどき、渦の中で稲光が走る
	queue_redraw()

## 渦のまわりを巻く風の粒を、増やして・動かす(強さと、画面に入った度合いで、数が変わる)
func _update_specks(delta : float) -> void:
	if intensity > 0.01 and _specks.size() < SPECK_MAX:
		var spawn_n := int(round(SPECK_MAX * 1.1 * delta * intensity)) + (1 if randf() < 0.7 * intensity else 0)
		for i in spawn_n:
			_specks.append({"a": randf() * TAU, "r": radius * randf_range(0.7, 1.4), "w": randf_range(1.8, 3.2), "s": randf_range(1.4, 3.6), "tail": randf_range(0.18, 0.5), "chip": randf() < 0.22})
	for sp in _specks:
		var inner : float = 1.0 - clampf(float(sp["r"]) / radius, 0.0, 1.0)
		sp["a"] = float(sp["a"]) + float(sp["w"]) * (1.0 + inner * 2.8) * delta # 中心ほど速く回る
		sp["r"] = float(sp["r"]) - radius * (0.13 + 0.1 * inner) * delta # だんだん巻き込まれる
	_specks = _specks.filter(func(sp : Dictionary) -> bool: return float(sp["r"]) > radius * 0.06)

func _draw() -> void:
	if intensity <= 0.001:
		return
	var a := opacity * intensity
	# 反時計回りのときは、左右を反転して描く(渦の巻きも、回る向きも、逆になる)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_dir, 1.0))
	# 外側の、ぼんやりした雲のうず(大きな円盤が、ゆっくり回る)
	for i in 5:
		var r := radius * (1.15 - i * 0.2)
		draw_circle(Vector2.ZERO, r, Color(0.78, 0.88, 0.95, a * (0.05 + 0.02 * i)))
	# 渦巻きの腕: 外から中心へ巻き込む、太い雲。濃い影の下地を敷いてから、白を重ねる
	var arms := 6
	for arm in arms:
		var points := PackedVector2Array()
		var start := _spin + TAU * arm / float(arms)
		for i in 34:
			var t := float(i) / 33.0
			var r := radius * (1.05 - t * 0.95)
			var ang := start + t * 4.2 # 腕の巻き(多いほど、きつく巻く)
			points.append(Vector2(cos(ang), sin(ang)) * r)
		for i in range(1, points.size()):
			var k := float(i) / points.size()
			draw_line(points[i - 1], points[i], Color(0.08, 0.2, 0.28, a * 0.45 * (0.3 + k)), 6.0 + 12.0 * k)
		for i in range(1, points.size()):
			var k := float(i) / points.size()
			draw_line(points[i - 1], points[i], Color(0.94, 0.98, 1.0, a * (0.18 + 0.7 * k)), 3.0 + 8.0 * k)
	# 風の粒: 渦に巻き込まれて、弧を描いて流れる白い筋(氷のかけらも混じる)
	for sp in _specks:
		var r : float = sp["r"]
		var ang : float = sp["a"]
		var inner : float = 1.0 - clampf(r / radius, 0.0, 1.0)
		var fade : float = clampf(inner * 2.2, 0.0, 1.0) * clampf((radius * 1.4 - r) / (radius * 0.4), 0.0, 1.0)
		var span : float = float(sp["tail"]) * (1.0 + inner * 1.6)
		draw_arc(Vector2.ZERO, r, ang - span, ang, 8, Color(0.97, 0.99, 1.0, a * (0.25 + 0.7 * fade)), float(sp["s"]))
		if bool(sp["chip"]):
			var head := Vector2(cos(ang), sin(ang)) * r
			draw_rect(Rect2(head - Vector2(2, 2), Vector2(4, 4)), Color(0.85, 0.96, 1.0, a * fade))
	# 目のまわりの壁(渦の中心の、濃い輪)と、目
	draw_arc(Vector2.ZERO, radius * 0.17, 0.0, TAU, 32, Color(0.95, 0.99, 1.0, a * 0.8), 5.0)
	draw_arc(Vector2.ZERO, radius * 0.23, _spin, _spin + 4.6, 24, Color(1.0, 1.0, 1.0, a * 0.55), 3.0)
	draw_circle(Vector2.ZERO, radius * 0.13, Color(0.03, 0.1, 0.14, a * 0.95))
	# 稲光(ときどき)
	if _flash > 0.0:
		var bolt := PackedVector2Array()
		var p := Vector2(randf_range(-30.0, 30.0), -radius * 0.9)
		for i in 7:
			bolt.append(p)
			p += Vector2(randf_range(-22.0, 22.0), radius * 0.28)
		draw_polyline(bolt, Color(1.0, 1.0, 0.85, _flash * a), 3.0)
		draw_circle(Vector2.ZERO, radius * 0.9, Color(0.85, 0.95, 1.0, 0.1 * _flash * a))
