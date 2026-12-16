"""二周目2面を、一周目の2面(Stage2Mirror)を土台に作る。テーマは「レーザーをかわしながら、イグナイトを稼ぐ」。
loop2_stages.py の最後から呼ばれる(単独でも実行できる)。何度実行しても同じ結果になる。

考え方:
  ・レーザー砲台が画面を区切る(縦の柵・横の線・振り子・自機狙い)。撃つ前に細い予告線が出る
  ・光線のそばにいると、くり返しグレイズになる(BeamShooter の Graze Interval)。近づくほど早くゲージがたまる
  ・遅くてすき間の広い弾が、区切られたマスの中へ流れてくる。どのマスへ移るかは、次の予告線が出るまでに決める
  ・ためたイグナイトは、軌跡と炎の輪で光線を止められる(逃げ道を自分で作る)。跳ね返した弾は砲台にも当たる
  ・砲台は硬め(ショットだけで壊すには時間がかかる)。残してかすり続けるか、壊して広く使うかを選ぶ
"""
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.path.join(ROOT, "Resources/StageData/Stage2Mirror.tres")
DST = os.path.join(ROOT, "Resources/StageData/Loop2/Stage2_Loop2.tres")
LASER_DIR = "GameScene/Enemy/Laser"
PATTERN_DIR = "Resources/ShotPatterns/Loop2"

# ---------------------------------------------------------------- 砲台(シーン)
# 名前: (光線の設定, 動きの設定)。共通: かすり続けられる・予告は長め
COMMON = {"graze_interval": "0.25", "width": "10.0", "warn_time": "1.3", "fire_time": "3.6", "rest_time": "1.6"}
SCENES = {
    # 上に並んで、真下へ撃つ(縦の柵)
    "l2_gate": ({"start_angle_deg": "90.0"}, {"slot": "Vector2(0.17, 0.13)", "slot_step": "Vector2(0.22, 0.0)",
                "from": "Vector2(0, -220)"}),
    # 左右の端から、横へ撃つ(横の線)。何機かなら、下へ 0.2 ずつ
    "l2_rail_left": ({"start_angle_deg": "0.0"}, {"slot": "Vector2(0.05, 0.5)", "slot_step": "Vector2(0.0, 0.22)",
                     "from": "Vector2(-90, 0)"}),
    "l2_rail_right": ({"start_angle_deg": "180.0"}, {"slot": "Vector2(0.95, 0.68)", "slot_step": "Vector2(0.0, -0.22)",
                      "from": "Vector2(90, 0)"}),
    # 左右の上から、内側へゆっくり振る(振り子)。マスの形が変わり続ける
    "l2_pendulum_left": ({"start_angle_deg": "112.0", "sweep_deg": "44.0", "clockwise": "false"},
                         {"slot": "Vector2(0.14, 0.15)", "slot_step": "Vector2(0.0, 0.0)", "from": "Vector2(-200, 0)"}),
    "l2_pendulum_right": ({"start_angle_deg": "68.0", "sweep_deg": "44.0", "clockwise": "true"},
                          {"slot": "Vector2(0.86, 0.15)", "slot_step": "Vector2(0.0, 0.0)", "from": "Vector2(200, 0)"}),
    # 自機を狙う短い光線。同じ所にいさせない
    "l2_aim": ({"aim_at_player": "true", "start_angle_deg": "0.0", "fire_time": "1.2", "warn_time": "1.1"},
               {"slot": "Vector2(0.3, 0.1)", "slot_step": "Vector2(0.4, 0.0)", "from": "Vector2(0, -220)"}),
}


def write_scenes():
    for name, (beam, drone) in SCENES.items():
        values = dict(COMMON)
        values.update(beam)
        text = ('[gd_scene format=3]\n\n'
                '; 二周目2面のレーザー砲台(tools/gen/loop2_stage2.py が作る)\n\n'
                '[ext_resource type="PackedScene" path="res://%s/laser_drone.tscn" id="base"]\n\n'
                '[node name="LaserDrone" instance=ExtResource("base")]\n\n'
                '[node name="Beam" parent="." index="9"]\n' % LASER_DIR)
        text += "".join("%s = %s\n" % kv for kv in values.items())
        text += '\n[node name="Drone" parent="." index="10"]\n'
        text += "".join("%s = %s\n" % kv for kv in drone.items())
        text += "volleys = 2\n"
        with open(os.path.join(ROOT, LASER_DIR, name + ".tscn"), "w", encoding="utf-8", newline="\n") as f:
            f.write(text)


# ---------------------------------------------------------------- かすり用の弾
# (段, 難易度, 数, 広がり, 速さ, 間)
GRAZE = [("e", 0, 3, 56.0, 66.0, 1.8), ("n", 1, 3, 50.0, 70.0, 1.7), ("h", 2, 3, 50.0, 75.0, 1.6)]


def write_patterns():
    for tier, difficulty, count, spread, speed, pause in GRAZE:
        text = ('[gd_resource type="Resource" script_class="ShotPattern" format=3]\n\n'
                '[ext_resource type="Script" path="res://Resources/ShotPatterns/shot_pattern.gd" id="1"]\n'
                '[ext_resource type="PackedScene" path="res://GameScene/Bullet/E_Blue_Cian.tscn" id="2"]\n\n'
                '; 二周目2面: かすってためる用。遅くて、すき間の広い扇\n'
                '[resource]\nscript = ExtResource("1")\nbullet_scene = ExtResource("2")\n'
                'min_difficulty = %d\nmax_difficulty = %d\nskip_auto_tuning = true\nstart_delay = 0.8\n'
                'pause = %s\nbullet_count = %d\nspread_angle = %s\naim_at_player = true\nbullet_speed = %s\n'
                % (difficulty, difficulty, pause, count, spread, speed))
        with open(os.path.join(ROOT, PATTERN_DIR, "s2_graze_%s.tres" % tier), "w", encoding="utf-8", newline="\n") as f:
            f.write(text)


