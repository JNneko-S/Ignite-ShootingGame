extends CanvasLayer
class_name SeaFrost
## 画面の縁を、凍てつくように白くする(Sea Ice Stage)。ステージのシーンに置く。
## 縁から、霜の結晶のような白が伸びる(sea_frost.gdshader)。雪や風が強いほど、少し濃く・広くなる。
## HUD(スコア・ゲージ)より奥、ふつうの画面より手前に描く。

const SHADER := preload("res://Component/Sea/sea_frost.gdshader")

## 縁から伸びる広さ(画面の高さに対する割合)と、濃さ
@export_range(0.02, 0.4, 0.01) var edge_width : float = 0.028
@export_range(0.0, 1.5, 0.05) var intensity : float = 0.55

var _rect : ColorRect
var _material : ShaderMaterial
var _weather : SeaWeather

func _ready() -> void:
	layer = 1 # 画面の弾や自機より手前。同じ階層の HUD(ゲージ・残機)より先に描かれるよう、シーンの中で HUD の前に置く
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect.material = _material
	add_child(_rect)

func _process(_delta : float) -> void:
	if _rect == null:
		return
	var size := _rect.size
	_material.set_shader_parameter("view_ratio", size.x / maxf(size.y, 1.0))
	if not is_instance_valid(_weather):
		_weather = get_tree().get_first_node_in_group("sea_weather") as SeaWeather
	var storm := 0.0
	if _weather:
		storm = maxf(_weather.snow * 0.6, _weather.wind_level) # 雪や風が強いほど、霜が広がる
	_material.set_shader_parameter("intensity", intensity * (0.9 + 0.3 * storm))
	_material.set_shader_parameter("edge_width", edge_width * (1.0 + 0.3 * storm))
