"""大往生風の弾幕(試作)。Run: python tools/gen/cave.py
怒首領蜂大往生のプレイ動画のコマから読み取った形を、このゲームの ShotPattern で書き直したもの(CAVE のデータではない)。
元の見本: preview/ketsui_barrages/index.html。出力: Resources/ShotPatterns/Cave/

速さは「336x448 の画面での px/フレーム」で書く。カメラが 0.75 倍なので、見た目どおりなら x80 = px/秒。
難易度ごとに SCALE を掛ける。弾の数・間隔は p(L, EASY, NORMAL, HARD, ANOTHER) で持ち、形は変えない。
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, write

OUT = "res://Resources/ShotPatterns/Cave/"
SCALE = (0.60, 0.75, 0.85, 0.95)
ONCE = 99.0  # with_patterns の弾幕を、本体の1回につき1度だけ撃たせる休み
RED = "E_Red_Normal"
BLUE = "E_Blue_Cian"


def p(L, *v):
    return v[min(L, len(v) - 1)]


def V(L, pxf):
    return round(pxf * 80.0 * SCALE[L], 1)


def F(frames):
    """フレーム数 → 秒(ちょうど frames フレームで次が撃たれるように、わずかに短くする)"""
    return round(max(frames / 60.0 - 0.002, 0.0), 4)


def off(x, y):
    """見本の画面(336 幅)での砲口のずれ → ゲームの座標"""
    return (round(x * 4 / 3, 1), round(y * 4 / 3, 1))


def Q(L, **kw):
    d = dict(skip_auto_tuning=True, start_delay=0.0)
    if L == 3:
        d["another_made"] = True
    d.update(kw)
    return P(**d)


def shots(total_frames, every):
    return max(int(total_frames // every), 1)


# ================================================================ 試作の3つ

def z_conga_needle(L):
    """蛇行編隊の針(雑魚)。1機ずつの間隔はばらさず、start_delay_per_unit で流れるように撃つ"""
    return Q(L, start_delay=0.35, start_delay_per_unit=0.05, shot_count=5, interval=F(p(L, 70, 42, 32, 25)), pause=F(p(L, 70, 42, 32, 25)),
             aim_at_player=True, random_angle=5.0, random_seed=11, bullet_speed=V(L, 5.5))


def red_mass(L):
    """押し寄せる赤い塊。左右から、隙間のない塊を狙った所へ。イグナイトで道を作るか、大きく釣って切り返す"""
    n, rows = p(L, 3, 5, 6, 6), p(L, 5, 9, 11, 13)
    warn = p(L, 0.7, 0.5, 0.4, 0.35)

    def side(s, **kw):
        return Q(L, bullet=RED, start_delay=warn, shot_count=rows, interval=F(3), aim_at_player=True, aim_once_per_burst=True,
                 bullet_count=n, parallel_spacing=14.5, base_angle=-s * 2.8, rotate_per_shot=s * 0.7,
                 muzzle_offsets=[off(s * 46, -20)], bullet_speed=V(L, 5.8), **kw)
    return side(-1, warning_time=warn, pause=F(p(L, 90, 48, 36, 30)), with_=[side(1, pause=ONCE)])


def red_chains(L):
    """手から垂れる赤い鎖。鎖ごとに揺れる周期が違うので、道の形が変わり続ける。青い狙い弾が道の中へ来る"""
    every = p(L, 6, 5, 4, 4)
    total = 720
    hands = [(-118, 24), (118, 24), (-84, -6), (84, -6), (-48, -34), (48, -34)]
    if L == 0:
        hands = [(-92, 0), (92, 0), (-46, -30), (46, -30)]
    chains = []
    for j, (x, y) in enumerate(hands):
        s = 1 if x > 0 else -1
        chains.append(dict(bullet=RED, shot_count=shots(total, every), interval=F(every), aim_at_player=False,
                           base_angle=float(s * (16 if j < 2 else 4)),
                           angle_wave_amplitude=round((12 + j * 2.5) * p(L, 0.8, 0.8, 0.9, 1.0), 2) * (1 if j % 4 in (0, 3) else -1),
                           angle_wave_shots=int(6.283 * (17 + j * 3) * p(L, 1.7, 1.5, 1.25, 1.0) * 4 / every),
                           muzzle_offsets=[off(x, y)], bullet_speed=V(L, 3.8)))
    aimed = Q(L, start_delay=0.8, shot_count=3, interval=F(4), pause=F(p(L, 170, 78, 62, 50)), aim_at_player=True,
              aim_once_per_burst=True, muzzle_offsets=[off(0, 22)], bullet_speed=V(L, 4.4))
    return Q(L, start_delay=0.3, pause=1.0, with_=[Q(L, start_delay=0.3, pause=ONCE, **c) for c in chains[1:]] + [aimed], **chains[0])


# ================================================================ 1〜3面ボスの型

def pair_ring(L):
    """2発組の輪と針束"""
    n, gap = p(L, 8, 10, 13, 16), p(L, 95, 72, 58, 46)
    ring = dict(bullet=RED, start_delay=0.3, shot_count=4, interval=F(gap), bullet_count=n, spread_angle=360.0, aim_at_player=False,
                random_shot_angle=18.0, random_seed=5, spawn_radius=20.0, bullet_speed=V(L, 2.3))
    needles = Q(L, start_delay=0.3, shot_count=4, interval=F(gap), pause=ONCE, aim_at_player=True, bullet_count=p(L, 3, 4, 5, 5),
                parallel_spacing=9.0, line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.07, random_angle=2.5, random_seed=3,
                muzzle_offsets=[off(0, 20)], bullet_speed=V(L, 4.7))
    return Q(L, base_angle=4.0, pause=0.6, with_=[Q(L, base_angle=-4.0, pause=ONCE, **ring), needles], **ring)


def whip_chains(L):
    """しなる2本の鎖。V字に刺さったあと、外へ巻く。まわりへ3本組の針"""
    every, straight, curl = p(L, 4, 3, 3, 3), p(L, 18, 24, 26, 28), p(L, 20, 24, 26, 28)
    head = 0.4

    def chain(s, whip, **kw):
        d = dict(bullet=RED, interval=F(every), aim_at_player=True, aim_once_per_burst=True, base_angle=float(-s * 4),
                 muzzle_offsets=[off(s * 46, 4)], bullet_speed=V(L, 6.1))
        if whip:
            # 外へ巻く: 砲口から見て、右は右へ(マイナス)、左は左へ(プラス)
            d.update(start_delay=round(head + every * straight / 60.0, 3), shot_count=curl, rotate_accel=-s * 0.5)
        else:
            d.update(start_delay=head, shot_count=straight)
        d.update(kw)
        return Q(L, **d)
    ring = Q(L, start_delay=0.2, shot_count=3, interval=F(p(L, 60, 38, 30, 24)), pause=F(p(L, 60, 38, 30, 24)), aim_at_player=False,
             bullet_count=p(L, 8, 12, 14, 18), spread_angle=360.0, rotate_per_shot=11.0, line_count=p(L, 2, 3, 3, 3), line_speed_ratio=0.1,
             bullet_speed=V(L, 2.6))
    return chain(-1, False, pause=round((every * curl + 60) / 60.0, 3),
                 with_=[chain(1, False, pause=ONCE), chain(-1, True, pause=ONCE), chain(1, True, pause=ONCE), ring])


def scatter(L):
    """三つ玉のばらまき。速さも向きもばらばら"""
    return Q(L, start_delay=0.3, shot_count=70, interval=F(4), pause=1.1, aim_at_player=False, bullet_count=p(L, 2, 4, 5, 6),
             spread_angle=360.0, random_angle=180.0, random_speed_ratio=0.42, random_seed=21, spawn_radius=16.0, bullet_speed=V(L, 2.4))


def blue_walls(L):
    """青い壁と赤いうねり。左右の扇が道を狭め、赤い2発組がその道をうねって追う"""
    n, every = p(L, 4, 6, 7, 8), p(L, 48, 30, 24, 24)
    total = 44 * 6 * 2

    def wall(s):
        return Q(L, bullet=BLUE, shot_count=shots(total, every), interval=F(every), pause=ONCE, aim_at_player=False, bullet_count=n,
                 spread_angle=float((n - 1) * 13), base_angle=-s * (14 + (n - 1) * 6.5), rotate_per_shot=-s * 6.0, reverse_every_shots=1,
                 muzzle_offsets=[off(s * 44, 0)], bullet_speed=V(L, 2.8))
    return Q(L, start_delay=0.5, shot_count=shots(total, 6), interval=F(6), pause=1.0, aim_at_player=True, bullet_count=2,
             parallel_spacing=13.0, angle_wave_amplitude=11.0, angle_wave_shots=31, muzzle_offsets=[off(0, 18)],
             bullet_speed=V(L, 4.0), with_=[wall(-1), wall(1)])


# ================================================================ 4〜5面ボスの型

def coil_chain(L):
    """巻きつく鎖。1本の腕が画面ごと巻き込む。左右から赤い連射"""
    every = p(L, 4, 3, 3, 3)
    n = p(L, 1, 1, 2, 3)

    def burst(s, first):
        gap = p(L, 160, 90, 70, 56)
        # 左右とも1周の長さは同じ。右は半周遅れて撃つ
        return Q(L, start_delay=round(first * gap / 120.0 + 0.8, 3), shot_count=8, interval=F(3), pause=F(gap - first * gap / 2),
                 aim_at_player=True, aim_once_per_burst=True, muzzle_offsets=[off(s * 46, 0)], bullet_speed=V(L, 4.5))
    return Q(L, start_delay=0.3, shot_count=260, interval=F(every), pause=0.8, aim_at_player=False, bullet_count=n,
             spread_angle=360.0 if n > 1 else 0.0, rotate_per_shot=9.0, reverse_every_shots=130, spawn_radius=14.0,
             bullet=BLUE, bullet_speed=V(L, 2.8), with_=[burst(-1, 0), burst(1, 1)])


def gear_main(L):
    """歯車ビットの針(本体側)。上の左右から、赤い鎖を交互に落とす。針は CaveGearBits が gear_needle を撃つ"""
    gap = p(L, 120, 76, 60, 48)

    def drop(s, **kw):
        return Q(L, shot_count=6, interval=F(gap), aim_at_player=True, base_angle=0.0, line_count=7, line_speed_ratio=0.055,
                 muzzle_offsets=[off(s * 60, -60)], bullet_speed=V(L, 3.7), **kw)
    return drop(-1, start_delay=0.8, pause=1.2, with_=[drop(1, start_delay=round(0.8 + gap / 120.0, 3), pause=ONCE)])


def gear_needle(L):
    """歯車ビット1機ぶんの針。向きの基準は、ビットが外向き(CaveGearBits が turn_degrees で回す)"""
    return Q(L, start_delay=0.1, shot_count=40, interval=F(p(L, 28, 16, 13, 10)), pause=F(p(L, 28, 16, 13, 10)), aim_at_player=False,
             base_angle=70.0, angle_wave_amplitude=40.0, angle_wave_shots=20, bullet=BLUE, bullet_speed=V(L, 4.4))


def bent_arc(L):
    """たわむ弧と回る針。平らな列が、進むほど弧に広がる"""
    n, gap = p(L, 10, 16, 18, 20), p(L, 34, 24, 21, 18)
    rows, every = 8, p(L, 18, 11, 9, 7)

    def hand(s):
        return Q(L, shot_count=shots(rows * gap, every), interval=F(every), pause=ONCE, aim_at_player=False, rotate_per_shot=-s * 17.0,
                 line_count=3, line_speed_ratio=0.12, muzzle_offsets=[off(s * 62, -4)], bullet=RED, bullet_speed=V(L, 4.6))
    return Q(L, start_delay=0.4, shot_count=rows, interval=F(gap), pause=1.1, aim_at_player=False, bullet_count=n, spread_angle=148.0,
             parallel_spacing=round(138.0 / (n - 1), 2), rotate_per_shot=round(74.0 / (n - 1), 2), reverse_every_shots=1,
             muzzle_offsets=[off(0, -6)], bullet_speed=V(L, 2.5), with_=[hand(-1), hand(1)])


def two_tone(L):
    """二色の降り積もり。遅い弾がゆっくり画面を満たす"""
    n = p(L, 1, 2, 2, 3)
    d = dict(shot_count=90, aim_at_player=False, bullet_count=n, spread_angle=360.0, random_angle=180.0, random_speed_ratio=0.3,
             spawn_radius=12.0, bullet_speed=V(L, 1.7))
    every = p(L, 6, 7, 5, 6)
    return Q(L, bullet=BLUE, interval=F(every), pause=1.3, random_seed=31, with_=[Q(L, bullet=RED, interval=F(every), pause=ONCE, random_seed=77, **d)], **d)


# ================================================================ 黄流・火蜂の型

def kouryu_spiral(L):
    """一本渦。詰まった渦が1本だけ回り、広がった先で画面を埋める"""
    total, every = 480, p(L, 3, 2, 2, 2)
    red = Q(L, bullet=RED, shot_count=shots(total, p(L, 27, 8, 6, 5)), interval=F(p(L, 27, 8, 6, 5)), pause=ONCE, aim_at_player=False,
            random_angle=90.0, random_seed=13, bullet_speed=V(L, 2.6))
    n = p(L, 1, 1, 1, 2)
    return Q(L, start_delay=0.4, shot_count=shots(total, every), interval=F(every), pause=1.0, aim_at_player=False, bullet_count=n,
             spread_angle=360.0 if n > 1 else 0.0, rotate_per_shot=float(p(L, 13, 17, 21, 17)), spawn_radius=24.0, bullet=BLUE,
             bullet_speed=V(L, 3.0), with_=[red])


def hibachi_branch(L):
    """Y字の高速弾。枝分かれした束が、目で追えない速さで降る。撃つ前の予告で、束と束の間へ入る"""
    n, reps = p(L, 8, 12, 13, 14), p(L, 3, 5, 6, 7)
    warn = p(L, 1.0, 0.8, 0.65, 0.55)
    base = dict(start_delay=warn, shot_count=reps, interval=F(9), aim_at_player=True, aim_once_per_burst=True, bullet_count=n,
                spread_angle=360.0, bullet=BLUE)
    arms = []
    for k in range(3):
        for s in (-1, 1):
            arms.append(Q(L, pause=ONCE, base_angle=round(s * (3 - k) * 1.7, 2), bullet_speed=V(L, 10.9 - 0.75 * k), **base))
    return Q(L, warning_time=warn, pause=F(p(L, 110, 75, 62, 50)), line_count=2, line_speed_ratio=0.095, bullet_speed=V(L, 7.9),
             with_=arms, **base)


def hibachi_fall(L):
    """三つ玉の滝。ゆっくり回る青い腕の間へ、赤が一面に降る"""
    total = 600
    red = Q(L, bullet=RED, shot_count=shots(total, 5), interval=F(5), pause=ONCE, aim_at_player=False, bullet_count=p(L, 1, 3, 3, 4),
            spread_angle=360.0, random_angle=180.0, random_speed_ratio=0.22, random_seed=41, spawn_radius=14.0, bullet_speed=V(L, 2.6))
    return Q(L, start_delay=0.3, shot_count=shots(total, 10), interval=F(10), pause=1.0, aim_at_player=False, bullet_count=p(L, 6, 8, 9, 10),
             spread_angle=360.0, rotate_per_shot=1.1, angle_wave_amplitude=6.0, angle_wave_shots=28, bullet=BLUE, bullet_speed=V(L, 3.0), with_=[red])


def hibachi_arms(L):
    """逆に回る腕。青と赤の腕が逆向きに回り、途中でそろって反転する"""
    every = p(L, 5, 4, 4, 4)
    turn = p(L, 26, 26, 36, 52)  # 反転までの発数。腕と腕の間に入って、画面の幅の中で追える長さ
    red = Q(L, bullet=RED, shot_count=104, interval=F(every * 2), pause=ONCE, aim_at_player=False, bullet_count=p(L, 3, 5, 6, 6),
            spread_angle=360.0, rotate_per_shot=-3.8, reverse_every_shots=turn // 2, bullet_speed=V(L, 3.6))
    return Q(L, shot_count=208, interval=F(every), pause=1.0, aim_at_player=False, bullet_count=p(L, 6, 9, 10, 11), spread_angle=360.0,
             rotate_per_shot=p(L, 1.0, 1.2, 1.4, 1.5), reverse_every_shots=turn, bullet=BLUE, bullet_speed=V(L, 3.6), with_=[red])


def hibachi_washer(L):
    """洗濯機と赤い十字。びっしり並んだ青を、赤い4本の腕がかき回す"""
    every = p(L, 12, 10, 10, 9)
    red = Q(L, bullet=RED, shot_count=shots(60 * every, 5), interval=F(5), pause=ONCE, aim_at_player=False, bullet_count=4, spread_angle=360.0,
            base_angle=20.0, rotate_per_shot=-1.6, reverse_every_shots=60, bullet_speed=V(L, 3.4))
    return Q(L, shot_count=60, interval=F(every), pause=1.2, aim_at_player=False, bullet_count=p(L, 9, 13, 15, 18), spread_angle=360.0,
             rotate_per_shot=14.0, reverse_every_shots=15, spawn_radius=16.0, bullet=BLUE, bullet_speed=V(L, 2.8), with_=[red])


ALL = [z_conga_needle, red_mass, red_chains, pair_ring, whip_chains, scatter, blue_walls, coil_chain, gear_main, gear_needle,
       bent_arc, two_tone, kouryu_spiral, hibachi_branch, hibachi_fall, hibachi_arms, hibachi_washer]

if __name__ == "__main__":
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    for f in ALL:
        if only in f.__name__:
            hard = f(2)
            hard.update(easy=f(0), normal=f(1), another=f(3))
            print(write(OUT + "cv_" + f.__name__ + ".tres", hard))
