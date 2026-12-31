extends Node2D
## 隊列の動き(Resources/MovePatterns/Waves/fm_*.tres)を1枚に並べて描く開発用の道具。ゲームには使わない。
## 実行: Godot --headless --path . --fixed-fps 60 res://tools/wave_move_sheet.tscn -- <出力.png>
## 実際の敵(Enemy)を飛ばして、0.1 秒ごとの位置を点にする。点の間が広いほど速い。大きい点は 1 秒ごと。枠が見えている画面

const DIR := "res://Resources/MovePatterns/Waves/"
const VIEW := Rect2(16, 5, 448, 598)
const CELL := Vector2(620, 780)
const COLS := 6
const K := 0.4
## 動き → [隊形, 間隔, 機数, 出す間, 左右の組か]
const SHAPES := {
	"fm_vee_dive": [1, Vector2(62, 34), 5, 0.0, false], "fm_petal": [2, Vector2(58, 26), 5, 0.0, false],
	"fm_ring": [4, Vector2(84, 84), 6, 0.0, false], "fm_march": [3, Vector2(60, 0), 5, 0.0, false],
	"fm_slash": [3, Vector2(62, 28), 6, 0.0, true], "fm_dragon": [0, Vector2.ZERO, 22, 0.3, true],
}
var _tracks : Array = []
var _frame : int = 0
var _names : Array = []

func _ready() -> void:
	for file in DirAccess.get_files_at(DIR):
		_names.append(file.get_basename())
	for index in _names.size():
		var shape : Array = SHAPES.get(_names[index], [0, Vector2.ZERO, 6, 0.3, true])
		var event := SpawnEvent.new()
		event.count = shape[2]
		event.formation = shape[0]
		event.formation_size = shape[1]
		event.interval = shape[3]
		event.mirror_pairs = shape[4]
		for i in event.count:
			get_tree().create_timer(event.unit_time(i) + 0.01).timeout.connect(_spawn.bind(index, event, i))

func _spawn(index : int, event : SpawnEvent, unit : int) -> void:
	var enemy := (load("res://GameScene/Enemy/Zako/formation.tscn") as PackedScene).instantiate() as Enemy
	enemy.pattern = load(DIR + _names[index] + ".tres")
	enemy.path_offset = Vector2(index % COLS, index / COLS) * CELL
	enemy.formation_offset = event.formation_offset(unit)
	enemy.mirror_x = event.unit_mirrored(unit)
	enemy.mirror_center_x = VIEW.get_center().x
	if enemy.mirror_x:
		enemy.formation_offset.x = -enemy.formation_offset.x
	for node in enemy.get_children():
		if node is EnemyShooter:
			node.autostart = false
	add_child(enemy)
	_tracks.append({"enemy": enemy, "unit": unit, "born": _frame, "points": [], "count": event.count})

func _physics_process(_delta : float) -> void:
	_frame += 1
	if _frame % 6 == 0:
		for track in _tracks:
			if is_instance_valid(track["enemy"]) and not track["enemy"].is_queued_for_deletion():
				track["points"].append([track["enemy"].global_position, _frame])
	if _frame >= 60 * 12:
		_save()
		get_tree().quit()

func _save() -> void:
	var rows := ceili(float(_names.size()) / COLS)
	var image := Image.create(int(CELL.x * COLS * K), int(CELL.y * rows * K), false, Image.FORMAT_RGB8)
	image.fill(Color(0.1, 0.11, 0.14))
	for index in _names.size():
		var origin := Vector2(index % COLS, index / COLS) * CELL + Vector2(70, 90)
		image.fill_rect(Rect2i(Rect2((origin + VIEW.position) * K, VIEW.size * K)), Color(0.22, 0.25, 0.31))
		print(index, " ", _names[index])
	for track in _tracks:
		var color := Color.from_hsv(0.08 + 0.8 * track["unit"] / track["count"], 0.75, 1.0)
		for point in track["points"]:
			var size := 7 if int(point[1]) % 60 == 0 else 3
			var at : Vector2 = (point[0] + Vector2(70, 90)) * K
			image.fill_rect(Rect2i(int(at.x) - size / 2, int(at.y) - size / 2, size, size), color)
	var args := OS.get_cmdline_user_args()
	image.save_png(args[args.size() - 1])
