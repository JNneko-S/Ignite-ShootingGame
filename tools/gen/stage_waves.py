"""1〜4面の波の組み直し(隊形・緩急のある動き・動きの難しい敵)。一周目の EASY / NORMAL / HARD。Run: python tools/gen/stage_waves.py

設計は docs/stage_rework_design.md。最後に ignite_scenes.py も流す(イグナイトの場面が、いつも上に載るように)。
作るもの:
  Resources/MovePatterns/Waves/fm_*.tres(隊列の動き)、Resources/ShotPatterns/Waves/ace_*.tres(新しい敵の弾)
  タイムラインの書き換え(WAVES)と、足す波(id が wv_ で始まる。もう一度実行すると作り直す)
機数を増やしても弾が増えないように、撃つ機数(guns)は、作り直す前の機数に合わせてある。
1・2面の NORMAL(2面は EASY も)は、隊列が前より早く抜けるぶん弾が減ったので、全機が撃つ
"""
import os
import re
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, S, TRANS, EASE, write as write_shot

from loop2_stages import write_text

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SHOT = "res://Resources/ShotPatterns/Waves/"
MOVE = "res://Resources/MovePatterns/Waves/"
ZAKO = "res://GameScene/Enemy/Zako/"
DATA = "Resources/StageData/"
FORM = {"NONE": 0, "VEE": 1, "WEDGE": 2, "ECHELON": 3, "RING": 4}

# ======================================================================= 新しい敵の弾(本体は HARD)

def build_shots():
    def dodge(ways, spread, shots, speed, **more):
        return P(bullet="E_Magenta_Aim", bullet_count=ways, spread_angle=float(spread), aim_once_per_burst=True, shot_count=shots, interval=0.11,
                 pause=0.45, start_delay=0.2, bullet_speed=float(speed), skip_auto_tuning=True, **more)
    write_shot(SHOT + "ace_dodger.tres", dodge(3, 26, 3, 165, normal=dodge(1, 0, 4, 150), easy=dodge(1, 0, 2, 125)))

    def pillar(lines, shots, interval, pause, speed, **more):
        return P(bullet="E_Bermuda", aim_at_player=False, bullet_count=lines, parallel_spacing=15.0, shot_count=shots, interval=interval,
                 pause=pause, start_delay=0.9, bullet_speed=float(speed), skip_auto_tuning=True, **more)
    write_shot(SHOT + "ace_mirror.tres", pillar(3, 12, 0.11, 1.3, 190, normal=pillar(2, 10, 0.12, 1.5, 170), easy=pillar(1, 8, 0.15, 1.8, 145)))

    def trail(speed, wait, **more):  # 進む向きの左右へ、少し待ってから開く
        return P(bullet="E_Pink_Medium", bullet_count=2, spread_angle=180.0, bullet_speed=12.0, skip_auto_tuning=True,
                 motion=[S(wait, 10.0), S(1.1, float(speed), trans="quad", ease="in")], **more)
    write_shot(SHOT + "ace_lancer_trail.tres", trail(120, 0.55, normal=trail(105, 0.7), easy=trail(85, 0.9)))

# ======================================================================= 動き(画面は、だいたい x 16〜464、y 5〜603、真ん中は 240)

def to(x, y, dur, wait=0.0, x_ease=("linear", "in_out"), y_ease=("quad", "out"), spread=1.0, turn=0.0, form=("sine", "in_out")):
    return dict(target=(x, y), dur=dur, wait=wait, x=x_ease, y=y_ease, spread=spread, turn=turn, form=form)


def path(points, dur, ease=("linear", "in_out"), pulse=0, amount=0.6):
    return dict(path=points, dur=dur, wait=0.0, ease=ease, pulse=pulse, amount=amount, spread=1.0, turn=0.0, form=("sine", "in_out"))


