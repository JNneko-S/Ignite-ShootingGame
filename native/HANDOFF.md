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
| 4 | 自機との当たり判定とグレイズ(シグナル `player_hit` / `grazed`) | C++ は完了。**テスト用スクリプトでの確認が未実施** |
| 5 | 本編の発射処理から、直進弾だけをつなぐ | 未着手 |
| 6 | 反射・弾消し・バリアなどの対応(敵弾を参照するコードは約38ファイル) | 未着手 |
| 7 | リプレイのずれと速さの確認 | 未着手 |

段階4の確認: `CPlus/bullet_server.gd` に次を足し、マウスを自機の代わりにする。

```gdscript
# _ready に足す
server.player_hit.connect(func() -> void: print("HIT"))
server.grazed.connect(func(n: int) -> void: print("GRAZE ", n))
# _physics_process の先頭に足す
server.set_player_position(get_global_mouse_position())
```

## 進め方の約束

- C++ は**本人が書いて学ぶ**。手順と説明を示し、書いたものを確認する(答えを勝手に書き込まない)。
- 返事は日本語。コミットは頼まれたときだけ。

## 計測でわかったこと(2026-12-17、開発版・垂直同期なし・無敵の自動操作、ばらつき±30%)

- ANOTHER の後半は 60fps の予算(16.7ms)を超える場面がある。ヌクレオ第4形態と「九頭竜」は、遅いほうで約27ms、弾は最大約770〜970。
- 敵弾1発にノードが約8個。C++ にする効果が一番大きいのは敵弾の移動と当たり判定。
- 関数の時間の記録は `tools/profile.ps1`(`_pace_frame` は待ち時間なので除いてある)。

## 残っている確認・不具合

- Bastion のナーフ(単押しイグナイトと長押し Lv1〜4 を PHOENIX の約1.4倍に)は、遊んでの確認がまだ。
- 未修正のエラー: `Component/Practice/practice_catalog.gd:180`(配列の代入)、
  `Component/Boss/missile_laser.gd` まわりの `CollisionShape2D` が見つからない。
- `Resources` の一部の `.tres` はエディタの保存し直しでコメントが消えた状態でコミットされている。
  必要なら `git show ad3023f:パス` で前の版を見られる。
- `circle_count.gd` は練習用(消してよい)。
