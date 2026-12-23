// プレビューの弾幕を、動画と同じ形式で記録する。node tools/research/sim_record.mjs [名前の一部] → data_sim/
// 難易度は ANOTHER(実機にいちばん近い版)。座標と速さは 240x320 の画面に直す。
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
const HERE = path.dirname(fileURLToPath(import.meta.url)), OUT = path.join(HERE, 'data_sim');
export function load() {
  const h = fs.readFileSync(path.join(HERE, '../../preview/ketsui_barrages/index.html'), 'utf8');
  const s = h.split('<script>').pop().split('</script>')[0], core = s.split('// ---- 画面 ----')[0] + '\nmodule.exports={Sim,A,GD}}', m = { exports: {} };
  new Function('module', core)(m); return m.exports;
}
const KIND = { blue: 'b', red: 'r', pink: 'r', violet: 'v', iron: 'o' }, K = 240 / 336;
export function record(Sim, a, L = 3, skip = 60, len = 180, scenes = 3) {
  const s = new Sim(a, L, .75), recs = []; let t = 0;
  const tick = () => { s.bot(); s.step(); t++; };
  while (t < skip) tick();
  for (let q = 0; q < scenes; q++) {
    const c = { t, mv: len + '/' + len, w: [] };
    for (let i = 0; i + 14 <= len; i += 12) {
      const w = { f: i, b: [], r: [], v: [], o: [] }, P = s.b.filter(b => b.x > 3 && b.x < 333 && b.y > 28 && b.y < 425).map(b => ({ b, x: b.x, y: b.y })), t0 = t;
      while (t < t0 + 12) tick();
      for (const { b, x, y } of P) { const dx = (b.x - x) * K / 12, dy = (b.y - y) * K / 12, v = Math.hypot(dx, dy); if (b.dead) continue; w[KIND[b.c] || 'b'].push([+(x * K).toFixed(1), +(y * K).toFixed(1), +(Math.atan2(dy, dx) * 180 / Math.PI).toFixed(1), +v.toFixed(2), 0, 3]); }
      c.w.push(w);
    }
    recs.push(c);
  }
  return recs;
}
if (process.argv[1] && process.argv[1].endsWith('sim_record.mjs')) {
  fs.mkdirSync(OUT, { recursive: true });
  const { Sim, A } = load(), only = process.argv[2] || ''; let n = 0;
  for (const a of A) if (a.gm && a.gm.includes(only)) { fs.writeFileSync(path.join(OUT, a.gm + '.json'), JSON.stringify(record(Sim, a))); n++; }
  console.log(n + '個を記録');
}
