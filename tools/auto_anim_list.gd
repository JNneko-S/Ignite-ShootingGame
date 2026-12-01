extends SceneTree
## 開発用: 敵のシーンのうち、連番のアニメーションが付く絵を一覧にする
func _init() -> void:
	var dir := "res://GameScene/Enemy"
	_walk(dir)
	quit()
func _walk(path : String) -> void:
	for d in DirAccess.get_directories_at(path):
		_walk(path + "/" + d)
	for f in DirAccess.get_files_at(path):
		if not f.ends_with(".tscn"):
			continue
		var packed := load(path + "/" + f) as PackedScene
		if packed == null:
			continue
		var node := packed.instantiate()
		var ground := node.get_children().any(func(c) -> bool: return c is GroundUnit)
		for s in node.find_children("*", "Sprite2D", true, false):
			var sp := s as Sprite2D
			if sp.texture == null or sp.hframes * sp.vframes > 1 or sp.get_children().any(func(c) -> bool: return c is TextureCycle):
				continue
			var frames := SpriteAutoAnim.frames_of(sp.texture)
			if frames.size() >= 2 and not ground:
				print("%s/%s %s : %s x%d" % [path.get_file(), f, sp.name, sp.texture.resource_path.get_file(), frames.size()])
		node.free()