IN, OUT = ("expo", "out"), ("cubic", "in")
MOVES = {
    # V字降下: 急に入る → 止まって撃つ → 槍のように細くなって、加速して抜ける
    "fm_vee_dive": dict(start=(240, -50), steps=[to(240, 165, 0.75, 1.35, y_ease=IN), to(240, 720, 1.6, y_ease=OUT, spread=0.45, form=("quad", "in"))]),
    # 花開き: 固まって入る → 開く → 撃つ → 閉じる → 帰る
    "fm_petal": dict(start=(240, -50), spread=0.12, steps=[
        to(240, 118, 0.6, spread=0.12), to(240, 132, 0.55, 1.9, spread=1.0, form=("back", "out")),
        to(240, 124, 0.45, spread=0.12, form=("back", "in")), to(240, -80, 0.7, y_ease=OUT, spread=0.12)]),
    # 回る輪: 降りる → 回りながら撃つ → 弾けて外へ散る
    "fm_ring": dict(start=(240, -130), steps=[
        to(240, 180, 1.0, y_ease=("quart", "out"), turn=70), to(240, 196, 3.0, y_ease=("sine", "in_out"), turn=390, form=("linear", "in_out")),
        to(240, 200, 1.2, spread=7.0, turn=460, form=("cubic", "in"))]),
    # 大きな S 字(左右の縦一列が、編むように交わる)。曲がり角でゆるみ、横切るときに速くなる
    "fm_weave": dict(start=(110, -40), steps=[path([(70, 70), (130, 140), (300, 150), (410, 205), (380, 285), (220, 300), (90, 345), (60, 430), (-60, 480)],
                                                  5.0, pulse=4, amount=0.55)]),
    # 宙返り(左右の縦一列が、それぞれ外回りの輪を描く)。輪の底がいちばん近い
    "fm_loop": dict(start=(195, -40), steps=[path([(195, 90), (195, 190), (174, 241), (123, 262), (72, 241), (51, 190), (72, 139), (123, 118), (174, 139),
                                                  (195, 190), (174, 241), (110, 268), (20, 235), (-80, 150)], 4.6, pulse=3, amount=0.5)]),
    # 折り返し(左右の縦一列)。底で遅くなり、真ん中を並んで帰る
    "fm_hairpin": dict(start=(60, -40), steps=[path([(60, 110), (62, 240), (80, 310), (125, 340), (170, 310), (188, 240), (190, 110), (190, -70)],
                                                   3.8, pulse=1, amount=-0.6)]),
    # 交差(縦一列)。もう1列を左右反転で同時に出す。真ん中だけ遅い
    "fm_cross": dict(start=(-40, 50), steps=[path([(90, 105), (240, 175), (390, 245), (530, 310)], 3.4, pulse=1, amount=-0.5)]),
    # はさみ: 左右から斜めの列が急に入り、向かい合って止まり、すれ違って急に抜ける
    "fm_slash": dict(start=(-160, 105), steps=[to(118, 165, 0.8, 1.3, x_ease=IN, y_ease=IN), to(700, 235, 0.95, x_ease=OUT, y_ease=OUT)]),
    # 行進: 下がる・横へ・下がる・横へ、と止まりながら
    "fm_march": dict(start=(175, -50), steps=[
        to(175, 95, 0.4, 0.5, y_ease=("back", "out")), to(305, 95, 0.45, 0.5, x_ease=("back", "out")), to(305, 175, 0.35, 0.5, y_ease=("back", "out")),
        to(175, 175, 0.45, 0.5, x_ease=("back", "out")), to(175, -80, 0.9, y_ease=OUT)]),
    # 長い列(左右 11 機ずつ)が、画面いっぱいの S 字を左右対称に描いて降りてくる
    "fm_dragon": dict(start=(60, -40), steps=[path([(50, 50), (120, 105), (360, 105), (430, 165), (360, 225), (120, 225), (50, 290), (120, 350), (360, 350),
                                                   (450, 372), (570, 420)], 7.0, pulse=5, amount=0.35)]),
}


def _num(v):
    r = repr(round(float(v), 3))
    return r if "." in r else r + ".0"


