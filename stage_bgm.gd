extends AudioStreamPlayer
class_name StageBGM
## ステージのBGM。道中の曲を流し、ボスが出たらボスの曲に切り替える。
##
## 流れ:
##   シーン開始(登場演出の始め)から、道中の曲をループで流す
##   StageSignalEvent の warning が来たら、道中の曲をフェードアウトする
##   そのあとボス(is_boss の敵)が出たら、ボスの曲をループで流す
##   (warning の前に出る is_boss の敵 = 中ボスでは、切り替えない)
##   warning が来たときに、もうボスの曲が流れていたら(中ボス戦のあとなど)、フェードせずにそのまま流し続ける

## 未設定なら "stage_runner" グループから探す
@export var stage_runner : StageRunner
@export var stage_music : AudioStream
@export var boss_music : AudioStream
## ボスの名前(SpawnEvent の Boss Name)ごとの曲。ここにある名前のボスが出たら、Boss Music の代わりにこの曲を流す
## (最終面のラスボスだけ曲を変えるときなど。ANOTHER の曲より優先する)
@export var boss_music_by_name : Dictionary[String, AudioStream] = {}
const DEFAULT_ANOTHER_BOSS_MUSIC_PATH : String = "res://Assets/Sounds/Music/Another/AS_1660520_ハードコア／サイバーパンクバトル・ループ.mp3"

## 難易度 ANOTHER のときのボスの曲(どのステージも共通。未設定時は DEFAULT_ANOTHER_BOSS_MUSIC_PATH を遅延読み込み)
## ANOTHER のボスの曲の音量のずらし(dB)。この曲は小さめに聞こえるので、上げる
@export var another_boss_volume_db : float = 5.0
@export var another_boss_music : AudioStream
var _another_boss_cache : AudioStream = null
## この名前の StageSignalEvent が来たら、道中の曲をフェードアウトして、ボスの曲を待つ
@export var boss_signal_name : String = "warning"
## 道中の曲を消すのにかける時間(秒)
@export var fade_out_time : float = 2.0
## true のとき、warning でボスまでの残り時間に引き伸ばさず fade_out_time 秒で確実にフェードアウトして止める(道中とボスが同じ曲でも停止する)
@export var exact_fade_out : bool = false
## 0 より大きいとき、ステージ開始時は無音にし、warning のこの秒数前から道中曲を再生開始する(warning 突入時にちょうどこの再生位置へ揃える)
@export var stage_music_lead_before_warning : float = 0.0
## 0 以上のとき、ボス出現時の曲をこの秒数位置から再生開始する(隠し面で 1:13 = 73.0s から再開する等)
@export var boss_music_start_pos : float = -1.0
## オンなら、ステージの途中のボス(倒してもステージが終わらないボス)を倒したら、道中の曲に戻す(最終面の前半のボスなど)
@export var resume_after_midboss : bool = false

## 空でなければ、道中・ボスの曲の代わりに、ずっとこの曲を流す(プラクティスの戦闘曲。PracticeRun が入れる)
static var override_music : AudioStream

