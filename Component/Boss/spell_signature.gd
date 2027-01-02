extends Node2D
## カウンター大技の「ボスごとの固有の攻撃」。ボス(Enemy)の子に置き、Spell Path の CounterSpell が撃っているあいだだけ動く。
## ブラックスワンの溜め撃ち(spell_charge_shot.gd)と同じ役目で、敵ごとに形を変える。どれもカウンター弾(金色の輪)は、返して当てれば COUNTER BREAK。
##   TANK    … 戦車「主砲斉射」: 照準が自機を追って固定 → 凍った砲弾を3連射(反動つき)。砲弾は途中で割れて、氷の輪になる
##   BIRTH   … UNION「産声」: ボスのまわりに卵が1つずつ生まれ、心臓のように脈打ってから、順に自機へ飛ぶ
##   GIGA    … ヌクレオ「ギガ・コア」: 弾幕はそのまま。巨大弾が出た瞬間に画面が揺れ、飛ぶあいだ稲妻をまとう
##   HYDRA   … ヌクレオ「九頭竜」: 弾幕はそのまま。首の弾とボスを、うねる竜の首でつなぐ

enum Style { TANK, BIRTH, GIGA, HYDRA }

const ORB : PackedScene = preload("res://GameScene/Bullet/E_Massive_Light_Green.tscn")
const ICE : PackedScene = preload("res://GameScene/Bullet/E_Blue_Cian.tscn")

@export var style : Style = Style.TANK
@export var spell_path : NodePath = ^"../CounterSpell"
## 大技が始まってから最初の攻撃まで / 1回の攻撃の周期(秒)
@export var first_delay : float = 3.0
@export var cycle : float = 6.0
## ボスから見た撃ち出し位置
@export var muzzle : Vector2 = Vector2(0, 50)
## カウンター弾として返したときの割合
@export var counter_ratio : float = 0.06

var _enemy : Enemy
var _spell : CounterSpell
var _time : float = 0.0
## 今の攻撃が始まってからの時間(していなければ -1)
var _t : float = -1.0
var _step : int = 0
var _aim : Vector2
## 追いかけている弾: {"b": 弾, "age": 秒, ...}
var _tracked : Array[Dictionary] = []

func _ready() -> void:
	_enemy = get_parent() as Enemy
	top_level = true
	z_index = 4
	_spell = get_node_or_null(spell_path) as CounterSpell

func _physics_process(delta : float) -> void:
	if _enemy == null or _spell == null or not _spell.is_active() or _enemy._is_dead:
		# 描いた絵は、描き直すまで画面に残る。攻撃の途中で大技が終わったら、照準を消すために描き直す
		if _t >= 0.0 or not _tracked.is_empty():
			queue_redraw()
		_time = 0.0
		_t = -1.0
		_tracked.clear()
		return
	_time += delta
	_tracked = _tracked.filter(func(d : Dictionary) -> bool: return is_instance_valid(d["b"]) and (d["b"] as EnemyBullet).is_normal())
	for d in _tracked:
		d["age"] += delta
	match style:
		Style.TANK: _tank(delta)
		Style.BIRTH: _birth(delta)
		_: _decorate()
	queue_redraw()

func _tier() -> int:
	return clampi(DifficultyTuning.chosen(), 0, 3)

func _player_pos() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player.global_position if player else _enemy.global_position + Vector2(0, 280)

func _muzzle() -> Vector2:
	return _enemy.global_position + muzzle

## 攻撃の始まりを待つ。始まっていれば true
func _running(delta : float) -> bool:
	if _t < 0.0:
		if _time >= first_delay and not EnemyShooter.is_holding_fire():
			_t = 0.0
			_step = 0
		return false
	_t += delta
	if _t >= cycle:
		_t = 0.0
		_step = 0
	return true

# --- 戦車: 主砲斉射 ---
func _tank(delta : float) -> void:
	if _running(delta):
		if _t < 1.2:
			_aim = _player_pos() # 照準が追う(撃つ 0.4 秒前に固定)
		elif _step < 3 and _t >= 1.6 + _step * 0.28:
			_step += 1
			var dir := (_aim - _muzzle()).angle() + deg_to_rad([0.0, -14.0, 14.0][_step - 1])
			var shell := _orb(_muzzle(), dir, [190.0, 220.0, 250.0, 280.0][_tier()], 2.0, counter_ratio)
			shell.modulate = Color(0.65, 1.1, 1.5)
			_tracked.append({"b": shell, "age": 0.0})
			_boom(_muzzle(), 0.9, 5.0)
			SpriteShake.shake(_enemy, 5.0)
	# 途中まで飛んだ砲弾は、割れて氷の輪になる(その前に返せば COUNTER BREAK)
	var split_y := CameraView.visible_rect(_enemy).position.y + 265.0
	for d in _tracked.duplicate():
		var shell := d["b"] as EnemyBullet
		if shell.global_position.y >= split_y:
			var way : int = [6, 8, 10, 12][_tier()]
			for i in way:
				_plain(ICE, shell.global_position, TAU * (i + 0.5) / way, 85.0)
			Explosion.spawn(get_tree(), Explosion.WAVE, shell.global_position, 0.8)
			shell.vanish()
			_tracked.erase(d)

# --- UNION: 産声 ---
func _birth(delta : float) -> void:
	if not _running(delta):
		return
	var count : int = [3, 4, 5, 6][_tier()]
	if _step < count and _t >= _step * 0.25:
		var angle := lerpf(0.0, PI, (_step + 0.5) / count) # ボスの下半分の輪
		var at := _enemy.global_position + Vector2(cos(angle) * 125.0, sin(angle) * 85.0 + 10.0)
		var egg := _orb(at, PI * 0.5, 0.0, 1.5, counter_ratio)
		_tracked.append({"b": egg, "age": 0.0, "born": false, "order": _step})
		_step += 1
	for d in _tracked:
		var egg := d["b"] as EnemyBullet
		if not d["born"] and _t >= 2.6 + d["order"] * 0.3:
			d["born"] = true
			egg.setup(_player_pos() - egg.global_position, 40.0, 1.0, 190.0)
			_boom(egg.global_position, 0.7, 3.0)

