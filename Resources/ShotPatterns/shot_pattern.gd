@tool
extends Resource
class_name ShotPattern
## 敵の弾幕1種類分の設定。.tres で保存して EnemyShooter に登録する。
## 角度は度。0 = 真下(敵の進行方向が下向きの想定)、正の値は反時計回り。

enum TimingUnit {
	SECONDS, ## タイミングを秒で数える(雑魚敵など)
	BEATS,   ## タイミングを拍で数える(BGM に合わせるボス戦。BeatChart のテンポを使う)
}

## null のときは EnemyShooter の default_bullet_scene を使う。
## 弾の見た目は、誰が撃つかではなく、弾の動き(性質)で選ぶ。ボスも同じルールに従う。
## 上から順に見て、最初に当てはまるものを使う:
##    1. 分裂弾   E_Spiky_Split         … あとで割れる(Split Pattern と Split Time がある)。割れたあとの弾は、その性質で選び直す
##    2. 撃ち返し E_Purple_Revenge      … RevengeShooter が撃つ弾
##    3. 大玉     E_Massive_Light_Green … イグナイトの狙いどころ(引きつけて焼くと得する弾)。動きに関係なく、これを使う
##    4. 止まる弾 E_Pink_Medium         … 動きの途中で止まる・漂う(Target Speed が 20 以下になる段階がある)
##    5. 減速弾   E_Indigo_Slow         … 遅くなるが止まらない(Target Speed が 8 割未満に下がる / Bullet Accel が負)
##    6. 曲がる弾 E_Green_Curve         … 曲がる(Angular Velocity がある)
##    7. 狙い弾   E_Magenta_Aim         … 自機を狙う(Aim At Player がオンで、広がり 60 度以下、回転しない)。
##                                         いちばん見えないと困る弾なので、加速していてもこちら(ボスの狙い弾も同じ)
##    8. 加速弾   E_medium_flamy        … 速くなる(Bullet Accel が正 / Target Speed が 1.2 倍より上がる)
##    9. 雨弾     E_Bermuda             … 真下へ落とすだけ(狙わない・真下・広がりなし・回転しない)
##   10. 拡散弾   E_Blue_Cian           … 全方位・扇・回転・ばらつき(見せかけの弾)
##   11. 通常弾   E_Red_Normal          … どれにも当てはまらない弾
## 速い弾ほどアニメはゆっくり、遅い弾ほど速くすると見やすい
@export var bullet_scene : PackedScene

@export_group("難易度")
## この難易度より下では撃たない(0 = EASY から撃つ、1 = NORMAL から、2 = HARD だけ)。
## 弾幕(.tres)ごとの設定なので、同じ弾幕を使う、全ての敵で消える
@export_range(0, 2) var min_difficulty : int = 0
## この難易度より上では撃たない(0 = EASY だけ、1 = NORMAL まで、2 = HARD まで、3 = ANOTHER でも撃つ)。
## 3 より小さくすると「限定弾幕」になり、Min Difficulty と合わせて、プレイヤーが選んだ難易度で決める
## (最終面のように、弾幕だけ一段上の難易度として扱うステージでも、選んだ難易度のまま)。
## 例) Min 1・Max 1 なら NORMAL を選んだときだけ撃つ。ANOTHER では、限定弾幕は撃たない
@export_range(0, 3) var max_difficulty : int = 3
## オンなら、ANOTHER のときだけ撃つ(Min・Max Difficulty より先。手で作った ANOTHER 用の限定弾幕。裏ボスなど)
@export var another_only : bool = false
## オンなら、Max Difficulty が 2(HARD まで)の限定弾幕を、ANOTHER でも撃つ(HARD 用の限定弾幕を、ANOTHER の元にする。裏ボスなど)
@export var also_another : bool = false
## オンなら、この限定弾幕を撃つ難易度では、同じ砲口の「同時に撃つ弾幕(Patterns)」のほかの弾幕を撃たず、この弾幕に差し替える
## (雑魚の弾幕を、難易度ごとに別物にするとき)
@export var replaces_others : bool = false
## オンなら、NORMAL・EASY でも、数や速さを自動で調整しない(EASY 用に作った弾幕など)
@export var skip_auto_tuning : bool = false
## オンなら、弾を撃たない「目印」の弾幕。撃ち始めた合図(pattern_started)と、Start Delay・Pause の時間だけを使う
## (ボスの動きの台本が、この目印に合わせて弾を撃つ: Union の鎖のすだれなど)
@export var marker_only : bool = false
## NORMAL のときは、この弾幕の代わりに、こちらを撃つ(自動の調整はしない)。
## EASY でも、Easy Version がなければ、こちらを元に EASY 用に自動で調整して撃つ
@export var normal_version : ShotPattern
## EASY のときは、この弾幕の代わりに、こちらを撃つ(自動の調整はしない)
@export var easy_version : ShotPattern
## 隠し難易度 ANOTHER のときは、この弾幕の代わりに、こちらを撃つ。
## ボス・中ボスは ANOTHER を選んだ時点から、雑魚はハザードランク 250 から。(ランクによる弾速の強化は、こちらにも掛かる)
@export var another_version : ShotPattern
## ANOTHER の裏(BLACK ANOTHER)の弾幕。ボス・中ボスは、ハザードランク 100 から、
## または ANOTHER をクリアしたあとの二周目(BLACK ANOTHER)で、こちらを撃つ。なければ Another Version を撃つ
@export var black_version : ShotPattern
## オンなら、ANOTHER 専用に手で作った弾幕(ANOTHER では、ランクで撃つ頻度を上げすぎない)
@export var another_made : bool = false