def write_move(name, move):
    lines = ['[gd_resource type="Resource" script_class="MovePattern" format=3]', "",
             '[ext_resource type="Script" uid="uid://dk7uu30dge1ll" path="res://Resources/MovePatterns/move_pattern.gd" id="1"]',
             '[ext_resource type="Script" uid="uid://e6xjmp17mmgm" path="res://Resources/MovePatterns/move_step.gd" id="2"]', ""]
    ids = []
    for i, st in enumerate(move["steps"]):
        ids.append('SubResource("step_%d")' % i)
        lines += ['[sub_resource type="Resource" id="step_%d"]' % i, 'script = ExtResource("2")']
        if "path" in st:
            lines += ["mode = 2", "duration = " + _num(st["dur"]),
                      "path = PackedVector2Array(%s)" % ", ".join("%d, %d" % p for p in st["path"]),
                      "path_trans = %d" % TRANS[st["ease"][0]], "path_ease = %d" % EASE[st["ease"][1]]]
            if st["pulse"]:
                lines += ["path_pulse = %d" % st["pulse"], "path_pulse_amount = " + _num(st["amount"])]
        else:
            lines += ["target = Vector2(%d, %d)" % st["target"], "duration = " + _num(st["dur"])]
            if st["wait"]:
                lines.append("wait_after = " + _num(st["wait"]))
            lines += ["x_trans = %d" % TRANS[st["x"][0]], "x_ease = %d" % EASE[st["x"][1]],
                      "y_trans = %d" % TRANS[st["y"][0]], "y_ease = %d" % EASE[st["y"][1]]]
        if st["spread"] != 1.0:
            lines.append("spread = " + _num(st["spread"]))
        if st["turn"]:
            lines.append("turn = " + _num(st["turn"]))
        lines += ["form_trans = %d" % TRANS[st["form"][0]], "form_ease = %d" % EASE[st["form"][1]], ""]
    lines += ["[resource]", 'script = ExtResource("1")', "start_position = Vector2(%d, %d)" % move["start"],
              'steps = Array[ExtResource("2")]([%s])' % ", ".join(ids)]
    if "spread" in move:
        lines.append("start_spread = " + _num(move["spread"]))
    p = os.path.join(ROOT, (MOVE + name + ".tres").replace("res://", ""))
    os.makedirs(os.path.dirname(p), exist_ok=True)
    text = "\n".join(lines) + "\n"
    if os.path.exists(p):
        old = open(p, encoding="utf-8").read().split("\n", 1)[0]
        if 'uid="' in old:
            text = old + text[text.index("\n"):]
    write_text(p, text)

# ======================================================================= 波

# 動きごとの、いつもの隊形・間隔・機体を出す間(秒)
SHAPE = {
    "fm_vee_dive": ("VEE", (62, 34), 0.0), "fm_petal": ("WEDGE", (58, 26), 0.0), "fm_ring": ("RING", (84, 84), 0.0),
    "fm_slash": ("ECHELON", (62, 28), 0.0), "fm_march": ("ECHELON", (60, 0), 0.0),
    "fm_weave": ("NONE", None, 0.3), "fm_loop": ("NONE", None, 0.27), "fm_hairpin": ("NONE", None, 0.3), "fm_cross": ("NONE", None, 0.32),
    "fm_dragon": ("NONE", None, 0.3),
}


PAIRED = ("fm_weave", "fm_loop", "fm_hairpin", "fm_slash", "fm_dragon")  # 左右対称の2機ずつを、同時に出す動き


def arr(v):
    return "Array[int]([%s])" % ", ".join(map(str, v))


def fly(rid, name, n, guns, mirror=False, t=None, size=None, emerge=False):
    """rid の波を、動き fm_<name> に替える。n = 機数、guns = 撃つ機数(どちらも EASY, NORMAL, HARD)。
    どの波も左右対称にする: 縦一列の動きは左右の組(偶数)、V字は真ん中を先頭に(奇数)、交差は左右反転した波を同時に出す"""
    shape, spacing, interval = SHAPE["fm_" + name]
    n, guns = tuple(n), tuple(guns)
    pairs = "fm_" + name in PAIRED
    if pairs or shape in ("VEE", "WEDGE"):
        assert all(v % 2 == (0 if pairs else 1) for v in n if v), "%s: %s は%s機で" % (rid, name, "偶数" if pairs else "奇数")
    v = {"move_pattern": MOVE + "fm_%s.tres" % name, "count": str(max(n)), "interval": _num(interval), "count_below_another": None,
         "count_by_difficulty": arr(n + (n[2],)), "shooting_units": arr(guns + (guns[2],)) if guns != n else None,
         "offset": None, "offset_step": None, "alternate_mirror": None, "mirror_pairs": "true" if pairs else None,
         "mirror_x": "true" if mirror else None, "formation": str(FORM[shape]) if shape != "NONE" else None,
         "formation_size": "Vector2(%d, %d)" % (size or spacing) if shape != "NONE" else None}
    if not emerge:
        v["emerge"] = None  # 背景から近づいてくる出かた(3面)は、縦一列の道とは合わないので使わない
    if t is not None:
        v["time"] = _num(t)
    return rid, v


