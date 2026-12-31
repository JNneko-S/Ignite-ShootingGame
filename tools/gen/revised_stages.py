"""作り直した EASY / NORMAL / HARD(2026-12)のタイムライン・移動・弾幕を作る。Run: python tools/gen/revised_stages.py

作者の方針(EASY / NORMAL = 自機が撃つ気持ちよさが主役。イグナイトは二の次):
  ・敵の数は多めだが、弾は少ない。NORMAL は弾が多いが、動き回っていれば当たらない(後半の面に、ちょんよけ・三日月よけ)
  ・撃ち始めは HARD より遅いが、放っておくと「怒って」弾幕の嵐になる(EnemyShooter / DifficultyTuning.RAGE_*)
  ・雑魚の体力は少ない。硬いのは小ボス・中ボス・ボスだけ(ZAKO_HP)
  ・自機狙いで突撃してくる敵(charger)は、弾1発で落ちる
  ・雑魚はきちんと列を作って来る。空の編隊はイージングの付いた移動(Resources/MovePatterns/Revised)。地上の敵はそのまま
  ・倒してはいけない敵(forbidden.tscn): 倒すと弾が大量にばらけて、1秒間自機を追う。2面1回・3面2回・4面2回
HARD = イグナイトが主役: ステージの Hard Events に、焼くための弾の厚い雑魚の波とイグナイトのおとりを足す
(グレイズのゲージ倍率・焼いた弾の点の倍率は DifficultyTuning.REVISED_HARD_*)。

作るもの:
  Resources/ShotPatterns/Revised/*.tres      … 倒してはいけない敵の撃ち返し、NORMAL 限定のちょんよけ・三日月よけ、HARD の焼く用の幕
  Resources/MovePatterns/Revised/*.tres      … 空の編隊の移動(イージング)
  Resources/StageData/Revised/StageN_Revised.tres … EASY / NORMAL 用のタイムライン(一周目の版から作る)
  一周目の StageData に revised_timeline と hard_events をつなぐ
もう一度実行すると作り直す(手で直した分は消える)。loop2_stages.py で Stage4_Loop1.tres を作り直したら、これも流し直す。
最後に delay_fire.py を流すかどうかは任意(ここで作る弾幕は、遅延発射を付けない前提で作ってある)。
"""
import math
import os
import re
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotgen import P, S, write as write_shot
from loop2_stages import kv_get, kv_set, vec, fvec, ffloat, write_text, BLOCK

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SHOT_DIR = "res://Resources/ShotPatterns/Revised/"
MOVE_DIR = "res://Resources/MovePatterns/Revised/"
FORBIDDEN_SCENE = "res://GameScene/Enemy/Zako/forbidden.tscn"
IGNITE_BAIT = "res://GameScene/Enemy/Zako/ignite_bait.tscn"
FORMATION = "res://GameScene/Enemy/Zako/formation.tscn"
WALL_HOLD = "res://Resources/MovePatterns/Stage1/m1_wall_hold.tres"

# 雑魚の体力の倍率(作り直した EASY / NORMAL)と、下限
ZAKO_HP = 0.3
ZAKO_HP_MIN = 6

FORMATION_SCENES = {"formation", "formation_kai"}
AIR_OTHER = {"sniper", "bomber", "bomber_kai", "bee_worker", "laser_drone", "firework", "mine_layer", "charger"}
# 小ボス(作り直した EASY / NORMAL では体力 ×REVISED_MINIBOSS_HP で、その弾のグレイズでゲージが溜まる。SpawnEvent.mini_boss)
MINI_BOSSES = {"gunship", "gunship_kai", "strike_gunship", "flak_ship", "tank_heavy", "tank_heavy_kai", "tank_parked_kai",
               "carrier_kai", "armored", "absorber", "bee_queen"}
GROUND_ZAKO = {"tank_small", "tank_squad", "turret_ground", "tank_small_kai", "tank_squad_kai", "tank_lane_left_kai",
               "tank_lane_right_kai", "tank_parked_small_kai", "turret_ground_kai"}

# ======================================================================= 弾幕

