# 難易度調査(テストプレイロボット 9 体)

seed=1。計測は `tools/difficulty_survey.tscn`(ノードの弾 / 機体 phoenix / 倍速 4 / イグナイトは達人・超人だけ使う)。集計は `tools/difficulty_report.py`。

## 指数の作り方

ステージ×難易度ごとの **難易度指数(0〜100)** = 100 × (0.35×被弾圧力 + 0.15×弾の多さ + 0.20×逃げ場の狭さ + 0.20×静止の危険 + 0.10×袋小路)

- 被弾圧力: 腕前 1〜8 のロボットの被弾数を、20 回で頭打ちにした平均(0〜1)
- 弾の多さ: 画面の中の弾の数の平均 ÷ 250(頭打ち 1)
- 逃げ場の狭さ: グレイズ範囲の3倍の円の上に点を並べ、今〜0.3 秒先の弾に当たらない点の割合を「逃げ場」とし、(1 − 逃げ場)×2 + 逃げ場が 20% を切った時間の割合(頭打ち 1)
- 静止の危険: 静止ロボットで、その場に止まったままだと 1 秒以内に弾に当たる時間の割合 ×2(頭打ち 1)
- 袋小路: 腕前 5〜8 が、どの動きでも先の数フレームで当たる瞬間の 1 分あたりの数 ÷ 6(頭打ち 1)
- 全体の指数 = 各難易度のステージ指数を、ステージの長さで重みづけした平均。ゲーム全体 = 4 難易度の平均。

## 難易度ごとの指数

| 難易度 | ステージ1 | ステージ2 | ステージ3 | ステージ4 | 全体(平均) | 最大 |
|---|---|---|---|---|---|---|
| EASY | 37 | 49 | 42 | 60 | **47** | 60 |
| NORMAL | 50 | 55 | 51 | 64 | **55** | 64 |
| HARD | 53 | 52 | 55 | 64 | **56** | 64 |
| ANOTHER | 56 | 55 | 57 | 59 | **57** | 59 |

**ゲーム全体の難易度指数: 54**

## ステージ×難易度の内訳

| 面 | 難易度 | 指数 | 長さ | 弾(平均/最大) | 逃げ場 | 20%未満の時間 | 静止で当たる | 静止ロボの被弾 | 袋小路/分 | 要求腕前 | 被弾(初心者→超人) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | EASY | **37** | 9:11 | 37 / 258 | 93% | 0% | 34% | 86 | 0.0 | エキスパート | 69/29/30/15/6/1/1/0 |
| 1 | NORMAL | **50** | 9:13 | 71 / 273 | 90% | 0% | 50% | 104 | 0.1 | エキスパート | 88/40/29/18/18/1/1/0 |
| 1 | HARD | **53** | 8:47 | 94 / 398 | 87% | 0% | 53% | 100 | 0.1 | 達人 | 87/51/40/24/10/7/0/2 |
| 1 | ANOTHER | **56** | 10:00 | 118 / 466 | 84% | 0% | 60% | 132 | 0.0 | 達人 | 115/73/47/37/13/5/3/4 |
| 2 | EASY | **49** | 10:00 | 25 / 534 | 95% | 0% | 46% | 99 | 0.4 | 超人でも不足 | 41/35/20/35/11/12/8/10 |
| 2 | NORMAL | **55** | 10:00 | 30 / 676 | 94% | 0% | 52% | 105 | 0.6 | 超人でも不足 | 58/23/30/29/21/13/10/13 |
| 2 | HARD | **52** | 10:00 | 22 / 823 | 94% | 0% | 52% | 109 | 0.8 | 超人でも不足 | 39/29/26/27/16/10/8/9 |
| 2 | ANOTHER | **55** | 10:00 | 69 / 486 | 89% | 0% | 46% | 98 | 0.0 | 超人でも不足 | 79/50/38/28/21/18/5/7 |
| 3 | EASY | **42** | 10:00 | 28 / 270 | 95% | 0% | 24% | 48 | 0.0 | 超人でも不足 | 64/39/32/16/15/14/14/12 |
| 3 | NORMAL | **51** | 10:00 | 42 / 394 | 93% | 0% | 38% | 77 | 0.1 | 超人でも不足 | 78/54/40/28/23/14/14/9 |
| 3 | HARD | **55** | 10:00 | 50 / 567 | 93% | 0% | 34% | 73 | 0.2 | 超人でも不足 | 84/62/48/37/27/21/23/21 |
| 3 | ANOTHER | **57** | 10:00 | 50 / 637 | 89% | 0% | 66% | 115 | 0.1 | 超人でも不足 | 116/66/40/34/25/15/8/12 |
| 4 | EASY | **60** | 10:00 | 61 / 413 | 90% | 0% | 61% | 124 | 0.1 | 超人でも不足 | 116/63/50/37/24/20/12/14 |
| 4 | NORMAL | **64** | 10:00 | 81 / 669 | 87% | 0% | 65% | 134 | 0.1 | 超人でも不足 | 108/75/57/36/26/17/30/18 |
| 4 | HARD | **64** | 10:00 | 83 / 602 | 87% | 0% | 65% | 122 | 0.2 | 超人でも不足 | 123/65/52/49/25/19/16/18 |
| 4 | ANOTHER | **59** | 10:00 | 78 / 365 | 82% | 0% | 57% | 124 | 0.1 | 超人でも不足 | 126/82/61/36/22/8/5/9 |

