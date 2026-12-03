extends RefCounted
class_name GameClock
## ゲームの時計(ミリ秒)。Time.get_ticks_msec() の代わりに使う。
##   GameClock.msec()   … 今の時刻(ミリ秒)
##   GameClock.usec()   … 今の時刻(マイクロ秒)
## 実際の時間ではなく、ポーズしていない物理フレームの数で進む(1 フレーム = 1/60 秒。ヒットストップ中も同じ速さで進む)。
## そのため、リプレイで同じ入力を流すと、同じ時刻になる(ポーズしていた時間や、処理落ちの長さに左右されない)。
## 進めるのは Replay(自動読み込み)。記録・再生のときは、ステージのシーンが始まるたびに、決まった時刻に合わせる。

## 記録・再生で、シーン(区切り)ごとに合わせる時刻の基準(ミリ秒)。ふだんの時計がここまで進むことはない(約 11 日)
const SEGMENT_BASE_MSEC : int = 1_000_000_000
## 区切り1つぶんの幅(ミリ秒、約 2.7 時間)。前の区切りの時刻が、次の区切りに残っても過去になる
const SEGMENT_SPAN_MSEC : int = 10_000_000

static var _usec : int = 0
static var _frames : int = 0

static func msec() -> int:
	return _usec / 1000

static func usec() -> int:
	return _usec

## ポーズしていない物理フレームの数
static func frames() -> int:
	return _frames

## 1 物理フレーム進める(Replay が呼ぶ)
static func tick() -> void:
	_frames += 1
	_usec += 1_000_000 / maxi(Engine.physics_ticks_per_second, 1)

## 記録・再生で、segment 番目の区切りが始まったときの時刻に合わせる
static func start_segment(segment : int) -> void:
	_usec = (SEGMENT_BASE_MSEC + segment * SEGMENT_SPAN_MSEC) * 1000
	_frames = 0