def build_shots():
    # 倒してはいけない敵: 全方位にばらけて止まり、1秒間(0.2 秒ごとに向き直して)自機を追い、そのあとまっすぐ抜けていく
    def burst(n, chase_speed, exit_speed):
        return P(bullet=None, aim_at_player=False, bullet_count=n, spread_angle=360.0, random_angle=7.0,
                 random_speed_ratio=0.45, bullet_speed=210.0, skip_auto_tuning=True,
                 motion=[S(0.45, speed=18.0, trans="quad", ease="out")]
                 + [S(0.2, speed=chase_speed, turn="aim", trans="quad", ease="out") for _ in range(5)]
                 + [S(0.8, speed=exit_speed, trans="quad", ease="in")])
    write_shot(SHOT_DIR + "rv_forbidden_burst.tres", P(burst(40, 120.0, 230.0), easy=burst(26, 95.0, 190.0)))

    # NORMAL 限定(後半の面): ちょんよけ。自機狙いの5連ウィップ(遅い弾。後から出る弾ほど少し速く、鞭のように伸びる)。
    # 少しずつ動けば当たらない(速い弾は使わない)
    write_shot(SHOT_DIR + "rv_n_chon.tres", P(
        bullet="E_Magenta_Aim", min_difficulty=1, max_difficulty=1, replaces_others=True, skip_auto_tuning=True,
        start_delay=1.0, shot_count=1, pause=1.9, bullet_count=5, spread_angle=0.0, aim_once_per_burst=True,
        bullet_delay=0.07, delay_order=0, whip_speed_step=0.08, bullet_speed=105.0))
    # スナイパー(EASY / NORMAL): 速い3連の代わりに、自機狙いの遅い5連ウィップ
    def whip(speed, pause):
        return P(bullet="E_Magenta_Aim", skip_auto_tuning=True, start_delay=0.9, shot_count=1, pause=pause,
                 bullet_count=5, spread_angle=0.0, aim_once_per_burst=True,
                 bullet_delay=0.07, delay_order=0, whip_speed_step=0.08, bullet_speed=speed)
    write_shot(SHOT_DIR + "rv_sniper_whip.tres", P(whip(115.0, 2.0), easy=whip(95.0, 2.4)))
    # NORMAL 限定(後半の面): 曲がった5連ウィップ(遅い弾。後の弾ほど速く、少しずつ向きがずれて弧を描く)。弧の外へ回ってよける
    write_shot(SHOT_DIR + "rv_n_crescent.tres", P(
        bullet="E_Blue_Cian", min_difficulty=1, max_difficulty=1, replaces_others=True, skip_auto_tuning=True,
        start_delay=1.2, shot_count=1, pause=2.2, bullet_count=5, spread_angle=0.0, aim_once_per_burst=True,
        bullet_delay=0.08, delay_order=0, whip_speed_step=0.08, whip_turn_deg=4.0, bullet_speed=100.0))
    # 作り直した HARD: 焼くための厚い幕(遅くて濃い。グレイズしてゲージを溜め、イグナイトで焼く)
    write_shot(SHOT_DIR + "rv_h_feast.tres", P(
        bullet="E_Indigo_Slow", aim_at_player=True, skip_auto_tuning=True,
        start_delay=0.9, shot_count=1, loop=False, pause=1.1, bullet_count=9, spread_angle=80.0,
        bullet_speed=85.0, aim_once_per_burst=True))

# ======================================================================= 移動(イージング)
# Tween.TransitionType: LINEAR 0, SINE 1, QUINT 2, QUART 3, QUAD 4, EXPO 5, ELASTIC 6, CUBIC 7, CIRC 8, BOUNCE 9, BACK 10
# Tween.EaseType: IN 0, OUT 1, IN_OUT 2
MOVES = {
    # 左上から入って、S字に画面を横切る(縦一列で来ると、ヘビのような列になる)
    "rv_snake": ((-24, 70), [((170, 150), 1.5, 0.0, (4, 1), (1, 2)), ((360, 60), 1.5, 0.0, (4, 0), (1, 2))]),
    # 上から勢いよく降りて止まり、しばらく撃ってから、下へ加速して抜ける(横一列で来る)
    "rv_drop_hold": ((168, -24), [((168, 105), 0.9, 1.6, (3, 1), (3, 1)), ((168, 490), 2.4, 0.0, (4, 0), (4, 0))]),
    # 横から弧を描いて入り、上へ抜ける
    "rv_arc_side": ((-24, 230), [((110, 95), 1.3, 0.3, (4, 1), (1, 1)), ((250, 40), 0.9, 0.0, (1, 2), (1, 2)),
                                 ((380, -40), 1.0, 0.0, (4, 0), (4, 0))]),
    # 上から行き過ぎ気味に飛び込み(BACK)、少し止まって、上へ戻る(横一列で来る)
    "rv_dive_return": ((168, -24), [((168, 215), 1.3, 0.5, (10, 1), (10, 1)), ((168, -70), 1.6, 0.0, (7, 0), (7, 0))]),
    # 斜めにゆったり横切る(縦一列)
    "rv_slant": ((-24, 40), [((360, 230), 3.4, 0.0, (0, 2), (1, 2))]),
    # 倒してはいけない敵: 雑魚の列にまぎれて、ゆっくり漂いながら降りてくる
    "rv_forbidden_drift": ((168, -24), [((140, 150), 3.0, 1.5, (1, 2), (1, 1)), ((196, 250), 2.5, 1.0, (1, 2), (1, 2)),
                                        ((168, 500), 4.0, 0.0, (1, 0), (4, 0))]),
}
LINE_ASTERN = {"rv_snake", "rv_arc_side", "rv_slant"}
FORMATION_CYCLE = ["rv_snake", "rv_drop_hold", "rv_arc_side", "rv_dive_return", "rv_slant"]


