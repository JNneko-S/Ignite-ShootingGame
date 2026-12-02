# 開発用: Sea Ice Stage(隠しステージ)の雑魚の弾幕を作る。実行: python tools/gen/sea_zako.py
# 氷・海・深海がモチーフ。難易度ごとの調整は、ふつうの弾幕と同じく DifficultyTuning が自動で行う。
import os

OUT = "Resources/ShotPatterns/Sea/Zako"
BULLETS = {
    "cian": "res://GameScene/Bullet/E_Blue_Cian.tscn",
    "energy": "res://GameScene/Bullet/E_Blue_Energy.tscn",
    "indigo": "res://GameScene/Bullet/E_Indigo_Slow.tscn",
    "orb": "res://GameScene/Bullet/E_Black_Orb.tscn",
    "pink": "res://GameScene/Bullet/E_Pink_Medium.tscn",
}

def value(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        return repr(v)
    return str(v)

def write(name, comment, bullet, props, steps=None, split=None):
    ext = ['[ext_resource type="Script" path="res://Resources/ShotPatterns/shot_pattern.gd" id="1"]',
           '[ext_resource type="PackedScene" path="%s" id="2"]' % BULLETS[bullet]]
    subs = []
    if steps:
        ext.append('[ext_resource type="Script" path="res://Resources/ShotPatterns/bullet_step.gd" id="3"]')
        for i, st in enumerate(steps):
            lines = ['[sub_resource type="Resource" id="step%d"]' % i, 'script = ExtResource("3")']
            lines += ["%s = %s" % (k, value(v)) for k, v in st.items()]
            subs.append("\n".join(lines))
    if split:
        ext.append('[ext_resource type="Resource" path="res://%s/%s.tres" id="4"]' % (OUT, split))
    body = ['[resource]', 'script = ExtResource("1")', 'bullet_scene = ExtResource("2")']
    body += ["%s = %s" % (k, value(v)) for k, v in props.items()]
    if steps:
        body.append('motion = Array[ExtResource("3")]([%s])' % ", ".join('SubResource("step%d")' % i for i in range(len(steps))))
    if split:
        body.append('split_pattern = ExtResource("4")')
    text = '[gd_resource type="Resource" script_class="ShotPattern" format=3]\n\n' + "\n".join(ext) + "\n\n"
    if subs:
        text += "\n\n".join(subs) + "\n\n"
    text += "\n".join(body) + "\n"
    with open(os.path.join(OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
        f.write("; " + comment + "\n" if False else "")
        f.write(text)

os.makedirs(OUT, exist_ok=True)

# ---- 氷
# つらら: 自機へ、縦に連なった氷の柱(4本)を1回。よければ終わり
write("sz_icicle", "", "cian", dict(start_delay=0.9, shot_count=1, pause=2.4, bullet_count=1, aim_at_player=True,
      line_count=4, line_speed_ratio=0.1, bullet_speed=240.0))
# 粉雪: 自機の方へ、遅い粒をふわっと散らす(速さがばらばら)
write("sz_powder", "", "indigo", dict(start_delay=1.0, shot_count=3, interval=0.35, pause=2.6, bullet_count=3, spread_angle=60.0,
      aim_at_player=True, random_shot_angle=8.0, random_speed_ratio=0.35, bullet_speed=110.0))
# 雪の結晶の枝(分かれた先の3本)
write("sz_flake_branch", "", "cian", dict(shot_count=1, loop=False, bullet_count=3, spread_angle=70.0, aim_at_player=False,
      bullet_speed=135.0))
# 雪の結晶: 6方向に出た弾が、少しして3本に分かれる(結晶の枝)
write("sz_snowflake", "", "cian", dict(start_delay=1.0, shot_count=2, interval=0.9, pause=2.2, bullet_count=6, spread_angle=360.0,
      aim_at_player=False, rotate_per_shot=30.0, bullet_speed=105.0, split_time=0.75, split_follow_direction=True), split="sz_flake_branch")
# 氷槍: 自機へ、平行な3本の長い氷の槍
write("sz_frost_lance", "", "energy", dict(start_delay=1.0, shot_count=1, pause=2.0, bullet_count=3, parallel_spacing=16.0,
      aim_at_player=True, line_count=5, line_speed_ratio=0.07, bullet_speed=290.0))
# 雹: 真下へ、だんだん速くなる粒を、ぱらぱらと降らせる
write("sz_hail", "", "cian", dict(start_delay=0.7, shot_count=8, interval=0.13, pause=2.2, bullet_count=1, aim_at_player=False,
      random_angle=16.0, bullet_speed=110.0, bullet_accel=140.0))

# 雪崩(雪山タレット): 雪玉を上へ扇に打ち上げる。止まって少し溜めてから、真下へ加速して落ちてくる。
# 2回目は少しずらして撃つので、落ちてくる列は互い違い。止まった位置の真下(列)を見て、列のすき間へ入ってよける
write("sz_avalanche", "", "cian", dict(start_delay=1.0, shot_count=2, interval=0.45, pause=2.6, bullet_count=5, spread_angle=140.0,
      aim_at_player=False, base_angle=180.0, rotate_per_shot=14.0, bullet_speed=260.0),
      steps=[dict(duration=0.55, target_speed=0.0), dict(duration=0.45, target_speed=0.0),
             dict(duration=1.2, turn_mode=3, turn_angle=0.0, target_speed=240.0, speed_trans=1, speed_ease=0)])

# ---- 海
# さざ波: 下へ扇の5本を、左右に揺らしながら続けて撃つ(波の形)
write("sz_wave", "", "cian", dict(start_delay=0.9, shot_count=10, interval=0.13, pause=2.2, bullet_count=5, spread_angle=70.0,
      aim_at_player=False, angle_wave_amplitude=26.0, angle_wave_shots=10, bullet_speed=165.0))
# 引き潮: 前へ出た弾が、いったん止まりかけてから、自機の方へ引き寄せられる(向くのは1回だけ)
write("sz_undertow", "", "pink", dict(start_delay=1.0, shot_count=2, interval=0.3, pause=2.4, bullet_count=4, spread_angle=80.0,
      aim_at_player=False, bullet_speed=190.0),
      steps=[dict(duration=0.55, target_speed=25.0), dict(duration=0.6, turn_mode=2, target_speed=220.0, speed_ease=0)])
# しぶき: 下へ、細かい弾を、ばらばらに跳ね上げる
write("sz_spray", "", "cian", dict(start_delay=0.8, shot_count=4, interval=0.18, pause=2.4, bullet_count=5, spread_angle=90.0,
      aim_at_player=False, random_shot_angle=12.0, random_speed_ratio=0.3, bullet_speed=170.0))
# 渦潮: 4本の腕の渦巻き
# (砲口が2つある砲艦が使うので、1つぶんは控えめ)
write("sz_whirlpool", "", "energy", dict(start_delay=1.0, shot_count=10, interval=0.12, pause=2.8, bullet_count=3, spread_angle=360.0,
      aim_at_player=False, rotate_per_shot=14.0, bullet_speed=150.0))

# ---- 小ボス「潮騒艇」(波の弾幕。順番に撃つ)
# 寄せ波: 横一列の弾(画面の横幅いっぱい)が、何列も押し寄せる。すき間は 1 つで、波のように左右へ揺れる。すき間を追ってくぐる
write("sz_tide_surge", "", "cian", dict(start_delay=0.8, shot_count=14, interval=0.32, pause=1.4, bullet_count=15, aim_at_player=False,
      parallel_spacing=24.0, gap_size=3, gap_position=0.0, gap_wave_amplitude=0.55, gap_wave_shots=14, bullet_speed=125.0))
# 返し波: 輪が広がって止まり、少し溜めてから、船の方へ引き返してくる(引き波)。行きと帰りで、弾のあいだを 2 回くぐる
write("sz_tide_backwash", "", "pink", dict(start_delay=0.6, shot_count=3, interval=0.5, pause=1.6, bullet_count=22, spread_angle=360.0,
      aim_at_player=True, rotate_per_shot=8.0, bullet_speed=170.0),
      steps=[dict(duration=0.9, target_speed=0.0, speed_trans=4), dict(duration=0.35, target_speed=0.0),
             dict(duration=1.4, turn_mode=1, turn_angle=180.0, target_speed=130.0, speed_trans=4, speed_ease=0)])
# 白波: 下へ広い扇を続けて撃ち、扇の向きを大きく揺らす。うねる波の帯が、左右に寄せては返す
write("sz_tide_whitecap", "", "energy", dict(start_delay=0.6, shot_count=26, interval=0.09, pause=1.4, bullet_count=7, spread_angle=110.0,
      aim_at_player=False, angle_wave_amplitude=22.0, angle_wave_shots=13, line_count=2, line_speed_ratio=0.18, bullet_speed=135.0))

# ---- 深海
# 泡: ゆっくり出て、だんだん速くなる大きな泡(少し揺れる)
write("sz_bubble", "", "orb", dict(start_delay=1.0, shot_count=2, interval=0.5, pause=2.6, bullet_count=5, spread_angle=100.0,
      aim_at_player=True, random_shot_angle=10.0, bullet_speed=55.0, bullet_accel=55.0))
# 水圧: 自機の方にすき間のある輪(すき間へ入ってよける)
write("sz_pressure", "", "indigo", dict(start_delay=1.0, shot_count=2, interval=0.7, pause=2.4, bullet_count=20, spread_angle=360.0,
      aim_at_player=True, gap_size=4, bullet_speed=115.0))
# 深海流: 左右へ揺れる、2本の太い流れ
write("sz_abyss_stream", "", "pink", dict(start_delay=1.0, shot_count=16, interval=0.08, pause=2.2, bullet_count=2, spread_angle=36.0,
      aim_at_player=True, aim_once_per_burst=True, angle_wave_amplitude=18.0, angle_wave_shots=8, bullet_speed=200.0))
print("ok")
