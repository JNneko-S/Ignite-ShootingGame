extends Node
class_name SwanPeek
## ブラックスワン改が、道中の薄い弾幕の休憩地帯で「ちょっと顔を出す」演出。親は Enemy(blackswan_kai の見た目を使う)。
##   1. イージングで登場する(横から、または下から)。エンジンを吹かして、炎がちらつく
##   2. 画面の端へ寄って、内側の翼の砲(左から来て右翼、右から来て左翼)で、短く撃つ
##   3. ゆっくり、イージングで下へ下がって退場する
## 左右は Enemy の Mirror X で決める。false なら画面の左端に寄る(右翼で撃つ)、true なら右端(左翼で撃つ)。

enum Enter {
	SIDE,   ## 画面の横の外から
	BOTTOM, ## 画面の下から(いったん下で顔を出してから、端へ寄る)
}

@export var enter_from : Enter = Enter.BOTTOM
## 顔を出す位置: 画面の端から、機体の中心がどれだけ外にあるか(px)。0 なら半身が出る
@export var peek_outside : float = 0.0
## 撃つとき、内側へ出てくる量(px)
@export var lunge : float = 0.0
## 高さ: 画面の上から、画面の高さの何割か
@export_range(0.0, 1.0, 0.05) var height_ratio : float = 0.22
@export var enter_time : float = 2.2
## 下から出るとき、下で顔を出して止まる時間(秒)と、端へ寄る時間(秒)
@export var rise_hold : float = 1.0
@export var glide_time : float = 1.2
## 顔を出して、エンジンを吹かしてから撃つまでの時間(秒)
@export var idle_time : float = 1.6
@export var fire_time : float = 1.2
@export var leave_time : float = 3.2
@export var shot : ShotPattern
## 右の端(左翼で撃つ)ときの弾幕。弾は一度上へ上がり、そこから内側へカーブして下へ撃ってくる(Shot は左の端のとき、右回り)
@export var shot_alt : ShotPattern
## 空中の距離感: 雑魚(2)よりも下に描き、透かさずに、空気で霞んだ色(青みがかって暗い)と、少し小さい大きさにする
@export var draw_z : int = -2
@export var haze_tint : Color = Color(0.66, 0.72, 0.88, 1.0)
@export_range(0.3, 1.2, 0.01) var depth_scale : float = 0.8
@export var cannon_left : EnemyShooter
@export var cannon_right : EnemyShooter
@export var engines : Array[Node2D] = []
@export var flame_length : float = 220.0
@export var flame_width : float = 30.0
@export var sound : AudioStreamPlayer
## 使わない部品(ボスの動き・段階・援護など)。名前で探して消す
@export var unused_nodes : Array[String] = ["StateMachine", "BossPhaseController", "AfterburnerDive", "FighterMover",
		"BossScrollBoost", "ShadowFlyby", "SwanResupply", "Bullkan", "Bullkan2", "DummyR", "DummyL", "EnemyShooterComponent",
		"Node2D", "CrashFall", "FlyAway", "AttackAnimation", "ShadowRush", "BossShadowRush", "CounterSpell", "SwanUsurper"]

var _enemy : Enemy
var _flames : Array[AfterburnerFlame] = []
var _power : float = 0.0
var _time : float = 0.0

func _ready() -> void:
	_enemy = get_parent() as Enemy
	_enemy.z_index = draw_z
	# 無敵: 弾も当たらない(通り抜ける)
	_make_invincible.call_deferred() # 親の @onready(hurtbox)が済んでから
	_enemy.modulate = haze_tint
	_enemy.scale = Vector2.ONE * depth_scale
	for node_name in unused_nodes:
		var node := _enemy.get_node_or_null(node_name)
		if node and node != self:
			node.queue_free()
	for marker in engines:
		var flame := AfterburnerFlame.new()
		flame.length = flame_length
		flame.width = flame_width
		flame.hurt_power = 99.0 # 見た目だけ(当たらない)
		flame.z_index = draw_z + 1
		_enemy.add_child.call_deferred(flame)
		_enemy.move_child.call_deferred(flame, 0)
		_flames.append(flame)
	_enemy.global_position = Vector2(-2000.0, -2000.0) # 準備ができるまで、見えない所に置く
	_run.call_deferred()

