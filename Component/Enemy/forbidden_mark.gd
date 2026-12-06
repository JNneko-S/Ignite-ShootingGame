extends Node2D
class_name ForbiddenMark
## 「倒してはいけない敵」の印。敵の子に置く。敵のまわりに、種類ごとの色のオーラがまとわりつく。
##   BAIT   … 青緑のオーラが、ゆっくり揺らぐ。撃つと、ばらけた弾が1秒間自機を追ってくる(RevengeShooter)
##   BOMB   … 橙の炎のオーラが、激しくちらつく。敵の群れに紛れていて、撃つと爆弾が散らばって破裂する
##   HUNTER … 眠っているあいだは、青紫の暗いオーラ。Awaken Time 秒たつと、赤く燃え上がって、自機を追いかけて撃ってくる

enum Kind { BAIT, BOMB, HUNTER }

@export var kind : Kind = Kind.BAIT
@export var radius : float = 17.0
@export var color : Color = Color(0.45, 0.95, 1.0)
## HUNTER: 目覚めるまでの時間(秒。このノードが出てから)
@export var awaken_time : float = 4.6

const AWAKE_COLOR := Color(1.0, 0.2, 0.12)
const SLEEP_COLOR := Color(0.5, 0.45, 1.0)
var _age : float = 0.0

func _ready() -> void:
	show_behind_parent = true # 敵の絵の後ろ(オーラが、敵の体を隠さない)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # ドットのまま拡大する

func _process(delta : float) -> void:
	_age += delta
	queue_redraw()

func is_awake() -> bool:
	return kind == Kind.HUNTER and _age >= awaken_time

func _draw() -> void:
	match kind:
		Kind.BAIT:
			MarkAura.draw(self, MarkAura.frames("bait", color, 0.4), _age, 0.8 + 0.2 * sin(_age * 3.0))
		Kind.BOMB:
			# 激しくちらつく炎(明るさが細かく揺れる)
			var flare := 0.75 + 0.25 * sin(_age * 17.0) * sin(_age * 7.0)
			MarkAura.draw(self, MarkAura.frames("bomb", color, 0.9), _age, flare)
		Kind.HUNTER:
			if is_awake():
				var burn := minf((_age - awaken_time) / 0.6, 1.0) # 目覚めた瞬間に、一気に燃え上がる
				MarkAura.draw(self, MarkAura.frames("hunter_awake", AWAKE_COLOR, 1.0), _age * 1.6, 0.6 + 0.4 * burn)
			else:
				# 眠り: 暗い青紫が、ゆっくり息をする。目覚めが近づくと、赤みを帯びてざわつく
				var near := clampf((_age - (awaken_time - 1.4)) / 1.4, 0.0, 1.0)
				var breathe := 0.55 + 0.25 * sin(_age * 2.2)
				if near > 0.5:
					MarkAura.draw(self, MarkAura.frames("hunter_stir", AWAKE_COLOR.lerp(SLEEP_COLOR, 0.35), 0.6), _age * 1.3, 0.4 + 0.5 * near)
				else:
					MarkAura.draw(self, MarkAura.frames("hunter_sleep", SLEEP_COLOR, 0.25), _age * 0.7, breathe)
