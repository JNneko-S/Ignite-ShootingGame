extends BossState
class_name BossMissileState
## ミサイルレーザーの一斉射(ブラックスワン -亜-)。左右の翼から、たくさんのミサイル(MissileLaser)を順に撃ち出す。
## ミサイルは途中で爆発して、そこから自機を狙うレーザーが出る。全部のレーザーが消えたら、次のステートへ

## 形態ごと(第一形態から)の撃ち出す数と、1発ごとの間(秒)
@export var counts : Array[int] = [14, 16, 18]
@export var gap : float = 0.11
## 撃ち出す位置(ボスから見たずれ)。順に使う
@export var muzzles : Array[Vector2] = [Vector2(-36, 40), Vector2(36, 40), Vector2(-70, 30), Vector2(70, 30), Vector2(-104, 22), Vector2(104, 22)]
## 爆発するまでの時間(秒)。この中で順にずらして、爆発する場所の深さを変える
@export var life_min : float = 0.9
@export var life_max : float = 1.6
## レーザーの予告の時間(秒)・撃つ時間(秒)・太さ(px)
@export var beam_warn : float = 0.6
@export var beam_time : float = 0.4
@export var beam_width : float = 9.0
## 撃ち終わって、レーザーが消えてから、次へ移るまでの時間(秒)
@export var after_time : float = 0.6

func _ready() -> void:
	super()
	hold_position = true

func _run(token : int) -> void:
	await wait_bullets_clear(token)
	if not running(token):
		return
	var count : int = counts[clampi(phase(), 0, counts.size() - 1)]
	for i in count:
		if not running(token):
			return
		var offset : Vector2 = muzzles[i % muzzles.size()]
		var from := boss.global_position + offset
		var side := -1.0 if offset.x < 0.0 else 1.0
		var missile := MissileLaser.launch(get_tree(), from, Vector2(side * (0.25 + 0.2 * (i % 3)), 1.0).normalized(), boss, -side)
		missile.life = lerpf(life_min, life_max, float(i % 5) / 4.0)
		missile.start_speed = 190.0
		missile.turn_rate = 50.0
		missile.spin = -side * 45.0
		missile.wobble = 150.0
		missile.beam_warn = beam_warn
		missile.beam_time = beam_time
		missile.beam_width = beam_width
		Explosion.spawn(get_tree(), Explosion.WAVE, from, 0.7)
		await wait(gap)
	await wait(life_max + beam_warn + beam_time + after_time)
	finish(token)