def row(rid, shape, size, t=None, n=None):
    """戦車・砲台の列を、画面の真ん中を中心にした左右対称の形にして、一斉に出す。n を渡さなければ、数はそのまま"""
    v = {"formation": str(FORM[shape]), "formation_size": "Vector2(%d, %d)" % size, "offset": None, "offset_step": None, "interval": "0.0"}
    if t is not None:
        v["time"] = _num(t)
    if n is not None:
        v.update({"count": str(max(n)), "count_by_difficulty": arr(tuple(n) + (n[2],)), "count_below_another": None})
    return rid, v


def pair(left, right, x, t, n=(1, 1, 2), step=56):
    """左右に分かれた2つの波(left・right)を、真ん中から x のところに、左右対称に置く。2機目からは外側へ"""
    out = []
    for rid, side in ((left, -1), (right, 1)):
        out.append((rid, {"offset": "Vector2(%d, 0)" % (side * x), "offset_step": "Vector2(%d, 0)" % (side * step), "time": _num(t), "interval": "0.0",
                          "count": str(max(n)), "count_by_difficulty": arr(tuple(n) + (n[2],)), "count_below_another": None}))
    return out


def ace(name, t, n, x=0, size=(120, 0), lane=None):
    """新しい敵(自機を見て動く)を足す"""
    return dict(enemy=ZAKO + name + ".tscn", time=t, n=n, x=x, size=size)


def twin(rid):
    """rid の波を左右反転した写しを、同時に出す(交差の、もう片側)"""
    return dict(copy=rid)


