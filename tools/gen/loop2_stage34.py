"""二周目3面・4面を、一周目(作り直した HARD のタイムライン)を土台に作る。時刻と敵の並びは一周目のまま。
loop2_stages.py の最後から呼ばれる(単独でも実行できる)。何度実行しても同じ結果になる。

  3面「網と壁」: 一周目の流れに、道をイグナイトで焼き開く弾の壁を足す(直前に、ためるためのおとりが来る)
  4面「挟み撃ち」: 一周目で減らしていた空の雑魚を戻し、左右の縦列の隊列を足す
  共通: 雑魚の弾は一周目のまま(弾の量を増やしすぎない)
"""
import os
import re

import loop2_stages as L2

ROOT = L2.ROOT
SHOT_DIR = "res://Resources/ShotPatterns/Loop2/"
FORMATION = "res://GameScene/Enemy/Zako/formation.tscn"
FORMATION_KAI = "res://GameScene/Enemy/Stage4/formation_kai.tscn"
BAIT = "res://GameScene/Enemy/Zako/ignite_bait.tscn"
# (段, 難易度, 数, 広がり, 速さ)
WALL = [("e", 0, 5, 60.0, 70.0), ("n", 1, 7, 70.0, 80.0), ("h", 2, 9, 80.0, 85.0)]


def write_wall():
    for tier, difficulty, count, spread, speed in WALL:
        text = ('[gd_resource type="Resource" script_class="ShotPattern" format=3]\n\n'
                '[ext_resource type="Script" path="res://Resources/ShotPatterns/shot_pattern.gd" id="1"]\n'
                '[ext_resource type="PackedScene" path="res://GameScene/Bullet/E_Indigo_Slow.tscn" id="2"]\n\n'
                '; 二周目3面: 焼いて道を開く壁\n'
                '[resource]\nscript = ExtResource("1")\nbullet_scene = ExtResource("2")\n'
                'min_difficulty = %d\nmax_difficulty = %d\nskip_auto_tuning = true\nstart_delay = 0.9\nloop = false\npause = 1.1\n'
                'bullet_count = %d\nspread_angle = %s\naim_once_per_burst = true\nbullet_speed = %s\n'
                % (difficulty, difficulty, count, spread, speed))
        with open(os.path.join(ROOT, "Resources/ShotPatterns/Loop2/s3_wall_%s.tres" % tier), "w",
                  encoding="utf-8", newline="\n") as f:
            f.write(text)


