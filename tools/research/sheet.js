// sim_view.html 用: 弾幕を一覧にして描く。sheet([名前,...], [時刻,...])
window.sheet = (ids, ts = [240, 330], cols = 8, W = 104) => {
  const c = K.c, H = W * 320 / 240 | 0, per = cols / ts.length | 0, rows = Math.ceil(ids.length / per); c.width = cols * W; c.height = rows * (H + 12);
  const g = c.getContext('2d'), S = W / 336, C = { blue: '#5bf', red: '#f56', pink: '#f9c', violet: '#c9f', iron: '#fa4' }; g.fillStyle = '#000'; g.fillRect(0, 0, c.width, c.height);
  ids.forEach((id, n) => { const a = KB.A.find(a => a.gm === id), s = new KB.Sim(a, 3, .75); let t = 0; ts.forEach((T, j) => {
    while (t < T) { s.bot(); s.step(); t++; } const X = ((n % per) * ts.length + j) * W, Y = (n / per | 0) * (H + 12);
    g.fillStyle = '#15171f'; g.fillRect(X + 1, Y, W - 2, H); g.save(); g.beginPath(); g.rect(X + 1, Y, W - 2, H); g.clip();
    for (const b of s.b) { g.fillStyle = C[b.c] || '#5bf'; g.beginPath(); g.arc(X + b.x * S, Y + b.y * S, b.c === 'iron' ? 4 : 1.7, 0, 7); g.fill(); }
    g.fillStyle = '#4f4'; g.fillRect(X + s.px * S - 1.5, Y + s.py * S - 1.5, 3, 3); g.restore(); g.fillStyle = '#fff'; g.font = '9px sans-serif'; if (!j) g.fillText(id, X + 2, Y + H + 9);
  }); });
};
// 1つの弾幕を、時刻を変えて並べる(動画の vsheet と見比べる用)。strip(名前, [フレーム,...], 列数, 幅)
window.strip = (id, ts, cols = 4, W = 207, L = 3) => {
  const c = K.c, H = W * 320 / 240 | 0, C = { blue: '#5bf', red: '#f56', pink: '#f9c', violet: '#c9f', iron: '#fa4' }, S = W / 336; c.width = cols * W; c.height = Math.ceil(ts.length / cols) * (H + 12);
  const g = c.getContext('2d'), s = new KB.Sim(KB.A.find(a => a.gm === id), L, .75); let t = 0; g.fillStyle = '#000'; g.fillRect(0, 0, c.width, c.height);
  ts.forEach((T, j) => { while (t < T) { s.bot(); s.step(); t++; } const X = j % cols * W, Y = (j / cols | 0) * (H + 12); g.fillStyle = '#15171f'; g.fillRect(X + 1, Y, W - 2, H);
    g.save(); g.beginPath(); g.rect(X + 1, Y, W - 2, H); g.clip();
    for (const b of s.b) { const a = b.a * Math.PI / 180, big = b.k === 'big', x = X + b.x * S, y = Y + b.y * S; g.fillStyle = g.strokeStyle = C[b.c] || '#5bf'; g.beginPath();
      if (big) { g.arc(x, y, 5, 0, 7); g.fill(); } else { g.lineWidth = 2.4; g.moveTo(x - Math.cos(a) * 3, y - Math.sin(a) * 3); g.lineTo(x + Math.cos(a) * 3, y + Math.sin(a) * 3); g.stroke(); } }
    g.fillStyle = '#4f4'; g.fillRect(X + s.px * S - 2, Y + s.py * S - 2, 4, 4); g.restore(); g.fillStyle = '#fff'; g.font = '10px sans-serif'; g.fillText((j ? '' : id + ' ') + T, X + 2, Y + H + 10); });
};