## 曲ごとの先頭無音スキップ位置(start)と、フェードアウト・空白のないシームレスループ区間(loop_start〜loop_end、秒)。
## 44.1kHz デコード波形の相関で曲の繰り返し周期を精密計測済み。ここにない曲はファイルの頭〜終わりでループする。
const LOOP_POINTS : Dictionary = {
	"AS_111997_ＦＭ音源、ＳＴＧ、ＲＰＧ向け.mp3": {"start": 0.0, "loop_start": 0.0, "loop_end": 141.3},
	"Select - Dodonpachi Dai-Ou-Jou OST- Mukei Fog Alarm Select.mp3": {"start": 0.452, "loop_start": 8.8498, "loop_end": 37.2710},
	"SpecialStage - SELF [ダライアス外伝].mp3": {"start": 0.108, "loop_start": 9.0709, "loop_end": 133.0884},
	"Stage1 - Dodonpachi Dai-Ou-Jou OST- Toa East Asia Stage 1.mp3": {"start": 0.454, "loop_start": 30.3567, "loop_end": 179.5681},
	"Stage1Boss - Dodonpachi Dai-Ou-Jou OST- Takimi Burning Body Boss.mp3": {"start": 0.392, "loop_start": 44.0000, "loop_end": 120.8001},
	"Stage2 - Ketsui Original Soundtrack_ SUBURB - Armored Green Stage2.mp3": {"start": 0.275, "loop_start": 48.3249, "loop_end": 216.3098},
	"Stage2Boss - Ketsui Original Soundtrack_ DARKENED Boss.mp3": {"start": 0.345, "loop_start": 10.0000, "loop_end": 99.5999},
	"Stage3 - Battle Garegga Complete Soundtrack Disc 01  10 - Original Arcade  Marginal Consciousness.mp3": {"start": 0.923, "loop_start": 34.1700, "loop_end": 117.4800},
	"Stage3Boss - Battle Garegga Complete Soundtrack Disc 01  11 - Original Arcade Stab and Stomp_.mp3": {"start": 0.934, "loop_start": 56.0000, "loop_end": 112.6265},
	"Stage3MidBoss - Battle Garegga Complete Soundtrack Disc 01  12 - Original Arcade  Thrust and Thrash_.mp3": {"start": 0.932, "loop_start": 30.3641, "loop_end": 75.1737},
	"Stage4 - BGM.mp3": {"start": 0.274, "loop_start": 68.1322, "loop_end": 189.7322},
	"Stage4Boss1 - DoDonPachi Boss.mp3": {"start": 0.475, "loop_start": 63.2180, "loop_end": 174.5620},
	"Stage4Boss2 - Armed Police Batrider - Stab and Stomp_ Batrider Remix  Boss Garegga 06.mp3": {"start": 0.227, "loop_start": 56.6635, "loop_end": 170.7825},
	"Stage4Lastboss - Noriyuki Kamikura - Desperado Final Boss.mp3": {"start": 0.674, "loop_start": 30.5000, "loop_end": 109.5580},
	"Stage4Round2Boss - Ketsui Original Soundtrack_ NO REMORSE TrueLastBoss.mp3": {"start": 0.276, "loop_start": 59.9401, "loop_end": 165.4922},
	"Union - Manabu Namiki - Zatsuza Secret.mp3": {"start": 0.644, "loop_start": 20.2188, "loop_end": 51.8938},
}

## 曲ごとの音量補正(dB)。各曲の実測平均ラウドネス(RMS)に合わせて全体をしっかり聞こえる基準へ揃え、ディザスターはさらに大きく強調
const TRACK_VOLUME_DB : Dictionary = {
	"Select - Dodonpachi Dai-Ou-Jou OST- Mukei Fog Alarm Select.mp3": 8.0,
	"SpecialStage - SELF [ダライアス外伝].mp3": 3.5,
	"Stage1 - Dodonpachi Dai-Ou-Jou OST- Toa East Asia Stage 1.mp3": 8.5,
	"Stage1Boss - Dodonpachi Dai-Ou-Jou OST- Takimi Burning Body Boss.mp3": 7.0,
	"Stage2 - Ketsui Original Soundtrack_ SUBURB - Armored Green Stage2.mp3": 12.5,
	"Stage2Boss - Ketsui Original Soundtrack_ DARKENED Boss.mp3": 11.5,
	"Stage3 - Battle Garegga Complete Soundtrack Disc 01  10 - Original Arcade  Marginal Consciousness.mp3": 4.5,
	"Stage3Boss - Battle Garegga Complete Soundtrack Disc 01  11 - Original Arcade Stab and Stomp_.mp3": 5.0,
	"Stage3MidBoss - Battle Garegga Complete Soundtrack Disc 01  12 - Original Arcade  Thrust and Thrash_.mp3": 4.5,
	"Stage4 - BGM.mp3": 5.0,
	"Stage4Boss1 - DoDonPachi Boss.mp3": 5.5,
	"Stage4Boss2 - Armed Police Batrider - Stab and Stomp_ Batrider Remix  Boss Garegga 06.mp3": 4.0,
	"Stage4Lastboss - Noriyuki Kamikura - Desperado Final Boss.mp3": 3.0,
	"Stage4Round2Boss - Ketsui Original Soundtrack_ NO REMORSE TrueLastBoss.mp3": 14.5,
	"Union - Manabu Namiki - Zatsuza Secret.mp3": 3.0,
}