def write_move(name, start, steps):
    lines = ['[gd_resource type="Resource" script_class="MovePattern" format=3]', "",
             '[ext_resource type="Script" uid="uid://dk7uu30dge1ll" path="res://Resources/MovePatterns/move_pattern.gd" id="1"]',
             '[ext_resource type="Script" uid="uid://e6xjmp17mmgm" path="res://Resources/MovePatterns/move_step.gd" id="2"]', ""]
    ids = []
    for i, (target, dur, wait, xe, ye) in enumerate(steps):
        sid = "step_%d" % i
        ids.append('SubResource("%s")' % sid)
        lines += ['[sub_resource type="Resource" id="%s"]' % sid, 'script = ExtResource("2")',
                  "target = %s" % fvec(*target), "duration = %s" % ffloat(dur)]
        if wait:
            lines.append("wait_after = %s" % ffloat(wait))
        lines += ["x_trans = %d" % xe[0], "x_ease = %d" % xe[1], "y_trans = %d" % ye[0], "y_ease = %d" % ye[1], ""]
    lines += ["[resource]", 'script = ExtResource("1")', "start_position = %s" % fvec(*start),
              'steps = Array[ExtResource("2")]([%s])' % ", ".join(ids), ""]
    path = os.path.join(ROOT, (MOVE_DIR + name + ".tres").replace("res://", ""))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    text = "\n".join(lines)
    if os.path.exists(path):
        old = open(path, encoding="utf-8").read().split("\n", 1)[0]
        if 'uid="' in old:
            text = old + text[text.index("\n"):]
    write_text(path, text)


def build_moves():
    for name, (start, steps) in MOVES.items():
        write_move(name, start, steps)

# ======================================================================= タイムライン

STAGES = [
    # (一周目の版, 作る版, 倒してはいけない敵を出す時刻(x のずれ), NORMAL のちょんよけ・三日月よけを使う時刻(から), HARD の追加の波)
    dict(src="Resources/StageData/Stage1TankRush.tres", dst="Resources/StageData/Revised/Stage1_Revised.tres",
         hard_dst="Resources/StageData/Revised/Stage1_Hard.tres", hard_hp_cap=140,
         forbidden=[], late_from=None, hard=[(30.0, "feast"), (78.0, "bait"), (106.0, "feast")]),
    dict(src="Resources/StageData/Stage2.tres", dst="Resources/StageData/Revised/Stage2_Revised.tres",
         hard_dst="Resources/StageData/Revised/Stage2_Hard.tres", hard_hp_cap=144,
         forbidden=[(27.0, 0)], late_from=None, hard=[(22.0, "feast"), (60.0, "bait"), (80.0, "feast")]),
    dict(src="Resources/StageData/Stage3.tres", dst="Resources/StageData/Revised/Stage3_Revised.tres",
         hard_dst="Resources/StageData/Revised/Stage3_Hard.tres", hard_thin=True,
         forbidden=[(31.0, -40), (122.0, 40)], late_from=60.0,
         hp_mult=0.5,  # 爆撃機以外の雑魚(戦闘機も)は、体力を半分に
         hp_fixed={"bomber": 200},  # 爆撃機(爆撃機+自機狙いのゾーンも)は、Lv4 の Vespa のロックショット1連(2発)で落ちる硬さ
         keep_hp=FORMATION_SCENES,  # 3面の戦闘機は元の体力のまま(Lv5 の Vespa で1発で落ちる硬さがちょうどよい)
         hard=[(28.0, "feast"), (88.0, "bait"), (128.0, "feast")]),
    dict(src="Resources/StageData/Stage4_Loop1.tres", dst="Resources/StageData/Revised/Stage4_Revised.tres",
         hard_dst="Resources/StageData/Revised/Stage4_Hard.tres", hard_thin=True,
         forbidden=[(48.0, 40), (176.0, -40)], late_from=0.0,
         keep_all_hp=True,  # 最後のステージは、雑魚も前の難易度と同じ体力(柔らかくしない・突撃機も元のまま)
         hard=[(38.0, "feast"), (80.0, "bait"), (124.0, "feast"), (183.0, "feast")]),
]


def _res(path):
    return open(os.path.join(ROOT, path.replace("res://", "")), encoding="utf-8").read()


def scene_hp(path, depth=0):
    try:
        s = _res(path)
    except OSError:
        return None
    m = re.search(r'^max_hp = (\d+)', s, re.M)
    if m:
        return int(m.group(1))
    m = re.search(r'\[ext_resource type="PackedScene"[^\]]*path="([^"]+)" id="base"\]', s)
    return scene_hp(m.group(1), depth + 1) if m and depth < 6 else None


