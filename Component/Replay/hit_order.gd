extends RefCounted
class_name HitOrder
## 当たり(Area2D の area_entered)を、決まった順番で処理する。
## Godot は、同じ物理フレームに起きた当たりを、内部の番号(RID)で決まる順番で知らせる。その番号は、それまでに
## 作ったもの(タイトル画面・前のプレイなど)で変わるので、同じ入力でも、実行するたびに順番が変わる。
## 自機の弾は最初に当たった敵で消え、ダメージの端数は乱数で切り上げるので、順番が変わると結果が変わる(リプレイがずれる)。
## そこで、当たりをすぐには処理せずに貯めて、物理フレームのはじめ(Replay の _physics_process。どのノードの処理よりも前)に、
## 位置の順に並べてから処理する。知らせが来るのも、ノードの処理より前なので、処理されるフレームは変わらない。
##   func _on_area_entered(area : Area2D) -> void:
##       if HitOrder.defer(_on_area_entered, self, area):
##           return
##       ...(ここから、ふつうの処理)

static var _queue : Array = []
static var _flushing : bool = false

## 当たりを貯める。貯めたら true(呼んだ側は、そこで return する)。並べて処理しているとき(flush の中)は false
static func defer(handler : Callable, receiver : Node, other : Node) -> bool:
	if _flushing:
		return false
	_queue.append([handler, receiver, other])
	return true

## 貯めた当たりを、受けた側・当たった側の位置の順に並べて処理する(Replay が、毎物理フレームのはじめに呼ぶ)
static func flush() -> void:
	if _queue.is_empty():
		return
	var items := _queue
	_queue = []
	for item in items:
		item.append(_key(item[1], item[2], item[0]))
	items.sort_custom(func(a : Array, b : Array) -> bool: return _less(a[3], b[3]))
	_flushing = true
	for item in items:
		var handler : Callable = item[0]
		if handler.is_valid() and is_instance_valid(item[1]) and is_instance_valid(item[2]):
			handler.call(item[2])
	_flushing = false

## areas を、位置の順に並べ替えたもの(get_overlapping_areas() の順番も、実行するたびに変わる)
static func sorted(areas : Array) -> Array:
	var keyed : Array = []
	for area in areas:
		keyed.append([area, _position(area), _tree_place(area)])
	keyed.sort_custom(func(a : Array, b : Array) -> bool: return _less([a[1].x, a[1].y, a[2]], [b[1].x, b[1].y, b[2]]))
	return keyed.map(func(item : Array): return item[0])

static func _key(receiver : Node, other : Node, handler : Callable) -> Array:
	var a := _position(receiver)
	var b := _position(other)
	# 位置が同じときは、ツリーの中の場所(何番目の子か)で決める。ノードの名前(@Area2D@123 など)は、実行ごとに変わるので使わない
	return [a.x, a.y, b.x, b.y, str(handler.get_method()), _tree_place(receiver), _tree_place(other)]

static func _position(node) -> Vector2:
	return (node as Node2D).global_position if node is Node2D else Vector2.ZERO

static func _less(a : Array, b : Array) -> bool:
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return a[i] < b[i]
	return false

## ルートからたどった「何番目の子か」の並び(同じシーンなら、実行するたびに同じ)
static func _tree_place(node : Node) -> String:
	var parts := PackedStringArray()
	while node != null and node.get_parent() != null:
		parts.append("%06d" % node.get_index())
		node = node.get_parent()
	parts.reverse()
	return "/".join(parts)

## ノードごとに決まる数(get_instance_id() の代わり。インスタンスIDは、実行するたびに変わる)。
## ツリーの中の場所から作るので、同じ流れなら毎回同じ。同じときにいるノードどうしでは、ほぼ重ならない
static func stable_id(node : Node) -> int:
	return absi(hash(_tree_place(node)))
