#!/bin/bash
# 開発用: Sea Ice Stage のタイムライン(Resources/StageData/StageSeaIce.tres)を作り直す。実行: bash tools/gen_sea_timeline.sh
out=Resources/StageData/StageSeaIce.tres
body=$(mktemp); ids=""; ans=""; n=0
add() { ids="$ids${ids:+, }SubResource(\"$1\")"; }
addan() { ans="$ans${ans:+, }SubResource(\"$1\")"; }
# 数 → 難易度ごとの数(EASY, NORMAL, HARD)
cnt3() { local c=$1; local e=$(( (c*5+9)/10 )); local nn=$(( (c*3+3)/4 )); [ $e -lt 1 ] && e=1; [ $nn -lt 1 ] && nn=1; echo "$e, $nn, $c"; }
# spawn 敵 時刻 数 間隔 ox oy sx sy [追加の行]
spawn() {
  n=$((n+1)); local id="s$n"; add $id
  { echo "[sub_resource type=\"Resource\" id=\"$id\"]"; echo 'script = ExtResource("spawn_script")'; echo "enemy_scene = ExtResource(\"$1\")"
    [ -n "${9:-}" ] && echo -e "$9"
    echo "count = $3"; echo "interval = $4"; echo "offset = Vector2($5, $6)"; echo "offset_step = Vector2($7, $8)"
    [ "$3" -ge 3 ] && echo "count_by_difficulty = Array[int]([$(cnt3 $3)])"
    echo "time = $2"; echo; } >> $body; }
# ANOTHER だけの追加(同じ敵を、左右反転して増やす)
extra() {
  n=$((n+1)); local id="x$n"; addan $id
  { echo "[sub_resource type=\"Resource\" id=\"$id\"]"; echo 'script = ExtResource("spawn_script")'; echo "enemy_scene = ExtResource(\"$1\")"
    echo "count = $3"; echo "interval = $4"; echo "offset = Vector2($5, $6)"; echo "offset_step = Vector2($7, $8)"; echo "mirror_x = true"; echo "time = $2"; echo; } >> $body; }
# ice x 時刻 [氷漬けの敵 数]
ice() {
  n=$((n+1)); local id="i$n"; add $id
  { echo "[sub_resource type=\"Resource\" id=\"$id\"]"; echo 'script = ExtResource("ice_script")'; echo "x = $1"
    [ -n "${3:-}" ] && { echo "payload_scene = ExtResource(\"$3\")"; echo "payload_count = $4"; }
    echo "time = $2"; echo; } >> $body; }
# iceturret 敵 時刻 数 間隔 ox sx [追加の行]
thaw() { n=$((n+1)); local id="h$n"; add $id; { echo "[sub_resource type=\"Resource\" id=\"$id\"]"; echo 'script = ExtResource("thaw_script")'; echo "time = $1"; echo; } >> $body; }
iceturret() {
  n=$((n+1)); local id="t$n"; add $id
  { echo "[sub_resource type=\"Resource\" id=\"$id\"]"; echo 'script = ExtResource("iceturret_script")'; echo "enemy_scene = ExtResource(\"$1\")"; echo "count = $3"; echo "interval = $4"; echo "offset = Vector2($5, 0)"; echo "offset_step = Vector2($6, 0)"; [ -n "$7" ] && echo "$7"; echo "time = $2"; echo; } >> $body; }
sig() { n=$((n+1)); local id="g$n"; add $id; { echo "[sub_resource type=\"Resource\" id=\"$id\"]"; echo 'script = ExtResource("signal_script")'; echo "signal_name = \"$1\""; [ -n "$3" ] && echo "text = \"$3\""; echo "time = $2"; echo; } >> $body; }
# cam 時刻 モード(0 = FOLLOW, 1 = LOCK) [移る秒数]
cam() { n=$((n+1)); local id="c$n"; add $id; { echo "[sub_resource type=\"Resource\" id=\"$id\"]"; echo 'script = ExtResource("camera_script")'; echo "mode = $2"; echo "lane = 1"; [ -n "${3:-}" ] && echo "move_time = $3"; echo "time = $1"; echo; } >> $body; }