# ---------------------------------------------------------------- タイムライン
# (出る時刻, 砲台, EASY/NORMAL/HARD の数, 撃つ回数)
LASERS = [
    # 1. 覚える: 縦の柵。柵のあいだで、そばに寄るとたまる
    (4.0, "l2_gate", (3, 3, 4), 2),
    # 2. 横の線が交互の高さに。くぐる順番を考える
    (15.0, "l2_rail_left", (1, 1, 1), 2),
    (17.0, "l2_rail_right", (1, 1, 1), 2),
    # 3. 振り子: マスが動く
    (28.0, "l2_pendulum_left", (1, 1, 1), 2),
    (29.5, "l2_pendulum_right", (0, 1, 1), 2),
    # 4. かすり地帯: 柵の中に、遅い弾が流れてくる(かせぎ時)
    (37.0, "l2_gate", (2, 3, 3), 2),
    (44.0, "l2_aim", (1, 1, 2), 2),
    # 5. 重戦車: 左の横線 2 本
    (51.5, "l2_rail_left", (1, 2, 2), 2),
    # 6. 振り子 + 自機狙い
    (61.0, "l2_pendulum_left", (1, 1, 1), 1),
    (61.0, "l2_pendulum_right", (1, 1, 1), 1),
    (63.0, "l2_aim", (1, 2, 2), 1),
    # 7. 格子: 縦と横を重ねる
    (74.0, "l2_gate", (2, 3, 3), 2),
    (78.0, "l2_rail_right", (1, 1, 1), 2),
    # 8. 狙われながら、横線をまたぐ
    (84.0, "l2_aim", (1, 2, 2), 2),
    (87.0, "l2_rail_left", (1, 1, 2), 1),
    # 9. ボス前の総まとめ: ためた分を使って抜ける
    (96.0, "l2_gate", (3, 3, 4), 1),
    (97.5, "l2_rail_right", (1, 2, 2), 1),
    (101.0, "l2_pendulum_left", (1, 1, 1), 1),
    (101.0, "l2_pendulum_right", (1, 1, 1), 1),
]
LASER_HP = 420


def main():
    write_scenes()
    write_patterns()
    s = open(SRC, encoding="utf-8").read().replace("\r\n", "\n")
    old = open(DST, encoding="utf-8").read()
    uid = re.search(r'\[gd_resource [^\]]*uid="([^"]+)"', old)
    if uid:
        s = re.sub(r'(\[gd_resource [^\]]*uid=")[^"]+', r"\g<1>" + uid.group(1), s, count=1)
    # 一周目が持つ「二周目」へのつながりは、写さない
    s = re.sub(r'^second_loop = [^\n]*\n', "", s, flags=re.M)
    s = re.sub(r'\[ext_resource [^\n]*id="l2_second_loop"\]\n', "", s)
    # ANOTHER 用の別タイムライン(Stage2.tres)へのつながりも写さない(読み込みが循環する)
    s = re.sub(r'^another_timeline = [^\n]*\n', "", s, flags=re.M)
    s = re.sub(r'\[ext_resource [^\n]*id="another_original"\]\n', "", s)

    ext = []
    for tier in "enh":
        ext.append(("Resource", "res://%s/s2_graze_%s.tres" % (PATTERN_DIR, tier), "l2g_" + tier))
    for name in SCENES:
        ext.append(("PackedScene", "res://%s/%s.tscn" % (LASER_DIR, name), name))
    first = s.index("[sub_resource")
    lines = "".join('[ext_resource type="%s" path="%s" id="%s"]\n' % e for e in ext)
    s = s[:first].rstrip("\n") + "\n" + lines + "\n" + s[first:]

    # かすり用の扇だけを二周目のものへ(ほかの雑魚の弾は一周目のまま。弾の量を増やしすぎない)
    for old_id, prefix in (("s2m_graze", "l2g_"),):
        refs = ", ".join('ExtResource("%s%s")' % (prefix, t) for t in "enh")
        s = re.sub(r'(shot_patterns = [^\n]*)ExtResource\("%s"\)' % old_id, lambda m: m.group(1) + refs, s)

    spawn = re.search(r'\[ext_resource [^\n]*path="res://spawn_event.gd" id="([^"]+)"', s).group(1)
    blocks, ids = "", ""
    for i, (time, scene, counts, volleys) in enumerate(LASERS):
        sid = "l2z_%d" % i
        lines = ['script = ExtResource("%s")' % spawn, 'enemy_scene = ExtResource("%s")' % scene,
                 "hp_override = %d" % LASER_HP, "power_drop_chance = 0.0", "count = %d" % counts[2], "interval = 0.0",
                 "count_by_difficulty = Array[int]([%d, %d, %d])" % counts, "time = %.1f" % time]
        blocks += '[sub_resource type="Resource" id="%s"]\n%s\n\n' % (sid, "\n".join(lines))
        ids += ', SubResource("%s")' % sid
    res = s.index("[resource]")
    s = s[:res] + blocks + s[res:]
    s = re.sub(r'^(events = .*)\]\)$', lambda m: m.group(1) + ids + "])", s, count=1, flags=re.M)
    with open(DST, "w", encoding="utf-8", newline="\n") as f:
        f.write(s)


if __name__ == "__main__":
    main()
