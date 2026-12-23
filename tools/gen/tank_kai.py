"""4面の戦車ボス(tank_kai_boss)の専用攻撃。Run: python tools/gen/tank_kai.py
  tk_chains_main   第二形態「しなる2本の鎖」の主砲(青い針の輪)
  tk_chain_l / _r  同じ攻撃の、左右のサブ砲台(赤い鎖)。後半のしなりは tank_special_attacks.gd が付ける
  tk_arms          第三形態「2本の腕」(主砲だけで撃つ)
元の形は cave.py の whip_chains と cave_dfk.py の rope_arms。stage_calib の印は、ステージの倍率を掛けず、
プレビューで見たとおりの速さと間隔で撃たせるため。
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import write
from cave import BLUE, F, Q, RED, V, p
from cave_dfk import rope_arms

OUT = "res://Resources/ShotPatterns/Stage4/"
ROUNDS = 2  # 鎖を振る回数(1回の攻撃で)
HEAD = 0.4


def _chain_shots(L):
    return p(L, 4, 3, 3, 3), p(L, 38, 48, 52, 56)


def _round_time(L):
    every, n = _chain_shots(L)
    return HEAD + every * n / 60.0 + 1.0


def chain(s):
    def make(L):
        every, n = _chain_shots(L)
        return Q(L, start_delay=HEAD, shot_count=n, interval=F(every), pause=round(1.0 / 1.5, 3), aim_at_player=True, aim_once_per_burst=True,
                 base_angle=float(-s * 4), swing_barrel=True, bullet=RED, bullet_speed=V(L, 6.1))
    return make


def chains_main(L):
    every = p(L, 60, 38, 30, 24)
    n = int((_round_time(L) * ROUNDS - 0.9) * 60 // every)
    rest = _round_time(L) * ROUNDS - 0.2 - n * every / 60.0
    return Q(L, start_delay=0.2, shot_count=n, interval=F(every), pause=round(rest / 1.5, 3), aim_at_player=False, bullet=BLUE,
             bullet_count=p(L, 8, 12, 14, 18), spread_angle=360.0, rotate_per_shot=11.0, line_count=p(L, 2, 3, 3, 3), line_speed_ratio=0.1,
             bullet_speed=V(L, 2.6))


def arms(L):
    d = rope_arms(L)
    d["swing_barrel"] = True
    return d


def _mark(d):
    d["metadata/stage_calib"] = True
    for w in d.get("with_", []):
        _mark(w)
    return d


if __name__ == "__main__":
    for name, f in (("tk_chains_main", chains_main), ("tk_chain_l", chain(-1)), ("tk_chain_r", chain(1)), ("tk_arms", arms)):
        hard = _mark(f(2))
        hard.update(easy=_mark(f(0)), normal=_mark(f(1)), another=_mark(f(3)))
        print(write(OUT + name + ".tres", hard))
