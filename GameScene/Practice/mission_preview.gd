extends SubViewportContainer
class_name MissionPreview
## プラクティスの「下見」。始める前の設定の画面に置く、小さなゲーム画面。
## 選んだミッションの弾幕を、画面の上の真ん中から実際に撃たせて見せる(ボスの絵や動きは出さない)。
##   ・ボスの攻撃 / Union の攻撃 … その攻撃(ShotPattern)だけを撃ち続ける。形態全体のミッションは、
##                                 その形態の攻撃を 1 つずつ STEP_TIME 秒ごとに順番に流す(全部いっぺんに撃つと重いため)
##   ・カウンター大技           … 大技の弾幕のうち、その難易度で撃つものを一緒に撃つ(大技は 1 つの攻撃なので)
##   ・道中                     … 下見はない(文字で知らせる)
## 自機の代わりに、下のほうで左右にゆっくり動く的を置く(狙ってくる弾が、どこへ向かうか分かるように)。
## 難易度・周回の設定(DifficultyTuning など)を下見のあいだだけ変え、消えるときに元へ戻す。

const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
const SHOOTER_SCENE := preload("res://Component/Shooter/enemy_shooter_component.tscn")
## ゲームの画面の大きさ(この大きさを、小さく縮めて見せる)
const VIEW := Rect2(0, 0, 336, 448)
## 撃つ位置(ゲームの画面の座標)
const ORIGIN := Vector2(168, 96)
## 形態全体のミッションで、1 つの攻撃を流す秒数(切り替えるときに、前の攻撃の弾を消す)
const STEP_TIME := 6.0

var _viewport : SubViewport
var _world : Node2D
var _target : Node2D
var _shooter : EnemyShooter
var _time : float = 0.0
var _saved : Dictionary = {}
## 下見できないミッションのときの文字
var _note : Label
## 流している攻撃が変わったとき(「2 / 9」と攻撃の名前。1 つしかなければ空)。プラクティスの画面が、下見の横に出す
signal step_changed(text : String)
## 順番に流す攻撃(1 つの要素が、一緒に撃つ弾幕のまとまり)と、今の番号・残り時間
var _steps : Array = []
var _step : int = 0
var _step_left : float = 0.0

func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	# 弾が出すエフェクト(爆発・火の粉・光など)は「今の画面」に直接置かれるので、下見のあいだは
	# 画面に足された 2D の部品を、下見の世界へ移す(移さないと、プラクティスの画面の上に出てしまう)
	get_tree().node_added.connect(_on_node_added)
	_viewport = SubViewport.new()
	_viewport.transparent_bg = false
	_viewport.handle_input_locally = false
	_viewport.disable_3d = true
	add_child(_viewport)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.07)
	bg.size = VIEW.size
	_world = Node2D.new()
	_viewport.add_child(bg)
	_viewport.add_child(_world)
	var camera := Camera2D.new()
	camera.position = VIEW.get_center()
	_world.add_child(camera)
	camera.make_current()
	_fit_camera.call_deferred(camera)
	# 自機の代わりの的(狙う弾の向き先)
	_target = Node2D.new()
	_target.name = "PreviewTarget"
	_target.position = Vector2(VIEW.get_center().x, VIEW.end.y - 70.0)
	_target.set_script(_TARGET_SCRIPT)
	_world.add_child(_target)
	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.add_theme_font_override("font", preload("res://Assets/Fonts/ShitataruMinchoShogo-EB.otf"))
	_note.add_theme_font_size_override("font_size", 28)
	_note.add_theme_color_override("font_color", Color(0.8, 0.75, 0.8))
	_note.size = VIEW.size
	_note.visible = false
	_viewport.add_child(_note)

## 小さな画面に、ゲームの画面全体が入るように縮める
func _fit_camera(camera : Camera2D) -> void:
	var scale_fit := minf(size.x / VIEW.size.x, size.y / VIEW.size.y)
	camera.zoom = Vector2.ONE * scale_fit
	_note.scale = Vector2.ONE * scale_fit
	_note.position = Vector2.ZERO


## ミッションの弾幕を撃ち始める(前の下見は止める)
func show_mission(m : Dictionary) -> void:
	_clear()
	_steps.clear()
	var patterns := _patterns_of(m)
	_note.visible = patterns.is_empty()
	_note.text = "道中は下見できません" if str(m.get("kind", "")) == "zako" else "下見できません"
	step_changed.emit("")
	if patterns.is_empty():
		return
	_apply_settings(int(m["difficulty"]), int(m["loop"]))
	if str(m.get("spell", "")) != "":
		_steps.append(patterns) # 大技: まとめて 1 つ
	else:
		for p in patterns:
			var one : Array[ShotPattern] = [p]
			_steps.append(one) # 攻撃を 1 つずつ
	_step = 0
	_play_step()

