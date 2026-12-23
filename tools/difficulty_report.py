"""difficulty_survey の結果(tools/survey_out/*.json)を集計して、難易度の指数・難所リスト・グラフ(HTML + SVG)を作る。
   python tools/difficulty_report.py [seed=1]
   出力: tools/survey_out/report.html, tools/survey_out/report.md, tools/survey_out/summary.json
指数の作り方は、report.md の先頭に書く。"""
import json, glob, os, sys, math, statistics as st
from collections import defaultdict, Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.environ.get("SURVEY_DIR") or os.path.join(ROOT, "tools", "survey_out")
SEED = int(sys.argv[1]) if len(sys.argv) > 1 else 1
SUBSET = [int(x) for x in os.environ.get("SURVEY_BOTS", "0,1,2,3,4,5,6,7,8").split(",")]
DIFFS = ["EASY", "NORMAL", "HARD", "ANOTHER"]
STAGES = [1, 2, 3, 4]
BOTS = ["静止", "初心者", "慣れ始め", "ふつう", "中級", "上級", "エキスパート", "達人", "超人"]

runs = {}
for path in glob.glob(os.path.join(OUT, f"s*_d*_b*_seed{SEED}.json")):
    d = json.load(open(path, encoding="utf-8"))
    runs[(d["stage"], d["difficulty"], d["bot"])] = d

# クリアできずに上限まで居続けた実行は、同じ面・難易度でクリアした実行の長さ(中央値)の 1.2 倍までで切る(居続けた時間を、指数に入れない)
def _trim_stuck():
    by = defaultdict(list)
    for k, r in runs.items():
        if r["cleared"]:
            by[(k[0], k[1])].append(r["t_end"])
    for k, r in runs.items():
        ts = by.get((k[0], k[1]))
        if r["cleared"] or not ts:
            continue
        limit = st.median(ts) * 1.2
        if r["t_end"] <= limit:
            continue
        ws = [w for w in r["windows"] if w["t"] < limit]
        r["windows"] = ws
        r["hits"] = sum(w["hits"] for w in ws)
        r["traps"] = sum(w["traps"] for w in ws)
        r["t_end"] = limit
        r["trimmed"] = True
_trim_stuck()

def windows(s, d, b):
    r = runs.get((s, d, b))
    return r["windows"] if r else []

def clip01(x):
    return max(0.0, min(1.0, x))

# ---- 指標 ----
# 被弾圧力: 腕前1〜8のロボットの「1 分あたりの被弾」を、4 回で頭打ちにして平均(0〜1)。ステージの長さに左右されない。
HIT_REF = 4.0
# 要求腕前: 1 分あたりの被弾がこれ以下になる、いちばん下手なロボット
NEED_RATE = 1.0
# 弾の多さ: 画面の中の弾の数の平均 / 250 (頭打ち)
BULLET_REF = 250.0
# 袋小路: 1 分あたりの、逃げ道がない瞬間(腕前5〜8)/ 6
TRAP_REF = 6.0

