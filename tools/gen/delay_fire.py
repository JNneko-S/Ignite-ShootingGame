"""遅延発射(ShotPattern の Bullet Delay)を、全ステージ・ボス・Union の弾幕に付ける(2026-12)。

  python tools/gen/delay_fire.py          … 書き換える
  python tools/gen/delay_fire.py --dry    … 数えるだけ

ほかの生成スクリプト(union.py・loop2.py など)で .tres を作り直したら、これをもう一度流す
(Bullet Delay がもう付いている弾幕は、手で決めた値として、そのままにする)。

形で選ぶ:
  針   : 列弾(Line Count が 3 以上で、並びが 3 発以下)       → 列ごとに遅らせる(LINE)。細長い針になる
  しなる: 扇(3〜24 発、広がり 20〜359 度)                    → 端から順に、発射ごとに向きを入れ替えて(SWEEP_BACK)
  回る : 輪(8 発以上、360 度)                                → 並びの順に(SWEEP)。輪が回りながら広がる
  分裂 : 分裂した弾の弾幕(Split Pattern が指す弾幕)         → 真ん中から外へ(CENTER_OUT)。割れた弾が順に飛び出す
遅らせる合計は 0.15〜0.3 秒ほどにする(弾の数・密度はそのまま。撃つ間隔も変えない)。
針・分裂・Union は全部に付ける。扇と輪は、全部が同じ手ざわりにならないよう、ファイル名で決まる半分だけに付ける
(SHARE。何度流しても同じものが選ばれる)。

雑魚・中ボス(ステージの SpawnEvent から調べる。ボスと同じ弾幕を使うものはボス扱い)は、全部に付けて少しアレンジする:
  単発(自機狙い・連射 2 発まで・分裂しない・休み 0.5 秒以上) → 3 本の針にする(Line Count 3、列ごとに 0.06 秒)。狙いは同じなので、よけ方は変わらない
  2 発                              → 左右を交互に(SWEEP_BACK、0.05 秒)
  狭い束(広がり 20 度未満)          → 真ん中から外へ(CENTER_OUT)。矢じりの形になる
  扇                                → ファイル名で「しなる / 矢じり(CENTER_OUT) / 閉じる(OUTSIDE_IN)」を振り分ける
  輪                                → 「回る(SWEEP) / 発射ごとに逆回り(SWEEP_BACK)」を振り分ける
  列弾                              → 列ごとに(LINE)

しなり(ウィップ弾。記事の Whip 弾の GIF のように、後から出る弾ほど速く、向きも少しずつずれて、鞭のように伸びる):
  遅延発射の付いた弾幕には、Whip Speed Step / Whip Turn Deg も付ける(まだ付いていなければ。手で決めた値は残す)
    扇・矢じり・閉じる・分裂 → 後の弾ほど速く(合計で 3〜4 割まで)
    輪                       → 後の弾ほど少し速く(渦を巻いて伸びる)
    針(列弾)                → 列ごとに 3 度ずつ曲げる(列の速さの差はもとからある)
  ワインダー(名前に winder)は、遅延もしなりも付けない(ふつうのワインダーのまま。付いていたら外す)

使わない(形が崩れると困る・壁になりやすい):
  隙間(Gap)・平行(Parallel Spacing)・すだれ(From Screen Top)・合体攻撃(Muzzle Offsets / Aim At Point)・
  1点へ集める(Arrive Time)・回る帯(Window)・立体弾幕(Ring3d)・集合弾(Cluster)・多角形・花・カウンター弾・
  目印だけの弾幕、Counter フォルダ(カウンター大技)、Union の ANOTHER 第2形態(u2_*_a。気に入ってもらった形のまま残す)
"""
import os
import zlib
import re
import sys

ROOT = os.path.join(os.path.dirname(__file__), '..', '..', 'Resources', 'ShotPatterns')
SKIP_DIRS = ('Counter', 'Revised')  # Revised: 作り直した難易度の弾幕(revised_stages.py)は、遅延なしで作ってある
## 扇と輪に付ける割合(%)
SHARE = 50

