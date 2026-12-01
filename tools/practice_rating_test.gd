extends Node
## 開発用: 推奨レート・総合レート・耐久の記録を確かめる(記録は user://practice_rating_test.cfg)。
##   godot --headless --path . res://tools/practice_rating_test.tscn
const _Records := preload("res://Component/Practice/practice_records.gd")
const _Rating := preload("res://Component/Practice/practice_rating.gd")
const _Catalog := preload("res://Component/Practice/practice_catalog.gd")
const _Run := preload("res://Component/Practice/practice_run.gd")
const _Progress := preload("res://Component/Practice/practice_progress.gd")

func _ready() -> void:
	_Records.path_override = "user://practice_rating_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_Records.path_override))
	var ok := true
	var names := ["E", "N", "H", "A"]
	for mode in [[0, 1], [1, 1], [2, 1], [3, 1], [0, 2], [1, 2], [2, 2], [3, 2]]:
		var lo := 99.0
		var hi := 0.0
		var durations := 0
		for g in _Catalog.build(mode[0], mode[1]):
			for m in g["missions"]:
				var r := _Rating.recommended(m["key"])
				lo = minf(lo, r)
				hi = maxf(hi, r)
				if _Run.has_duration(m):
					durations += 1
		print("REC %s%s: %.1f〜%.1f  (生存時間を選べる %d)" % ["2nd " if mode[1] == 2 else "", names[mode[0]], lo, hi, durations])
	var t0 := Time.get_ticks_msec()
	var all := _Rating.missions()
	print("missions=%d (%d ms)" % [all.size(), Time.get_ticks_msec() - t0])
	var p := _Rating.progress()
	print("rainbow R=%.3f  copper=%.3f silver=%.3f gold=%.3f" % [p["rainbow"], p["rainbow"] / 8.0, p["rainbow"] / 4.0, p["rainbow"] / 2.0])
	print("overall(空) = %.2f" % _Rating.overall())
	ok = ok and is_zero_approx(_Rating.overall())
	var r : float = p["rainbow"]
	for c in [r / 8.0, r / 4.0, r / 2.0, r * 0.75]:
		print("  done=%.3f -> %.2f" % [c, _Rating.rate_from_progress({"done": c, "rainbow": r, "rainbow_ok": false, "all": false})])
	ok = ok and absf(_Rating.rate_from_progress({"done": r / 8.0, "rainbow": r, "rainbow_ok": false, "all": false}) - 7.1) < 0.01
	ok = ok and absf(_Rating.rate_from_progress({"done": r / 2.0, "rainbow": r, "rainbow_ok": false, "all": false}) - 10.1) < 0.01
	ok = ok and _Rating.rate_from_progress({"done": r + 0.01, "rainbow": r, "rainbow_ok": false, "all": false}) <= 13.0
	ok = ok and _Rating.rate_from_progress({"done": r, "rainbow": r, "rainbow_ok": true, "all": false}) >= 13.1
	ok = ok and _Rating.rate_from_progress({"done": 0.999, "rainbow": r, "rainbow_ok": true, "all": false}) < 16.0
	ok = ok and is_equal_approx(_Rating.rate_from_progress({"done": 1.0, "rainbow": r, "rainbow_ok": true, "all": true}), 16.0)
	# PLUS CLEAR と CLEAR は同じ
	var keys : Array = all.keys()
	_Records.unlock(keys[0])
	_Records.unlock(keys[1])
	_Records.set_clear(keys[0], _Records.CLEAR_NORMAL)
	var a := _Rating.overall()
	_Records.set_clear(keys[0], _Records.CLEAR_PLUS)
	ok = ok and is_equal_approx(a, _Rating.overall())
	print("overall(1 clear) = %.2f, plus same = %s" % [a, is_equal_approx(a, _Rating.overall())])
	# 全部埋める → 16 と王冠
	for k in keys:
		_Records.unlock(k)
		_Records.set_clear(k, _Records.CLEAR_NORMAL)
	print("overall(all) = %.2f crowned=%s" % [_Rating.overall(), _Rating.is_crowned()])
	ok = ok and is_equal_approx(_Rating.overall(), 16.0) and _Rating.is_crowned()
	# ゲームレート
	var e_fail := {"difficulty": 1, "loop": 1, "result": "FAILED", "stage": "STAGE 2", "score": 5000000, "kills": 400, "hits": 5, "bombs": 6}
	var e_best := {"difficulty": 3, "loop": 2, "result": "ALL CLEAR", "stage": "STAGE 4", "score": 0, "kills": 0, "hits": 0, "bombs": 12, "misses": 0, "grazes": 1600}
	# スコアだけ稼いだプレイ(ミス・被弾が多い)は、スコアが高くても技術点は低い
	var e_farm := {"difficulty": 1, "loop": 1, "result": "FAILED", "stage": "STAGE 1", "score": 77700417, "kills": 1225, "hits": 116, "bombs": 92, "misses": 3, "grazes": 300}
	print("skill: best=%.0f farm=%.0f  play rate farm=%.2f" % [ScoreBoard.skill_value(e_best), ScoreBoard.skill_value(e_farm), ScoreBoard.play_rate(e_farm)])
	ok = ok and ScoreBoard.skill_value(e_best) > ScoreBoard.skill_value(e_farm) and ScoreBoard.skill_value(e_farm) < 50.0
	# ステージのランク: EASY は被弾 3 回以内・イグナイトを少し使えば S
	var easy := {"misses": 0, "hits": 3, "grazes": 60, "ignites": 1}
	print("EASY stage (被弾3・イグナイト1・グレイズ60): %.1f点 %s" % [ScoreBoard.stage_skill(easy, 0), ScoreBoard.stage_grade(easy, 0)])
	ok = ok and ScoreBoard.stage_grade(easy, 0) == "S"
	# イグナイトは使うほど点が上がる
	var prev := -1.0
	for n in [0, 1, 2, 4, 8]:
		var v := ScoreBoard.stage_skill({"misses": 0, "hits": 2, "grazes": 200, "ignites": n}, 2)
		print("  HARD ignites=%d -> %.1f" % [n, v])
		ok = ok and v > prev
		prev = v
	var perfect := {"misses": 0, "hits": 0, "grazes": 500, "ignites": 12}
	print("ANOTHER 満点に近いステージ: %.1f点 %s" % [ScoreBoard.stage_skill(perfect, 3), ScoreBoard.stage_grade(perfect, 3)])
	ok = ok and ScoreBoard.stage_grade(perfect, 3) == "S"
	# 全体のランク = ステージの技術点の平均
	var run := {"difficulty": 2, "loop": 1, "result": "CLEAR", "stage": "STAGE 4", "stages": [perfect, perfect, {"misses": 2, "hits": 6, "grazes": 50, "ignites": 0}, perfect]}
	print("run skill=%.1f grade=%s rate=%.2f" % [ScoreBoard.skill_value(run), ScoreBoard.grade(run), ScoreBoard.play_rate(run)])
	print("HARD Union: %s" % str(_Progress.union_conditions([], 2).map(func(c) -> String: return "%s%s" % [c["text"].left(12), "(hidden)" if c["hidden"] else ""])))
	print("play rate: N fail st2=%.2f  2ndA all clear perfect=%.2f" % [ScoreBoard.play_rate(e_fail), ScoreBoard.play_rate(e_best)])
	ok = ok and ScoreBoard.play_rate(e_best) > 13.0
	var recent : Array = []
	for n in 15:
		recent.append(e_best)
	var top := ScoreBoard.computed_game_rate(recent, recent)
	var bad : Array = []
	for n in 15:
		bad.append(e_fail if n < 5 else e_best)
	GameSettings.rate_can_drop = false
	var keep := ScoreBoard._next_game_rate(top, bad, recent)
	GameSettings.rate_can_drop = true
	var drop := ScoreBoard._next_game_rate(top, bad, recent)
	var bad4 : Array = []
	for n in 15:
		bad4.append(e_fail if n < 4 else e_best)
	var keep4 := ScoreBoard._next_game_rate(top, bad4, recent)
	GameSettings.rate_can_drop = false
	print("game rate top=%.2f  OFF:%.2f  ON(5 low):%.2f  ON(4 low):%.2f" % [top, keep, drop, keep4])
	ok = ok and is_equal_approx(keep, top) and drop < top and is_equal_approx(keep4, top)
	for pair in [[0.0, "GREEN"], [3.0, "GREEN"], [3.04, "GREEN"], [3.1, "BLUE"], [5.0, "BLUE"], [5.1, "RED"], [7.1, "COPPER"],
			[9.1, "SILVER"], [10.0, "SILVER"], [10.1, "GOLD"], [11.1, "PLATINUM"], [13.0, "PLATINUM"], [13.1, "RAINBOW"], [20.0, "RAINBOW"]]:
		if _Rating.tier_name(pair[0]) != pair[1]:
			print("TIER NG %.2f -> %s (want %s)" % [pair[0], _Rating.tier_name(pair[0]), pair[1]])
			ok = false
	var union_h := _Rating.recommended(_Catalog.attack_key(4, 1, 2, "union_boss", 0, "x"))
	var union_a := _Rating.recommended(_Catalog.attack_key(4, 1, 3, "union_boss", 0, "x"))
	print("UNION H=%.1f A=%.1f" % [union_h, union_a])
	ok = ok and union_h >= 10.0 and union_a >= 15.0
	var needle := load("res://Resources/ShotPatterns/Counter/Tiers/sp4h_extra2_a.tres") as ShotPattern
	print("pink needle: start=%.0f motion=%d final=%.0f" % [needle.bullet_speed, needle.motion.size(), needle.motion[1].target_speed])
	ok = ok and needle.bullet_speed < 100.0 and needle.motion.size() == 2
	print("RATING TEST %s" % ("OK" if ok else "NG"))
	get_tree().quit()
