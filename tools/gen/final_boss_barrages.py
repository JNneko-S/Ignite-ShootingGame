"""ラスボス専用・新弾幕セット生成スクリプト (残留弾ベース設計 / 全4難易度 EASY・NORMAL・HARD・ANOTHER 対応)。
Run: python tools/gen/final_boss_barrages.py [名前の一部]
出力: Resources/ShotPatterns/FinalBoss/*.tres

設計コンセプト:
  「画面空間に滞留するピンク残留弾(E_Pink_Medium: 減速→約3秒完全静止→緩やか沈降)の中で避け、
    自らグレイズしてイグナイトを稼ぎながら脅威弾・異色紫カウンター弾を捌く」ことを全形態・全大技の土台にする。

構成:
  - 第1形態「創世の残留花」: 4種類 (fb_p1_1 .. fb_p1_4)
  - 第2形態「紅蓮の残留回廊」: 4種類 (fb_p2_1 .. fb_p2_4) ＋ 第2形態中カウンター大技1 (虚空回廊 -クロノ・ブーメラン-)
  - 第3形態「焼赫の残留終焉」: 4種類 (fb_p3_1 .. fb_p3_4) ＋ 撃破直前カウンター大技2 (終焉星環 -アストラル・ペンデュラム-)
  - オービタル子機弾幕: 2種類 (fb_bit_p2, fb_bit_p3)
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, S, write
from cave import BLUE, RED, p
from cave_dfk import N, PINK, VIOLET
from cave_ddp import B as _B_raw, _sync

OUT = "res://Resources/ShotPatterns/FinalBoss/"
SPIKY = "E_Spiky_Split"
FLAMY = "E_medium_flamy"
GREEN = "E_Green_Curve"
MAGENTA = "E_Magenta_Aim"
PURPLE = "E_Purple_Revenge"
BLACK = "E_Black_Orb"


def B(T, d, n, i, **kw):
    max_n = max(int((T - d - 4) // max(i, 1)), 1)
    return _B_raw(T, d, min(n, max_n), i, **kw)


def _tiers(fn):
    """[EASY, NORMAL, HARD, ANOTHER] を 1つの ShotPattern .tres にまとめる"""
    hard = fn(2)
    hard.update(easy=fn(0), normal=fn(1), another=fn(3))
    return hard


def _res_motion(decel=1.55, hold=3.2, drift=2.2, drift_spd=36.0, drift_turn="abs", drift_angle=0.0):
    """本編ラスボス準拠の残留弾モーション: 空間全域へ広がって完全静止(約3秒滞留)→ゆっくり沈降"""
    return [
        S(decel, 0.0, trans="linear", ease="out"),
        S(hold, None),
        S(drift, drift_spd, turn=drift_turn, angle=drift_angle, trans="sine", ease="in"),
    ]


# ================================================================
# PHASE 1: 第一形態「創世の鳥籠」 (4 Barrages — 開幕から全力拘束の残留弾幕!)
# ================================================================

def fb_p1_1_birdcage_strike(L):
    """P1-1 鳥籠拘束 -バードストライク-:
    BirdcageStrike コンポーネントが発火し、開幕いきなり自機を360°鳥籠残留弾で丸め込んで
    交差翼撃・収束羽槍・V字バードストライク波を叩き込む! イグナイトで籠を焼き破って脱出せよ!"""
    return P(
        bullet=PINK, skip_auto_tuning=True,
        marker_only=True,
        start_delay=0.08, shot_count=1, interval=0.1, pause=5.4,
    )


def fb_p1_2_boomerang_corona(L):
    """P1-2 残留星霧＆上空ブーメランコロナ: ランダム散布のピンク残留星霧の中へ上空Uターン花火が降る"""
    T = p(L, 256, 220, 192, 168)
    res_mist = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.15, shot_count=p(L, 4, 5, 6, 7), interval=0.13, pause=3.3,
        aim_at_player=False, bullet_count=p(L, 12, 15, 18, 22), spread_angle=360.0,
        random_angle=180.0, random_speed_ratio=0.58, random_seed=37,
        bullet_speed=p(L, 195.0, 215.0, 235.0, 255.0),
        motion=_res_motion(1.80, 3.3, 2.0, 44.0, "random", 0.0),
    )
    arc = [
        S(0.42, N(L, 2.5), trans="sine", ease="out", av=162.0),
        S(0.50, N(L, 1.7), trans="sine", ease="out", av=126.0),
    ]
    star_burst = P(
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 6, 8, 10, 12), spread_angle=360.0,
        bullet_speed=N(L, 2.35),
    )
    corona = B(
        T, 44, p(L, 2, 3, 3, 4), p(L, 68, 52, 42, 32),
        bullet=SPIKY, aim_at_player=False, base_angle=0.0,
        bullet_count=2, spread_angle=230.0, mirror_curve_by_side=True,
        bullet_speed=N(L, 2.95), motion=arc,
        split_time=0.92, split_follow_direction=False, split=star_burst,
    )
    return _sync(L, [res_mist, corona])


def fb_p1_3_prism_pincer(L):
    """P1-3 残留斜格子＆分光挟撃: ±28°の斜め残留格子(部屋割り)の中で紫青ピンサー＆壊せるコアを捌く"""
    T = p(L, 256, 220, 192, 168)
    net_l = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.2, shot_count=p(L, 5, 6, 7, 8), interval=0.13, pause=3.2,
        aim_at_player=False, base_angle=26.0,
        bullet_count=p(L, 6, 8, 9, 11), parallel_spacing=54.0,
        launch_speed_step=0.32, bullet_speed=178.0,
        motion=_res_motion(1.85, 3.1, 2.0, 46.0, "abs", 0.0),
    )
    net_r = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.2, shot_count=p(L, 5, 6, 7, 8), interval=0.13, pause=3.2,
        aim_at_player=False, base_angle=-26.0,
        bullet_count=p(L, 6, 8, 9, 11), parallel_spacing=54.0,
        launch_speed_step=0.32, bullet_speed=178.0,
        motion=_res_motion(1.85, 3.1, 2.0, 46.0, "abs", 0.0),
    )
    pincer_m = [
        S(0.55, N(L, 2.35), trans="sine", ease="out", av=72.0),
        S(0.55, N(L, 3.1), trans="quad", ease="in", av=38.0),
    ]
    pincer = B(
        T, 52, p(L, 3, 4, 5, 6), p(L, 46, 36, 28, 22),
        bullet=VIOLET, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 4, 4, 6, 6), spread_angle=148.0, mirror_curve_by_side=True,
        bullet_speed=N(L, 2.65), motion=pincer_m,
    )
    core_split = P(
        bullet=FLAMY, aim_at_player=False,
        bullet_count=p(L, 6, 8, 10, 12), spread_angle=360.0,
        bullet_speed=N(L, 2.8),
    )
    core = B(
        T, 64, p(L, 1, 2, 2, 3), p(L, 84, 64, 52, 40),
        bullet=SPIKY, aim_at_player=True,
        bullet_count=p(L, 1, 2, 2, 3), spread_angle=26.0,
        bullet_speed=N(L, 2.25),
        break_hp=p(L, 26, 38, 52, 66),
        split_time=1.05, split_follow_direction=False, split=core_split,
    )
    return _sync(L, [net_l, net_r, pincer, core])


def fb_p1_4_frozen_cathedral(L):
    """P1-4 残留六角聖堂＆凍結槍: 多層六角リングのピンク残留回廊が静止し、合間を凍結赤槍が走る"""
    T = p(L, 256, 220, 192, 168)
    cathedral = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.2, shot_count=p(L, 5, 6, 7, 8), interval=0.15, pause=3.2,
        aim_at_player=False, bullet_count=p(L, 12, 18, 24, 30), spread_angle=360.0,
        polygon_sides=6, rotate_per_shot=10.0,
        launch_speed_step=0.28, bullet_speed=162.0,
        motion=_res_motion(1.85, 3.2, 2.2, 42.0, "abs", 0.0),
    )
    frz = [
        S(0.46, N(L, 0.08), trans="quad", ease="out"),
        S(p(L, 0.56, 0.44, 0.36, 0.28), N(L, 0.08), trans="linear"),
        S(0.42, N(L, 3.55), turn="aim", trans="quad", ease="in"),
    ]
    spears = B(
        T, 48, p(L, 2, 3, 4, 5), p(L, 62, 48, 38, 28),
        bullet=RED, aim_at_player=False,
        muzzle_offsets=[(-68.0, 14.0), (68.0, 14.0)],
        bullet_count=p(L, 3, 4, 5, 6), spread_angle=52.0,
        bullet_speed=N(L, 2.85), motion=frz,
    )
    return _sync(L, [cathedral, spears])


# ================================================================
# PHASE 2: 第二形態「紅蓮の残留回廊」 (4 Barrages + Mid-Phase Counter #1!)
# ================================================================

def fb_p2_1_clockwork_labyrinth(L):
    """P2-1 時計回りの残留迷宮(クロックワーク・ラビリンス):
    ボス本体コア(0, 32)から静止迷路を放射展開し、いきなり自機付近に弾が湧かないように改善!
    12時方向から紅蓮の追尾弾幕が時計回りに追いかけてくる!"""
    center = [(0.0, 32.0)]
    maze_hold = _res_motion(1.45, 4.4, 1.8, 44.0, "abs", 0.0)
    ring_inner = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.25, shot_count=1, interval=0.1, pause=6.2,
        muzzle_offsets=center, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 14, 16, 20, 22), spread_angle=360.0,
        gap_size=p(L, 5, 5, 5, 4), gap_position=-0.50,
        bullet_speed=155.0, motion=maze_hold,
    )
    ring_mid = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.25, shot_count=1, interval=0.1, pause=6.2,
        muzzle_offsets=center, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 18, 22, 26, 30), spread_angle=360.0,
        gap_size=p(L, 6, 6, 5, 5), gap_position=0.25,
        bullet_speed=255.0, motion=maze_hold,
    )
    ring_outer = P(
        bullet=PURPLE, skip_auto_tuning=True,
        start_delay=0.25, shot_count=1, interval=0.1, pause=6.2,
        muzzle_offsets=center, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 18, 22, 26, 30), spread_angle=360.0,
        gap_size=p(L, 6, 5, 5, 4), gap_position=0.80,
        bullet_speed=355.0, bullet_scale=1.45, motion=maze_hold,
    )
    spokes = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.28, shot_count=3, interval=0.06, pause=6.2,
        muzzle_offsets=center, aim_at_player=False, base_angle=38.0,
        bullet_count=4, spread_angle=360.0,
        launch_speed_step=0.38, bullet_speed=160.0, motion=maze_hold,
    )
    chaser = P(
        bullet=FLAMY, skip_auto_tuning=True,
        start_delay=1.35, shot_count=p(L, 20, 24, 28, 32), interval=p(L, 0.19, 0.165, 0.145, 0.125), pause=2.0,
        muzzle_offsets=center, aim_at_player=False, base_angle=-180.0,
        bullet_count=p(L, 1, 2, 2, 2), spread_angle=p(L, 0.0, 12.0, 14.0, 14.0),
        rotate_per_shot=p(L, 14.0, 13.0, 12.5, 12.0),
        line_count=p(L, 2, 2, 3, 3), line_speed_ratio=0.16,
        bullet_speed=p(L, 135.0, 152.0, 168.0, 188.0),
    )
    sub_hand = P(
        bullet=BLUE, skip_auto_tuning=True,
        start_delay=1.60, shot_count=p(L, 10, 12, 15, 18), interval=p(L, 0.36, 0.32, 0.26, 0.22), pause=2.0,
        muzzle_offsets=center, aim_at_player=False, base_angle=0.0,
        bullet_count=1, spread_angle=0.0,
        rotate_per_shot=p(L, 24.0, 24.0, 22.0, 20.0),
        line_count=1, line_speed_ratio=0.16,
        bullet_speed=p(L, 115.0, 128.0, 145.0, 162.0),
    )
    return P(
        bullet=PINK, skip_auto_tuning=True,
        with_=[ring_inner, ring_mid, ring_outer, spokes, chaser, sub_hand],
        marker_only=True,
        start_delay=0.15, shot_count=1, interval=0.1, pause=6.8,
    )


def fb_p2_4_beyond_mandala(L):
    """P2-4 残留螺旋曼荼羅＆紅蓮加速槍: 48発のピンク残留螺旋が画面全域を埋め、その中を加速赤槍が貫く"""
    T = p(L, 248, 212, 184, 160)
    res_spiral = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.2, shot_count=p(L, 38, 48, 58, 68), interval=0.045, pause=3.0,
        aim_at_player=False, bullet_count=2, spread_angle=360.0,
        rotate_per_shot=13.0, launch_speed_step=0.055,
        bullet_speed=142.0,
        motion=_res_motion(1.85, 3.3, 2.4, 36.0, "abs", 0.0),
    )
    lance_m = [
        S(0.32, N(L, 1.35), trans="sine", ease="out"),
        S(0.45, N(L, 4.2), trans="quad", ease="in"),
    ]
    lances = B(
        T, 54, p(L, 3, 4, 5, 6), p(L, 44, 34, 26, 20),
        bullet=FLAMY, aim_at_player=True, aim_once_per_burst=True,
        muzzle_offsets=[(-58.0, 16.0), (58.0, 16.0)],
        bullet_count=p(L, 2, 3, 4, 5), spread_angle=24.0,
        line_count=2, line_speed_ratio=0.14,
        bullet_speed=N(L, 2.7), motion=lance_m,
    )
    return _sync(L, [res_spiral, lances])


def fb_p2_2_figure8_tempest(L):
    """P2-2 残留段丘＆8の字双竜嵐: 隙間付き残留段丘(fin_residue_terraces系)の中で赤青8の字弾が交差"""
    T = p(L, 244, 208, 180, 158)
    terraces = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.2, shot_count=p(L, 5, 6, 7, 8), interval=0.12, pause=3.2,
        aim_at_player=False, bullet_count=p(L, 18, 22, 26, 30), spread_angle=150.0,
        gap_size=3, gap_wave_amplitude=0.55, gap_wave_shots=6,
        launch_speed_step=0.30, bullet_speed=182.0,
        motion=_res_motion(1.85, 3.2, 2.2, 46.0, "abs", 0.0),
    )
    fig8 = [
        S(0.50, N(L, 2.65), trans="sine", ease="out", av=86.0),
        S(0.54, N(L, 3.4), trans="quad", ease="in", av=-66.0),
    ]
    helix = B(
        T, 52, p(L, 4, 5, 6, 8), p(L, 38, 28, 22, 16),
        bullet=RED, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 4, 4, 6, 6), spread_angle=142.0, mirror_curve_by_side=True,
        bullet_speed=N(L, 2.85), motion=fig8,
    )
    snap_m = [
        S(0.40, N(L, 0.08), trans="quad", ease="out"),
        S(p(L, 0.44, 0.36, 0.28, 0.22), N(L, 0.08), trans="linear"),
        S(0.36, N(L, 3.75), turn="aim", trans="quad", ease="in"),
    ]
    snap = B(
        T, 66, p(L, 2, 3, 3, 4), p(L, 56, 44, 34, 26),
        bullet=VIOLET, aim_at_player=False,
        bullet_count=p(L, 5, 7, 9, 11), spread_angle=190.0, base_angle=180.0,
        bullet_speed=N(L, 2.9), motion=snap_m,
    )
    return _sync(L, [terraces, helix, snap])


def fb_p2_3_shatter_nova(L):
    """P2-3 残留星雲＆砕星ノヴァ: 広域ピンク残留星雲の中で壊せる超新星ポッド＆薙ぎ払い赤扇を捌く"""
    T = p(L, 248, 212, 184, 160)
    nebula = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.2, shot_count=p(L, 4, 5, 6, 7), interval=0.12, pause=3.2,
        aim_at_player=False, bullet_count=p(L, 11, 14, 17, 21), spread_angle=360.0,
        random_angle=180.0, random_speed_ratio=0.55, random_seed=83,
        bullet_speed=146.0,
        motion=_res_motion(1.5, 3.3, 2.1, 44.0, "random", 0.0),
    )
    arc = [
        S(0.44, N(L, 2.45), trans="sine", ease="out", av=148.0),
        S(0.52, N(L, 1.6), trans="sine", ease="out", av=118.0),
    ]
    nova_burst = P(
        bullet=FLAMY, aim_at_player=False,
        bullet_count=p(L, 6, 8, 10, 12), spread_angle=360.0,
        bullet_speed=N(L, 2.8),
    )
    pods = B(
        T, 48, p(L, 2, 3, 3, 4), p(L, 64, 48, 38, 28),
        bullet=SPIKY, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 2, 2, 4, 4), spread_angle=216.0, mirror_curve_by_side=True,
        bullet_speed=N(L, 2.9), motion=arc,
        break_hp=p(L, 34, 48, 62, 78),
        split_time=0.96, split_follow_direction=False, split=nova_burst,
    )
    sweep = B(
        T, 56, p(L, 4, 5, 6, 8), p(L, 38, 28, 22, 16),
        bullet=MAGENTA, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 3, 4, 5, 6), spread_angle=46.0,
        angle_wave_amplitude=32.0, angle_wave_shots=10,
        bullet_speed=N(L, 3.2),
    )
    return _sync(L, [nebula, pods, sweep])


def fb_p2_4_pendulum_guillotine(L):
    """P2-4 残留迷宮＆振子断頭台: 左右にうねる隙間付きピンク残留壁が迷宮を作り、隙間を赤スナイプが撃ち抜く"""
    T = p(L, 244, 208, 180, 158)
    maze = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.2, shot_count=p(L, 6, 7, 8, 9), interval=0.14, pause=3.1,
        aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 16, 20, 24, 28), spread_angle=152.0,
        gap_size=3, gap_position=0.0, gap_wave_amplitude=0.60, gap_wave_shots=8,
        launch_speed_step=0.22, bullet_speed=142.0,
        motion=_res_motion(1.55, 3.1, 2.1, 46.0, "abs", 0.0),
    )
    snipe = B(
        T, 52, p(L, 4, 5, 6, 7), p(L, 40, 30, 22, 16),
        bullet=MAGENTA, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 3, 4, 5, 6), spread_angle=28.0,
        line_count=2, line_speed_ratio=0.13,
        bullet_speed=N(L, 3.55),
    )
    return _sync(L, [maze, snipe])


# ================================================================
# PHASE 3: 第三形態「焼赫の残留終焉」 (4 Barrages + Final Lethal Counter #2!)
# ================================================================

def _orochi_motion(av=125.0):
    """本編オロチ弾幕(u3_orochi)準拠のうねり蛇行チェーン"""
    return [
        S(0.20, None, av=av),
        S(0.40, None, av=-av),
        S(0.40, None, av=av),
        S(0.40, None, av=-av),
        S(0.40, None, av=av),
        S(0.40, None, av=-av),
    ]


def fb_p3_1_eclipse_spiral(L):
    """P3-1 残留日蝕渦＆双頭大蛇(オロチ): 密度を抑えたピンク残留渦の中を、2頭の黒大蛇(オロチ)＆クラスターがうねる!"""
    T = p(L, 256, 220, 192, 168)
    res_washer = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.35, shot_count=p(L, 14, 18, 22, 26), interval=0.075, pause=4.0,
        aim_at_player=False, bullet_count=p(L, 2, 2, 3, 3), spread_angle=360.0,
        rotate_per_shot=13.0, reverse_every_shots=10,
        launch_speed_step=0.065, bullet_speed=142.0,
        motion=_res_motion(1.85, 2.8, 2.2, 40.0, "abs", 0.0),
    )
    orochi_m = _orochi_motion(112.0)
    orochi_pos = [(-76.0, 56.0), (76.0, 56.0)]
    orochi_spd = p(L, 195.0, 225.0, 255.0, 285.0)
    orochi_head = P(
        bullet=BLACK, skip_auto_tuning=True,
        start_delay=0.85, shot_count=1, interval=0.6, pause=3.2,
        aim_at_player=True, aim_once_per_burst=True,
        muzzle_offsets=orochi_pos, bullet_speed=orochi_spd, bullet_scale=1.9,
        motion=orochi_m,
    )
    orochi_body = P(
        bullet=BLACK, skip_auto_tuning=True,
        start_delay=0.90, shot_count=p(L, 8, 10, 12, 15), interval=0.06, pause=2.6,
        aim_at_player=True, aim_once_per_burst=True,
        muzzle_offsets=orochi_pos, bullet_speed=orochi_spd,
        motion=orochi_m,
    )
    cluster_m = [
        S(0.46, N(L, 0.12), trans="quad", ease="out"),
        S(p(L, 0.44, 0.36, 0.30, 0.24), N(L, 0.12), trans="linear"),
        S(0.42, N(L, 3.35), turn="group", trans="quad", ease="in"),
    ]
    clusters = B(
        T, 66, p(L, 1, 2, 2, 3), p(L, 84, 68, 52, 40),
        bullet=RED, aim_at_player=False,
        muzzle_offsets=[(-68.0, 18.0), (68.0, 18.0)],
        cluster_layers=1, cluster_spacing=9.5,
        bullet_count=2, spread_angle=64.0,
        bullet_speed=N(L, 2.45), motion=cluster_m,
    )
    return _sync(L, [res_washer, orochi_head, orochi_body, clusters])


def fb_p3_2_skyfall_judgment(L):
    """P3-2 残留天蓋＆天墜審判: 抑えめのピンク残留すだれ＋上空ブーメラン凍結扇＋反射不可の黒弾審判槍!"""
    T = p(L, 240, 204, 176, 154)
    res_rain = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.25, shot_count=p(L, 3, 4, 4, 5), interval=0.18, pause=3.8,
        aim_at_player=False, from_screen_top=True,
        bullet_count=p(L, 5, 6, 7, 8), parallel_spacing=64.0,
        launch_speed_step=0.26, bullet_speed=155.0,
        motion=_res_motion(1.6, 2.9, 2.1, 48.0, "abs", 0.0),
    )
    boom_frz = [
        S(0.42, N(L, 2.35), trans="sine", ease="out", av=160.0),
        S(0.36, N(L, 0.10), trans="quad", ease="out"),
        S(p(L, 0.42, 0.34, 0.28, 0.22), N(L, 0.10), trans="linear"),
        S(0.36, N(L, 4.05), trans="quad", ease="in"),
    ]
    fans = B(
        T, 48, p(L, 2, 3, 3, 4), p(L, 64, 48, 38, 28),
        bullet=BLUE, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 6, 8, 10, 12), spread_angle=224.0, mirror_curve_by_side=True,
        bullet_speed=N(L, 3.0), motion=boom_frz,
    )
    cross = B(
        T, 56, p(L, 3, 4, 5, 6), p(L, 46, 36, 28, 22),
        bullet=BLACK, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 3, 3, 5, 5), spread_angle=34.0,
        bullet_speed=N(L, 3.25),
    )
    return _sync(L, [res_rain, fans, cross])


def fb_p3_3_twin_ouroboros(L):
    """P3-3 残留二重網＆四頭大蛇(4頭オロチ): すっきりしたピンク残留クロス網の中で4頭オロチ＆壊せる地雷が迫る!"""
    T = p(L, 252, 216, 188, 164)
    res_net_a = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.35, shot_count=p(L, 3, 3, 4, 4), interval=0.18, pause=4.0,
        aim_at_player=False, base_angle=30.0,
        bullet_count=p(L, 4, 5, 6, 7), parallel_spacing=66.0,
        launch_speed_step=0.28, bullet_speed=148.0,
        motion=_res_motion(1.65, 2.8, 2.0, 46.0, "abs", 0.0),
    )
    res_net_b = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.35, shot_count=p(L, 3, 3, 4, 4), interval=0.18, pause=4.0,
        aim_at_player=False, base_angle=-30.0,
        bullet_count=p(L, 4, 5, 6, 7), parallel_spacing=66.0,
        launch_speed_step=0.28, bullet_speed=148.0,
        motion=_res_motion(1.65, 2.8, 2.0, 46.0, "abs", 0.0),
    )
    orochi_m = _orochi_motion(115.0)
    orochi_4 = [(-105.0, 44.0), (-38.0, 74.0), (38.0, 74.0), (105.0, 44.0)]
    orochi_spd = p(L, 205.0, 235.0, 265.0, 295.0)
    orochi_head = P(
        bullet=BLACK, skip_auto_tuning=True,
        start_delay=0.75, shot_count=1, interval=0.6, pause=3.0,
        aim_at_player=True, aim_once_per_burst=True,
        muzzle_offsets=orochi_4, bullet_speed=orochi_spd, bullet_scale=1.9,
        motion=orochi_m,
    )
    orochi_body = P(
        bullet=BLACK, skip_auto_tuning=True,
        start_delay=0.80, shot_count=p(L, 8, 10, 12, 15), interval=0.06, pause=2.4,
        aim_at_player=True, aim_once_per_burst=True,
        muzzle_offsets=orochi_4, bullet_speed=orochi_spd,
        motion=orochi_m,
    )
    mine_split = P(
        bullet=RED, aim_at_player=False,
        bullet_count=p(L, 6, 8, 10, 12), spread_angle=360.0,
        bullet_speed=N(L, 2.6),
    )
    mines = B(
        T, 72, p(L, 1, 2, 2, 3), p(L, 76, 60, 46, 36),
        bullet=SPIKY, aim_at_player=True,
        bullet_count=p(L, 2, 2, 3, 3), spread_angle=44.0,
        bullet_speed=N(L, 2.25),
        break_hp=p(L, 28, 40, 52, 66),
        split_time=1.05, split_follow_direction=False, split=mine_split,
    )
    return _sync(L, [res_net_a, res_net_b, orochi_head, orochi_body, mines])


def fb_p3_4_apocalypse_choir(L):
    """P3-4 残留終末星海＆聖歌総力戦: 抑えめのピンク残留星海＋赤槍＋反射不可の黒弾スナップ星環!"""
    T = p(L, 252, 216, 188, 164)
    res_sea = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.35, shot_count=p(L, 14, 18, 22, 26), interval=0.07, pause=4.0,
        aim_at_player=False, bullet_count=p(L, 2, 2, 3, 3), spread_angle=360.0,
        rotate_per_shot=12.5, launch_speed_step=0.055,
        bullet_speed=114.0,
        motion=_res_motion(1.65, 2.9, 2.2, 38.0, "abs", 0.0),
    )
    lances = B(
        T, 56, p(L, 3, 4, 5, 6), p(L, 48, 36, 28, 22),
        bullet=MAGENTA, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 3, 3, 5, 5), spread_angle=38.0,
        line_count=2, line_speed_ratio=0.13,
        bullet_speed=N(L, 3.15),
    )
    snap_ring_m = [
        S(0.42, N(L, 0.08), trans="quad", ease="out"),
        S(p(L, 0.44, 0.36, 0.30, 0.24), N(L, 0.08), trans="linear"),
        S(0.40, N(L, 3.10), turn="aim", trans="quad", ease="in"),
    ]
    snap_ring = B(
        T, 68, p(L, 2, 2, 3, 3), p(L, 74, 58, 46, 36),
        bullet=BLACK, aim_at_player=False,
        bullet_count=p(L, 5, 7, 9, 11), spread_angle=360.0,
        spawn_radius=28.0, bullet_speed=N(L, 2.55), motion=snap_ring_m,
    )
    return _sync(L, [res_sea, lances, snap_ring])


# ================================================================
# ORBITAL BITS (Phase 2 & Phase 3 support bits)
# ================================================================

def fb_bit_p2(L):
    """P2 子機: 緩やかな青弾(残留弾の合間を補うグレイズ補助)"""
    return P(
        bullet=BLUE, skip_auto_tuning=True,
        start_delay=1.2, shot_count=2, interval=0.22, pause=p(L, 2.8, 2.2, 1.7, 1.3),
        aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 1, 2, 2, 3), spread_angle=16.0,
        bullet_speed=N(L, 1.85),
    )


def fb_bit_p3(L):
    """P3 子機: 紫弾挟撃補助"""
    return P(
        bullet=VIOLET, skip_auto_tuning=True,
        start_delay=0.9, shot_count=3, interval=0.16, pause=p(L, 2.2, 1.7, 1.35, 1.05),
        aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 2, 2, 3, 3), spread_angle=22.0,
        bullet_speed=N(L, 2.35),
    )


# ================================================================
# COUNTER SPELL #1 (第二形態中 trigger_hp_ratio=0.50)
# 「虚空回廊 -クロノ・ブーメラン-」
# ベース: 本編準拠の広域ピンク残留弾螺旋(空間全域に3.2秒完全静止して滞留!)の中で避け＆グレイズ稼ぎ
# 異色紫弾: 左右外縁へ大きく下回り→自機横(y≈340)で半透明フェーズ停止→逆弧Xブーメラン横断→上へ折り返し!
# ================================================================

def fb_cs1_residual(L):
    """CS1 本格残留弾: ピンク螺旋が自機周辺(y≈200..520)まで広がって3.3秒完全静止(滞留する海の中で避けてグレイズ!)"""
    return P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.30, shot_count=p(L, 38, 50, 60, 70), interval=0.045, pause=3.0,
        aim_at_player=False, bullet_count=2, spread_angle=360.0,
        rotate_per_shot=13.0, launch_speed_step=0.056,
        bullet_speed=p(L, 134.0, 146.0, 158.0, 170.0),
        motion=_res_motion(1.85, 3.3, 2.4, 34.0, "abs", 0.0),
    )


def fb_cs1_light(L):
    """CS1 軽い牽制弾: 残留弾の合間を縫う避けやすい3連自機狙い"""
    return P(
        bullet=MAGENTA, skip_auto_tuning=True,
        start_delay=2.0, shot_count=3, interval=0.72, pause=3.0,
        aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 1, 2, 3, 3), spread_angle=24.0,
        line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.14,
        bullet_speed=p(L, 145.0, 165.0, 185.0, 205.0),
    )


def fb_cs1_purple_orbit(L):
    """CS1 異色紫カウンター弾: 残留弾の海を外縁下回り→中段で半透明フェーズ停止→逆弧Xブーメラン横断→折り返し!"""
    spd_a = p(L, 235.0, 255.0, 275.0, 295.0)
    spd_b = p(L, 180.0, 200.0, 220.0, 240.0)
    exotic_chrono = [
        S(0.68, spd_a * 0.78, trans="sine", ease="out", av=-72.0),
        S(0.36, 6.0, trans="quad", ease="out", av=0.0, fade_to=0.22),
        S(0.20, 6.0, trans="linear", ease="out", av=0.0, fade_to=1.0),
        S(0.75, spd_b, turn="aim", angle=38.0, trans="sine", ease="in", av=-104.0),
        S(0.80, spd_b * 0.85, trans="sine", ease="out", av=116.0),
    ]
    return P(
        bullet=PURPLE, skip_auto_tuning=True,
        start_delay=0.8, shot_count=p(L, 1, 2, 2, 3), interval=0.80, pause=p(L, 2.7, 2.3, 1.9, 1.5),
        warning_time=0.55,
        aim_at_player=False, base_angle=0.0,
        bullet_count=2, spread_angle=128.0, mirror_curve_by_side=True,
        bullet_speed=spd_a,
        counter_hp_ratio=0.14, bullet_scale=2.0,
        motion=exotic_chrono,
    )


# ================================================================
# COUNTER SPELL #2 (撃破直前 lethal=true)
# 「終焉星環 -アストラル・ペンデュラム-」
# ベース: 全面散布の星屑ピンク残留弾＋隙間付き段丘残留弾(3.4秒完全静止!)の宇宙の中で回避＆稼ぎ
# 異色紫弾: 下方展開→95°鋭角ヘアピン反転でZ字横断→中下段フェーズ停止→双弧ペンデュラムワルツ!
# ================================================================

def fb_cs2_residual(L):
    """CS2 本格残留弾(大スケール): 全面星屑＋段丘のピンク残留弾が画面端を少し越える大空間で3.5秒滞留!"""
    terraces = P(
        bullet=PINK, skip_auto_tuning=True,
        start_delay=0.35, shot_count=p(L, 4, 5, 6, 7), interval=0.14, pause=3.4,
        aim_at_player=False, bullet_count=p(L, 16, 20, 24, 28), spread_angle=166.0,
        gap_size=3, gap_wave_amplitude=0.55, gap_wave_shots=6,
        launch_speed_step=0.34, bullet_speed=210.0,
        motion=_res_motion(1.95, 3.5, 2.2, 42.0, "abs", 0.0),
    )
    return P(
        bullet=PINK, skip_auto_tuning=True,
        with_=[terraces],
        start_delay=0.2, shot_count=p(L, 3, 4, 5, 6), interval=0.14, pause=3.5,
        aim_at_player=False, bullet_count=p(L, 12, 16, 20, 24), spread_angle=360.0,
        random_angle=180.0, random_speed_ratio=0.65, random_seed=61,
        bullet_speed=232.0,
        motion=_res_motion(1.90, 3.5, 2.0, 44.0, "random", 0.0),
    )


def fb_cs2_light(L):
    """CS2 軽い牽制弾: 残留星海の間を漂う規則的な5花弁青波"""
    return P(
        bullet=BLUE, skip_auto_tuning=True,
        start_delay=1.6, shot_count=2, interval=0.42, pause=p(L, 3.1, 2.7, 2.3, 1.9),
        aim_at_player=False, bullet_count=p(L, 6, 8, 10, 12), spread_angle=360.0,
        petal_count=5, petal_depth=0.35, rotate_per_shot=18.0,
        bullet_speed=p(L, 118.0, 132.0, 148.0, 166.0),
    )


def fb_cs2_purple_pendulum(L):
    """CS2 異色紫カウンター弾(大スケール): 画面外縁まで大きく広がる大型紫玉が95°鋭角ヘアピン反転→フェーズ停止→双弧ワルツ!"""
    spd_a = p(L, 275.0, 298.0, 320.0, 342.0)
    spd_b = p(L, 205.0, 224.0, 242.0, 262.0)
    waltz_a = [
        S(0.62, spd_a * 0.82, trans="sine", ease="out", av=-52.0),
        S(0.50, spd_a * 0.78, turn="add", angle=95.0, trans="sine", ease="in_out", av=118.0),
        S(0.30, 6.0, trans="quad", ease="out", av=0.0, fade_to=0.22),
        S(0.18, 6.0, trans="linear", ease="out", av=0.0, fade_to=1.0),
        S(0.80, spd_b, turn="aim", angle=-36.0, trans="sine", ease="in", av=102.0),
        S(0.76, spd_b * 0.88, trans="sine", ease="out", av=-112.0),
    ]
    waltz_b = [
        S(0.62, spd_a * 0.82, trans="sine", ease="out", av=52.0),
        S(0.50, spd_a * 0.78, turn="add", angle=-95.0, trans="sine", ease="in_out", av=-118.0),
        S(0.30, 6.0, trans="quad", ease="out", av=0.0, fade_to=0.22),
        S(0.18, 6.0, trans="linear", ease="out", av=0.0, fade_to=1.0),
        S(0.80, spd_b, turn="aim", angle=36.0, trans="sine", ease="in", av=-102.0),
        S(0.76, spd_b * 0.88, trans="sine", ease="out", av=112.0),
    ]
    twin = P(
        bullet=PURPLE, skip_auto_tuning=True,
        start_delay=1.55, shot_count=1, interval=0.1, pause=p(L, 2.8, 2.4, 2.0, 1.6),
        aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 2, 2, 3, 4), spread_angle=128.0, spawn_radius=44.0,
        bullet_speed=spd_a,
        counter_hp_ratio=0.12, bullet_scale=2.35,
        motion=waltz_b,
    )
    return P(
        bullet=PURPLE, skip_auto_tuning=True,
        with_=[twin],
        start_delay=0.75, shot_count=1, interval=0.1, pause=p(L, 2.8, 2.4, 2.0, 1.6),
        warning_time=0.50,
        aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 2, 3, 3, 4), spread_angle=140.0, spawn_radius=44.0,
        bullet_speed=spd_a,
        counter_hp_ratio=0.12, bullet_scale=2.35,
        motion=waltz_a,
    )


ALL = [
    # Phase 1 (4)
    fb_p1_1_birdcage_strike,
    fb_p1_2_boomerang_corona,
    fb_p1_3_prism_pincer,
    fb_p1_4_frozen_cathedral,
    # Phase 2 (4)
    fb_p2_1_clockwork_labyrinth,
    fb_p2_2_figure8_tempest,
    fb_p2_3_shatter_nova,
    fb_p2_4_beyond_mandala,
    # Phase 3 (4)
    fb_p3_1_eclipse_spiral,
    fb_p3_2_skyfall_judgment,
    fb_p3_3_twin_ouroboros,
    fb_p3_4_apocalypse_choir,
    # Orbital Bits (2)
    fb_bit_p2,
    fb_bit_p3,
    # Counter Spell #1 (Phase 2 mid)
    fb_cs1_residual,
    fb_cs1_light,
    fb_cs1_purple_orbit,
    # Counter Spell #2 (Lethal finale)
    fb_cs2_residual,
    fb_cs2_light,
    fb_cs2_purple_pendulum,
]

if __name__ == "__main__":
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    for f in ALL:
        if only in f.__name__:
            print(write(OUT + f.__name__ + ".tres", _tiers(f)))
