extends Node2D
class_name SeaWeather
## Sea Ice Stage の天気: 雪、雨、風。カメラに映っている範囲に、粒や筋を描く(_draw)。3つの強さ(0〜1)を、それぞれ別々に変えられる。
##   ・雪(snow): いつも降っている。強くなるほど、数が増え、速く落ち、風に流されて、筋になる(吹雪)
##   ・雨(rain): 長い筋が、風で斜めに、すごい速さで落ちる
##   ・風(wind): 雪や雨を横へ流し、強くなると、横へ長く走る白い突風の筋が出る(突風。強さが波のように変わる)
## ステージの "weather" シグナル(StageSignalEvent の Text に "snow=0.8 rain=0 wind=0.3" のように書く)で、書いたものだけを、
## 時間をかけて変える。たとえば「雪が段々と強くなる → 雨と風 → 雨がやむ → 強い風」のように、順番に切り替えられる。
## 弾や自機の邪魔にならないよう、弾より奥・敵より手前に薄く描く。

@export var snow_count : int = 170
@export var rain_count : int = 150
@export var gust_count : int = 28
## 最初の強さ(0〜1)
@export_range(0.0, 1.0, 0.05) var start_snow : float = 0.35
@export_range(0.0, 1.0, 0.05) var start_rain : float = 0.0
@export_range(0.0, 1.0, 0.05) var start_wind : float = 0.05
## 強さが変わるのにかける時間(秒)。雨や風は、雪より少し早く切り替わる
@export var change_time : float = 5.0

var snow : float = 0.0
var rain : float = 0.0
var wind_level : float = 0.0
var _target_snow : float = 0.0
var _target_rain : float = 0.0
var _target_wind : float = 0.0
var _time : float = 0.0
var _gust : float = 0.0
var _snow : Array[Vector4] = []   # x, y(0〜1), 大きさ, 落ちる速さ
var _rain : Array[Vector3] = []   # x, y(0〜1), 長さの倍率
var _gusts : Array[Vector4] = []  # x, y(0〜1), 長さ, 速さ
## 暴風雨(ボス戦): 雪・雨・風をいっぱいにして、粒の濃さをそろえ(storm_alpha)、速くする(storm_speed 倍)
var _storm : float = 0.0
var _storm_alpha : float = 0.4
var _storm_speed : float = 1.0

func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	z_as_relative = false
	z_index = 3 # 敵より手前、弾より奥
	add_to_group("sea_weather")
	snow = start_snow
	rain = start_rain
	wind_level = start_wind
	_target_snow = snow
	_target_rain = rain
	_target_wind = wind_level
	for i in snow_count:
		_snow.append(Vector4(randf(), randf(), randf_range(1.2, 3.4), randf_range(0.05, 0.16)))
	for i in rain_count:
		_rain.append(Vector3(randf(), randf(), randf_range(0.7, 1.4)))
	for i in gust_count:
		_gusts.append(Vector4(randf(), randf(), randf_range(120.0, 320.0), randf_range(1.1, 2.0)))
	_connect.call_deferred()

func _connect() -> void:
	var runner := get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if runner:
		runner.stage_signal.connect(_on_signal)

## "weather" シグナル: Text の "snow=0.8 rain=0 wind=0.3" の、書いてあるものだけを目標にする
func _on_signal(signal_name : String, text : String) -> void:
	if signal_name != "weather":
		return
	for part in text.replace(",", " ").split(" ", false):
		var kv := part.split("=")
		if kv.size() != 2:
			continue
		var value := clampf(float(kv[1]), 0.0, 1.0)
		match kv[0]:
			"snow": _target_snow = value
			"rain": _target_rain = value
			"wind": _target_wind = value

## 風の強さ(横へ流れる量)。突風でゆれる
## 暴風雨にする(alpha = 粒の濃さ、speed = 速さの倍率)。2 秒ほどで切り替わる
func storm(alpha : float = 0.4, speed : float = 3.0) -> void:
	_storm_alpha = alpha
	_storm_speed = speed
	_target_snow = 1.0
	_target_rain = 1.0
	_target_wind = 1.0
	change_time = 2.0
	set_meta(&"storm_on", true)