def cell(s, d):
    """ステージ s・難易度 d の指標をまとめる"""
    used = [b for b in range(9) if b in SUBSET]  # 腕前を絞って計る(環境変数 SURVEY_BOTS。既定は全員)
    rs = {b: runs.get((s, d, b)) for b in used}
    if any(v is None for v in rs.values()):
        return None
    skill = [b for b in used if b >= 1]
    trapb = [b for b in used if b >= 5]
    dur = statistics_duration(rs)
    hits = {b: rs[b]["hits"] for b in used}
    # 弾の数(ロボットで大きく変わらないので、全員の窓の平均を中央値で)
    bullets_win = defaultdict(list)
    for b in used:
        for w in rs[b]["windows"]:
            if w["n"] > 0:
                bullets_win[round(w["t"])].append(w["bullets_sum"] / w["n"])
    bullets_avg = st.mean(st.median(v) for v in bullets_win.values()) if bullets_win else 0.0
    bullets_peak = max((w["bullets_max"] for b in used for w in rs[b]["windows"]), default=0)
    # 逃げ場(腕前1〜8の平均と、静止の 0)
    free_n = sum(w["free_n"] for b in skill for w in rs[b]["windows"])
    free_sum = sum(w["free_sum"] for b in skill for w in rs[b]["windows"])
    free_lt20 = sum(w["free_lt20"] for b in skill for w in rs[b]["windows"])
    free_avg = free_sum / free_n if free_n else 1.0
    tight_share = free_lt20 / free_n if free_n else 0.0
    # 静止の危険は、静止ロボット(その場に居続ける)で測る
    sn = sum(w["still_n"] for w in rs[0]["windows"]) if 0 in rs else 0
    sd = sum(w["still_danger"] for w in rs[0]["windows"]) if 0 in rs else 0
    still_danger = sd / sn if sn else 0.0
    # 袋小路(腕前5〜8 の 1 分あたり)
    traps = sum(rs[b]["traps"] for b in trapb)
    minutes = max(sum(rs[b]["t_end"] for b in trapb) / 60.0, 0.01)
    trap_rate = traps / minutes
    rate = {b: hits[b] / max(rs[b]["t_end"] / 60.0, 0.5) for b in used}
    hit_pressure = st.mean(clip01(rate[b] / HIT_REF) for b in skill)
    # 要求腕前: 1 分あたりの被弾が NEED_RATE 以下になる、いちばん下手なロボット(なければ 9)
    need = 9
    for b in skill:
        if rate[b] <= NEED_RATE:
            need = b
            break
    idx_parts = {
        "hit": hit_pressure,
        "bullets": clip01(bullets_avg / BULLET_REF),
        "narrow": clip01((1.0 - free_avg) * 2.0 + tight_share),
        "still": clip01(still_danger * 2.0),
        "trap": clip01(trap_rate / TRAP_REF),
    }
    index = 100.0 * (0.35 * idx_parts["hit"] + 0.15 * idx_parts["bullets"] + 0.20 * idx_parts["narrow"] + 0.20 * idx_parts["still"] + 0.10 * idx_parts["trap"])
    return {
        "stage": s, "diff": d, "duration": dur, "hits": hits, "bullets_avg": bullets_avg, "bullets_peak": bullets_peak,
        "free_avg": free_avg, "tight_share": tight_share, "still_danger": still_danger, "still_hits": hits.get(0, 0),
        "traps": traps, "trap_rate": trap_rate, "walls": sum(rs[b]["walls"] for b in trapb), "need": need,
        "parts": idx_parts, "index": index, "cleared": all(rs[b]["cleared"] for b in skill),
    }

def statistics_duration(rs):
    return st.median(rs[b]["t_end"] for b in rs if b >= 1)

cells = {}
for s in STAGES:
    for d in range(4):
        c = cell(s, d)
        if c:
            cells[(s, d)] = c

# ---- 窓ごとの指数(難易度曲線と難所に使う) ----
def window_scores(s, d):
    out = []
    n_win = max((len(runs[(s, d, b)]["windows"]) for b in range(9) if (s, d, b) in runs), default=0)
    for i in range(n_win):
        ws = {b: (runs[(s, d, b)]["windows"][i] if (s, d, b) in runs and i < len(runs[(s, d, b)]["windows"]) else None) for b in range(9)}
        hits_by_bot = {b: ws[b]["hits"] for b in range(9) if ws[b]}
        hit_p = st.mean(clip01(hits_by_bot.get(b, 0) / 3.0) for b in range(1, 9))
        bl = [ws[b]["bullets_sum"] / ws[b]["n"] for b in range(9) if ws[b] and ws[b]["n"]]
        bullets = st.median(bl) if bl else 0.0
        fn = sum(ws[b]["free_n"] for b in range(1, 9) if ws[b])
        fs = sum(ws[b]["free_sum"] for b in range(1, 9) if ws[b])
        fl = sum(ws[b]["free_lt20"] for b in range(1, 9) if ws[b])
        free = fs / fn if fn else 1.0
        tight = fl / fn if fn else 0.0
        sn = ws[0]["still_n"] if ws[0] else 0
        sdg = ws[0]["still_danger"] / sn if sn else 0.0
        traps = sum(ws[b]["traps"] for b in range(5, 9) if ws[b])
        parts = (hit_p, clip01(bullets / BULLET_REF), clip01((1.0 - free) * 2.0 + tight), clip01(sdg * 2.0), clip01(traps / 4.0))
        idx = 100.0 * (0.35 * parts[0] + 0.15 * parts[1] + 0.20 * parts[2] + 0.20 * parts[3] + 0.10 * parts[4])
        boss = any(ws[b]["boss"] for b in range(9) if ws[b])
        top_hits = sum(hits_by_bot.get(b, 0) for b in range(5, 9))
        out.append({"i": i, "t": i * 10, "index": idx, "bullets": bullets, "free": free, "still": sdg, "traps": traps, "boss": boss,
                    "hits_all": sum(hits_by_bot.get(b, 0) for b in range(1, 9)), "hits_top": top_hits,
                    "hits_super": hits_by_bot.get(8, 0)})
    return out

