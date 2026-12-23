// 動画の測定(data/video_summary.json)と、プレビューの弾幕(ANOTHER)を同じ物差しで並べる。node tools/research/compare.mjs [名前の一部]
// 弾数 = 画面内の弾の数(中央値)。動画は静止画8枚で数えた値(針は2回数えることがある)。速さは px/コマ(240px の画面、処理落ちを除く)
import fs from 'fs'; import path from 'path'; import { fileURLToPath } from 'url';
import { load, record } from './sim_record.mjs';
const H = path.dirname(fileURLToPath(import.meta.url)), V = JSON.parse(fs.readFileSync(path.join(H, 'data/video_summary.json'), 'utf8')), only = process.argv[2] || '';
const { Sim, A } = load(), q = (a, p) => { a = a.slice().sort((x, y) => x - y); return a.length ? a[Math.min(a.length - 1, a.length * p | 0)] : 0; };
const grp = { b: 'b', v: 'b', r: 'r', p: 'r', s: 'b', o: 'o' }, rows = [];
for (const a of A) {
  if (!a.gm || !a.gm.includes(only) || !V[a.gm + '#1']) continue;
  const R = record(Sim, a, 3, 240, 720, 1)[0], sim = { b: { n: [], v: [], a: [] }, r: { n: [], v: [], a: [] }, o: { n: [], v: [], a: [] } };
  for (const w of R.w) { const c = { b: 0, r: 0, o: 0 }; for (const k in w) if (grp[k]) for (const b of w[k]) { c[grp[k]]++; sim[grp[k]].v.push(b[3] / .95); sim[grp[k]].a.push(b[2]); } for (const g in c) sim[g].n.push(c[g]); }
  const vid = {}; for (let i = 1; V[a.gm + '#' + i]; i++) { const e = V[a.gm + '#' + i]; for (const k in e.still || {}) { const g = vid[grp[k]] ||= { n: [], m: [], v: [] }; g.n.push(e.still[k][0]); g.m.push(e.still[k][1]); } for (const k in e.track || {}) (vid[grp[k]] ||= { n: [], m: [], v: [] }).v.push(e.track[k].v); }
  let s = a.gm.padEnd(18); for (const g of ['b', 'r', 'o']) { const x = vid[g]; if (!x || !x.n.length || (Math.max(...x.n) < 6 && q(sim[g].n, .5) < 6)) continue; const vm = x.v.length ? [0, 1, 2].map(i => (x.v.reduce((t, z) => t + z[i], 0) / x.v.length).toFixed(1)).join('-') : '?'; s += `| ${g} 弾数 動画${x.n.map(Math.round).join('・')}(最大${Math.max(...x.m)}) → ${q(sim[g].n, .5)}(${q(sim[g].n, .99)})  速さ ${vm} → ${[.1, .5, .9].map(p => q(sim[g].v, p).toFixed(1)).join('-')} `; }
  rows.push(s);
}
console.log(rows.join('\n'));
