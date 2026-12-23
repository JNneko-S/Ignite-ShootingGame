"""ケツイ風の弾幕(試作)。Run: python tools/gen/cave_ketsui.py [名前の一部]
裏2周目の全ボスの動画(https://www.youtube.com/watch?v=vJRNFwDHPWk)を、1/60秒ずつ進めながら弾を1発ずつ自動で追いかけて測ったもの
(CAVE のデータではない)。攻撃ごとに2〜3秒の場面を2回ずつ記録し、弾を撃った場所まで逆算して「撃った時刻と角度」の図にした。
測り方と記録は tools/research/。止まっているコマ(処理落ち)を除いているので、v はゲームの1コマで進む距離(240x320 の画面の px)。
ANOTHER が動画に合わせた値で、速さだけ 0.95 倍。やさしい難易度は、形を変えずに数・間隔・速さを落としている。
動く子機から撃つ攻撃(4面の舞い落ちる子機など)は、決まった砲口か、割れる弾で近づけている。
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import S
from cave import BLUE, ONCE, Q, RED, F, p, shots
from cave_dfk import N, PINK, VIOLET
from cave_ddp import B, B2, G, _join, _sync, write_all


def k1_oval_rings(L):
    """1面: 青い輪と赤い針。20度ごとに3発ずつまとまった青い輪が3枚続けて広がり、赤い針の束が自機を狙う。まとまりの切れ目へ、針を横へ引いてから抜ける"""
    T = p(L, 132, 108, 94, 84)
    ring = B(T, 8, p(L, 2, 3, 3, 3), p(L, 36, 28, 24, 22), aim_at_player=False, bullet=BLUE, bullet_count=18, spread_angle=360.0, rotate_per_shot=7.0, spawn_radius=20.0, bullet_speed=N(L, 3.05))
    red = B2(T, 4, p(L, 2, 4, 5, 6), 6, aim_at_player=True, aim_once_per_burst=True, bullet=RED, bullet_speed=N(L, 3.9), muzzle_offsets=[G(-32, 5), G(32, 5)])
    side = [dict(ring, base_angle=o) for o in p(L, (), (6.5,), (6.5, -4.5), (6.5, -4.5))]
    return _sync(L, [ring] + side + red)


def k1_clusters(L):
    """1面 最後: 四つ葉の群れ。2x2の青い塊が四方へ飛び散り、赤い5方向の束が4連で自機を狙う。赤が来る向きを見て、青の間へ逃げる"""
    ways, e = p(L, 6, 8, 9, 10), p(L, 40, 27, 22, 19)
    blue = dict(start_delay=0.5, shot_count=shots(600, e), interval=F(e), aim_at_player=False, bullet=BLUE, bullet_count=ways, spread_angle=360.0, random_shot_angle=20.0,
                random_seed=4, spawn_radius=22.0, line_count=2, line_speed_ratio=0.09, bullet_speed=N(L, 2.65))
    red = dict(start_delay=1.2, shot_count=p(L, 3, 4, 4, 4), interval=F(4), pause=F(p(L, 110, 76, 62, 52)), aim_at_player=True, aim_once_per_burst=True, bullet=RED,
               bullet_count=p(L, 3, 5, 5, 5), spread_angle=8.7 * p(L, 2, 4, 4, 4), bullet_speed=N(L, 3.0))
    return _join(L, [dict(blue, base_angle=-2.2), dict(blue, base_angle=2.2), red])


def k2_net(L):
    """2面: 針の網。左右それぞれ、外の砲が真下と外側28度へ、内の砲が内側36度へ、2本1組の速い針を流し続ける。交差した組の間がひし形のすき間になり、全体がゆっくり揺れる"""
    e = p(L, 8, 6, 5, 4)
    base = dict(start_delay=0.5, shot_count=shots(620, e), interval=F(e), aim_at_player=False, bullet=BLUE, angle_wave_amplitude=6.0, angle_wave_shots=100 // e, bullet_speed=N(L, 5.4))
    nets = []
    for o in p(L, (0.0,), (-4.5, 4.5), (-4.5, 4.5), (-4.5, 4.5)):
        for s in (1, -1):
            nets.append(dict(base, bullet_count=2, spread_angle=28.0, base_angle=-14.0 * s + o, muzzle_offsets=[G(s * 90)]))
            nets.append(dict(base, base_angle=36.0 * s + o, muzzle_offsets=[G(s * 68)]))
    red = dict(start_delay=1.0, shot_count=2, interval=F(8), pause=F(p(L, 90, 50, 30, 20)), aim_at_player=True, aim_once_per_burst=True, bullet=RED, bullet_speed=N(L, 2.8))
    return _join(L, nets + [red])


def k2_slant_rain(L):
    """2面: 斜めの赤い雨。左右の砲が交互に、12度おきの赤い大玉の扇を、反対側の下へ向けて8枚続けて流す。列は斜めにまっすぐ並ぶので、列に沿って歩く"""
    T, n, k = p(L, 190, 140, 116, 100), p(L, 4, 5, 6, 7), p(L, 5, 7, 8, 8)
    fan = [B(T, 2 + (s < 0) * T // 2, k, 6, aim_at_player=False, bullet=RED, bullet_count=n, spread_angle=12.0 * (n - 1), base_angle=s * 52.0, rotate_per_shot=-s * 1.5,
             spawn_radius=8.0, bullet_speed=N(L, 3.0), muzzle_offsets=[G(s * 45)]) for s in (1, -1)]
    blue = B2(T, 20, 1, 6, aim_at_player=True, bullet=BLUE, bullet_count=p(L, 1, 2, 2, 3), spread_angle=24.0, line_count=p(L, 1, 2, 3, 3), line_speed_ratio=0.45, bullet_speed=N(L, 1.9))
    return _sync(L, fan + blue)


def k3_chains_blocks(L):
    """3面: 青い鎖と赤い三つ組。左右の砲から22度開いた2本ずつの青い鎖が、ゆっくり波打ちながら下りて道を作る。その中へ赤い3x3の塊が3つ並んで落ちる"""
    e = p(L, 8, 6, 5, 4)
    ch = [dict(start_delay=0.5, shot_count=shots(640, e), interval=F(e), aim_at_player=False, bullet=BLUE, bullet_count=2, spread_angle=22.0, base_angle=2.0,
               angle_wave_amplitude=s * p(L, 6.0, 8.0, 9.0, 9.0), angle_wave_shots=100 // e, bullet_speed=N(L, 3.9), muzzle_offsets=[G(s * 72)]) for s in (-1, 1)]
    red = [dict(start_delay=0.5, shot_count=3, interval=F(5), pause=F(p(L, 110, 76, 58, 46)), aim_at_player=True, aim_once_per_burst=True, bullet=RED, bullet_count=3, parallel_spacing=20.0,
                base_angle=w, bullet_speed=N(L, 2.7)) for w in p(L, (0.0,), (-16.0, 16.0), (-24.0, 0.0, 24.0), (-24.0, 0.0, 24.0))]
    return _join(L, ch + red)


def k3_lane_arcs(L):
    """3面: 赤い車線と青い帯。4本の赤い線が真下へ流れて車線を作り、左右の砲が同時に、3列の青い針の帯で自機を狙う。撃つ間は狙いを変えず、後の弾ほど速い。帯が出た瞬間に隣の車線へ移る"""
    T, k = p(L, 118, 82, 62, 48), p(L, 6, 8, 10, 12)
    band = B(T, 2, k, 3, aim_at_player=True, aim_once_per_burst=True, bullet=BLUE, bullet_count=p(L, 1, 2, 3, 3), spread_angle=p(L, 0.0, 6.0, 11.0, 11.0),
             bullet_speed=N(L, 3.6), launch_speed_step=round(0.45 / k, 4), muzzle_offsets=[G(-56, -10), G(56, -10)])
    lane = B2(T, 2, p(L, 6, 6, 6, 5), p(L, 7, 5, 4, 4), aim_at_player=False, bullet=RED, bullet_speed=N(L, 4.2),
              muzzle_offsets=p(L, [G(-98), G(98)], [G(-98), G(-24), G(24), G(98)], [G(-98), G(-24), G(24), G(98)], [G(-98), G(-24), G(24), G(98)]))
    return _sync(L, [band] + lane)


def k3_core_burst(L):
    """3面 最後: 2色の大輪。18度おきの青い輪が約8フレームおきに6枚開き、その間から赤い輪が加速しながら追い越していく。そのあと20フレームほど休む。休みの間に、次の列の間へ移る"""
    n, e, k = p(L, 12, 16, 18, 20), p(L, 16, 12, 9, 8), p(L, 4, 5, 6, 6)
    T = 4 + k * e + p(L, 46, 32, 26, 20)
    blue = B(T, 2, k, e, aim_at_player=False, bullet=BLUE, bullet_count=n, spread_angle=360.0, rotate_per_shot=-1.4, spawn_radius=26.0, bullet_speed=N(L, 3.25))
    red = B(T, 2 + e // 2, k - 1, e, aim_at_player=False, bullet=RED, bullet_count=n, spread_angle=360.0, base_angle=round(180.0 / n, 3), rotate_per_shot=-1.4, spawn_radius=26.0,
            bullet_speed=N(L, 3.7), motion=[S(0.75, N(L, 5.5), trans="linear")])
    return _sync(L, [blue, red])


def k4_whips(L):
    """4面中: 赤いむち。左右の砲が交互に、約28フレームで210度を一気に振り抜く。大玉がすき間なく連なった太いむちになり、後の弾ほど速いので先が伸びて追ってくる"""
    T, k = p(L, 130, 96, 78, 68), p(L, 12, 14, 14, 14)
    w = [B(T, 2 + (s > 0) * T // 2, k, 2, aim_at_player=False, bullet=RED, bullet_count=p(L, 1, 2, 2, 3), spread_angle=p(L, 0.0, 7.5, 7.5, 10.0), base_angle=s * 105.0, rotate_per_shot=round(-s * 210.0 / k, 2),
           bullet_speed=N(L, 2.5), launch_speed_step=round(0.5 / k, 4), muzzle_offsets=[G(s * 42)]) for s in (-1, 1)]
    return _sync(L, w)


def k4_claws(L):
    """4面中: 青い爪。左右の腕から、かぎ爪のように曲がった青い塊が何重にも落ちる。中央の針を細かく避けながら、爪の内側に残る"""
    n, e = p(L, 6, 8, 9, 10), p(L, 60, 40, 33, 28)
    claw = [dict(start_delay=round(0.5 + (s > 0) * e / 120.0, 3), shot_count=shots(600, e), interval=F(e), aim_at_player=False, bullet=BLUE, bullet_count=n, spread_angle=80.0,
                 base_angle=-s * 14.0, random_shot_angle=10.0, random_seed=3 + s, spawn_radius=36.0, line_count=p(L, 1, 2, 2, 2), line_speed_ratio=0.18, bullet_speed=N(L, 2.8),
                 muzzle_offsets=[G(s * 62, -5)]) for s in (-1, 1)]
    needle = dict(start_delay=1.0, shot_count=3, interval=F(5), pause=F(p(L, 60, 36, 28, 24)), aim_at_player=True, aim_once_per_burst=True, bullet=BLUE, bullet_count=3,
                  parallel_spacing=12.0, bullet_speed=N(L, 3.8))
    return _join(L, claw + [needle])


def k4_shotgun(L):
    """4面中 最後: 赤い散弾塊。まず青い大きな弧が横まで開き、すぐ後に2門の砲が、3x3の針の塊を17度おきに5方向へいっせいに飛ばす。約2秒に1回と間は長いが、塊は速い"""
    ways, T = p(L, 3, 4, 5, 5), p(L, 210, 175, 150, 130)
    s0 = B(T, 36, 1, 4, aim_at_player=True, bullet=RED, bullet_count=3, parallel_spacing=11.0, line_count=3, line_speed_ratio=0.14, bullet_speed=N(L, 3.8), muzzle_offsets=[G(-22, 4), G(22, 4)])
    items = [dict(s0, base_angle=round((i - (ways - 1) / 2) * 17.2, 2)) for i in range(ways)]
    n = p(L, 17, 25, 31, 37)
    arc = B(T, 28, p(L, 1, 2, 2, 2), 9, aim_at_player=False, bullet=BLUE, bullet_count=n, spread_angle=220.0, spawn_radius=36.0, bullet_speed=N(L, 2.85))
    return _sync(L, items + [arc])


def k4_falling_leaves(L):
    """4面: 舞い落ちる子機。落ちてきた玉がはじけ、真下と真横だけへ針の列を残す。斜めには飛ばないので、縦と横の列の間のマス目に立つ。
    実機では、子機が落ちながら針を撒き続ける"""
    cross = Q(L, shot_count=p(L, 1, 2, 2, 3), interval=F(9), aim_at_player=False, bullet=BLUE, bullet_count=4, spread_angle=360.0, line_count=p(L, 3, 4, 5, 5),
              line_speed_ratio=0.13, bullet_speed=N(L, 2.9))
    e = p(L, 84, 54, 44, 36)
    pods = [dict(start_delay=round(0.5 + i * e / 180.0, 3), shot_count=shots(600, e), interval=F(e), aim_at_player=False, bullet=PINK, random_angle=14.0, random_seed=5 + i,
                 base_angle=-x * 0.06, bullet_speed=N(L, 2.2), split_time=t, split=cross, muzzle_offsets=[G(x)]) for i, (x, t) in enumerate(((-82, 0.5), (84, 0.8), (-30, 1.1)))]
    rail = B(p(L, 90, 64, 56, 48), 4, p(L, 5, 7, 8, 9), 4, aim_at_player=False, bullet=BLUE, bullet_speed=N(L, 4.3), muzzle_offsets=[G(-88), G(88)])
    return _join(L, pods + [rail])


def k4_tails(L):
    """4面: 青い尾と赤い塊。5度おきに束ねた、とても速い針の列が2束。真横から約35フレームで一気に閉じ、束と束の間を70度あけたまま、いっしょに左右へ53度ずつ大きく首を振り、最後にまた真横へ開く。
    束の間に入り、首振りに合わせて歩く。赤い大玉の塊は真横に近い向きで横切る"""
    e, k = p(L, 10, 7, 6, 4), p(L, 2, 3, 4, 5)
    n0, n1 = 36 // e, 120 // e                       # 閉じる・振る(片道の半分)の発数
    T = 30 + (2 * n0 + 4 * n1) * e + 24
    a = 53.0 / n1
    seg = []
    for s in (1, -1):
        for d, n, b, r in ((0, n0, s * 85.0, -s * 48.0 / n0), (n0, n1, s * 37.0, a), (n0 + n1, 2 * n1, s * 37.0 + 53.0, -a), (n0 + 3 * n1, n1, s * 37.0 - 53.0, a), (n0 + 4 * n1, n0, s * 37.0, s * 48.0 / n0)):
            seg.append(B(T, 30 + d * e, n, e, aim_at_player=False, bullet=BLUE, bullet_count=k, spread_angle=5.0 * (k - 1), base_angle=round(b, 3), rotate_per_shot=round(r, 4), bullet_speed=N(L, 6.9)))
    Tr = p(L, 150, 108, 90, 76)
    red = [B(Tr, 10 + (s > 0) * Tr // 2, p(L, 4, 5, 6, 7), 4, aim_at_player=False, bullet=RED, bullet_count=p(L, 2, 3, 3, 4), spread_angle=p(L, 8.0, 14.0, 14.0, 18.0), base_angle=-s * 66.0, bullet_speed=N(L, 4.4),
             muzzle_offsets=[G(-s * 30, 20)]) for s in (-1, 1)]
    return _join(L, seg[:1] + [dict(x, pause=round(x["pause"] + 0.4, 4)) for x in seg[1:]] + red, seg[0]["pause"])


def k4_twin_ropes(L):
    """4面 最後: からむ赤い縄。2つの砲から、真左と真右へ1本ずつの縄が出る。しばらく横に伸びたあと、逆向きに回り始めて8の字にからむ"""
    e = p(L, 6, 5, 4, 4)
    hold, turn = 40 // e, 100 // e
    T = 10 + (hold + turn) * e
    r = []
    for s in (-1, 1):
        a = dict(aim_at_player=False, bullet=RED, bullet_count=2, spread_angle=360.0, base_angle=90.0, muzzle_offsets=[G(s * 26, 30)])
        r.append(B(T, 10, hold, e, bullet_speed=N(L, 2.0), **a))
        r.append(B(T, 10 + hold * e, turn, e, rotate_per_shot=round(-s * 1.4 * e, 2), bullet_speed=N(L, 2.1), launch_speed_step=round(0.55 / turn, 4), **a))
    aimed = B2(T, 24, p(L, 2, 3, 4, 5), 5, aim_at_player=True, aim_once_per_burst=True, bullet=BLUE, bullet_count=p(L, 1, 3, 3, 3), spread_angle=40.0, bullet_speed=N(L, 2.5))
    return _sync(L, r + aimed)


def k5_tendrils(L):
    """5面中: 青と赤のつる。左右の砲が約1秒おきに交互に、赤いつる3本と青いつる3本を一緒に伸ばす。つるは35度おきに並んだまま、約24フレームで30度ずつ曲がる。撃っていない側の下へ逃げる"""
    k, n, T = p(L, 2, 3, 3, 3), p(L, 7, 9, 10, 12), p(L, 196, 166, 152, 126)
    out = []
    for s in (-1, 1):
        d = dict(aim_at_player=False, bullet_count=k, spread_angle=35.0 * (k - 1), rotate_per_shot=round(-s * 33.0 / n, 2))
        h = (s > 0) * T // 2
        out.append(B(T, 2 + h, n, 2, bullet=RED, base_angle=s * 48.0, bullet_speed=N(L, 3.4), launch_speed_step=round(0.24 / n, 4), muzzle_offsets=[G(s * 52)], **d))
        out.append(B(T, 8 + h, n, 2, bullet=BLUE, base_angle=s * 22.0, bullet_speed=N(L, 2.7), launch_speed_step=round(0.15 / n, 4), muzzle_offsets=[G(s * 42, 4)], **d))
    return _sync(L, out)


def k5_vortex(L):
    """5面中: 青い渦と赤い幕。10本腕の青い渦が、約40フレーム回っては休み、次は逆へ回る。赤い格子が片側から重なる。休みの間に腕の間を渡る"""
    ways, e, T = p(L, 6, 8, 9, 10), p(L, 5, 4, 3, 3), p(L, 192, 164, 150, 140)
    n, rot = 42 // e, round(2.75 * e, 2)
    d = dict(aim_at_player=False, bullet=BLUE, bullet_count=ways, spread_angle=360.0, spawn_radius=16.0, bullet_speed=N(L, 3.5))
    back = B(T, 2 + T // 2, n, e, rotate_per_shot=-rot, **d)
    red = B2(T, 20, p(L, 4, 5, 6, 6), 7, aim_at_player=False, bullet=RED, bullet_count=p(L, 3, 4, 5, 6),
            spread_angle=75.0, base_angle=26.0, rotate_per_shot=7.0, reverse_every_shots=3, bullet_speed=N(L, 3.5))
    return _sync(L, [B(T, 2, n, e, rotate_per_shot=rot, **d), back] + red)


def k5_cross(L):
    """5面中 最後: 青い十字と戻る鎖。太い青の十字が、少しずつ回りながら続けて飛ぶ。同時に4方向へ出た赤い鎖は、外側でほとんど止まり、自機へ向き直って加速してくる。止まった鎖の位置を見て、次の十字が来る前に動く"""
    n, e, T = p(L, 6, 7, 8, 9), p(L, 6, 5, 4, 4), p(L, 150, 118, 104, 94)
    arms = [B(T, 2, n, e, aim_at_player=False, bullet=BLUE, bullet_count=4, spread_angle=360.0, base_angle=o, rotate_per_shot=2.2, spawn_radius=14.0, bullet_speed=N(L, v))
            for o, v in p(L, ((-20.0, 3.3),), *[((-55.0, 3.3), (-15.0, 2.6))] * 3)]
    m = p(L, 4, 6, 7, 8)
    red = B(T, 6, m, 2, aim_at_player=False, bullet=RED, bullet_count=p(L, 2, 3, 4, 4), spread_angle=360.0, base_angle=20.0, rotate_per_shot=round(46.0 / m, 2),
            spawn_radius=20.0, bullet_speed=N(L, 3.4), motion=[S(0.85, N(L, 0.6), trans="linear"), S(0.45, N(L, 3.3), turn="aim", trans="linear")])
    return _sync(L, arms + [red])


def k6_dish(L):
    """エヴァッカニア: 皿と赤い弓。青い針の扇を、撃つたびに速くしながら重ねるので、後の弾が前の弾に追いついて太い棒の皿になる。赤い弓がすぐ後を追う"""
    n, T, k = p(L, 10, 14, 17, 19), p(L, 230, 180, 160, 142), p(L, 3, 4, 5, 6)
    rods = B(T, 28, k, 4, aim_at_player=False, bullet=BLUE, bullet_count=n, spread_angle=160.0, spawn_radius=30.0, bullet_speed=N(L, 1.9), launch_speed_step=round(1.45 / k, 3))
    slow = B(T, 22, p(L, 1, 2, 2, 2), 12, aim_at_player=False, bullet=BLUE, bullet_count=p(L, 9, 11, 12, 13), spread_angle=200.0, spawn_radius=30.0, bullet_speed=N(L, 1.8))
    bows = [B(T, 58, 2, p(L, 80, 58, 50, 40), aim_at_player=False, bullet=RED, bullet_count=p(L, 5, 7, 8, 9), spread_angle=46.0, base_angle=s * 32.0,
              spawn_radius=60.0, line_count=p(L, 1, 2, 2, 3), line_speed_ratio=0.25, bullet_speed=N(L, 3.2)) for s in (-1, 1)]
    return _sync(L, [rods, slow] + bows)


def k6_zigzag(L):
    """エヴァッカニア: 赤い稲妻。4つの砲から赤い縄が真下へ伸び、最後の約15フレームだけ内側へ50度しなるので、かぎ型の稲妻になる。後の弾ほど速い。しなる側とは反対へよけ、細かい赤弾を縫う"""
    e, k, w, T = p(L, 5, 4, 4, 3), p(L, 8, 10, 11, 14), p(L, 5, 6, 7, 8), p(L, 150, 124, 110, 98)
    ch = []
    for x, y, d in ((-84, 10, 2), (84, 10, 2), (-34, 24, 26), (34, 24, 26))[:p(L, 2, 4, 4, 4)]:
        s = 1 if x > 0 else -1
        a = dict(aim_at_player=False, bullet=RED, muzzle_offsets=[G(x, y)])
        ch.append(B(T, d, k, e, base_angle=s * 6.0, bullet_speed=N(L, 2.1), launch_speed_step=round(0.2 / k, 4), **a))
        ch.append(B(T, d + k * e, w, 2, base_angle=s * 8.0, rotate_per_shot=round(s * 50.0 / w, 2), bullet_speed=N(L, 2.55), launch_speed_step=round(0.28 / w, 4), **a))
    b = p(L, 14, 9, 7, 6)
    bits = B(T, 6, (T - 8) // b, b, aim_at_player=False, bullet=PINK, spread_angle=60.0, bullet_count=2, random_angle=40.0, random_speed_ratio=0.3, random_seed=8, bullet_speed=N(L, 2.1))
    return _sync(L, ch + [bits])


def k6_bead_shower(L):
    """エヴァッカニア: 二粒の弧。遅い弧と速い弧が1組で出て、すぐ離れる。それが約17フレームおきに3回続き、1秒ほど空く。弾が重なって見えるうちに位置を決め、離れたすき間を抜ける"""
    n = p(L, 9, 12, 14, 15)
    d = B(p(L, 160, 130, 114, 104), 4, 3, 17, aim_at_player=False, bullet=BLUE, bullet_count=n, spread_angle=165.0, rotate_per_shot=round(80.0 / n, 2), reverse_every_shots=1,
          spawn_radius=30.0, bullet_speed=N(L, 3.5))
    fast = dict(d, base_angle=round(55.0 / n, 2), bullet_speed=N(L, 4.3))
    return _sync(L, [d, fast])


def k7_wing_ropes(L):
    """ドゥーム: 青い羽。中心から、青い針の縄が何本も触手のように広がり、いったんほとんど止まって漂う。そのあと約50フレームかけて速くなり、縄のまま降ってくる。止まっているうちに、縄と縄の間の真下へ"""
    k, burst = p(L, 2, 3, 4, 5), p(L, 7, 8, 9, 10)
    w = [B(p(L, 160, 140, 128, 118), 8, burst, 3, aim_at_player=False, bullet=BLUE, bullet_count=k, spread_angle=17.0 * (k - 1), base_angle=s * 47.0, rotate_per_shot=round(-s * 20.0 / burst, 2),
           bullet_speed=N(L, 3.5), motion=[S(0.65, N(L, 0.5), trans="linear"), S(0.9, N(L, 3.9), trans="linear")], muzzle_offsets=[G(-s * 8)]) for s in (-1, 1)]
    return _sync(L, w)


def k7_ripples(L):
    """ドゥーム: 波紋。11度おきの輪が、約8フレームおきに、どれも同じ速さで広がり続ける。弾の列はまっすぐ伸びるので、列と列の間に入って動かない"""
    n, e = p(L, 20, 26, 30, 32), p(L, 15, 11, 9, 8)
    return _join(L, [dict(start_delay=0.5, shot_count=shots(420, e), interval=F(e), aim_at_player=False, bullet=BLUE, bullet_count=n, spread_angle=360.0,
                          rotate_per_shot=round(360.0 / n * 0.12, 3), reverse_every_shots=9, spawn_radius=18.0, bullet_speed=N(L, 3.65))], p(L, 1.4, 1.2, 1.0, 0.9))


def k7_star(L):
    """ドゥーム: 赤い星。2列に束ねた太い赤い腕が、X字に4本、約35フレームで40度回りながら伸びる。ひと息おいて、次は逆へ回る。腕と腕の間に入り、回る向きが変わるのに合わせて戻る。赤い針が3方向へ混ざる"""
    k, e, T = p(L, 6, 8, 10, 12), p(L, 4, 3, 3, 3), p(L, 130, 102, 90, 80)
    d = dict(aim_at_player=False, bullet=RED, bullet_count=4, spread_angle=360.0, spawn_radius=20.0, bullet_speed=N(L, 3.6))
    r = round(40.0 / k, 2)
    arms = [B(T, 2 + i * T // 2, k, e, base_angle=o + 45.0 - q * 18.0, rotate_per_shot=q * r, **d) for i, q in enumerate((1, -1)) for o in p(L, (0.0,), (-4.0, 4.0), (-4.5, 4.5), (-4.5, 4.5))]
    aimed = B(T, 14, p(L, 3, 4, 5, 6), 5, aim_at_player=True, aim_once_per_burst=True, bullet=PINK, bullet_count=p(L, 1, 3, 3, 3), spread_angle=130.0, bullet_speed=N(L, 4.2))
    return _sync(L, arms + [aimed])


def k7_twin_discs(L):
    """ドゥーム: 赤青の円盤。遅く撃ち始めてだんだん速くするので、後の弾が前の弾に追いつき、渦が1枚の円盤に固まる。青と赤が逆回りで交互に開く"""
    n, vol, e, T = p(L, 9, 11, 13, 14), p(L, 8, 10, 12, 14), p(L, 6, 5, 4, 4), p(L, 200, 158, 136, 120)
    d = dict(aim_at_player=False, bullet_count=n, spread_angle=360.0, spawn_radius=26.0, bullet_speed=N(L, 2.0), launch_speed_step=round(1.05 / vol, 4))
    turn = round(2.2 * e, 2)
    return _sync(L, [B(T, 2, vol, e, bullet=BLUE, rotate_per_shot=turn, **d), B(T, 2 + T // 2, vol, e, bullet=RED, rotate_per_shot=-turn, **d)])


def k7_streamers(L):
    """ドゥーム 発狂: 針を落とす親弾。大きな赤い弾と青い弾が、逆向きに回りながら、反対の2方向へまっすぐ飛ぶ。親弾は飛びながら針を次々に落とし、針は真横を向いてゆっくり動き出し、だんだん速くなる。
    落ちた針は平行な列にそろうので、列と列の間に入って、流れと同じ向きへ歩く。
    (親弾の下に針を重ねて一緒に飛ばし、1発ずつ順に横へ曲げている。見た目も動きも、親弾が針を落とすのと同じになる)"""
    e, t, n, turns = p(L, 26, 19, 16, 14), p(L, 9, 6, 5, 4), p(L, 6, 9, 11, 14), 21
    T = turns * e + 40
    step = 180.0 / turns                             # 親弾は1回ごとに約8.6度ずつ回る。21回で半周して、反対側の腕と重なる
    items = []
    for s, c in ((1, RED), (-1, BLUE)):              # 赤は時計回りに曲がる針、青はその逆
        base = dict(aim_at_player=False, bullet=c, bullet_count=2, spread_angle=360.0, base_angle=s * -40.0, rotate_per_shot=round(-s * step, 4), bullet_speed=N(L, 3.6))
        items.append(B(T, 20, turns, e, bullet_scale=1.6, **base))
        for i in range(n):
            items.append(B(T, 20, turns, e, motion=[S(F(14 + t * i), N(L, 3.6), trans="linear"), S(F(1), N(L, 1.3), turn="add", angle=s * 95.0, trans="linear"),
                                                    S(F(68), N(L, 5.0), trans="linear")], **base))
    return _sync(L, items)


ALL = [k1_oval_rings, k1_clusters, k2_net, k2_slant_rain, k3_chains_blocks, k3_lane_arcs, k3_core_burst, k4_whips, k4_claws, k4_shotgun, k4_falling_leaves,
       k4_tails, k4_twin_ropes, k5_tendrils, k5_vortex, k5_cross, k6_dish, k6_zigzag, k6_bead_shower, k7_wing_ropes, k7_ripples, k7_star, k7_twin_discs, k7_streamers]

if __name__ == "__main__":
    write_all(ALL, "ktk_", sys.argv[1] if len(sys.argv) > 1 else "")
