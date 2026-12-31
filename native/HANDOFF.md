# 引き継ぎメモ(GDExtension / C++ での軽量化)

ブランチ: `extension/danmaku-rework`。Claude Code で続けるときは「native/HANDOFF.md を読んで」と伝える。

## 別のPCでの準備(Windows)

必要なもの: Godot **4.8** mono / Visual Studio 2022(「C++ によるデスクトップ開発」)/ Python 3.13 / Git

```powershell
git clone -b extension/danmaku-rework git@github.com:JNneko-S/Ignite-ShootingGame.git
```

```powershell
cd Ignite-ShootingGame
```

```powershell
git submodule update --init
```

```powershell
python -m pip install scons
```

```powershell
cd native
```

```powershell
python -m SCons platform=windows target=template_debug -j8
```

- 初回のビルドは数分かかる。DLL は Git に入らないので、**Godot を開く前にビルドする**。
- すでにクローン済みなら、`git pull` と `git submodule update --init` のあとにビルドする。
- Rider は `native/ignite_native.vcxproj` を開く。ビルドボタンは
  `%LOCALAPPDATA%\Programs\Python\Python313\python.exe` を使うので、場所が違えば書き換える。

## 進み具合

| 段階 | 内容 | 状態 |
|---|---|---|
| 0〜1 | 導入、C++ で点を動かす | 完了 |
| 2 | `BulletServer`: 弾を配列で持って動かし、画面外で消す | 完了 |
| 3 | MultiMesh でまとめて描画 | 完了(描画呼び出し1回を確認) |
| 4 | 自機との当たり判定とグレイズ(シグナル `player_hit` / `grazed`) | 完了(本編で確認) |
| 5 | 本編の発射処理から、直進弾だけをつなぐ(`bullet_server_host.gd` / `enemy_shooter_component.gd`) | 完了 |
| 6 | 反射・弾消し・バリアなど | 完了。イグナイト中は C++ の弾を全部ノードの弾に変身させる(下) |
| 7 | リプレイのずれと速さの確認 | 完了(下) |

## 弾の変身(hatch)の設計

- ふだん: 素直な弾(まっすぐ・割れない・曲がらない・黒くない・巨大でない)は `BulletServer` の弾。それ以外は、これまでどおりノードの弾。
- イグナイトの要求・発動の間(と、終わって 0.5 秒)は `BulletServerHost.nodes_only`: 飛んでいる C++ の弾を `hatch_all()` で同じ位置・向き・速さのノードの弾にして、新しい弾もノードで出す。跳ね返し・燃やす・バリア・ソナーは、ノードの弾にだけ触る。
- 弾消し(ボス撃破・ミス・演出・練習・エンディング)は、先に `BulletServerHost.hatch_all_in(tree)` でノードにしてから、これまでの消し方で消す。
- 弾を数える所は `BulletServerHost.count_in(tree)`、位置を見る所は `positions_in(tree)`。
- 氷の海のステージ(氷塊など弾に触る仕掛けがいつも動く)は、ステージの開始時に `require_nodes()` で、ずっとノードの弾。
- スイッチ: 既定で ON。`--no-cpp-bullets` で全部ノードの弾に戻せる(C++ の拡張が入っていないときは、自動で OFF)。
- 手元の DLL は `template_debug` だけ。書き出し(release)用のビルドは未確認。

## 段階7の確認結果(2026-12-20)

- リプレイの記録→再生(`tools/replay_test.tscn`): 弾を C++ にした状態で、1面・3面・氷の海ステージが一致(照合 OK)。
- 3面(ボット・ヘッドレス)は、C++ の弾が OFF でも、コミット済みの版でも、6回に2回ほど一致しないことがある(原因は C++ ではない。ずれるのは 1830〜1890 フレームの付近)。
- 処理時間(`tools/bullet_perf.tscn`、4面 ANOTHER、物理フレーム): 開始 120〜180 秒で、平均 約5ms → 約1.5ms、99% 約85ms → 約4.5ms。弾が少ない場面はほぼ同じ。描画の軽さは、ヘッドレスでは測れない。
- 使ったあとの注意: テストが `user://replays/last.rpy` を上書きする(`replay_test` の引数を間違えると元に戻らない)。

## 進め方の約束

- C++ は**本人が書いて学ぶ**のが基本。段階6の残り(`take_all` / `get_positions` / `source_id`)は、本人の依頼で Claude が書いた。
- 返事は日本語。コミットは頼まれたときだけ。

## 計測でわかったこと(2026-12-17、開発版・垂直同期なし・無敵の自動操作、ばらつき±30%)

- ANOTHER の後半は 60fps の予算(16.7ms)を超える場面がある。ヌクレオ第4形態と「九頭竜」は、遅いほうで約27ms、弾は最大約770〜970。
- 敵弾1発にノードが約8個。C++ にする効果が一番大きいのは敵弾の移動と当たり判定。
- 関数の時間の記録は `tools/profile.ps1`(`_pace_frame` は待ち時間なので除いてある)。

## 残っている確認・不具合

- Bastion のナーフ(単押しイグナイトと長押し Lv1〜4 を PHOENIX の約1.4倍に)は、遊んでの確認がまだ。
- 直したエラー(fa76a26 に入っている。2026-12-23 に、古い版では出て今の版では出ないことを確認):
  - `practice_catalog.gd:180`(配列の代入): 原因は `blood_swan.tscn` の、子の砲口の `phases` の型の間違い。
  - `missile_laser.gd` まわりの `CollisionShape2D`: 当たり判定の形に名前がなく、`Hitbox` が見つけられなかった。
- `Resources` の一部の `.tres` はエディタの保存し直しでコメントが消えた状態でコミットされている。
  必要なら `git show ad3023f:パス` で前の版を見られる。
- `circle_count.gd` は練習用(消してよい)。