WAVES = {
    DATA + "Stage1Mirror.tres": [
        # 1〜19: 5台と4台の列が、れんがのように並んで降りてくる。V字 → 横一列 → 逆V字 → 横一列と、列の形がゆっくり波打つ
        *[row("ek_%d%s" % (k, ab), shape, (90, depth)) for k, shape, depth in
          ((1, "VEE", 36), (2, "VEE", 18), (3, "ECHELON", 0), (4, "WEDGE", 18), (5, "WEDGE", 36), (6, "WEDGE", 18), (7, "ECHELON", 0)) for ab in "ab"],
        ("tu_11", {"time": "8.65"}), ("tu_1", {"time": "16.45"}),
        # 20〜34: 0.9 秒ごとの列。両脇の戦車が真ん中へすぼまる → 砲台 → 真ん中から両脇へ開く
        row("q_a_1", "VEE", (85, 40), 20.5), ("tu_12", {"time": "21.4"}),
        *pair("pk_3a", "pk_3b", 150, 22.3), *pair("pk_13a", "pk_13b", 105, 23.2), *pair("pk_4a", "pk_4b", 60, 24.1),
        ("r_a_2", {"offset": None, "time": "25.0"}), ("tu_2", {"time": "25.9"}),
        row("q_a_2", "WEDGE", (85, 40), 26.8),
        *pair("pk_14a", "pk_14b", 60, 27.7), *pair("pk_5a", "pk_5b", 105, 28.6), *pair("pk_15a", "pk_15b", 150, 29.5),
        ("tu_13", {"time": "30.4"}), ("r_a_3", {"offset": None, "time": "31.3"}), *pair("pk_6a", "pk_6b", 90, 32.2), ("tu_3", {"time": "33.1"}),
        # そのあいだを進む戦車は、いつも左右の2台で
        row("t_a_4", "ECHELON", (110, 0), 22.3, (2, 2, 2)), row("t_a_6", "ECHELON", (300, 0), 25.0, (0, 0, 2)),
        row("t_a_8", "ECHELON", (300, 0), 27.7, (2, 2, 2)), row("t_a_10", "ECHELON", (110, 0), 29.5, (0, 0, 2)),
        row("t_a_12", "ECHELON", (300, 0), 31.3, (2, 2, 2)),
        # 59〜107: 進む戦車の2台組が、広い・狭いを交互に(ひし形の格子)。戦車隊は V字と逆V字
        *[row("t_b_%d" % k, "ECHELON", (300 if j % 4 in (0, 3) and k != 24 else 120, 0), None, (2, 2, 2) if j % 2 == 0 else (0, 0, 2))
          for j, k in enumerate((0, 2, 4, 6, 8, 10, 14, 16, 18, 20, 22, 24))],
        row("q_b_1", "VEE", (85, 40)), row("q_b_2", "WEDGE", (85, 40)), row("q_b_4", "VEE", (85, 40)), row("q_b_5", "WEDGE", (42, 30)),
        ("r_b_1", {"offset": None}), ("r_b_2", {"offset": None}), ("r_b_3", {"offset": None}), ("h_b_1", {"offset": None}), ("h_b_2", {"offset": None}),
        # 97〜: 戦車の柱が両脇に → 少し内側に
        *[(rid, {"offset": "Vector2(%d, 0)" % x, "time": _num(t), "count": str(max(n)), "count_by_difficulty": arr(n + (n[2],))}) for rid, x, t, n in
          (("tw_A1", -165, 97.0, (4, 6, 9)), ("tw_A2", 165, 97.0, (4, 6, 9)), ("tw_B1", -125, 106.0, (4, 6, 9)), ("tw_B2", 125, 106.0, (4, 6, 9)))],
        row("q_r_1", "VEE", (85, 40)), row("q_r_2", "WEDGE", (85, 40)), row("q_r_3", "ECHELON", (85, 0)),
        *[(rid, {"interval": "0.0"}) for rid in ("t_r_1", "t_r_2", "t_r_3")],
        # 空の隊列
        fly("cf_r1", "slash", (2, 4, 4), (1, 2, 2)), fly("cf_r2", "slash", (2, 4, 4), (1, 2, 2)),
        fly("a_open_2", "vee_dive", (3, 5, 5), (2, 5, 4)),
        fly("a_a_2", "loop", (4, 6, 6), (2, 6, 4)),
        fly("a_a_3", "cross", (3, 4, 5), (2, 4, 3)), fly("a_a_4", "cross", (3, 4, 5), (2, 4, 3), mirror=True, t=48.8),
        fly("a_b_1", "hairpin", (4, 6, 6), (2, 6, 4)),
        fly("cf_r3", "slash", (2, 4, 4), (1, 2, 2)),
        fly("a_b_2", "vee_dive", (3, 5, 5), (2, 5, 4)),
        fly("cf_r4", "slash", (2, 4, 4), (1, 2, 2)),
        fly("a_b_3", "petal", (5, 5, 7), (2, 5, 4)),
        fly("a_b_4", "weave", (4, 6, 6), (2, 6, 4)),
        fly("cf_A", "petal", (3, 5, 5), (3, 5, 5)), fly("cf_B", "hairpin", (4, 4, 6), (4, 4, 6)),
        fly("a_r_1", "ring", (6, 6, 8), (2, 6, 4)),
    ],
    DATA + "Stage2Mirror.tres": [
        # 2〜9: S字 → 交差
        fly("m_i1", "weave", (4, 6, 6), (4, 6, 4)), fly("m_i1_x", "weave", (4, 6, 6), (4, 6, 4)),
        fly("m_i2", "cross", (4, 5, 6), (4, 5, 4), t=5.6), fly("m_i2_x", "cross", (4, 5, 6), (4, 5, 4), mirror=True, t=5.6),
        # 13〜25: V字 → 花 → 折り返し → 宙返り → V字(補給)
        fly("m_ra0", "vee_dive", (5, 5, 7), (5, 5, 5)), fly("m_xr0", "vee_dive", (5, 5, 7), (5, 5, 4)),
        fly("m_ra0_x", "slash", (4, 6, 6), (4, 6, 4)), fly("m_xr0_x", "vee_dive", (5, 5, 7), (5, 5, 4)),
        fly("m_ra1", "vee_dive", (5, 5, 7), (5, 5, 5)),
        fly("m_xr1", "petal", (5, 5, 7), (5, 5, 4)), fly("m_ra1_x", "petal", (5, 5, 7), (5, 5, 4)),
        fly("m_ra2", "hairpin", (4, 6, 6), (4, 6, 5)), fly("m_xr1_x", "hairpin", (4, 6, 6), (4, 6, 4)),
        fly("m_xr2", "hairpin", (4, 6, 6), (4, 6, 4)), fly("m_ra2_x", "hairpin", (4, 6, 6), (4, 6, 4)),
        fly("m_ra3", "loop", (6, 6, 6), (6, 6, 5)), fly("m_xr2_x", "loop", (6, 6, 6), (6, 6, 4)),
        fly("m_xr3", "vee_dive", (5, 5, 5), (5, 5, 4)), fly("m_ra3_x", "vee_dive", (5, 5, 5), (5, 5, 4)),
        # 30〜37: 輪 → 宙返り → 花 → はさみ
        fly("m_ra5", "ring", (6, 6, 8), (6, 6, 5)), fly("m_xr4_x", "ring", (6, 6, 8), (6, 6, 4)),
        fly("m_xr5", "loop", (6, 6, 6), (6, 6, 4)), fly("m_ra5_x", "loop", (6, 6, 6), (6, 6, 4)),
        fly("m_xr5_x", "petal", (5, 5, 7), (5, 5, 4)),
        fly("m_xr6", "slash", (4, 6, 6), (4, 6, 4)), fly("m_xr6_x", "slash", (4, 6, 6), (4, 6, 4)),
        # 37〜46: かすって稼ぐ波。行進とはさみ
        fly("m_fg0", "march", (6, 6, 6), (6, 6, 6)), fly("m_fg1", "slash", (6, 6, 6), (6, 6, 6)),
        fly("m_fg2", "march", (6, 6, 6), (6, 6, 6), mirror=True), fly("m_fg3", "slash", (6, 6, 6), (6, 6, 6)),
        # 52〜70: 小ボスの戦車のまわりを、いろいろな隊列が順に
        fly("m_ph_g0", "ring", (6, 6, 8), (6, 6, 6)), fly("m_ph_g0_x", "slash", (6, 6, 6), (6, 6, 5)),
        fly("m_ph_g1", "weave", (6, 6, 6), (6, 6, 6)), fly("m_ph_g1_x", "petal", (5, 5, 5), (5, 5, 5)),
        fly("m_ph_g2", "cross", (5, 5, 6), (5, 5, 5)), fly("m_ph_g2_x", "cross", (5, 5, 6), (5, 5, 5), mirror=True, t=60.0),
        fly("m_ph_g3", "loop", (6, 6, 6), (6, 6, 6)), fly("m_ph_g3_x", "vee_dive", (5, 5, 5), (5, 5, 5)),
        fly("m_ph_g4", "hairpin", (6, 6, 6), (6, 6, 6)), fly("m_ph_g4_x", "march", (5, 5, 5), (5, 5, 5), mirror=True),
        # 73〜82: 宙返り → 交差 → V字(補給)
        fly("m_la0", "loop", (6, 6, 6), (6, 6, 5)), fly("m_xl0", "loop", (6, 6, 6), (6, 6, 4)),
        fly("m_la0_x", "slash", (4, 6, 6), (4, 6, 4)),
        fly("m_la1", "cross", (4, 5, 6), (4, 5, 5), mirror=True, t=76.8), fly("m_la1_x", "cross", (4, 5, 6), (4, 5, 5), t=76.8),
        fly("m_xl0_x", "cross", (4, 5, 6), (4, 5, 4), mirror=True, t=76.8), fly("m_xl1", "cross", (4, 5, 6), (4, 5, 4), t=76.8),
        fly("m_la2", "vee_dive", (5, 5, 5), (5, 5, 5)), fly("m_xl1_x", "vee_dive", (5, 5, 5), (5, 5, 4)),
        # 90〜95: 花 → 輪 → 折り返し
        fly("m_la5", "petal", (5, 5, 7), (5, 5, 5)), fly("m_xl4_x", "petal", (5, 5, 7), (5, 5, 4)),
        fly("m_xl5", "ring", (6, 6, 8), (6, 6, 4)), fly("m_la5_x", "ring", (6, 6, 8), (6, 6, 4)),
        fly("m_xl5_x", "hairpin", (4, 6, 6), (4, 6, 4)),
        # 97〜106: かすって稼ぐ波
        fly("m_gg0", "slash", (6, 6, 6), (6, 6, 6)), fly("m_gg1", "march", (6, 6, 6), (6, 6, 6), mirror=True),
        fly("m_gg2", "slash", (6, 6, 6), (6, 6, 6)), fly("m_gg3", "march", (6, 6, 6), (6, 6, 6)),
    ],
}