static func loop_info(music : AudioStream) -> Dictionary:
	if music == null:
		return {}
	return LOOP_POINTS.get(music.resource_path.get_file(), {})

static func track_volume_offset(music : AudioStream) -> float:
	if music == null:
		return 0.0
	return float(TRACK_VOLUME_DB.get(music.resource_path.get_file(), 0.0))

var _base_volume : float
var _loop_start : float = 0.0
var _loop_end : float = 0.0
var _boss_pending : bool = false
var _special_locked : bool = false
var _warning_time : float = -1.0
var _delayed_stage_start : float = -1.0
var _delayed_stage_started : bool = false
var _pre_warning_stopped : bool = false
var _boss_started : bool = false
var _fade : Tween

func _ready() -> void:
	_base_volume = volume_db
	if override_music:
		_play_music(override_music) # 曲は切り替えない(warning やボスの登場も見ない)
		return
	_connect_runner.call_deferred() # 全ノードの準備が終わってから探す
	if stage_music_lead_before_warning <= 0.0:
		_play_music(stage_music)

func _find_warning_time() -> float:
	if stage_runner == null:
		return -1.0
	var t := stage_runner.signal_time(boss_signal_name)
	if t >= 0.0:
		return t
	if stage_runner.stage != null:
		for ev in stage_runner.stage.events:
			if ev is StageSignalEvent and ev.signal_name == boss_signal_name:
				return float(ev.time)
	return -1.0

func _connect_runner() -> void:
	if stage_runner == null:
		stage_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if stage_runner == null:
		if stage_music_lead_before_warning > 0.0 and not _delayed_stage_started:
			_delayed_stage_started = true
			_play_music(stage_music)
		return
	stage_runner.stage_signal.connect(_on_stage_signal)
	stage_runner.boss_spawned.connect(_on_boss_spawned)
	if stage_music_lead_before_warning > 0.0:
		_warning_time = _find_warning_time()
		if _warning_time >= 0.0:
			_delayed_stage_start = maxf(_warning_time - stage_music_lead_before_warning, 0.0)
			if stage_runner.stage_time >= _delayed_stage_start and stage_runner.stage_time < _warning_time:
				_delayed_stage_started = true
				_play_music(stage_music, stage_runner.stage_time - _delayed_stage_start)

func _on_stage_signal(signal_name : String, _text : String) -> void:
	if signal_name != boss_signal_name:
		return
	_boss_pending = true
	if _pre_warning_stopped:
		return # すでに 73.32s 等でピッタリ停止済み
	if not exact_fade_out and _is_playing(_boss_music()):
		return # もうボスの曲が流れている(中ボスのあとなど): 消さずに、そのまま流す
	_stop_with_fade()

