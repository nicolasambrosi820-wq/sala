import * as E from '../src/engine.js'; import * as A from '../src/audio.js';
const mk=(poly,h,al,c={})=>({poly,ceiling:{type:'flat',h,hLow:h,dir:'x',...c},alpha:{walls:poly.map(()=>al),floor:al,ceiling:al},furniture:[]});
const rect=(a,b)=>[[0,0],[a,0],[a,b],[0,b]];
const at=(r,o)=>{const v=[];for(let f=0;f<E.NF;f++)v.push(A.dB(Math.hypot(r.re[o*E.NF+f],r.im[o*E.NF+f])));return v};
// 1. campo libero: stanza grande tutta assorbente, a 1 m e 2 m
{const g=E.buildGrid(mk(rect(9,9),9,.999)),s=g.near(4.5,4.5,4.5),p=g.near(5.5,4.5,4.5),q=g.near(6.5,4.5,4.5),r=E.run(g,s,[p,q],.4);const a=at(r,0),b=at(r,1),i=E.FREQS.findIndex(f=>f>60);
 const P=m=>m; console.log('campo libero dx',g.dx.toFixed(3),'1m',a[i].toFixed(2),a[i+20].toFixed(2),'2m',b[i].toFixed(2),b[i+20].toFixed(2),'(atteso 0 e -6 circa)')}
// 2. modi stanza 4x3x3: picchi in angolo
{const t=Date.now(),g=E.buildGrid(mk(rect(4,3),3,.03)),r=E.run(g,g.near(.05,.05,.05),[g.near(3.95,2.95,2.95)],3),d=at(r,0),pk=[];for(let i=1;i<E.NF-1;i++)if(d[i]>d[i-1]&&d[i]>d[i+1])pk.push(E.FREQS[i].toFixed(1));
 const m=[];for(let a=0;a<4;a++)for(let b=0;b<4;b++)for(let c=0;c<4;c++){const f=171.5*Math.hypot(a/4,b/3,c/3);if(f&&f<130)m.push(f)}
 console.log('celle',g.M,'dx',g.dx.toFixed(3),'ms',Date.now()-t);console.log('picchi ',pk.slice(0,9).join(' '));console.log('teoria ',[...new Set(m.sort((a,b)=>a-b).map(x=>x.toFixed(1)))].join(' '))}
// 2b confronto curva con somma modale (assorbimento uniforme basso)
{const al=.06,R=mk(rect(4.3,3.1),2.6,al),S=[.5,.6,.3],L=[3,1.7,1.2],g=E.buildGrid(R),r=E.run(g,g.near(...S),[g.near(...L)]),d=at(r,0),be=E.admittance(al),D=[4.3,3.1,2.6],V=D[0]*D[1]*D[2],Sf=[D[1]*D[2],D[0]*D[2],D[0]*D[1]];let er=0,n=0;const pos=(m)=>{const q=[];return q};
 for(let i=0;i<E.NF;i++){const f=E.FREQS[i],w=2*Math.PI*f,k=w/343;let re=0,im=0;for(let a=0;a<14;a++)for(let b=0;b<11;b++)for(let c=0;c<9;c++){const N=[a,b,c],kn=N.map((v,j)=>v*Math.PI/D[j]),psi=p=>N.reduce((x,v,j)=>x*Math.cos(kn[j]*p[j]),1),e=N.reduce((x,v)=>x*(v?2:1),1);const kk=kn[0]**2+kn[1]**2+kn[2]**2,dm=k*be*Sf.reduce((x,s,j)=>x+s*2*(N[j]?2:1),0)/V;const x=e*psi(S)*psi(L)/V,X=kk-k*k,q=X*X+dm*dm;re+=x*X/q;im-=x*dm/q}
 const an=A.dB(4*Math.PI*Math.hypot(re,im));if(f>20&&f<150){er+=Math.abs(an-d[i]);n++;if(i%12==0)console.log(f.toFixed(0),'Hz teoria',an.toFixed(1),'motore',d[i].toFixed(1))}}console.log('scarto medio dB',(er/n).toFixed(2))}
// 3. reciprocità
{const R=mk([[0,0],[4,0],[4,1.8],[2.5,1.8],[2.5,3.5],[0,3.5]],2.7,.08,{type:'slope',hLow:1.8}),g=E.buildGrid(R),a=g.near(.5,.5,.3),b=g.near(1.5,3,1.2),x=at(E.run(g,a,[b]),0),y=at(E.run(g,b,[a]),0);console.log('L+mansarda, reciprocità max dB',Math.max(...x.map((v,i)=>Math.abs(v-y[i]))).toFixed(3),'stabile',x.every(isFinite),'vol',g.vol.toFixed(1))}
{const t=Date.now(),s=E.solve(mk(rect(4,3),3,.05),[2,1.5,1.1],.2,.9);console.log('calcolo completo ms',Date.now()-t,'punti',s.re.length/E.NF)}
// 4. crossover: rete reale contro filtro ideale
for(const t of['bw1','lr2','bw3','lr4'])for(const k of['lp','hp']){let e=0;for(let f=200;f<20000;f*=1.1)e=Math.max(e,Math.abs(A.dB(A.abs(A.ladder(A.parts(t,k,2500,8),k,8,f)))-A.dB(A.abs(A.filt(t,k,2500,f)))));console.log(t,k,'scarto max dB',e.toFixed(2),A.parts(t,k,2500,8).map(p=>p.n+p.v.toFixed(2)).join(' '))}
// 5. cassa
const d={fs:22,qts:.38,qes:.39,vas:125.2,re:4.29,sd:506.7,xmax:13,pe:400};
console.log('LAB12 55 l chiusa: Qtc',(.38*Math.sqrt(1+125.2/55)).toFixed(2),'f3',A.f3(d,{type:'closed'},55),'escursione 400W 20Hz',A.excursion(d,{type:'closed'},55,400,20).toFixed(1),'mm; tubo 100l 22Hz 10cm',A.portLength(100,22,10).toFixed(1));
// 6. misura: filtro noto (campana +8 a 55) su sweep con rumore, ritardo
{const fs=48000,x=A.sweep(fs,5),n=x.length+fs,y=new Float32Array(n);const A0=10**(8/40),w=2*Math.PI*55/fs,al=Math.sin(w)/6,b=[1+al*A0,-2*Math.cos(w),1-al*A0],a=[1+al/A0,-2*Math.cos(w),1-al/A0];let x1=0,x2=0,y1=0,y2=0;for(let i=0;i<x.length;i++){const v=(b[0]*x[i]+b[1]*x1+b[2]*x2-a[1]*y1-a[2]*y2)/a[0];x2=x1;x1=x[i];y2=y1;y1=v;y[i+9000]=.3*v}for(let i=0;i<n;i++)y[i]+=.002*(Math.random()-.5);const t=Date.now(),r=A.analyse(y,x,fs),g=f=>r.db[A.MF.reduce((p,q,i)=>Math.abs(q-f)<Math.abs(A.MF[p]-f)?i:p,0)];console.log('misura: 55Hz rispetto a 1k',(g(55)-g(1000)).toFixed(1),'(atteso 8) 25Hz',(g(25)-g(1000)).toFixed(1),'10k',(g(10000)-g(1000)).toFixed(1),'ms',Date.now()-t);console.log('EQ',JSON.stringify(A.autoEQ(A.MF,r.db)))}
