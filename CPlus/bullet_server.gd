extends Node2D

@onready var server: BulletServer = $BulletServer
var frame := 0
var red_type := 0

@export var bullet_texture: Texture2D

func _ready() -> void:
	red_type = server.register_type(bullet_texture, 5, 0.07, 4.0, Vector2(8, 8))
	server.player_hit.connect(func(pos: Vector2, vel: Vector2) -> void: print("HIT ", pos, " ", vel))
	server.grazed.connect(func(pos: Vector2, density: int) -> void: print("GRAZE ", pos, " density=", density))

func _physics_process(_delta: float) -> void:
	server.set_player_position(get_global_mouse_position())
	frame += 1
	if frame % 30 == 0: # 0.5秒ごと
		for i in 200:
			server.spawn(Vector2(168, 100), Vector2.from_angle(TAU * i / 200) * 80.0, red_type)
		print(server.get_count())
