"""テスト用ボスラッシュ3種(各3形態×3弾幕＋カウンター大技＋ビット弾幕)生成スクリプト。
Run: python tools/gen/boss_rush_test.py [名前の一部]
出力: Resources/ShotPatterns/BossRush/*.tres

設計コンセプト:
  - CAVE風弾幕(ケツイ/大往生/大復活/初代/ドゥーム) × 既存ボス弾幕(ディステス/スワン/エメラルドドゥーム)の融合。
  - 各形態に「グレイズで稼ぐ弾幕」と「イグナイトの切り所を見誤ると即死級の殺意弾幕」を織り交ぜる。
  - 難易度4段階(EASY / NORMAL / HARD / ANOTHER)を全弾幕で自動出力。
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, S, write
from cave import BLUE, ONCE, Q, RED, F, p
from cave_dfk import N, PINK, VIOLET
from cave_ddp import B as _B_raw, _sync


def B(T, d, n, i, **kw):
    """1周 T フレームに確実に収まるよう発数 n を調整して B を作る"""
    max_n = max(int((T - d - 4) // max(i, 1)), 1)
    return _B_raw(T, d, min(n, max_n), i, **kw)

OUT = "res://Resources/ShotPatterns/BossRush/"
GREEN = "E_Green_Curve"
GIANT_GREEN = "E_Massive_Light_Green"
SPIKY = "E_Spiky_Split"
FLAMY = "E_medium_flamy"


# ================================================================
# BOSS 1: 重装甲戦略爆撃機「ガルーダ・フォートレス」
# テーマ: 凍結扇・居座るレンガ・壊せる砲台・赤い塊プレス + 後半歯車ビット(6基)
# ================================================================

def br1_p1_frozen_wall(L):
    """B1 P1-1: 凍る扇×3連狙い(横払い鏡で一気に返して稼ぐ)"""
    T = p(L, 224, 192, 170, 150)
    freeze = [
        S(0.42, N(L, 0.12), trans="quad", ease="out"),
        S(p(L, 0.78, 0.66, 0.56, 0.48), N(L, 0.12), trans="linear"),
        S(0.42, N(L, 3.7), trans="quad", ease="in"),
    ]
    fan = B(
        T, 14, p(L, 2, 3, 3, 4), p(L, 16, 13, 11, 9),
        bullet=BLUE, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 9, 13, 16, 19), spread_angle=p(L, 92.0, 110.0, 120.0, 128.0),
        rotate_per_shot=4.5, reverse_every_shots=1,
        spawn_radius=20.0, bullet_speed=N(L, 3.4), motion=freeze,
    )
    aim = B(
        T, p(L, 124, 108, 96, 84), 3, 12,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 2, 3, 4, 5), spread_angle=24.0,
        bullet_speed=N(L, 2.7),
    )
    return _sync(L, [fan, aim])


def br1_p1_brick_lanes(L):
    """B1 P1-2: 居座るレンガ×縦車線(グレイズ稼ぎ＆低速大円掘削)"""
    T = p(L, 220, 186, 162, 142)
    wave = [
        S(0.55, N(L, 0.65), trans="sine", ease="out"),
        S(0.55, N(L, 0.65), trans="linear"),
        S(0.75, N(L, 1.95), trans="linear"),
    ]
    bricks = [
        B(
            T, 18 + i * p(L, 84, 72, 62, 54), p(L, 3, 4, 5, 5), 6,
            bullet=BLUE, aim_at_player=True, aim_once_per_burst=True,
            bullet_count=p(L, 4, 5, 6, 7), parallel_spacing=16.0,
            base_angle=s * 6.0, muzzle_offsets=[(s * 74.0, 18.0)],
            bullet_speed=N(L, 2.2), motion=wave,
        )
        for i, s in enumerate((-1, 1))
    ]
    lanes = B(
        T, 12, max(int((T - 36) // p(L, 18, 14, 11, 9)), 4), p(L, 18, 14, 11, 9),
        bullet=RED, aim_at_player=False, base_angle=0.0, bullet_count=1,
        muzzle_offsets=[(-124.0, 14.0), (-42.0, 14.0), (42.0, 14.0), (124.0, 14.0)],
        bullet_speed=N(L, 2.45),
    )
    return _sync(L, [lanes] + bricks)


def br1_p1_breakable_pods(L):
    """B1 P1-3: 壊せる砲台×挟み弧(焼き撃ち貫通で砲台を割らないと十字針の海)"""
    T = p(L, 232, 198, 174, 154)
    pod_m = [S(0.6, N(L, 0.2), trans="sine", ease="out"), S(1.6, N(L, 0.2), trans="linear")]
    cross = P(
        bullet=RED, aim_at_player=False, bullet_count=4, spread_angle=360.0,
        line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.14, bullet_speed=N(L, 2.95),
    )
    pods = B(
        T, 14, 2, p(L, 108, 92, 80, 70),
        bullet=SPIKY, aim_at_player=False, base_angle=0.0, bullet_count=1,
        muzzle_offsets=[(-104.0, 26.0), (-34.0, 42.0), (34.0, 42.0), (104.0, 26.0)],
        bullet_speed=N(L, 2.3), motion=pod_m,
        break_hp=p(L, 16, 22, 28, 34),
        split_time=p(L, 2.25, 2.0, 1.8, 1.65),
        split_follow_direction=False, split=cross,
    )
    arc = B(
        T, 34, p(L, 3, 4, 5, 6), p(L, 48, 36, 28, 22),
        bullet=PINK, aim_at_player=False, bullet_count=p(L, 8, 11, 13, 16),
        spread_angle=120.0, rotate_per_shot=8.0, reverse_every_shots=1,
        bullet_speed=N(L, 2.1),
    )
    return _sync(L, [pods, arc])


def br1_p2_red_avalanche(L):
    """B1 P2-1: 大往生『押し寄せる赤い塊』× 残留青輪(青輪でグレイズ→赤塊を鏡返し!)"""
    T = p(L, 210, 176, 154, 136)
    n, rows = p(L, 4, 5, 6, 7), p(L, 5, 7, 9, 11)
    mass_l = B(
        T, 40, rows, 3,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=n, parallel_spacing=14.0, base_angle=3.0, rotate_per_shot=-0.6,
        muzzle_offsets=[(-76.0, 10.0)], bullet_speed=N(L, 4.1),
    )
    mass_r = B(
        T, 40 + p(L, 62, 52, 44, 38), rows, 3,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=n, parallel_spacing=14.0, base_angle=-3.0, rotate_per_shot=0.6,
        muzzle_offsets=[(76.0, 10.0)], bullet_speed=N(L, 4.1),
    )
    graze_ring = B(
        T, 10, p(L, 4, 5, 6, 7), p(L, 42, 32, 24, 18),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 14, 18, 22, 26), spread_angle=360.0,
        rotate_per_shot=7.0, spawn_radius=24.0, bullet_speed=N(L, 1.85),
    )
    return _sync(L, [graze_ring, mass_l, mass_r])


def br1_p2_cross_freeze(L):
    """B1 P2-2: 交差車線×凍結横帯(L字鏡で2方向同時逆流させる殺意パターン)"""
    T = p(L, 206, 174, 150, 132)
    le = p(L, 13, 10, 8, 7)
    lanes = B(
        T, 10, max(int((T - 34) // le), 5), le,
        bullet=RED, aim_at_player=False, base_angle=0.0, bullet_count=1,
        muzzle_offsets=[(-132.0, 10.0), (-44.0, 10.0), (44.0, 10.0), (132.0, 10.0)],
        bullet_speed=N(L, 2.85),
    )
    band_m = [
        S(0.35, N(L, 0.35), trans="sine", ease="out"),
        S(0.38, N(L, 0.35), trans="linear"),
        S(0.35, N(L, 3.6), trans="quad", ease="in"),
    ]
    lb = B(
        T, 22, p(L, 3, 4, 5, 5), p(L, 26, 20, 16, 14),
        bullet=BLUE, aim_at_player=False, base_angle=-46.0,
        bullet_count=p(L, 3, 4, 5, 6), parallel_spacing=17.0,
        line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.14,
        muzzle_offsets=[(-152.0, 26.0)], bullet_speed=N(L, 2.8), motion=band_m,
    )
    rb = B(
        T, 22 + p(L, 36, 30, 24, 20), p(L, 3, 4, 5, 5), p(L, 26, 20, 16, 14),
        bullet=BLUE, aim_at_player=False, base_angle=46.0,
        bullet_count=p(L, 3, 4, 5, 6), parallel_spacing=17.0,
        line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.14,
        muzzle_offsets=[(152.0, 26.0)], bullet_speed=N(L, 2.8), motion=band_m,
    )
    return _sync(L, [lanes, lb, rb])


def br1_p2_pod_fortress(L):
    """B1 P2-3: 5連砲台要塞×高速自機狙い針束(貫通で処理しないと大炎上)"""
    T = p(L, 218, 186, 162, 144)
    pod_m = [S(0.55, N(L, 0.18), trans="sine", ease="out"), S(1.5, N(L, 0.18), trans="linear")]
    cross = P(
        bullet=FLAMY, aim_at_player=False, bullet_count=6, spread_angle=360.0,
        line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.15, bullet_speed=N(L, 3.2),
    )
    pods = B(
        T, 12, 2, p(L, 98, 84, 72, 64),
        bullet=SPIKY, aim_at_player=False, base_angle=0.0, bullet_count=1,
        muzzle_offsets=[(-126.0, 18.0), (-64.0, 34.0), (0.0, 42.0), (64.0, 34.0), (126.0, 18.0)],
        bullet_speed=N(L, 2.45), motion=pod_m,
        break_hp=p(L, 20, 28, 36, 44),
        split_time=p(L, 2.1, 1.85, 1.65, 1.5),
        split_follow_direction=False, split=cross,
    )
    needles = B(
        T, 28, p(L, 4, 5, 6, 7), p(L, 36, 28, 22, 18),
        bullet=PINK, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 3, 5, 5, 7), spread_angle=52.0,
        line_count=2, line_speed_ratio=0.14, bullet_speed=N(L, 3.5),
    )
    return _sync(L, [pods, needles])


def br1_p3_gear_fortress(L):
    """B1 P3-1: 歯車ビット6基展開＋超密ピンク2段弧(ビット弾で稼ぎ→大円焼却)"""
    T = p(L, 198, 168, 146, 128)
    arc1 = B(
        T, 12, p(L, 3, 4, 5, 6), p(L, 48, 36, 28, 20),
        bullet=PINK, aim_at_player=True,
        bullet_count=p(L, 9, 13, 15, 19), spread_angle=112.0,
        line_count=2, line_speed_ratio=0.28, bullet_speed=N(L, 2.75),
    )
    ring = B(
        T, 24, p(L, 3, 4, 5, 6), p(L, 44, 34, 26, 20),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 16, 22, 26, 32), spread_angle=360.0,
        rotate_per_shot=9.0, spawn_radius=20.0, bullet_speed=N(L, 2.2),
    )
    return _sync(L, [arc1, ring])


def br1_p3_crimson_anvil(L):
    """B1 P3-2: 赤塊左右連続プレス×減速ねじれ輪(見極めないと即死)"""
    T = p(L, 196, 166, 144, 126)
    twist = [
        S(0.5, N(L, 0.25), trans="sine", ease="out"),
        S(0.28, N(L, 0.25), turn="add", angle=42.0, trans="linear"),
        S(0.45, N(L, 3.1), trans="quad", ease="in"),
    ]
    cage = B(
        T, 10, 3, p(L, 54, 46, 40, 34),
        bullet=VIOLET, aim_at_player=False,
        bullet_count=p(L, 16, 22, 28, 34), spread_angle=360.0,
        rotate_per_shot=8.0, spawn_radius=28.0, bullet_speed=N(L, 3.3), motion=twist,
    )
    press_l = B(
        T, 28, p(L, 6, 8, 10, 12), 3,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 4, 6, 7, 8), parallel_spacing=13.5,
        muzzle_offsets=[(-92.0, 12.0)], bullet_speed=N(L, 4.4),
    )
    press_r = B(
        T, 28 + p(L, 66, 54, 46, 40), p(L, 6, 8, 10, 12), 3,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 4, 6, 7, 8), parallel_spacing=13.5,
        muzzle_offsets=[(92.0, 12.0)], bullet_speed=N(L, 4.4),
    )
    return _sync(L, [cage, press_l, press_r])


def br1_p3_mirror_judgement(L):
    """B1 P3-3: 360度凍結→一斉スナップ狙い＋外周波(完璧な1拍で鏡を張れ)"""
    T = p(L, 194, 164, 144, 126)
    snap = [
        S(0.52, N(L, 0.06), trans="quad", ease="out"),
        S(p(L, 0.52, 0.44, 0.38, 0.32), N(L, 0.06), trans="linear"),
        S(0.38, N(L, 4.1), turn="aim", trans="quad", ease="in"),
    ]
    ring = B(
        T, 16, 2, p(L, 76, 64, 56, 48),
        bullet=RED, aim_at_player=False,
        bullet_count=p(L, 14, 20, 26, 32), spread_angle=360.0,
        rotate_per_shot=7.5, spawn_radius=34.0, bullet_speed=N(L, 3.8), motion=snap,
    )
    wave = B(
        T, 10, p(L, 5, 7, 8, 10), p(L, 32, 22, 16, 12),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 12, 16, 20, 24), spread_angle=360.0,
        rotate_per_shot=11.0, spawn_radius=20.0, bullet_speed=N(L, 2.35),
    )
    return _sync(L, [ring, wave])


# ================================================================
# BOSS 2: 超高速殲滅機動翼「クリムゾン・ヴァルキリー」
# テーマ: 赤いむち・紫のはさみ・赤い稲妻・戻る鎖 + 後半レーザー＆歯車ビット(8基)
# ================================================================

def br2_p1_twin_whip(L):
    """B2 P1-1: 二連赤いむち×青波紋(斜め鏡で穂先をボスへ収束反射)"""
    T = p(L, 224, 196, 176, 160)
    k = p(L, 14, 18, 21, 24)

    def whip(s, d):
        return B(
            T, d, k, 3,
            bullet=RED, aim_at_player=False,
            base_angle=float(s * 54.0),
            rotate_per_shot=round(-s * (72.0 / max(k - 1, 1)), 2),
            rotate_accel=round(-s * 0.24, 3),
            line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.17,
            muzzle_offsets=[(s * 82.0, 14.0)], bullet_speed=N(L, 2.75),
        )

    ripple = B(
        T, 10, p(L, 4, 5, 6, 7), p(L, 44, 32, 24, 19),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 12, 16, 20, 24), spread_angle=360.0,
        rotate_per_shot=8.5, spawn_radius=18.0, bullet_speed=N(L, 2.1),
    )
    return _sync(L, [whip(-1, 12), whip(1, 12 + T // 2), ripple])


def br2_p1_scissor_curtain(L):
    """B2 P1-2: 初代6面『紫のはさみ』× 自機狙い列(閉じる前に抜けるか大円焼却)"""
    T = p(L, 214, 182, 160, 142)
    k = p(L, 12, 16, 18, 20)
    arms = [
        B(
            T, 16, k, 4,
            bullet=VIOLET, aim_at_player=True, aim_once_per_burst=True,
            base_angle=float(s * 68.0),
            rotate_per_shot=round(-s * (62.0 / max(k - 1, 1)), 2),
            line_count=p(L, 1, 2, 2, 3), line_speed_ratio=0.14,
            muzzle_offsets=[(s * 66.0, 12.0)], bullet_speed=N(L, 3.0),
        )
        for s in (-1, 1)
    ]
    center = B(
        T, 20, p(L, 6, 8, 10, 12), 6,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=2, parallel_spacing=18.0, bullet_speed=N(L, 3.2),
    )
    graze = B(
        T, 96, 3, 18,
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 14, 18, 22, 26), spread_angle=360.0,
        rotate_per_shot=9.0, bullet_speed=N(L, 2.0),
    )
    return _sync(L, arms + [center, graze])


def br2_p1_twist_bloom(L):
    """B2 P1-3: ねじれ檻の花(遅＝大円BURN vs 速＝鏡返し二択)"""
    T = p(L, 218, 186, 164, 146)
    rn = p(L, 16, 22, 26, 30)
    tl = [S(0.6, N(L, 0.2), trans="sine", ease="out"), S(0.32, N(L, 0.2), turn="add", angle=38.0, trans="linear"), S(0.5, N(L, 2.85), trans="quad", ease="in")]
    tr = [S(0.6, N(L, 0.2), trans="sine", ease="out"), S(0.32, N(L, 0.2), turn="add", angle=-38.0, trans="linear"), S(0.5, N(L, 2.85), trans="quad", ease="in")]
    c1 = B(T, 14, 2, p(L, 74, 62, 54, 46), bullet=PINK, aim_at_player=False, bullet_count=rn, spread_angle=360.0, spawn_radius=28.0, bullet_speed=N(L, 3.5), motion=tl)
    c2 = B(T, 14 + p(L, 36, 30, 26, 22), 2, p(L, 74, 62, 54, 46), bullet=VIOLET, aim_at_player=False, bullet_count=rn, spread_angle=360.0, base_angle=round(90.0 / rn, 2), spawn_radius=28.0, bullet_speed=N(L, 3.5), motion=tr)
    snap = [S(0.56, N(L, 0.08), trans="quad", ease="out"), S(0.45, N(L, 0.08), trans="linear"), S(0.4, N(L, 3.55), turn="aim", trans="quad", ease="in")]
    sr = B(T, p(L, 92, 78, 68, 60), 1, 10, bullet=RED, aim_at_player=False, bullet_count=p(L, 12, 16, 20, 24), spread_angle=360.0, spawn_radius=34.0, bullet_speed=N(L, 3.6), motion=snap)
    return _sync(L, [c1, c2, sr])


def br2_p2_lightning_whip(L):
    """B2 P2-1: ケツイ最終『赤い稲妻』× レーザー連携(稲妻の折れ曲がりを読んで鏡!)"""
    T = p(L, 204, 174, 152, 134)
    k = p(L, 14, 18, 22, 26)
    bolts = [
        B(
            T, 14 + (i % 2) * p(L, 44, 36, 30, 26), k, 3,
            bullet=RED, aim_at_player=False, base_angle=0.0,
            rotate_per_shot=round(-s * 1.4, 2), rotate_accel=round(-s * 0.32, 3),
            muzzle_offsets=[(x, 18.0)], bullet_speed=N(L, 3.1),
        )
        for i, (x, s) in enumerate([(-112.0, -1), (-42.0, -1), (42.0, 1), (112.0, 1)])
    ]
    mist = B(
        T, 10, p(L, 6, 8, 10, 12), p(L, 28, 20, 14, 10),
        bullet=BLUE, aim_at_player=False, bullet_count=p(L, 5, 7, 9, 11),
        spread_angle=150.0, random_angle=14.0, random_seed=19, bullet_speed=N(L, 2.05),
    )
    return _sync(L, bolts + [mist])


def br2_p2_spiral_ropes(L):
    """B2 P2-2: 巻きつく双子渦×加速2色大輪(渦でグレイズ→加速輪でイグナイト!)"""
    T = p(L, 204, 176, 154, 136)
    e = p(L, 5, 4, 4, 3)
    cnt = max(int((T - 30) // e), 12)
    swirls = [
        B(
            T, 12, cnt, e,
            bullet=VIOLET, aim_at_player=False,
            base_angle=s * 70.0, rotate_per_shot=round(-s * 9.5, 2),
            reverse_every_shots=max(cnt // 2, 6),
            line_count=2, line_speed_ratio=0.18,
            muzzle_offsets=[(s * 68.0, 16.0)], bullet_speed=N(L, 2.7),
        )
        for s in (-1, 1)
    ]
    burst = B(
        T, 24, p(L, 3, 4, 5, 6), p(L, 46, 36, 28, 20),
        bullet=RED, aim_at_player=False,
        bullet_count=p(L, 14, 20, 24, 28), spread_angle=360.0,
        rotate_per_shot=9.0, bullet_speed=N(L, 2.3),
        motion=[S(0.95, N(L, 4.4), trans="quad", ease="in")],
    )
    return _sync(L, swirls + [burst])


def br2_p2_claw_storm(L):
    """B2 P2-3: ケツイ4面『青い爪』× 壊せる分裂爆弾(焼き撃ちで爆弾処理!)"""
    T = p(L, 212, 180, 158, 140)
    claws = [
        B(
            T, 12 + (s > 0) * 18, p(L, 4, 5, 6, 7), p(L, 36, 28, 22, 18),
            bullet=BLUE, aim_at_player=False, base_angle=s * 34.0,
            bullet_count=p(L, 4, 6, 7, 8), spread_angle=44.0,
            line_count=3, line_speed_ratio=0.12,
            muzzle_offsets=[(s * 86.0, 12.0)], bullet_speed=N(L, 2.95),
            motion=[S(0.9, N(L, 3.2), av=float(-s * 24.0))],
        )
        for s in (-1, 1)
    ]
    burst = P(bullet=RED, aim_at_player=False, bullet_count=p(L, 8, 12, 14, 16), spread_angle=360.0, bullet_speed=N(L, 3.0))
    bombs = B(
        T, 24, 2, p(L, 88, 74, 64, 56),
        bullet=SPIKY, aim_at_player=True, bullet_count=3, spread_angle=48.0,
        bullet_speed=N(L, 2.1), break_hp=p(L, 18, 26, 34, 42),
        split_time=p(L, 1.85, 1.65, 1.5, 1.35), split_follow_direction=False, split=burst,
    )
    return _sync(L, claws + [bombs])


def br2_p3_hibachi_gears(L):
    """B2 P3-1: 歯車ビット8基展開＋火蜂『花びらの輪』(超高密度稼ぎ＆捌き)"""
    T = p(L, 192, 162, 142, 126)
    e = p(L, 10, 8, 7, 6)
    petals = B(
        T, 12, max(int((T - 28) // e), 8), e,
        bullet=PINK, aim_at_player=False,
        bullet_count=p(L, 14, 20, 26, 30), spread_angle=360.0,
        rotate_per_shot=5.8, reverse_every_shots=10,
        spawn_radius=20.0, bullet_speed=N(L, 3.05),
    )
    fan = B(
        T, 20, p(L, 3, 4, 5, 6), p(L, 48, 36, 28, 20),
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 7, 11, 13, 15), spread_angle=84.0,
        bullet_speed=N(L, 3.4),
    )
    return _sync(L, [petals, fan])


def br2_p3_valkyrie_cross(L):
    """B2 P3-2: ケツイ5面『青い十字と戻る鎖』＋両翼極太レーザー連携"""
    T = p(L, 196, 168, 148, 130)
    cross = B(
        T, 10, p(L, 6, 8, 10, 12), p(L, 26, 18, 14, 10),
        bullet=BLUE, aim_at_player=False, bullet_count=4, spread_angle=360.0,
        rotate_per_shot=13.0, line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.14,
        bullet_speed=N(L, 3.15),
    )
    ret_m = [
        S(0.65, N(L, 0.3), trans="quad", ease="out"),
        S(0.4, N(L, 0.3), trans="linear"),
        S(0.45, N(L, 3.8), turn="aim", trans="quad", ease="in"),
    ]
    chains = B(
        T, 18, p(L, 4, 6, 7, 8), 5,
        bullet=RED, aim_at_player=False, bullet_count=4, spread_angle=360.0,
        base_angle=45.0, spawn_radius=26.0, bullet_speed=N(L, 3.5), motion=ret_m,
    )
    return _sync(L, [cross, chains])


def br2_p3_doom_streamers(L):
    """B2 P3-3: ドゥーム発狂『赤青の流れ』アレンジ(親弾から横加速する針の帯)"""
    T = p(L, 192, 164, 144, 128)
    needle_m = [S(0.95, N(L, 4.4), trans="quad", ease="in")]
    child_l = P(bullet=BLUE, aim_at_player=False, base_angle=-90.0, bullet_count=p(L, 2, 3, 3, 4), parallel_spacing=15.0, bullet_speed=N(L, 1.3), motion=needle_m)
    child_r = P(bullet=RED, aim_at_player=False, base_angle=90.0, bullet_count=p(L, 2, 3, 3, 4), parallel_spacing=15.0, bullet_speed=N(L, 1.3), motion=needle_m)
    p1 = B(
        T, 10, p(L, 6, 8, 10, 12), p(L, 24, 18, 14, 10),
        bullet=BLUE, aim_at_player=False, bullet_count=4, spread_angle=360.0,
        rotate_per_shot=19.0, bullet_speed=N(L, 3.3),
        split_time=0.45, split_follow_direction=False, split=child_l,
    )
    p2 = B(
        T, 18, p(L, 6, 8, 10, 12), p(L, 24, 18, 14, 10),
        bullet=RED, aim_at_player=False, bullet_count=4, spread_angle=360.0,
        rotate_per_shot=-19.0, bullet_speed=N(L, 3.3),
        split_time=0.45, split_follow_direction=False, split=child_r,
    )
    return _sync(L, [p1, p2])


# ================================================================
# BOSS 3: 自律子機母艦「セラフ・オービタル」
# テーマ: 第1形態から自律6ビット常時展開(ORBIT→WIDE→LISSAJOUS) + 火蜂/ドゥーム融合
# ================================================================

def br3_p1_orbit_petals(L):
    """B3 P1-1: 火蜂『垂れ幕』＋オービタル6ビット(緩やか包囲で稼ぎ＆横払い)"""
    T = p(L, 210, 178, 156, 138)
    mid = B(T, 12, p(L, 3, 4, 5, 6), p(L, 52, 38, 30, 22), bullet=PINK, aim_at_player=False, bullet_count=p(L, 9, 13, 15, 17), spread_angle=110.0, bullet_speed=N(L, 1.95))
    sw_l = B(T, 24, p(L, 3, 4, 5, 6), p(L, 52, 38, 30, 22), bullet=BLUE, aim_at_player=False, base_angle=-28.0, bullet_count=p(L, 6, 9, 11, 13), spread_angle=74.0, bullet_speed=N(L, 2.55))
    sw_r = B(T, 36, p(L, 3, 4, 5, 6), p(L, 52, 38, 30, 22), bullet=BLUE, aim_at_player=False, base_angle=28.0, bullet_count=p(L, 6, 9, 11, 13), spread_angle=74.0, bullet_speed=N(L, 2.55))
    return _sync(L, [mid, sw_l, sw_r])


def br3_p1_dish_bow(L):
    """B3 P1-2: ケツイ最終『皿と赤い弓』(厚い皿の棒を鏡返しすると超火力!)"""
    T = p(L, 206, 176, 154, 136)
    dish = B(
        T, 12, p(L, 3, 4, 5, 6), p(L, 54, 40, 30, 22),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 9, 13, 15, 17), spread_angle=136.0,
        line_count=p(L, 3, 4, 5, 5), line_speed_ratio=0.22,
        bullet_speed=N(L, 2.0),
    )
    bow = B(
        T, 26, p(L, 3, 4, 5, 6), p(L, 54, 40, 30, 22),
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 8, 12, 14, 16), spread_angle=96.0,
        gap_size=22.0, bullet_speed=N(L, 3.15),
    )
    return _sync(L, [dish, bow])


def br3_p1_cage_bloom(L):
    """B3 P1-3: 二重ねじれ檻×ビット連携(低速大円で気持ちよく大量BURN)"""
    T = p(L, 208, 178, 156, 138)
    rn = p(L, 16, 22, 26, 30)
    tl = [S(0.55, N(L, 0.25), trans="sine", ease="out"), S(0.3, N(L, 0.25), turn="add", angle=36.0, trans="linear"), S(0.45, N(L, 2.75), trans="quad", ease="in")]
    tr = [S(0.55, N(L, 0.25), trans="sine", ease="out"), S(0.3, N(L, 0.25), turn="add", angle=-36.0, trans="linear"), S(0.45, N(L, 2.75), trans="quad", ease="in")]
    a = B(T, 12, 2, p(L, 84, 70, 60, 52), bullet=PINK, aim_at_player=False, bullet_count=rn, spread_angle=360.0, spawn_radius=24.0, bullet_speed=N(L, 3.3), motion=tl)
    b = B(T, 12 + p(L, 40, 34, 28, 24), 2, p(L, 84, 70, 60, 52), bullet=VIOLET, aim_at_player=False, bullet_count=rn, spread_angle=360.0, base_angle=8.0, spawn_radius=24.0, bullet_speed=N(L, 3.3), motion=tr)
    return _sync(L, [a, b])


def br3_p2_wide_pinch(L):
    """B3 P2-1: WIDE挟み撃ちビット＋高速赤車線(L字鏡＆縦駆け上がり)"""
    T = p(L, 198, 168, 148, 130)
    le = p(L, 12, 9, 8, 7)
    lanes = B(
        T, 10, max(int((T - 28) // le), 6), le,
        bullet=RED, aim_at_player=False, base_angle=0.0, bullet_count=1,
        muzzle_offsets=[(-118.0, 12.0), (-38.0, 12.0), (38.0, 12.0), (118.0, 12.0)],
        bullet_speed=N(L, 3.1),
    )
    aim = B(
        T, 24, p(L, 4, 5, 6, 7), p(L, 38, 28, 22, 16),
        bullet=PINK, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 4, 6, 7, 8), spread_angle=64.0,
        bullet_speed=N(L, 3.35),
    )
    return _sync(L, [lanes, aim])


def br3_p2_twin_discs(L):
    """B3 P2-2: ドゥーム『赤青の円盤』＋壊せる砲台(円盤の切れ目＋焼き撃ち貫通)"""
    T = p(L, 204, 174, 152, 136)
    disc_b = B(
        T, 10, p(L, 10, 14, 16, 18), 3,
        bullet=BLUE, aim_at_player=False, bullet_count=p(L, 8, 12, 14, 16),
        spread_angle=360.0, rotate_per_shot=6.5,
        bullet_speed=N(L, 2.0), bullet_accel=N(L, 1.8),
    )
    disc_r = B(
        T, 10 + p(L, 72, 60, 52, 46), p(L, 10, 14, 16, 18), 3,
        bullet=RED, aim_at_player=False, bullet_count=p(L, 8, 12, 14, 16),
        spread_angle=360.0, rotate_per_shot=-6.5,
        bullet_speed=N(L, 2.0), bullet_accel=N(L, 1.8),
    )
    pod_burst = P(bullet=PINK, aim_at_player=False, bullet_count=6, spread_angle=360.0, bullet_speed=N(L, 3.0))
    pods = B(
        T, 20, 2, p(L, 86, 72, 62, 54),
        bullet=SPIKY, aim_at_player=False, base_angle=0.0, bullet_count=1,
        muzzle_offsets=[(-90.0, 28.0), (0.0, 38.0), (90.0, 28.0)],
        bullet_speed=N(L, 1.9), break_hp=p(L, 20, 28, 36, 44),
        split_time=1.8, split_follow_direction=False, split=pod_burst,
    )
    return _sync(L, [disc_b, disc_r, pods])


def br3_p2_washer_storm(L):
    """B3 P2-3: 火蜂『三種混合洗濯機』× ビット展開(弾幕の海で稼ぎ続ける!)"""
    T = p(L, 194, 166, 146, 128)
    e = p(L, 10, 8, 7, 6)
    cnt = max(int((T - 26) // e), 8)
    w1 = B(T, 10, cnt, e, bullet=PINK, aim_at_player=False, bullet_count=p(L, 10, 14, 18, 22), spread_angle=360.0, rotate_per_shot=11.0, reverse_every_shots=12, bullet_speed=N(L, 2.7))
    w2 = B(T, 14, cnt, e, bullet=BLUE, aim_at_player=False, bullet_count=p(L, 8, 12, 15, 18), spread_angle=360.0, rotate_per_shot=-13.0, reverse_every_shots=10, bullet_speed=N(L, 3.2))
    return _sync(L, [w1, w2])


def br3_p3_lissajous_web(L):
    """B3 P3-1: 高速リサージュ6ビット＋ドゥーム『波紋』(全方向網を切り開け!)"""
    T = p(L, 188, 160, 140, 124)
    e = p(L, 10, 8, 7, 6)
    cnt = max(int((T - 24) // e), 8)
    rip = B(
        T, 10, cnt, e,
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 16, 22, 26, 32), spread_angle=360.0,
        rotate_per_shot=3.2, spawn_radius=20.0, bullet_speed=N(L, 3.45),
    )
    aim = B(
        T, 20, p(L, 4, 6, 7, 8), p(L, 34, 24, 18, 14),
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 3, 5, 5, 7), spread_angle=44.0,
        line_count=2, line_speed_ratio=0.14, bullet_speed=N(L, 3.65),
    )
    return _sync(L, [rip, aim])


def br3_p3_frozen_supernova(L):
    """B3 P3-2: 360度大凍結扇→一斉スナップ(2段殺意・完璧な1拍で100発超反射!)"""
    T = p(L, 192, 164, 144, 128)
    freeze = [
        S(0.45, N(L, 0.08), trans="quad", ease="out"),
        S(p(L, 0.56, 0.46, 0.40, 0.34), N(L, 0.08), trans="linear"),
        S(0.36, N(L, 4.2), trans="quad", ease="in"),
    ]
    snap = [
        S(0.5, N(L, 0.06), trans="quad", ease="out"),
        S(p(L, 0.52, 0.42, 0.36, 0.30), N(L, 0.06), trans="linear"),
        S(0.36, N(L, 4.35), turn="aim", trans="quad", ease="in"),
    ]
    nova = B(
        T, 10, 2, p(L, 74, 62, 54, 46),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 20, 28, 34, 40), spread_angle=360.0,
        rotate_per_shot=6.0, spawn_radius=24.0, bullet_speed=N(L, 3.7), motion=freeze,
    )
    sn = B(
        T, 38, 2, p(L, 74, 62, 54, 46),
        bullet=RED, aim_at_player=False,
        bullet_count=p(L, 12, 18, 22, 28), spread_angle=360.0,
        spawn_radius=32.0, bullet_speed=N(L, 3.6), motion=snap,
    )
    return _sync(L, [nova, sn])


def br3_p3_final_seraph(L):
    """B3 P3-3: 火蜂最終『花びらの輪』× ドゥーム『赤い星』× 全ビット斉射"""
    T = p(L, 188, 160, 140, 124)
    e = p(L, 9, 7, 6, 5)
    cnt = max(int((T - 24) // e), 10)
    petals = B(
        T, 10, cnt, e,
        bullet=PINK, aim_at_player=False,
        bullet_count=p(L, 16, 22, 28, 34), spread_angle=360.0,
        rotate_per_shot=6.4, spawn_radius=20.0, bullet_speed=N(L, 3.15),
    )
    star = B(
        T, 14, max(cnt // 2, 6), e * 2,
        bullet=RED, aim_at_player=False,
        bullet_count=4, spread_angle=360.0,
        rotate_per_shot=-5.2, reverse_every_shots=10,
        line_count=2, line_speed_ratio=0.14, bullet_speed=N(L, 3.8),
    )
    return _sync(L, [petals, star])


# ================================================================
# ビット用弾幕(歯車ビット & セラフ自律6ビット)
# ================================================================

def br_gear_needle_slow(L):
    """B1 P3 歯車ビット(6基): 外向き揺れ針(グレイズ源)"""
    return Q(
        L, start_delay=0.15, shot_count=30,
        interval=F(p(L, 34, 24, 18, 14)), pause=F(p(L, 34, 24, 18, 14)),
        aim_at_player=False, base_angle=62.0, angle_wave_amplitude=36.0, angle_wave_shots=16,
        bullet=BLUE, bullet_speed=N(L, 2.85),
    )


def br_gear_needle_fast(L):
    """B2 P3 歯車ビット(8基): 高速外向き揺れ針"""
    return Q(
        L, start_delay=0.1, shot_count=36,
        interval=F(p(L, 28, 19, 15, 11)), pause=F(p(L, 28, 19, 15, 11)),
        aim_at_player=False, base_angle=70.0, angle_wave_amplitude=42.0, angle_wave_shots=18,
        bullet=RED, bullet_speed=N(L, 3.45),
    )


def br3_bit_p1(L):
    """B3 ビット P1: 緩やかな下向き青針(グレイズ稼ぎやすい)"""
    return Q(
        L, start_delay=0.4, shot_count=4, interval=F(p(L, 38, 28, 22, 18)), pause=F(p(L, 58, 44, 34, 26)),
        aim_at_player=False, base_angle=0.0, bullet_count=p(L, 1, 2, 2, 3), spread_angle=16.0,
        bullet=BLUE, bullet_speed=N(L, 2.2),
    )


def br3_bit_p2(L):
    """B3 ビット P2 (WIDE挟み): 内向き斜めクロス針"""
    return Q(
        L, start_delay=0.3, shot_count=5, interval=F(p(L, 28, 20, 16, 13)), pause=F(p(L, 48, 36, 28, 22)),
        aim_at_player=True, aim_once_per_burst=True, bullet_count=p(L, 2, 3, 3, 4), spread_angle=22.0,
        bullet=PINK, bullet_speed=N(L, 2.75),
    )


def br3_bit_p3(L):
    """B3 ビット P3 (LISSAJOUS包囲): 3方向高速交差針"""
    return Q(
        L, start_delay=0.2, shot_count=6, interval=F(p(L, 24, 17, 14, 11)), pause=F(p(L, 40, 30, 24, 18)),
        aim_at_player=True, aim_once_per_burst=True, bullet_count=p(L, 3, 3, 4, 5), spread_angle=34.0,
        bullet=RED, bullet_speed=N(L, 3.15),
    )


# ================================================================
# カウンター大技用弾幕(各ボス共通の「残留弾＋軽い牽制＋カウンター弾」3点セット)
# ================================================================

def br_cs_residual(L):
    """カウンター大技: ゆっくり広がる残留青リング(自分からグレイズしてゲージ稼ぎ!)"""
    return Q(
        L, start_delay=0.5, shot_count=4, interval=0.18, pause=p(L, 1.35, 1.15, 0.95, 0.8),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 18, 24, 28, 34), spread_angle=360.0,
        rotate_per_shot=6.5, bullet_speed=p(L, 62.0, 68.0, 74.0, 82.0),
    )


def br_cs_light_aim(L):
    """カウンター大技: 避けつつ緊張感を保つ軽い牽制針"""
    return Q(
        L, start_delay=1.1, shot_count=3, interval=0.16, pause=p(L, 2.2, 1.8, 1.45, 1.2),
        bullet=PINK, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 3, 3, 5, 5), spread_angle=44.0,
        bullet_speed=N(L, 2.5),
    )


def br_cs_counter_orb(L):
    """カウンター大技: 予告付き巨大緑カウンター弾(鏡で返してCOUNTER BREAK!)"""
    return Q(
        L, start_delay=1.6, shot_count=1, interval=0.1, pause=p(L, 3.0, 2.7, 2.4, 2.1),
        warning_time=0.75,
        bullet=GIANT_GREEN, aim_at_player=True,
        bullet_count=p(L, 1, 1, 2, 2), spread_angle=22.0,
        bullet_speed=p(L, 88.0, 96.0, 106.0, 118.0),
        counter_hp_ratio=0.08, bullet_scale=2.4,
    )


def br_cs_counter_barrage(L):
    """カウンター大技(ボス3最終): 3方向巨大カウンター弾(一気に返してフィニッシュ!)"""
    return Q(
        L, start_delay=1.4, shot_count=1, interval=0.1, pause=p(L, 2.8, 2.5, 2.2, 1.9),
        warning_time=0.75,
        bullet=GIANT_GREEN, aim_at_player=True,
        bullet_count=p(L, 2, 3, 3, 4), spread_angle=42.0,
        bullet_speed=p(L, 92.0, 102.0, 112.0, 124.0),
        counter_hp_ratio=0.09, bullet_scale=2.2,
    )


ALL = [
    # Boss 1 (9 patterns)
    br1_p1_frozen_wall, br1_p1_brick_lanes, br1_p1_breakable_pods,
    br1_p2_red_avalanche, br1_p2_cross_freeze, br1_p2_pod_fortress,
    br1_p3_gear_fortress, br1_p3_crimson_anvil, br1_p3_mirror_judgement,
    # Boss 2 (9 patterns)
    br2_p1_twin_whip, br2_p1_scissor_curtain, br2_p1_twist_bloom,
    br2_p2_lightning_whip, br2_p2_spiral_ropes, br2_p2_claw_storm,
    br2_p3_hibachi_gears, br2_p3_valkyrie_cross, br2_p3_doom_streamers,
    # Boss 3 (9 patterns)
    br3_p1_orbit_petals, br3_p1_dish_bow, br3_p1_cage_bloom,
    br3_p2_wide_pinch, br3_p2_twin_discs, br3_p2_washer_storm,
    br3_p3_lissajous_web, br3_p3_frozen_supernova, br3_p3_final_seraph,
    # Bits (5 patterns)
    br_gear_needle_slow, br_gear_needle_fast, br3_bit_p1, br3_bit_p2, br3_bit_p3,
    # Counter Spells (4 patterns)
    br_cs_residual, br_cs_light_aim, br_cs_counter_orb, br_cs_counter_barrage,
]

if __name__ == "__main__":
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    for f in ALL:
        if only in f.__name__:
            hard = f(2)
            hard.update(easy=f(0), normal=f(1), another=f(3))
            print(write(OUT + f.__name__ + ".tres", hard))
