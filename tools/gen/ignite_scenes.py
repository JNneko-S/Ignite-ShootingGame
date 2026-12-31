"""イグナイトの場面(能力が答えになる波)を、一周目 1〜4 面の EASY / NORMAL / HARD に足す。Run: python tools/gen/ignite_scenes.py

設計(させたい動き → そう動くと何が起きるか)は docs/ignite_scene_design.md。
  A 払う       … 横一列の金色が真下へ撃つ → 下を横に払うと、跡が床になって真上へ返る
  B 駆け上がる … 両脇の金色が内側へ撃つ → 真ん中を縦に走ると、左の弾は左へ、右の弾は右へ返る
  C 広げる     … 四方から寄ってくる弾 → ゆっくり動くか止まると、大きな円が全部焼く
  D 焼き撃ち   … 縦に長い列 → 手前を短く払い、跡の下から撃つと、火の弾が最後尾まで貫く

作るもの:
  Resources/ShotPatterns/IgniteScene/*.tres、Resources/MovePatterns/IgniteScene/*.tres
  タイムラインへの書き込み(足す波は id が ig_ で始まる。もう一度実行すると、足した分だけ作り直す。値の書き換えは同じ値になるだけ)
書き込む先: Stage1Mirror / Stage2Mirror(手で直しているファイルなので、下の CHANGES・ADDS に書いた所のほかは触らない)、
  Revised/Stage3_*・Stage4_*(revised_stages.py が作るファイル。あちらを流すと、最後に stage_waves.py とこれも流れる)
"""
import os
import re
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, write as write_shot

from loop2_stages import write_text

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SHOT = "res://Resources/ShotPatterns/IgniteScene/"
MOVE = "res://Resources/MovePatterns/IgniteScene/"
GOLD = "res://GameScene/Enemy/Zako/ignite_bait.tscn"      # 金色の装甲機 = 能力の出番の目印
PLANE = "res://GameScene/Enemy/Zako/formation.tscn"
TANK = "res://GameScene/Enemy/Ground/tank_small.tscn"
TANK_LINE = "res://Resources/ShotPatterns/Stage2/s2m_tank_line.tres"

# ======================================================================= 弾幕(本体は HARD。normal / easy は形を変えずに数だけ減らす)

def rows(base_angle, bullet):
    """まっすぐな筋を撃ち続ける(真下 = 0、右 = -90)。筋と筋のあいだは、自機が通れる"""
    def p(lines, space, shots, interval, pause, speed, **more):
        return P(bullet=bullet, aim_at_player=False, base_angle=float(base_angle), bullet_count=lines, parallel_spacing=float(space),
                 shot_count=shots, interval=interval, pause=pause, start_delay=1.2, bullet_speed=float(speed), skip_auto_tuning=True, **more)
    return p(3, 15, 12, 0.17, 1.0, 135, normal=p(2, 16, 10, 0.2, 1.2, 120), easy=p(1, 0, 9, 0.24, 1.4, 105))


def cage():
    """囲んで、いっせいに自機へ。よけるなら大きく外へ、焼くなら引きつけて円で"""
    def p(ways, spread, shots, pause, speed, **more):
        return P(bullet="E_Magenta_Aim", bullet_count=ways, spread_angle=float(spread), aim_once_per_burst=True, shot_count=shots,
                 interval=0.24, pause=pause, start_delay=1.1, bullet_speed=float(speed), skip_auto_tuning=True, **more)
    return p(3, 26, 3, 1.7, 112, normal=p(3, 30, 2, 1.9, 104), easy=p(1, 0, 2, 2.1, 95))


def build_shots():
    write_shot(SHOT + "ig_rain.tres", rows(0, "E_Bermuda"))
    write_shot(SHOT + "ig_side.tres", rows(-90, "E_Red_Normal"))
    write_shot(SHOT + "ig_cage.tres", cage())

# ======================================================================= 移動(見えている範囲は、だいたい x 16〜464、y 5〜603)

