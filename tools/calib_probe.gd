extends Node
## 難易度の調整(STAGE_CALIB)が、弾幕の写しにどう効くかを出す(確認用)

func _ready() -> void:
	var dir := "res://Resources/ShotPatterns/Stage4/"
	var n := 0
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".tres"):
			continue
		var p := load(dir + f) as ShotPattern
		if p == null:
			continue
		DifficultyTuning.level = DifficultyTuning.HARD
		DifficultyTuning.chosen_level = DifficultyTuning.HARD
		DifficultyTuning.hard_plus = true
		DifficultyTuning.set_stage_calib("stage4", 2, false)
		var a := DifficultyTuning.tune(p, true)
		DifficultyTuning.set_stage_calib("", 2, false)
		DifficultyTuning._cache.clear()
		var b := DifficultyTuning.tune(p, true)
		print("%s skip=%s interval %.2f -> %.2f pause %.2f -> %.2f speed %.0f -> %.0f" % [f, p.skip_auto_tuning, b.interval, a.interval, b.pause, a.pause, b.bullet_speed, a.bullet_speed])
		n += 1
		if n >= 25:
			break
	get_tree().quit()