@export_group("複合")
## この弾幕と一緒に撃つ弾幕(複合の弾幕)。順番に撃つ(Sequence)ときは、この弾幕が撃ち終わる(Pause まで)まで重ねて撃ち、
## 撃ち続ける(Patterns)ときは、同じあいだずっと撃つ。例) 渦巻き + 自機狙いの線(渦の隙間を狙いが通る)。
## 一緒に撃つ弾幕にも With Patterns があれば、それも重ねて撃つ(重ねすぎに注意)
@export var with_patterns : Array[ShotPattern] = []

@export_group("タイミング")
## Start Delay / Interval / Pause を、秒で数えるか拍で数えるか。
## 拍なら、例えば Interval 0.5 = 8分音符ごと、Pause 2 = 2拍休み
@export var timing_unit : TimingUnit = TimingUnit.SECONDS
## 出現してから撃ち始めるまでの待ち時間(秒)
@export var start_delay : float = 0.5
## 同じイベントで出た何体目か(0, 1, 2…)× この秒数だけ、撃ち始めを遅らせる。
## 列になって同じ道を飛ぶ敵が、同じ場所で撃って弾が1本の線にならないように、撃つ場所をずらす
@export var start_delay_per_unit : float = 0.0
## 連射(バースト)1回あたりの発射数。1なら単発
@export var shot_count : int = 1
## バースト内の発射間隔(秒)
@export var interval : float = 0.1
## true なら、バースト終了後に pause 秒待ってまた撃つ。false なら1回だけ
@export var loop : bool = true
## バースト間の待ち時間(秒)
@export var pause : float = 1.5
## 撃つこの秒数前から、弾の飛ぶ向きに予告線を出す(いつも秒で数える)。0 なら出さない。
## 予告線は撃つ瞬間まで自機を追い、撃つ向きと同じになる。
## 撃つ前の待ち(Start Delay / Pause)がこれより短いときは、予告のぶんだけ長く待つ
@export var warning_time : float = 0.0
## 1 より大きければ、ボスがこの弾幕を順番に撃っているあいだ(休みも含む)、同じボスの「ゆずる弾幕」(Yields)の
## 撃つ間隔と休みを、この倍率で長くする(濃い弾幕のあいだ、ほかの砲台をやさしくする)
@export var soften_others : float = 1.0
## オンなら、同じボスがやさしくさせる弾幕(Soften Others)を撃っているあいだ、撃つ間隔と休みを長くする
@export var yields : bool = false