# --- ヌクレオ: 弾幕が出したカウンター弾を飾る ---
func _decorate() -> void:
	for node in get_tree().get_nodes_in_group("enemy_bullet"):
		var bullet := node as EnemyBullet
		if bullet == null or bullet.counter_hp_ratio <= 0.0 or bullet.has_meta(&"signature") or not bullet.is_normal():
			continue
		bullet.set_meta(&"signature", true)
		_tracked.append({"b": bullet, "age": 0.0, "seed": _tracked.size() * 1.7})
		if style == Style.GIGA:
			_boom(bullet.global_position, 1.6, 8.0)

func _boom(at : Vector2, size : float, shake : float) -> void:
	Explosion.spawn(get_tree(), Explosion.WAVE, at, size)
	ScreenFlash.play(get_tree(), 0.3)
	var camera := get_viewport().get_camera_2d()
	if camera and camera.has_method("shake"):
		camera.shake(shake, 0.25)

func _plain(scene : PackedScene, at : Vector2, angle : float, speed : float) -> EnemyBullet:
	var bullet := scene.instantiate() as EnemyBullet
	get_tree().current_scene.add_child(bullet)
	bullet.source_id = _enemy.get_instance_id()
	bullet.global_position = at
	bullet.setup(Vector2.from_angle(angle), speed, 1.0)
	return bullet

func _orb(at : Vector2, angle : float, speed : float, size : float, ratio : float) -> EnemyBullet:
	var bullet := ORB.instantiate() as EnemyBullet
	bullet.scale *= size
	get_tree().current_scene.add_child(bullet)
	bullet.source_id = _enemy.get_instance_id()
	bullet.global_position = at
	bullet.counter_hp_ratio = ratio
	bullet.add_child(CounterMarker.new())
	bullet.setup(Vector2.from_angle(angle), speed, 1.0)
	return bullet

func _draw() -> void:
	if _enemy == null or _spell == null or not _spell.is_active():
		return
	match style:
		Style.TANK:
			if _t >= 0.0 and _t < 1.6:
				var locked := _t >= 1.2
				var color := Color(1.0, 0.3, 0.25) if locked and int(_t * 20.0) % 2 == 0 else Color(0.6, 0.95, 1.0)
				var r := lerpf(46.0, 16.0, minf(_t / 1.2, 1.0))
				draw_arc(_aim, r, 0.0, TAU, 32, color, 2.0)
				for i in 4:
					var out := Vector2.from_angle(i * PI * 0.5 + (_t * 3.0 if not locked else 0.0))
					draw_line(_aim + out * (r - 6.0), _aim + out * (r + 9.0), color, 2.0)
				draw_line(_muzzle(), _aim, Color(color, 0.35), 1.0)
				draw_circle(_muzzle(), 4.0 + 8.0 * _t, Color(0.7, 0.95, 1.0, 0.6))
		Style.BIRTH:
			if _t >= 0.0 and _t < 4.2:
				var beat := pow(maxf(sin(_t * TAU * 1.4), 0.0), 6.0)
				draw_circle(_enemy.global_position, 26.0 + 14.0 * beat, Color(1.0, 0.15, 0.3, 0.2 + 0.3 * beat))
				draw_arc(_enemy.global_position, 30.0 + 240.0 * fposmod(_t * 1.4, 1.0), 0.0, TAU, 48,
						Color(1.0, 0.35, 0.45, 0.5 * (1.0 - fposmod(_t * 1.4, 1.0))), 2.0)
			for d in _tracked:
				if not d["born"] and is_instance_valid(d["b"]):
					var egg := d["b"] as EnemyBullet
					draw_line(_enemy.global_position, egg.global_position, Color(1.0, 0.25, 0.35, 0.5), 2.0)
					draw_circle(egg.global_position, 16.0 + 4.0 * sin(d["age"] * 9.0), Color(1.0, 0.3, 0.4, 0.35))
		Style.GIGA:
			for d in _tracked:
				if not is_instance_valid(d["b"]):
					continue
				var core := d["b"] as EnemyBullet
				for i in 6:
					var angle : float = d["age"] * 4.0 + i * TAU / 6.0 + d["seed"]
					var points := PackedVector2Array()
					for k in 5:
						var out := Vector2.from_angle(angle + sin(d["age"] * 31.0 + k * 2.3 + i) * 0.35)
						points.append(core.global_position + out * (68.0 + 14.0 * k))
					draw_polyline(points, Color(0.75, 0.9, 1.0, 0.9), 2.5)
		Style.HYDRA:
			for d in _tracked:
				if d["age"] > 1.4 or not is_instance_valid(d["b"]):
					continue
				var head := d["b"] as EnemyBullet
				var from := _enemy.global_position
				var side := (head.global_position - from).orthogonal().normalized()
				var points := PackedVector2Array()
				for k in 17:
					var u := k / 16.0
					points.append(from.lerp(head.global_position, u) + side * sin(u * TAU * 1.5 - d["age"] * 9.0 + d["seed"]) * 18.0 * sin(u * PI))
				var alpha : float = 1.0 - d["age"] / 1.4
				draw_polyline(points, Color(0.2, 0.55, 0.25, 0.8 * alpha), 9.0)
				draw_polyline(points, Color(0.65, 1.0, 0.5, alpha), 3.0)
