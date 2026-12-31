extends Node
class_name BossScrollBoost
## ボス戦のあいだ、背景のスクロールを速くする部品。ボス(Enemy)の子に置く。
##   ・ボスが出現すると、スクロールが Boost 倍(元の速さの3倍など)になる
##   ・ボスが前(画面の下)へ出ている間は、少し遅くなる(Forward Factor 倍)
##   ・ボスが後ろ(上)へ戻ると、また元の Boost 倍に戻る
##   ・ボスが倒されると、End Multiplier 倍へゆっくり戻る
## 速さは StageRunner のスクロール倍率(ScrollSpeedEvent と同じもの)を変える。

## ボス戦のスクロールの倍率(1 で元の速さ)
@export var boost : float = 3.0
## ボスが前へ出ている間の倍率(Boost に掛ける。0.7 なら3倍 → 2.1倍)
@export var forward_factor : float = 0.7
## ボスが後ろへ戻っている間の倍率(Boost に掛ける。1 なら Boost のまま。1 より大きくすると、戻るときに少し加速する)
@export var back_factor : float = 1.0
## この速さ(px/秒)より速く前後に動いていたら、「前へ出ている」「後ろへ戻っている」とみなす
@export var move_threshold : float = 12.0
## 倍率が変わる速さ(大きいほど、すぐ変わる)
@export var follow : float = 1.8
## 出現してから Boost 倍になるまでの時間(秒)。長めにして段々と加速させる!
@export var start_time : float = 3.8
## 倒されたあとの倍率と、そこへ戻る時間(秒)
@export var end_multiplier : float = 1.0
@export var end_time : float = 2.8

static var _last_step_frame : int = -1

var _enemy : Enemy
var _runner : StageRunner
var _last_y : float = 0.0
var _age : float = 0.0
var _base_scroll : float = -1.0
var _ended : bool = false

func _ready() -> void:
	add_to_group("_boss_scroll_boost")
	_enemy = get_parent() as Enemy
	if _enemy == null:
		push_warning("BossScrollBoost: 親が Enemy ではありません")
		return
	_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	_enemy.died.connect(_on_died)
	_last_y = _enemy.global_position.y

func _physics_process(delta : float) -> void:
	if _ended or _runner == null or not is_instance_valid(_enemy) or delta <= 0.0:
		return
	# 雲の中・WARNING待機中でまだ非表示の間は加速を開始しない!
	if not _enemy.visible:
		_last_y = _enemy.global_position.y
		return
	# 複数機同時出現（ブラックスワンズ2〜3機など）で1フレームに何重にも急加速しないよう代表1機だけ適用!
	var frame := Engine.get_physics_frames()
	if _last_step_frame == frame:
		_last_y = _enemy.global_position.y
		return
	_last_step_frame = frame

	if _base_scroll < 0.0:
		_base_scroll = _runner.scroll_multiplier
		_age = 0.0
	_age += delta
	var vy := (_enemy.global_position.y - _last_y) / delta # プラスで前(画面の下)へ
	_last_y = _enemy.global_position.y
	var target := boost
	if vy > move_threshold:
		target = boost * forward_factor
	elif vy < -move_threshold:
		target = boost * back_factor
	# 出現直後は _base_scroll から target へ緩やかなS字カーブ(start_time秒)で段々と加速!
	var u := clampf(_age / maxf(start_time, 0.5), 0.0, 1.0)
	var smooth_u := u * u * (3.0 - 2.0 * u)
	var desired := lerpf(_base_scroll, target, smooth_u)
	# 1フレームあたりの加速度にも上限を設けて、急に速くなるガクつきを完全防止!
	var max_rate := maxf(absf(boost - _base_scroll) / maxf(start_time * 0.72, 1.0), 1.4)
	var next_scroll := move_toward(_runner.scroll_multiplier, desired, max_rate * delta)
	_runner._apply_scroll(next_scroll)

func _on_died(_dead : Enemy) -> void:
	_ended = true
	if not is_instance_valid(_runner):
		return
	# 僚機（他のブラックスワンズ等）がまだ生存していればスクロールを落とさない!
	# （1体撃破で左右の雲が離れる瞬間に急にスクロールが遅くなる現象を完全防止!）
	for node in get_tree().get_nodes_in_group("_boss_scroll_boost"):
		if node != self and is_instance_valid(node) and not bool(node.get("_ended")):
			var owner_e = node.get("_enemy")
			if is_instance_valid(owner_e) and not owner_e._is_dead:
				return
	_runner.set_scroll_speed(end_multiplier, end_time)
