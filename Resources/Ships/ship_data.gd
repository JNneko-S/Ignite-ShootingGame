extends Resource
class_name ShipData
## 出撃できる機体1つ分の情報。機体選択の画面(ShipSelect)の Ships に並べる。.tres で保存する。

## 名前(電光掲示板と、選択の輪の下に出る。英大文字で)
@export var ship_name : String = "PHOENIX"
## 機体説明の欄の、見出しの下に出る短い説明(1行)
@export var subtitle : String = ""
## 機体説明の欄に出す説明(改行してよい)
@export_multiline var description : String = ""
## プレビューと、選択の輪の中に出す絵。横に何コマ並んでいるかと、使うコマ
@export var texture : Texture2D
@export var hframes : int = 1
@export var frame : int = 0
## プレビューでの大きさの倍率と、選択の輪の中での大きさの倍率
@export var preview_scale : float = 1.2
@export var icon_scale : float = 0.7
## 出撃する自機のシーン(今は記録するだけ。機体が増えたら、ステージの自機と入れ替える)
@export var player_scene : PackedScene
## イグナイトの焔の色(機体のイメージカラー)と、焔の芯の熱い色。透明なら PHOENIX の色
@export var ignite_color : Color = Color(1.0, 0.32, 0.06)
@export var ignite_hot_color : Color = Color(1.0, 0.88, 0.45)
## 隠し機体: 空でなければ、Achievements.unlock_ship(この名前) で解禁されるまで、機体選択に出ない(COMPASS:32 など)
@export var unlock_id : String = ""

## 今、選べる機体か(隠し機体は、解禁してから。デバッグ機能が使えるときは、いつでも)
func is_available() -> bool:
	return unlock_id == "" or Achievements.is_ship_unlocked(unlock_id)
## 機体の絵にかける材質(COMPASS:32 のソナーのノイズなど)。機体選択のプレビューと、選択の輪の中の絵にもかける。空なら、かけない
@export var ship_material : Material

## アイコン用の絵(残機・クリスタルの表示など)。横に何コマも並んだ絵なら、frame のコマだけを切り出す
func icon_texture() -> Texture2D:
	if texture == null or hframes <= 1:
		return texture
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	var w := texture.get_width() / float(hframes)
	atlas.region = Rect2(w * clampi(frame, 0, hframes - 1), 0.0, w, texture.get_height())
	return atlas
