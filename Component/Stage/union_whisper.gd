extends RefCounted
class_name UnionWhisper
## ANOTHER だけの演出(4面): MAXイグナイトで中ボスを倒したとき、Union の声がかすかに聞こえる。
## 少し間をおいて、低く・こもらせ・響かせた声を、とても小さな音で1回だけ鳴らす(気づく人だけが気づく)。
const VOICE : AudioStream = preload("res://Assets/Sounds/UnionScene/AS_398219_幼児の叫び.mp3")
const BUS : StringName = &"UnionWhisper"
## 声の音量(dB)と、倒してから鳴るまでの時間(秒)
const VOLUME_DB : float = -30.0
const DELAY : float = 1.2

## 敵を倒したとき(ScoreSystem が呼ぶ)。条件に合えば、声を鳴らす
static func on_kill(enemy : Enemy, gm : GameManager) -> void:
	if not HazardRank.active or enemy == null or gm == null or not is_instance_valid(gm.player):
		return
	if not enemy.is_midboss or enemy.has_meta(&"hazard_carrier"):
		return
	var tree := enemy.get_tree()
	if tree == null or tree.current_scene == null or tree.current_scene.scene_file_path.get_file() != "stage4.tscn":
		return
	if not gm.player.is_max_ignite():
		return
	whisper(tree)

static func whisper(tree : SceneTree) -> void:
	await tree.create_timer(DELAY, false).timeout
	if tree.current_scene == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = VOICE
	player.bus = _bus()
	player.volume_db = VOLUME_DB
	tree.current_scene.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

## 声を低く・こもらせ・響かせるバス(なければ作る)。出力は SFX(音量の設定が効く)
static func _bus() -> StringName:
	if AudioServer.get_bus_index(BUS) >= 0:
		return BUS
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, BUS)
	AudioServer.set_bus_send(index, &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")
	var shift := AudioEffectPitchShift.new()
	shift.pitch_scale = 0.55
	AudioServer.add_bus_effect(index, shift)
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = 1600.0
	AudioServer.add_bus_effect(index, low)
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.95
	reverb.damping = 0.4
	reverb.wet = 0.55
	reverb.dry = 0.7
	AudioServer.add_bus_effect(index, reverb)
	return BUS
