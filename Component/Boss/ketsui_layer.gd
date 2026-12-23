extends Node
## 4面のボスの元の弾幕はそのままに、ケツイ風の薄い層を上から重ねる部品。ボス(Enemy)の子に置く。
## 主砲が新しい弾幕を撃ち始めるたびに、少し遅れて、次の2つを交互に撃つ。
##   A: 自機狙いの重ね撃ち(速さ違いの層。難易度が上がると、少しずつ向きを回して「しなる」)
##   B: 全方位の輪が止まって、一度だけ自機へ向き直って加速する
## 難易度で変えるのは、way 数・層の数・速さ・回数だけ(形は変えない)。配列は [EASY, NORMAL, HARD, ANOTHER]。

var AIM_BULLET : PackedScene = load("res://GameScene/Bullet/E_Blue_Cian.tscn")
var RING_BULLET : PackedScene = load("res://GameScene/Bullet/E_Red_Normal.tscn")

const WAYS : Array[int] = [3, 3, 5, 5]
const LAYERS : Array[int] = [1, 2, 3, 3]
const SPEED : Array[float] = [140.0, 160.0, 185.0, 210.0]
const VOLLEYS : Array[int] = [1, 1, 2, 3]
const RING : Array[int] = [0, 10, 14, 18] # 0 なら輪は撃たない(A だけ)
const COOLDOWN : Array[float] = [7.0, 6.0, 5.0, 4.0]
const DELAY : float = 0.9
const WHIP_DEG : float = 2.5
const MUZZLE : Vector2 = Vector2(38, 8)

var _boss : Enemy
var _main : EnemyShooter
var _next_msec : int = 0
var _count : int = 0

func _ready() -> void:
	_boss = get_parent() as Enemy
	_connect.call_deferred()

func _connect() -> void:
	_main = _boss.get_node_or_null("EnemyShooterComponent") as EnemyShooter
	if _main:
		_main.pattern_started.connect(_on_pattern_started)

func _on_pattern_started(_pattern : ShotPattern) -> void:
	if GameClock.msec() < _next_msec:
		return
	var level := clampi(DifficultyTuning.chosen(), 0, 3)
	_next_msec = GameClock.msec() + int(COOLDOWN[level] * 1000.0)
	await get_tree().create_timer(DELAY, false).timeout
	if not _can_fire():
		return
	var ring : bool = _count % 2 == 1 and RING[level] > 0
	_count += 1
	if ring:
		_fire_ring(level)
	else:
		_fire_aimed(level)

func _can_fire() -> bool:
	if not is_inside_tree() or _boss.hp_component.hp <= 0 or _main.suppressed or EnemyShooter.is_holding_fire():
		return false
	if _boss.get_meta(&"tank_special", false):
		return false # 戦車の専用攻撃(TankSpecialAttacks)には重ねない
	return CameraView.visible_rect(_boss).has_point(_boss.global_position)

func _fire_aimed(level : int) -> void:
	var pattern := ShotPattern.new()
	pattern.bullet_scene = AIM_BULLET
	pattern.bullet_count = WAYS[level]
	pattern.spread_angle = 11.0 * (WAYS[level] - 1)
	pattern.line_count = LAYERS[level]
	pattern.line_speed_ratio = 0.16
	pattern.bullet_speed = SPEED[level]
	var side := 1.0 if _count % 4 < 2 else -1.0
	var aim := 0.0
	for i in VOLLEYS[level]:
		if i > 0:
			await get_tree().create_timer(0.1, false).timeout
		if not _can_fire():
			return
		var origin := _boss.global_position + Vector2(MUZZLE.x * side, MUZZLE.y)
		if i == 0:
			var player := get_tree().get_first_node_in_group("player") as Node2D
			if player == null:
				return
			aim = (player.global_position - origin).angle()
		EnemyShooter.spawn_bullets(DifficultyTuning.calibrated_copy(pattern), i, aim, origin, get_tree().current_scene, AIM_BULLET,
				false, deg_to_rad(WHIP_DEG * i * side))

func _fire_ring(level : int) -> void:
	var stop := BulletStep.new()
	stop.duration = 0.5
	stop.target_speed = 0.0
	stop.speed_trans = Tween.TRANS_LINEAR
	var wait := BulletStep.new()
	wait.duration = 0.25
	wait.target_speed = 0.0
	wait.speed_trans = Tween.TRANS_LINEAR
	var go := BulletStep.new()
	go.duration = 0.6
	go.turn_mode = BulletStep.TurnMode.AIM_PLAYER
	go.target_speed = SPEED[level]
	go.speed_trans = Tween.TRANS_LINEAR
	var pattern := ShotPattern.new()
	pattern.bullet_scene = RING_BULLET
	pattern.bullet_count = RING[level]
	pattern.spread_angle = 360.0
	pattern.aim_at_player = false
	pattern.bullet_speed = 175.0
	pattern.spawn_radius = 24.0
	pattern.motion = [stop, wait, go] as Array[BulletStep]
	EnemyShooter.spawn_bullets(DifficultyTuning.calibrated_copy(pattern), 0, PI * 0.5, _boss.global_position, get_tree().current_scene, RING_BULLET)
