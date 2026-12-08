extends Node2D
## EMERALD DOOM のビット(小さな子機)の見た目。回るエメラルドの結晶と、まわりの光。当たり判定はない(壊せない)

## 撃つ番か(DoomBits が入れる)。撃つ番は大きく光り、休みは小さく暗くなる
var armed : bool = false
var _power : float = 0.0
var _time : float = 0.0

func _process(delta : float) -> void:
	_power = move_toward(_power, 1.0 if armed else 0.0, delta * 3.0)
	_time += delta * lerpf(0.4, 1.4, _power)
	scale = Vector2.ONE * lerpf(0.7, 1.15, _power)
	var tone := lerpf(0.45, 1.0, _power)
	modulate = Color(tone, tone, tone, lerpf(0.75, 1.0, _power))
	queue_redraw()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 9.0)
	draw_circle(Vector2.ZERO, 15.0 + pulse * 2.0 + _power * 5.0, Color(0.1, 1.0, 0.75, 0.1 + 0.18 * _power))
	for i in 4:
		# 4枚の羽(ひし形の刃)
		var dir := Vector2.from_angle(_time * 3.0 + TAU * i / 4.0)
		var side := dir.orthogonal() * 4.0
		var blade := PackedVector2Array([dir * 3.0 + side, dir * 17.0, dir * 3.0 - side])
		draw_colored_polygon(blade, Color(0.15, 0.95, 0.8, 0.9))
		draw_polyline(blade, Color(0.7, 1.0, 0.6), 1.0)
	draw_circle(Vector2.ZERO, 7.0, Color(0.12, 0.1, 0.06))
	draw_circle(Vector2.ZERO, 4.5, Color(1.0, 0.75, 0.15))
	draw_circle(Vector2.ZERO, 2.2 + pulse, Color(1.0, 0.25, 0.1))
