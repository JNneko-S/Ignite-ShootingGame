// 記録した弾から、砲口・撃った時刻・角度を求めて図にする(動画とプレビューの両方で使う)
// K.big = 撃った時刻×角度の大きな図、K.prof = 時間ごとの弾数、K.sum = 速さと角度のまとめ、K.fit = 輪の中心と間隔
(() => { const K=window.K,R=Math.PI/180,med=a=>{a=a.slice().sort((x,y)=>x-y);return a.length?a[a.length>>1]:NaN},qt=(a,p)=>{a=a.slice().sort((x,y)=>x-y);return a[Math.min(a.length-1,Math.floor(a.length*p))]},adiff=(a,b)=>((a-b+540)%360)-180;
K.unpan=(clip,kinds,force)=>{const pan=[0],off=[0],W=clip.w.map(w=>kinds.flatMap(k=>(w[k]||[]).filter(t=>t[3]>.5)));
 for(let i=1;i<W.length;i++){let best=[0,0,[]];for(let d=-40;d<=40;d+=1.5){const dv=[];let s=0;for(const t of W[i-1]){const X=t[0]+Math.cos(t[2]*R)*t[3]*12+d,Y=t[1]+Math.sin(t[2]*R)*t[3]*12;let e=3.2,h=null;for(const u of W[i]){const z=Math.hypot(u[0]-X,u[1]-Y);if(z<e&&Math.abs(u[3]*Math.sin(u[2]*R)-t[3]*Math.sin(t[2]*R))<.35){e=z;h=u}}if(h){s+=1-e/6;dv.push(Math.cos(h[2]*R)*h[3]-Math.cos(t[2]*R)*t[3])}}s-=Math.abs(d)*.02;if(s>best[0])best=[s,d,dv]}pan.push(pan[i-1]+(best[2].length>3?med(best[2]):0))}
 let m=0,c=-1;if(force!==undefined)m=pan[force];else for(const p of pan){const k=pan.filter(z=>Math.abs(z-p)<.12).length;if(k>c){c=k;m=p}}
 const P=pan.map(p=>Math.abs(p-m)<.06?0:p-m);for(let i=1;i<P.length;i++)off.push(off[i-1]+6*(P[i-1]+P[i]));
 return clip.w.map((w,i)=>{const o={f:w.f,pan:P[i]};for(const k of kinds)o[k]=(w[k]||[]).map(([x,y,a,v,g,r])=>{const vx=Math.cos(a*R)*v-P[i],vy=Math.sin(a*R)*v;return[x-off[i],y,Math.atan2(vy,vx)/R,Math.hypot(vx,vy),g,r]});return o})};
K.link=(ws,kd)=>{const B=[];for(const w of ws)for(const [x,y,a,v,g,r] of w[kd]||[]){if(v<.3)continue;let hit=null,best=5.5;for(const b of B){const l=b.p[b.p.length-1],d=w.f-l.f;if(d<=0||d>26)continue;const X=l.x+Math.cos(l.a*R)*l.v*d,Y=l.y+Math.sin(l.a*R)*l.v*d,e=Math.hypot(X-x,Y-y);if(e<best&&Math.abs(adiff(a,l.a))<16){best=e;hit=b}}const pt={f:w.f,x,y,a,v,g,r};if(hit)hit.p.push(pt);else B.push({p:[pt]})}
 for(const b of B){const p=b.p[0];Object.assign(b,{f:p.f,x:p.x,y:p.y,a:med(b.p.map(z=>z.a)),a0:p.a,v:med(b.p.map(z=>z.v)),v0:p.v,v1:b.p[b.p.length-1].v,r:med(b.p.map(z=>z.r)),n:b.p.length})}return B.filter(b=>!(b.a<-60&&b.a>-120&&b.v>5)&&(b.n>1||b.v>.6))};
K.orig=(B,max=4,reach=150)=>{let rest=B.slice();const out=[];const sc=(L,x,y)=>{let s=0;for(const t of L){const rx=t.x-x,ry=t.y-y,c=Math.cos(t.a0*R),d=Math.sin(t.a0*R),al=rx*c+ry*d;if(al<0||al>reach)continue;const e=Math.abs(rx*d-ry*c),tol=2+al*.025;if(e<tol)s+=(1-e/tol)*(1-al/400)}return s};
 while(out.length<max&&rest.length>7){let bs=0,o=null;for(let y=10;y<190;y+=4)for(let x=-10;x<=250;x+=4){const s=sc(rest,x,y);if(s>bs){bs=s;o=[x,y]}}if(!o)break;for(const st of [2,1,.5]){const c0=o;for(let j=-2;j<=2;j++)for(let i=-2;i<=2;i++){const s=sc(rest,c0[0]+i*st,c0[1]+j*st);if(s>bs){bs=s;o=[c0[0]+i*st,c0[1]+j*st]}}}
  const inl=[],no=[];for(const t of rest){const rx=t.x-o[0],ry=t.y-o[1],c=Math.cos(t.a0*R),d=Math.sin(t.a0*R),al=rx*c+ry*d,e=Math.abs(rx*d-ry*c);if(al>-4&&e<3+al*.03){t.al=al;inl.push(t)}else no.push(t)}if(inl.length<6)break;out.push({o,inl});rest=no}return{out,rest}};
K.rep=(name,o={})=>{let s='';(K.REC[name]||[]).forEach((c,i)=>{if(o.i!==undefined&&o.i!==i)return;const ks=['b','r','v','p','o'].filter(k=>c.w.length&&k in c.w[0]),ws=K.unpan(c,ks,o.force);s+='\n■'+name+'#'+(i+1)+' t'+c.t+' '+c.mv+' 横'+ws.map(w=>w.pan.toFixed(1).replace('0.0','0')).join(' ')+'\n';
 for(const kd of ks){const B=K.link(ws,kd);if(B.length<4)continue;const on=c.w.map(w=>(w[kd]||[]).filter(t=>t[3]>.3).length),v=B.map(b=>b.v),g=B.filter(b=>b.n>2).map(b=>(b.v1-b.v0)/((b.n-1)*12));
  s+=' '+kd+' '+B.length+'発 画面'+med(on)+'/'+Math.max(...on)+' 速'+[.1,.3,.5,.7,.9].map(p=>qt(v,p).toFixed(2)).join('/')+' 加'+(g.length?med(g).toFixed(3):'-')+' 半'+med(B.map(b=>b.r)).toFixed(1)+'\n';
  const {out,rest}=K.orig(B,o.max||3,o.reach||150);for(const {o:p,inl} of out){const L=inl.map(t=>({t:t.f-t.al/t.v0,a:t.a0,v:t.v0,w:t.v1})).sort((a,b)=>a.t-b.t),V=[];for(const e of L){const l=V[V.length-1];if(l&&e.t-l[l.length-1].t<(o.gap||2))l.push(e);else V.push([e])}
   s+='  ('+p.map(z=>Math.round(z)).join(',')+') '+inl.length+'発: '+V.slice(0,o.n||12).map(x=>'@'+Math.round(med(x.map(e=>e.t)))+' v'+med(x.map(e=>e.v)).toFixed(1)+'['+x.map(e=>Math.round(e.a)).sort((a,b)=>a-b).join(' ')+']').join(' ')+'\n'}s+='  他'+rest.length+'\n'}});return s};
K.save=()=>{try{localStorage.setItem('KREC_'+location.search.slice(3),JSON.stringify(K.REC));return 1}catch(e){return String(e)}};return 1})();
(() => { const K=window.K,med=a=>{a=a.slice().sort((x,y)=>x-y);return a.length?a[a.length>>1]:NaN};
const COL=v=>'hsl('+Math.round(Math.max(0,300-v*50))+',90%,62%)';
// 1行 = 1場面。左: コマと軌道、右: 砲口ごとの「撃った時刻 × 角度」(下向き=90 が中央の線、色=速さ)
K.plot=async(L,h=220)=>{const c=K.c;c.width=840;c.height=L.length*h;const g=c.getContext('2d');g.fillStyle='#111';g.fillRect(0,0,840,c.height);
 for(let r=0;r<L.length;r++){const [name,i,o={}]=L[r],cl=(K.REC[name]||[])[i];if(!cl)continue;const Y=r*h,w=h*.75;const ks=(o.k||['b','r','v','p','o']).filter(k=>cl.w.length&&k in cl.w[0]),ws=K.unpan(cl,ks,o.force);
  const fr=o.fr===undefined?Math.floor(cl.w.length/2):o.fr;if(K.v&&!K.busy){await K.seek(cl.t+cl.w[fr].f*(parseInt(cl.mv.split('/')[1])/parseInt(cl.mv))/60);g.drawImage(K.v,K.x0,0,540,720,0,Y,w,h)}
  g.fillStyle='#ff0';g.font='11px sans-serif';g.fillText(name+' #'+(i+1),2,Y+12);
  let X=w+4;const pw=(840-X)/(o.max?o.max:3)-4;const items=[];for(const kd of ks){const B=K.link(ws,kd);const {out,rest}=K.orig(B,o.max||3,o.reach||150);for(const z of out)items.push([kd,z.o,z.inl,B.length]);}
  items.sort((a,b)=>b[2].length-a[2].length);const N=ws[ws.length-1].f+14;
  for(const [kd,p,inl,tot] of items.slice(0,o.max||3)){g.fillStyle='#1c1c1c';g.fillRect(X,Y+14,pw,h-18);const tx=t=>X+(t+40)/(N+40)*pw,ay=a=>{let z=a;while(z<-90)z+=360;while(z>=270)z-=360;return Y+14+(270-z)/360*(h-18)};
   g.strokeStyle='#444';for(const a of [0,45,90,135,180]){g.lineWidth=a===90?1.5:.5;g.beginPath();g.moveTo(X,ay(a));g.lineTo(X+pw,ay(a));g.stroke()}for(let t=0;t<N;t+=20){g.lineWidth=.4;g.beginPath();g.moveTo(tx(t),Y+14);g.lineTo(tx(t),Y+h-4);g.stroke()}
   for(const t of inl){const e=t.f-t.al/t.v0;g.fillStyle=COL(t.v0);g.fillRect(tx(e)-1.5,ay(t.a0)-1.5,3,3)}
   const vs=inl.map(t=>t.v0).sort((a,b)=>a-b),q=z=>vs[Math.floor(z*(vs.length-1))].toFixed(1);g.fillStyle='#fff';g.fillText(kd+' ('+Math.round(p[0])+','+Math.round(p[1])+') '+inl.length+'/'+tot+' v'+q(.1)+' '+q(.5)+' '+q(.9)+' r'+med(inl.map(t=>t.r)).toFixed(1),X+2,Y+11);X+=pw+4}}
 return c.height};return 1})();