@export_group("弾の並べ方")
## 1回の発射で出す弾の数
@export var bullet_count : int = 1
## 弾を広げる角度の合計。360以上なら全方位(リング状)
@export var spread_angle : float = 0.0
## true なら自機に向けて撃つ(base_angle は自機方向からのずれになる)
@export var aim_at_player : bool = true
@export var base_angle : float = 0.0
## 1発撃つごとに基準角度を回転させる量。渦巻き弾幕になる
@export var rotate_per_shot : float = 0.0
## 渦巻きの回転方向を、この発射数ごとに反転させる(0なら反転しない)。
## 洗濯機弾幕を作るときに使う。例: 25 なら、25発ごとに右回り⇔左回りが切り替わる
@export var reverse_every_shots : int = 0
## 回転量の加速(度/発²)。渦巻きの回転が、だんだん速く(マイナスなら遅く)なる
@export var rotate_accel : float = 0.0
## 基準角度を、正弦波で左右に揺らす大きさ(度)。0 なら揺らさない
@export var angle_wave_amplitude : float = 0.0
## 揺れ1往復にかける発射数
@export var angle_wave_shots : int = 20
## 0 より大きければ、揺れをなめらかにせず、この角度(度)ずつ段々に動かす。
## -Angle Wave Amplitude から +Angle Wave Amplitude までを行って戻る(例: 振れ幅 10・刻み 4 なら -10,-6,-2,2,6,10 の6段で計20度)。
## 1段にとどまる発射数は、Angle Wave Shots(1往復の発射数)を段の数で割ったもの
@export var angle_wave_step : float = 0.0
## true なら、自機狙いの向きをバーストの最初の1発で決めて、バーストの間は固定する
@export var aim_once_per_burst : bool = false
## 弾を、砲口からこの距離(px)の円周上に出す。0 なら砲口から
@export var spawn_radius : float = 0.0
## オンなら、弾を砲口の高さではなく、画面の上の外から出す(横の位置は砲口からの並びのまま)。
## すだれ(上から降ってくる縦の弾の列)に使う。真下(Base Angle 0、Aim At Player オフ)へ撃つ
@export var from_screen_top : bool = false
## 0 より大きければ、1発の代わりに、ひし形に並んだ弾の塊(集合弾)を撃つ。数は層の数で決まる(1 = 5発、2 = 13発、3 = 25発)。
## 塊は、飛ぶ向きにひし形の角が来るように並ぶ。Motion の AIM_GROUP で、塊のまま向きを変えられる
@export var cluster_layers : int = 0
## 集合弾の弾と弾の間隔(px)
@export var cluster_spacing : float = 9.0
## 0 より大きければ、弾を同じ向きに平行に並べて撃つ(この間隔(px)で横に並べる。砲身が何本もある砲台など)。
## 広がり(Spread Angle)も使えるが、ふつうは 0 にする
@export var parallel_spacing : float = 0.0
## オンなら、撃つたびに、砲台(Turret)の砲身を弾の飛ぶ向きへ振る(砲身を振り回して撃つ弾幕)
@export var swing_barrel : bool = false
## オンなら、左右に並んだ弾のうち片側の曲がり(Motion の Angular Velocity など)を左右反転する。
## 2way の弾を、左の弾は左へ、右の弾は右へ(または内側へ)曲げたいときに使う
@export var mirror_curve_by_side : bool = false

@export_group("いくつもの砲口から(合体攻撃)")
## 空でなければ、砲口の代わりに、砲口からこれだけずらした位置(px。左右反転した敵なら左右も反転)の全部から、同じ弾幕を同時に撃つ。
## 主砲と副砲を合わせた攻撃を、1つの弾幕で撃つのに使う(撃つ時間が必ずそろう)。砲口そのものからも撃つなら (0, 0) を入れる。
## 自機を狙う弾幕(Aim At Player)は、それぞれの位置から自機を狙う
@export var muzzle_offsets : Array[Vector2] = []
## オンなら、自機ではなく、砲口から Aim Point だけずれた1点へ向けて撃つ(ほかの砲口から撃つ弾を、1点へ集める)
@export var aim_at_point : bool = false
@export var aim_point : Vector2 = Vector2(0, 80)
## 0 より大きく、Aim At Point がオンなら、弾はこの秒数でちょうど Aim Point に着いて止まるように、速さと減速が決まる
## (Bullet Speed・Bullet Accel の代わり。Motion は使わない)。止まった弾は、Split で割らせるとよい
@export var arrive_time : float = 0.0

@export_group("形(多角形・花)")
## 3 以上なら、輪(Spread Angle 360)を、この数の辺の多角形に広げる(角の弾ほど速くして、辺がまっすぐ並ぶ)
@export var polygon_sides : int = 0
## 多角形の向き(度)。0 なら、角が真下(撃つ向き)に来る
@export var polygon_phase : float = 0.0
## 1 以上なら、輪を、この数の花びらの花の形に広げる(花びらの先の弾ほど速い)。Petal Depth が花びらの深さ(0〜1)
@export var petal_count : int = 0
@export_range(0.0, 0.95, 0.05) var petal_depth : float = 0.4

