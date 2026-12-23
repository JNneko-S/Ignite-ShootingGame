// 動画の弾を1発ずつ追って、位置・向き・速さ・撃った時刻を測る道具。YouTube のページの開発者ツールに貼って使う。
// 単位は 240x320 の画面の px と「動いたコマ」1つあたりの px。向きは 90 = 真下。処理落ちで止まったコマと、画面の横ずれは除く。
// 使い方: await K.clip("名前", 開始秒, 長さ秒, ["b","r"]); await K.plot([["名前", 0]]);
(() => {
  const W = 540, H = 720, S = 2.25;
  const v = document.querySelector('video'), p = document.querySelector('#movie_player');
  v.muted = true; v.pause();
  const buf = document.createElement('canvas'); buf.width = W; buf.height = H;
  const q = buf.getContext('2d', { willReadFrequently: true });
  const K = window.K = { v, p, x0: 370, y0: 0, REC: {} };
  K.seek = t => new Promise(r => { let d = 0; const f = () => { if (!d) { d = 1; r(); } }; v.addEventListener('seeked', f, { once: true }); setTimeout(f, 5000); v.currentTime = t; });
  K.noAd = async () => { for (let i = 0; i < 200 && p.classList.contains('ad-showing'); i++) { v.play(); await new Promise(r => setTimeout(r, 1000)); } };
  K.grab = async (t0, n) => {
    const F = [];
    for (let i = 0; i < n; i++) {
      await K.noAd(); if (!v.paused) v.pause();
      await K.seek((Math.round(t0 * 60) + i + .5) / 60);
      q.drawImage(v, K.x0, K.y0, W, H, 0, 0, W, H);
      F.push(q.getImageData(0, 0, W, H).data);
    }
    return F;
  };
  K.kinds = {
    b: (r, g, b) => b > 150 && b - r > 60 && b >= g,
    r: (r, g, b) => r > 165 && r - g > 75 && r - b > -10,
    v: (r, g, b) => r > 120 && b > 150 && b - g > 50 && r - g > 20 && b > r + 5,
  };
  K.rad = { b: 5, r: 5, v: 5 };
  K.detect = (d, kd) => {
    const f = K.kinds[kd], n = W * H, m = new Float32Array(n), R = K.rad[kd];
    const col = new Uint8Array(n), wh = new Uint8Array(n);
    for (let i = 0, j = 0; i < n; i++, j += 4) { const r = d[j], g = d[j + 1], b = d[j + 2]; if (f(r, g, b)) col[i] = 1; else if (r > 190 && g > 175 && b > 190) wh[i] = 1; }
    const I = new Int32Array((W + 1) * (H + 1));
    for (let y = 0; y < H; y++) { let s = 0; for (let x = 0; x < W; x++) { s += col[y * W + x]; I[(y + 1) * (W + 1) + x + 1] = I[y * (W + 1) + x + 1] + s; } }
    const box = (J, x, y, r) => { const a = Math.max(0, x - r), b = Math.max(0, y - r), c = Math.min(W, x + r + 1), e = Math.min(H, y + r + 1), w = W + 1; return J[e * w + c] - J[b * w + c] - J[e * w + a] + J[b * w + a]; };
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const i = y * W + x; if (col[i]) m[i] = 1; else if (wh[i] && box(I, x, y, 6) > 45) m[i] = 1.3; }
    const M = new Float32Array((W + 1) * (H + 1));
    for (let y = 0; y < H; y++) { let s = 0; for (let x = 0; x < W; x++) { s += m[y * W + x]; M[(y + 1) * (W + 1) + x + 1] = M[y * (W + 1) + x + 1] + s; } }
    const A = new Float32Array(n), ar = (2 * R + 1) ** 2;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) A[y * W + x] = (box(M, x, y, R) + box(M, x, y, 3) * ar / 49) / (2 * ar);
    const out = [], Q = 6;
    for (let y = 46; y < H - 36; y++) for (let x = 4; x < W - 4; x++) {
      const i = y * W + x, a = A[i]; if (a < .42) continue;
      let ok = 1;
      for (let j = -Q; j <= Q && ok; j++) for (let k = -Q; k <= Q; k++) { if (!j && !k) continue; const X = x + k, Y = y + j; if (X < 0 || X >= W || Y < 0 || Y >= H) continue; const c = A[Y * W + X]; if (c > a || (c === a && (j < 0 || (j === 0 && k < 0)))) { ok = 0; break; } }
      if (!ok) continue;
      let sx = 0, sy = 0, s = 0; for (let j = -5; j <= 5; j++) for (let k = -5; k <= 5; k++) { const X = x + k, Y = y + j; if (X < 0 || X >= W || Y < 0 || Y >= H) continue; const w = Math.max(0, A[Y * W + X] - .25) ** 2; sx += w * X; sy += w * Y; s += w; }
      out.push([sx / s, sy / s, a]);
    }
    return out;
  };
  K.diff = (a, b) => { let s = 0, n = 0; for (let j = W * 60 * 4; j < W * 660 * 4; j += 52) { s += Math.abs(a[j] - b[j]) + Math.abs(a[j + 2] - b[j + 2]); n++; } return s / n; };
  K.track = (F, kd) => {
    const D = [K.detect(F[0], kd)], keep = [0]; K.dd = [];
    for (let i = 1; i < F.length; i++) { const z = K.diff(F[i], F[keep[keep.length - 1]]); K.dd.push(+z.toFixed(1)); if (z < K.still) continue; keep.push(i); D.push(K.detect(F[i], kd)); }
    const n = D.length, tr = [], used = D.map(d => new Uint8Array(d.length)); if (n < 6) return { tr, n, seen: D[0].length };
    const near = (f, x, y, r) => { let b = r * r, k = -1; const L = D[f]; for (let i = 0; i < L.length; i++) { const e = (L[i][0] - x) ** 2 + (L[i][1] - y) ** 2; if (e < b) { b = e; k = i; } } return k; };
    const cand = [];
    for (let i = 0; i < D[0].length; i++) {
      const [x, y] = D[0][i];
      for (let j = 0; j < D[1].length; j++) {
        const vx = D[1][j][0] - x, vy = D[1][j][1] - y, sp = Math.hypot(vx, vy); if (sp > 17 || sp < .6) continue;
        let ax = vx, ay = vy, px = D[1][j][0], py = D[1][j][1], er = 0, c = 1, miss = 0; const pts = [[0, x, y, i], [1, px, py, j]];
        for (let f = 2; f < n; f++) {
          const k = near(f, px + ax * (miss + 1), py + ay * (miss + 1), f < 4 ? 4.2 : 3.2);
          if (k < 0) { if (++miss > 1) break; continue; }
          const [X, Y] = D[f][k]; er += Math.hypot(X - px - ax * (miss + 1), Y - py - ay * (miss + 1)); pts.push([f, X, Y, k]); c++; miss = 0;
          const b = pts[Math.max(0, pts.length - 6)]; ax = (X - b[1]) / (f - b[0]); ay = (Y - b[2]) / (f - b[0]); px = X; py = Y;
        }
        if (c < Math.min(7, n - 2)) continue;
        cand.push({ s: c * 3 - er, c, er: er / c, pts });
      }
    }
    cand.sort((a, b) => b.s - a.s);
    for (const t of cand) {
      if (t.pts.filter(z => used[z[0]][z[3]]).length > 1) continue;
      for (const z of t.pts) used[z[0]][z[3]] = 1;
      const fit = (P, k) => { const m = P.length; let s = 0, u = 0, ss = 0, su = 0; for (const z of P) { s += z[0]; u += z[k]; ss += z[0] * z[0]; su += z[0] * z[k]; } const b = (m * su - s * u) / (m * ss - s * s); return [(u - b * s) / m, b]; };
      const X = fit(t.pts, 1), Y = fit(t.pts, 2); let res = 0; for (const z of t.pts) res += Math.hypot(z[1] - X[0] - X[1] * z[0], z[2] - Y[0] - Y[1] * z[0]); res /= t.pts.length;
      const h = t.pts.length >> 1, A = t.pts.slice(0, h + 1), B = t.pts.slice(h), va = Math.hypot(fit(A, 1)[1], fit(A, 2)[1]), vb = Math.hypot(fit(B, 1)[1], fit(B, 2)[1]);
      const sp = Math.hypot(X[1], Y[1]); if (res > 1.6) continue;
      tr.push({ x: +(X[0] / S).toFixed(1), y: +(Y[0] / S).toFixed(1), a: +(Math.atan2(Y[1], X[1]) * 180 / Math.PI).toFixed(1), v: +(sp / S).toFixed(2), g: +((vb - va) / S / (t.pts[t.pts.length - 1][0] / 2)).toFixed(3) });
    }
    return { tr, n, of: F.length, seen: D[0].length };
  };
  K.still = 1.1;
  let c = document.getElementById('KK'); if (!c) { c = document.createElement('canvas'); c.id = 'KK'; c.style.cssText = 'position:fixed;left:0;top:0;z-index:2147483647;background:#000'; document.body.appendChild(c); } K.c = c;
  K.draw = (d, T, x = 0, w = 480, first = 1) => {
    if (first) { c.width = 960; c.height = 640; }
    q.putImageData(new ImageData(new Uint8ClampedArray(d), W, H), 0, 0); const g = c.getContext('2d'), k = w / 240; g.drawImage(buf, x, 0, w, w * 4 / 3);
    for (const [kd, L] of Object.entries(T)) { g.strokeStyle = { b: '#ff0', r: '#0f0', v: '#fff' }[kd]; g.lineWidth = 2; for (const t of L) { g.beginPath(); g.moveTo(x + t.x * k, t.y * k); g.lineTo(x + (t.x + Math.cos(t.a * Math.PI / 180) * t.v * 8) * k, (t.y + Math.sin(t.a * Math.PI / 180) * t.v * 8) * k); g.stroke(); g.beginPath(); g.arc(x + t.x * k, t.y * k, 7, 0, 7); g.stroke(); } }
  };
  K.rec = async (name, t, kds, n = 14) => { const F = await K.grab(t, n), o = { t }; for (const k of kds) { const r = K.track(F, k); o[k] = r.tr; o.n = r.n; o['s' + k] = r.seen; } (K.REC[name] = K.REC[name] || []).push(o); K.last = F; return o; };
  return 'ok';
})();
(() => { const W=540,H=720,K=window.K;
K.kinds={ b:(r,g,b)=>b>150&&b-r>50&&b>=g-4, r:(r,g,b)=>r>160&&r-g>60&&r-b>-12, v:(r,g,b)=>r>115&&b>150&&b-g>45&&r-g>15&&b>r+5 };
K.minR=3; K.maxR=21;
K.detect=(d,kd)=>{ const f=K.kinds[kd],n=W*H,col=new Uint8Array(n),wh=new Uint8Array(n);
 for(let i=0,j=0;i<n;i++,j+=4){const r=d[j],g=d[j+1],b=d[j+2];if(f(r,g,b))col[i]=1;else if(r>165&&g>150&&b>165)wh[i]=1}
 const mk=s=>{const I=new Float32Array((W+1)*(H+1));for(let y=0;y<H;y++){let t=0;for(let x=0;x<W;x++){t+=s[y*W+x];I[(y+1)*(W+1)+x+1]=I[y*(W+1)+x+1]+t}}return I};
 const box=(J,x,y,r)=>{const a=Math.max(0,x-r),b=Math.max(0,y-r),c=Math.min(W,x+r+1),e=Math.min(H,y+r+1),w=W+1;return J[e*w+c]-J[b*w+c]-J[e*w+a]+J[b*w+a]};
 const I=mk(col);for(let y=0;y<H;y++)for(let x=0;x<W;x++){const i=y*W+x;if(wh[i]&&box(I,x,y,7)>55)col[i]=2}
 const D=new Float32Array(n);for(let i=0;i<n;i++)D[i]=col[i]?1e3:0;
 for(let y=1;y<H-1;y++)for(let x=1;x<W-1;x++){const i=y*W+x;if(D[i])D[i]=Math.min(D[i],D[i-1]+1,D[i-W]+1,D[i-W-1]+1.41,D[i-W+1]+1.41)}
 for(let y=H-2;y>0;y--)for(let x=W-2;x>0;x--){const i=y*W+x;if(D[i])D[i]=Math.min(D[i],D[i+1]+1,D[i+W]+1,D[i+W+1]+1.41,D[i+W-1]+1.41)}
 const J=mk(D),A=new Float32Array(n);for(let y=44;y<H-34;y++)for(let x=0;x<W;x++){const i=y*W+x;if(D[i])A[i]=box(J,x,y,2)/25}
 const out=[];for(let y=46;y<H-36;y++)for(let x=4;x<W-4;x++){const i=y*W+x,a=A[i];if(a<K.minR*.75||a>K.maxR)continue;const Q=Math.max(4,Math.min(16,Math.round(a*1.15)));let ok=1;
  for(let j=-Q;j<=Q&&ok;j++)for(let k=-Q;k<=Q;k++){if((!j&&!k)||j*j+k*k>Q*Q)continue;const X=x+k,Y=y+j;if(X<0||X>=W||Y<0||Y>=H)continue;const c=A[Y*W+X];if(c>a||(c===a&&(j<0||(j===0&&k<0)))){ok=0;break}}
  if(!ok)continue;let sx=0,sy=0,s=0;const q=Math.max(4,Math.round(a*.7));for(let j=-q;j<=q;j++)for(let k=-q;k<=q;k++){const X=x+k,Y=y+j;if(X<0||X>=W||Y<0||Y>=H)continue;const w=Math.max(0,A[Y*W+X]-a*.35)**2;sx+=w*X;sy+=w*Y;s+=w}out.push([sx/s,sy/s,a])}
 return out}; return 1 })();