func wind() -> float:
	return (0.03 + 0.85 * wind_level) * (0.7 + 0.5 * _gust)

func _process(real_delta : float) -> void:
	if has_meta(&"storm_on"):
		_storm = move_toward(_storm, 1.0, real_delta / 2.0)
	var delta := real_delta * lerpf(1.0, _storm_speed, _storm) # 暴風雨のときは、粒が速く動く
	_time += delta
	snow = move_toward(snow, _target_snow, real_delta / maxf(change_time, 0.1))
	rain = move_toward(rain, _target_rain, real_delta / maxf(change_time * 0.6, 0.1))
	wind_level = move_toward(wind_level, _target_wind, real_delta / maxf(change_time * 0.8, 0.1))
	_gust = 0.5 + 0.5 * sin(_time * 0.9) * sin(_time * 0.37 + 1.3)
	var w := wind()
	for i in _snow.size():
		var s := _snow[i]
		s.y += s.w * (0.9 + snow * 1.3 + wind_level * 0.5) * delta
		s.x += (sin(_time * 1.3 + s.x * 20.0) * 0.012 * (1.0 - wind_level) + w * 0.24 + snow * 0.05) * delta
		if s.y > 1.05:
			s.y = -0.05
			s.x = randf()
		s.x = fposmod(s.x, 1.0)
		_snow[i] = s
	for i in _rain.size():
		var r := _rain[i]
		r.y += 2.1 * delta * r.z
		r.x += w * 0.9 * delta * r.z
		if r.y > 1.1:
			r.y = -0.1
			r.x = randf()
		r.x = fposmod(r.x, 1.0)
		_rain[i] = r
	for i in _gusts.size():
		var g := _gusts[i]
		g.x += g.w * (0.4 + w) * delta * 0.5
		if g.x > 1.3:
			g.x = -0.3
			g.y = randf()
		_gusts[i] = g
	queue_redraw()

func _draw() -> void:
	var view := CameraView.visible_rect(self)
	var w := wind()
	# 雪: 強いほど数が増える。流される速さが増すと、粒が筋になる
	var snow_n := int(_snow.size() * clampf(0.25 + snow * 0.75, 0.0, 1.0))
	var streak := clampf(w * 1.4 + snow * 0.3, 0.0, 1.5)
	for i in snow_n:
		var s := _snow[i]
		var p := view.position + Vector2(s.x * view.size.x, s.y * view.size.y)
		var a := lerpf(0.45 + 0.3 * snow, _storm_alpha, _storm)
		var size := s.z * (1.0 + snow * 0.4)
		if streak > 0.35:
			draw_line(p, p - Vector2(streak * 26.0 * s.w * 7.0, -streak * 4.0), Color(1.0, 1.0, 1.0, a), maxf(size * 0.55, 1.0))
		else:
			draw_rect(Rect2(p, Vector2(size, size)), Color(1.0, 1.0, 1.0, a))
	# 雨
	if rain > 0.04:
		var slant := Vector2(w * 0.9, 1.0).normalized()
		var rain_n := int(_rain.size() * clampf(rain * 1.2, 0.0, 1.0))
		for i in rain_n:
			var r := _rain[i]
			var p := view.position + Vector2(r.x * view.size.x, r.y * view.size.y)
			draw_line(p, p - slant * (26.0 + 38.0 * r.z) * (0.6 + rain), Color(0.75, 0.88, 1.0, lerpf(0.3 * rain + 0.08, _storm_alpha, _storm)), 1.4)
	# 突風の筋(風が強いとき)
	if wind_level > 0.2:
		var k := clampf((wind_level - 0.2) / 0.8, 0.0, 1.0) * (0.4 + 0.6 * _gust)
		for g in _gusts:
			var p := view.position + Vector2(g.x * view.size.x, g.y * view.size.y)
			draw_line(p, p - Vector2(g.z, g.z * 0.06), Color(1.0, 1.0, 1.0, lerpf(0.22, _storm_alpha, _storm) * k), 2.0)