(() => { const K=window.K,COL=v=>'hsl('+Math.round(Math.max(0,300-v*50))+',95%,64%)';
// 大きい図。o.max=図の数 o.k=色 o.fr=コマの窓 o.t=[始,終] o.a=[下限,上限] o.force=横ずれの無い窓
K.big=async(L,h=298)=>{const c=K.c;c.width=844;c.height=L.length*h;const g=c.getContext('2d');g.fillStyle='#0b0b0b';g.fillRect(0,0,844,c.height);
 for(let r=0;r<L.length;r++){const [name,i,o={}]=L[r],cl=(K.REC[name]||[])[i];if(!cl)continue;const Y=r*h,w=h*.75|0;const ks=(o.k||['b','r','v','p','o']).filter(k=>cl.w.length&&k in cl.w[0]),ws=K.unpan(cl,ks,o.force);
  let fr=o.fr;if(fr===undefined){let m=-1;cl.w.forEach((z,j)=>{const n=ks.reduce((s,k)=>s+z[k].length,0);if(n>m){m=n;fr=j}})}
  if(K.v&&!K.busy){const [mv,al]=cl.mv.split('/').map(Number);await K.noAd();await K.seek(cl.t+cl.w[fr].f*al/mv/60);g.drawImage(K.v,K.x0,0,540,720,0,Y,w,h)}else if(K.simrow)K.simrow(g,cl,fr,Y,w,h);
  g.fillStyle='#ff0';g.font='12px sans-serif';g.fillText(name+' #'+(i+1)+' f'+cl.w[fr].f,2,Y+h-6);
  const items=[];for(const kd of ks){const B=K.link(ws,kd);for(const z of K.orig(B,o.og||4,o.reach||150).out)items.push([kd,z.o,z.inl,B.length])}items.sort((a,b)=>b[2].length-a[2].length);
  const m=o.max||2,pw=(844-w)/m-6,N=ws[ws.length-1].f+14,[T0,T1]=o.t||[-30,N],[A0,A1]=o.a||[-60,240];let X=w+22;
  for(const [kd,p,inl,tot] of items.slice(o.skip||0,(o.skip||0)+m)){const ww=pw-20,tx=t=>X+(t-T0)/(T1-T0)*ww,ay=a=>{let z=a;while(z<A0)z+=360;while(z>=A0+360)z-=360;return Y+16+(A1-z)/(A1-A0)*(h-34)};
   g.fillStyle='#171717';g.fillRect(X,Y+16,ww,h-34);g.font='9px sans-serif';for(let a=Math.ceil(A0/15)*15;a<=A1;a+=15){g.strokeStyle=a===90?'#888':a%45?'#2a2a2a':'#4a4a4a';g.lineWidth=1;g.beginPath();g.moveTo(X,ay(a));g.lineTo(X+ww,ay(a));g.stroke();if(a%30===0){g.fillStyle='#999';g.fillText(a,X-20,ay(a)+3)}}
   for(let t=Math.ceil(T0/10)*10;t<=T1;t+=10){g.strokeStyle=t%50?'#262626':'#4a4a4a';g.beginPath();g.moveTo(tx(t),Y+16);g.lineTo(tx(t),Y+h-18);g.stroke();if(t%(T1-T0>120?50:20)===0){g.fillStyle='#999';g.fillText(t,tx(t)-6,Y+h-8)}}
   for(const t of inl){const e=t.f-t.al/t.v0,y=ay(t.a0);if(e<T0||e>T1||y>Y+h-18||y<Y+16)continue;g.fillStyle=COL(t.v0);g.fillRect(tx(e)-2,y-2,4,4)}
   const vs=inl.map(t=>t.v0).sort((a,b)=>a-b),q=z=>vs[Math.floor(z*(vs.length-1))].toFixed(1);g.fillStyle='#fff';g.font='11px sans-serif';g.fillText(kd+' ('+Math.round(p[0])+','+Math.round(p[1])+') '+inl.length+'/'+tot+' v'+[.1,.3,.5,.7,.9].map(q).join(' '),X,Y+12);X+=pw+6}}
 return c.height};return 1})();
