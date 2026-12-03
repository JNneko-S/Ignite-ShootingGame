"""(ANOTHER)ヌクレオ第三形態の弾幕(2026-12)。
ピンクの残留弾が画面に残り、そのなかを動き回りながら、洗濯機・しなる遅延弾(ウィップ弾)・ヒュドラの首をよける。
狙ってくるピンクの速い弾は使わない(ユーザーの指定)。
  python tools/gen/nucleo_another.py
nucleo_core_boss.tscn の main_p3 の Another Sequence に、ここで作った弾幕を並べる(Another Replace オン)。
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(__file__))
from shotgen import P, S, write, ROOT  # noqa: E402
from counter_tiers import hydra_residue  # noqa: E402

OUT = "res://Resources/ShotPatterns/Stage4/Nucleo/Another/"
SCENE = "res://GameScene/Enemy/Stage4/nucleo_core_boss.tscn"

# 止まって残るピンクの残留弾(画面に残る時間を長めにして、そのなかで動き回る)
RESIDUE = [S(1.5, 0.0), S(4.0, None), S(2.0, 26.0)]


def patterns():
    out = {}
    # 1. ピンクの残留弾の渦 + 左右に振れる洗濯機
    out["na3_residue_washer"] = P(
        start_delay=0.4, shot_count=48, interval=0.05, pause=0.6, bullet_count=3, spread_angle=360.0,
        aim_at_player=False, rotate_per_shot=13.0, launch_speed_step=0.04, bullet_speed=118.0,
        bullet="E_Pink_Medium", motion=RESIDUE, another_made=True, skip_auto_tuning=True,
        with_=[P(start_delay=1.6, shot_count=56, interval=0.055, pause=0.6, bullet_count=4, spread_angle=360.0,
                 aim_at_player=False, rotate_per_shot=9.0, reverse_every_shots=18, bullet_speed=150.0,
                 bullet="E_Green_Curve", skip_auto_tuning=True)])
    # 2. しなる遅延弾(ウィップ弾)の扇で追い込む + 少しの残留弾
    out["na3_whip_hunt"] = P(
        start_delay=0.5, shot_count=6, interval=0.36, pause=0.9, bullet_count=9, spread_angle=80.0,
        aim_at_player=True, bullet_delay=0.03, delay_order=4, whip_speed_step=0.06, bullet_speed=150.0,
        bullet="E_Blue_Cian", another_made=True, skip_auto_tuning=True,
        with_=[P(start_delay=0.2, shot_count=3, interval=0.6, pause=0.9, bullet_count=20, spread_angle=360.0,
                 aim_at_player=False, rotate_per_shot=9.0, bullet_speed=95.0, bullet="E_Pink_Medium",
                 motion=RESIDUE, skip_auto_tuning=True)])
    # 3. ヒュドラの首の残留弾(カウンター大技と同じ形)
    necks, swirl = hydra_residue()
    necks.update(another_made=True, skip_auto_tuning=True)
    swirl.update(skip_auto_tuning=True)
    necks["with_"] = [swirl]
    out["na3_hydra_necks"] = necks
    # 4. 曲がった鞭の針(列ごとに遅れて、曲がりながら伸びる)+ 止まって檻になる輪
    out["na3_whip_needles"] = P(
        start_delay=0.4, shot_count=5, interval=0.42, pause=0.8, bullet_count=3, spread_angle=44.0,
        aim_at_player=True, line_count=5, line_speed_ratio=0.12, bullet_delay=0.045, delay_order=3, whip_turn_deg=4.0,
        bullet_speed=135.0, bullet="E_Blue_Cian", another_made=True, skip_auto_tuning=True,
        with_=[P(start_delay=0.0, shot_count=2, interval=1.0, pause=0.8, bullet_count=26, spread_angle=360.0,
                 aim_at_player=False, rotate_per_shot=7.0, bullet_delay=0.006, whip_speed_step=0.012,
                 bullet_speed=120.0, bullet="E_Pink_Medium", motion=RESIDUE, skip_auto_tuning=True)])
    return out


def wire(paths):
    """main_p3 に Another Replace と Another Sequence を書く(最後に地獄門 n_hell_gate を残す)"""
    fs = os.path.join(ROOT, SCENE.replace("res://", ""))
    text = open(fs, encoding="utf-8").read()
    ids = []
    new_ext = []
    for path in paths:
        rid = "na3_" + os.path.basename(path)[:-5].replace("na3_", "")
        ids.append(rid)
        if 'id="%s"]' % rid not in text:
            new_ext.append('[ext_resource type="Resource" path="%s" id="%s"]' % (path, rid))
    if new_ext:
        last = [m.end() for m in re.finditer(r"^\[ext_resource[^\n]*\]$", text, re.M)][-1]
        text = text[:last] + "\n" + "\n".join(new_ext) + text[last:]
    head = re.search(r'^\[sub_resource type="Resource" id="main_p3"\]$', text, re.M)
    end = text.find("\n[", head.end())
    block = text[head.end():end]
    block = re.sub(r"^another_(replace|sequence) = .*\n", "", block, flags=re.M)
    seq = ", ".join('ExtResource("%s")' % i for i in ids + ["n_hell_gate"])
    block = block.rstrip("\n") + '\nanother_replace = true\nanother_sequence = Array[ExtResource("shot_script")]([%s])\n\n' % seq
    text = text[:head.end()] + block + text[end:]
    open(fs, "w", encoding="utf-8", newline="\n").write(text)


if __name__ == "__main__":
    paths = []
    for name, p in patterns().items():
        paths.append(write(OUT + name + ".tres", p))
    wire(paths)
    print("wrote %d patterns" % len(paths))
