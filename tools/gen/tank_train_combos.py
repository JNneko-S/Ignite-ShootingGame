"""戦車＆列車ボス向け コンビネーション弾幕 6セット(全4難易度)生成スクリプト。
Run: python tools/gen/tank_train_combos.py [名前の一部]
出力: Resources/ShotPatterns/TankTrain/*.tres
確認: tools/tank_train_combo_test.tscn を F6 で実行(PgUp/PgDn or F1-F6 で 6セット切替)。

設計テーマ:
  - 戦車1(F1)は「ステージ1ボス」を明確に意識した易しめ・読みやすい導入コンビネーション。
  - 列車(F4-F6)は2面本編と同じ縦長多砲台構造＋「一番下の貨物(W2)→中段(W1)→先頭(W0)へ下から順に破壊」仕様。
    左右砲台を器用に使い、「あえて上へ撃って大きくカーブして戻ってから花火破裂」「上空で静止して自機狙い急降下」
    「左右外回しからの挟み撃ちピンサー」など、砲台配置ならではの立体コンビネーションを組む。
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, S, write
from cave import BLUE, Q, RED, F, p
from cave_dfk import N, PINK, VIOLET
from cave_ddp import B as _B_raw, _sync

OUT = "res://Resources/ShotPatterns/TankTrain/"
SPIKY = "E_Spiky_Split"
FLAMY = "E_medium_flamy"
GREEN = "E_Green_Curve"


def B(T, d, n, i, **kw):
    max_n = max(int((T - d - 4) // max(i, 1)), 1)
    return _B_raw(T, d, min(n, max_n), i, **kw)


# ================================================================
# TANK COMBO 1: 鉄壁クロスゲート [1面ボス基準・導入コンビネーション]
# ステージ1の難易度に合わせて、隙間広め・弾速控えめ・凍結ため長め(0.78s)に調整。
# 副砲の緩やかな青紫カーテンでグレイズを稼ぎ、主砲の凍結赤扇を横払い鏡で返す快感を1面で教える!
# ================================================================

def tc1_main(L):
    """戦車1 主砲(1面基準): 長めの凍結ため(0.78s)の赤扇＋控えめな自機狙い2連"""
    T = p(L, 256, 224, 194, 168)
    freeze = [
        S(0.45, N(L, 0.10), trans="quad", ease="out"),
        S(p(L, 0.90, 0.78, 0.64, 0.52), N(L, 0.10), trans="linear"),
        S(0.45, N(L, 2.85), trans="quad", ease="in"),
    ]
    cannon = B(
        T, 24, p(L, 2, 2, 3, 3), p(L, 20, 16, 13, 11),
        bullet=RED, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 5, 8, 10, 13), spread_angle=p(L, 54.0, 68.0, 76.0, 84.0),
        rotate_per_shot=4.0, reverse_every_shots=1,
        bullet_speed=N(L, 2.75), motion=freeze,
    )
    needle = B(
        T, p(L, 152, 134, 116, 98), 2, 14,
        bullet=FLAMY, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 2, 2, 3, 4), spread_angle=20.0,
        bullet_speed=N(L, 2.45),
    )
    return _sync(L, [cannon, needle])


def _tc1_sub(L, side):
    """戦車1 左右副砲(1面基準): 間隔ゆったり・隙間広めの青紫カーブカーテン(グレイズ源)"""
    T = p(L, 256, 224, 194, 168)
    bend = [
        S(0.65, N(L, 1.30), trans="sine", ease="out"),
        S(0.55, N(L, 1.95), turn="add", angle=float(-side * 18.0), trans="quad", ease="in"),
    ]
    curtain = B(
        T, 12 + (side > 0) * 24, p(L, 3, 4, 6, 7), p(L, 54, 42, 28, 22),
        bullet=BLUE if side < 0 else VIOLET, aim_at_player=False,
        base_angle=float(side * 30.0),
        bullet_count=p(L, 2, 3, 4, 5), spread_angle=34.0,
        bullet_speed=N(L, 1.85), motion=bend,
    )
    return _sync(L, [curtain])


def tc1_sub_l(L): return _tc1_sub(L, -1)
def tc1_sub_r(L): return _tc1_sub(L, 1)


# ================================================================
# TANK COMBO 2: 重装ビヨンド・レイヤー (中盤〜後半戦車)
# ================================================================

def tc2_main(L):
    """戦車2 主砲: 遅く濃いピンク曼荼羅リング(大復活6面風・低速大円の稼ぎ場)"""
    T = p(L, 214, 184, 162, 142)
    layer_m = [
        S(0.65, N(L, 1.15), trans="sine", ease="out"),
        S(0.85, N(L, 2.05), trans="linear"),
    ]
    mandala = B(
        T, 10, p(L, 4, 5, 6, 7), p(L, 44, 34, 26, 20),
        bullet=PINK, aim_at_player=False,
        bullet_count=p(L, 16, 22, 26, 32), spread_angle=360.0,
        rotate_per_shot=8.0, spawn_radius=24.0,
        bullet_speed=N(L, 2.4), motion=layer_m,
    )
    inner = B(
        T, 24, p(L, 3, 4, 5, 6), p(L, 48, 36, 28, 22),
        bullet=VIOLET, aim_at_player=False,
        bullet_count=p(L, 10, 14, 18, 22), spread_angle=360.0,
        rotate_per_shot=-11.0, spawn_radius=18.0,
        bullet_speed=N(L, 1.85),
    )
    return _sync(L, [mandala, inner])


def _tc2_sub(L, side):
    """戦車2 左右副砲: 高速赤くさび3連＋壊せる地雷弾(焼き撃ちで副砲ごと貫通!)"""
    T = p(L, 214, 184, 162, 142)
    wedge = B(
        T, 26 + (side > 0) * p(L, 52, 44, 38, 32), p(L, 3, 4, 5, 5), 6,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 2, 3, 3, 4), parallel_spacing=13.0,
        line_count=2, line_speed_ratio=0.16,
        bullet_speed=N(L, 3.65),
    )
    mine_burst = P(
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 6, 8, 10, 12), spread_angle=360.0,
        bullet_speed=N(L, 2.7),
    )
    mine = B(
        T, 14 + (side > 0) * p(L, 64, 54, 46, 40), 1, 10,
        bullet=SPIKY, aim_at_player=False, base_angle=float(-side * 12.0),
        bullet_count=1, bullet_speed=N(L, 1.85),
        break_hp=p(L, 18, 24, 30, 38),
        split_time=p(L, 2.2, 1.95, 1.75, 1.55),
        split_follow_direction=False, split=mine_burst,
    )
    return _sync(L, [wedge, mine])


def tc2_sub_l(L): return _tc2_sub(L, -1)
def tc2_sub_r(L): return _tc2_sub(L, 1)


# ================================================================
# TANK COMBO 3: レーザー圧殺＆逆流砲撃
# ================================================================

def tc3_main(L):
    """戦車3 主砲: 狭まった中央へ叩き込む赤い塊＋スナップ紫針"""
    T = p(L, 210, 178, 156, 138)
    mass = B(
        T, 44, p(L, 5, 7, 9, 10), 3,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 4, 5, 6, 7), parallel_spacing=13.5,
        bullet_speed=N(L, 3.95),
    )
    snap = [
        S(0.48, N(L, 0.1), trans="quad", ease="out"),
        S(0.45, N(L, 0.1), trans="linear"),
        S(0.40, N(L, 3.65), turn="aim", trans="quad", ease="in"),
    ]
    ring = B(
        T, 14, 1, 10,
        bullet=VIOLET, aim_at_player=False,
        bullet_count=p(L, 10, 14, 18, 22), spread_angle=360.0,
        spawn_radius=26.0, bullet_speed=N(L, 3.1), motion=snap,
    )
    return _sync(L, [mass, ring])


def _tc3_sub(L, side):
    """戦車3 左右副砲: レーザー周辺に漂う遅い青弾(レーザー相殺前のグレイズ補充源)"""
    T = p(L, 210, 178, 156, 138)
    graze = B(
        T, 12 + (side > 0) * 20, p(L, 4, 5, 6, 7), p(L, 38, 28, 22, 16),
        bullet=BLUE, aim_at_player=False, base_angle=float(-side * 16.0),
        bullet_count=p(L, 3, 4, 5, 6), spread_angle=48.0,
        bullet_speed=N(L, 1.8),
    )
    return _sync(L, [graze])


def tc3_sub_l(L): return _tc3_sub(L, -1)
def tc3_sub_r(L): return _tc3_sub(L, 1)


# ================================================================
# TRAIN COMBO 1 (F4): 上空ブーメラン花火＆挟み撃ちピンサー
# 2面同仕様(中央縦列車: W2 最下貨物 → W1 中段貨物 → W0 先頭機関車)。
#   W2 左右砲台: あえて斜め上(±132度)へ打ち上げ → 大きく外回りUターンカーブ → 下へ戻って花火破裂!
#   W1 左右砲台: 外へ膨らんで内側へ絞り込む挟み撃ちカーブ(ピンサー)!
#   W0 先頭主砲: 挟み撃ちの間を縫う自機狙い3連赤針＋遅青リング(グレイズ源)
# ================================================================

def _tr1_w2(L, side):
    """列車1 最下貨物(W2) 左右砲台: 斜め上打ち上げ→Uターンカーブ降下→8方向花火破裂!"""
    T = p(L, 232, 198, 174, 154)
    # side=-1(左): base=+134°(左上), av=-132°/s で外回りUターン→下右へ降下
    # side=+1(右): base=-134°(右上), av=+132°/s で外回りUターン→下左へ降下
    arc = [
        S(0.55, N(L, 2.35), trans="sine", ease="out", av=float(side * 128.0)),
        S(0.65, N(L, 1.55), trans="sine", ease="out", av=float(side * 112.0)),
    ]
    firework = P(
        bullet=PINK if side < 0 else BLUE, aim_at_player=False,
        bullet_count=p(L, 6, 8, 10, 12), spread_angle=360.0,
        bullet_speed=N(L, 2.25),
    )
    launch = B(
        T, 14 + (side > 0) * p(L, 34, 28, 24, 20), p(L, 2, 3, 3, 4), p(L, 48, 38, 30, 24),
        bullet=SPIKY, aim_at_player=False, base_angle=float(-side * 134.0),
        bullet_count=p(L, 1, 2, 2, 3), spread_angle=16.0,
        bullet_speed=N(L, 3.0), motion=arc,
        split_time=1.18, split_follow_direction=False, split=firework,
    )
    return _sync(L, [launch])


def tr1_w2_l(L): return _tr1_w2(L, -1)
def tr1_w2_r(L): return _tr1_w2(L, 1)


def _tr1_w1(L, side):
    """列車1 中段貨物(W1) 左右砲台: 外へ広げて内側へ絞る挟み撃ちピンサー弾!"""
    T = p(L, 232, 198, 174, 154)
    # side=-1(左): base=+66°(左下外) → av=-62°/s で右下(中央)へ絞り込む
    pincer_m = [
        S(0.65, N(L, 2.2), trans="sine", ease="out", av=float(side * 66.0)),
        S(0.65, N(L, 2.9), trans="quad", ease="in", av=float(side * 34.0)),
    ]
    pincer = B(
        T, 18 + (side > 0) * 18, p(L, 4, 5, 6, 7), p(L, 42, 32, 24, 18),
        bullet=GREEN, aim_at_player=False, base_angle=float(-side * 66.0),
        bullet_count=p(L, 2, 3, 4, 4), spread_angle=22.0,
        line_count=2, line_speed_ratio=0.14,
        bullet_speed=N(L, 2.75), motion=pincer_m,
    )
    return _sync(L, [pincer])


def tr1_w1_l(L): return _tr1_w1(L, -1)
def tr1_w1_r(L): return _tr1_w1(L, 1)


def tr1_w0_main(L):
    """列車1 先頭主砲(W0): 挟み撃ちの切れ目を突く自機狙い3連赤針＋遅青リング"""
    T = p(L, 232, 198, 174, 154)
    aim = B(
        T, 44, p(L, 3, 4, 5, 6), p(L, 48, 36, 28, 22),
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 2, 3, 3, 5), spread_angle=28.0,
        bullet_speed=N(L, 2.85),
    )
    ring = B(
        T, 16, p(L, 2, 3, 4, 5), p(L, 76, 56, 42, 32),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 10, 14, 18, 22), spread_angle=360.0,
        rotate_per_shot=9.0, bullet_speed=N(L, 1.7),
    )
    return _sync(L, [aim, ring])


# ================================================================
# TRAIN COMBO 2 (F5): 上空折り返しスナップ＆交差レーザー挟撃
#   W2 左右砲台: あえて斜め上へ高速打ち上げ → 上空で0.5sピタッと静止 → 自機へ一斉スナップ急降下!
#   W1 中段貨物: 左右ハの字レーザー＋中央砲台からS字蛇行する青紫波!
#   W0 先頭主砲: 新約大復活6面風・遅いピンク曼荼羅(レーザー相殺＆大円稼ぎ!)
# ================================================================

def _tr2_w2(L, side):
    """列車2 最下貨物(W2) 左右砲台: 上空へ打ち上げ→静止→一斉自機狙い急降下(横払い鏡で全反射!)"""
    T = p(L, 218, 188, 166, 146)
    sky_snap = [
        S(0.46, N(L, 0.08), trans="quad", ease="out", av=float(side * 42.0)),
        S(p(L, 0.58, 0.48, 0.40, 0.34), N(L, 0.08), trans="linear"),
        S(0.42, N(L, 3.65), turn="aim", trans="quad", ease="in"),
    ]
    sn = B(
        T, 12 + (side > 0) * p(L, 42, 36, 30, 26), p(L, 2, 3, 3, 4), p(L, 22, 18, 15, 13),
        bullet=RED, aim_at_player=False, base_angle=float(-side * 130.0),
        bullet_count=p(L, 3, 4, 5, 6), spread_angle=30.0,
        bullet_speed=N(L, 3.45), motion=sky_snap,
    )
    return _sync(L, [sn])


def tr2_w2_l(L): return _tr2_w2(L, -1)
def tr2_w2_r(L): return _tr2_w2(L, 1)


def tr2_w1_mid(L):
    """列車2 中段(W1) 中央砲台: 左右レーザーの間をS字蛇行する青紫の帯"""
    T = p(L, 218, 188, 166, 146)
    e = p(L, 12, 9, 7, 6)
    snake = B(
        T, 10, max(int((T - 30) // e), 6), e,
        bullet=VIOLET, aim_at_player=False, base_angle=0.0,
        bullet_count=p(L, 2, 3, 3, 4), parallel_spacing=18.0,
        angle_wave_amplitude=28.0, angle_wave_shots=18,
        bullet_speed=N(L, 2.35),
    )
    return _sync(L, [snake])


def tr2_w0_main(L):
    """列車2 先頭主砲(W0): 遅いピンク曼荼羅(大復活6面風・大円焼却の絶好の稼ぎ場)"""
    T = p(L, 218, 188, 166, 146)
    ring = B(
        T, 16, p(L, 3, 4, 5, 6), p(L, 54, 40, 30, 22),
        bullet=PINK, aim_at_player=False,
        bullet_count=p(L, 12, 16, 20, 24), spread_angle=360.0,
        rotate_per_shot=8.5, bullet_speed=N(L, 1.75),
    )
    return _sync(L, [ring])


# ================================================================
# TRAIN COMBO 3 (F6): 暴走特急・壊せる上空花火＆三線路総力戦 (高難度クライマックス!)
#   W2 上段2砲台: 画面内で確実に折り返す壊せる上空花火(高耐久: 焼き撃ち貫通or鏡返し推奨!)＋高速自機狙い赤針!
#   W2 下段2砲台: 外側へ膨らんで中央へ絞り込む紫青ピンサー挟み撃ち(逃走ルートを封鎖!)
#   W1 左右＆中央: 高密度8の字赤青交差＋上空スナップ急降下＋中央薙ぎ払いレーザー!
#   W0 先頭主砲: 上空ブーメラン凍結扇＋自機狙い高速赤束＋CAVE風逆回転渦(先頭総力戦!)
# ================================================================

def _tr3_w2(L, side):
    """列車3 最下貨物(W2) 上段左右砲台: 画面内Uターン壊せる花火(高耐久・高密度破裂)＋高速自機狙い赤針"""
    T = p(L, 184, 152, 132, 116)
    # base=±114°(斜め上外)＋強カーブ av=±165°/s で上画面外に逃げずプレイヤー上空で一気に折り返して破裂!
    arc = [
        S(0.42, N(L, 2.55), trans="sine", ease="out", av=float(side * 168.0)),
        S(0.50, N(L, 1.85), trans="sine", ease="out", av=float(side * 130.0)),
    ]
    cross = P(
        bullet=FLAMY if side < 0 else BLUE, aim_at_player=False,
        bullet_count=p(L, 6, 8, 10, 12), spread_angle=360.0,
        line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.14,
        bullet_speed=N(L, 3.15),
    )
    pod = B(
        T, 10 + (side > 0) * p(L, 28, 22, 18, 15), p(L, 2, 3, 4, 4), p(L, 54, 42, 32, 26),
        bullet=SPIKY, aim_at_player=False, base_angle=float(-side * 114.0),
        bullet_count=p(L, 2, 2, 3, 3), spread_angle=22.0,
        bullet_speed=N(L, 2.95), motion=arc,
        break_hp=p(L, 34, 48, 62, 78),
        split_time=0.92, split_follow_direction=False, split=cross,
    )
    # 壊せる花火を撃っている間も休ませない高速自機狙い赤針!
    lance = B(
        T, 34 + (side > 0) * p(L, 38, 30, 24, 20), p(L, 3, 4, 5, 6), p(L, 42, 32, 24, 18),
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 3, 4, 5, 6), spread_angle=34.0,
        line_count=2, line_speed_ratio=0.12,
        bullet_speed=N(L, 3.55),
    )
    return _sync(L, [pod, lance])


def tr3_w2_l(L): return _tr3_w2(L, -1)
def tr3_w2_r(L): return _tr3_w2(L, 1)


def _tr3_w2_sub(L, side):
    """列車3 最下貨物(W2) 下段左右砲台: 外へ広げて中央へ絞り込む紫青ピンサー挟み撃ち(グレイズ源＋横逃げ封鎖!)"""
    T = p(L, 184, 152, 132, 116)
    pincer_m = [
        S(0.55, N(L, 2.45), trans="sine", ease="out", av=float(side * 78.0)),
        S(0.55, N(L, 3.25), trans="quad", ease="in", av=float(side * 42.0)),
    ]
    pincer = B(
        T, 16 + (side > 0) * 14, p(L, 5, 7, 8, 10), p(L, 30, 20, 15, 11),
        bullet=VIOLET if side < 0 else BLUE, aim_at_player=False,
        base_angle=float(-side * 72.0),
        bullet_count=p(L, 2, 3, 4, 5), spread_angle=26.0,
        line_count=2, line_speed_ratio=0.14,
        bullet_speed=N(L, 2.85), motion=pincer_m,
    )
    return _sync(L, [pincer])


def tr3_w2_sub_l(L): return _tr3_w2_sub(L, -1)
def tr3_w2_sub_r(L): return _tr3_w2_sub(L, 1)


def _tr3_w1(L, side):
    """列車3 中段貨物(W1) 左右砲台: 高密度8の字交差赤青ピンサー＋急降下スナップ紫弾!"""
    T = p(L, 178, 148, 128, 112)
    fig8 = [
        S(0.52, N(L, 2.75), trans="sine", ease="out", av=float(side * 86.0)),
        S(0.54, N(L, 3.55), trans="quad", ease="in", av=float(-side * 66.0)),
    ]
    cross = B(
        T, 10 + (side > 0) * 10, p(L, 6, 8, 10, 12), p(L, 26, 17, 13, 10),
        bullet=RED if side < 0 else BLUE, aim_at_player=False,
        base_angle=float(-side * 76.0),
        bullet_count=p(L, 3, 4, 5, 6), spread_angle=28.0,
        line_count=2, line_speed_ratio=0.13,
        bullet_speed=N(L, 3.1), motion=fig8,
    )
    # レーザー＆8の字の隙を突く上空スナップ紫弾!
    snap = [
        S(0.40, N(L, 0.1), trans="quad", ease="out", av=float(side * 36.0)),
        S(p(L, 0.44, 0.36, 0.30, 0.24), N(L, 0.1), trans="linear"),
        S(0.36, N(L, 3.95), turn="aim", trans="quad", ease="in"),
    ]
    sn = B(
        T, 44 + (side > 0) * 32, p(L, 2, 3, 3, 4), p(L, 46, 36, 28, 22),
        bullet=VIOLET, aim_at_player=False, base_angle=float(-side * 108.0),
        bullet_count=p(L, 3, 4, 5, 6), spread_angle=34.0,
        bullet_speed=N(L, 3.25), motion=snap,
    )
    return _sync(L, [cross, sn])


def tr3_w1_l(L): return _tr3_w1(L, -1)
def tr3_w1_r(L): return _tr3_w1(L, 1)


def tr3_w0_main(L):
    """列車3 先頭主砲(W0): 画面内ブーメラン凍結扇＋高速5WAY赤槍＋逆回転CAVE渦(総仕上げ!)"""
    T = p(L, 178, 148, 128, 112)
    boom_frz_l = [
        S(0.42, N(L, 2.35), trans="sine", ease="out", av=-165.0),
        S(0.38, N(L, 0.10), trans="quad", ease="out"),
        S(p(L, 0.44, 0.36, 0.30, 0.24), N(L, 0.10), trans="linear"),
        S(0.36, N(L, 4.15), trans="quad", ease="in"),
    ]
    boom_frz_r = [
        S(0.42, N(L, 2.35), trans="sine", ease="out", av=165.0),
        S(0.38, N(L, 0.10), trans="quad", ease="out"),
        S(p(L, 0.44, 0.36, 0.30, 0.24), N(L, 0.10), trans="linear"),
        S(0.36, N(L, 4.15), trans="quad", ease="in"),
    ]
    fl = B(T, 10, p(L, 2, 3, 3, 4), p(L, 62, 46, 36, 28), bullet=BLUE, aim_at_player=False, base_angle=114.0, bullet_count=p(L, 5, 7, 9, 11), spread_angle=44.0, bullet_speed=N(L, 3.15), motion=boom_frz_l)
    fr = B(T, 10, p(L, 2, 3, 3, 4), p(L, 62, 46, 36, 28), bullet=PINK, aim_at_player=False, base_angle=-114.0, bullet_count=p(L, 5, 7, 9, 11), spread_angle=44.0, bullet_speed=N(L, 3.15), motion=boom_frz_r)
    aim = B(T, 30, p(L, 4, 5, 6, 7), p(L, 32, 24, 18, 14), bullet=RED, aim_at_player=True, aim_once_per_burst=True, bullet_count=p(L, 4, 5, 6, 7), spread_angle=42.0, line_count=2, line_speed_ratio=0.12, bullet_speed=N(L, 3.65))
    spiral = B(T, 14, p(L, 6, 8, 10, 12), p(L, 24, 17, 13, 10), bullet=PINK, aim_at_player=False, bullet_count=p(L, 8, 10, 12, 14), spread_angle=360.0, rotate_per_shot=11.0, bullet_speed=N(L, 2.05))
    return _sync(L, [fl, fr, aim, spiral])


ALL = [
    # Tank Combos (9)
    tc1_main, tc1_sub_l, tc1_sub_r,
    tc2_main, tc2_sub_l, tc2_sub_r,
    tc3_main, tc3_sub_l, tc3_sub_r,
    # Train Combos (16) — W2(最下) → W1(中段) → W0(先頭)
    tr1_w2_l, tr1_w2_r, tr1_w1_l, tr1_w1_r, tr1_w0_main,
    tr2_w2_l, tr2_w2_r, tr2_w1_mid, tr2_w0_main,
    tr3_w2_l, tr3_w2_r, tr3_w2_sub_l, tr3_w2_sub_r, tr3_w1_l, tr3_w1_r, tr3_w0_main,
]

if __name__ == "__main__":
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    for f in ALL:
        if only in f.__name__:
            hard = f(2)
            hard.update(easy=f(0), normal=f(1), another=f(3))
            print(write(OUT + f.__name__ + ".tres", hard))