DELAY_ORDER = {'SWEEP': 0, 'CENTER_OUT': 1, 'OUTSIDE_IN': 2, 'LINE': 3, 'SWEEP_BACK': 4}

EXCLUDE_KEYS = {  # この値が既定値でなければ、使わない
    'gap_size': 0, 'parallel_spacing': 0, 'from_screen_top': 'false', 'aim_at_point': 'false',
    'arrive_time': 0, 'window_width_deg': 0, 'ring3d_count': 0, 'cluster_layers': 0,
    'polygon_sides': 0, 'petal_count': 0, 'counter_hp_ratio': 0, 'marker_only': 'false',
}


def props(text):
    body = text.split('[resource]', 1)[1] if '[resource]' in text else ''
    out = {}
    for m in re.finditer(r'^(\w+) = (.+)$', body, re.M):
        out[m.group(1)] = m.group(2).strip()
    return out


def num(p, key, default):
    try:
        return float(p.get(key, default))
    except ValueError:
        return default


def excluded(path, p):
    rel = os.path.relpath(path, ROOT).replace('\\', '/')
    if rel.split('/')[0] in SKIP_DIRS:
        return True
    name = os.path.basename(path)
    if rel.startswith('SECRET/Union/') and re.match(r'u2_.*_a(_\w+)?\.tres$', name):
        return True
    if 'bullet_delay' in p:
        return True
    if 'winder' in name.lower():
        return True
    if 'muzzle_offsets' in p and p['muzzle_offsets'] not in ('[]', 'Array[Vector2]([])'):
        return True
    for key, default in EXCLUDE_KEYS.items():
        if key in p:
            v = p[key]
            if isinstance(default, str):
                if v != default:
                    return True
            elif num(p, key, 0) != default:
                return True
    return False


def choose(p, is_split_child):
    count = int(num(p, 'bullet_count', 1))
    lines = int(num(p, 'line_count', 1))
    spread = num(p, 'spread_angle', 0.0)
    if is_split_child and count >= 3:
        return 'CENTER_OUT', min(0.03, 0.15 / max((count - 1) / 2.0, 1.0))
    if lines >= 3 and count <= 3:
        return 'LINE', min(0.04, 0.24 / (lines - 1))
    if 3 <= count <= 24 and 20.0 <= spread < 360.0:
        return 'SWEEP_BACK', max(0.008, min(0.03, 0.22 / (count - 1)))
    if count >= 8 and spread >= 360.0:
        return 'SWEEP', max(0.005, 0.25 / count)
    return None


def zako_set(texts):
    """ステージの SpawnEvent から、雑魚と中ボスだけが使う弾幕(のパス)を集める"""
    proj = os.path.normpath(os.path.join(ROOT, '..', '..'))
    def rp(res):
        return os.path.normpath(os.path.join(proj, res.replace('res://', '')))
    def exts(t):
        return {m.group(2): m.group(1) for m in re.finditer(r'\[ext_resource [^\]]*path="(res://[^"]+)"[^\]]*id="([^"]+)"\]', t)}
    texts = {os.path.normpath(k): v for k, v in texts.items()}
    def reach(path, seen):
        if path in seen or not os.path.exists(path):
            return set()
        seen.add(path)
        t = texts.get(path) or open(path, encoding='utf-8').read()
        out = {path} if path in texts else set()
        for res in exts(t).values():
            if res.endswith(('.tres', '.tscn')) and 'StageData' not in res:
                out |= reach(rp(res), seen)
        return out
    use = {}
    for d, _, names in os.walk(os.path.join(proj, 'Resources', 'StageData')):
        for n in names:
            if not n.endswith('.tres'):
                continue
            t = open(os.path.join(d, n), encoding='utf-8').read()
            E = exts(t)
            subs = {m.group(1): m.group(2) for m in re.finditer(r'\[sub_resource [^\]]*id="([^"]+)"\]\n(.*?)(?=\n\[|\Z)', t, re.S)}
            def refs(body, seen):
                r = set()
                for i in re.findall(r'ExtResource\("([^"]+)"\)', body):
                    res = E.get(i, '')
                    if res.endswith(('.tres', '.tscn')):
                        r |= reach(rp(res), set())
                for i in re.findall(r'SubResource\("([^"]+)"\)', body):
                    if i not in seen:
                        seen.add(i)
                        r |= refs(subs.get(i, ''), seen)
                return r
            for sid, body in subs.items():
                if 'enemy_scene' not in body and 'shot_patterns' not in body:
                    continue
                boss = 'is_boss = true' in body and 'boss_time_bonus = true' in body
                for q in refs(body, {sid}):
                    use.setdefault(q, set()).add(boss)
    return {q for q, k in use.items() if True not in k}