AIM='shot_patterns = Array[ExtResource("shot_script")]([ExtResource("z_icicle")])'
scout() { spawn e_scout $1 $2 0.35 0 40 0 0 "$AIM\nalternate_mirror = true"; }
beetle() { spawn e_beetle $1 $2 0.45 -180 0 360 0; }
jet() { spawn e_jet $1 $2 0.3 -160 0 40 22; }
crab() { spawn e_crab $1 $2 0.7 -120 0 80 0; }
lancer() { spawn e_lancer $1 $2 0.9 -110 0 110 0; }
guard() { spawn e_guard $1 $2 1.2 -60 0 120 0; }
WHIRL='shot_patterns = Array[ExtResource("shot_script")]([ExtResource("z_whirl")])'
gun() { spawn e_gunship $1 1 0 -130 0 0 0 "$WHIRL"; spawn e_gunship $(awk "BEGIN{print $1 + 0.6}") 1 0 130 0 0 0 "$WHIRL"; }
bomber() { spawn e_frost_bomber $1 $2 0.6 -130 0 130 0; }
strike() { spawn e_strike $1 $2 0.8 -100 0 200 0 'shot_patterns = Array[ExtResource("shot_script")]([ExtResource("z_stream")])'; }
# 小ボス「潮騒艇」(波の弾幕を順に撃ち、しばらくすると去る)
warden() { spawn e_warden $1 1 0 0 0 0 0; }
armored() { spawn e_armored $1 $2 1.0 -90 0 180 0 'shot_patterns = Array[ExtResource("shot_script")]([ExtResource("z_pressure")])'; }
frozen() { iceturret e_frozen $1 $2 0.0 -90 90; }
# 大きな島のタレット: 島の上に、何段かに分けて並べる(isle 時刻 数 ずらし)
isle() { iceturret e_frozen $1 $2 0.0 $3 120 "rows_above = 5
row_step = 80
search_range = 380"; }
tanksL() { iceturret e_lane_r $1 $2 1.3 -200 0; }
tanksR() { iceturret e_lane_l $1 $2 1.3 190 0; }
# 島の上に並んで止まっているタンク(小さいタンク / 重いタンク)。同じ島の上に、となり合わせに並ぶ
parked() { iceturret e_parked_s $1 $2 0.0 $3 0 "half_size = Vector2(34, 30)
rows_above = 8
row_step = 55.0
search_range = 420.0"; }
parkedH() { iceturret e_parked_h $1 $2 0.0 $3 0 "half_size = Vector2(46, 40)
rows_above = 8
row_step = 55.0
search_range = 420.0"; }

# ================= 前半: 氷塊の海(雪) =================
thaw 34; thaw 99; thaw 127
scout 2 8; ice 130 6; beetle 9 6; frozen 12 3; jet 15 5; gun 19; tanksL 22 5; tanksR 25 5
parked 31 4 -150; parkedH 31 1 150; parked 39 4 150; parked 46 5 -120; parkedH 53 2 0; parked 56 4 170
ice 200 27; ice 340 28; lancer 29 2; crab 32 4; scout 35 10; ice 250 38
guard 41 1; beetle 43 6; bomber 47 4; strike 50 2; frozen 51 3; jet 54 8; crab 58 5; ice 160 59; ice 360 60
lancer 61 3; scout 63 8; armored 65 3; ice 250 66
extra e_jet 16 4 0.3 -160 0 40 22; extra e_beetle 44 5 0.45 -180 0 360 0; extra e_scout 36 6 0.35 0 40 0 0
sig weather 30 "snow=0.6"; sig weather 44 "snow=0.85 wind=0.3"; sig weather 58 "snow=1.0 wind=0.5"

# ================= 中ボス =================
n=$((n+1)); add mb
cat >> $body <<'EOT'
[sub_resource type="Resource" id="mb"]
script = ExtResource("spawn_script")
enemy_scene = ExtResource("e_midboss")
tag = "midboss"
is_boss = true
boss_name = "氷海哨戒艦"
boss_phase_thresholds = Array[float]([0.5])
time = 70.0

[sub_resource type="Resource" id="mbwait"]
script = ExtResource("wait_script")
tag = "midboss"
timeout = 110.0
time = 71.0

EOT
add mbwait
# 中ボス戦のあいだは、真ん中の画面に固定する
cam 69 1 1.0; cam 72 0

# ================= 後半: 荒れ狂う海(嵐と台風) =================
sig weather 73 "snow=0.7 rain=0.8 wind=0.6"
# 台風: 道中で3回(約10秒ずつ)。3回目は2つ同時
sig typhoon_on 78 "A"; sig typhoon_off 90 "A"
sig typhoon_on 106 "A"; sig typhoon_off 117 "A"
sig typhoon_on 130 "A"; sig typhoon_on 130.5 "B"; sig typhoon_off 142 ""
jet 75 8; scout 77 8; guard 80 2; ice 150 82; ice 360 83; lancer 84 3; tanksL 87 6; tanksR 90 6
parked 85 4 -160; parkedH 96 2 140; parked 98 5 -140; parked 101 4 160; parked 109 5 0; parkedH 119 1 -150; parked 120 5 120; parked 125 4 -170
crab 91 6; ice 250 93; warden 94; frozen 105 3
guard 111 2; lancer 113 2; bomber 115 6; crab 118 6; ice 200 120; ice 350 121; beetle 124 12
jet 128 10; lancer 131 4; guard 134 2; tanksL 137 6; tanksR 140 6; parked 135 4 0; parkedH 139 2 -150; scout 142 12; armored 145 4; ice 250 147
extra e_jet 76 6 0.3 -160 0 40 22; extra e_crab 92 4 0.7 -120 0 80 0; extra e_scout 143 8 0.35 0 40 0 0; extra e_lancer 132 2 0.9 -110 0 110 0
sig weather 95 "snow=0.4 rain=1.0 wind=0.85"; sig weather 118 "rain=0"; sig weather 123 "snow=0.5 wind=1.0"
# 大きな島のタレット(島が画面の大半を占めるところ)
isle 23 3 -120; isle 50 4 -180; isle 65 4 -180; isle 104 4 -180; isle 124 3 -120
# 深海の闇(道中後半): 2回。自機のまわりと、敵の灯だけが明るい
sig dark_on 96 "1.8"; sig dark_off 105 "1.2"
sig dark_on 118 "1.5"; sig dark_off 129 "1.5"
sig sea_open 145 "4.0"; sig garage 150 "250"
sig warning 160 ""
n=$((n+1)); add lep_boss
cat >> $body <<'EOT'
[sub_resource type="Resource" id="lep_boss"]
script = ExtResource("spawn_script")
enemy_scene = ExtResource("e_lepido")
tag = "boss"
is_boss = true
boss_name = "全域対応型潜水艦 レピド・コンパス"
boss_phase_thresholds = Array[float]([0.66, 0.33])
boss_time_bonus = true
time = 163.0

[sub_resource type="Resource" id="lep_wait"]
script = ExtResource("wait_script")
tag = "boss"
time = 164.0

EOT
add lep_wait

{
cat <<'EOT'
[gd_resource type="Resource" script_class="StageData" format=3]

[ext_resource type="Script" path="res://stage_data.gd" id="stage_script"]
[ext_resource type="Script" path="res://stage_event.gd" id="event_script"]
[ext_resource type="Script" path="res://spawn_event.gd" id="spawn_script"]
[ext_resource type="Script" path="res://stage_signal_event.gd" id="signal_script"]
[ext_resource type="Script" path="res://wait_clear_event.gd" id="wait_script"]
[ext_resource type="Script" path="res://camera_event.gd" id="camera_script"]
[ext_resource type="Script" path="res://Component/Sea/ice_event.gd" id="ice_script"]
[ext_resource type="Script" path="res://Component/Sea/ice_turret_event.gd" id="iceturret_script"]
[ext_resource type="Script" path="res://Component/Sea/thaw_event.gd" id="thaw_script"]
[ext_resource type="Script" uid="uid://ct8u3n22w477n" path="res://Resources/ShotPatterns/shot_pattern.gd" id="shot_script"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/sea_scout.tscn" id="e_scout"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/tide_beetle.tscn" id="e_beetle"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/storm_jet.tscn" id="e_jet"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/deep_crab.tscn" id="e_crab"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/sea_lancer.tscn" id="e_lancer"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/ice_guard.tscn" id="e_guard"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/ice_wraith.tscn" id="e_wraith"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/frozen_turret.tscn" id="e_frozen"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/sea_midboss.tscn" id="e_midboss"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/tide_warden.tscn" id="e_warden"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/lepido.tscn" id="e_lepido"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Stage4/gunship_kai.tscn" id="e_gunship"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Stage4/tank_lane_left_kai.tscn" id="e_lane_l"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Stage4/tank_lane_right_kai.tscn" id="e_lane_r"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Stage4/tank_parked_small_kai.tscn" id="e_parked_s"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Stage4/tank_parked_kai.tscn" id="e_parked_h"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sky/strike_gunship.tscn" id="e_strike"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sky/armored_bomber.tscn" id="e_armored"]
[ext_resource type="Resource" path="res://Resources/ShotPatterns/Sea/Zako/sz_icicle.tres" id="z_icicle"]
[ext_resource type="Resource" path="res://Resources/ShotPatterns/Sea/Zako/sz_whirlpool.tres" id="z_whirl"]
[ext_resource type="Resource" path="res://Resources/ShotPatterns/Sea/Zako/sz_abyss_stream.tres" id="z_stream"]
[ext_resource type="Resource" path="res://Resources/ShotPatterns/Sea/Zako/sz_pressure.tres" id="z_pressure"]
[ext_resource type="PackedScene" path="res://GameScene/Enemy/Sea/frost_bomber.tscn" id="e_frost_bomber"]

EOT
cat $body
echo '[resource]'; echo 'script = ExtResource("stage_script")'; echo 'stage_name = "Sea Ice"'
echo "events = Array[ExtResource(\"event_script\")]([$ids])"
echo "another_events = Array[ExtResource(\"event_script\")]([$ans])"
echo 'zako_hp_scale = 1.0'
echo 'another_zako_rate_ratio = 0.4'
} > $out
echo "events: $(echo "$ids" | tr ',' '\n' | wc -l)  another: $(echo "$ans" | tr ',' '\n' | wc -l)"