func _make_invincible() -> void:
	var hurtbox := _enemy.get_node_or_null("Hurtbox") as Area2D
	if hurtbox:
		hurtbox.monitoring = false
		hurtbox.monitorable = false

func _process(delta : float) -> void:
	_time += delta
	var shown := _power * (0.85 + 0.15 * sin(_time * 40.0)) # 吹かして、ちらつく
	for i in _flames.size():
		if is_instance_valid(_flames[i]) and i < engines.size() and is_instance_valid(engines[i]):
			_flames[i].global_position = engines[i].global_position
			_flames[i].power = clampf(shown, 0.0, 1.0)

func _run() -> void:
	await get_tree().process_frame
	if not _alive():
		return
	var area := CameraView.visible_rect(_enemy)
	var from_left := not _enemy.mirror_x
	var dir_x := 1.0 if from_left else -1.0 # 画面の内側へ向かう向き
	var edge := area.position.x if from_left else area.end.x
	var y := area.position.y + area.size.y * height_ratio
	var out_x := edge - dir_x * (peek_outside + 150.0)
	var peek_x := edge - dir_x * peek_outside
	var cannon := cannon_right if from_left else cannon_left # 内側の翼
	if sound:
		sound.play()
	create_tween().tween_property(self, "_power", 0.55, enter_time)
	# ① 登場(イージング)
	if enter_from == Enter.BOTTOM:
		# 画面の端の下から、ひょっこり出てきて、画面の上部(Height Ratio)で止まる(半身。画面の中央へは来ない)
		_enemy.global_position = Vector2(peek_x, area.end.y + 260.0)
		await _move(Vector2(peek_x, y), enter_time, Tween.EASE_OUT, Tween.TRANS_BACK).finished
		await _wait(rise_hold)
		if not _alive():
			return
		create_tween().tween_property(self, "_power", 0.8, 0.4)
	else:
		_enemy.global_position = Vector2(out_x, y)
		await _move(Vector2(peek_x, y), enter_time, Tween.EASE_OUT, Tween.TRANS_CUBIC).finished
		await _wait(idle_time)
		if not _alive():
			return
		create_tween().tween_property(self, "_power", 0.8, 0.4)
		await _move(Vector2(peek_x + dir_x * lunge, y), 0.6, Tween.EASE_IN_OUT, Tween.TRANS_SINE).finished
	if not _alive():
		return
	# ② 内側の翼で撃つ
	if cannon and shot:
		cannon.only_when_on_screen = false
		cannon.set_patterns([(shot if from_left else (shot_alt if shot_alt else shot))] as Array[ShotPattern])
	await _wait(fire_time)
	if not _alive():
		return
	if cannon:
		cannon.stop()
	# ③ ゆっくり下へ下がって退場する(イージング)
	create_tween().tween_property(self, "_power", 0.5, 0.6)
	await _move(Vector2(_enemy.global_position.x, area.end.y + 300.0), leave_time, Tween.EASE_IN_OUT, Tween.TRANS_SINE).finished
	if _alive():
		_enemy.queue_free()

func _move(to : Vector2, duration : float, ease_type : Tween.EaseType, trans : Tween.TransitionType) -> Tween:
	var tween := create_tween()
	tween.tween_property(_enemy, "global_position", to, duration).set_trans(trans).set_ease(ease_type)
	return tween

func _wait(seconds : float) -> void:
	if is_inside_tree():
		await get_tree().create_timer(seconds, false).timeout

func _alive() -> bool:
	return is_instance_valid(_enemy) and _enemy.is_inside_tree() and not _enemy._is_dead
