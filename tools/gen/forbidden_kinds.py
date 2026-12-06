"""倒してはいけない敵の、爆弾型・追跡型の弾幕を作る。Run: python tools/gen/forbidden_kinds.py

  rv_forbidden_bomb.tres  … 爆弾型の撃ち返し: 倒すと大きな爆弾が散らばって止まり、少しして破裂して輪になる(破裂の場所と時間を見て、輪の間へ入る)
  rv_forbidden_noose.tres … 追跡型の撃ち返し: 輪が広がって止まり、全方位から自機へ向かって狭まる(縄を締めるように追い詰める。輪の隙間へ抜ける)
  rv_hunter_whip.tres     … 追跡型: 目覚めたあとに撃つ、自機狙いの遅い5連ウィップ(start_delay は目覚めるまでの待ち)
倒したときの撃ち返し(追尾弾)は、基本型と同じ rv_forbidden_burst.tres を使う(revised_stages.py)。
敵は ForbiddenDirector が実行中に足す(全難易度)。
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, S, write as write_shot

SHOT_DIR = "res://Resources/ShotPatterns/Revised/"


def bomb(count, ring, speed, fuse):
    """爆弾型の撃ち返し: 大きな爆弾が散らばって、止まり、fuse 秒で破裂して輪になる"""
    burst_ring = P(bullet=None, aim_at_player=False, bullet_count=ring, spread_angle=360.0, bullet_speed=speed, skip_auto_tuning=True)
    return P(bullet=None, aim_at_player=False, bullet_count=count, spread_angle=360.0, bullet_speed=270.0, bullet_scale=1.8,
             random_angle=9.0, skip_auto_tuning=True, motion=[S(0.7, speed=0.0, trans="quad", ease="out")],
             split_time=fuse, split_time_random=0.12, split=burst_ring)


def noose(count, close_speed, rings, gap):
    """追い詰める型の撃ち返し: 輪が広がって止まり、全方位から自機へ向かって狭まる(縄を締めるように)"""
    return P(bullet=None, aim_at_player=False, bullet_count=count, spread_angle=360.0, bullet_speed=150.0,
             shot_count=rings, interval=gap, skip_auto_tuning=True,
             motion=[S(0.55, speed=0.0, trans="quad", ease="out"), S(0.35, speed=0.0),
                     S(0.25, speed=close_speed, turn="aim", trans="quad", ease="out"), S(1.6, speed=close_speed)])


def hunter(speed, pause):
    return P(bullet="E_Magenta_Aim", skip_auto_tuning=True, start_delay=4.6, shot_count=1, pause=pause,
             bullet_count=5, spread_angle=0.0, aim_once_per_burst=True,
             bullet_delay=0.07, delay_order=0, whip_speed_step=0.08, bullet_speed=speed)


if __name__ == "__main__":
    write_shot(SHOT_DIR + "rv_forbidden_bomb.tres", P(bomb(6, 14, 125.0, 1.5), normal=bomb(6, 12, 112.0, 1.6), easy=bomb(5, 9, 95.0, 1.7)))
    write_shot(SHOT_DIR + "rv_forbidden_noose.tres", P(noose(20, 118.0, 2, 0.8), normal=noose(18, 105.0, 2, 0.9), easy=noose(12, 90.0, 1, 0.8)))
    write_shot(SHOT_DIR + "rv_hunter_whip.tres", P(hunter(125.0, 1.8), normal=hunter(112.0, 2.0), easy=hunter(95.0, 2.4)))
    print("done: rv_forbidden_bomb / rv_forbidden_noose / rv_hunter_whip")