(() => { const K=window.K,med=a=>{a=a.slice().sort((x,y)=>x-y);return a.length?a[a.length>>1]:NaN};
// 同時に撃った弾の角度から、きざみ(度)を求める
K.step=A=>{A=[...new Set(A.map(a=>Math.round(a*2)/2))].sort((a,b)=>a-b);if(A.length<4)return '';let best=0,bs=0;for(let s=60;s>=3;s-=s*.004){let c=0,d=0;for(const a of A){c+=Math.cos(a*2*Math.PI/s);d+=Math.sin(a*2*Math.PI/s)}const q=Math.hypot(c,d)/A.length;if(q>best+.06){best=q;bs=s}}return best>.72?bs.toFixed(1)+'°('+best.toFixed(2)+')':'?'};
K.vol=(name,i,o={})=>{const cl=K.REC[name][i],ks=(o.k||['b','r','v','p','o']).filter(k=>cl.w.length&&k in cl.w[0]),ws=K.unpan(cl,ks,o.force);let s='■'+name+'#'+(i+1)+'\n';for(const kd of ks){const B=K.link(ws,kd);for(const {o:p,inl} of K.orig(B,o.og||3,o.reach||150).out){const L=inl.map(t=>({t:t.f-t.al/t.v0,a:t.a0,v:t.v0})).sort((a,b)=>a.t-b.t),V=[];for(const e of L){const l=V[V.length-1];if(l&&e.t-l[l.length-1].t<(o.gap||1.5))l.push(e);else V.push([e])}const Q=V.filter(x=>x.length>=(o.min||4));if(Q.length)s+=' '+kd+'('+p.map(Math.round)+') '+Q.slice(0,o.n||9).map(x=>'@'+Math.round(med(x.map(e=>e.t)))+' '+x.length+'発 v'+med(x.map(e=>e.v)).toFixed(2)+' '+K.step(x.map(e=>e.a))+(o.a?'['+x.map(e=>Math.round(e.a)).sort((a,b)=>a-b).join(' ')+']':'')).join(' / ')+'\n'}}return s};
return 1})();
(()=>{const K=window.K;K.prof=(name,i,kd,force)=>{const cl=K.REC[name][i],ks=['b','r','v','p','o'].filter(k=>k in cl.w[0]),B=K.link(K.unpan(cl,ks,force),kd),m=a=>{a=a.slice().sort((x,y)=>x-y);return a[a.length>>1].toFixed(2)};const bin={};for(const b of B)for(const p of b.p){const k=Math.floor(p.y/40)*40;(bin[k]=bin[k]||[]).push(p.v)}const ag={};for(const b of B)if(b.p.length>1){b.p.forEach((p,j)=>{(ag[j]=ag[j]||[]).push(p.v)})}return name+' '+kd+' 高さ別'+Object.entries(bin).map(([k,a])=>k+':'+m(a)+'x'+a.length).join(' ')+' | 追跡順'+Object.entries(ag).map(([k,a])=>m(a)).join('→')};return 1})();
(()=>{const K=window.K;const Q=(a,q)=>{if(!a.length)return 0;a=a.slice().sort((x,y)=>x-y);return a[Math.min(a.length-1,a.length*q|0)]};
// 1場面の数値表: 画面内の動いている弾の数(中央/最大)、速さ(10/50/90%)、角度の広がり(10/50/90%)、弾の半径
K.sum=(name,i=0)=>{const cl=K.REC[name][i],ks=['b','r','v','p','s','o'].filter(k=>cl.w.length&&k in cl.w[0]),W=K.unpan(cl,ks);let s=name+'#'+(i+1)+' t'+cl.t+' '+cl.mv+'/'+Math.round(cl.len*60)+'f';for(const kd of ks){const c=[],v=[],a=[],r=[];for(const w of W){const L=(w[kd]||[]).filter(b=>b[3]>.8&&b[3]<9&&!(b[2]>87&&b[2]<93&&b[3]>5.3&&b[3]<5.95&&K.skyBg));c.push(L.length);for(const b of L){v.push(b[3]);a.push(b[2]);r.push(b[5])}}if(Q(c,.99)<4)continue;s+=' | '+kd+' \u6570'+Q(c,.5)+'/'+Q(c,.99)+' v'+[.1,.5,.9].map(q=>(+Q(v,q)).toFixed(1)).join('-')+' \u89d2'+[.1,.5,.9].map(q=>Math.round(Q(a,q))).join(',')+' r'+(+Q(r,.5)).toFixed(1)}return s};K.sumAll=()=>Object.keys(K.REC).map(n=>K.REC[n].map((_,i)=>{try{return K.sum(n,i)}catch(e){return n+' '+e}}).join('\n')).join('\n');return 1})();