class Timeline:
    def __init__(self, src, dst):
        self.dst = dst
        s = open(os.path.join(ROOT, src), encoding="utf-8").read().replace("\r\n", "\n")
        self.s = s
        self.paths = {m.group(1): m.group(2) for m in re.finditer(r'\[ext_resource [^\]]*path="([^"]+)" id="([^"]+)"\]', self.s)}
        self.new = []

    def ext(self, rtype, path):
        if path not in self.paths:
            rid = "l2x_" + os.path.basename(path).split(".")[0]
            first = self.s.index("[sub_resource")
            line = '[ext_resource type="%s" path="%s" id="%s"]\n' % (rtype, path, rid)
            self.s = self.s[:first].rstrip("\n") + "\n" + line + "\n" + self.s[first:]
            self.paths[path] = rid
        return 'ExtResource("%s")' % self.paths[path]

    def patterns(self, names):
        shot = self.ext("Script", "res://Resources/ShotPatterns/shot_pattern.gd")
        return "Array[%s]([%s])" % (shot, ", ".join(self.ext("Resource", n) for n in names))

    def scale_counts(self, scenes, k):
        ids = {rid for path, rid in self.paths.items() if os.path.basename(path)[:-5] in scenes}

        def repl(m):
            body = m.group(2)
            scene = re.search(r'^enemy_scene = ExtResource\("([^"]+)"\)', body, re.M)
            n = int(L2.kv_get(body, "count") or 1)
            if not scene or scene.group(1) not in ids or n < 2 or L2.kv_get(body, "tag"):
                return m.group(0)
            new = int(round(n * k))
            step = L2.vec(L2.kv_get(body, "offset_step"))
            if step != (0.0, 0.0):
                body = L2.kv_set(body, "offset_step", L2.fvec(step[0] * (n - 1) / (new - 1), step[1] * (n - 1) / (new - 1)))
            body = L2.kv_set(body, "count", str(new))
            body = L2.kv_set(body, "count_below_another", None)
            body = L2.kv_set(body, "count_by_difficulty", "Array[int]([%d, %d, %d])" % (n, max(n, new - 1), new))
            return m.group(0)[:m.start(2) - m.start(0)] + body
        self.s = L2.BLOCK.sub(repl, self.s)

    def spawn(self, scene, time, **props):
        script = self.ext("Script", "res://spawn_event.gd")
        rid = "l2x_%d" % len(self.new)
        lines = ["script = " + script, "enemy_scene = " + self.ext("PackedScene", scene)]
        lines += ["%s = %s" % kv for kv in props.items()]
        lines.append("time = %.1f" % time)
        self.new.append((rid, "\n".join(lines)))

    def save(self):
        s = self.s
        res = s.index("[resource]")
        s = s[:res] + "".join('[sub_resource type="Resource" id="%s"]\n%s\n\n' % b for b in self.new) + s[res:]
        ids = "".join(', SubResource("%s")' % rid for rid, _ in self.new)
        s = re.sub(r'^(events = .*)\]\)$', lambda m: m.group(1) + ids + "])", s, count=1, flags=re.M)
        # 一周目の HARD だけの波の一覧などは、二周目には要らない(波は events に入っている)
        s = re.sub(r'^(hard_events|revised_timeline|revised_hard_timeline|second_loop|another_timeline) = .*\n', "", s, flags=re.M)
        s = re.sub(r'^(stage_name = ".*?) \(1st\)', r'\1', s, flags=re.M)
        s = re.sub(r'^(stage_name = ".*?) \(Revised HARD\)', r'\1', s, flags=re.M)
        for key, k in (("zako_hp_scale_below_another", L2.ZAKO_HP), ("boss_hp_scale_below_another", L2.BOSS_HP)):
            m = re.search(r'^%s = (.*)$' % key, s, re.M)
            base = float(m.group(1)) if m else 1.0
            s = re.sub(r'^%s = .*\n' % key, "", s, flags=re.M)
            s = s.rstrip("\n") + "\n%s = %s\n" % (key, L2.ffloat(min(base * k, 2.0)))
        s = re.sub(r'^(stage_name = ")(.*)(")$', lambda m: m.group(1) + m.group(2) + " (2nd)" + m.group(3), s, count=1, flags=re.M)
        L2._keep_uid(self.dst, s)


def stage3():
    write_wall()
    t = Timeline("Resources/StageData/Revised/Stage3_Hard.tres", "Resources/StageData/Loop2/Stage3_Loop2.tres")
    wall = [SHOT_DIR + "s3_wall_%s.tres" % x for x in "enh"]
    move = next(rid for path, rid in t.paths.items() if path.endswith("m1_wall_hold.tres"))
    for time in (93.0, 122.0):
        t.spawn(BAIT, time - 2.0, tag='"ignite_chance"', count=3, interval=0.2,
                offset="Vector2(-110, 10)", offset_step="Vector2(110, 0)")
        for mirror in (False, True):
            props = dict(move_pattern='ExtResource("%s")' % move, shot_patterns=t.patterns(wall), hp_override=240,
                         power_drop_chance=0.0, count=3, interval=0.12, offset="Vector2(-150, 0)",
                         offset_step="Vector2(48, 12)")
            if mirror:
                props["mirror_x"] = "true"
            t.spawn(FORMATION, time + (0.8 if mirror else 0.0), **props)
    t.save()


def stage4():
    t = Timeline("Resources/StageData/Revised/Stage4_Hard.tres", "Resources/StageData/Loop2/Stage4_Loop2.tres")
    t.scale_counts(L2.S4_AIR, 1.15)
    column = t.patterns(L2.L.Z_COLUMN)
    move = t.ext("Resource", L2.COLUMN_MOVE)
    for time in (30.0, 77.0, 119.0):
        for mirror in (False, True):
            props = dict(move_pattern=move, shot_patterns=column, power_drop_chance=0.0, count=5, interval=0.0,
                         offset_step="Vector2(0, -32)", count_by_difficulty="Array[int]([2, 3, 3])")
            if mirror:
                props["mirror_x"] = "true"
            t.spawn(FORMATION_KAI, time + (0.35 if mirror else 0.0), **props)
    t.save()


def main():
    stage3()
    stage4()


if __name__ == "__main__":
    main()
