extends Node2D
class_name WarpGate
## ワープゲート。シーン(GameScene/Intro/warp_gate.tscn)を置いて open_gate() / close_gate() を呼ぶ。
## 見た目は子の Surface(ColorRect + warp_gate.gdshader)、光の粒は Gather(吸い込み)と Burst(弾ける)。
## 大きさや色は、シーンの中で変える(Surface のシェーダーの値と、粒の ParticleProcessMaterial)。

@onready var _surface : ColorRect = $Surface
@onready var _gather : GPUParticles2D = $Gather
@onready var _burst : GPUParticles2D = $Burst

func _ready() -> void:
	_set_open(0.0)

## ゲートを開く（前兆の重力歪み・空間亀裂 → 黒蝕展開が滑らかに繋がるように SIN/QUAD で加速展開）
func open_gate(duration : float = 0.85) -> Tween:
	_gather.emitting = false # 安っぽい青粒の吸い込みは使わず、シェーダーの重力レンズ＆空間亀裂で魅せる
	var tween := create_tween()
	tween.tween_method(_set_open, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween

## 出現の瞬間の合図（旧・水色パーティクルの代わりに静寂な黒蝕の展開を優先）
func flash() -> void:
	pass

## ゲートを閉じる（黒蝕が一点へ収束して空間亀裂が縫い合わさる）
func close_gate(duration : float = 0.48) -> Tween:
	_gather.emitting = false
	var tween := create_tween()
	tween.tween_method(_set_open, 1.0, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return tween

func _set_open(value : float) -> void:
	(_surface.material as ShaderMaterial).set_shader_parameter("open", value)
