extends Resource
class_name MoveStep
## 敵の移動1区間。X軸とY軸で別々のイージングを指定できるので、
## 組み合わせることでカーブした軌道になります。
##   例) Xを EASE_IN、Yを EASE_OUT にすると、縦に進んでから横へ膨らむ曲線
##
## Mode を CHASE にすると、目標座標ではなく、向きと速さで動く(自機を追いかける突撃など)。

enum Mode {
	TWEEN, ## 目標座標へ、イージングで動く
	CHASE, ## 今の向きに Chase Speed で進みながら、自機の方へ Chase Turn Rate で曲がる(0 ならまっすぐ)
	PATH, ## Path の点を、なめらかな曲線で結んだ道を飛ぶ(宙返り・S字・折り返し)。機首は進む向きを向く
}

@export var mode : Mode = Mode.TWEEN

## 目標座標。relative が true なら「この区間の開始位置からの移動量」
@export var target : Vector2 = Vector2.ZERO
@export var relative : bool = false
## かける時間(秒)
@export var duration : float = 1.0
## この区間が終わった後の待機時間(秒)
@export var wait_after : float = 0.0

@export_group("追いかける(Mode が CHASE のとき)")
## 進む速さ(px/秒)
@export var chase_speed : float = 150.0
## 自機の方へ曲がる速さ(度/秒)。0 ならまっすぐ進む
@export var chase_turn_rate : float = 120.0
## true なら、区間の始めに自機の方を向く。false なら前の動きの向きのまま
@export var chase_face_player : bool = true

@export_group("なめらかな道(Mode が PATH のとき)")
## 通る点(画面の座標。今いる場所から始めて、順に通る)
@export var path : PackedVector2Array = PackedVector2Array()
## 道の上を進む速さの緩急(道のり全体に1回かける)
@export var path_trans : Tween.TransitionType = Tween.TRANS_LINEAR
@export var path_ease : Tween.EaseType = Tween.EASE_IN_OUT
## 道の途中で、何回ゆるむか(曲がり角でふわっと遅くなり、直線で速くなる)。0 なら使わない
@export var path_pulse : int = 0
## ゆるみの強さ(0 = 同じ速さ、0.9 = ほとんど止まりかける)。プラスなら道の両端で、マイナスなら道の真ん中で遅くなる(Path Pulse が 1 のとき)
@export_range(-0.95, 0.95, 0.05) var path_pulse_amount : float = 0.6

@export_group("隊形(SpawnEvent の Formation を使ったとき)")
## この区間の終わりの、隊形の広がり(1 = 元の大きさ。0 なら1か所に集まる。2 なら倍に開く)
@export var spread : float = 1.0
## この区間の終わりの、隊形の回転(度。右回りが正)。前の区間から、ここまで回る
@export var turn : float = 0.0
@export var form_trans : Tween.TransitionType = Tween.TRANS_SINE
@export var form_ease : Tween.EaseType = Tween.EASE_IN_OUT

@export_group("X軸のイージング")
@export var x_trans : Tween.TransitionType = Tween.TRANS_LINEAR
@export var x_ease : Tween.EaseType = Tween.EASE_IN_OUT

@export_group("Y軸のイージング")
@export var y_trans : Tween.TransitionType = Tween.TRANS_LINEAR
@export var y_ease : Tween.EaseType = Tween.EASE_IN_OUT

## 道のりの割合 t(イージングのあと)に、途中のゆるみを足したもの
func pulsed(t : float) -> float:
	if path_pulse <= 0:
		return t
	var w := TAU * path_pulse
	return t - path_pulse_amount * sin(w * t) / w

## points を順に通る、なめらかな曲線(PATH)。Enemy と StagePreview が、同じものを使う
static func smooth_curve(points : PackedVector2Array) -> Curve2D:
	var curve := Curve2D.new()
	curve.bake_interval = 6.0
	for i in points.size():
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 1, points.size() - 1)]
		var handle := (after - before) / 6.0
		curve.add_point(points[i], -handle, handle)
	return curve
