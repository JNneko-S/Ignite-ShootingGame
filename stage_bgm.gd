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
## オンなら、ステージの途中のボス(倒してもステージが終わらないボス)を倒したら、道中の曲に戻す(最終面の前半のボスなど)
@export var resume_after_midboss : bool = false

## 空でなければ、道中・ボスの曲の代わりに、ずっとこの曲を流す(プラクティスの戦闘曲。PracticeRun が入れる)
static var override_music : AudioStream

## 曲の終わりに長い無音がある曲は、音のある所まででループして、つなぎ目の空白をなくす(曲のファイル名 → ループする位置(秒))。
## 無音の長さは、曲を鳴らして測った(音のある最後の位置 + 少しの余裕)。ここにない曲は、ファイルの終わりまで流してループする
const LOOP_ENDS : Dictionary = {
	"AS_111997_ＦＭ音源、ＳＴＧ、ＲＰＧ向け.mp3": 141.3, # 3面の道中。終わりに約7.5秒の無音
}

var _base_volume : float
var _loop_end : float = 0.0
var _boss_pending : bool = false
var _fade : Tween

func _ready() -> void:
	_base_volume = volume_db
	if override_music:
		_play_music(override_music) # 曲は切り替えない(warning やボスの登場も見ない)
		return
	_connect_runner.call_deferred() # 全ノードの準備が終わってから探す
	_play_music(stage_music)

func _connect_runner() -> void:
	if stage_runner == null:
		stage_runner = get_tree().get_first_node_in_group("stage_runner") as StageRunner
	if stage_runner == null:
		return
	stage_runner.stage_signal.connect(_on_stage_signal)
	stage_runner.boss_spawned.connect(_on_boss_spawned)

func _on_stage_signal(signal_name : String, _text : String) -> void:
	if signal_name != boss_signal_name:
		return
	_boss_pending = true
	if _is_playing(_boss_music()):
		return # もうボスの曲が流れている(中ボスのあとなど): 消さずに、そのまま流す
	_kill_fade()
	# 道中の曲は、ボスが出るちょうどそのときに消えきるようにする(消えてからボスの曲までの、音のない空白をなくす)
	var fade_time := fade_out_time
	if stage_runner:
		var until_boss := stage_runner.seconds_to_next_boss()
		if until_boss > 0.3:
			fade_time = until_boss
	_fade = create_tween()
	_fade.tween_property(self, "volume_db", -60.0, fade_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fade.tween_callback(stop)

func _on_boss_spawned(_enemy : Enemy, _boss_name : String, _thresholds : Array[float]) -> void:
	if not _boss_pending:
		return # 中ボス
	_boss_pending = false
	var music := _boss_music(_boss_name)
	if _is_playing(music):
		return # 同じ曲を、頭から流し直さない
	_kill_fade()
	_play_music(music)
	if resume_after_midboss and _enemy.boss_reach_time < 0.0:
		_enemy.died.connect(_on_midboss_died, CONNECT_ONE_SHOT)
		_enemy.retreated.connect(_on_midboss_died, CONNECT_ONE_SHOT) # 時間切れで帰ったときも、道中の曲に戻す
	var another_music := _get_another_boss_music()
	if another_music != null and stream == another_music and HazardRank.active:
		volume_db = _base_volume + another_boss_volume_db

func _get_another_boss_music() -> AudioStream:
	if another_boss_music != null:
		return another_boss_music
	if _another_boss_cache == null and ResourceLoader.exists(DEFAULT_ANOTHER_BOSS_MUSIC_PATH):
		_another_boss_cache = load(DEFAULT_ANOTHER_BOSS_MUSIC_PATH) as AudioStream
	return _another_boss_cache

## 途中のボスを倒した: 少し待ってから、道中の曲を頭から流す
func _on_midboss_died(_boss : Enemy) -> void:
	_kill_fade()
	_fade = create_tween()
	_fade.tween_property(self, "volume_db", -60.0, 1.5)
	_fade.tween_callback(func() -> void: _play_music(stage_music))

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

func _play_music(music : AudioStream) -> void:
	if music == null:
		return
	if "loop" in music:
		music.loop = true # mp3 / ogg は、取り込み設定によらずループさせる
	stream = music
	volume_db = _base_volume
	_loop_end = float(LOOP_ENDS.get(music.resource_path.get_file(), 0.0))
	play()

## 無音の手前まで来たら、頭へ戻す(曲のファイルの終わりまで待つと、無音のぶんだけ空白ができる)
func _process(_delta : float) -> void:
	if _loop_end > 0.0 and playing:
		var position := get_playback_position() + AudioServer.get_time_since_last_mix()
		if position >= _loop_end:
			seek(0.0)

## その曲が、今ふつうの音量で流れているか
func _is_playing(music : AudioStream) -> bool:
	return music != null and stream == music and playing and volume_db > _base_volume - 1.0

func _kill_fade() -> void:
	if _fade:
		_fade.kill()