(() => { const K=window.K,W=540,H=720,S=2.25;
K.moving=F=>{const z=[];for(let i=1;i<F.length;i++)z.push(K.diff(F[i],F[i-1]));const m=z.slice().sort((a,b)=>a-b)[z.length>>1],th=Math.max(1.1,m*.4);K.dd=z.map(x=>+x.toFixed(0));const keep=[0];z.forEach((q,i)=>{if(q>=th)keep.push(i+1)});return keep};
K.track=(F,kd)=>{const keep=F.keep||(F.keep=K.moving(F)),D=keep.map(i=>K.detect(F[i],kd)),n=D.length,tr=[],used=D.map(d=>new Uint8Array(d.length));if(n<6)return{tr,n,seen:D[0].length};
 const near=(f,x,y,r)=>{let b=r*r,k=-1;const L=D[f];for(let i=0;i<L.length;i++){const e=(L[i][0]-x)**2+(L[i][1]-y)**2;if(e<b){b=e;k=i}}return k};
 const cand=[];for(const f0 of [0,2])for(let i=0;i<D[f0].length;i++){const [x,y]=D[f0][i];for(let j=0;j<D[f0+1].length;j++){const vx=D[f0+1][j][0]-x,vy=D[f0+1][j][1]-y,sp=Math.hypot(vx,vy);if(sp>17||sp<.5)continue;let ax=vx,ay=vy,px=D[f0+1][j][0],py=D[f0+1][j][1],er=0,c=2,miss=0;const pts=[[f0,x,y,i],[f0+1,px,py,j]];
  for(let f=f0+2;f<n;f++){const m=miss+1,k=near(f,px+ax*m,py+ay*m,c<4?4.5:3.4+miss);if(k<0){if(++miss>2)break;continue}const X=D[f][k][0],Y=D[f][k][1];er+=Math.hypot(X-px-ax*m,Y-py-ay*m);pts.push([f,X,Y,k]);c++;miss=0;const b=pts[Math.max(0,pts.length-6)];ax=(X-b[1])/(f-b[0]);ay=(Y-b[2])/(f-b[0]);px=X;py=Y}
  if(c<Math.min(6,n-3))continue;cand.push({s:c*3-er,pts})}}
 cand.sort((a,b)=>b.s-a.s);
 for(const t of cand){if(t.pts.filter(z=>used[z[0]][z[3]]).length>1)continue;for(const z of t.pts)used[z[0]][z[3]]=1;
  const fit=(P,k)=>{const m=P.length;let s=0,u=0,ss=0,su=0;for(const z of P){s+=z[0];u+=z[k];ss+=z[0]*z[0];su+=z[0]*z[k]}const b=(m*su-s*u)/(m*ss-s*s);return[(u-b*s)/m,b]};
  const X=fit(t.pts,1),Y=fit(t.pts,2);let res=0;for(const z of t.pts)res+=Math.hypot(z[1]-X[0]-X[1]*z[0],z[2]-Y[0]-Y[1]*z[0]);res/=t.pts.length;if(res>1.5)continue;
  const h=t.pts.length>>1,A=t.pts.slice(0,h+1),B=t.pts.slice(h),va=Math.hypot(fit(A,1)[1],fit(A,2)[1]),vb=Math.hypot(fit(B,1)[1],fit(B,2)[1]),sp=Math.hypot(X[1],Y[1]),z=t.pts;
  tr.push({x:+(X[0]/S).toFixed(1),y:+(Y[0]/S).toFixed(1),a:+(Math.atan2(Y[1],X[1])*180/Math.PI).toFixed(1),v:+(sp/S).toFixed(2),g:+((vb-va)/S/((z[z.length-1][0]-z[0][0])/2)).toFixed(3),r:+(D[z[0][0]][z[0][3]][2]/S).toFixed(1)})}
 return{tr,n,of:F.length,seen:D[0].length}};
return 1})();
(() => { const K=window.K,S=2.25;
K.trackD=(D,kd)=>{const n=D.length,tr=[],used=D.map(d=>new Uint8Array(d.length));
 const near=(f,x,y,r)=>{let b=r*r,k=-1;const L=D[f];for(let i=0;i<L.length;i++){const e=(L[i][0]-x)**2+(L[i][1]-y)**2;if(e<b){b=e;k=i}}return k};
 const cand=[];for(const f0 of [0,1,3])for(let i=0;i<D[f0].length;i++){const [x,y]=D[f0][i];for(let j=0;j<D[f0+1].length;j++){const vx=D[f0+1][j][0]-x,vy=D[f0+1][j][1]-y,sp=Math.hypot(vx,vy);if(sp>18||sp<.5)continue;let ax=vx,ay=vy,px=D[f0+1][j][0],py=D[f0+1][j][1],er=0,c=2,miss=0;const pts=[[f0,x,y,i],[f0+1,px,py,j]];
  for(let f=f0+2;f<n;f++){const m=miss+1,k=near(f,px+ax*m,py+ay*m,c<4?5:4+miss);if(k<0){if(++miss>2)break;continue}const X=D[f][k][0],Y=D[f][k][1];er+=Math.hypot(X-px-ax*m,Y-py-ay*m);pts.push([f,X,Y,k]);c++;miss=0;const b=pts[Math.max(0,pts.length-7)];ax=(X-b[1])/(f-b[0]);ay=(Y-b[2])/(f-b[0]);px=X;py=Y}
  if(c<Math.min(7,n-5))continue;cand.push({s:c*3-er*1.2,pts})}}
 cand.sort((a,b)=>b.s-a.s);
 for(const t of cand){if(t.pts.filter(z=>used[z[0]][z[3]]).length>2)continue;
  const fit=(P,k)=>{const m=P.length;let s=0,u=0,ss=0,su=0;for(const z of P){s+=z[0];u+=z[k];ss+=z[0]*z[0];su+=z[0]*z[k]}const b=(m*su-s*u)/(m*ss-s*s);return[(u-b*s)/m,b]};
  const X=fit(t.pts,1),Y=fit(t.pts,2);let res=0;for(const z of t.pts)res+=Math.hypot(z[1]-X[0]-X[1]*z[0],z[2]-Y[0]-Y[1]*z[0]);res/=t.pts.length;if(res>1.9)continue;
  for(const z of t.pts)used[z[0]][z[3]]=1;
  const h=t.pts.length>>1,A=t.pts.slice(0,h+1),B=t.pts.slice(h),va=Math.hypot(fit(A,1)[1],fit(A,2)[1]),vb=Math.hypot(fit(B,1)[1],fit(B,2)[1]),sp=Math.hypot(X[1],Y[1]),z=t.pts;
  tr.push({x:+(X[0]/S).toFixed(1),y:+(Y[0]/S).toFixed(1),a:+(Math.atan2(Y[1],X[1])*180/Math.PI).toFixed(1),v:+(sp/S).toFixed(2),g:+((vb-va)/S/((z[z.length-1][0]-z[0][0])/2)).toFixed(3),r:+(D[z[0][0]][z[0][3]][2]/S).toFixed(1)})}
 return tr};
K.track=(F,kd)=>{const keep=F.keep||(F.keep=K.moving(F)),D=keep.map(i=>K.detect(F[i],kd));return{tr:D.length<8?[]:K.trackD(D,kd),n:D.length,of:F.length,seen:D[0].length}};
// 1場面を len 秒ぶん続けて測る。動いたコマだけを数え、12コマおきに14コマの窓で追う
K.clip=async(name,t0,len,kds)=>{const N=Math.round(len*60),z=[],D={};for(const k of kds)D[k]=[];let prev=null;const all=[];
 for(let i=0;i<N;i+=30){const m=Math.min(30,N-i),F=await K.grab(t0+i/60,m);for(const f of F){if(prev)z.push(K.diff(f,prev));prev=f;for(const k of kds)all.push([k,K.detect(f,k)])}}
 const per=kds.length,md=z.slice().sort((a,b)=>a-b)[z.length>>1],keep=[0];
 for(let i=0;i<z.length;i++){const L=z.slice(Math.max(0,i-12),i+13).sort((a,b)=>a-b),th=Math.max(1,.4*L[L.length*.6|0]);if(z[i]>=th)keep.push(i+1)}
 const o={t:t0,len,mv:keep.length+'/'+N,w:[]};
 for(let s=0;s+14<=keep.length;s+=12){const w={f:s};for(let q=0;q<per;q++){const DD=keep.slice(s,s+14).map(i=>all[i*per+q][1]);w[kds[q]]=K.trackD(DD,kds[q]).map(t=>[t.x,t.y,t.a,t.v,t.g,t.r]);w['s'+kds[q]]=DD[0].length}o.w.push(w)}
 (K.REC[name]=K.REC[name]||[]).push(o);return o};
K.jobs=async(L)=>{K.done=0;K.todo=L.length;K.err=[];for(const j of L){try{await K.clip(...j)}catch(e){K.err.push(j[0]+' '+e)}K.done++;await new Promise(r=>setTimeout(r,20))}};
K.rows=async(L,n,dt,w)=>{const c=K.c,h=w*4/3|0;c.width=n*w;c.height=L.length*h;const g=c.getContext('2d');for(let r=0;r<L.length;r++)for(let i=0;i<n;i++){const t=L[r]+i*dt;await K.noAd();K.v.pause();await K.seek(t);g.drawImage(K.v,K.x0,0,540,720,i*w,r*h,w-1,h-1);g.fillStyle='#ff0';g.font='11px sans-serif';g.fillText(t.toFixed(2),i*w+2,r*h+11)}return [c.width,c.height]};
return 1})();
