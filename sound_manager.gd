extends Node
## 効果音を鳴らす(自動読み込み: SoundManager)。
##
## 効果音は、シーンに置いた AudioStreamPlayer のノードで設定する(音・音量・高さ・バスはインスペクタで決める。
## エディタでは、ノードの Playing をオンにすると試聴できる)。部品は、そのノードを SoundManager.play(ノード) に渡す。
## SoundManager は、ノードの設定を自分の再生用ノードに写して鳴らすので:
##   ・同じ音が重なっても途切れない
##   ・鳴らしたノードの持ち主が消えても(敵が倒れた瞬間など)、最後まで鳴る

## 同時に鳴らせる効果音の数
const VOICES : int = 16
## 効果音を流すバス(ノードのバスが Master のとき)。なければ Master
const SFX_BUS : StringName = &"SFX"
## 大事な音(被弾・やられた・ボス撃破)専用の枠の数。雑魚の爆発がいくら重なっても、押し出されない
const IMPORTANT_VOICES : int = 4
## BGM を一瞬下げるバス(オプションの BGM 音量はバスの音量なので、別の効果(Amplify)で下げる)
const BGM_BUS : StringName = &"BGM"

var _players : Array[AudioStreamPlayer] = []
var _next : int = 0
## 専用の再生ノード(名前ごとに1つ)。連射音などに使う
var _channels : Dictionary = {}
var _bus : StringName = &"Master"
var _important : Array[AudioStreamPlayer] = []
var _next_important : int = 0
## 音の高さをばらすための乱数。ゲームの乱数とは別にする(リプレイの展開に影響しないように)
var _rng := RandomNumberGenerator.new()
var _duck : AudioEffectAmplify
var _duck_tween : Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # ポーズ中も鳴らせる
	_bus = SFX_BUS if AudioServer.get_bus_index(SFX_BUS) >= 0 else &"Master"
	_rng.seed = 1
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	for i in IMPORTANT_VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_important.append(player)

## 大事な音を、専用の枠で鳴らす(ほかの効果音に押し出されない)
func play_important(node : AudioStreamPlayer, pitch_scale : float = 1.0, volume_offset_db : float = 0.0) -> void:
	if not is_instance_valid(node) or node.stream == null:
		return
	var player := _important[_next_important]
	_next_important = (_next_important + 1) % IMPORTANT_VOICES
	_start(player, node.stream, node.volume_db + volume_offset_db, node.pitch_scale * pitch_scale, node.bus)

## 同じ音が続いても単調にならないように、高さを少しばらす倍率(1 ± amount)
func vary(amount : float = 0.08) -> float:
	return _rng.randf_range(1.0 - amount, 1.0 + amount)

## BGM を db だけ下げて、hold 秒たったら release 秒かけて戻す(大事な音を聞かせたいとき)
func duck_bgm(db : float = -8.0, hold : float = 0.5, release : float = 0.7) -> void:
	if _duck == null:
		var index := AudioServer.get_bus_index(BGM_BUS)
		if index < 0:
			return
		_duck = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(index, _duck)
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween().set_ignore_time_scale(true) # ヒットストップ中も進める
	_duck_tween.tween_property(_duck, "volume_db", minf(db, _duck.volume_db), 0.03)
	_duck_tween.tween_interval(hold)
	_duck_tween.tween_property(_duck, "volume_db", 0.0, release)

## node(シーンに置いた AudioStreamPlayer)の設定で鳴らす。
## pitch_scale は高さの倍率(ノードの Pitch Scale に掛ける)、volume_offset_db は音量のずらし(ノードの Volume Db に足す)
func play(node : AudioStreamPlayer, pitch_scale : float = 1.0, volume_offset_db : float = 0.0) -> void:
	if not is_instance_valid(node) or node.stream == null:
		return
	_start(_free_player(), node.stream, node.volume_db + volume_offset_db, node.pitch_scale * pitch_scale, node.bus)

## node の設定で、決まった名前の専用の再生ノードで鳴らす。前の音が鳴っていたら止めて、頭から鳴らし直す。
## 自機のショットのように、何度も続けて鳴る音に使う(他の効果音の枠を使い切らない)
func play_on_channel(channel : StringName, node : AudioStreamPlayer, pitch_scale : float = 1.0, volume_offset_db : float = 0.0) -> void:
	if not is_instance_valid(node) or node.stream == null:
		return
	var player : AudioStreamPlayer = _channels.get(channel)
	if player == null:
		player = AudioStreamPlayer.new()
		add_child(player)
		_channels[channel] = player
	_start(player, node.stream, node.volume_db + volume_offset_db, node.pitch_scale * pitch_scale, node.bus)

## node の今の設定を写し取る(あとで play_copy で鳴らす)。ノードが消えたあとに鳴らす音(続けて起こる爆発など)に使う
func copy_of(node : AudioStreamPlayer) -> Dictionary:
	if not is_instance_valid(node) or node.stream == null:
		return {}
	return {"stream": node.stream, "volume_db": node.volume_db, "pitch_scale": node.pitch_scale, "bus": node.bus}

## copy_of で写し取った設定で鳴らす
func play_copy(copy : Dictionary, pitch_scale : float = 1.0, volume_offset_db : float = 0.0) -> void:
	if copy.is_empty():
		return
	_start(_free_player(), copy["stream"], copy["volume_db"] + volume_offset_db, copy["pitch_scale"] * pitch_scale, copy["bus"])

func _start(player : AudioStreamPlayer, stream : AudioStream, volume_db : float, pitch : float, bus : StringName) -> void:
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(pitch, 0.01)
	player.bus = _bus if bus == &"Master" else bus
	player.play()

## 空いている再生用のノード。全部鳴っていたら、一番前に鳴らしたものを止めて使う
func _free_player() -> AudioStreamPlayer:
	for i in VOICES:
		var player := _players[(_next + i) % VOICES]
		if not player.playing:
			_next = (_next + i + 1) % VOICES
			return player
	var oldest := _players[_next]
	_next = (_next + 1) % VOICES
	return oldest
