"""ケツイ / CAVE 系弾幕 × IGNITE 固有システム融合弾幕(試作 5種)。
Run: python tools/gen/cave_ignite_fusion.py [名前の一部]
出力: Resources/ShotPatterns/Cave/igf_*.tres
確認: tools/cave_barrage_view.tscn を F6 で実行し、一覧の末尾(IGNITE融合)へ移動。

設計方針:
  - どの弾幕も NORMAL で通常避け(イグナイト無し)でも抜け道がある正当なSTG弾幕として成立させる。
  - その上で、IGNITE 固有の 4 つの動き(横払い鏡返し / 縦駆け上がり＆L字 / 低速大円焼却 / 焼き撃ち貫通)を
    決めると「一斉逆流」「大BURN」「複数砲台の貫通破壊」が起きる専用のリズムと形状を仕込む。
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, S, write
from cave import BLUE, ONCE, OUT, Q, RED, F, p
from cave_dfk import N, PINK, VIOLET
from cave_ddp import B, _sync


def frozen_mirror_fan(L):
    """凍る鏡扇: ドゥーム『凍る扇』× 横払い鏡返し。
    速く出た青い針扇が画面中段で 0.72秒 ピタッと凍結し、一斉に再加速して降り注ぐ。
    凍結の“ため”を見て下に横払いの鏡を1本敷くと、扇の全弾がそのままボスへ逆流する。"""
    T = p(L, 230, 196, 174, 156)
    fan_n = p(L, 9, 13, 16, 19)
    spread = p(L, 88.0, 108.0, 118.0, 126.0)
    freeze_motion = [
        S(0.42, N(L, 0.12), trans="quad", ease="out"),
        S(p(L, 0.85, 0.72, 0.62, 0.54), N(L, 0.12), trans="linear"),
        S(0.45, N(L, 3.6), trans="quad", ease="in"),
    ]
    fan_main = B(
        T, 18, p(L, 2, 3, 3, 4), p(L, 16, 13, 11, 10),
        bullet=BLUE, aim_at_player=False, base_angle=0.0,
        bullet_count=fan_n, spread_angle=spread,
        rotate_per_shot=4.5, reverse_every_shots=1,
        spawn_radius=18.0, bullet_speed=N(L, 3.5), motion=freeze_motion,
    )
    # 左右の肩から少し遅れて凍る補助扇(横幅を広げて横払い鏡で全部受け止めやすく)
    wings = [
        B(
            T, 44, p(L, 1, 2, 2, 3), 14,
            bullet=PINK, aim_at_player=False, base_angle=-s * 14.0,
            bullet_count=p(L, 5, 7, 9, 10), spread_angle=52.0,
            muzzle_offsets=[(s * 76.0, 6.0)],
            bullet_speed=N(L, 3.1), motion=freeze_motion,
        )
        for s in (-1, 1)
    ]
    # 合間に差し込む遅めの赤い自機狙い2連(グレイズでゲージ補充しやすい)
    aimed = B(
        T, p(L, 128, 112, 100, 90), 2, 14,
        bullet=RED, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 2, 3, 4, 5), spread_angle=22.0,
        bullet_speed=N(L, 2.5),
    )
    return _sync(L, [fan_main] + wings + [aimed])


def cross_lane_pinch(L):
    """交差車線と横帯: ケツイ3面『赤い車線と青い帯』× 縦駆け上がり＆L字鏡。
    4本の赤い縦車線が道を区切り、左右の外側砲口から斜め横へ青い帯が交互に走る。
    車線の間を縦に駆け上がると横帯がボス方向へ反射し、L字に曲がれば縦車線も同時逆流する。"""
    T = p(L, 220, 184, 160, 140)
    lane_every = p(L, 14, 11, 9, 8)
    lane_shots = max(int((T - 44) // lane_every), 4)
    # 4本の赤い縦車線(中央に余裕のある車線幅)
    lanes = B(
        T, 12, lane_shots, lane_every,
        bullet=RED, aim_at_player=False, base_angle=0.0,
        bullet_count=1,
        muzzle_offsets=[(-126.0, 10.0), (-42.0, 10.0), (42.0, 10.0), (126.0, 10.0)],
        bullet_speed=N(L, 2.55),
    )
    # 左右から斜め下へ横切る青い帯(3連・後の弾ほど速いので帯になる)
    band_n = p(L, 3, 4, 5, 6)
    band_line = p(L, 2, 3, 3, 4)
    left_band = B(
        T, 28, p(L, 3, 4, 5, 5), p(L, 28, 22, 18, 15),
        bullet=BLUE, aim_at_player=False, base_angle=-48.0,
        bullet_count=band_n, parallel_spacing=18.0,
        line_count=band_line, line_speed_ratio=0.14,
        muzzle_offsets=[(-148.0, 26.0)],
        bullet_speed=N(L, 2.2),
    )
    right_band = B(
        T, 28 + p(L, 42, 34, 28, 24), p(L, 3, 4, 5, 5), p(L, 28, 22, 18, 15),
        bullet=BLUE, aim_at_player=False, base_angle=48.0,
        bullet_count=band_n, parallel_spacing=18.0,
        line_count=band_line, line_speed_ratio=0.14,
        muzzle_offsets=[(148.0, 26.0)],
        bullet_speed=N(L, 2.2),
    )
    # 締めの薄い自機狙い針(車線移動を促す)
    nudge = B(
        T, T - 46, 2, 10,
        bullet=PINK, aim_at_player=True, aim_once_per_burst=True,
        bullet_count=p(L, 2, 3, 3, 4), parallel_spacing=16.0,
        bullet_speed=N(L, 2.9),
    )
    return _sync(L, [lanes, left_band, right_band, nudge])


def twist_cage_bloom(L):
    """ねじれ檻の花: ドゥーム『ねじれる輪』＋『止まって狙う』× 遅＝大円焼却／速＝鏡返し二択。
    ピンクの輪が減速して±38度ねじれながら再加速し、直後に外周の赤い輪が一瞬止まって自機へ向き直る。
    低速イグナイト(大円)で包囲ごと大BURNするか、向き直る瞬間に速払い鏡で一点逆流させるかを選べる。"""
    T = p(L, 236, 200, 176, 156)
    ring_n = p(L, 14, 20, 24, 28)
    twist_l = [
        S(0.64, N(L, 0.22), trans="sine", ease="out"),
        S(0.36, N(L, 0.22), turn="add", angle=38.0, trans="linear"),
        S(0.55, N(L, 2.7), trans="quad", ease="in"),
    ]
    twist_r = [
        S(0.64, N(L, 0.22), trans="sine", ease="out"),
        S(0.36, N(L, 0.22), turn="add", angle=-38.0, trans="linear"),
        S(0.55, N(L, 2.7), trans="quad", ease="in"),
    ]
    # 交互に逆ねじれする2枚のピンク輪(中段まで広がってから凍結＆ねじれ)
    cage_l = B(
        T, 16, 2, p(L, 78, 64, 56, 48),
        bullet=PINK, aim_at_player=False,
        bullet_count=ring_n, spread_angle=360.0,
        rotate_per_shot=round(180.0 / ring_n, 2),
        spawn_radius=28.0, bullet_speed=N(L, 3.5), motion=twist_l,
    )
    cage_r = B(
        T, 16 + p(L, 38, 32, 28, 24), 2, p(L, 78, 64, 56, 48),
        bullet=VIOLET, aim_at_player=False,
        bullet_count=ring_n, spread_angle=360.0,
        base_angle=round(90.0 / ring_n, 2),
        spawn_radius=28.0, bullet_speed=N(L, 3.5), motion=twist_r,
    )
    # 止まってから自機へ一斉に向き直る赤い針輪(速払い鏡でまとめてボスへ集束反射できる)
    snap_motion = [
        S(0.62, N(L, 0.08), trans="quad", ease="out"),
        S(p(L, 0.60, 0.50, 0.44, 0.38), N(L, 0.08), trans="linear"),
        S(0.42, N(L, 3.4), turn="aim", trans="quad", ease="in"),
    ]
    snap_ring = B(
        T, p(L, 96, 82, 72, 64), 1, 10,
        bullet=RED, aim_at_player=False,
        bullet_count=p(L, 10, 14, 18, 22), spread_angle=360.0,
        spawn_radius=36.0, bullet_speed=N(L, 3.6), motion=snap_motion,
    )
    return _sync(L, [cage_l, cage_r, snap_ring])


def brick_pierce_pods(L):
    """居座る砲台レンガ: 大復活2面『居座るレンガ』× ケツイ4面『舞い落ちる子機』× 焼き撃ち貫通。
    壊せる大型砲台弾(break_hp)が中段に居座り、放置すると縦横の十字針に破裂する。
    炎の跡を通して貫通ショット(焼き撃ち)を撃てば、砲台と後ろのボスをまとめてぶち抜ける!
    手前に降る遅いレンガの塊は、低速大円で掘削しても横抜けしても楽しい。"""
    T = p(L, 246, 210, 186, 166)
    pod_motion = [
        S(0.65, N(L, 0.22), trans="sine", ease="out"),
        S(1.85, N(L, 0.22), trans="linear"),
    ]
    # 壊し損ねた砲台が破裂して撃つ十字の針(鏡返しにもなる!)
    cross_burst = P(
        bullet=RED, aim_at_player=False,
        bullet_count=4, spread_angle=360.0, base_angle=0.0,
        line_count=p(L, 2, 3, 3, 4), line_speed_ratio=0.14,
        bullet_speed=N(L, 2.85),
    )
    pod_offsets = p(
        L,
        [(-84.0, 26.0), (0.0, 38.0), (84.0, 26.0)],
        [(-110.0, 22.0), (-38.0, 38.0), (38.0, 38.0), (110.0, 22.0)],
        [(-120.0, 20.0), (-60.0, 36.0), (0.0, 44.0), (60.0, 36.0), (120.0, 20.0)],
        [(-120.0, 20.0), (-60.0, 36.0), (0.0, 44.0), (60.0, 36.0), (120.0, 20.0)],
    )
    pods = B(
        T, 16, 2, p(L, 114, 96, 84, 74),
        bullet="E_Spiky_Split", aim_at_player=False, base_angle=0.0,
        bullet_count=1, muzzle_offsets=pod_offsets,
        bullet_speed=N(L, 2.35), motion=pod_motion,
        break_hp=p(L, 16, 22, 28, 34),
        split_time=p(L, 2.35, 2.1, 1.9, 1.75),
        split_follow_direction=False,
        split=cross_burst,
    )
    # 砲台の間をゆっくり降りてくる青いレンガの塊(低速大円で焼くと大量アイテム)
    brick_motion = [
        S(0.6, N(L, 0.75), trans="sine", ease="out"),
        S(0.65, N(L, 0.75), trans="linear"),
        S(0.85, N(L, 1.75), trans="linear"),
    ]
    bricks = [
        B(
            T, 44 + i * p(L, 96, 82, 72, 64), p(L, 3, 4, 5, 5), 7,
            bullet=BLUE, aim_at_player=True, aim_once_per_burst=True,
            bullet_count=p(L, 4, 5, 6, 7), parallel_spacing=16.5,
            base_angle=s * 7.0, muzzle_offsets=[(s * 68.0, 12.0)],
            bullet_speed=N(L, 2.1), motion=brick_motion,
        )
        for i, s in enumerate((-1, 1))
    ]
    return _sync(L, [pods] + bricks)


def whip_converge(L):
    """収束する二連鞭: 大往生2面『しなる2本の鎖』× ケツイ4面中『赤いむち』× 斜め鏡収束。
    左右の肩から、後続ほど速い赤い鞭が交互に大きく内へしなりながら振り抜く。
    斜めに鏡を引いて鞭の穂先を受け止めると、何十発もの鞭弾が束になってボス中央へ一直線に収束反射する!"""
    T = p(L, 232, 206, 190, 178)
    k = p(L, 14, 18, 21, 24)
    step_f = 3
    whip_line = p(L, 2, 3, 3, 4)

    def whip(s, delay):
        # 外側(s*52度)から中央寄りへ一気に振り抜き、さらに accelerate で内側へ深くしなる
        return B(
            T, delay, k, step_f,
            bullet=RED, aim_at_player=False,
            base_angle=float(s * 52.0),
            rotate_per_shot=round(-s * (70.0 / max(k - 1, 1)), 2),
            rotate_accel=round(-s * 0.24, 3),
            line_count=whip_line, line_speed_ratio=0.17,
            muzzle_offsets=[(s * 76.0, 14.0)],
            bullet_speed=N(L, 2.65),
        )

    w_left = whip(-1, 12)
    w_right = whip(1, 12 + T // 2)
    # 中央から広がる遅めの青い波紋(避けのリズム＆グレイズ源)
    ripple = B(
        T, 10, p(L, 4, 5, 6, 7), p(L, 44, 32, 24, 19),
        bullet=BLUE, aim_at_player=False,
        bullet_count=p(L, 10, 14, 16, 20), spread_angle=360.0,
        rotate_per_shot=9.0, spawn_radius=16.0,
        bullet_speed=N(L, 2.05),
    )
    return _sync(L, [w_left, w_right, ripple])


ALL = [
    frozen_mirror_fan,
    cross_lane_pinch,
    twist_cage_bloom,
    brick_pierce_pods,
    whip_converge,
]

if __name__ == "__main__":
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    for f in ALL:
        if only in f.__name__:
            hard = f(2)
            hard.update(easy=f(0), normal=f(1), another=f(3))
            print(write(OUT + "igf_" + f.__name__ + ".tres", hard))
