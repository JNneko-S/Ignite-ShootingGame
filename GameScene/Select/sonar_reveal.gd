extends Control
class_name SonarReveal
## 機体選択の画面で、隠し機体を解禁したあと、1回だけ出す演出。
##   画面が暗くなる → ソナーが何回か鳴って、緑の輪が広がる → 明るく戻る
## play() を await すると、明るく戻りきったところで返る。終わったら、自分で消える。
## 文字は出さない(機体の数の「1 / 3」→「1 / 4」は、機体選択の画面が変える)。

const RING_COLOR : Color = Color(0.3, 1.0, 0.5)

## 輪が広がる中心(この Control の中の位置)
var center : Vector2 = Vector2.ZERO
## 鳴らす音の bus
var bus : StringName = &"Master"

var _dark : float = 0.0
var _rings : Array[float] = [] # 鳴ってからの秒数
var _sound : AudioStreamPlayer

const RING_SPEED : float = 190.0
const RING_LIFE : float = 2.2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100 # 子機のプレビューなど、手前に描くものより、さらに手前
	_sound = AudioStreamPlayer.new()
	_sound.stream = ping_stream()
	_sound.volume_db = -6.0
	_sound.bus = bus
	add_child(_sound)

## 演出する(pings 回ソナーを鳴らす)
func play(pings : int = 3) -> void:
	var tween := create_tween()
	tween.tween_property(self, "_dark", 0.94, 0.6)
	await tween.finished
	await get_tree().create_timer(0.35).timeout
	for i in pings:
		_rings.append(0.0)
		_sound.pitch_scale = 1.0 - 0.04 * i
		_sound.play()
		await get_tree().create_timer(0.85).timeout
	await get_tree().create_timer(0.3).timeout
	tween = create_tween()
	tween.tween_property(self, "_dark", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	await tween.finished
	queue_free.call_deferred()

func _process(delta : float) -> void:
	for i in _rings.size():
		_rings[i] += delta
	_rings = _rings.filter(func(t : float) -> bool: return t < RING_LIFE)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.02, 0.02, _dark))
	for t in _rings:
		var r := 6.0 + RING_SPEED * t
		var a := clampf(1.0 - t / RING_LIFE, 0.0, 1.0)
		draw_arc(center, r, 0.0, TAU, 128, Color(RING_COLOR, 0.8 * a), 3.0)
		draw_arc(center, r * 0.94, 0.0, TAU, 128, Color(RING_COLOR, 0.25 * a), 8.0)
		draw_arc(center, r * 0.86, 0.0, TAU, 128, Color(RING_COLOR, 0.1 * a), 14.0)
	if not _rings.is_empty():
		# 中心の、鳴った瞬間の光
		var k := clampf(1.0 - _rings.back() / 0.4, 0.0, 1.0)
		draw_circle(center, 4.0 + 6.0 * k, Color(RING_COLOR, 0.9 * k))

## ソナーの「ピーン」という音(音の素材がないので、その場で作る)。高い音が鳴って、少し遅れて、こだまが返る
static func ping_stream() -> AudioStreamWAV:
	var rate := 22050
	var length := 1.6
	var count := int(rate * length)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var s := _tone(t, 1320.0, 3.2)
		s += 0.35 * _tone(t - 0.42, 1310.0, 4.5) # こだま
		s += 0.15 * _tone(t - 0.84, 1300.0, 6.0)
		var v := clampi(int(s * 0.55 * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream

static func _tone(t : float, freq : float, decay : float) -> float:
	if t < 0.0:
		return 0.0
	var attack := clampf(t / 0.004, 0.0, 1.0)
	var bend := freq * (1.0 - 0.02 * t) # ほんの少し下がる
	return sin(TAU * bend * t) * exp(-t * decay) * attack