// ---- 1発ずつの軌跡から、動きの仕組みを調べる ----
// trk(名前, 色, 最低の点数) → [時刻, x, y, 向き, 速さ, 続いたコマ数, 終わりの x, y, 向き, 速さ] の一覧。向きは 0 = 右、90 = 下
window.trk = (name, kd, min = 3) => { const o = []; K.REC[name].forEach(cl => { const ks = ['b', 'r', 'v', 'p', 'o'].filter(k => k in cl.w[0]);
  K.link(K.unpan(cl, ks), kd).filter(b => b.p.length >= min).forEach(b => { const p = b.p[0], q = b.p[b.p.length - 1]; o.push([cl.t + p.f / 60, p.x, p.y, p.a, p.v, q.f - p.f, q.x, q.y, q.a, q.v]); }); }); return o; };
// 「止まってから加速する弾」の、止まった場所と時刻を逆算する(a = 加速、M = 砲口)。th = 砲口から見た角度、D = 距離、df = 曲がった角度
// ドゥームの発狂で、針が「親弾から落ちている」とわかったのは、これで D が一定の間隔で並んだため
window.stopInv = (name, kd, a = .054, M = [115, 50]) => trk(name, kd, 3).map(p => { const v = p[4], d = v * v / 2 / a, A = p[3] * Math.PI / 180, X = p[1] - Math.cos(A) * d, Y = p[2] - Math.sin(A) * d, th = Math.atan2(Y - M[1], X - M[0]) * 180 / Math.PI;
  return { t: p[0] - v / a / 60, X: X | 0, Y: Y | 0, th: Math.round(th), D: Math.round(Math.hypot(X - M[0], Y - M[1])), phi: Math.round(p[3]), df: Math.round(((p[3] - th) % 360 + 360) % 360) }; }).sort((x, y) => x.t - y.t);
