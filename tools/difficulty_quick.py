"""腕前を絞った、速い難易度の確認。 python tools/difficulty_quick.py [ステージ,...] [ロボット,...(既定 0,2,4,6,8)] [フォルダ]
   指数の部分だけ(difficulty_report.py の前半)を、絞ったロボットで出す。同じロボットで、調整前(tools/survey_out_base)と比べられる。"""
import os, sys
stages = [int(x) for x in (sys.argv[1] if len(sys.argv) > 1 else "1,2,3,4").split(",")]
bots = sys.argv[2] if len(sys.argv) > 2 else "0,2,4,6,8"
folder = sys.argv[3] if len(sys.argv) > 3 else None
os.environ["SURVEY_BOTS"] = bots
if folder:
    os.environ["SURVEY_DIR"] = folder
here = os.path.dirname(os.path.abspath(__file__))
sys.argv = ["x", "1"]
src = open(os.path.join(here, "difficulty_report.py"), encoding="utf-8").read().split("# ---- 窓ごとの指数")[0]
src = src.replace("__file__", repr(os.path.join(here, "difficulty_report.py")))
g = {"__name__": "quick"}
exec(compile(src, "difficulty_report", "exec"), g)
cells = g["cells"]
names = ["EASY", "NORMAL", "HARD", "ANOTHER"]
print("ロボット", bots, "/", folder or "tools/survey_out")
for s in stages:
    row = []
    for d in range(4):
        c = cells.get((s, d))
        row.append("%s %s" % (names[d][:1], "--" if c is None else "%2d(hit%d 弾%d 狭%d 静%d)" % (round(c["index"]), round(c["parts"]["hit"] * 100), round(c["parts"]["bullets"] * 100), round(c["parts"]["narrow"] * 100), round(c["parts"]["still"] * 100))))
    print("面%d " % s + "  ".join(row))
