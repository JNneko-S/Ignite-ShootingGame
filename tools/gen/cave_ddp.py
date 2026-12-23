"""初代・怒首領蜂風の弾幕(試作)。Run: python tools/gen/cave_ddp.py [名前の一部]
2周目の全ボスの動画(https://www.youtube.com/watch?v=wcsdADq6Q5k)を、1/60秒ずつ進めながら弾を1発ずつ自動で追いかけて測ったもの
(CAVE のデータではない)。攻撃ごとに2〜3秒の場面を1〜2回記録し、弾を撃った場所まで逆算して「撃った時刻と角度」の図にした。
測り方と記録は tools/research/。止まっているコマ(処理落ち)を除いているので、v はゲームの1コマで進む距離(240x320 の画面の px)。
ANOTHER が動画に合わせた値で、速さだけ 0.95 倍。やさしい難易度は、形を変えずに数・間隔・速さを落としている。
巨大な火の玉(5面)は、黒い大玉で代用している。
"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import S, write
from cave import BLUE, ONCE, OUT, Q, RED, F, p, shots
from cave_dfk import N, PINK, VIOLET

ORB = "E_Black_Orb"


def G(x, y=0):
    """240x320 の画面で測った、ボスの中心からの位置(px)を、ゲームの px に直す"""
    return (round(x * 1.867, 1), round(y * 1.867, 1))


def _join(L, items, pause=1.0):
    """items[0] を本体、残りを同時に撃つ弾幕にする"""
    head = dict(items[0], pause=pause)
    return Q(L, with_=[Q(L, **dict(e, pause=e.get("pause", ONCE))) for e in items[1:]], **head)


def B(T, d, n, i, **kw):
    """1周 T フレームの連射。d フレーム目から n 発を i フレームおきに撃つ。一緒に撃つ弾幕の T をそろえると、何周しても、ずれない
    (ゲームは、重ねた弾幕の Start Delay を毎周待つので、待ちも1周の長さに入れて数える)"""
    if T - d - n * i < 0:
        raise SystemExit("1周に入りきらない: T=%s d=%s n=%s i=%s" % (T, d, n, i))
    return dict(start_delay=F(d), shot_count=n, interval=F(i), pause=F(T - d - n * i), **kw)


def _sync(L, items):
    """1周の長さが同じ弾幕を重ねる。items[0] が本体。残りは休みを 0.4 秒長くして、処理落ちで先に撃ち終わっても、余分にもう1回撃たないようにする
    (本体が1周終わるたびに、みんな初めから撃ち直す)"""
    return Q(L, with_=[Q(L, **dict(x, pause=round(x["pause"] + 0.4, 4))) for x in items[1:]], **items[0])


def B2(T, d, n, i, **kw):
    """1周 T フレームのうちに2回(半周ずらして)撃つ。_sync に渡す2つ組を返す"""
    return [B(T, d, n, i, **kw), B(T, d + T // 2, n, i, **kw)]


def d1_stacked_arcs(L):
    """1面: 2段の弧。10度おき13発の弧が、速さを変えて2段いっぺんに出て、手前で段どうしが離れる。次の弧は少し遅い。合間に両脇から3連の散らし弾"""
    n, e = p(L, 7, 9, 11, 13), p(L, 190, 160, 142, 128)
    arc = dict(shot_count=shots(620, 2 * e), interval=F(2 * e), aim_at_player=True, bullet=RED, bullet_count=n, spread_angle=10.0 * (n - 1), line_count=2, spawn_radius=8.0)
    e2 = p(L, 120, 92, 78, 68)
    side = [dict(start_delay=round(0.9 + i * e2 / 120.0, 3), shot_count=shots(560, e2), interval=F(e2), aim_at_player=True, bullet=PINK, bullet_count=p(L, 2, 3, 3, 3),
                 spread_angle=12.0 * p(L, 1, 2, 2, 2), random_shot_angle=22.0, random_seed=3 + i, line_count=p(L, 2, 3, 3, 3), line_speed_ratio=0.3, bullet_speed=N(L, 1.6),
                 muzzle_offsets=[G(s * 40, 10)]) for i, s in enumerate((-1, 1))]
    return _join(L, [dict(arc, start_delay=0.5, line_speed_ratio=0.32, bullet_speed=N(L, 2.35)),
                     dict(arc, start_delay=round(0.5 + e / 60.0, 3), line_speed_ratio=0.39, bullet_speed=N(L, 1.87))] + side)


def d1_twisted_ring(L):
    """1面: ねじれる輪。同じ大きさの輪が2枚、違う速さで落ち、中央へ寄りながらつぶれて重なる。1枚目をやりすごし、2枚目は内側に入って一緒に下がる"""
    n = p(L, 20, 30, 38, 44)
    e = p(L, 180, 142, 124, 110)
    pts = [(82.0 * math.cos(2 * math.pi * (i + 0.5) / n), 56.0 * math.sin(2 * math.pi * (i + 0.5) / n)) for i in range(n)]
    out = []
    for q in range(8):  # 横の位置ごとに8つに分け、外側ほど内向きに撃つ
        lo = -82.0 + 20.5 * q
        g = [pt for pt in pts if lo <= pt[0] < lo + 20.5 or (q == 7 and pt[0] >= lo + 20.5)]
        if g:
            out.append(dict(start_delay=0.5, shot_count=shots(620, e), interval=F(e), aim_at_player=False, bullet=RED, base_angle=round(0.2 * (lo + 10.25), 1), bullet_speed=N(L, 1.6),
                            line_count=2, line_speed_ratio=0.47, muzzle_offsets=[G(x, y + 14.0) for x, y in g]))
    needles = dict(start_delay=0.9, shot_count=shots(560, p(L, 34, 20, 16, 13)), interval=F(p(L, 34, 20, 16, 13)), aim_at_player=False, bullet=BLUE, bullet_speed=N(L, 4.0),
                   muzzle_offsets=p(L, [G(-88), G(88)], *[[G(-88), G(-30), G(30), G(88)]] * 3))
    return _join(L, out + [needles])


def d2_needle_storm(L):
    """2面 最後: 青針の嵐。砲から、下向きの広い扇に、ゆっくり長い針を休みなくばらまく。速さは見た目ほど出ていないので、薄い所を選んで小さく動き続ける"""
    e = p(L, 8, 6, 5, 4)
    return _join(L, [dict(start_delay=0.5, shot_count=shots(540, e), interval=F(e), aim_at_player=False, bullet=BLUE, bullet_count=p(L, 2, 3, 4, 4), spread_angle=95.0,
                          angle_wave_amplitude=12.0, angle_wave_shots=int(210 / e), random_angle=20.0, random_speed_ratio=0.3, random_seed=7,
                          bullet_speed=N(L, 2.2), muzzle_offsets=[G(15)])], 1.2)


def d2_columns(L):
    """2面: 伸びる柱。50度おき3方向の青い柱と、自機狙いの桃の柱がいっせいに出る。先頭は後ろの2倍速いので、縦に長くほどける。約3秒に1回"""
    e, k = p(L, 230, 200, 184, 170), p(L, 4, 6, 7, 7)
    d = dict(start_delay=0.5, shot_count=shots(600, e), interval=F(e), bullet_count=2, parallel_spacing=13.0, line_count=k, line_speed_ratio=round(0.9 / (k - 1), 3))
    blue = [dict(d, start_delay=0.7, aim_at_player=False, bullet=BLUE, bullet_speed=N(L, 1.5), base_angle=a, muzzle_offsets=[G(0, -10)]) for a in p(L, (0.0,), (-50.0, 50.0), (-50.0, 0.0, 50.0), (-50.0, 0.0, 50.0))]
    pink = dict(d, aim_at_player=True, bullet=RED, bullet_speed=N(L, 1.6))
    fan = [dict(start_delay=0.5, shot_count=shots(600, e), interval=F(e), aim_at_player=True, bullet=PINK, bullet_count=p(L, 2, 4, 5, 5), spread_angle=10.0 * p(L, 1, 3, 4, 4),
                base_angle=s * 28.0, line_count=2, line_speed_ratio=0.37, bullet_speed=N(L, 1.9)) for s in p(L, (1,), (1,), (1,), (-1, 1))]
    return _join(L, [pink] + fan + blue)


def d3_paired_ring(L):
    """3面: 逆回りの2本の渦。速い弾と遅い弾の2発1組が、右回りと左回りの2本の腕になって交差する。重なる正面を避け、腕が離れた間へ。桃は自機狙いの列"""
    e = p(L, 7, 6, 5, 4)
    arms = [dict(start_delay=0.5, shot_count=shots(660, e), interval=F(e), aim_at_player=False, bullet=BLUE, base_angle=s * 95.0, rotate_per_shot=round(-s * 1.8 * e, 2),
                 reverse_every_shots=int(105 / e), line_count=2, line_speed_ratio=0.29, spawn_radius=8.0, bullet_speed=N(L, 2.4)) for s in (-1, 1)]
    red = dict(start_delay=1.0, shot_count=p(L, 4, 6, 8, 8), interval=F(7), pause=F(p(L, 80, 46, 34, 26)), aim_at_player=True, aim_once_per_burst=True, bullet=PINK,
               bullet_count=2, parallel_spacing=16.0, bullet_speed=N(L, 1.9))
    return _join(L, arms + [red])


def d3_side_spray(L):
    """3面: 両翼の桃吹雪。左右の翼が交互に、約30フレームで180度を振り抜いて3段の弾をばらまく。中央からは18度おきの青い輪が重なる"""
    k, T = p(L, 7, 9, 10, 11), p(L, 160, 110, 86, 72)
    e, n = p(L, 40, 25, 20, 17), p(L, 12, 16, 18, 20)
    arms = [B(T, 2 + (s > 0) * T // 2, k, 3, aim_at_player=False, bullet=PINK, base_angle=s * 90.0, rotate_per_shot=round(-s * 180.0 / (k - 1), 2),
              line_count=p(L, 1, 2, 2, 3), line_speed_ratio=p(L, 0.29, 0.29, 0.29, 0.16), bullet_speed=N(L, 2.35), muzzle_offsets=[G(s * 71, 14)]) for s in (-1, 1)]
    blue = dict(start_delay=0.5, shot_count=shots(600, e), interval=F(e), aim_at_player=False, bullet=BLUE, bullet_count=n, spread_angle=360.0, random_shot_angle=9.0, random_seed=5,
                spawn_radius=12.0, bullet_speed=N(L, 2.35))
    return _join(L, [blue] + arms)


def d4_two_color_rings(L):
    """4面: 青と赤の交互の輪。16度おきの赤い輪が速さ2種で重なって出て、9フレーム後に9度おきの速い青い輪が追い越す。約33フレームおき。重なる高さでは横に動かない"""
    n, m, e = p(L, 12, 17, 20, 23), p(L, 18, 28, 34, 40), p(L, 60, 44, 38, 34)
    red = dict(start_delay=0.5, shot_count=shots(620, e), interval=F(e), aim_at_player=False, bullet=RED, bullet_count=n, spread_angle=360.0, line_count=p(L, 1, 2, 2, 2),
               line_speed_ratio=0.28, spawn_radius=10.0, bullet_speed=N(L, 2.7))
    blue = dict(red, start_delay=round(0.5 + 9 / 60.0, 3), bullet=BLUE, bullet_count=m, line_count=1, base_angle=round(90.0 / m, 3), bullet_speed=N(L, 3.7))
    return _join(L, [red, blue])


def d4_ray_fan(L):
    """4面: 数珠の放射。6発つながった棒が、11度おきに13本、扇形にいっせいに伸びる。左右の砲が交互に撃つ。棒と棒の間に、撃たれる前から立っておく"""
    n, e = p(L, 7, 9, 11, 13), p(L, 84, 60, 50, 44)
    return _join(L, [dict(start_delay=round(0.5 + i * e / 60.0, 3), shot_count=shots(620, 2 * e), interval=F(2 * e), aim_at_player=False, bullet=RED, bullet_count=n, spread_angle=10.9 * (n - 1),
                          base_angle=-s * 20.0, line_count=p(L, 4, 5, 6, 6), line_speed_ratio=0.118, spawn_radius=14.0, bullet_speed=N(L, 2.75), muzzle_offsets=[G(s * 50, 10)])
                     for i, s in enumerate((-1, 1))])


def d5_triple_rain(L):
    """5面: 三重の雨。左右の砲が、遅い弾の粗い扇(22度おき)と速い弾の細かい扇(11度おき)を交互に撃つ。途中から中央の青針の扇が重なる。桃の遅い列を道の壁とみて動く"""
    T, k, e = p(L, 220, 180, 162, 150), p(L, 5, 6, 7, 7), p(L, 24, 18, 15, 13)
    d = dict(aim_at_player=False, bullet=RED, base_angle=0.0, muzzle_offsets=[G(-56), G(56)])
    slow = B(T, 28, k, e, bullet_count=p(L, 3, 4, 4, 4), spread_angle=67.0, bullet_speed=N(L, 1.6), **d)
    fast = B(T, 28 + e // 2, k, e, bullet_count=p(L, 3, 5, 6, 7), spread_angle=68.0, bullet_speed=N(L, 2.4), **d)
    needles = B(T, 64, p(L, 6, 9, 12, 14), 6, aim_at_player=False, bullet=VIOLET, bullet_count=p(L, 3, 5, 6, 7),
                spread_angle=90.0, angle_wave_amplitude=7.0, angle_wave_shots=5, random_speed_ratio=0.08, random_seed=6, spawn_radius=8.0, bullet_speed=N(L, 3.4))
    return _sync(L, [slow, fast, needles])


def d5_fireballs(L):
    """5面: 巨大な火の玉。左右の列が道をせばめ、中央へ自機狙いの玉がゆっくり落ちる。玉は大きいので、早く横へ回る。実機の玉は、これよりずっと大きい"""
    e = p(L, 56, 48, 43, 40)
    walls = [dict(start_delay=0.5, shot_count=shots(600, e), interval=F(e), aim_at_player=False, bullet=ORB, bullet_count=3, parallel_spacing=30.0, line_count=2, line_speed_ratio=0.1,
                  bullet_speed=N(L, 2.2), muzzle_offsets=[G(s * 106, -20)]) for s in (-1, 1)]
    e2 = p(L, 110, 84, 74, 66)
    big = dict(start_delay=0.8, shot_count=shots(560, e2), interval=F(e2), aim_at_player=True, bullet=ORB, bullet_count=p(L, 2, 3, 4, 4), parallel_spacing=28.0,
               line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.12, bullet_speed=N(L, 2.1))
    return _join(L, walls + [big])


def d6_violet_curtain(L):
    """6面: 紫のはさみ。左右の砲がまっすぐな弾の列で自機を狙い続け、その左右70度から2本の腕が、約1秒かけて列に向かって閉じる。閉じきる前に列をまたぐか、腕の外へ出る。そのあと40フレームほど休む"""
    T, e = p(L, 160, 128, 114, 102), p(L, 8, 6, 5, 4)
    n = 62 // e
    out = []
    for i, s in enumerate((-1, 1)):
        d = dict(aim_at_player=True, aim_once_per_burst=True, bullet=VIOLET, bullet_speed=N(L, 3.0), muzzle_offsets=[G(s * 71, -20)])
        out.append(B(T, 4 + 3 * i, n, e, **d))
        for q in p(L, (s,), (-1, 1), (-1, 1), (-1, 1)):
            out.append(B(T, 4 + 3 * i, n, e, base_angle=q * 70.0, rotate_per_shot=round(-q * 68.0 / n, 2), **d))
    return _sync(L, out)


def d6_curling_ropes(L):
    """6面: 巻き鎖。2段の桃の鎖が、約30フレームで200度を巻きながら、左右から交互に出る。もう片方からは自機狙いの青い塊。鎖の外側へ回りこむ"""
    turn, T = p(L, 13, 16, 18, 19), p(L, 150, 112, 94, 82)
    ropes = [B(T, 2 + i * T // 2, turn, 2, aim_at_player=False, bullet=RED, base_angle=-90.0, rotate_per_shot=round(200.0 / turn, 2), line_count=2, line_speed_ratio=0.23,
               bullet_speed=N(L, 3.0), muzzle_offsets=[G(s * 25, 10)]) for i, s in enumerate((-1, 1))]
    e = p(L, 90, 60, 48, 40)
    head = dict(start_delay=0.7, shot_count=shots(600, e), interval=F(e), aim_at_player=True, bullet=BLUE,
                bullet_count=p(L, 2, 3, 3, 3), parallel_spacing=18.0, line_count=p(L, 2, 3, 3, 3), line_speed_ratio=0.1, random_angle=8.0, random_seed=6,
                bullet_speed=N(L, 2.1), muzzle_offsets=[G(48, 6)])
    return _join(L, [head] + ropes)


def d6_blue_garland(L):
    """6面: 青い花飾り。両腕から、17度おき7発の短い弧が速さ2種で重なって出て、左右交互に画面を埋める。弧と弧の切れ目を渡っていく"""
    e, n = p(L, 46, 34, 29, 25), p(L, 5, 6, 7, 7)
    arms = [dict(start_delay=round(0.5 + (s > 0) * e / 120.0, 3), shot_count=shots(600, e), interval=F(e), aim_at_player=False, bullet=BLUE, bullet_count=n,
                 spread_angle=17.0 * (n - 1), angle_wave_amplitude=s * 9.0, angle_wave_shots=5, line_count=2, line_speed_ratio=0.34, spawn_radius=10.0,
                 bullet_speed=N(L, 2.25), muzzle_offsets=[G(s * 38)]) for s in (-1, 1)]
    return _join(L, arms)


def d6_square_swirl(L):
    """6面: 双子の渦。左右の砲から、紫の細かい弾が2列に並んだ縄になって逆向きに巻き、真ん中でほどけて混ざる。撃つのは一瞬なので、混ざる前に外側へ"""
    T, n = p(L, 140, 112, 98, 88), p(L, 12, 16, 18, 20)
    sw = [B(T, 14, n, 2, aim_at_player=False, bullet=VIOLET, bullet_count=p(L, 1, 2, 2, 2), spread_angle=360.0, base_angle=s * 100.0, rotate_per_shot=-s * 9.0,
            line_count=2, line_speed_ratio=0.13, spawn_radius=8.0, bullet_speed=N(L, 2.45), muzzle_offsets=[G(s * 66, 5)]) for s in (-1, 1)]
    return _sync(L, sw)


def d6_needle_web(L):
    """6面 発狂: 赤い針の網。頭から左右3本ずつの針の列が、真下のすぐ脇から真横近くまで、一定の速さで首を振って往復する。3本は3分の1周ずつずれるので、網の目が動き続ける。
    真下の細い道だけは、ずっと空いている。その道へ青い線が自機を狙うので、上の方で小さくかわす"""
    ropes, e, gap = p(L, 1, 2, 3, 3), p(L, 6, 5, 4, 4), p(L, 9.0, 7.0, 6.0, 5.0)
    k = 36                                           # 1往復の発数(18段で行って戻る)
    amp = (84.0 - gap) / 2.0
    out = []
    for i in range(ropes):
        lag = k * i // ropes
        for s in (-1, 1):
            out.append(dict(start_delay=round(0.5 + lag * e / 60.0, 3), shot_count=3 * k + 1 - lag, interval=F(e), aim_at_player=False, bullet=RED, base_angle=s * (gap + amp),
                            angle_wave_amplitude=s * amp, angle_wave_step=round(amp / 9.0, 4), angle_wave_shots=k, bullet_speed=N(L, 4.9)))
    blue = dict(start_delay=1.6, shot_count=p(L, 4, 6, 7, 8), interval=F(3), pause=F(p(L, 110, 74, 58, 48)), aim_at_player=True, aim_once_per_burst=True, bullet=BLUE,
                bullet_speed=N(L, 5.2), muzzle_offsets=[G(-30, 22), G(30, 22)])
    return _join(L, out + [blue], 0.8)


def d7_wing_chains(L):
    """最終鬼畜兵器: 羽の鎖。羽の砲が、1発ごとに速さの違う6発の扇を、真下から横へ約75フレームかけて振るので、曲がった鎖が6本並ぶ。左右の羽が1回ずつ撃つと、奥の2門の渦(2方向と4方向)に替わる"""
    k, h, n = p(L, 6, 8, 9, 10), p(L, 96, 86, 82, 78), p(L, 4, 5, 6, 6)
    e, e2 = p(L, 10, 8, 8, 7), p(L, 13, 9, 8, 7)
    m = p(L, 9, 14, 17, 20)
    T = 2 * h + 20 + m * e2 + p(L, 70, 50, 36, 26)
    chains = [B(T, 4 + (s > 0) * h, k, e, aim_at_player=False, bullet=RED, bullet_count=n, spread_angle=s * 45.0, spiral_speed_ratio=0.9, base_angle=s * 6.0,
                rotate_per_shot=round(s * 95.0 / k, 2), bullet_speed=N(L, 1.45), muzzle_offsets=[G(s * 92, 6)]) for s in (-1, 1)]
    swirl = [B(T, 2 * h + 16, m, e2, aim_at_player=False, bullet=PINK, bullet_count=w, spread_angle=360.0,
               rotate_per_shot=round(-s * 1.3 * e2, 2), bullet_speed=N(L, v), muzzle_offsets=[G(s * 60, 10)]) for s, w, v in ((-1, 2, 2.1), (1, p(L, 2, 3, 4, 4), 1.6))]
    return _sync(L, chains + swirl)


def d8_washer(L):
    """火蜂1: 三種混合。桃の丸、青針、青い大粒を同時に全方向へ撒き続ける。火蜂の代名詞。速さはどれも3前後でそろっている。止まらず、小さく横へ流れて抜ける"""
    e, e1 = p(L, 24, 14, 11, 9), p(L, 41, 24, 19, 15)
    pink = dict(start_delay=0.5, shot_count=shots(540, e), interval=F(e), aim_at_player=False, bullet=RED, bullet_count=p(L, 10, 15, 18, 20), spread_angle=360.0,
                random_shot_angle=12.0, random_speed_ratio=0.1, random_seed=5, spawn_radius=16.0, bullet_speed=N(L, 2.9))
    needles = dict(start_delay=0.7, shot_count=shots(520, e1), interval=F(e1), aim_at_player=False, bullet=VIOLET, bullet_count=p(L, 9, 13, 16, 18),
                   spread_angle=200.0, random_shot_angle=8.0, random_seed=15, spawn_radius=16.0, bullet_speed=N(L, 3.6))
    e2 = p(L, 11, 8, 7, 6)
    blue = dict(start_delay=0.5, shot_count=shots(540, e2), interval=F(e2), aim_at_player=False, bullet=BLUE, bullet_count=p(L, 2, 3, 3, 3),
                spread_angle=360.0, rotate_per_shot=11.0, spawn_radius=16.0, bullet_speed=N(L, 3.2))
    return _join(L, [pink, needles, blue], 1.3)


def d8_mist(L):
    """火蜂2: 青い霧。画面の上の中央から、細かい青弾が左右へ厚く、真下へ薄く湧き、とても遅い霧になってたまっていく。薄い所を先に見つけて移る"""
    e = p(L, 14, 11, 9, 8)
    n = p(L, 2, 3, 3, 3)
    src = [dict(start_delay=0.5, shot_count=shots(600, e), interval=F(e), aim_at_player=False, bullet=BLUE, bullet_count=n, spread_angle=20.0 * (n - 1), base_angle=s * 46.0,
                random_angle=9.0, random_speed_ratio=0.2, random_seed=20 + s, bullet_speed=N(L, 1.4), muzzle_offsets=[G(0, -24)]) for s in (-1, 1)]
    mid = dict(src[0], start_delay=0.6, bullet_count=1, spread_angle=0.0, base_angle=0.0, random_angle=22.0, random_seed=9)
    return _join(L, src + [mid], 1.6)


def d8_swags(L):
    """火蜂3: 垂れ幕。12度おきの桃の弧が、まん中の遅い弧、左へ傾いた速い弧、右へ傾いた速い弧の順に続き、U字の幕が何枚も重なって垂れる。傾いた弧の切れ目へ動く"""
    e, n, m = p(L, 32, 23, 20, 18), p(L, 9, 12, 14, 15), p(L, 6, 7, 8, 9)
    d = dict(aim_at_player=False, bullet=RED, spawn_radius=8.0)
    mid = dict(d, start_delay=0.5, shot_count=shots(620, e), interval=F(e), bullet_count=n, spread_angle=12.0 * (n - 1), angle_wave_amplitude=7.0, angle_wave_shots=5, bullet_speed=N(L, 1.77))
    side = [dict(d, start_delay=round(0.5 + (8 + i * e) / 60.0, 3), shot_count=shots(600, 2 * e), interval=F(2 * e), bullet_count=m, spread_angle=12.0 * (m - 1), base_angle=s * 57.0,
                 bullet_speed=N(L, 2.2)) for i, s in enumerate((1, -1))]
    return _join(L, [mid] + side)


def d8_violet_arms(L):
    """火蜂4: 紫の腕。36度おき10本の紫の腕が、約2秒かけて左右へ大きくしなり、一周はしない。腕と腕の間に入り、揺れに合わせて往復する。細かい弾が間を乱す"""
    ways, e = p(L, 6, 8, 9, 10), p(L, 8, 7, 6, 5)
    arms = dict(start_delay=0.5, shot_count=shots(660, e), interval=F(e), aim_at_player=False, bullet=VIOLET, bullet_count=ways, spread_angle=360.0,
                angle_wave_amplitude=16.0, angle_wave_shots=int(120 / e), spawn_radius=12.0, bullet_speed=N(L, 2.55))
    bits = dict(start_delay=1.2, shot_count=4, interval=F(4), pause=F(p(L, 90, 56, 44, 36)), aim_at_player=True, aim_once_per_burst=True, bullet=BLUE,
                bullet_count=p(L, 1, 2, 2, 3), spread_angle=16.0, bullet_speed=N(L, 2.0))
    return _join(L, [arms, bits])


def d8_final_petals(L):
    """火蜂 最終段階: 花びらの輪。初めに7度おきの細かい花びらの扇が自機へ8枚開き、続けて12度おきの輪が約7フレームおきに回りながら開き続ける。イグナイトで道を焼く前提"""
    n, e = p(L, 14, 20, 26, 30), p(L, 15, 10, 8, 7)
    turn, m = p(L, 5, 6, 7, 8), p(L, 7, 10, 12, 14)
    ring = dict(shot_count=shots(400, e), interval=F(e), aim_at_player=False, bullet=PINK, bullet_count=n, spread_angle=360.0, rotate_per_shot=round(360.0 / n * 0.22, 3),
                reverse_every_shots=20, spawn_radius=20.0, bullet_speed=N(L, 3.2))
    open_fan = dict(start_delay=0.4, shot_count=turn, interval=F(e), aim_at_player=True, aim_once_per_burst=True, bullet=PINK, bullet_count=m, spread_angle=7.4 * (m - 1), spawn_radius=20.0,
                    rotate_per_shot=3.7, reverse_every_shots=1, bullet_speed=N(L, 3.2))
    return _join(L, [dict(ring, start_delay=round(0.4 + turn * e / 60.0, 3)), open_fan], p(L, 2.4, 2.2, 2.0, 1.8))


ALL = [d1_stacked_arcs, d1_twisted_ring, d2_needle_storm, d2_columns, d3_paired_ring, d3_side_spray, d4_two_color_rings, d4_ray_fan, d5_triple_rain,
       d5_fireballs, d6_violet_curtain, d6_curling_ropes, d6_blue_garland, d6_square_swirl, d6_needle_web, d7_wing_chains, d8_washer, d8_mist,
       d8_swags, d8_violet_arms, d8_final_petals]


def check(name, d):
    """ゲームは、発射の間隔をフレーム単位に切り上げる。端数があるとプレビューとずれるので知らせる"""
    f = d.get("interval", 0.1) * 60.0 + 0.12 # F() は、切り上げでちょうどになるように 0.12 フレーム短くしてある
    if abs(f - round(f)) > 0.02:
        print("間隔に端数:", name, round(f, 2))
    for x in d.get("with_") or []:
        check(name, x)


def write_all(funcs, prefix, only=""):
    for f in funcs:
        if only in f.__name__:
            for L in range(4):
                check(f.__name__, f(L))
            hard = f(2)
            hard.update(easy=f(0), normal=f(1), another=f(3))
            print(write(OUT + prefix + f.__name__ + ".tres", hard))


if __name__ == "__main__":
    write_all(ALL, "ddp_", sys.argv[1] if len(sys.argv) > 1 else "")