@export_group("隙間")
## 0 より大きければ、並んだ弾(扇・平行の列)のうち、この数だけ続けて抜いて、くぐれる隙間を開ける
@export var gap_size : int = 0
## 隙間の位置(-1 = 左端 / 0 = 真ん中 / 1 = 右端。撃つ向きから見て)
@export_range(-1.0, 1.0, 0.05) var gap_position : float = 0.0
## 隙間の位置を、発射ごとに正弦波で左右に揺らす大きさ(Gap Position と同じ単位)と、1往復の発射数。
## 壁を続けて撃つと、くねくね曲がる通り道になる
@export var gap_wave_amplitude : float = 0.0
@export var gap_wave_shots : int = 12
## オンなら、隙間の位置を発射ごとにばらばらにする(Gap Wave より優先)
@export var gap_random : bool = false

@export_group("列弾")
## 同じ向きに、速さの違う弾を何発ずつ重ねるか(1 なら重ねない)
@export var line_count : int = 1
## 列の1発ごとに、速さ(Motion の速度も含む)を何倍ずつ増やすか。例: 0.15 なら ×1.0, ×1.15, ×1.3 …
@export var line_speed_ratio : float = 0.15
## 並んだ弾(扇・輪)の、最初の弾から最後の弾へ、速さを少しずつ上げる割合。例: 1.5 なら最後の弾は ×2.5。
## 輪で使い、減速して止めると、輪ではなく渦巻きの形に広がる
@export var spiral_speed_ratio : float = 0.0
## 発射ごとに、撃ち出す速さ(Bullet Speed)だけを、この割合ずつ増やす(Motion で決めた速さは変わらない)。
## 減速して止める弾なら、止まる距離が発射ごとに少しずつ伸びて、だんだん大きくなる渦巻きになる
@export var launch_speed_step : float = 0.0

@export_group("ばらつき")
## 角度のばらつき(±度)
@export var random_angle : float = 0.0
## 発射ごとに、弾幕全体の向きをずらすばらつき(±度)。弾の並び(列・扇)は崩さず、まとめて向きが変わる
@export var random_shot_angle : float = 0.0
## 速さのばらつき(±割合)。例: 0.1 なら ×0.9〜×1.1
@export var random_speed_ratio : float = 0.0
## ばらつきの種。プレビューとゲームで、同じばらつき方になる
@export var random_seed : int = 0

@export_group("立体弾幕(回転する輪)")
## 1 以上なら、1発の代わりに、この数の弾を輪に並べて撃つ。輪は飛びながら回って、立体的に見える(奥の弾は小さく暗い)
@export var ring3d_count : int = 0
## 輪の半径(px)と、1秒に広がる量(px)・広がる上限(px)
@export var ring3d_radius : float = 22.0
@export var ring3d_grow : float = 0.0
@export var ring3d_max_radius : float = 60.0
## 輪が回る速さ(度/秒)
@export var ring3d_spin : float = 240.0
## 輪の傾き(度)。0 なら画面に平たい円、90 なら真横から見た線。60〜75 くらいで立体に見える
@export var ring3d_tilt : float = 65.0
## 傾きが変わっていく速さ(度/秒)。0 なら変わらない。入れると、輪がでんぐり返るように見える
@export var ring3d_tumble : float = 0.0
## 奥と手前の大きさの差(0 なら同じ大きさ)
@export_range(0.0, 0.8, 0.05) var ring3d_depth_scale : float = 0.35

@export_group("回る帯(大玉に変わる)")
## 0 より大きければ、撃った中心から見た向きが、回る帯の中にある弾だけ、大きく(Window Big Scale 倍)なる。
## 帯は Window Speed Deg 度/秒で回る(マイナスで逆回り)。幅は Window Width Deg 度
@export var window_width_deg : float = 0.0
@export var window_speed_deg : float = 90.0
@export var window_big_scale : float = 1.9