MOVES = {
    # 上から降りて横一列に並び、帰る
    "ig_row_hold": ((240, -30), [((240, 74), 0.9, 6.4, (0, 2), (4, 1)), ((240, -80), 1.0, 0.0, (0, 2), (4, 0))]),
    # 左の端からすべり込んで並び、帰る(右の端は Mirror X)。高さは SpawnEvent の Offset で決める
    "ig_edge_hold": ((-40, 0), [((44, 0), 0.8, 7.2, (4, 1), (0, 2)), ((-60, 0), 0.9, 0.0, (4, 0), (0, 2))]),
    # 囲み用(とどまる時間が短い)
    "ig_cage_top": ((240, -30), [((240, 84), 0.8, 4.6, (0, 2), (4, 1)), ((240, -80), 0.9, 0.0, (0, 2), (4, 0))]),
    "ig_cage_edge": ((-40, 0), [((48, 0), 0.8, 4.6, (4, 1), (0, 2)), ((-60, 0), 0.9, 0.0, (4, 0), (0, 2))]),
}


def build_moves():
    import revised_stages as rs
    keep = rs.MOVE_DIR
    rs.MOVE_DIR = MOVE
    for name, (start, steps) in MOVES.items():
        rs.write_move(name, start, steps)
    rs.MOVE_DIR = keep

# ======================================================================= タイムライン

def off(n):
    """EASY / NORMAL / HARD では出さない(元の数は 4 番目に残す)"""
    return {"count_by_difficulty": "Array[int]([0, 0, 0, %d])" % n}


def counts(e, n, h, a=None):
    return "Array[int]([%d, %d, %d, %d])" % (e, n, h, h if a is None else a)


FEED = "ignite_level_item"  # 最初に倒した1機が、拾うと Lv+1 の補給を 1個落とす
S = "Resources/StageData/"

# 今ある波の書き換え: ファイル → [(波の id, {項目: 値})]
CHANGES = {
    S + "Stage1Mirror.tres": [
        ("gunship_1_r", {FEED: "true"}),                        # 43.5 の壁の前に補給
        ("gunship_4_c", off(1)),                               # 金色の場所をあける
        ("a_b_2", {FEED: "true"}),                              # 76.0 の編隊が補給
        ("q_b_3", off(5)), ("t_b_12", off(3)),                 # 場面のあいだ、地上の敵を減らす
        ("gunship_5_r", {FEED: "true"}),                        # 97 の戦車の列の前に補給
    ],
    S + "Stage2Mirror.tres": [
        # 26〜33: 縦に長い戦車の列(空の編隊は休み)
        ("m_ra3_x", {FEED: "true"}), ("m_xr3", {FEED: "true"}),
        ("m_rt2", off(2)), ("m_rt2_x", off(2)), ("m_xtr2", off(3)),
        ("m_ra4", off(5)), ("m_xr3_x", off(4)), ("m_ra4_x", off(4)), ("m_xr4", off(4)),
        # 82〜91: 両脇の金色(ほかの空の編隊と戦車は休み)
        ("m_la2", {FEED: "true"}), ("m_xl1_x", {FEED: "true"}),
        ("m_la2_x", off(4)), ("m_xl2", off(4)), ("m_xtl1", off(3)), ("m_la3", off(5)), ("m_xl2_x", off(4)),
        ("m_la3_x", off(4)), ("m_xl3", off(4)), ("m_lt2", off(2)), ("m_xtl2", off(3)), ("m_la4", off(5)), ("m_xl3_x", off(4)),
        ("m_lt2_x", off(2)), ("m_la4_x", off(4)), ("m_xl4", off(4)),
    ],
    S + "Revised/Stage3_Revised.tres": [
        ("e56", {FEED: "true"}), ("e57", {FEED: "true"}),
        ("e59", off(9)), ("e60", off(8)), ("e61", {"time": "115.0"}), ("e62", {"time": "116.5"}),
    ],
    S + "Revised/Stage3_Hard.tres": [
        ("e56", {FEED: "true"}), ("e58", {FEED: "true"}),
        ("e59", off(6)), ("e60", off(8)), ("e61", {"time": "115.0"}), ("e62", {"time": "116.5"}),
    ],
    S + "Revised/Stage4_Revised.tres": [
        ("a_b_2", {FEED: "true"}), ("gunship_5_r", {FEED: "true"}),   # 66・86 のレーザーの段の前に補給
        ("c_rise_1", {FEED: "true"}), ("c_flak_1", off(1)), ("c_side_1", off(3)),
    ],
    S + "Revised/Stage4_Hard.tres": [
        ("a_b_2", {FEED: "true"}), ("gunship_5_r", {FEED: "true"}),
        ("c_rise_1", {FEED: "true"}), ("c_flak_1", off(1)), ("c_side_1", off(3)),
    ],
}