def scene_patterns(path, depth=0):
    """敵シーンの EnemyShooterComponent の Patterns(res:// のパスの並び)"""
    try:
        s = _res(path)
    except OSError:
        return []
    ext = {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource [^\]]*path="([^"]+)" id="([^"]+)"\]', s)}
    m = re.search(r'\[node name="EnemyShooterComponent"[^\]]*\]\n(?:[^\[\n][^\n]*\n)*?patterns = Array\[[^\]]+\]\(\[(.*?)\]\)', s)
    if m:
        return [ext[i] for i in re.findall(r'ExtResource\("([^"]+)"\)', m.group(1)) if i in ext]
    m = re.search(r'\[ext_resource type="PackedScene"[^\]]*path="([^"]+)" id="base"\]', s)
    return scene_patterns(m.group(1), depth + 1) if m and depth < 6 else []


def strip_links(s):
    """作る版に写さない、一周目の版だけのつながり(二周目・作り直し・ANOTHER・HARD の追加)"""
    for key in ("second_loop", "revised_timeline", "revised_hard_timeline", "another_timeline", "hard_events", "another_events"):
        s = re.sub(r'^%s = .*\n?' % key, "", s, flags=re.M)
    s = re.sub(r'^\[ext_resource [^\n]*id="(l2_second_loop|rv_revised)"\]\n', "", s, flags=re.M)
    s = re.sub(r'\n\[sub_resource type="Resource" id="rv_hard_[^"]+"\]\n.*?(?=\n\[)', "", s, flags=re.S)
    s = re.sub(r'^\[ext_resource [^\n]*id="rv_[^"]+"\]\n', "", s, flags=re.M)  # build() が使う分は足し直す
    return re.sub(r'\n{3,}', "\n\n", s)


def build(stage):
    s = strip_links(_res(stage["src"]))
    ext = {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource [^\]]*path="([^"]+)" id="([^"]+)"\]', s)}
    pid = {v: k for k, v in ext.items()}
    spawn_id = pid["res://spawn_event.gd"]

    def ext_id(rtype, path, want):
        nonlocal s
        if path in pid:
            return pid[path]
        line = '[ext_resource type="%s" path="%s" id="%s"]\n' % (rtype, path, want)
        last = list(re.finditer(r'^\[ext_resource [^\n]*\n', s, re.M))[-1]
        s = s[:last.end()] + line + s[last.end():]
        pid[path] = want
        ext[want] = path
        return want

    shot_script = ext_id("Script", "res://Resources/ShotPatterns/shot_pattern.gd", "rv_shot_script")
    for name in MOVES:
        ext_id("Resource", MOVE_DIR + name + ".tres", "rv_" + name)
    for name in ("rv_n_chon", "rv_n_crescent"):
        ext_id("Resource", SHOT_DIR + name + ".tres", name)
    ext_id("PackedScene", FORBIDDEN_SCENE, "rv_forbidden")

    def pattern_array(paths):
        refs = ['ExtResource("%s")' % ext_id("Resource", p, "rv_p_" + os.path.basename(p)[:-5]) for p in paths]
        return 'Array[ExtResource("%s")]([%s])' % (shot_script, ", ".join(refs))

    sniper_patterns = pattern_array([SHOT_DIR + "rv_sniper_whip.tres"])  # 参照は、ブロックを集める前に足しておく(後で足すと位置がずれる)

    blocks = []
    for m in BLOCK.finditer(s):
        body = m.group(2)
        if kv_get(body, "script") != 'ExtResource("%s")' % spawn_id or kv_get(body, "enemy_scene") is None:
            continue
        scene_path = ext[re.search(r'"([^"]+)"', kv_get(body, "enemy_scene")).group(1)]
        blocks.append(dict(body=body, start=m.start(2), end=m.end(2), path=scene_path,
                           scene=os.path.basename(scene_path)[:-5], time=float(kv_get(body, "time") or 0.0)))

    def special(b):
        body = b["body"]
        if kv_get(body, "is_boss") == "true" or kv_get(body, "tag") or kv_get(body, "flight_curve"):
            return True
        if kv_get(body, "emerge") not in (None, "0"):
            return True
        ids = re.findall(r'ExtResource\("([^"]+)"\)', kv_get(body, "shot_patterns") or "")[1:]
        return any(("graze" in ext.get(i, "") or "ignite" in ext.get(i, "")) for i in ids)

    formation_index = 0
    late_index = 0
    counts = {"air": 0, "ground": 0, "moved": 0, "late": 0}
    for b in sorted(blocks, key=lambda b: b["time"]):
        body = b["body"]
        sc = b["scene"]
        air = sc in FORMATION_SCENES or sc in AIR_OTHER
        ground = sc in GROUND_ZAKO
        if sc in MINI_BOSSES and kv_get(body, "is_boss") != "true":
            b["body"] = kv_set(body, "mini_boss", "true")
            counts["mini"] = counts.get("mini", 0) + 1
            continue
        if not (air or ground):
            continue  # 小ボス・中ボス・ボス・列車・おとり・ワゴンなどは、そのまま(硬いまま)
        # ---- 体力: 柔らかく(突撃してくる敵は1発で落ちる)
        if stage.get("keep_all_hp"):
            pass
        elif sc in stage.get("hp_fixed", {}):
            body = kv_set(body, "hp_override", str(stage["hp_fixed"][sc]))
        elif sc == "charger":
            body = kv_set(body, "hp_override", "1")
        elif sc in stage.get("keep_hp", ()):
            pass
        else:
            base = int(kv_get(body, "hp_override") or 0) or scene_hp(b["path"]) or 100
            body = kv_set(body, "hp_override", str(max(ZAKO_HP_MIN, round(base * ZAKO_HP))))
        if stage.get("hp_mult") and sc not in stage.get("hp_fixed", {}) and sc != "charger" and not stage.get("keep_all_hp"):
            base = int(kv_get(body, "hp_override") or 0) or scene_hp(b["path"]) or 100
            body = kv_set(body, "hp_override", str(max(ZAKO_HP_MIN, round(base * stage["hp_mult"]))))
        if special(b):
            b["body"] = body
            continue
        if sc == "sniper":  # 速い弾は撃たせない(遅い5連ウィップに)
            body = kv_set(body, "shot_patterns", sniper_patterns)
        # ---- 数: 多めに(EASY / NORMAL の順。HARD は使わない)
        full = int(kv_get(body, "count") or 1)
        cba = kv_get(body, "count_below_another")
        base = int(cba) if cba is not None else full
        if air:
            e = base + min(3, math.ceil(base * 0.25)) if base > 0 else 0
            n = base + min(4, math.ceil(base * 0.5)) if base > 0 else 0
            counts["air"] += 1
        else:
            if base == 0:  # ANOTHER だけだった戦車も、作り直した EASY / NORMAL では出す(柔らかくて、のんびり撃つ)
                e, n = max(1, full // 2), full
            else:
                e, n = base, min(base + 1, max(full, base + 1))
            counts["ground"] += 1
        if n <= 0:
            b["body"] = body
            continue
        body = kv_set(body, "count_below_another", None)
        body = kv_set(body, "count_by_difficulty", "Array[int]([%d, %d])" % (e, n))
        step = vec(kv_get(body, "offset_step"))
        interval = float(kv_get(body, "interval") or 0.3)
        if n != full:
            if step != (0.0, 0.0) and full > 1:
                k = (full - 1) / float(max(n - 1, 1))
                body = kv_set(body, "offset_step", fvec(step[0] * k, step[1] * k))
            body = kv_set(body, "count", str(n))
        # ---- 空の編隊: イージングの付いた移動で、きちんと列を作って来る
        if sc in FORMATION_SCENES:
            move = FORMATION_CYCLE[formation_index % len(FORMATION_CYCLE)]
            if move not in LINE_ASTERN and n > 6:
                move = "rv_snake"  # 横一列にしては多すぎる隊列は、縦一列に
            body = kv_set(body, "move_pattern", 'ExtResource("rv_%s")' % move)
            if move in LINE_ASTERN:
                body = kv_set(body, "offset", None)
                body = kv_set(body, "offset_step", None)
                body = kv_set(body, "interval", "0.26")
            else:
                body = kv_set(body, "offset", fvec(-(n - 1) * 22.0, 0.0))
                body = kv_set(body, "offset_step", fvec(44.0, 0.0))
                body = kv_set(body, "interval", "0.06")
            body = kv_set(body, "alternate_mirror", None)
            body = kv_set(body, "mirror_x", "true" if formation_index % 2 == 1 else None)
            formation_index += 1
            counts["moved"] += 1
            # ---- 後半の面の NORMAL: ちょんよけ・三日月よけ(EASY は元の弾幕のまま)
            if stage["late_from"] is not None and b["time"] >= stage["late_from"]:
                kind = late_index % 3
                late_index += 1
                if kind < 2:
                    current = re.findall(r'ExtResource\("([^"]+)"\)', kv_get(body, "shot_patterns") or "")[1:]
                    paths = [ext[i] for i in current if i in ext] or scene_patterns(b["path"])
                    extra = SHOT_DIR + ("rv_n_chon.tres" if kind == 0 else "rv_n_crescent.tres")
                    body = kv_set(body, "shot_patterns", pattern_array([extra] + paths))
                    counts["late"] += 1
        elif air and step == (0.0, 0.0) and n > 1 and interval < 0.15:
            body = kv_set(body, "interval", "0.24")  # ひとかたまりで出ていた空の雑魚も、列にする
        b["body"] = body

    for b in sorted(blocks, key=lambda b: -b["start"]):
        s = s[:b["start"]] + b["body"] + s[b["end"]:]

    # ---- 倒してはいけない敵
    new_blocks = []
    for j, (t, dx) in enumerate(stage["forbidden"]):
        new_blocks.append(("rv_forbidden_%d" % j, "\n".join([
            'script = ExtResource("%s")' % spawn_id,
            'enemy_scene = ExtResource("rv_forbidden")',
            'move_pattern = ExtResource("rv_rv_forbidden_drift")',
            "power_drop_chance = 0.0",
            "offset = %s" % fvec(dx, 0.0),
            "time = %s" % ffloat(t)])))
    if new_blocks:
        i = s.find("\n[resource]")
        s = s[:i] + "".join('\n\n[sub_resource type="Resource" id="%s"]\n%s' % (rid, body) for rid, body in new_blocks) + s[i:]
        m = re.search(r'^(events = Array\[[^\]]+\]\(\[)(.*?)(\]\))$', s, re.M)
        s = s[:m.start(2)] + m.group(2) + "".join(', SubResource("%s")' % rid for rid, _ in new_blocks) + s[m.end(2):]

    # ---- ステージの設定: 雑魚の体力は上で決めたので、倍率は掛けない(小ボスは元の硬さ)。名前に印
    if not stage.get("keep_all_hp"):
        s = re.sub(r'^zako_hp_scale_below_another = .*\n', "", s, flags=re.M)
    s = re.sub(r'^(stage_name = ")(.*)(")$', lambda mm: mm.group(1) + mm.group(2) + " (Revised)" + mm.group(3), s, count=1, flags=re.M)
    s = re.sub(r'^(\[gd_resource [^\]]*?) uid="[^"]*"', r'\1', s, count=1)
    out = os.path.normpath(os.path.join(ROOT, stage["dst"]))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    if os.path.exists(out):
        old = open(out, encoding="utf-8").read().split("\n", 1)[0]
        if 'uid="' in old:
            s = old + s[s.index("\n"):]
    write_text(out, s)
    return counts, len(new_blocks)

# ======================================================================= 作り直した HARD の版

def build_hard(stage):
    """作り直した HARD のタイムライン(イグナイトが主役。一周目の版を元に)
      ・1・2面(hard_hp_cap): 雑魚の体力を上限まで下げる(Vespa のスナイパーで、1面は Lv3、2面は Lv4 から1発で落ちる)
      ・3・4面(hard_thin): 雑魚を少し間引き、空の編隊はイージングの付いた移動で来る(体力はそのまま)
      ・HARD だけの追加の波(hard_events)も、この版に入れる"""
    s = strip_links(_res(stage["src"]))
    ext = {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource [^\]]*path="([^"]+)" id="([^"]+)"\]', s)}
    pid = {v: k for k, v in ext.items()}
    spawn_id = pid["res://spawn_event.gd"]
    if stage.get("hard_thin"):
        for name in MOVES:  # 参照は、ブロックを集める前に足しておく
            if MOVE_DIR + name + ".tres" not in pid:
                last = list(re.finditer(r'^\[ext_resource [^\n]*\n', s, re.M))[-1]
                s = s[:last.end()] + '[ext_resource type="Resource" path="%s" id="rv_%s"]\n' % (MOVE_DIR + name + ".tres", name) + s[last.end():]
    scale_m = re.search(r'^zako_hp_scale_below_another = ([\d.]+)', s, re.M)
    hp_scale = float(scale_m.group(1)) if scale_m else 1.0
    blocks = []
    for m in BLOCK.finditer(s):
        body = m.group(2)
        if kv_get(body, "script") != 'ExtResource("%s")' % spawn_id or kv_get(body, "enemy_scene") is None:
            continue
        scene_path = ext[re.search(r'"([^"]+)"', kv_get(body, "enemy_scene")).group(1)]
        blocks.append(dict(body=body, start=m.start(2), end=m.end(2), path=scene_path,
                           scene=os.path.basename(scene_path)[:-5], time=float(kv_get(body, "time") or 0.0)))
    counts = {"hp": 0, "thinned": 0, "moved": 0}
    formation_index = 0
    for b in sorted(blocks, key=lambda b: b["time"]):
        body = b["body"]
        sc = b["scene"]
        air = sc in FORMATION_SCENES or sc in AIR_OTHER
        ground = sc in GROUND_ZAKO
        if not (air or ground) or kv_get(body, "is_boss") == "true" or kv_get(body, "tag"):
            continue
        if sc in stage.get("hp_fixed", {}):
            body = kv_set(body, "hp_override", str(int(stage["hp_fixed"][sc] / hp_scale)))  # ステージの倍率を掛けたあとで、決めた体力になる
            counts["hp"] += 1
        cap = stage.get("hard_hp_cap")
        if cap and sc != "charger":
            base = int(kv_get(body, "hp_override") or 0) or scene_hp(b["path"]) or 100
            if base * hp_scale > cap:  # ステージの倍率(zako_hp_scale_below_another)を掛けたあとで、上限に収める
                body = kv_set(body, "hp_override", str(int(cap / hp_scale)))
                counts["hp"] += 1
        if stage.get("hp_mult") and sc not in stage.get("hp_fixed", {}) and sc != "charger":
            base = int(kv_get(body, "hp_override") or 0) or scene_hp(b["path"]) or 100
            body = kv_set(body, "hp_override", str(max(ZAKO_HP_MIN, round(base * stage["hp_mult"]))))
            counts["hp"] += 1
        if stage.get("hard_thin") and not (kv_get(body, "flight_curve") or kv_get(body, "emerge") not in (None, "0")):
            full = int(kv_get(body, "count") or 1)
            cba = kv_get(body, "count_below_another")
            base = int(cba) if cba is not None else full
            n = base - (math.ceil(base * 0.2) if air else 1) if base >= 3 else base
            if n != base:
                step = vec(kv_get(body, "offset_step"))
                if step != (0.0, 0.0):
                    k = (base - 1) / float(max(n - 1, 1))
                    body = kv_set(body, "offset_step", fvec(step[0] * k, step[1] * k))
                body = kv_set(body, "count_below_another", str(n))
                counts["thinned"] += 1
            if sc in FORMATION_SCENES and n > 1:
                move = FORMATION_CYCLE[formation_index % len(FORMATION_CYCLE)]
                if move not in LINE_ASTERN and n > 6:
                    move = "rv_snake"
                body = kv_set(body, "move_pattern", 'ExtResource("rv_%s")' % move)
                if move in LINE_ASTERN:
                    body = kv_set(body, "offset", None)
                    body = kv_set(body, "offset_step", None)
                    body = kv_set(body, "interval", "0.22")
                else:
                    body = kv_set(body, "offset", fvec(-(n - 1) * 22.0, 0.0))
                    body = kv_set(body, "offset_step", fvec(44.0, 0.0))
                    body = kv_set(body, "interval", "0.06")
                body = kv_set(body, "alternate_mirror", None)
                body = kv_set(body, "mirror_x", "true" if formation_index % 2 == 1 else None)
                formation_index += 1
                counts["moved"] += 1
        b["body"] = body
    for b in sorted(blocks, key=lambda b: -b["start"]):
        s = s[:b["start"]] + b["body"] + s[b["end"]:]
    s = re.sub(r'^(stage_name = ")(.*)(")$', lambda mm: mm.group(1) + mm.group(2) + " (Revised HARD)" + mm.group(3), s, count=1, flags=re.M)
    s = re.sub(r'^(\[gd_resource [^\]]*?) uid="[^"]*"', r'\1', s, count=1)
    s, bodies = attach_hard_events(s, stage)
    s = s.rstrip("\n") + '\nhard_events = Array[ExtResource("%s")]([%s])\n' % (
        _event_script_id(s), ", ".join('SubResource("%s")' % rid for rid, _ in bodies))
    out = os.path.normpath(os.path.join(ROOT, stage["hard_dst"]))
    if os.path.exists(out):
        old = open(out, encoding="utf-8").read().split("\n", 1)[0]
        if 'uid="' in old:
            s = old + s[s.index("\n"):]
    write_text(out, s)
    return counts


def _event_script_id(s):
    return re.search(r'\[ext_resource [^\]]*path="res://stage_event.gd" id="([^"]+)"\]', s).group(1)


def attach_hard_events(s, stage):
    """HARD だけの追加の波(hard_events の中身)を、タイムラインの文 s に足す。(新しい文, [(id, 中身)]) を返す"""
    ext = {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource [^\]]*path="([^"]+)" id="([^"]+)"\]', s)}
    pid = {v: k for k, v in ext.items()}

    def ext_id(rtype, p, want):
        nonlocal s
        if p in pid:
            return pid[p]
        line = '[ext_resource type="%s" path="%s" id="%s"]\n' % (rtype, p, want)
        last = list(re.finditer(r'^\[ext_resource [^\n]*\n', s, re.M))[-1]
        s = s[:last.end()] + line + s[last.end():]
        pid[p] = want
        return want

    ids = dict(bait=ext_id("PackedScene", IGNITE_BAIT, "rv_bait"), formation=ext_id("PackedScene", FORMATION, "rv_formation"),
               wall=ext_id("Resource", WALL_HOLD, "rv_wall"),
               shot_script=ext_id("Script", "res://Resources/ShotPatterns/shot_pattern.gd", "rv_shot_script"),
               feast=ext_id("Resource", SHOT_DIR + "rv_h_feast.tres", "rv_feast"))
    ext_id("Script", "res://stage_event.gd", "rv_event_script")
    bodies = hard_event_bodies(stage, pid["res://spawn_event.gd"], ids)
    i = s.find("\n[resource]")
    s = s[:i] + "".join('\n\n[sub_resource type="Resource" id="%s"]\n%s' % (rid, body) for rid, body in bodies) + s[i:]
    return s, bodies

# ======================================================================= 一周目の版へつなぐ(revised_timeline・revised_hard_timeline と hard_events)

def hard_event_bodies(stage, spawn_id, ids):
    out = []
    for j, (t, kind) in enumerate(stage["hard"]):
        if kind == "bait":
            # イグナイトのおとり(イグナイトで倒すと COUNTER! で大量の点)
            out.append(("rv_hard_%d" % j, "\n".join([
                'script = ExtResource("%s")' % spawn_id, 'enemy_scene = ExtResource("%s")' % ids["bait"],
                'tag = "ignite_chance"', "count = 3", "interval = 0.35", "offset = Vector2(-110, 10)",
                "offset_step = Vector2(110, 0)", "hard_and_above_only = true", "time = %s" % ffloat(t)])))
        else:
            # 焼くための厚い幕: 柔らかい編隊が上で止まって、遅くて濃い扇を撒く(グレイズで溜めて、イグナイトで一気に焼く)
            for side, mirror in ((0, False), (1, True)):
                lines = ['script = ExtResource("%s")' % spawn_id, 'enemy_scene = ExtResource("%s")' % ids["formation"],
                         'move_pattern = ExtResource("%s")' % ids["wall"],
                         'shot_patterns = Array[ExtResource("%s")]([ExtResource("%s")])' % (ids["shot_script"], ids["feast"]),
                         "hp_override = 260", "count = 3", "interval = 0.12", "offset = Vector2(-150, 0)",
                         "offset_step = Vector2(48, 12)", "power_drop_chance = 0.0", "hard_and_above_only = true",
                         "time = %s" % ffloat(t + side * 1.2)]
                if mirror:
                    lines.insert(3, "mirror_x = true")
                out.append(("rv_hard_%d_%d" % (j, side), "\n".join(lines)))
    return out


def link(stage):
    path = os.path.join(ROOT, stage["src"])
    s = open(path, encoding="utf-8").read()
    # 前に足したものを外してから、足し直す
    s = re.sub(r'^(revised_timeline|revised_hard_timeline|hard_events) = .*\n?', "", s, flags=re.M)
    s = re.sub(r'\n\[sub_resource type="Resource" id="rv_hard_[^"]+"\]\n.*?(?=\n\[)', "", s, flags=re.S)
    s = re.sub(r'^\[ext_resource [^\n]*id="rv_[^"]+"\]\n', "", s, flags=re.M)
    s = re.sub(r'\n{3,}', "\n\n", s)
    s, bodies = attach_hard_events(s, stage)  # 作り直した HARD の版が無いときの分(ふだんは revised_hard_timeline を使う)

    def add_ext(p, want):
        nonlocal s
        last = list(re.finditer(r'^\[ext_resource [^\n]*\n', s, re.M))[-1]
        s = s[:last.end()] + '[ext_resource type="Resource" path="%s" id="%s"]\n' % (p, want) + s[last.end():]
        return want

    revised = add_ext("res://" + stage["dst"], "rv_revised")
    tail = '\nrevised_timeline = ExtResource("%s")' % revised
    if stage.get("hard_dst"):
        tail += '\nrevised_hard_timeline = ExtResource("%s")' % add_ext("res://" + stage["hard_dst"], "rv_revised_hard")
    s = s.rstrip("\n") + tail + '\nhard_events = Array[ExtResource("%s")]([%s])\n' % (
        _event_script_id(s), ", ".join('SubResource("%s")' % rid for rid, _ in bodies))
    write_text(path, s)
    return len(bodies)


if __name__ == "__main__":
    build_shots()
    build_moves()
    for st in STAGES:
        counts, forbidden = build(st)
        hard_counts = build_hard(st) if st.get("hard_dst") else None
        hard = link(st)
        print("%s: %s 倒してはいけない敵 %d / HARD の追加 %d / HARD の版 %s" % (st["dst"], counts, forbidden, hard, hard_counts))
    # 3・4面: 隊列の組み直し(stage_waves.py)と、イグナイトの場面(ignite_scenes.py)を、作った版の上に載せる
    import stage_waves
    stage_waves.main(only_revised=True)
