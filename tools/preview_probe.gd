extends Node
## 開発用: プラクティスの下見(MissionPreview)が弾を撃つか、超巨大弾が凝縮するか、カウンター弾に目印が付くかを見る。
##   godot --headless --path . --fixed-fps 60 res://tools/preview_probe.tscn
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
var _preview : MissionPreview
var _t := 0.0
var _cases : Array = []
var _seen := {}

func _ready() -> void:
	var boss : Dictionary = {}
	var giga : Dictionary = {}
	for m in _Catalog.build(2, 1)[1]["missions"]:
		if m["kind"] == "boss" and boss.is_empty():
			boss = m
	for m in _Catalog.build(1, 1)[3]["missions"]:
		if m["kind"] == "spell" and str(m["spell"]).contains("Giga"):
			giga = m
	var union : Dictionary = {}
	for m in _Catalog.build(3, 1)[3]["missions"]:
		if m["kind"] == "union" and str(m.get("spell", "")) == "" and union.is_empty():
			union = m
	_cases = [boss, giga, union]
	print("CASES boss=%s giga=%s" % [boss.get("title", "-"), giga.get("title", "-")])
	_preview = MissionPreview.new()
	_preview.size = Vector2(120, 160)
	add_child(_preview)
	_next()

func _next() -> void:
	if _cases.is_empty():
		print("PROBE DONE seen=%s" % str(_seen))
		get_tree().quit()
		return
	var m : Dictionary = _cases.pop_front()
	_seen = {"bullets": 0, "condense": false, "marker": false}
	print("SHOW %s  patterns=%d" % [m.get("title", "-"), MissionPreview._patterns_of(m).size()])
	_seen["steps_seen"] = {}
	_preview.show_mission(m)
	_t = 0.0

func _physics_process(delta : float) -> void:
	_t += delta
	var n := 0
	for b in _preview._world.get_children():
		if b is EnemyBullet:
			n += 1
			if b._condensing:
				_seen["condense"] = true
			if b.get_node_or_null("CounterMarker") or b.find_children("*", "CounterMarker", false, false).size() > 0:
				_seen["marker"] = true
	_seen["bullets"] = maxi(_seen["bullets"], n)
	if _seen.has("steps_seen"):
		_seen["steps_seen"][_preview._step] = true
	if _t > 13.0:
		print("RESULT %s note=%s" % [str(_seen), _preview._note.visible])
		_next()