wscores = {(s, d): window_scores(s, d) for s in STAGES for d in range(4) if (s, d) in cells}

# ---- 難所リスト ----
def hard_spots():
    spots = []
    for (s, d), ws in wscores.items():
        if not ws:
            continue
        vals = [w["index"] for w in ws]
        mu, sd_ = st.mean(vals), (st.pstdev(vals) or 1.0)
        for w in ws:
            reasons = []
            if w["hits_top"] >= 4:
                reasons.append(f"上級〜超人が10秒で {w['hits_top']} 回被弾")
            if w["hits_super"] >= 2:
                reasons.append(f"超人でも {w['hits_super']} 回被弾")
            if w["free"] < 0.35:
                reasons.append(f"逃げ場 {w['free'] * 100:.0f}%")
            if w["still"] > 0.9 and w["bullets"] > 150:
                reasons.append("止まっていると必ず当たる密度")
            if w["traps"] >= 4:
                reasons.append(f"逃げ道なし {w['traps']} 回")
            if w["index"] > mu + 1.5 * sd_ and w["index"] > 45:
                reasons.append(f"その面の平均+{(w['index'] - mu) / sd_:.1f}σ")
            if reasons:
                # 弾幕名: 窓の中の被弾の記録から
                pats = Counter()
                bosses = Counter()
                for b in range(1, 9):
                    r = runs.get((s, d, b))
                    if not r:
                        continue
                    for h in r["hit_list"]:
                        if w["t"] <= h["t"] < w["t"] + 10:
                            for p in h["pats"]:
                                pats[p] += 1
                            for bb in h["boss"]:
                                bosses[bb] += 1
                spots.append({"stage": s, "diff": d, "t": w["t"], "index": w["index"], "reasons": reasons,
                              "pats": [p for p, _ in pats.most_common(3)], "boss": [b for b, _ in bosses.most_common(2)],
                              "hits_all": w["hits_all"], "hits_top": w["hits_top"], "bullets": w["bullets"], "free": w["free"]})
    spots.sort(key=lambda x: -x["index"])
    return spots

spots = hard_spots()

# ---- 難易度曲線の検査 ----
def curve_checks():
    msgs = []
    # 難易度が上がるほど、同じステージの指数が上がるか
    for s in STAGES:
        vals = [cells[(s, d)]["index"] if (s, d) in cells else None for d in range(4)]
        for d in range(3):
            if vals[d] is not None and vals[d + 1] is not None and vals[d + 1] < vals[d]:
                msgs.append(f"ステージ{s}: {DIFFS[d + 1]}({vals[d + 1]:.0f}) が {DIFFS[d]}({vals[d]:.0f}) より易しい")
    # ステージが進むほど上がるか(各難易度)
    for d in range(4):
        vals = [cells[(s, d)]["index"] if (s, d) in cells else None for s in STAGES]
        for i in range(3):
            if vals[i] is not None and vals[i + 1] is not None and vals[i + 1] < vals[i] - 3.0:
                msgs.append(f"{DIFFS[d]}: ステージ{i + 2}({vals[i + 1]:.0f}) がステージ{i + 1}({vals[i]:.0f}) より易しい")
    return msgs

checks = curve_checks()