def pick_variant(name, options):
    return options[zlib.crc32(name.encode()) % len(options)]


def choose_zako(p, name):
    """雑魚・中ボスの弾幕: (順番, 遅らせる秒数, 足す値の dict)"""
    count = int(num(p, 'bullet_count', 1))
    lines = int(num(p, 'line_count', 1))
    spread = num(p, 'spread_angle', 0.0)
    shots = int(num(p, 'shot_count', 1))
    if count == 1 and lines <= 1:
        if shots > 2 or p.get('aim_at_player') == 'false' or 'split_pattern' in p or num(p, 'pause', 1.5) < 0.5:
            return None  # 連射でもう針になっている・狙わない(雨・すだれ)・分裂する・流れ続ける弾は、増やさない
        return 'LINE', 0.06, {'line_count': '3'}
    if lines >= 2 and count <= 3:
        return 'LINE', min(0.05, 0.24 / (lines - 1)), {}
    if count == 2:
        return 'SWEEP_BACK', 0.05, {}
    if spread < 20.0:
        return 'CENTER_OUT', min(0.04, 0.2 / max((count - 1) / 2.0, 1.0)), {}
    if spread < 360.0:
        order = pick_variant(name, ['SWEEP_BACK', 'CENTER_OUT', 'OUTSIDE_IN'])
        if order == 'SWEEP_BACK':
            return order, max(0.008, min(0.035, 0.24 / (count - 1))), {}
        return order, max(0.01, min(0.05, 0.2 / max((count - 1) / 2.0, 1.0))), {}
    return pick_variant(name, ['SWEEP', 'SWEEP_BACK']), max(0.005, 0.25 / count), {}


def whip_values(p):
    """しなりの値 {キー: 値}"""
    order = int(num(p, 'delay_order', 0))
    count = int(num(p, 'bullet_count', 1))
    lines = int(num(p, 'line_count', 1))
    if order == DELAY_ORDER['LINE']:
        return {'whip_turn_deg': '3.0'}
    if order in (DELAY_ORDER['CENTER_OUT'], DELAY_ORDER['OUTSIDE_IN']):
        top = max((count - 1) / 2.0, 1.0)
        return {'whip_speed_step': repr(round(min(0.08, 0.35 / top), 4))}
    top = max(count - 1, 1)
    if num(p, 'spread_angle', 0.0) >= 360.0:
        return {'whip_speed_step': repr(round(min(0.02, 0.3 / top), 4))}
    return {'whip_speed_step': repr(round(min(0.06, 0.4 / top), 4))}


def drop(text, key):
    head, body = text.split('[resource]', 1)
    return head + '[resource]' + re.sub((r'^%s = .*' % key) + r'\n', '', body, flags=re.M)


