extends Node
class_name TankSpecialAttacks
## 4面の戦車ボスの専用攻撃で、左右のサブ砲台を主砲に合わせる部品。ボス(Enemy)の子に置く。
##   ・2本の腕(Solo Patterns): 主砲だけで撃つ。サブ砲台は、撃ち終わるまで黙る
##   ・しなる2本の鎖(Chain Main): 主砲が青い弾を撃つあいだ、サブ砲台は赤い鎖(Chain Left / Right)に持ち替える。
##     鎖は、前半は決めた向きへまっすぐ、後半は外へ巻く
## どちらも、主砲が次の弾幕を撃ち始めたら、サブ砲台は元の弾幕に戻る。
## 専用攻撃のあいだは、ボスに SOLO の印を付ける(KetsuiLayer が、重ねる層を撃たない)。

const SOLO := &"tank_special"
## 鎖を振る強さ(度)。後半の w 発目で、CURL × w² だけ外へ向く
const CURL := 0.25

## 主砲だけで撃つ弾幕
@export var solo_patterns : Array[ShotPattern] = []
## 主砲がこれを撃つあいだ、サブ砲台が鎖を撃つ
@export var chain_main : ShotPattern
@export var chain_left : ShotPattern
@export var chain_right : ShotPattern
@export var main_shooter : EnemyShooter
@export var left_shooter : EnemyShooter
@export var right_shooter : EnemyShooter

enum Mode { NONE, SOLO, CHAIN }

var _boss : Enemy
var _controller : BossPhaseController
var _mode : Mode = Mode.NONE
var _shots : Dictionary = {}

func _ready() -> void:
	_boss = get_parent() as Enemy
	for child in _boss.get_children():
		if child is BossPhaseController:
			_controller = child
	# 段階が変わると、コントローラーが主砲 → サブ砲台の順に弾幕を入れ直す。そのあとに持ち替えるため、1拍遅らせる
	main_shooter.pattern_started.connect(_on_main_started, CONNECT_DEFERRED)
	for shooter : EnemyShooter in [left_shooter, right_shooter]:
		var side := 1.0 if shooter == left_shooter else -1.0 # 正の角度は画面の左
		shooter.pattern_started.connect(_on_side_started.bind(shooter))
		shooter.fired.connect(_on_side_fired.bind(shooter, side))

func _on_main_started(pattern : ShotPattern) -> void:
	if not pattern in main_shooter.sequence:
		return # 重ねて撃つ弾幕(With Patterns)の合図。順番の弾幕だけを見る
	var was := _mode
	_mode = Mode.SOLO if pattern in solo_patterns else (Mode.CHAIN if pattern == chain_main else Mode.NONE)
	_boss.set_meta(SOLO, _mode != Mode.NONE)
	if _boss.get_meta(&"counter_spell", false):
		return # カウンター大技のあいだは、砲口に触らない
	if _mode == Mode.CHAIN:
		left_shooter.set_patterns([], [chain_left])
		right_shooter.set_patterns([], [chain_right])
	elif was == Mode.CHAIN:
		for shooter : EnemyShooter in [left_shooter, right_shooter]:
			shooter.turn_degrees = 0.0
			shooter.set_phase(_controller.current_phase())

func _physics_process(_delta : float) -> void:
	var quiet : bool = _mode == Mode.SOLO and not _boss.get_meta(&"counter_spell", false)
	left_shooter.blocked = quiet
	right_shooter.blocked = quiet

func _on_side_started(_pattern : ShotPattern, shooter : EnemyShooter) -> void:
	shooter.turn_degrees = 0.0
	_shots[shooter] = 0

## 鎖のしなり: 次の1発の向きを、外へずらす
func _on_side_fired(shooter : EnemyShooter, side : float) -> void:
	if _mode != Mode.CHAIN:
		return
	_shots[shooter] = _shots.get(shooter, 0) + 1
	var straight : int = DifficultyTuning.tune(chain_left).shot_count / 2
	var curled := maxi(_shots[shooter] - straight, 0)
	shooter.turn_degrees = side * CURL * curled * curled