# ---- 全体の指数 ----
overall = {}
for d in range(4):
    cs = [cells[(s, d)] for s in STAGES if (s, d) in cells]
    if cs:
        w = [c["duration"] for c in cs]
        overall[d] = {"mean": sum(c["index"] * x for c, x in zip(cs, w)) / sum(w), "peak": max(c["index"] for c in cs)}
overall_game = st.mean(v["mean"] for v in overall.values()) if overall else 0.0

# ---- SVG ----
COLORS = ["#4da3ff", "#4dd47a", "#ffb94d", "#ff5d5d"]

def svg_open(w, h):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" font-family="sans-serif" font-size="11">'

def axis(x0, y0, w, h, ymax, ylabel, ticks=5):
    s = f'<rect x="{x0}" y="{y0}" width="{w}" height="{h}" fill="#1b1d22" stroke="#444"/>'
    for i in range(ticks + 1):
        y = y0 + h - h * i / ticks
        v = ymax * i / ticks
        s += f'<line x1="{x0}" x2="{x0 + w}" y1="{y:.1f}" y2="{y:.1f}" stroke="#333"/><text x="{x0 - 6}" y="{y + 4:.1f}" fill="#aaa" text-anchor="end">{v:.0f}</text>'
    s += f'<text x="{x0 - 38}" y="{y0 + h / 2}" fill="#aaa" transform="rotate(-90 {x0 - 38} {y0 + h / 2})" text-anchor="middle">{ylabel}</text>'
    return s

def chart_curve():
    W, H = 640, 330
    x0, y0, w, h = 60, 20, 560, 250
    ymax = max(100.0, max((c["index"] for c in cells.values()), default=100.0) * 1.05)
    s = svg_open(W, H) + axis(x0, y0, w, h, ymax, "難易度指数")
    for i, stg in enumerate(STAGES):
        x = x0 + w * (i + 0.5) / 4
        s += f'<text x="{x}" y="{y0 + h + 18}" fill="#ccc" text-anchor="middle">ステージ{stg}</text>'
    for d in range(4):
        pts = []
        for i, stg in enumerate(STAGES):
            c = cells.get((stg, d))
            if c:
                pts.append((x0 + w * (i + 0.5) / 4, y0 + h - h * c["index"] / ymax, c["index"]))
        if pts:
            s += f'<polyline fill="none" stroke="{COLORS[d]}" stroke-width="2.5" points="' + " ".join(f"{x:.1f},{y:.1f}" for x, y, _ in pts) + '"/>'
            for x, y, v in pts:
                s += f'<circle cx="{x:.1f}" cy="{y:.1f}" r="4" fill="{COLORS[d]}"/><text x="{x:.1f}" y="{y - 8:.1f}" fill="{COLORS[d]}" text-anchor="middle">{v:.0f}</text>'
        s += f'<rect x="{x0 + 10 + d * 110}" y="{H - 24}" width="12" height="12" fill="{COLORS[d]}"/><text x="{x0 + 28 + d * 110}" y="{H - 14}" fill="#ccc">{DIFFS[d]}</text>'
    return s + "</svg>"

def chart_timeline(d):
    W, H = 760, 220
    x0, y0, w, h = 50, 15, 690, 160
    total = sum(len(wscores.get((s, d), [])) for s in STAGES)
    if total == 0:
        return ""
    ymax = 100.0
    s = svg_open(W, H) + axis(x0, y0, w, h, ymax, "窓の指数", 4)
    pos = 0
    for stg in STAGES:
        ws = wscores.get((stg, d), [])
        if not ws:
            continue
        xs = x0 + w * pos / total
        xe = x0 + w * (pos + len(ws)) / total
        s += f'<line x1="{xs:.1f}" x2="{xs:.1f}" y1="{y0}" y2="{y0 + h}" stroke="#666" stroke-dasharray="3,3"/><text x="{(xs + xe) / 2:.1f}" y="{y0 + h + 14}" fill="#ccc" text-anchor="middle">ステージ{stg}</text>'
        pts = []
        for i, wd in enumerate(ws):
            x = x0 + w * (pos + i + 0.5) / total
            y = y0 + h - h * min(wd["index"], ymax) / ymax
            pts.append(f"{x:.1f},{y:.1f}")
            if wd["boss"]:
                s += f'<rect x="{x - w / total / 2:.1f}" y="{y0}" width="{w / total:.1f}" height="{h}" fill="#ff5d5d" opacity="0.10"/>'
        s += f'<polyline fill="none" stroke="{COLORS[d]}" stroke-width="2" points="' + " ".join(pts) + '"/>'
        pos += len(ws)
    s += f'<text x="{x0 + 4}" y="{y0 + 12}" fill="#ff8a8a">赤い帯=ボス戦</text>'
    return s + "</svg>"

