extends Node2D

@onready var server: BulletServer = $BulletServer
var frame := 0

@export var bullet_texture: Texture2D

func _ready() -> void:
	server.set_texture(bullet_texture)

func _physics_process(_delta: float) -> void:
	frame += 1
	if frame % 30 == 0: # 0.5秒ごと
		for i in 200:
			server.spawn(Vector2(168, 100), Vector2.from_angle(TAU * i / 200) * 80.0)
		print(server.get_count())