## 今の番号の攻撃を撃ち始める(前の攻撃と、その弾・エフェクトは消す)
func _play_step() -> void:
	_clear()
	_step_left = STEP_TIME
	var pats : Array[ShotPattern] = []
	pats.assign(_steps[_step])
	EnemyShooter.release_fire() # ミッションの終わりの「撃たない」時間が残っていても、下見は撃つ
	_shooter = SHOOTER_SCENE.instantiate()
	_shooter.autostart = false
	_shooter.only_when_on_screen = false
	_shooter.bullet_parent = _world
	_shooter.position = ORIGIN
	_world.add_child(_shooter)
	if pats.size() == 1:
		_shooter.set_patterns([], pats) # 1 つの攻撃を、くり返し撃つ
	else:
		_shooter.set_patterns(pats, []) # 大技: 一緒に撃つ
	if _steps.size() > 1:
		step_changed.emit("%d / %d
%s" % [_step + 1, _steps.size(), _Catalog.pretty(_Catalog.pattern_file(pats[0]))])

func _process(delta : float) -> void:
	if _steps.size() <= 1 or not is_instance_valid(_shooter):
		return
	_step_left -= delta
	if _step_left <= 0.0:
		_step = (_step + 1) % _steps.size()
		_play_step()

## 撃つ弾幕: ボスの攻撃はその1つ、大技はその難易度で撃つもの全部
static func _patterns_of(m : Dictionary) -> Array[ShotPattern]:
	var out : Array[ShotPattern] = []
	var spell := str(m.get("spell", ""))
	if spell != "":
		var packed := load(str(m.get("boss_scene", ""))) as PackedScene
		if packed == null:
			return out
		var boss := packed.instantiate()
		for s in _Catalog.spells_of(boss):
			if String(s.name) == spell:
				for p in s.patterns:
					if p and _Catalog.allows(p, int(m["difficulty"]), tuning_level(int(m["difficulty"]), int(m["loop"]))):
						out.append(p)
		boss.free()
		return out
	var path := str(m.get("pattern", ""))
	if path != "" and not bool(m.get("whole", false)):
		var p := load(path) as ShotPattern
		if p:
			out.append(p)
		return out
	# 形態全体のミッション: ボスの主な砲口の、その形態の弾幕を順に撃つ
	var scene := load(str(m.get("boss_scene", ""))) as PackedScene
	if scene == null:
		return out
	var boss := scene.instantiate()
	var main := _Catalog.main_shooter(boss)
	if main:
		var difficulty := int(m["difficulty"])
		var level := tuning_level(difficulty, int(m["loop"]))
		var lists := _Catalog.shooter_lists(main, int(m.get("phase", 0)), difficulty, int(m["loop"]))
		for key in ["sequence", "patterns"]:
			for p in lists[key]:
				if p and _Catalog.allows(p, difficulty, level) and not out.has(p):
					out.append(p)
			if not out.is_empty():
				break
	boss.free()
	return out

## 弾幕の調整に使う難易度(0〜2。ANOTHER は HARD、二周目は一段上。ステージごとの上げ下げは見ない)
static func tuning_level(difficulty : int, loop : int) -> int:
	if difficulty >= 3:
		return 2
	return mini(difficulty + (1 if loop >= 2 else 0), 2)

## 下見のあいだだけ、難易度・周回の設定を、ミッションに合わせる(消えるときに戻す)
func _apply_settings(difficulty : int, loop : int) -> void:
	if _saved.is_empty():
		_saved = {"level": DifficultyTuning.level, "chosen": DifficultyTuning.chosen_level, "loop": RunConfig.loop,
			"active": HazardRank.active, "black": HazardRank.black_loop}
	DifficultyTuning.level = tuning_level(difficulty, loop)
	DifficultyTuning.chosen_level = difficulty
	DifficultyTuning._cache.clear()
	RunConfig.loop = loop
	HazardRank.active = difficulty == 3
	HazardRank.black_loop = difficulty == 3 and loop >= 2

func _restore_settings() -> void:
	if _saved.is_empty():
		return
	DifficultyTuning.level = _saved["level"]
	DifficultyTuning.chosen_level = _saved["chosen"]
	DifficultyTuning._cache.clear()
	RunConfig.loop = _saved["loop"]
	HazardRank.active = _saved["active"]
	HazardRank.black_loop = _saved["black"]
	_saved.clear()

func _clear() -> void:
	if is_instance_valid(_shooter):
		_shooter.stop()
		_shooter.queue_free()
	_shooter = null
	# 弾と、移してきたエフェクトを消す(カメラと的は残す)
	for child in _world.get_children():
		if child is Camera2D or child == _target:
			continue
		child.queue_free()

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	_clear()
	_restore_settings()

## 画面(今のシーン・ツリーの根)にじかに足された 2D の部品(エフェクト)を、下見の世界へ移す
func _on_node_added(node : Node) -> void:
	if not is_instance_valid(_world) or not (node is Node2D or node is GPUParticles2D or node is CPUParticles2D):
		return
	var parent := node.get_parent()
	var tree := get_tree()
	if parent != tree.current_scene and parent != tree.root:
		return
	if node.get_script() and str(node.get_script().resource_path).contains("tools/"):
		return
	_move_to_world.call_deferred(node)

func _move_to_world(node : Node) -> void:
	if is_instance_valid(node) and is_instance_valid(_world) and node.get_parent() != _world:
		node.reparent(_world, true)

# ---------------------------------------------------------------- 的

## 自機の代わり: 下のほうで左右にゆっくり動く小さな印。"player" のグループに入る(弾が狙う)
const _TARGET_SCRIPT := preload("res://GameScene/Practice/preview_target.gd")
