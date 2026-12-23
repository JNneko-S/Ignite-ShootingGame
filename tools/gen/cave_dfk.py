"""大復活ブラックレーベル風の弾幕(試作)。Run: python tools/gen/cave_dfk.py [名前の一部]
プレイ動画のボス戦を 1/30 秒刻みでコマに分け、弾の中心を追って測った値で組んだもの(CAVE のデータではない)。
N(L, v) の v は、実機の画面(240x320)での px/フレーム(60fps)。画面の幅どうしを合わせて x112 = px/秒。
2回目(60fps)で、処理落ちは「1コマおきに止まる」形だと分かった。止まったコマを除いて測り直した値が下の表。

測った値(px/f は 240 幅、f は 1/60 秒):
  1面  青い輪      2.1 で出て 3.2 まで加速
  2面  レンガの塊  約2.4 で飛び出す → 1.2 まで落ちる → 2.0 で降りてくる(30fps で 0.3〜0.7 に見えたのは処理落ち)
  2面  三角の塊    2.4 → 2.8。ほぼ一定(0.7 に見えたのは処理落ち)。1つ15発(1+2+3+4+5)
  3面  桃の格子    1.3 → 3.1 へ加速。画面の片側から扇
  火蜂 2本の腕     3.5。約86度開いた2方向、4f ごと、1発ごとに約2度回る
  火蜂 棒弾の輪    4.05。30度おき(12方向)、12f ごと、1回ごとに約3度ずれる
  火蜂 広がる棒    2.75。約29度おき、8.5f ごと。棒の長さは 15 → 37 と、進むほど広がる
60fps の動画(裏ルート)のボスを、始まりから終わりまで1秒おきに見て、攻撃ごとに測ったもの(動いたコマどうしを比べた速さ):
  1面  弧         青 2〜3。桃の針 3.5〜4.5
  1面  鎖のカーテン  2.5〜3
  2面  青い絨毯   約22列x5段。上 3〜4、下 3〜4(段ごとに速さが違う)。赤い鎖 2〜2.5
  2面  数珠の輪   4.5。1周 約26発。 青い網 2 → 2.5
  3面  レンガの扇 2 → 3〜4。5発x7段。 針の門 青 2.5〜3.5、桃 2〜3。紫の光 6〜6.5
  3面  紫の柱雨   青い弧 2 → 3、紫 2〜3。 巨大な塊 桃 1.5〜2、青い群れ 3〜4.5。 三角の塊 2〜3
  4面  輪と針の扇 輪 2.5〜3.5、針 2.35〜2.6。 弾の列の扇 2〜3.5。 櫛 5〜6.5。 輪の地雷 0.5〜1
  5面  桃のレンガ 1.7〜2.5。 触手 2〜2.5、横棒 3〜4.5。 砲の花 青 5 → 3.5、桃 2
  ゴールデンディザスター  青い群れ 2〜3、桃の櫛と弧 約2、青い霧 1.5〜2
  弾の数と間隔は、コマの絵から数えた目安。
ザツザ(同じ動画の 28:04〜30:40 を通しで見直し、処理落ちで止まったコマを除いて測ったもの):
  開幕の輪      1周 20発 → 36発。桃 4.0〜4.5、青 2.5。どちらも一定。間に紫の針の腕
  樽と奔流      8方向、1つ 4列x5段、4.1 で一定、約13f ごと。桃の奔流 約3.0(目で見た値)
  壁の針        左右それぞれ約11段。青い棒の扇 2.75。針の速さは、はっきり測れていない
  孔雀の羽      1周 約33〜36発。2〜2.5 で出て 3.5〜4 へ加速。輪は約5f ごと(輪の間隔からの計算)
  処理落ち      孔雀の羽では 3〜5コマに1回しか動かない。つまり、遊ぶ人には 1/3〜1/5 の速さに見える
  注意          自機のまわりの白い渦・白い砲弾は、自機のハイパー演出。敵の弾ではない
  注意          「桃の洪水」と思った桃の丸は、消された弾の演出で、敵の弾幕ではなかった
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import S, write
from cave import BLUE, ONCE, OUT, Q, RED, V, F, p, shots


def N(L, v):
    return V(L, v * 1.4)


VIOLET = "E_Indigo_Slow"
PINK = "E_Magenta_Aim"


def accel_ring(L):
    """1面: 加速する青い輪。近くでは詰まり、手前に来るほど速く、間が開く"""
    ring = dict(shot_count=5, interval=F(p(L, 26, 17, 14, 12)), pause=F(p(L, 90, 66, 54, 44)), bullet_count=p(L, 16, 22, 26, 32),
                spread_angle=360.0, rotate_per_shot=round(180.0 / p(L, 16, 22, 26, 32), 3), spawn_radius=30.0)
    aimed = Q(L, start_delay=1.0, shot_count=2, interval=F(5), pause=F(p(L, 150, 100, 80, 64)), aim_at_player=True, aim_once_per_burst=True,
              bullet_count=3, spread_angle=24.0, bullet_speed=N(L, 3.0))
    return Q(L, start_delay=0.4, aim_at_player=False, bullet_speed=N(L, 2.1), motion=[S(1.3, N(L, 3.2), trans="linear")], with_=[aimed], **ring)


def brick(L):
    """2面: 居座るレンガの塊。飛び出して、目の前で止まりかけ、また降りてくる。
    居座っているあいだに横を抜けるか、イグナイトで焼いて道を作る"""
    n, rows = p(L, 5, 7, 9, 10), p(L, 4, 6, 8, 9)
    gap = p(L, 210, 170, 150, 130)
    wave = [S(0.9, N(L, 0.5), trans="sine"), S(p(L, 1.3, 1.1, 1.0, 0.9), N(L, 0.5), trans="linear"), S(1.2, N(L, 1.35), trans="linear")]

    def side(s, i):
        return dict(shot_count=rows, interval=F(8), aim_at_player=True, aim_once_per_burst=True, bullet_count=n, parallel_spacing=17.0,
                    base_angle=s * 5.0, muzzle_offsets=[(s * 70.0, 10.0)], bullet_speed=N(L, 1.9), motion=wave,
                    start_delay=round(0.4 + i * gap / 60.0, 3))
    needles = Q(L, start_delay=1.6, shot_count=3, interval=F(6), pause=F(p(L, 150, 96, 76, 60)), aim_at_player=True, aim_once_per_burst=True,
                bullet_count=p(L, 3, 5, 5, 7), spread_angle=float(p(L, 60, 88, 80, 90)), line_count=2, line_speed_ratio=0.12,
                bullet=BLUE, bullet_speed=N(L, 2.4))
    return Q(L, pause=round((gap * 2 - 8 * rows) / 60.0, 3), with_=[Q(L, pause=ONCE, **side(1, 1)), needles], **side(-1, 0))


def brick_true(L):
    """2面: レンガの塊(60fps で測り直した速さ)。勢いよく出て、半分の速さまで落ち、また速くなる。止まりはしない"""
    n, rows = p(L, 5, 7, 9, 10), p(L, 4, 6, 8, 9)
    gap = p(L, 170, 120, 100, 86)
    wave = [S(0.7, N(L, 1.2), trans="sine"), S(0.4, N(L, 1.2), trans="linear"), S(0.8, N(L, 2.0), trans="linear")]

    def side(s, i):
        return dict(shot_count=rows, interval=F(p(L, 7, 5, 5, 4)), aim_at_player=True, aim_once_per_burst=True, bullet_count=n, parallel_spacing=17.0,
                    base_angle=s * 5.0, muzzle_offsets=[(s * 70.0, 10.0)], bullet_speed=N(L, 2.4), motion=wave,
                    start_delay=round(0.4 + i * gap / 60.0, 3))
    needles = Q(L, start_delay=1.2, shot_count=3, interval=F(6), pause=F(p(L, 150, 96, 76, 60)), aim_at_player=True, aim_once_per_burst=True,
                bullet_count=p(L, 3, 5, 5, 7), spread_angle=float(p(L, 60, 88, 80, 90)), line_count=2, line_speed_ratio=0.12,
                bullet=BLUE, bullet_speed=N(L, 3.7))
    return Q(L, pause=round((gap * 2 - p(L, 7, 5, 5, 4) * rows) / 60.0, 3), with_=[Q(L, pause=ONCE, **side(1, 1)), needles], **side(-1, 0))


def wedge(L):
    """2面・3面裏: 三角の塊。ボウリングのピンのように並んだ塊が、形を保ったまま、ほぼ一定の速さで飛ぶ。塊と塊の間を選んで抜ける"""
    rows = p(L, 3, 4, 5, 5)
    ways = p(L, 4, 5, 7, 8)
    gap = p(L, 100, 66, 50, 40)
    row_f = p(L, 4, 3, 3, 3)
    d = dict(shot_count=4, interval=F(gap), aim_at_player=False, bullet_speed=N(L, 2.4), motion=[S(1.4, N(L, 2.8), trans="linear")])

    def row(k, w, late, point_first, bullet):
        # 1つの塊の1段。w = 向き(度)。段ごとに、少し遅らせて撃つ
        c = k + 1 if point_first else rows - k
        e = dict(d, bullet=bullet, bullet_count=c, parallel_spacing=11.0, base_angle=round(w, 2),
                 start_delay=round(0.4 + (late + k * row_f) / 60.0, 3))
        return e
    spread = 150.0
    items = []
    for i in range(ways):
        w = -spread / 2 + spread * i / (ways - 1)
        blue = i % 2 == 0
        for k in range(rows):
            items.append(row(k, w, 0 if blue else gap // 2, blue, BLUE if blue else RED))
    main = items[0]
    return Q(L, pause=1.4, with_=[Q(L, pause=ONCE, **e) for e in items[1:]], **main)


def lattice(L):
    """3面: 片側から来る桃の格子。左右交互に、画面の角から加速しながら吹きつける"""
    n = p(L, 7, 9, 11, 13)
    every, vol = p(L, 24, 17, 14, 12), 9
    turn = vol * every

    def side(s, i):
        return dict(shot_count=vol, interval=F(every), bullet_count=n, spread_angle=84.0, base_angle=s * 42.0, aim_at_player=False,
                    rotate_per_shot=round(42.0 / (n - 1), 3), reverse_every_shots=1, muzzle_offsets=[(s * 150.0, -30.0)],
                    bullet_speed=N(L, 1.3), motion=[S(1.7, N(L, 3.0), trans="linear")], bullet=RED,
                    start_delay=round(0.4 + i * (turn + 30) / 60.0, 3))
    return Q(L, pause=round((turn + 60) / 60.0, 3), with_=[Q(L, pause=ONCE, **side(1, 1))], **side(-1, 0))


def rope_arms(L):
    """火蜂: 2本の腕。隙間のない列が、はさみのように開いたまま画面を掃き、途中で折り返す"""
    n = p(L, 2, 2, 3, 4)
    every = 4
    rot = p(L, 1.4, 1.7, 2.0, 2.2)
    turn = int(100 / rot)  # 約100度掃いて折り返す(腕が中央を通り越すので、止まっていると当たる)
    blue = Q(L, start_delay=0.5, shot_count=40, interval=F(p(L, 40, 22, 16, 12)), pause=0.3, aim_at_player=True, random_angle=16.0,
             random_seed=9, bullet=BLUE, bullet_speed=N(L, 3.0))
    return Q(L, start_delay=0.5, shot_count=turn * 3, interval=F(every), pause=0.8, aim_at_player=False, bullet_count=n, spread_angle=86.0 * (n - 1),
             base_angle=43.0, rotate_per_shot=-rot, reverse_every_shots=turn, bullet=RED,
             bullet_speed=N(L, 3.5), with_=[blue])


def bar_ring(L):
    """火蜂: 棒弾の輪。進む向きに直角な棒が、30度おきに飛ぶ。輪ごとに3度ずれるので、道も少しずつずれる"""
    v = N(L, 4.05)
    bar = Q(L, bullet=BLUE, bullet_count=p(L, 3, 4, 5, 5), parallel_spacing=9.0, aim_at_player=False, bullet_speed=v)
    return Q(L, start_delay=0.4, shot_count=36, interval=F(p(L, 24, 16, 13, 12)), pause=0.9, aim_at_player=False, bullet_count=p(L, 9, 11, 12, 12),
             spread_angle=360.0, rotate_per_shot=3.0, reverse_every_shots=12, spawn_radius=16.0, bullet=BLUE, bullet_speed=v, split_time=0.05,
             split=bar)


def fan_bars(L):
    """火蜂: 広がる棒。短い棒が、進むほど長く広がる。遠くで避けるほど狭く、近くほど抜けやすい"""
    n = p(L, 8, 10, 12, 13)
    k = p(L, 3, 4, 5, 5)
    d = dict(start_delay=0.4, shot_count=48, interval=F(p(L, 22, 14, 11, 9)), aim_at_player=False, bullet_count=n, spread_angle=360.0,
             rotate_per_shot=2.4, reverse_every_shots=16, spawn_radius=14.0, bullet=BLUE, bullet_speed=N(L, 2.75))
    bars = [Q(L, pause=ONCE, base_angle=round((i - (k - 1) / 2) * 2.1, 2), **d) for i in range(1, k)]
    return Q(L, pause=0.9, base_angle=round(-(k - 1) / 2 * 2.1, 2), with_=bars, **d)


def rope_curtain(L):
    """1面: 鎖のカーテン。左右対称の鎖の束が、自機のまわりの道を狭めたり広げたりしながら、ほどけていく。
    鎖はくぐれないので、道と一緒に動くか、イグナイトで焼き切って外へ出る"""
    every, period = p(L, 6, 5, 4, 4), p(L, 80, 64, 60, 56)
    k = p(L, 1, 2, 3, 4)
    d = dict(shot_count=period * 2, interval=F(every), aim_at_player=False, bullet=BLUE, bullet_speed=N(L, 2.75), start_delay=0.4,
             angle_wave_shots=period, bullet_count=k, spread_angle=p(L, 0.0, 34.0, 54.0, 72.0))
    needles = Q(L, start_delay=1.0, shot_count=1, pause=F(p(L, 90, 50, 40, 32)), aim_at_player=False, bullet=PINK, bullet_count=p(L, 4, 6, 8, 8),
                spread_angle=110.0, line_count=3, line_speed_ratio=0.05, bullet_speed=N(L, 4.0))
    a, b = p(L, 26.0, 32.0, 34.0, 35.0), p(L, 24.0, 28.0, 30.0, 32.0)
    return Q(L, pause=0.8, base_angle=b, angle_wave_amplitude=-a, muzzle_offsets=[(-66.0, 6.0)],
             with_=[Q(L, pause=ONCE, base_angle=-b, angle_wave_amplitude=a, muzzle_offsets=[(66.0, 6.0)], **d), needles], **d)


def arc_bars(L):
    """1面: 弧と桃の針。左右の腕から短い弧が3段ずつ、本体から画面を覆う長い弧が来る。桃の針は右の腕から片側へ振られる"""
    bar = p(L, 4, 5, 6, 7)
    arms = [Q(L, start_delay=0.5 + 0.25 * (s > 0), shot_count=p(L, 2, 3, 3, 4), interval=F(9), pause=F(p(L, 110, 70, 54, 44)), aim_at_player=True,
              aim_once_per_burst=True, bullet=BLUE, bullet_count=bar, parallel_spacing=11.0, base_angle=s * 14.0, muzzle_offsets=[(s * 110.0, 10.0)],
              bullet_speed=N(L, 2.6)) for s in (-1, 1)]
    rays = Q(L, start_delay=1.0, shot_count=p(L, 8, 11, 13, 13), interval=F(p(L, 9, 6, 5, 4)), pause=F(p(L, 100, 70, 50, 40)), aim_at_player=False,
             bullet=PINK, base_angle=66.0, rotate_per_shot=round(-110.0 / (p(L, 8, 11, 13, 13) - 1), 2), line_count=p(L, 3, 5, 6, 7),
             line_speed_ratio=0.04, bullet_speed=N(L, 3.6), muzzle_offsets=[(84.0, -6.0)])
    return Q(L, start_delay=0.9, shot_count=p(L, 4, 6, 8, 9), interval=F(p(L, 130, 90, 74, 62)), pause=1.0, aim_at_player=False, bullet=BLUE,
             bullet_count=p(L, 12, 18, 22, 26), spread_angle=float(p(L, 90, 110, 120, 130)), random_shot_angle=20.0, random_seed=3,
             spawn_radius=40.0, bullet_speed=N(L, 2.3), with_=arms + [rays])


def carpet(L):
    """2面: 青い絨毯。画面の幅いっぱいの弾の幕が、進むほど縦横にほどける。上では通れない。下でほどけるのを待つか、上で焼く"""
    n, rows = p(L, 9, 14, 18, 22), p(L, 3, 4, 5, 5)
    red = [Q(L, start_delay=0.8, shot_count=60, interval=F(p(L, 14, 9, 7, 6)), pause=ONCE, aim_at_player=False, bullet=RED, bullet_speed=N(L, 2.4),
             bullet_count=p(L, 1, 2, 2, 3), spread_angle=p(L, 0.0, 26.0, 26.0, 44.0), angle_wave_shots=26, base_angle=s * -22.0,
             angle_wave_amplitude=s * 20.0, muzzle_offsets=[(s * 80.0, 0.0)]) for s in (-1, 1)]
    return Q(L, start_delay=0.4, shot_count=p(L, 5, 7, 8, 9), interval=F(p(L, 110, 74, 62, 54)), pause=0.8, aim_at_player=False,
             random_shot_angle=9.0, random_seed=2, bullet_count=n, spread_angle=float(p(L, 104, 130, 142, 150)), spawn_radius=62.0, line_count=rows,
             line_speed_ratio=0.085, bullet=BLUE, bullet_speed=N(L, 2.9), with_=red)


def bead_rings(L):
    """2面 後半: 数珠の輪。桃の輪が、一定の間で速く広がる。輪の隙間は小さいので、同じ間隔で細かく避け続ける。青い狙い弾が重なる"""
    n, every = p(L, 14, 20, 24, 26), p(L, 24, 16, 13, 11)
    blue = Q(L, start_delay=0.9, shot_count=5, interval=F(4), pause=F(p(L, 80, 46, 34, 26)), aim_at_player=True, aim_once_per_burst=True, bullet=BLUE,
             bullet_count=p(L, 1, 2, 3, 3), spread_angle=16.0, bullet_speed=N(L, 3.0))
    return Q(L, start_delay=0.4, shot_count=shots(600, every), interval=F(every), pause=1.2, aim_at_player=False, bullet=PINK, bullet_count=n,
             spread_angle=360.0, rotate_per_shot=round(180.0 / n + 0.8, 3), reverse_every_shots=18, spawn_radius=24.0, bullet_speed=N(L, 4.5),
             with_=[blue])


def spiral_net(L):
    """2面 最後: 青い網。渦を巻く弾が網のように張られ、すそから何本もの列になって垂れてくる。列の間に入って下へ引く"""
    n, wave = p(L, 14, 20, 26, 30), p(L, 10, 13, 15, 16)
    rays = Q(L, start_delay=1.8, shot_count=p(L, 4, 6, 8, 10), interval=F(5), pause=F(p(L, 170, 120, 100, 84)), aim_at_player=False, bullet=VIOLET,
             bullet_count=p(L, 2, 4, 5, 6), spread_angle=56.0, base_angle=48.0, bullet_speed=N(L, 6.0), muzzle_offsets=[(-60.0, 40.0)])
    return Q(L, start_delay=0.5, shot_count=wave * 2, interval=F(p(L, 8, 6, 5, 4.5)), pause=p(L, 1.6, 1.3, 1.1, 1.0), aim_at_player=False,
             bullet=BLUE, bullet_count=n, spread_angle=360.0, rotate_per_shot=round(360.0 / n * 0.28, 3), reverse_every_shots=wave, spawn_radius=20.0,
             bullet_speed=N(L, 2.1), motion=[S(1.2, N(L, 2.6), trans="linear")], with_=[rays])


def _bricks(L, ways, spread, wide, rows, row_f, volleys, gap, speed, bullet, start=0.4, motion=None, turn=0.0, offs=None, space=12.0):
    """扇に並んだ四角い塊。塊 = 横 wide 発 x 縦 rows 段"""
    out = []
    for i in range(ways):
        w = -spread / 2 + spread * i / max(ways - 1, 1) if spread < 360 else 360.0 * i / ways
        e = dict(shot_count=volleys, interval=F(gap), aim_at_player=False, bullet=bullet, bullet_count=wide, parallel_spacing=space, bullet_speed=speed)
        if motion:
            e["motion"] = motion
        if turn:
            e.update(rotate_per_shot=turn, reverse_every_shots=1)
        if offs:
            e["muzzle_offsets"] = offs
        for k in range(rows):
            out.append(dict(e, base_angle=round(w, 2), start_delay=round(start + k * row_f / 60.0, 3)))
    return out


def brick_fan(L):
    """3面: 青いレンガの扇。四角い塊が画面いっぱいの扇で押し寄せ、そのあと、重なった列が孔雀のように開く。塊と塊の間は、進むほど広がる"""
    rows, gap = p(L, 4, 5, 6, 7), p(L, 190, 150, 130, 116)
    items = _bricks(L, p(L, 5, 6, 7, 8), 170.0, p(L, 3, 4, 4, 5), rows, 4, 4, gap, N(L, 2.2), BLUE, motion=[S(0.9, N(L, 3.6), trans="linear")],
                    turn=round(85.0 / p(L, 4, 5, 6, 7), 2))
    n = p(L, 9, 13, 17, 20)
    fan = Q(L, start_delay=round(0.4 + gap / 120.0, 3), shot_count=4, interval=F(gap), pause=ONCE, aim_at_player=False, bullet=BLUE, bullet_count=n,
            spread_angle=170.0, line_count=p(L, 5, 8, 10, 12), line_speed_ratio=0.055, spawn_radius=26.0, bullet_speed=N(L, 2.0),
            motion=[S(0.9, N(L, 2.9), trans="linear")])
    return Q(L, pause=0.8, with_=[Q(L, pause=ONCE, **e) for e in items[1:]] + [fan], **items[0])


def needle_gate(L):
    """3面: 針の門。平行に近い針の列が扇で降り、青と桃が半分ずれて重なる。紫の光が外側をふさぐので、列の間を細かく移る"""
    n, ln = p(L, 7, 10, 13, 15), p(L, 4, 5, 6, 7)
    gap = p(L, 64, 50, 44, 38)
    half = round(76.0 / (n - 1) / 2, 3)
    d = dict(shot_count=shots(520, gap), interval=F(gap), aim_at_player=False, bullet_count=n, spread_angle=76.0, line_count=ln, line_speed_ratio=0.045,
             spawn_radius=40.0, bullet_speed=N(L, 2.7))
    rays = Q(L, start_delay=0.8, shot_count=shots(440, 5), interval=F(5), pause=ONCE, aim_at_player=False, bullet=VIOLET, bullet_count=p(L, 2, 4, 4, 6),
             spread_angle=p(L, 130.0, 140.0, 140.0, 150.0), bullet_speed=N(L, 6.2), angle_wave_amplitude=5.0, angle_wave_shots=60,
             muzzle_offsets=[(40.0, -40.0)])
    if L:
        rays["bullet_count"] = 2
        rays["spread_angle"] = 124.0
    pink = Q(L, pause=ONCE, start_delay=round(0.4 + gap / 120.0, 3), bullet=PINK, base_angle=half, **d)
    return Q(L, start_delay=0.4, pause=1.0, bullet=BLUE, with_=([pink] if L else []) + [rays], **d)


def column_rain(L):
    """3面: 紫の柱雨。青い弧が何重にも広がる中、紫の針の束が自機のいる列へ落ちてくる。束を横へ引きながら、弧の隙間を抜ける"""
    col = [(-32.0 + 16.0 * k, -40.0 - 9.0 * (k % 2)) for k in range(p(L, 3, 4, 5, 5))]
    rain = Q(L, start_delay=1.0, shot_count=p(L, 6, 10, 13, 16), interval=F(5), pause=F(p(L, 80, 56, 44, 34)), aim_at_player=True,
             aim_once_per_burst=True, bullet=VIOLET, bullet_speed=N(L, 2.8), random_angle=2.5, random_seed=6, muzzle_offsets=col)
    every = p(L, 46, 30, 24, 20)
    return Q(L, start_delay=0.4, shot_count=shots(600, every), interval=F(every), pause=1.0, aim_at_player=False, bullet=BLUE,
             bullet_count=p(L, 12, 16, 20, 24), spread_angle=170.0, rotate_per_shot=round(85.0 / p(L, 11, 15, 19, 23), 3), reverse_every_shots=1,
             spawn_radius=36.0, bullet_speed=N(L, 2.0), motion=[S(1.4, N(L, 2.9), trans="linear")], with_=[rain])


def giant_block(L):
    """3面: 巨大な桃の塊。小さい塊2つのあと、画面の半分をふさぐ塊がゆっくり迫る。早めに横へ回るか、イグナイトで穴をあける"""
    w, h = p(L, 6, 9, 11, 13), p(L, 6, 9, 11, 13)
    cyc = p(L, 280, 240, 220, 200)
    small = Q(L, start_delay=0.5, shot_count=p(L, 4, 5, 6, 6), interval=F(8), pause=round((cyc - 48) / 60.0, 3), aim_at_player=True, aim_once_per_burst=True,
              bullet=PINK, bullet_count=p(L, 3, 4, 5, 5), parallel_spacing=17.0, bullet_speed=N(L, 2.0), base_angle=10.0, muzzle_offsets=[(70.0, 20.0)])
    every = p(L, 16, 10, 8, 7)
    swarm = [Q(L, start_delay=0.4, shot_count=p(L, 5, 7, 8, 8), interval=F(4), pause=F(every * 5), aim_at_player=False, bullet=BLUE, bullet_count=p(L, 2, 3, 3, 4),
               spread_angle=100.0, random_shot_angle=30.0, random_angle=4.0, random_seed=11 + i, bullet_speed=N(L, 3.7),
               muzzle_offsets=[(x, 0.0)]) for i, x in enumerate((-90.0, 90.0))]
    return Q(L, start_delay=1.7, shot_count=h, interval=F(8), pause=round((cyc - 8 * h) / 60.0, 3), aim_at_player=True, aim_once_per_burst=True,
             bullet=PINK, bullet_count=w, parallel_spacing=17.0, bullet_speed=N(L, 1.8), with_=[small] + swarm)


def needle_loops(L):
    """4面: 輪と針の扇。青い鎖が大きな輪を描いて下り、針の列が扇で開く。輪の内側か外側かを先に決める"""
    period = p(L, 40, 44, 48, 48)
    ropes = [dict(start_delay=0.4, shot_count=period * 3, interval=F(p(L, 6, 5, 4, 4)), aim_at_player=False, bullet=BLUE, bullet_speed=N(L, 2.8),
                  base_angle=s * 14.0, angle_wave_amplitude=s * 34.0, angle_wave_shots=period, muzzle_offsets=[(x, 0.0)])
             for s, x in ((-1, -40.0), (1, 40.0), (-1, 110.0), (1, -110.0))[:p(L, 2, 2, 4, 4)]]
    n = p(L, 7, 10, 13, 15)
    needles = Q(L, start_delay=1.3, shot_count=2, interval=F(24), pause=F(p(L, 130, 84, 64, 50)), aim_at_player=True, aim_once_per_burst=True, bullet=BLUE,
                bullet_count=n, spread_angle=11.0 * (n - 1), rotate_per_shot=5.5, line_count=p(L, 3, 4, 5, 6), line_speed_ratio=0.03, spawn_radius=20.0,
                bullet_speed=N(L, 2.4))
    return Q(L, pause=1.0, with_=[Q(L, pause=ONCE, **e) for e in ropes[1:]] + [needles], **ropes[0])


def string_fan(L):
    """4面: 弾の列の扇。長くつながった列が、片側から順に1列ずつ伸びていく。列と列の間を、向こうへ渡っていく"""
    n = p(L, 11, 15, 18, 20)
    turn = round(150.0 / (n - 1), 3)
    aimed = Q(L, start_delay=1.4, shot_count=2, interval=F(8), pause=F(p(L, 130, 84, 64, 50)), aim_at_player=True, bullet_count=1,
              bullet_speed=N(L, 3.2))
    return Q(L, start_delay=0.4, shot_count=n * 5, interval=F(p(L, 8, 5, 4, 3)), pause=0.7, aim_at_player=False, base_angle=75.0,
             rotate_per_shot=-turn, reverse_every_shots=n, spawn_radius=24.0, line_count=p(L, 5, 7, 9, 10), line_speed_ratio=0.06,
             bullet=BLUE, bullet_speed=N(L, 2.0), with_=[aimed])


def comb_sweep(L):
    """4面: 櫛。青と桃の細い櫛の歯が、画面の端から端まで速く掃いていく。歯の間は狭いが、掃く向きは分かる。向かっていって抜ける"""
    n = p(L, 13, 19, 24, 28)
    turn = round(160.0 / (n - 1), 3)
    d = dict(shot_count=n * 5, aim_at_player=False, interval=F(p(L, 7, 4, 3, 2.6)), spawn_radius=22.0, line_count=p(L, 4, 5, 6, 7), line_speed_ratio=0.05,
             bullet_speed=N(L, 4.6))
    blocks = Q(L, start_delay=1.0, shot_count=3, interval=F(4), pause=F(p(L, 110, 70, 54, 44)), aim_at_player=True, aim_once_per_burst=True, bullet=BLUE,
               bullet_count=p(L, 3, 4, 5, 5), parallel_spacing=11.0, bullet_speed=N(L, 3.2), muzzle_offsets=[(-60.0, 10.0), (60.0, 10.0)])
    pink = Q(L, start_delay=0.8, pause=ONCE, base_angle=-80.0, rotate_per_shot=turn, reverse_every_shots=n, bullet=PINK, **d)
    return Q(L, start_delay=0.4, pause=0.9, base_angle=80.0, rotate_per_shot=-turn, reverse_every_shots=n, bullet=BLUE,
             with_=([pink] if L else []) + [blocks], **d)


def ring_mines(L):
    """4面 最後: 輪の地雷。大きな弾が飛び散り、はじけて、とても遅い青い輪と桃の列を残す。輪が重なる前に、広い所へ移り続ける"""
    ring = Q(L, shot_count=1, aim_at_player=False, bullet=BLUE, bullet_count=p(L, 12, 16, 20, 22), spread_angle=360.0, spawn_radius=16.0,
             bullet_speed=N(L, 1.0))
    line = Q(L, shot_count=1, aim_at_player=False, bullet=PINK, bullet_count=p(L, 4, 5, 6, 6), spread_angle=360.0, line_count=p(L, 3, 4, 5, 5),
             line_speed_ratio=0.16, bullet_speed=N(L, 1.0))
    e = p(L, 70, 46, 36, 30)
    lines = Q(L, start_delay=round(0.6 + e / 120.0, 3), shot_count=shots(620, e), interval=F(e), pause=ONCE, aim_at_player=False, bullet=RED,
              random_angle=60.0, random_seed=9, bullet_speed=N(L, 3.4), split_time=0.62, split=line, muzzle_offsets=[(50.0, 0.0)])
    return Q(L, start_delay=0.5, shot_count=shots(620, e), interval=F(e), pause=1.8, aim_at_player=False, bullet=RED, random_angle=66.0, random_seed=5,
             bullet_speed=N(L, 3.8), split_time=0.66, split=ring, muzzle_offsets=[(-50.0, 0.0)], with_=[lines])


def pink_bricks(L):
    """5面: 桃のレンガ。左右の砲から、縦長の塊が交互に落ちてくる。塊は進むほど縦に伸びる"""
    out = []
    n = p(L, 3, 4, 4, 5)
    gap = p(L, 120, 84, 66, 54)
    for i, (x, w) in enumerate(((-90.0, 18.0), (90.0, -18.0), (-90.0, -14.0), (90.0, 14.0))[:p(L, 2, 3, 4, 4)]):
        out.append(dict(start_delay=round(0.4 + i * gap / 240.0, 3), shot_count=shots(600, gap), interval=F(gap), aim_at_player=True, bullet=PINK,
                        bullet_count=n, spread_angle=15.0, base_angle=w, spawn_radius=30.0, line_count=p(L, 4, 5, 6, 7), line_speed_ratio=0.075,
                        bullet_speed=N(L, 1.7), muzzle_offsets=[(x, 20.0)]))
    return Q(L, pause=1.0, with_=[Q(L, pause=ONCE, **e) for e in out[1:]], **out[0])


def tentacles(L):
    """5面: 触手と横棒。左右の砲から桃の触手がうねり、青い横棒が段になって落ちてくる。棒の切れ目へ、触手が閉じる前に入る"""
    per = p(L, 40, 44, 48, 50)
    arms = [dict(start_delay=0.4, shot_count=int(620 // p(L, 9, 6, 5, 4)), interval=F(p(L, 9, 6, 5, 4)), aim_at_player=False, bullet=PINK,
                 bullet_speed=N(L, 2.2), base_angle=s * b, angle_wave_amplitude=s * a, angle_wave_shots=per + 7 * i, muzzle_offsets=[(-s * x, 10.0)])
            for i, (s, b, a, x) in enumerate(((1, -10.0, 34.0, 110.0), (-1, -10.0, 34.0, 110.0), (1, 24.0, 26.0, 60.0), (-1, 24.0, 26.0, 60.0))[:p(L, 2, 2, 4, 4)])]
    xs = [-170.0, -57.0, 57.0, 170.0]
    e = p(L, 60, 40, 32, 26)
    bars = [Q(L, start_delay=round(0.8 + i * e / 120.0, 3), shot_count=shots(560, e), interval=F(e), pause=ONCE, aim_at_player=False, bullet=BLUE,
              bullet_count=p(L, 4, 5, 5, 6), parallel_spacing=11.0, bullet_speed=N(L, 3.5), muzzle_offsets=[(x, -20.0) for x in xs[i::2]]) for i in range(2)]
    return Q(L, pause=1.0, with_=[Q(L, pause=ONCE, **x) for x in arms[1:]] + bars + ([_pillars(L, 520, 1)] if L else []), **arms[0])


def gun_flower(L):
    """5面 最後: 砲の花。2列の青い弾が12方向へ長く伸び、その間を桃の太い触手がゆっくり回る。青が止んだ間に、桃の間へ移る"""
    ways = p(L, 6, 8, 10, 12)
    out = []
    for o in (-1.6, 1.6):
        out.append(Q(L, start_delay=0.4, shot_count=p(L, 5, 7, 8, 9), interval=F(4), pause=F(p(L, 90, 60, 48, 40)), aim_at_player=True, aim_once_per_burst=True,
                     bullet=BLUE, bullet_count=ways, spread_angle=360.0, base_angle=o, spawn_radius=34.0, bullet_speed=N(L, 5.0),
                     motion=[S(0.8, N(L, 3.5), trans="linear")]))
    e = p(L, 12, 8, 6, 5)
    return Q(L, start_delay=0.6, shot_count=shots(620, e), interval=F(e), pause=1.0, aim_at_player=False, bullet=PINK, bullet_count=p(L, 5, 7, 8, 9),
             spread_angle=360.0, rotate_per_shot=1.6, reverse_every_shots=40, spawn_radius=34.0, bullet_speed=N(L, 2.1), with_=out)


def _swarm(L, frames, hands, every):
    xs = [(-60, 0), (60, 0), (-140, -20), (140, -20), (-24, 20), (24, 20)][:hands]
    waves = [34, 41, 29, 47, 37, 53]
    out = []
    for i, (x, y) in enumerate(xs):
        s = -1 if x < 0 else 1
        out.append(dict(start_delay=0.4, shot_count=shots(frames, every), interval=F(every), aim_at_player=False, bullet=BLUE, random_speed_ratio=0.06,
                        random_seed=30 + i, bullet_speed=N(L, 2.3), base_angle=s * (6.0 if abs(x) < 100 else -14.0),
                        angle_wave_amplitude=s * (38.0 + 6 * (i % 3)), angle_wave_shots=waves[i], muzzle_offsets=[(float(x), float(y))]))
    return out


def serpents(L):
    """ゴールデンディザスター: 蛇の群れ。何本もの青い鎖が別々にうねり、桃の櫛の輪が、その中を何重にも広がってくる"""
    out = _swarm(L, 720, p(L, 2, 4, 5, 6), p(L, 9, 6, 5, 4))
    ways, e = p(L, 7, 10, 12, 14), p(L, 60, 34, 26, 20)
    combs = [Q(L, start_delay=0.9, shot_count=shots(640, e), interval=F(e), pause=ONCE, aim_at_player=False,
               base_angle=round((k - (p(L, 3, 4, 5, 5) - 1) / 2) * 2.6, 2), rotate_per_shot=round(180.0 / ways, 2), reverse_every_shots=1, bullet_count=ways,
               spread_angle=360.0, spawn_radius=34.0, bullet=PINK, bullet_speed=N(L, 2.1)) for k in range(p(L, 3, 4, 5, 5))]
    return Q(L, pause=0.6, with_=[Q(L, pause=ONCE, **e) for e in out[1:]] + combs, **out[0])


def serpent_arcs(L):
    """ゴールデンディザスター: 蛇と桃の弧。青い鎖の群れの中を、太い桃の弧が重なり合いながら広がる。弧の切れ目へ先に回る"""
    out = _swarm(L, 720, p(L, 2, 4, 5, 6), p(L, 9, 6, 5, 4))
    arc, e = p(L, 7, 10, 12, 13), p(L, 60, 36, 28, 22)
    arcs = [Q(L, start_delay=round(0.8 + i * e / 180.0, 3), shot_count=shots(640, e), interval=F(e), pause=ONCE, aim_at_player=False, bullet=PINK,
              bullet_count=arc, spread_angle=40.0, base_angle=b, rotate_per_shot=17.0 * (1 if i % 2 else -1), reverse_every_shots=4, spawn_radius=40.0,
              bullet_speed=N(L, 2.0)) for i, b in enumerate((-70.0, 0.0, 70.0)[:p(L, 2, 3, 3, 3)])]
    return Q(L, pause=0.6, with_=[Q(L, pause=ONCE, **e) for e in out[1:]] + arcs, **out[0])


def iron_rain(L):
    """ゴールデンディザスター: 鉄球と青い霧。大きな鉄球の列が横へ流れて道を区切り、細かい青い弾が霧のように満ちていく"""
    orb = "E_Black_Orb"
    e = p(L, 30, 20, 16, 14)
    chains = [Q(L, start_delay=0.6, shot_count=shots(660, e), interval=F(e), pause=ONCE, aim_at_player=False, bullet=orb, base_angle=s * 58.0,
                angle_wave_amplitude=s * 26.0, angle_wave_shots=36, bullet_speed=N(L, 1.6), muzzle_offsets=[(s * 230.0, y)])
              for s, y in ((-1, 0.0), (1, 60.0), (-1, 130.0), (1, -60.0))[:p(L, 2, 2, 3, 4)]]
    ev = p(L, 12, 7, 5, 4)
    pink = Q(L, start_delay=2.4, shot_count=shots(520, ev * 3), interval=F(ev * 3), pause=ONCE, aim_at_player=False, bullet=PINK, bullet_count=p(L, 2, 4, 5, 6),
             spread_angle=110.0, random_angle=14.0, random_seed=17, bullet_speed=N(L, 2.0))
    return Q(L, start_delay=0.4, shot_count=shots(700, ev), interval=F(ev), pause=1.4, aim_at_player=False, bullet=BLUE, bullet_count=p(L, 3, 5, 6, 8),
             spread_angle=250.0, random_angle=26.0, random_speed_ratio=0.18, random_seed=14, spawn_radius=36.0, bullet_speed=N(L, 1.8),
             with_=chains + [pink])


def _pillars(L, frames, n, x=205.0):
    """左右の端を流れ落ちる紫の柱(実機では縦のレーザー)。逃げ場を中央に絞る"""
    every = p(L, 5, 4, 3, 3)
    return Q(L, start_delay=0.8, shot_count=shots(frames, every), interval=F(every), pause=ONCE, aim_at_player=False, bullet=VIOLET,
             bullet_speed=N(L, 6.0), muzzle_offsets=[(s * (x - 34.0 * k), -60.0) for k in range(n) for s in (-1, 1)])


def twin_rings(L):
    """ザツザ 開幕: 二つの速さの輪。速い桃の輪が、遅い青の輪を追い越していく。実機は1周36発。ANOTHER が実機と同じ数"""
    n = p(L, 14, 22, 30, 36)
    frames = 600
    slow = Q(L, start_delay=0.4, shot_count=shots(frames, p(L, 26, 14, 11, 9)), interval=F(p(L, 26, 14, 11, 9)), pause=ONCE, aim_at_player=False,
             bullet_count=n, spread_angle=360.0, rotate_per_shot=round(180.0 / n, 3), reverse_every_shots=1, spawn_radius=30.0, bullet=BLUE,
             bullet_speed=N(L, 2.5))
    arms = p(L, 0, 5, 7, 8)
    out = [slow]
    if arms:
        out.append(Q(L, start_delay=1.6, shot_count=shots(frames - 80, 4), interval=F(4), pause=ONCE, aim_at_player=False, bullet=VIOLET,
                     bullet_count=arms, spread_angle=360.0, rotate_per_shot=0.35, reverse_every_shots=65, spawn_radius=30.0, bullet_speed=N(L, 6.0)))
    every = p(L, 15, 9, 7, 6)
    return Q(L, start_delay=0.4, shot_count=shots(frames, every), interval=F(every), pause=1.2, aim_at_player=False, bullet_count=n,
             spread_angle=360.0, base_angle=round(90.0 / n, 3), rotate_per_shot=0.6, reverse_every_shots=30, spawn_radius=30.0,
             bullet=PINK, bullet_speed=N(L, 4.4), with_=out)


def barrels(L):
    """ザツザ 樽と奔流: 8方向の四角い塊に、自機を追う桃の奔流が2本重なる。左右の端は紫の柱でふさがる"""
    ways, w, rows = p(L, 5, 6, 8, 8), p(L, 3, 3, 4, 4), p(L, 3, 4, 4, 5)
    every = p(L, 36, 24, 18, 13)
    n = shots(480, every)
    d = dict(shot_count=n, interval=F(every), aim_at_player=False, bullet=BLUE, bullet_speed=N(L, 4.1), bullet_count=w, parallel_spacing=14.0)
    out = []
    for k in range(ways):
        for j in range(rows):
            out.append(dict(d, base_angle=round(360.0 * k / ways, 2), rotate_per_shot=round(360.0 / ways * 0.38, 2), reverse_every_shots=12,
                            start_delay=round(0.4 + j * p(L, 4, 3, 3, 2) / 60.0, 3)))
    ev = p(L, 14, 7, 5, 3)
    stream = Q(L, start_delay=1.0, shot_count=shots(400, ev), interval=F(ev), pause=ONCE, aim_at_player=True, random_angle=float(p(L, 6, 9, 11, 12)),
               random_speed_ratio=0.12, random_seed=5, bullet=PINK, bullet_speed=N(L, 3.0), muzzle_offsets=[(-36.0, 30.0), (36.0, 30.0)])
    extra = [stream] + ([_pillars(L, 420, 1)] if L else [])
    return Q(L, pause=1.0, with_=[Q(L, pause=ONCE, **e) for e in out[1:]] + extra, **out[0])


def side_walls(L):
    """ザツザ 壁の針: 左右の壁から針が何段も伸び、中央だけが残る。そこへ青い棒の扇と桃の散弾が降る"""
    lanes = p(L, 5, 7, 9, 11)
    ys = [40.0 + 560.0 * k / (lanes - 1) for k in range(lanes)]
    ln = p(L, 3, 4, 5, 5)
    out = []
    for s in (-1, 1):
        out.append(Q(L, start_delay=round(0.8 + (0.45 if s > 0 else 0.0), 3), shot_count=6, interval=F(p(L, 110, 84, 72, 64)), pause=ONCE,
                     aim_at_player=False, bullet=VIOLET, base_angle=s * 84.0, bullet_speed=N(L, 2.7), line_count=ln, line_speed_ratio=0.05,
                     muzzle_offsets=[(s * 236.0, round(y, 1)) for y in ys]))
    ev = p(L, 14, 9, 7, 5)
    out.append(Q(L, start_delay=0.8, shot_count=shots(420, ev), interval=F(ev), pause=ONCE, aim_at_player=False, bullet=PINK, bullet_count=p(L, 1, 2, 2, 3),
                 spread_angle=50.0, random_angle=22.0, random_speed_ratio=0.15, random_seed=8, bullet_speed=N(L, 2.4)))
    arms, bar = p(L, 4, 6, 7, 8), p(L, 3, 4, 5, 5)
    every = p(L, 30, 20, 16, 13)
    for k in range(arms):
        a = -70.0 + 140.0 * k / (arms - 1)
        out.append(Q(L, start_delay=0.4, shot_count=shots(450, every), interval=F(every), pause=1.2 if k == 0 else ONCE, aim_at_player=False, bullet=BLUE,
                     bullet_count=bar, parallel_spacing=11.0, base_angle=round(a, 2), angle_wave_amplitude=9.0, angle_wave_shots=18,
                     bullet_speed=N(L, 2.75)))
    head = out.pop(-arms)
    head["with_"] = out
    return head


def _feathers(L, frames, **kw):
    """紫の羽根の輪。遅く出て加速するので、内側は詰まり、外側は広がる"""
    n, every = p(L, 16, 24, 32, 36), p(L, 13, 8, 6, 5)
    return dict(start_delay=0.5, shot_count=shots(frames, every), interval=F(every), aim_at_player=False, bullet=VIOLET, bullet_count=n,
                spread_angle=360.0, rotate_per_shot=round(180.0 / n + 0.5, 3), reverse_every_shots=24, spawn_radius=52.0, bullet_speed=N(L, 2.1),
                motion=[S(0.95, N(L, 3.9), trans="linear")], **kw)


def peacock(L):
    """ザツザ 最終: 孔雀の羽。紫の羽根の輪が切れ目なく何重にも広がる。左右は紫の柱。ANOTHER が実機と同じ数"""
    beads = Q(L, start_delay=0.9, shot_count=shots(330, p(L, 34, 20, 15, 12)), interval=F(p(L, 34, 20, 15, 12)), pause=ONCE, aim_at_player=False,
              bullet=PINK, bullet_count=p(L, 7, 11, 13, 15), spread_angle=130.0, rotate_per_shot=4.0, reverse_every_shots=2, spawn_radius=52.0,
              bullet_speed=N(L, 2.4))
    return Q(L, pause=p(L, 2.4, 2.0, 1.8, 1.6), with_=[beads] + ([_pillars(L, 330, p(L, 1, 1, 2, 2))] if L else []), **_feathers(L, 360))


def peacock_rain(L):
    """ザツザ 発狂: 孔雀の羽に、桃と青の雨が重なる。実機でも3〜5倍の処理落ちがかかる、いちばん激しい場面。
    ゲージを使って道を焼く前提。休みの間に立て直す"""
    frames = 480
    e1, e2 = p(L, 12, 7, 5, 4), p(L, 24, 14, 10, 7)
    pink = Q(L, start_delay=0.8, shot_count=shots(frames, e1), interval=F(e1), pause=ONCE, aim_at_player=False, bullet=PINK,
             bullet_count=p(L, 2, 3, 4, 5), spread_angle=84.0, random_angle=14.0, random_speed_ratio=0.18, random_seed=21, spawn_radius=52.0,
             bullet_speed=N(L, 2.5))
    blue = Q(L, start_delay=1.0, shot_count=shots(frames, e2), interval=F(e2), pause=ONCE, aim_at_player=False, bullet=BLUE,
             bullet_count=p(L, 2, 3, 4, 4), spread_angle=80.0, random_angle=18.0, random_speed_ratio=0.2, random_seed=33, spawn_radius=52.0,
             bullet_speed=N(L, 2.2))
    return Q(L, pause=p(L, 3.0, 2.6, 2.3, 2.0), with_=[pink, blue] + ([_pillars(L, frames, 1)] if L else []), **_feathers(L, 510))


def block_sweep(L):
    """4面: 掃く針の塊。4列の針の塊が、片側から順に扇の形に並んでいき、進むほど長く伸びる。青で掃いたあと、桃が逆から掃く"""
    n, wide = p(L, 6, 8, 10, 11), p(L, 3, 3, 4, 4)
    e = p(L, 9, 7, 6, 5)
    turn = round(150.0 / (n - 1), 3)
    cyc = p(L, 210, 170, 150, 130)
    d = dict(shot_count=n, interval=F(e), pause=round((cyc - n * e) / 60.0, 3), aim_at_player=False, bullet_count=wide, parallel_spacing=11.0, spawn_radius=26.0,
             line_count=p(L, 4, 6, 7, 8), line_speed_ratio=0.07, bullet_speed=N(L, 2.4))
    pink = Q(L, start_delay=round(0.4 + cyc / 120.0, 3), bullet=PINK, base_angle=-75.0, rotate_per_shot=turn, **d)
    return Q(L, start_delay=0.4, bullet=BLUE, base_angle=75.0, rotate_per_shot=-turn, with_=[pink], **d)


def golden_fireballs(L):
    """ゴールデンディザスター 最後: 巨大な火の玉。2つ並んだ玉が左右へ揺れながら次々に落ち、桃の弧が間を埋める。玉の内側か外側かを早く決める。
    玉の絵はゲームに無いので、黒い大玉を3x3で固めて代用"""
    e = p(L, 90, 64, 54, 46)
    balls = [Q(L, start_delay=round(0.5 + j * 5 / 60.0, 3), shot_count=shots(600, e), interval=F(e), pause=0.9 if j == 0 else ONCE, aim_at_player=False, bullet="E_Black_Orb",
               bullet_count=3, parallel_spacing=20.0, angle_wave_amplitude=20.0, angle_wave_shots=5, bullet_speed=N(L, 2.6),
               muzzle_offsets=[(-75.0, 0.0), (75.0, 0.0)]) for j in range(3)]
    ev = p(L, 60, 40, 32, 26)
    pink = [Q(L, start_delay=0.9, shot_count=shots(560, ev), interval=F(ev), pause=ONCE, aim_at_player=False, bullet=PINK, bullet_count=p(L, 6, 8, 10, 11), spread_angle=80.0,
              base_angle=s * 30.0, rotate_per_shot=s * 9.0, reverse_every_shots=3, spawn_radius=36.0, bullet_speed=N(L, 2.0), muzzle_offsets=[(s * 60.0, 0.0)]) for s in (-1, 1)]
    head = balls[0]
    head["with_"] = balls[1:] + pink
    return head


def laser_curtain(L):
    """ザツザ 第4段階: 縦の光の幕。縦の光が端から順に下りて、自機のいる側だけを残して画面を埋める。下りる順を見て、残る列へ入る。
    実機は上下から来るレーザー。ここでは紫の弾の列で代用"""
    cols = p(L, 7, 9, 11, 13)
    xs = [round(-215.0 + 430.0 * i / (cols - 1), 1) for i in range(cols)]
    hold, step = p(L, 90, 100, 110, 120), p(L, 11, 9, 7, 6)
    out = []
    order = [i for i in range(cols) if i != cols // 3 and i != cols // 3 + 1]
    for r, i in enumerate(order):
        # 2回目は、残る列が左右反対になる
        for half, x in enumerate((xs[i], -xs[i])):
            out.append(dict(start_delay=round(0.4 + r * step / 60.0 + half * 4.2, 3), shot_count=shots(hold, 4), interval=F(4), aim_at_player=False, bullet=VIOLET,
                            bullet_speed=N(L, 6.0), muzzle_offsets=[(x, -60.0)]))
    bits = Q(L, start_delay=1.0, shot_count=shots(440, p(L, 40, 26, 20, 16)), interval=F(p(L, 40, 26, 20, 16)), pause=1.2, aim_at_player=True, bullet=PINK, bullet_count=3,
             spread_angle=20.0, bullet_speed=N(L, 2.4))
    bits["with_"] = [Q(L, pause=ONCE, **e) for e in out]
    return bits


ALL = [accel_ring, brick, brick_true, wedge, lattice, rope_arms, bar_ring, fan_bars, rope_curtain, arc_bars, carpet, bead_rings,
       spiral_net, brick_fan, needle_gate, column_rain, giant_block, needle_loops, string_fan, comb_sweep, ring_mines, pink_bricks,
       tentacles, gun_flower, serpents, serpent_arcs, iron_rain, twin_rings,
       barrels, side_walls, peacock, peacock_rain, block_sweep, golden_fireballs, laser_curtain]

if __name__ == "__main__":
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    for f in ALL:
        if only in f.__name__:
            hard = f(2)
            hard.update(easy=f(0), normal=f(1), another=f(3))
            print(write(OUT + "dfk_" + f.__name__ + ".tres", hard))