「要求腕前」= 1 ステージの被弾が 3 回以下になる、いちばん下手なロボット。

## 難易度曲線の検査

- ⚠ ステージ2: HARD(52) が NORMAL(55) より易しい
- ⚠ ステージ4: ANOTHER(59) が HARD(64) より易しい
- ⚠ EASY: ステージ3(42) がステージ2(49) より易しい
- ⚠ NORMAL: ステージ3(51) がステージ2(55) より易しい

## 難しいところのリスト(上位)

| 面 | 難易度 | 時間 | 窓の指数 | 理由 | 被弾した弾幕 | ボス |
|---|---|---|---|---|---|---|
| 3 | HARD | 2:20〜2:30 | 85 | 上級〜超人が10秒で 5 回被弾 / 止まっていると必ず当たる密度 / 逃げ道なし 4 回 / その面の平均+4.0σ | - | - |
| 2 | NORMAL | 0:40〜0:50 | 77 | 上級〜超人が10秒で 6 回被弾 / 止まっていると必ず当たる密度 / 逃げ道なし 11 回 / その面の平均+3.9σ | - | train_laser_pass |
| 2 | EASY | 0:40〜0:50 | 74 | 上級〜超人が10秒で 5 回被弾 / 止まっていると必ず当たる密度 / 逃げ道なし 5 回 / その面の平均+3.8σ | - | train_laser_pass |
| 1 | HARD | 1:00〜1:10 | 69 | 止まっていると必ず当たる密度 / その面の平均+3.0σ | - | midboss_big_swarm |
| 3 | NORMAL | 2:20〜2:30 | 69 | 止まっていると必ず当たる密度 / その面の平均+3.6σ | - | - |
| 2 | NORMAL | 1:40〜1:50 | 69 | 上級〜超人が10秒で 6 回被弾 / 止まっていると必ず当たる密度 / 逃げ道なし 7 回 / その面の平均+3.3σ | - | train_laser_pass_l |
| 4 | HARD | 9:20〜9:30 | 67 | 上級〜超人が10秒で 6 回被弾 / その面の平均+3.0σ | blood_swan/EnemyShooterComponent:bsx_bloodlet_h, blood_swan/EnemyShooterComponent:bsx_firework_h | blood_swan |
| 2 | HARD | 0:40〜0:50 | 66 | 上級〜超人が10秒で 5 回被弾 / 止まっていると必ず当たる密度 / 逃げ道なし 11 回 / その面の平均+3.6σ | - | train_laser_pass |
| 3 | EASY | 2:20〜2:30 | 63 | 止まっていると必ず当たる密度 / その面の平均+3.9σ | - | - |
| 1 | ANOTHER | 0:50〜1:00 | 63 | 止まっていると必ず当たる密度 / その面の平均+3.4σ | - | midboss_big_enm |
| 1 | NORMAL | 1:00〜1:10 | 61 | 止まっていると必ず当たる密度 / その面の平均+3.2σ | - | midboss_big_swarm |
| 4 | NORMAL | 9:10〜9:20 | 59 | 上級〜超人が10秒で 5 回被弾 / 超人でも 2 回被弾 / その面の平均+2.8σ | blood_swan/EnemyShooterComponent:bsx_bloodlet_n, blood_swan/EnemyShooterComponent:bsx_firework_n | blood_swan |
| 3 | HARD | 2:30〜2:40 | 58 | その面の平均+2.2σ | - | - |
| 1 | EASY | 1:00〜1:10 | 58 | その面の平均+3.7σ | - | midboss_big_swarm |
| 1 | HARD | 0:50〜1:00 | 58 | 止まっていると必ず当たる密度 / その面の平均+2.1σ | - | midboss_big_swarm |
| 4 | HARD | 9:30〜9:40 | 57 | 上級〜超人が10秒で 6 回被弾 / その面の平均+2.0σ | blood_swan/EnemyShooterComponent:bsx_firework_h, blood_swan/EnemyShooterComponent:bsx_bloodlet_h, blood_swan/EnemyShooterComponent:bsx_rampage_h | blood_swan |
| 4 | EASY | 8:50〜9:00 | 57 | その面の平均+2.7σ | blood_swan/EnemyShooterComponent:bsx_firework_e, blood_swan/EnemyShooterComponent:bsx_bloodlet_e | blood_swan |
| 4 | NORMAL | 9:00〜9:10 | 56 | 上級〜超人が10秒で 6 回被弾 / その面の平均+2.4σ | blood_swan/EnemyShooterComponent:bsx_firework_n, blood_swan/EnemyShooterComponent:bsx_bloodlet_n, nucleo_core_boss/EnemyShooterComponent:fin_washer_easy | blood_swan, nucleo_core_boss |
| 3 | HARD | 2:40〜2:50 | 55 | 上級〜超人が10秒で 4 回被弾 / その面の平均+2.0σ | - | - |
| 3 | ANOTHER | 0:20〜0:30 | 55 | 上級〜超人が10秒で 4 回被弾 / その面の平均+2.7σ | - | hazard_carrier |
| 2 | EASY | 1:40〜1:50 | 54 | 上級〜超人が10秒で 5 回被弾 / 逃げ道なし 6 回 / その面の平均+2.4σ | - | train_laser_pass_l |
| 4 | ANOTHER | 1:50〜2:00 | 54 | その面の平均+2.4σ | tank_kai_boss/EnemyShooterComponent:a1_gate_wall, tank_kai_boss/EnemyShooterComponent:a1_firework | tank_kai_boss, hazard_carrier |
| 4 | NORMAL | 8:50〜9:00 | 54 | 止まっていると必ず当たる密度 / その面の平均+2.2σ | blood_swan/EnemyShooterComponent:bsx_bloodlet_n | blood_swan |
| 4 | HARD | 9:50〜10:00 | 54 | 上級〜超人が10秒で 6 回被弾 / 超人でも 3 回被弾 / その面の平均+1.7σ | blood_swan/EnemyShooterComponent:bsx_firework_h, blood_swan/EnemyShooterComponent:bsx_bloodlet_h | blood_swan |
| 4 | EASY | 9:10〜9:20 | 54 | 上級〜超人が10秒で 4 回被弾 / その面の平均+2.4σ | blood_swan/EnemyShooterComponent:bsx_bloodlet_e, blood_swan/EnemyShooterComponent:bsx_firework_e | blood_swan |
| 4 | ANOTHER | 4:20〜4:30 | 54 | その面の平均+2.3σ | tank_kai_boss/EnemyShooterComponent:a1_firework | tank_kai_boss |
| 1 | EASY | 0:50〜1:00 | 54 | その面の平均+3.3σ | - | midboss_big_swarm |
| 4 | ANOTHER | 3:10〜3:20 | 53 | その面の平均+2.2σ | tank_kai_boss/EnemyShooterComponent:a1_gate_wall | tank_kai_boss |
| 2 | NORMAL | 1:20〜1:30 | 52 | 上級〜超人が10秒で 9 回被弾 / 超人でも 2 回被弾 / その面の平均+2.1σ | - | train_laser_pass_l |
| 1 | ANOTHER | 8:50〜9:00 | 52 | その面の平均+2.0σ | BOSS_TANK/EnemyShooterComponent:a1_firework | BOSS_TANK |
| 4 | NORMAL | 9:50〜10:00 | 52 | 上級〜超人が10秒で 6 回被弾 / その面の平均+1.8σ | blood_swan/EnemyShooterComponent:bsx_bloodlet_n, blood_swan/EnemyShooterComponent:bsx_firework_n, blood_swan/EnemyShooterComponent:bsx_rampage_n | blood_swan, nucleo_core_boss |
| 2 | EASY | 0:50〜1:00 | 51 | 止まっていると必ず当たる密度 / その面の平均+2.1σ | - | - |
| 1 | HARD | 5:40〜5:50 | 51 | その面の平均+1.5σ | - | BOSS_TANK |
| 4 | EASY | 9:00〜9:10 | 51 | その面の平均+2.1σ | blood_swan/EnemyShooterComponent:bsx_firework_e, blood_swan/EnemyShooterComponent:bsx_bloodlet_e | blood_swan |
| 2 | ANOTHER | 7:10〜7:20 | 51 | その面の平均+2.5σ | train_express/Gun_m_top:a2_gate_wall | train_express |
| 4 | HARD | 1:30〜1:40 | 50 | 上級〜超人が10秒で 4 回被弾 | - | - |
| 2 | HARD | 0:30〜0:40 | 50 | 逃げ道なし 5 回 / その面の平均+2.3σ | - | train_laser_pass |
| 2 | EASY | 1:20〜1:30 | 50 | 上級〜超人が10秒で 6 回被弾 / その面の平均+2.1σ | - | train_laser_pass_l |
| 3 | HARD | 0:20〜0:30 | 50 | 上級〜超人が10秒で 7 回被弾 / 超人でも 2 回被弾 / その面の平均+1.7σ | - | - |
| 1 | ANOTHER | 8:10〜8:20 | 49 | その面の平均+1.6σ | - | BOSS_TANK |