def chart_bullets():
    W, H = 640, 300
    x0, y0, w, h = 60, 20, 560, 220
    ymax = max(50.0, max((c["bullets_avg"] for c in cells.values()), default=50.0) * 1.15)
    s = svg_open(W, H) + axis(x0, y0, w, h, ymax, "画面の弾の数(平均)")
    gw = w / 4
    for i, stg in enumerate(STAGES):
        s += f'<text x="{x0 + gw * (i + 0.5)}" y="{y0 + h + 16}" fill="#ccc" text-anchor="middle">ステージ{stg}</text>'
        for d in range(4):
            c = cells.get((stg, d))
            if not c:
                continue
            bw = gw / 5.5
            x = x0 + gw * i + gw * 0.12 + d * bw * 1.15
            bh = h * c["bullets_avg"] / ymax
            s += f'<rect x="{x:.1f}" y="{y0 + h - bh:.1f}" width="{bw:.1f}" height="{bh:.1f}" fill="{COLORS[d]}"/><text x="{x + bw / 2:.1f}" y="{y0 + h - bh - 3:.1f}" fill="{COLORS[d]}" text-anchor="middle" font-size="9">{c["bullets_avg"]:.0f}</text>'
    for d in range(4):
        s += f'<rect x="{x0 + 10 + d * 110}" y="{H - 24}" width="12" height="12" fill="{COLORS[d]}"/><text x="{x0 + 28 + d * 110}" y="{H - 14}" fill="#ccc">{DIFFS[d]}</text>'
    return s + "</svg>"

def chart_skill():
    """腕前(ロボット1〜8)ごとの、ステージ全体の被弾数(難易度ごとの線。4ステージの合計)"""
    W, H = 640, 320
    x0, y0, w, h = 60, 20, 560, 240
    tot = {d: [sum(cells[(s, d)]["hits"][b] for s in STAGES if (s, d) in cells) for b in range(1, 9)] for d in range(4)}
    ymax = max(10.0, max((max(v) for v in tot.values() if v), default=10.0) * 1.1)
    s = svg_open(W, H) + axis(x0, y0, w, h, ymax, "被弾の合計(4ステージ)")
    for i, b in enumerate(range(1, 9)):
        x = x0 + w * (i + 0.5) / 8
        s += f'<text x="{x:.1f}" y="{y0 + h + 16}" fill="#ccc" text-anchor="middle" font-size="10">{BOTS[b]}</text>'
    for d in range(4):
        pts = [(x0 + w * (i + 0.5) / 8, y0 + h - h * v / ymax) for i, v in enumerate(tot[d])]
        s += f'<polyline fill="none" stroke="{COLORS[d]}" stroke-width="2.5" points="' + " ".join(f"{x:.1f},{y:.1f}" for x, y in pts) + '"/>'
        for (x, y), v in zip(pts, tot[d]):
            s += f'<circle cx="{x:.1f}" cy="{y:.1f}" r="3" fill="{COLORS[d]}"/>'
    for d in range(4):
        s += f'<rect x="{x0 + 10 + d * 110}" y="{H - 24}" width="12" height="12" fill="{COLORS[d]}"/><text x="{x0 + 28 + d * 110}" y="{H - 14}" fill="#ccc">{DIFFS[d]}</text>'
    return s + "</svg>"