STAGE3 = [
    fly("e5", "weave", (6, 6, 6), (5, 6, 4)), fly("e6", "petal", (5, 5, 5), (4, 5, 3)), fly("e8", "vee_dive", (5, 7, 7), (2, 3, 4), emerge=True),
    fly("e9", "loop", (6, 6, 6), (5, 6, 4)), fly("e11", "slash", (6, 6, 6), (5, 6, 4)),
    fly("e24", "slash", (6, 6, 6), (5, 6, 4)),
    # 交差の片側は、HARD では出ないようになっていた(レーザーの敵の代わり)。両側を出して、HARD の数は半分ずつにする
    ("e31", {"normal_and_below_only": None}), ("e57", {"normal_and_below_only": None}),
    fly("e31", "cross", (6, 7, 3), (5, 6, 2), mirror=True), fly("e32", "cross", (6, 7, 3), (5, 6, 2), t=69.0),
    fly("e33", "loop", (8, 10, 8), (7, 8, 6)),
    fly("e36", "dragon", (22, 22, 22), (11, 14, 16)), fly("e37", "hairpin", (6, 8, 8), (5, 6, 5), t=79.0),
    fly("e50", "slash", (6, 8, 8), (6, 7, 6)),
    fly("e57", "cross", (6, 7, 3), (5, 6, 3)), fly("e58", "cross", (6, 7, 3), (5, 6, 3), mirror=True, t=108.0),
    # ボスの前の、難しめの連続。隊列ごとに一拍おく
    fly("ac1", "vee_dive", (5, 7, 5), (5, 6, 4)), fly("ac2", "slash", (6, 6, 6), (5, 6, 4)),
    fly("ac3", "weave", (8, 8, 8), (6, 7, 5)), fly("ac4", "weave", (8, 8, 8), (6, 7, 5)),
    fly("ac5", "petal", (5, 5, 5), (4, 5, 3)), fly("ac6", "hairpin", (4, 6, 6), (4, 5, 3)),
    fly("ac9", "ring", (8, 8, 8), (6, 7, 6)), fly("ac10", "loop", (8, 8, 8), (7, 8, 6)),
    fly("ac12", "petal", (5, 5, 5), (4, 5, 3)), fly("ac13", "hairpin", (4, 6, 6), (4, 5, 3)),
    fly("ac14", "vee_dive", (5, 7, 5), (5, 6, 4)), fly("ac15", "loop", (6, 6, 6), (5, 6, 4)),
    fly("ac17", "cross", (5, 5, 5), (4, 5, 3), mirror=True), fly("ac18", "cross", (5, 5, 5), (4, 5, 3)),
]
STAGE4 = [
    row("g_down_2", "VEE", (60, 30)), row("g_down_5", "WEDGE", (60, 30)), row("g_down_7", "VEE", (64, 24)),
    row("p_park_3", "WEDGE", (90, 20)), row("p_park_5", "WEDGE", (110, 20), 60.4), row("p_park_7", "VEE", (90, 20)), ("p_park_6", {"offset": None}),
    fly("a_open_2", "weave", (6, 6, 6), (5, 6, 4)), fly("a_a_2", "petal", (5, 5, 5), (5, 5, 4)), fly("a_a_3", "loop", (6, 6, 6), (5, 6, 4)),
    fly("a_a_4", "vee_dive", (5, 7, 5), (5, 6, 4)), fly("a_b_1", "hairpin", (8, 8, 8), (7, 8, 5)),
    fly("a_b_2", "weave", (8, 8, 8), (7, 8, 5)), fly("a_b_3", "cross", (4, 4, 4), (4, 4, 3)),
    fly("a_b_4", "ring", (8, 8, 8), (5, 6, 4)), fly("a_r_1", "weave", (8, 10, 8), (8, 9, 6)),
    fly("c_rise_1", "vee_dive", (3, 3, 3), (3, 3, 2)), fly("e_rise_1", "loop", (4, 4, 4), (3, 3, 2)),
]
ADDS = {
    DATA + "Stage1Mirror.tres": [ace("dodger", 68.6, (1, 1, 1))],
    DATA + "Stage2Mirror.tres": [ace("mirror_dancer", 18.8, (1, 1, 1)), ace("dodger", 73.6, (1, 2, 2))],
}
for tail in ("Revised", "Hard"):
    WAVES[DATA + "Revised/Stage3_%s.tres" % tail] = STAGE3
    WAVES[DATA + "Revised/Stage4_%s.tres" % tail] = STAGE4
    ADDS[DATA + "Revised/Stage3_%s.tres" % tail] = [ace("dash_lancer", 20.8, (1, 1, 1)), ace("dodger", 81.0, (1, 1, 2)), ace("dash_lancer", 128.8, (1, 1, 1))]
    ADDS[DATA + "Revised/Stage4_%s.tres" % tail] = [ace("mirror_dancer", 30.4, (1, 1, 1)), ace("dodger", 57.4, (1, 1, 2)), twin("a_b_3"),
                                                    ace("dash_lancer", 81.4, (1, 1, 1))]