def wave(t, enemy, move, shot, n, offset, step, mirror=False, only=None, interval=0.0, hp=0):
    """move・shot は、IgniteScene の名前か res:// の場所(move が None なら、敵の動きのまま)。カメラのレーンは指定しない
    (2面のように画面が横に動く面でも、そのとき映っている画面に出る)"""
    return dict(time=t, enemy=enemy, move=move, shot=shot, n=n, offset=offset, step=step, mirror=mirror, only=only,
                interval=interval, hp=hp)


def sides(t, enemy, move, shot, n, offset, step, only=None):
    """左右の端に、同じ高さで縦に並べる"""
    return [wave(t, enemy, move, shot, n, offset, step, m, only) for m in (False, True)]



def cage_waves(t):
    # 上: EASY は 1 機(真ん中)、NORMAL・HARD は 3 機。左右: 2 / 2 / 3 機
    return [wave(t, PLANE, "ig_cage_top", "ig_cage", (1, 1, 1), (0, 0), (0, 0)),
            wave(t, PLANE, "ig_cage_top", "ig_cage", (0, 1, 1), (-92, 10), (0, 0)),
            wave(t, PLANE, "ig_cage_top", "ig_cage", (0, 1, 1), (92, 10), (0, 0))] \
        + sides(t, PLANE, "ig_cage_edge", "ig_cage", (2, 2, 3), (0, 190), (0, 125))


ADDS = {
    S + "Stage1Mirror.tres": [
        # A: 金色が横一列。EASY は 2 機(左右)、NORMAL・HARD は 3 機
        wave(78.6, GOLD, "ig_row_hold", "ig_rain", (2, 2, 2), (-120, 0), (240, 0)),
        wave(78.6, GOLD, "ig_row_hold", "ig_rain", (0, 1, 1), (0, 0), (0, 0)),
    ],
    S + "Stage2Mirror.tres":
        # D: 小さい戦車が縦一列(画面の中に列の全部が見える間隔)
        [wave(27.0, TANK, None, TANK_LINE, (5, 6, 7), (0, 0), (0, 0), interval=0.32, hp=160)]
        # B: 両脇に縦並び。HARD だけ、いちばん下の段が自機の高さまで来る
        + sides(82.6, GOLD, "ig_edge_hold", "ig_side", (2, 3, 0), (0, 455), (0, -125), "N-")
        + sides(82.6, GOLD, "ig_edge_hold", "ig_side", (0, 0, 4), (0, 530), (0, -125), "H+"),
    S + "Revised/Stage3_Revised.tres": cage_waves(110.4),
    S + "Revised/Stage3_Hard.tres": cage_waves(110.4),
}
# A→B: 上の横一列が先に降らせ、少し遅れて右の列が横から撃つ(「L」の字に走る)
L_SCENE = [wave(133.6, GOLD, "ig_row_hold", "ig_rain", (2, 3, 3), (-130, 0), (100, 0)),
           wave(134.8, GOLD, "ig_edge_hold", "ig_side", (2, 2, 3), (0, 190), (0, 120), True)]
ADDS[S + "Revised/Stage4_Revised.tres"] = L_SCENE
ADDS[S + "Revised/Stage4_Hard.tres"] = L_SCENE