def chart_room():
    W, H = 640, 300
    x0, y0, w, h = 60, 20, 560, 220
    s = svg_open(W, H) + axis(x0, y0, w, h, 100, "逃げ場の割合(%)")
    gw = w / 4
    for i, stg in enumerate(STAGES):
        s += f'<text x="{x0 + gw * (i + 0.5)}" y="{y0 + h + 16}" fill="#ccc" text-anchor="middle">ステージ{stg}</text>'
        for d in range(4):
            c = cells.get((stg, d))
            if not c:
                continue
            bw = gw / 5.5
            x = x0 + gw * i + gw * 0.12 + d * bw * 1.15
            bh = h * c["free_avg"]
            s += f'<rect x="{x:.1f}" y="{y0 + h - bh:.1f}" width="{bw:.1f}" height="{bh:.1f}" fill="{COLORS[d]}"/><text x="{x + bw / 2:.1f}" y="{y0 + h - bh - 3:.1f}" fill="{COLORS[d]}" text-anchor="middle" font-size="9">{c["free_avg"] * 100:.0f}</text>'
    for d in range(4):
        s += f'<rect x="{x0 + 10 + d * 110}" y="{H - 24}" width="12" height="12" fill="{COLORS[d]}"/><text x="{x0 + 28 + d * 110}" y="{H - 14}" fill="#ccc">{DIFFS[d]}</text>'
    return s + "</svg>"

# ---- 出力 ----
def fmt_t(t):
    return f"{int(t) // 60}:{int(t) % 60:02d}"

lines = []
lines.append("# 難易度調査(テストプレイロボット 9 体)\n")
lines.append(f"seed={SEED}。計測は `tools/difficulty_survey.tscn`(ノードの弾 / 機体 phoenix / 倍速 4 / イグナイトは腕前3以上が使う: 当たりそうなとき跳ね返し・雑魚戦でゲージに応じて・ボス戦は溜まったら全部。ボスは形態ごとに 60 秒まで耐え、それ以降は体力を削って先へ進める)。集計は `tools/difficulty_report.py`。\n")
lines.append("## 指数の作り方\n")
lines.append("ステージ×難易度ごとの **難易度指数(0〜100)** = 100 × (0.35×被弾圧力 + 0.15×弾の多さ + 0.20×逃げ場の狭さ + 0.20×静止の危険 + 0.10×袋小路)\n")
lines.append(f"- 被弾圧力: 腕前 1〜8 のロボットの 1 分あたりの被弾を、{HIT_REF:.0f} 回で頭打ちにした平均(0〜1)")
lines.append(f"- 弾の多さ: 画面の中の弾の数の平均 ÷ {BULLET_REF:.0f}(頭打ち 1)")
lines.append("- 逃げ場の狭さ: グレイズ範囲の3倍の円の上に点を並べ、今〜0.3 秒先の弾に当たらない点の割合を「逃げ場」とし、(1 − 逃げ場)×2 + 逃げ場が 20% を切った時間の割合(頭打ち 1)")
lines.append("- 静止の危険: 静止ロボットで、その場に止まったままだと 1 秒以内に弾に当たる時間の割合 ×2(頭打ち 1)")
lines.append(f"- 袋小路: 腕前 5〜8 が、どの動きでも先の数フレームで当たる瞬間の 1 分あたりの数 ÷ {TRAP_REF:.0f}(頭打ち 1)")
lines.append("- 全体の指数 = 各難易度のステージ指数を、ステージの長さで重みづけした平均。ゲーム全体 = 4 難易度の平均。\n")
lines.append("## 難易度ごとの指数\n")
lines.append("| 難易度 | " + " | ".join(f"ステージ{s}" for s in STAGES) + " | 全体(平均) | 最大 |")
lines.append("|---|" + "---|" * 6)
for d in range(4):
    row = [f"{cells[(s, d)]['index']:.0f}" if (s, d) in cells else "-" for s in STAGES]
    ov = overall.get(d)
    lines.append(f"| {DIFFS[d]} | " + " | ".join(row) + f" | **{ov['mean']:.0f}** | {ov['peak']:.0f} |" if ov else f"| {DIFFS[d]} | - |")
