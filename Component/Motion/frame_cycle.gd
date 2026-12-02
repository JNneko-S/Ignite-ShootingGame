extends Node
class_name FrameCycle
## 親の Sprite2D の hframes / vframes のコマを、順に送るアニメーション(絵が1枚に横並びのとき)。
## 同じ FPS の部品は、時計をそろえて同じコマになる(重ねた絵が、ずれないように)。
@export var fps : float = 6.0
## オンなら、コマを 0→1→2→3→2→1→0 と往復させる(絵に「ピンポン」と書いてあるもの)
@export var pingpong : bool = false

var _sprite : Sprite2D

func _ready() -> void:
	_sprite = get_parent() as Sprite2D

func _process(_delta : float) -> void:
	if _sprite == null:
		return
	var total := maxi(_sprite.hframes * _sprite.vframes, 1)
	var step := int(Time.get_ticks_msec() / 1000.0 * fps)
	if pingpong and total > 1:
		var cycle := (total - 1) * 2
		var i := step % cycle
		_sprite.frame = i if i < total else cycle - i
	else:
		_sprite.frame = step % total
