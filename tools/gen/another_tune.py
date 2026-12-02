"""ANOTHER のボス弾幕の密度を下げる(2026-12 の調整)。

  python tools/gen/another_tune.py          … 書き換える(何度流しても同じ結果になるように、元の値を ORIG に持つ)

各弾幕は (元の値, 新しい値)。BLACK ANOTHER 版(*_black.tres)は、元の値からの倍率をそのまま掛ける
(数は四捨五入、隙間の数は同じ値)。元の値と違うときは、もう書き換えたものとして、BLACK も新しい値から計算し直す。
"""
import os
import re

ROOT = os.path.join(os.path.dirname(__file__), '..', '..', 'Resources', 'ShotPatterns', 'Another')

# 弾幕: {プロパティ: (元の値, 新しい値)}
TUNE = {
    # 紫の扇(1面ボスの小砲台・列車の客車): 1 回の流れを短く、間を長く
    'a2_snake': {'shot_count': (29, 16), 'interval': (0.07, 0.1), 'pause': (0.968, 1.8)},
    # 1面ボス
    'a1_cage_net': {'bullet_count': (38, 26), 'line_count': (3, 1), 'pause': (0.076, 1.2)},
    'a1_freeze_aim': {'bullet_count': (59, 40)},
    'a1_gate_wall': {'interval': (0.34, 0.42), 'gap_size': (5, 6), 'bullet_count': (19, 15)},
    'a1_ignite_crush': {'bullet_count': (81, 60), 'gap_size': (0, 7)},
    'a1_lattice': {'bullet_count': (18, 14), 'shot_count': (30, 24)},
    'a1_washer_plus': {'shot_count': (54, 40)},
    'a1_spiral_storm': {'bullet_count': (7, 5)},
    'a1_combo_rain_cross': {'bullet_count': (7, 6), 'parallel_spacing': (56.0, 64.0)},
    'a1_combo_cross_curve': {'interval': (0.12, 0.16)},
    # 2面の列車(リソウィキア・カメルス・バクリアー)
    'a2_ignite_wall': {'bullet_count': (46, 34), 'line_count': (3, 2), 'pause': (2.522, 3.6), 'gap_size': (0, 5)},
    'a2_bloom': {'bullet_count': (29, 20)},
    'a2_rise_rain': {'bullet_count': (22, 15)},
    'a2_shotgun_accel': {'bullet_count': (21, 14), 'line_count': (3, 2)},
    'a2_converge_dash': {'bullet_count': (18, 13)},
    'a2_gate_wall': {'interval': (0.5, 0.65), 'gap_size': (5, 6)},
    'a2_spiral_stop': {'bullet_count': (10, 7)},
    'a2_scissors': {'interval': (0.06, 0.08)},
    'a2_rails': {'bullet_count': (5, 4)},
    # 3面ボス(ブラックスワン改)と僚機
    # 中央の風車は 1 つだけにした(blackswan_kai.tscn の ACenter から逆回りの風車を外した)。代わりに、ときどき回る向きを変える
    'a3_windmill': {'bullet_count': (7, 5), 'interval': (0.05, 0.06), 'shot_count': (180, 150), 'reverse_every_shots': (0, 75)},
    'a3_windmill_reverse': {'bullet_count': (8, 6), 'interval': (0.05, 0.06), 'shot_count': (190, 158)},
    'a3_bloom_dome': {'bullet_count': (28, 20)},
    'a3_bloom_wave': {'bullet_count': (9, 7)},
    'a3_bloom_wings': {'bullet_count': (13, 10)},
    'a3_ignite_crush': {'bullet_count': (81, 60), 'gap_size': (0, 7)},
    'a3_wing_column': {'interval': (0.05, 0.07), 'shot_count': (200, 143)},
}

# 隙間の数は、BLACK でも同じ値にする(倍率を掛けない)
ABSOLUTE = {'gap_size', 'parallel_spacing', 'reverse_every_shots'}
# 数(整数)
INTS = {'shot_count', 'bullet_count', 'line_count', 'gap_size', 'reverse_every_shots'}


def fmt(key, value):
    if key in INTS:
        return str(int(round(value)))
    v = round(float(value), 3)
    return repr(v) if v != int(v) else '%s.0' % int(v)


def get(s, key):
    m = re.search(r'^%s = (.+)$' % key, s.split('[resource]', 1)[1], re.M)
    return None if m is None else float(m.group(1))


def put(s, key, value):
    head, body = s.split('[resource]', 1)
    line = '%s = %s' % (key, fmt(key, value))
    if re.search(r'^%s = .+$' % key, body, re.M):
        body = re.sub(r'^%s = .+$' % key, line, body, count=1, flags=re.M)
    else:
        # 弾の速さの行の前に足す(なければ最後)
        m = re.search(r'^bullet_speed = ', body, re.M)
        if m:
            body = body[:m.start()] + line + '\n' + body[m.start():]
        else:
            body = body.rstrip('\n') + '\n' + line + '\n'
    return head + '[resource]' + body


def tune(name, props):
    main_path = os.path.join(ROOT, name + '.tres')
    black_path = os.path.join(ROOT, name + '_black.tres')
    s = open(main_path, encoding='utf-8').read()
    b = open(black_path, encoding='utf-8').read() if os.path.exists(black_path) else None
    for key, (orig, new) in props.items():
        cur = get(s, key)
        if cur is None:
            cur = 0.0 if key in INTS else orig
        done = abs(cur - new) < 1e-6
        if not done and abs(cur - orig) > 1e-6:
            print('  skip %s.%s: now %s (expected %s)' % (name, key, cur, orig))
            continue
        s = put(s, key, new)
        if b is not None:
            bcur = get(b, key)
            if key in ABSOLUTE:
                b = put(b, key, new)
            elif bcur is not None and not done and orig:
                b = put(b, key, bcur * new / orig)
            elif bcur is None and not done:
                b = put(b, key, new)
    open(main_path, 'w', encoding='utf-8', newline='\n').write(s)
    if b is not None:
        open(black_path, 'w', encoding='utf-8', newline='\n').write(b)
    print('tuned', name)


if __name__ == '__main__':
    for name, props in TUNE.items():
        tune(name, props)