def put(text, key, value):
    head, body = text.split('[resource]', 1)
    line = '%s = %s' % (key, value)
    if re.search(r'^%s = ' % key, body, re.M):
        return head + '[resource]' + re.sub(r'^%s = .*$' % key, line, body, count=1, flags=re.M)
    m = re.search(r'^bullet_speed = ', body, re.M) or re.search(r'^script = ', body, re.M)
    if m and m.group(0).startswith('bullet_speed'):
        body = body[:m.start()] + line + '\n' + body[m.start():]
    else:
        body = body.rstrip('\n') + '\n' + line + '\n'
    return head + '[resource]' + body


def main():
    dry = '--dry' in sys.argv
    files = []
    for d, _, names in os.walk(ROOT):
        for n in names:
            if n.endswith('.tres'):
                files.append(os.path.join(d, n))
    texts = {f: open(f, encoding='utf-8').read() for f in files}
    # 分裂した弾の弾幕(split_pattern が指しているもの)
    split_children = set()
    for f, t in texts.items():
        p = props(t)
        if 'split_pattern' in p:
            m = re.search(r'ExtResource\("([^"]+)"\)', p['split_pattern'])
            if m:
                pm = re.search(r'\[ext_resource [^\]]*path="res://([^"]+)"[^\]]*id="%s"\]' % re.escape(m.group(1)), t)
                if pm:
                    split_children.add(os.path.normpath(os.path.join(ROOT, '..', '..', pm.group(1))))
    zako = zako_set(texts)
    counts = {}
    changed = 0
    for f in sorted(files):
        t = texts[f]
        if '[resource]' not in t or 'shot_pattern.gd' not in t:
            continue
        p = props(t)
        if excluded(f, p):
            continue
        extra = {}
        if os.path.normpath(f) in zako and os.path.normpath(f) not in split_children:
            pick = choose_zako(p, os.path.basename(f))
            if pick is None:
                continue
            order, delay, extra = pick
            order_key = 'ZAKO_' + order
        else:
            pick = choose(p, os.path.normpath(f) in split_children)
            if pick is None:
                continue
            order, delay = pick
            order_key = order
            is_union = os.path.relpath(f, ROOT).replace('\\', '/').startswith('SECRET/Union/')
            if order in ('SWEEP', 'SWEEP_BACK') and not is_union and zlib.crc32(os.path.basename(f).encode()) % 100 >= SHARE:
                continue
        top = os.path.relpath(f, ROOT).replace('\\', '/').split('/')[0]
        counts.setdefault(top, {}).setdefault(order_key, 0)
        counts[top][order_key] += 1
        changed += 1
        if not dry:
            t = put(t, 'bullet_delay', repr(round(delay, 4)))
            if order != 'SWEEP':
                t = put(t, 'delay_order', str(DELAY_ORDER[order]))
            for key, value in extra.items():
                t = put(t, key, value)
            open(f, 'w', encoding='utf-8', newline='\n').write(t)
    # しなり(ウィップ)と、ワインダーの取り外し
    whipped = unwound = 0
    for f in sorted(files):
        t = open(f, encoding='utf-8').read() if not dry else texts[f]
        if '[resource]' not in t or 'shot_pattern.gd' not in t:
            continue
        p = props(t)
        if 'bullet_delay' not in p:
            continue
        if 'winder' in os.path.basename(f).lower():
            for key in ('bullet_delay', 'delay_order', 'whip_speed_step', 'whip_turn_deg'):
                t = drop(t, key)
            unwound += 1
        elif 'whip_speed_step' in p or 'whip_turn_deg' in p:
            continue
        else:
            for key, value in whip_values(p).items():
                t = put(t, key, value)
            whipped += 1
        if not dry:
            open(f, 'w', encoding='utf-8', newline=chr(10)).write(t)
    print('whip %d, winder (delay removed) %d' % (whipped, unwound))
    for top in sorted(counts):
        print('%-14s %s' % (top, counts[top]))
    print('%s %d patterns' % ('would change' if dry else 'changed', changed))


if __name__ == '__main__':
    main()
