"""cave_dfk.py / cave_ddp.py / cave_ketsui.py の弾幕を、HTMLプレビューに入れ直す。Run: python tools/gen/cave_dfk_preview.py
preview/ketsui_barrages/index.html の「const GD=...」の行を、ゲームの弾幕と同じ数値に置きかえる。"""
import json
import os
import re
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cave_ddp
import cave_dfk
import cave_ketsui
from shotgen import ROOT, _auto_bullet

HTML = os.path.join(ROOT, "preview", "ketsui_barrages", "index.html")
COLOR = {"E_Magenta_Aim": "pink", "E_Red_Normal": "red", "E_Blue_Cian": "blue", "E_Indigo_Slow": "violet", "E_Black_Orb": "iron"}
KEYS = {"start_delay": "d", "shot_count": "n", "interval": "i", "pause": "z", "bullet_count": "w", "spread_angle": "s", "base_angle": "b",
        "rotate_per_shot": "r", "reverse_every_shots": "rv", "spawn_radius": "o", "parallel_spacing": "l", "bullet_speed": "v",
        "line_count": "k", "line_speed_ratio": "kr", "random_angle": "ra", "split_time": "st", "muzzle_offsets": "m",
        "angle_wave_amplitude": "wa", "angle_wave_shots": "ws", "angle_wave_step": "wt", "random_speed_ratio": "rs", "random_shot_angle": "rq",
        "launch_speed_step": "ls", "bullet_scale": "bs", "spiral_speed_ratio": "sr"}
SKIP = {"skip_auto_tuning", "another_made", "random_seed", "bullet", "motion", "with_", "split", "aim_at_player", "aim_once_per_burst"}
# ShotPattern の初めの値(書いていないときにゲームが使う値)
BASE = {"start_delay": 0.5, "interval": 0.1, "pause": 1.5, "bullet_speed": 250.0, "aim_at_player": True}


def conv(p):
    unknown = set(p) - set(KEYS) - SKIP
    if unknown:
        raise SystemExit("プレビューが知らない設定: %s" % sorted(unknown))
    q = {**BASE, **p}
    d = {KEYS[k]: v for k, v in q.items() if k in KEYS and v}
    d["c"] = COLOR[p.get("bullet") or _auto_bullet(p)]
    if q["aim_at_player"]:
        d["a"] = 2 if p.get("aim_once_per_burst") else 1
    if p.get("motion"):
        for s in p["motion"]:
            if s["turn"] not in ("keep", "aim", "add") or (s["angle"] and s["turn"] != "add") or s["av"] or s["speed"] is None or s["trans"] not in ("linear", "sine") or s["ease"] != "out":
                raise SystemExit("プレビューが知らない動き: %s" % s)
        d["q"] = [[s["duration"], s["speed"], int(s["trans"] == "sine")] + ([1] if s["turn"] == "aim" else [2, s["angle"]] if s["turn"] == "add" else [])
                  for s in p["motion"]] # 4つめが 1 なら区間の始めに自機の方を向く、2 なら5つめの角度だけ向きを変える
    if p.get("with_"):
        d["y"] = [conv(x) for x in p["with_"]]
    if p.get("split"):
        d["x"] = conv(p["split"])
    return d


data = {f.__name__: [conv(f(L)) for L in range(4)] for f in cave_dfk.ALL + cave_ddp.ALL + cave_ketsui.ALL}
with open(HTML, encoding="utf-8", newline="") as fh:
    html = fh.read()
line = "const GD=" + json.dumps(data, separators=(",", ":")) + ";"
html, n = re.subn(r"const GD=[^\n]*", lambda m: line, html, count=1)
if n != 1:
    raise SystemExit("index.html に const GD= の行がない")
with open(HTML, "w", encoding="utf-8", newline="") as fh:
    fh.write(html)
print("OK", len(line), "文字")