func _stop_with_fade() -> void:
	_kill_fade()
	# 道中の曲は、ボスが出るちょうどそのときに消えきるようにする(exact_fade_out 時は指定秒数で素早くフェードアウト停止)
	var fade_time := fade_out_time
	if not exact_fade_out and stage_runner:
		var until_boss := stage_runner.seconds_to_next_boss()
		if until_boss > 0.3:
			fade_time = until_boss
	_fade = create_tween()
	_fade.tween_property(self, "volume_db", -60.0, fade_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fade.tween_callback(stop)

func _on_boss_spawned(_enemy : Enemy, _boss_name : String, _thresholds : Array[float]) -> void:
	if not _boss_pending and _enemy.boss_reach_time < 0.0:
		return # 中ボス
	_boss_pending = false
	_boss_started = true
	var music := _boss_music(_boss_name)
	if _is_playing(music):
		return # 同じ曲を、頭から流し直さない
	_kill_fade()
	_play_music(music, boss_music_start_pos)
	if resume_after_midboss and _enemy.boss_reach_time < 0.0:
		_enemy.died.connect(_on_midboss_died, CONNECT_ONE_SHOT)
		_enemy.retreated.connect(_on_midboss_died, CONNECT_ONE_SHOT) # 時間切れで帰ったときも、道中の曲に戻す
	var another_music := _get_another_boss_music()
	if another_music != null and stream == another_music and HazardRank.active:
		volume_db = _base_volume + track_volume_offset(stream) + another_boss_volume_db

func _get_another_boss_music() -> AudioStream:
	if another_boss_music != null:
		return another_boss_music
	if _another_boss_cache == null and ResourceLoader.exists(DEFAULT_ANOTHER_BOSS_MUSIC_PATH):
		_another_boss_cache = load(DEFAULT_ANOTHER_BOSS_MUSIC_PATH) as AudioStream
	return _another_boss_cache

## 途中のボスを倒した: 少し待ってから、道中の曲を頭から流す
func _on_midboss_died(_boss : Enemy) -> void:
	if _special_locked:
		return
	_kill_fade()
	_fade = create_tween()
	_fade.tween_property(self, "volume_db", -60.0, 1.5)
	_fade.tween_callback(func() -> void:
		if not _special_locked:
			_play_music(stage_music))

## ディザスター／Union など特殊戦用: 他のBGM再生や中ボス復帰フェードを全部止めて単独で鳴らす
func play_special_music(music : AudioStream) -> void:
	_special_locked = true
	_boss_pending = false
	_kill_fade()
	if is_inside_tree() and get_tree().current_scene:
		for node in get_tree().current_scene.find_children("*", "AudioStreamPlayer", true, false):
			if node == self:
				continue
			if node is StageBGM or node is MusicClock or node.is_in_group(&"bgm"):
				if node is StageBGM:
					(node as StageBGM)._kill_fade()
				(node as AudioStreamPlayer).stop()
	_play_music(music)

## 今の難易度で流すボスの曲
func _boss_music(boss_name : String = "") -> AudioStream:
	# 名前で決めた曲(最終面のヌクレオなど)は、ANOTHER でもその曲を流す
	if boss_name != "" and boss_music_by_name.has(boss_name) and boss_music_by_name[boss_name] != null:
		return boss_music_by_name[boss_name]
	if HazardRank.active:
		var another_music := _get_another_boss_music()
		if another_music != null:
			return another_music
	return boss_music

func _play_music(music : AudioStream, custom_start_pos : float = -1.0) -> void:
	if music == null:
		return
	if "loop" in music:
		music.loop = true # mp3 / ogg は、取り込み設定によらずループさせる
	stream = music
	volume_db = _base_volume + track_volume_offset(music)
	var info := loop_info(music)
	var start_pos := custom_start_pos if custom_start_pos >= 0.0 else float(info.get("start", 0.0))
	_loop_start = float(info.get("loop_start", 0.0))
	_loop_end = float(info.get("loop_end", 0.0))
	play(start_pos)

## 道中遅延再生の開始判定 ＋ 無音・フェードアウトの手前まで来たらビート一致のループ先頭へ正確に戻す
func _process(_delta : float) -> void:
	if stage_music_lead_before_warning > 0.0 and not _delayed_stage_started and stage_runner != null:
		if _delayed_stage_start < 0.0:
			_warning_time = _find_warning_time()
			if _warning_time >= 0.0:
				_delayed_stage_start = maxf(_warning_time - stage_music_lead_before_warning, 0.0)
		if _delayed_stage_start >= 0.0 and stage_runner.stage_time >= _delayed_stage_start:
			_delayed_stage_started = true
			if not _boss_pending and not _special_locked and (_warning_time < 0.0 or stage_runner.stage_time < _warning_time):
				var offset := maxf(stage_runner.stage_time - _delayed_stage_start, 0.0)
				_play_music(stage_music, offset)
	if stage_music_lead_before_warning > 0.0 and _delayed_stage_started and not _pre_warning_stopped and not _boss_started and playing:
		var pos_now := get_playback_position() + AudioServer.get_time_since_last_mix()
		if pos_now >= stage_music_lead_before_warning:
			# ヒットストップやポーズで stage_time がわずかに遅れても、曲の実再生位置が 73.32s に達した瞬間に確実に停止!
			_pre_warning_stopped = true
			_stop_with_fade()
			return
	if _loop_end > 0.0 and playing:
		var position := get_playback_position() + AudioServer.get_time_since_last_mix()
		if position >= _loop_end:
			var over := maxf(position - _loop_end, 0.0)
			seek(_loop_start + over)

## その曲が、今ふつうの音量で流れているか
func _is_playing(music : AudioStream) -> bool:
	var target_db := _base_volume + track_volume_offset(music)
	return music != null and stream == music and playing and volume_db > target_db - 1.0

func _kill_fade() -> void:
	if _fade:
		_fade.kill()
