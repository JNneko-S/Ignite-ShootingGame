extends Node

func _ready() -> void:
	var native := IgniteNative.new()
	var points := PackedVector2Array([Vector2(0, 0), Vector2(5, 0), Vector2(100, 0)])
	print(native.count_in_circle(points, Vector2.ZERO, 10.0)) # 2 と出れば成功