def patch(rel):
    p = os.path.join(ROOT, rel)
    s = open(p, encoding="utf-8").read()
    s = re.sub(r'\n\[sub_resource type="Resource" id="wv_[^"]+"\]\n.*?(?=\n\[)', "", s, flags=re.S)
    s = re.sub(r', SubResource\("wv_[^"]+"\)', "", s)

    def ext_id(rtype, path_, want):
        nonlocal s
        m = re.search(r'\[ext_resource [^\]]*path="%s" id="([^"]+)"\]' % re.escape(path_), s)
        if m:
            return m.group(1)
        last = list(re.finditer(r'^\[ext_resource [^\n]*\n', s, re.M))[-1]
        s = s[:last.end()] + '[ext_resource type="%s" path="%s" id="%s"]\n' % (rtype, path_, want) + s[last.end():]
        return want

    def block(rid):
        m = re.search(r'\[sub_resource type="Resource" id="%s"\]\n(.*?)(?=\n\[)' % re.escape(rid), s, re.S)
        assert m, "%s に %s が無い" % (rel, rid)
        return m

    def set_key(body, key, value):
        body = re.sub(r'^%s = .*\n?' % re.escape(key), "", body, flags=re.M).rstrip("\n")
        if value is None:
            return body
        line = "%s = %s" % (key, value)
        return body + "\n" + line if "\ntime = " not in body else body.replace("\ntime = ", "\n%s\ntime = " % line, 1)

    for rid, values in WAVES[rel]:
        values = dict(values)
        if values.get("move_pattern"):
            path_ = values["move_pattern"]
            values["move_pattern"] = 'ExtResource("%s")' % ext_id("Resource", path_, os.path.basename(path_)[:-5])
        m = block(rid)
        body = m.group(1).rstrip("\n")
        for key, value in values.items():
            if key == "time":
                body = re.sub(r'^time = .*$', "time = " + value, body, flags=re.M)
            else:
                body = set_key(body, key, value)
        s = s[:m.start(1)] + body + "\n" + s[m.end(1):]

    blocks, ids = [], []
    for i, w in enumerate(ADDS.get(rel, [])):
        rid = "wv_%02d" % (i + 1)
        ids.append(rid)
        if "copy" in w:
            body = block(w["copy"]).group(1).rstrip("\n")
            body = set_key(body, "mirror_x", None if "mirror_x = true" in body else "true")
        else:
            n = w["n"]
            b = ['script = ExtResource("%s")' % ext_id("Script", "res://spawn_event.gd", "wv_spawn"),
                 'enemy_scene = ExtResource("%s")' % ext_id("PackedScene", w["enemy"], "wv_" + os.path.basename(w["enemy"])[:-5]),
                 "count = %d" % max(n), "interval = 0.35", "count_by_difficulty = " + arr(n + (n[2],))]
            if w["x"]:
                b.append("offset = Vector2(%d, 0)" % w["x"])
            if max(n) > 1:
                b += ["formation = %d" % FORM["ECHELON"], "formation_size = Vector2(%d, %d)" % w["size"]]
            body = "\n".join(b + ["time = " + _num(w["time"])])
        blocks.append('\n[sub_resource type="Resource" id="%s"]\n%s\n' % (rid, body))
    if ids:
        i = s.index("\n[resource]")
        s = s[:i] + "".join(blocks) + s[i:]
        m = re.search(r'^events = Array\[ExtResource\("[^"]+"\)\]\(\[.*?(?=\]\)$)', s, re.M)
        s = s[:m.end()] + "".join(', SubResource("%s")' % r for r in ids) + s[m.end():]
    write_text(p, s)
    print("%s: 組み直した波 %d / 足した波 %d" % (rel, len(WAVES[rel]), len(ids)))


def main(only_revised=False):
    import ignite_scenes
    build_shots()
    for name, move in MOVES.items():
        write_move(name, move)
    for rel in WAVES:
        if not only_revised or "/Revised/" in rel:
            patch(rel)
    ignite_scenes.main(only_revised)


if __name__ == "__main__":
    main()
