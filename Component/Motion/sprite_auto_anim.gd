extends RefCounted
class_name SpriteAutoAnim
## 敵の絵(Sprite2D)が、番号つきの連番の画像(pp_1.png → pp_2.png, pp_3.png …)の1枚なら、その連番を順に送るアニメーションを付ける。
## Enemy が出てきたときに呼ぶ。次のときは付けない:
##   ・すでにアニメーションしている(TextureCycle がある・横や縦にコマが並んだ絵)
##   ・地上の敵(GroundUnit が、走るときに自分で絵を替える)
##   ・番号が 0 か 1 から始まらない(MT3〜MT10 のような、色違いの別の絵)
##   ・残骸の絵(名前に rip が入る)・大きさのちがう画像が混じる
##   ・2 枚だけの組(壊れる前と後のような、別の状態の絵のことが多い)

const FPS := 10.0
const _TextureCycle := preload("res://Component/Motion/texture_cycle.gd")
## 画像の場所 → 連番の絵(1枚なら空)
static var _cache : Dictionary = {}

static func apply(root : Node) -> void:
	for child in root.get_children():
		if child is GroundUnit:
			return
	var sprites : Array = root.find_children("*", "Sprite2D", true, false)
	for node in sprites:
		var sprite := node as Sprite2D
		if sprite == null or sprite.texture == null or sprite.hframes * sprite.vframes > 1:
			continue
		if sprite.get_children().any(func(c) -> bool: return c is TextureCycle):
			continue
		var frames := frames_of(sprite.texture)
		if frames.size() < 2:
			continue
		var cycle := Node.new()
		cycle.set_script(_TextureCycle)
		cycle.set("textures", frames)
		cycle.set("fps", FPS)
		sprite.add_child(cycle)

## 連番の絵(この絵が連番の1枚目でなければ、この絵の位置から始める)。連番でなければ空
static func frames_of(texture : Texture2D) -> Array[Texture2D]:
	var path := texture.resource_path
	var result : Array[Texture2D] = []
	if path == "" or path.to_lower().contains("rip"):
		return result
	if _cache.has(path):
		result.assign(_cache[path])
		return result
	var regex := RegEx.create_from_string("^(.*?)(\\d+)\\.png$")
	var m := regex.search(path.get_file())
	if m:
		var prefix := m.get_string(1)
		var digits := m.get_string(2)
		var dir := path.get_base_dir()
		# 連番の始まり(0 か 1)を探す
		var start := -1
		for s in [0, 1]:
			if ResourceLoader.exists("%s/%s%d.png" % [dir, prefix, s]):
				start = s
				break
		if start >= 0 and int(digits) >= start and digits.length() == str(int(digits)).length():
			var size := texture.get_size()
			var n := start
			while ResourceLoader.exists("%s/%s%d.png" % [dir, prefix, n]):
				var tex := load("%s/%s%d.png" % [dir, prefix, n]) as Texture2D
				if tex == null or tex.get_size() != size:
					result.clear()
					break
				result.append(tex)
				n += 1
			# 今の絵から始める(コマの順はそのまま、くり返し)
			var at := result.find(texture)
			if at > 0:
				var turned : Array[Texture2D] = []
				turned.append_array(result.slice(at))
				turned.append_array(result.slice(0, at))
				result = turned
	# 2 枚だけの組は、壊れる前と後(Turret_0 と Turret_1)のような、別の状態の絵のことが多いので、アニメーションにしない
	if result.size() < 3:
		result.clear()
	_cache[path] = result
	return result
