"""二周目1面の序盤(0〜11秒)を、一周目(Stage1Mirror)の「戦車の壁」を元にして作り直す。
loop2_stages.py の最後から呼ばれる(単独でも実行できる)。何度実行しても同じ結果になる。
  ・互い違いの戦車の列(5両 / 4両)を 1.15 秒ごとに 9 列。弾は自機狙いの縦一列の紫玉(二周目用に速く、間隔が短い)
  ・砲台を 2 回、途中に空の編隊を 1 回
"""
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PATH = os.path.join(ROOT, "Resources/StageData/Loop2/Stage1_Loop2.tres")

# 作り直す前の序盤のうち、消すもの
REMOVE = ["a_open_1", "t_open_1", "t_open_2", "t_open_3"]


def block(sid, lines):
    return '[sub_resource type="Resource" id="%s"]\n%s\n' % (sid, "\n".join(lines))


def main():
    s = open(PATH, encoding="utf-8", newline="").read()
    nl = "\r\n" if "\r\n" in s else "\n"
    s = s.replace("\r\n", "\n")
    # 前に入れた分を消す
    s = re.sub(r'\[sub_resource type="Resource" id="o2_[^"]*"\]\n.*?\n\n', "", s, flags=re.S)
    s = re.sub(r'\[ext_resource [^\n]*id="o2_[^"]*"\]\n', "", s)
    s = re.sub(r', SubResource\("o2_[^"]*"\)', "", s)
    for sid in REMOVE:
        s = re.sub(r'\[sub_resource type="Resource" id="%s"\]\n.*?\n\n' % sid, "", s, flags=re.S)
        s = s.replace('SubResource("%s"), ' % sid, "").replace(', SubResource("%s")' % sid, "")

    ext = [("PackedScene", "res://GameScene/Enemy/Ground/tank_parked_small.tscn", "o2_tank")]
    for tier in "enh":
        ext.append(("Resource", "res://Resources/ShotPatterns/Loop2/z_tank_line_%s.tres" % tier, "o2_line_" + tier))
    ext.append(("Resource", "res://Resources/ShotPatterns/Stage1/s1m_turret_ring.tres", "o2_ring"))
    lines = "".join('[ext_resource type="%s" path="%s" id="%s"]\n' % e for e in ext)
    first_sub = s.index("[sub_resource")
    s = s[:first_sub].rstrip("\n") + "\n" + lines + "\n" + s[first_sub:]

    spawn = re.search(r'\[ext_resource [^\n]*path="res://spawn_event.gd" id="([^"]+)"', s).group(1)
    shots = re.search(r'\[ext_resource [^\n]*path="res://Resources/ShotPatterns/shot_pattern.gd" id="([^"]+)"', s).group(1)
    turret = re.search(r'\[ext_resource [^\n]*turret_ground.tscn" id="([^"]+)"', s).group(1)
    arr = lambda ids: 'Array[ExtResource("%s")]([%s])' % (shots, ", ".join('ExtResource("%s")' % i for i in ids))

    events = []
    for row in range(9):
        a = row % 2 == 0
        events.append(("o2_row%d" % row, [
            'script = ExtResource("%s")' % spawn,
            'enemy_scene = ExtResource("o2_tank")',
            "shot_patterns = " + arr(["o2_line_e", "o2_line_n", "o2_line_h"]),
            "hp_override = 120",
            "power_drop_chance = 0.0",
            "count = %d" % (5 if a else 4),
            "interval = 0.0",
            "offset = Vector2(%d, 0)" % (-180 if a else -135),
            "offset_step = Vector2(90, 0)",
            "count_by_difficulty = Array[int]([%s])" % ("3, 4, 5" if a else "3, 3, 4"),
            "time = %.2f" % (1.0 + 1.15 * row),
        ]))
    for i, (time, x) in enumerate([(5.6, -120), (9.6, -180)]):
        events.append(("o2_turret%d" % i, [
            'script = ExtResource("%s")' % spawn,
            'enemy_scene = ExtResource("%s")' % turret,
            "shot_patterns = " + arr(["o2_ring"]),
            "power_drop_chance = 0.0",
            "count = %d" % (3 if i == 0 else 4),
            "interval = 0.0",
            "offset = Vector2(%d, 0)" % x,
            "offset_step = Vector2(120, 0)",
            "count_by_difficulty = Array[int]([%s])" % ("2, 2, 3" if i == 0 else "2, 3, 4"),
            "time = %.1f" % time,
        ]))
    # 途中の空の編隊は、少し早めに
    s = re.sub(r'(\[sub_resource type="Resource" id="a_open_2"\]\n(?:[^\n]+\n)*?)time = [\d.]+', r"\g<1>time = 6.5", s)

    res = s.index("[resource]")
    s = s[:res] + "".join(block(sid, l) + "\n" for sid, l in events) + s[res:]
    ids = "".join(', SubResource("%s")' % sid for sid, _ in events)
    s = re.sub(r'^(events = .*)\]\)$', lambda m: m.group(1) + ids + "])", s, count=1, flags=re.M)
    open(PATH, "w", encoding="utf-8", newline="").write(s.replace("\n", nl))


if __name__ == "__main__":
    main()
