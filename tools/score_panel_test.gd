extends Node
## 開発用: タイトルの SCORE BOARD と OPTION を開いて、エラーなく出るかを見る。
##   godot --headless --path . res://tools/score_panel_test.tscn
func _ready() -> void:
	var title : Node = load("res://title.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	var board := title.get_node_or_null("ScoreBoardPanel") as ScoreBoardPanel
	if board == null:
		for n in title.find_children("*", "ScoreBoardPanel", true, false):
			board = n
	board.open()
	for i in 10:
		await get_tree().process_frame
	print("GAME RATE %.2f  badge=%.2f entries=%d high=%d" % [ScoreBoard.game_rate(), board._badge.rate, board._entries.size(), board._high.size()])
	if not board._sorted.is_empty():
		print("row0 rate label = %s / detail = %s" % [board._rows[0][4].text, board._detail[3].text])
	board._sort = 1
	board._apply_sort()
	print("HIGH SCORE rows = %d" % board._sorted.size())
	board._sort = 0
	board._apply_sort()
	for i in 30:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png("C:/Users/himar/AppData/Local/Temp/claude/0d405f0f07ad2606/3fd65668-d363-4226-877a-3700ae9f0874/scratchpad/board.png")
	board.close()
	for i in 20:
		await get_tree().process_frame
	var option : Node = null
	for n in title.find_children("*", "OptionPanel", true, false):
		option = n
	option.open()
	for i in 5:
		await get_tree().process_frame
	for i in 30:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png("C:/Users/himar/AppData/Local/Temp/claude/0d405f0f07ad2606/3fd65668-d363-4226-877a-3700ae9f0874/scratchpad/option.png")
	print("option RATE DOWN = %s" % option._values[OptionPanel.Row.RATE_DOWN].text)
	print("SCORE PANEL TEST DONE")
	get_tree().quit()