lines.append(f"\n**ゲーム全体の難易度指数: {overall_game:.0f}**\n")
lines.append("## ステージ×難易度の内訳\n")
lines.append("| 面 | 難易度 | 指数 | 長さ | 弾(平均/最大) | 逃げ場 | 20%未満の時間 | 静止で当たる | 静止ロボの被弾 | 袋小路/分 | 要求腕前 | 被弾(初心者→超人) |")
lines.append("|---|---|---|---|---|---|---|---|---|---|---|---|")
for s in STAGES:
    for d in range(4):
        c = cells.get((s, d))
        if not c:
            continue
        hits_txt = "/".join(str(c["hits"][b]) for b in range(1, 9))
        need = BOTS[c["need"]] if c["need"] < 9 else "超人でも不足"
        lines.append(f"| {s} | {DIFFS[d]} | **{c['index']:.0f}** | {fmt_t(c['duration'])} | {c['bullets_avg']:.0f} / {c['bullets_peak']} | {c['free_avg'] * 100:.0f}% | {c['tight_share'] * 100:.0f}% | {c['still_danger'] * 100:.0f}% | {c['still_hits']} | {c['trap_rate']:.1f} | {need} | {hits_txt} |")
lines.append("\n「要求腕前」= 1 分あたりの被弾が 1 回以下になる、いちばん下手なロボット。\n")
lines.append("## 難易度曲線の検査\n")
if checks:
    for m in checks:
        lines.append(f"- ⚠ {m}")
else:
    lines.append("- 難易度が上がるほど、ステージが進むほど、指数が下がる所はなかった(逆転なし)")
lines.append("\n## 難しいところのリスト(上位)\n")
lines.append("| 面 | 難易度 | 時間 | 窓の指数 | 理由 | 被弾した弾幕 | ボス |")
lines.append("|---|---|---|---|---|---|---|")
for sp in spots[:40]:
    lines.append(f"| {sp['stage']} | {DIFFS[sp['diff']]} | {fmt_t(sp['t'])}〜{fmt_t(sp['t'] + 10)} | {sp['index']:.0f} | {' / '.join(sp['reasons'])} | {', '.join(sp['pats']) or '-'} | {', '.join(sp['boss']) or '-'} |")
open(os.path.join(OUT, "report.md"), "w", encoding="utf-8").write("\n".join(lines) + "\n")

html = ["<!DOCTYPE html><html lang='ja'><head><meta charset='utf-8'><title>Ignite 難易度調査</title>",
        "<style>body{background:#14161a;color:#ddd;font-family:sans-serif;max-width:900px;margin:24px auto;padding:0 16px}h1,h2{color:#fff}table{border-collapse:collapse;font-size:12px;margin:8px 0}td,th{border:1px solid #333;padding:3px 7px}th{background:#22252b}.big{font-size:30px;color:#ffb94d}code{color:#9cf}svg{background:#14161a;margin:6px 0}</style></head><body>",
        "<h1>Ignite 難易度調査</h1>", f"<p>ゲーム全体の難易度指数: <span class='big'>{overall_game:.0f}</span> / 100 (ロボット9体・seed {SEED})</p>"]
html.append("<h2>難易度曲線(ステージ別)</h2>" + chart_curve())
html.append("<h2>時間を通した難易度(10秒ごと)</h2>")
for d in range(4):
    html.append(f"<h3 style='color:{COLORS[d]}'>{DIFFS[d]}</h3>" + chart_timeline(d))
html.append("<h2>画面の弾の数</h2>" + chart_bullets())
html.append("<h2>逃げ場(グレイズ範囲×3の円の中で、弾に当たらない場所)</h2>" + chart_room())
html.append("<h2>腕前ごとの被弾</h2>" + chart_skill())
md = "\n".join(lines)
html.append("<h2>数値と難所リスト</h2><pre style='white-space:pre-wrap;font-size:12px'>" + md.replace("&", "&amp;").replace("<", "&lt;") + "</pre>")
html.append("</body></html>")
open(os.path.join(OUT, "report.html"), "w", encoding="utf-8").write("\n".join(html))
json.dump({"cells": {f"{s}_{d}": c for (s, d), c in cells.items()}, "overall": overall, "overall_game": overall_game, "spots": spots[:80], "checks": checks},
          open(os.path.join(OUT, "summary.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("report ok", len(cells), "cells", len(spots), "spots")
