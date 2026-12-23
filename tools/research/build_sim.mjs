// preview/ketsui_barrages/index.html から計算の部分だけ取り出し、sim_view.html 用の sim_core.js を作る。node tools/research/build_sim.mjs
import fs from 'fs'; import path from 'path'; import { fileURLToPath } from 'url';
const H = path.dirname(fileURLToPath(import.meta.url));
const h = fs.readFileSync(path.join(H, '../../preview/ketsui_barrages/index.html'), 'utf8'), core = h.split('<script>').pop().split('</script>')[0].split('// ---- 画面 ----')[0];
const rec = fs.readFileSync(path.join(H, 'sim_record.mjs'), 'utf8').match(/const KIND[\s\S]*?\n}\n/)[0].replace('export ', '');
fs.writeFileSync(path.join(H, 'sim_core.js'), core + `\n${rec}
window.K.sim=(id,L=3,skip=60,len=180,scenes=1)=>{const a=A.find(a=>a.gm===id);const w=window.K;w.REC[id]=record(Sim,a,L,skip,len,scenes);return w.REC[id].length};
// 動画のコマの代わりに、同じ時刻の計算上の弾を描く
window.K.simrow=(g,cl,fr,Y,w,h)=>{g.fillStyle='#223';g.fillRect(0,Y,w,h);const C={b:'#48a0ff',r:'#ff4a66',v:'#b78aff',o:'#d08040'};for(const k in C)for(const [x,y] of cl.w[fr][k]||[]){g.fillStyle=C[k];g.beginPath();g.arc(x*w/240,Y+y*w/240,2.6,0,7);g.fill()}};
window.KB={Sim,A,GD};}\n`);
console.log('OK');
// 部品を全部入れた1つのHTML(ブラウザでそのまま開ける)も作る
const R = f => fs.readFileSync(path.join(H, f), 'utf8');
fs.writeFileSync(path.join(H, 'sim_view_all.html'), R('sim_view.html').replace(/<script src="([^"]+)"><\/script>/g, (m, f) => `<script>\n${R(f).replace(/<\/script/g, '<\\/script')}\n</script>`));