@export_group("遅延発射")
## 0 より大きいと、1回に撃つ弾を、並びの順に、1発ずつこの秒数だけ遅らせて出す(遅延発射)。
## 向き(自機狙いも)は撃った瞬間に決めたまま。遅れた弾は、その時の砲口の位置から出る。
## 扇は「しなる」弾、列弾は細長い「針」、輪は「回る」弾になる。分裂した弾の弾幕に付ければ、割れた弾が順に飛び出す
@export var bullet_delay : float = 0.0
## 遅らせる順番
##   SWEEP      : 並びの端から順に(扇がしなる)
##   CENTER_OUT : 真ん中から外へ
##   OUTSIDE_IN : 外から真ん中へ(左右から挟むように)
##   LINE       : 列弾の列ごとに(同じ速さで細長い針になる。Line Speed Ratio と合わせてもよい)
##   SWEEP_BACK : 端から順に。発射ごとに向きが入れ替わる(往復してしなる)
enum DelayOrder { SWEEP, CENTER_OUT, OUTSIDE_IN, LINE, SWEEP_BACK }
@export var delay_order : DelayOrder = DelayOrder.SWEEP
## しなり(ウィップ弾): 遅らせる順番が1つ進むごとに、弾の速さにこの割合を足す(後から出る弾ほど速く、前の弾に追いついて鞭のように伸びる)。
## ワインダーなど、まっすぐ見せたい弾幕では 0 のまま
@export var whip_speed_step : float = 0.0
## しなり: 遅らせる順番が1つ進むごとに、向きをこの角度(度)ずらす(曲がった鞭の形で出る。ずらす量の真ん中が、もとの向き)
@export var whip_turn_deg : float = 0.0

@export_group("弾の性質")
## 撃った瞬間の速さ(px/秒)
@export var bullet_speed : float = 250.0
## 加速度(px/秒²)。マイナスで減速(止まったらそこで止まる)。Motion を使うときは無視される
@export var bullet_accel : float = 0.0
@export var damage : float = 1.0
## 0 より大きければ「カウンター弾」: イグナイトで返して敵(ボス)に当てると、その敵の最大HPのこの割合を、一気に削る
## (カウンター大技の巨大弾などに使う。返さなければ、ふつうの弾)
@export_range(0.0, 0.5, 0.01) var counter_hp_ratio : float = 0.0
## 弾の大きさの倍率(当たり判定も一緒に大きくなる)。2 以上で巨大弾。割れたあとの弾には掛からない
@export var bullet_scale : float = 1.0
## 0 より大きければ「壊せる弾」: 自機のショットでこれだけダメージを与えると、壊れて消える(点とスコアアイテムが出る)。
## 壊せずに Split Time が来たら、ふつうどおり Split Pattern の弾幕に割れる(巨大弾の破裂など)
@export var break_hp : int = 0

@export_group("弾の動き")
## 撃ったあとの動きを、区間ごとに並べる(速度のイージング、向きの変更、曲がり)。
## 空なら、Bullet Speed と Bullet Accel だけで動く
@export var motion : Array[BulletStep] = []

@export_group("分裂")
## 撃ってからこの秒数で、弾が割れて Split Pattern の弾になる。0 なら割れない
@export var split_time : float = 0.0
## 割れるまでの時間を、弾ごとに ± この秒数だけばらす(ばらばらの時間で破裂する)
@export var split_time_random : float = 0.0
## 割れたあとの弾幕。Shot Count が 2 以上なら、割れた場所から Interval ごとに1発ずつ順番に出す(Rotate Per Shot で渦を巻く)。
## 使うのは「弾の並べ方」「列弾」「ばらつき」「弾の性質」「弾の動き」と、その「分裂」(割れた弾がまた割れる。3段階まで)。
## タイミングは使わない(割れた瞬間に1回だけ出る)。弾シーンが空なら、割れる前の弾と同じ見た目になる
@export var split_pattern : ShotPattern
## オンなら、割れた弾幕の向きの基準を、割れる前の弾の進む向きにする(Split Pattern の Aim At Player がオフのとき)。
## オフなら、基準は真下。Aim At Player がオンなら、割れた場所から自機を狙う
@export var split_follow_direction : bool = true
## オンなら、割れた弾幕の向きの基準を、撃った敵がそのとき動いていた向きにする(Split Follow Direction より優先)。
## 割れたあとが「2発・180度」なら、縦に動く敵が置いた弾は横に、横に動く敵が置いた弾は縦に割れる。
## 撃ったときに敵が止まっていたら、Split Follow Direction の決まりに戻る
@export var split_across_motion : bool = false
## オンなら、Split Time で割れずに、光って消える(Split Pattern はなくてよい)。
## 1点に集めた弾が、巨大弾に吸い込まれて消えるように見せるのに使う
@export var split_vanish : bool = false