def patch(rel):
    path = os.path.join(ROOT, rel)
    s = open(path, encoding="utf-8").read()
    # 前に足した波を外す
    s = re.sub(r'\n\[sub_resource type="Resource" id="ig_[^"]+"\]\n.*?(?=\n\[)', "", s, flags=re.S)
    s = re.sub(r', SubResource\("ig_[^"]+"\)', "", s)

    def ext_id(rtype, p, want):
        nonlocal s
        m = re.search(r'\[ext_resource [^\]]*path="%s" id="([^"]+)"\]' % re.escape(p), s)
        if m:
            return m.group(1)
        last = list(re.finditer(r'^\[ext_resource [^\n]*\n', s, re.M))[-1]
        s = s[:last.end()] + '[ext_resource type="%s" path="%s" id="%s"]\n' % (rtype, p, want) + s[last.end():]
        return want

    def res_id(folder, name, tail):
        path = name if name.startswith("res://") else folder + name + ".tres"
        return ext_id("Resource", path, os.path.basename(path)[:-5] + tail)

    for rid, values in CHANGES.get(rel, []):
        m = re.search(r'\[sub_resource type="Resource" id="%s"\]\n(.*?)(?=\n\[)' % re.escape(rid), s, re.S)
        assert m, "%s に %s が無い" % (rel, rid)
        body = m.group(1).rstrip("\n")
        for key, value in values.items():
            line = "%s = %s" % (key, value)
            body, n = re.subn(r'^%s = .*$' % re.escape(key), line, body, flags=re.M)
            if n == 0:
                body = body.replace("\ntime = ", "\n%s\ntime = " % line, 1)
        s = s[:m.start(1)] + body + "\n" + s[m.end(1):]

    blocks, ids = [], []
    if ADDS.get(rel):
        spawn = ext_id("Script", "res://spawn_event.gd", "ig_spawn")
        shot_script = ext_id("Script", "res://Resources/ShotPatterns/shot_pattern.gd", "ig_shot_script")
        for i, w in enumerate(ADDS[rel]):
            rid = "ig_%02d" % (i + 1)
            ids.append(rid)
            name = os.path.basename(w["enemy"])[:-5]
            b = ['script = ExtResource("%s")' % spawn,
                 'enemy_scene = ExtResource("%s")' % ext_id("PackedScene", w["enemy"], "ig_" + name),
                 'shot_patterns = Array[ExtResource("%s")]([ExtResource("%s")])' % (shot_script, res_id(SHOT, w["shot"], "_shot")),
                 'tag = "ignite_scene"', "count = %d" % max(w["n"]), "interval = %s" % float(w["interval"]), "offset = Vector2(%d, %d)" % w["offset"]]
            if w["move"]:
                b.insert(2, 'move_pattern = ExtResource("%s")' % res_id(MOVE, w["move"], ""))
            if w["hp"]:
                b.append("hp_override = %d" % w["hp"])
            if w["step"] != (0, 0):
                b.append("offset_step = Vector2(%d, %d)" % w["step"])
            if w["mirror"]:
                b.append("mirror_x = true")
            b.append("count_by_difficulty = " + counts(*w["n"]))
            if w["only"]:
                b.append("%s = true" % {"H+": "hard_and_above_only", "N-": "normal_and_below_only"}[w["only"]])
            b.append("time = %s" % float(w["time"]))
            blocks.append('\n[sub_resource type="Resource" id="%s"]\n%s\n' % (rid, "\n".join(b)))
        i = s.index("\n[resource]")
        s = s[:i] + "".join(blocks) + s[i:]
        m = re.search(r'^events = Array\[ExtResource\("[^"]+"\)\]\(\[.*?(?=\]\)$)', s, re.M)
        s = s[:m.end()] + "".join(', SubResource("%s")' % r for r in ids) + s[m.end():]
    write_text(path, s)
    print("%s: 書き換え %d / 足した波 %d" % (rel, len(CHANGES.get(rel, [])), len(ids)))


def main(only_revised=False):
    build_shots()
    build_moves()
    for rel in CHANGES:
        if not only_revised or "/Revised/" in rel:
            patch(rel)


if __name__ == "__main__":
    main()
