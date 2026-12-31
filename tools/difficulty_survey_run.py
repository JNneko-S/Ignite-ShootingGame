"""難易度の調査を、まとめて走らせる(difficulty_survey.tscn を、ステージ×難易度×ロボットの数だけ、並列で)。
   python tools/difficulty_survey_run.py [並列数の上限=6] [倍速=4] [seed=1] [CPU目標%=58]
   パソコン全体の CPU 使用率を見て、目標を超えているあいだは新しく始めない(上限の数まで、CPU に余裕があるときだけ増やす)。
   優先度は「通常以下」。tools/survey_out/workers.txt に数を書くと、並列数の上限を、実行中に変えられる。
   環境変数 SURVEY_DIR で、結果を書くフォルダを変えられる(前の結果を上書きしたくないとき)。
   結果は tools/survey_out/s{ステージ}_d{難易度}_b{ロボット}_seed{seed}.json。あるものは飛ばす。"""
import subprocess, sys, os, time, ctypes

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get("GODOT", r"D:\Godot_v4.8-stable_mono_win64\Godot_v4.8-stable_mono_win64_console.exe")
OUT = os.environ.get("SURVEY_DIR") or os.path.join(ROOT, "tools", "survey_out")  # difficulty_report.py と同じ環境変数
os.makedirs(OUT, exist_ok=True)
cap_arg = int(sys.argv[1]) if len(sys.argv) > 1 else 6
scale = sys.argv[2] if len(sys.argv) > 2 else "4"
seed = int(sys.argv[3]) if len(sys.argv) > 3 else 1
cpu_target = float(sys.argv[4]) if len(sys.argv) > 4 else 58.0
BELOW_NORMAL = 0x00004000
TIMEOUT = 4000

# 環境変数 SURVEY_STAGES / SURVEY_DIFFS(「2,3」のようにカンマ区切り)で、走らせるステージ・難易度を絞れる
_stages = [int(x) for x in os.environ.get("SURVEY_STAGES", "1,2,3,4").split(",")]
_diffs = [int(x) for x in os.environ.get("SURVEY_DIFFS", "0,1,2,3").split(",")]
_bots = [int(x) for x in os.environ.get("SURVEY_BOTS", "0,1,2,3,4,5,6,7,8").split(",")]  # 腕前を絞って速く確かめるとき
jobs = [(s, d, b) for s in _stages for d in _diffs for b in _bots]

class FT(ctypes.Structure):
    _fields_ = [("lo", ctypes.c_uint32), ("hi", ctypes.c_uint32)]

def _times():
    idle, kern, user = FT(), FT(), FT()
    ctypes.windll.kernel32.GetSystemTimes(ctypes.byref(idle), ctypes.byref(kern), ctypes.byref(user))
    f = lambda x: (x.hi << 32) | x.lo
    return f(idle), f(kern) + f(user)  # kern には idle も含まれる

def cap():
    try:
        with open(os.path.join(OUT, "workers.txt")) as f:
            return max(0, int(f.read().strip()))
    except Exception:
        return cap_arg

pending = [j for j in jobs if not os.path.exists(os.path.join(OUT, "s%d_d%d_b%d_seed%d.json" % (j[0], j[1], j[2], seed)))]
total = len(jobs)
done_ok = total - len(pending)
running = []  # [Popen, job, t0, out]
last_idle, last_total = _times()
ema = None
last_start = 0.0
while pending or running:
    time.sleep(5)
    idle, tot = _times()
    di, dt = idle - last_idle, tot - last_total
    last_idle, last_total = idle, tot
    if dt > 0:
        cpu = 100.0 * (1.0 - di / dt)
        ema = cpu if ema is None else ema * 0.8 + cpu * 0.2
    for r in running[:]:
        proc, job, t0, out = r
        if proc.poll() is None:
            if time.time() - t0 > TIMEOUT:
                proc.kill()
                print("timeout stage=%d diff=%d bot=%d" % job, flush=True)
                running.remove(r)
            continue
        running.remove(r)
        ok = os.path.exists(out)
        done_ok += 1 if ok else 0
        print(f"{'ok' if ok else 'NG'} stage={job[0]} diff={job[1]} bot={job[2]} {time.time() - t0:.0f}s cpu={ema or 0:.0f}% running={len(running)}", flush=True)
    # 新しく始める: 上限に満たず、CPU に余裕があり、前の起動から 25 秒あいている(起動直後は CPU が上がりきっていない)
    if pending and len(running) < cap() and (ema is not None and ema < cpu_target) and time.time() - last_start > 25.0:
        job = pending.pop(0)
        s, d, b = job
        out = os.path.join(OUT, f"s{s}_d{d}_b{b}_seed{seed}.json")
        cmd = [GODOT, "--headless", "--path", ROOT, "--max-fps", "0", "res://tools/difficulty_survey.tscn", "--",
               "--no-cpp-bullets", str(s), str(d), str(b), str(seed), out, scale, "1500"]
        with open(out[:-5] + ".log", "wb") as log:  # スクリプトのエラーを、あとで見られるように
            proc = subprocess.Popen(cmd, stdout=log, stderr=log, creationflags=BELOW_NORMAL)
        running.append([proc, job, time.time(), out])
        last_start = time.time()
print("done", done_ok, "ok /", total, flush=True)
