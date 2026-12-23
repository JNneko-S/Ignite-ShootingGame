// 速い針や、首を振る列(ワインダー)を測る道具。YouTube のページの開発者ツールに貼って使う(これ1つで動く)
// 弾を追わずに、1コマごとの弾の位置から「撃った時刻 = コマ - 距離/速さ」と「砲口から見た角度」を出すので、速い弾でも測れる
//   vsheet([["名前",秒],...], 列数, 幅)      コマの一覧
//   trail(開始秒, 枚数, 何コマおき, 色)      弾の通り道を1枚に重ねる → 砲口の位置と、空いている道がわかる
//   sweep(開始秒, 枚数, 何コマおき, 色)      弾の位置を集める(PP に入る)
//   plotSweep(砲口x, 砲口y, 速さ, 終わりコマ) 縦 = 角度(0 = 真下)、横 = 撃った時刻。砲口と速さが合っていると、違うコマの点が1本の線にそろう
// 座標は 540x720(画面 240x320 の 2.25 倍)、速さも同じ 2.25 倍の px/f
(() => {
  const X0 = { vJRNFwDHPWk: 370, wcsdADq6Q5k: 371 }[new URLSearchParams(location.search).get('v')] ?? 370, W = 540, H = 720;
  const v = document.querySelector('video'), p = document.getElementById('movie_player');
  let c = document.getElementById('KK');
  if (!c) { c = document.createElement('canvas'); c.id = 'KK'; c.style.cssText = 'position:fixed;left:0;top:0;z-index:2147483647;background:#000'; document.body.appendChild(c); }
  const vs = window.vs = { n: 0, id: 0, c, dur: v.duration }, rest = t => new Promise(r => setTimeout(r, t));
  const seek = async T => { for (let z = 0; z < 60; z++) {
    if (p.classList.contains('ad-showing') || Math.abs(v.duration - vs.dur) > 1) { try { v.play(); } catch (e) {} await rest(1000); continue; }
    if (!v.paused) v.pause(); v.currentTime = T; for (let k = 0; k < 150 && (v.seeking || v.readyState < 2); k++) await rest(30);
    if (Math.abs(v.currentTime - T) < .02 && v.readyState > 1 && !v.seeking) break; } await rest(40); };
  const b = document.createElement('canvas'); b.width = W; b.height = H; const q = b.getContext('2d', { willReadFrequently: true });
  const mask = test => { q.drawImage(v, X0, 0, W, H, 0, 0, W, H); const d = q.getImageData(0, 0, W, H).data, m = new Uint8Array(W * H); for (let j = 0; j < W * H; j++) m[j] = test(d[j * 4], d[j * 4 + 1], d[j * 4 + 2]) ? 1 : 0; return m; };
  window.vsheet = async (L, cols = 4, w = 207) => { const id = ++vs.id, h = w * 320 / 240 | 0; c.width = cols * w; c.height = Math.ceil(L.length / cols) * (h + 12); const g = c.getContext('2d'); vs.n = 0;
    for (let i = 0; i < L.length; i++) { await seek((Math.round(L[i][1] * 60) + .5) / 60); if (id !== vs.id) return; const X = i % cols * w, Y = (i / cols | 0) * (h + 12); g.drawImage(v, X0, 0, W, H, X, Y, w - 2, h); g.fillStyle = '#fff'; g.font = '10px sans-serif'; g.fillText(L[i][0] + ' ' + L[i][1], X + 2, Y + h + 10); vs.n++; } };
  window.trail = async (t0, n, st, test) => { const id = ++vs.id, a = new Uint16Array(W * H); vs.n = 0;
    for (let i = 0; i < n; i++) { await seek((Math.round(t0 * 60) + i * st + .5) / 60); if (id !== vs.id) return; const m = mask(test); for (let j = 0; j < W * H; j++) a[j] += m[j]; vs.n++; }
    c.width = W; c.height = H; const g = c.getContext('2d'), o = g.createImageData(W, H); for (let j = 0; j < W * H; j++) { const k = a[j], still = k > n * .5; o.data[j * 4] = k ? Math.min(255, 60 + k * 50) : 0; o.data[j * 4 + 1] = still ? 0 : Math.min(255, k * 30); o.data[j * 4 + 2] = still ? 90 : 0; o.data[j * 4 + 3] = 255; } g.putImageData(o, 0, 0); };
  window.sweep = async (t0, n, st, test, lo = 14, hi = 260) => { const id = ++vs.id, P = window.PP = []; vs.n = 0;
    for (let i = 0; i < n; i++) { await seek((Math.round(t0 * 60) + i * st + .5) / 60); if (id !== vs.id) return; const m = mask(test);
      for (let j = 0; j < W * H; j++) if (m[j] === 1) { const S = [j]; m[j] = 2; let sx = 0, sy = 0, k = 0;
        while (S.length) { const s = S.pop(), x = s % W, y = s / W | 0; sx += x; sy += y; k++; for (let e = -1; e < 2; e++) for (let f = -1; f < 2; f++) { const X = x + e, Y = y + f; if (X >= 0 && X < W && Y >= 0 && Y < H && m[Y * W + X] === 1) { m[Y * W + X] = 2; S.push(Y * W + X); } } }
        if (k >= lo && k < hi) P.push([i * st, sx / k, sy / k, k]); } vs.n++; } };
  window.plotSweep = (ax, ay, sp, end, y0 = 0, h = 440, rmin = 60, rmax = 700) => { const g = c.getContext('2d'); if (!y0) { c.width = 830; c.height = h * 2; } g.fillStyle = '#111'; g.fillRect(0, y0, 830, h);
    const X = t => 50 + (t + 60) * 770 / (end + 60), Y = a => y0 + h / 2 - a * (h - 40) / 180; g.strokeStyle = '#333'; g.font = '11px sans-serif'; g.fillStyle = '#aaa';
    for (let a = -90; a <= 90; a += 15) { g.beginPath(); g.moveTo(50, Y(a)); g.lineTo(820, Y(a)); g.stroke(); g.fillText(a, 22, Y(a) + 4); } for (let t = -60; t <= end; t += 10) { g.beginPath(); g.moveTo(X(t), Y(90)); g.lineTo(X(t), Y(-90)); g.stroke(); if (t % 20 === 0) g.fillText(t, X(t) - 6, y0 + h - 4); }
    g.fillText('砲口 ' + [ax, ay] + ' 速さ ' + (sp / 2.25).toFixed(1), 60, y0 + 14);
    for (const [f, x, y] of window.PP) { const r = Math.hypot(x - ax, y - ay); if (r < rmin || r > rmax) continue; g.fillStyle = 'hsl(' + f * 3 % 360 + ',90%,60%)'; g.fillRect(X(f - r / sp) - 1.5, Y(Math.atan2(x - ax, y - ay) * 180 / Math.PI) - 1.5, 3, 3); } };
  window.BLUE = (r, g, b) => b > 150 && b - r > 50 && b >= g - 4; window.RED = (r, g, b) => r > 200 && g < 150 && b < 180 && r - g > 80 && b > g - 10;
  window.until = async (n, ms) => { for (let i = 0; i < ms / 500 && vs.n < n; i++) await rest(500); await rest(200); return vs.n; };
})();
