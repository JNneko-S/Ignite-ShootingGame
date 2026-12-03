extends Node
class_name DelayedFireQueue
## 遅延発射の待ち行列(2dgames.jp「2DSTGの基本」の遅延発射と同じ考え方)。
## 1発ごとにタイマーを作らず、出す時刻の順に並べた1本の列を、物理フレームごとに先頭から出していく
## (弾がいくら多くても、1フレームの手間は「今出す弾の数」だけ)。
## ステージ(current_scene)の子として必要になった時に作られ、ステージと一緒に消える。ポーズ中は止まり、
## スロー(Engine.time_scale)のときはゆっくり進む。
##
## スレッドは使わない: 弾はノードなので、シーンツリーに足すのはメインスレッドでしかできない。
## 重いのは弾を作ること(instantiate)そのもので、待つ処理はこの列で十分に軽い。

static var _instance : DelayedFireQueue

var _time : float = 0.0
## 出す時刻(昇順)と、そのとき呼ぶ処理
var _due : PackedFloat64Array = PackedFloat64Array()
var _calls : Array[Callable] = []

## wait 秒後(ゲームの時間)に fire を呼ぶ
static func add(tree : SceneTree, wait : float, fire : Callable) -> void:
	var q := _queue(tree)
	if q == null:
		return
	var at := q._time + wait
	# 後ろから入れる位置を探す(ほとんどの弾は列の終わりに入る)
	var i := q._due.size()
	while i > 0 and q._due[i - 1] > at:
		i -= 1
	q._due.insert(i, at)
	q._calls.insert(i, fire)

static func _queue(tree : SceneTree) -> DelayedFireQueue:
	if is_instance_valid(_instance) and _instance.is_inside_tree():
		return _instance
	if tree == null or tree.current_scene == null:
		return null
	_instance = DelayedFireQueue.new()
	_instance.name = "DelayedFireQueue"
	tree.current_scene.add_child(_instance)
	return _instance

func _physics_process(delta : float) -> void:
	_time += delta
	var n := 0
	while n < _due.size() and _due[n] <= _time:
		n += 1
	if n == 0:
		return
	var ready := _calls.slice(0, n)
	_due = _due.slice(n)
	_calls = _calls.slice(n)
	for fire in ready:
		fire.call()
