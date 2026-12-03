# 弾幕の生成と測定(開発用)

- `barrages.py` … 限定弾幕・最終面(ヌクレオ / 中枢防衛艦 / ブラッドスワン / ワゴン)の弾幕の定義。`python tools/gen/barrages.py` で .tres を書き直す(uid は保たれる)。名前の一部を渡すと、その弾幕だけ書く。
- `delay_fire.py` … 遅延発射(Bullet Delay / Delay Order)を全弾幕に付ける後処理。ほかの生成スクリプトで .tres を作り直したら、最後にもう一度流す(`--dry` で数えるだけ)。
- `nucleo_another.py` … ANOTHER のヌクレオ第3形態(ピンク残留・洗濯機・Whip 弾)を Resources/ShotPatterns/Stage4/Nucleo/Another/ に書き、nucleo_core_boss.tscn の main_p3 に another_sequence でつなぐ。
- `shotgen.py` … ShotPattern の .tres を Python の dict から書く。
- `tres_edit.py` … .tres / .tscn を少しだけ書き換える道具。
- 測る: `godot --headless --path . --fixed-fps 60 res://tools/barrage_lab.tscn -- 設定.json`(使い方は barrage_lab.gd の先頭)。
