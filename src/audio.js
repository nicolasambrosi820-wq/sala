// Cassa, crossover, somma delle sorgenti, misura e correzione.
import { FREQS, NF } from './engine.js';
export const cx = (re, im = 0) => ({ re, im });
export const mul = (a, b) => cx(a.re * b.re - a.im * b.im, a.re * b.im + a.im * b.re);
export const add = (a, b) => cx(a.re + b.re, a.im + b.im);
export const div = (a, b) => { const d = b.re * b.re + b.im * b.im; return cx((a.re * b.re + a.im * b.im) / d, (a.im * b.re - a.re * b.im) / d); };
export const abs = a => Math.hypot(a.re, a.im);
export const dB = x => 20 * Math.log10(Math.max(x, 1e-9));
const poly = (c, w) => { let r = cx(0), p = cx(1); const s = cx(0, w); for (const k of c) { r = add(r, cx(p.re * k, p.im * k)); p = mul(p, s); } return r; };

// Volume interno in litri dalle misure esterne in cm
export const innerLitres = b => Math.max(0, (b.w - 2 * b.t) * (b.h - 2 * b.t) * (b.d - 2 * b.t) / 1000);

// Risposta di cassa chiusa o reflex (Small). Volume netto in litri.
export function boxTF(d, box, vb, f) {
  const w = 2 * Math.PI * f, ws = 2 * Math.PI * d.fs, a = d.vas / vb;
  if (box.type === 'closed') { const k = Math.sqrt(1 + a), wc = ws * k, q = d.qts * k; return div(cx(-w * w), poly([wc * wc, wc / q, 1], w)); }
  const wb = 2 * Math.PI * box.fb, ql = 7;
  const den = poly([ws * ws * wb * wb, ws * wb * wb / d.qts + ws * ws * wb / ql, ws * ws * (1 + a) + wb * wb + ws * wb / (d.qts * ql), ws / d.qts + wb / ql, 1], w);
  return div(cx(w ** 4), den);
}
// Escursione di picco in mm con una certa potenza (riferita a Re)
export function excursion(d, box, vb, watt, f) {
  const w = 2 * Math.PI * f, ws = 2 * Math.PI * d.fs, a = d.vas / vb, sd = d.sd / 1e4, cms = d.vas / 1000 / (1.18 * 343 * 343 * sd * sd), mms = 1 / (ws * ws * cms);
  const qes = d.qes || d.qts * 1.07, bl = Math.sqrt(ws * mms * d.re / qes), F = bl * Math.sqrt(2 * watt * d.re) / d.re;
  if (box.type === 'closed') { const k = Math.sqrt(1 + a), wc = ws * k; return 1000 * F / mms / abs(poly([wc * wc, wc / (d.qts * k), 1], w)); }
  const wb = 2 * Math.PI * box.fb, ql = 7;
  const den = poly([ws * ws * wb * wb, ws * wb * wb / d.qts + ws * ws * wb / ql, ws * ws * (1 + a) + wb * wb + ws * wb / (d.qts * ql), ws / d.qts + wb / ql, 1], w);
  return 1000 * F / mms * abs(div(poly([wb * wb, wb / ql, 1], w), den));
}
export function f3(d, box, vb) { let last = 300; for (let f = 300; f > 5; f -= .25) { if (dB(abs(boxTF(d, box, vb, f))) < -3) return last; last = f; } return 5; }
// Lunghezza del tubo reflex in cm (un'estremità flangiata)
export const portLength = (vb, fb, dia) => 23562.5 * dia * dia / (fb * fb * vb) - 0.732 * dia;
export function panels(b) {
  const h = b.h, w = b.w, d = b.d, t = b.t;
  return [['Fronte e retro', 2, w, h], ['Fianchi', 2, d - 2 * t, h], ['Sopra e sotto', 2, w - 2 * t, d - 2 * t]];
}

// Filtri: type bw1 lr2 bw3 lr4
export function filt(type, kind, fc, f) {
  const wc = 1, w = f / fc, s = cx(0, w), hi = kind === 'hp';
  const o1 = div(hi ? s : cx(1), cx(wc, w)), o2 = q => div(hi ? cx(-w * w) : cx(1), cx(1 - w * w, w / q));
  if (type === 'bw1') return o1;
  if (type === 'lr2') return o2(.5);
  if (type === 'bw3') return mul(o1, o2(1));
  const b = o2(Math.SQRT1_2); return mul(b, b);
}
// Componenti passivi (L in mH, C in uF) su carico nominale resistivo. Ordine dal lato ampli.
const K = {
  bw1: { lp: [['L', 1]], hp: [['C', 1]] },
  lr2: { lp: [['L', 2], ['C', .5]], hp: [['C', .5], ['L', 2]] },
  bw3: { lp: [['L', 1.5], ['C', 4 / 3], ['L', .5]], hp: [['C', 2 / 3], ['L', .75], ['C', 2]] },
  lr4: { lp: [['L', 1.8856], ['C', 1.5910], ['L', .9428], ['C', .3536]], hp: [['C', .5303], ['L', .6285], ['C', 1.0607], ['L', 2.8284]] },
};
export function parts(type, kind, fc, R) {
  const w = 2 * Math.PI * fc;
  return K[type][kind].map(([n, g]) => ({ n, v: n === 'L' ? 1000 * g * R / w : 1e6 * g / (w * R) }));
}
// Risposta della rete a scala costruita con quei componenti, per verificarla davvero
export function ladder(ps, kind, R, f) {
  const w = 2 * Math.PI * f, z = p => p.n === 'L' ? cx(0, w * p.v / 1000) : cx(0, -1e6 / (w * p.v));
  let v = cx(1), i = cx(1 / R);
  for (let k = ps.length - 1; k >= 0; k--) { const Z = z(ps[k]); if (k % 2 === 0) v = add(v, mul(i, Z)); else i = add(i, div(v, Z)); }
  return div(cx(1), v);
}

// Curva finale nel punto d'ascolto: casse e sub con crossover, livello, ritardo e polarità
export function total(st, tf, subT) {
  const out = { sum: [], sub: [], main: [] }, x = st.xo, mf = st.spk.model.f3;
  for (let i = 0; i < NF; i++) {
    const f = FREQS[i], w = 2 * Math.PI * f;
    let m = cx(0), s = cx(0);
    for (const h of tf.main) m = add(m, cx(h.re[i], h.im[i]));
    m = mul(m, div(cx(-w * w), poly([(2 * Math.PI * mf) ** 2, 2 * Math.PI * mf / .7071, 1], w)));
    if (x.on) m = mul(m, filt(x.type, 'hp', x.fc, f));
    m = cx(m.re * .7071, m.im * .7071);
    for (const h of tf.sub) s = add(s, cx(h.re[i], h.im[i]));
    s = mul(s, subT(f));
    if (x.on) s = mul(s, filt(x.type, 'lp', x.fc, f));
    const g = 10 ** (x.gain / 20) * (x.invert ? -1 : 1), ph = -w * x.delay / 1000;
    s = mul(s, cx(g * Math.cos(ph), g * Math.sin(ph)));
    const eq = eqAt(st.eq, f);
    out.main.push(dB(abs(m) * eq)); out.sub.push(dB(abs(s) * eq)); out.sum.push(dB(abs(add(m, s)) * eq));
  }
  return out;
}
export const netLitres = b => Math.max(1, innerLitres(b) - (b.loss || 0));
// Irregolarità in dB: scarto medio dalla media tra f0 e f1, su curva appena smussata
export function flatness(db, f0 = 25, f1 = 120) {
  const v = []; for (let i = 1; i < NF - 1; i++) if (FREQS[i] >= f0 && FREQS[i] <= f1) v.push((db[i - 1] + db[i] * 2 + db[i + 1]) / 4);
  const m = v.reduce((a, b) => a + b, 0) / v.length; return Math.sqrt(v.reduce((a, b) => a + (b - m) ** 2, 0) / v.length);
}
// EQ parametrico (campana RBJ, forma analogica)
export function bell(e, f) { const A = 10 ** (e.g / 40), w = f / e.f; return abs(div(cx(1 - w * w, w * A / e.q), cx(1 - w * w, w / (A * e.q)))); }
export const eqAt = (eq, f) => (eq && eq.on ? eq.bands.reduce((a, e) => a * bell(e, f), 1) : 1);
// Taglia solo i picchi: i buchi di stanza non si riempiono con l'EQ
export function autoEQ(freqs, db, f0 = 20, f1 = 200, n = 5) {
  const idx = freqs.map((f, i) => i).filter(i => freqs[i] >= f0 && freqs[i] <= f1), cur = db.slice(), bands = [];
  const srt = idx.map(i => db[i]).sort((a, b) => a - b), target = srt[Math.floor(srt.length * .45)];
  for (let k = 0; k < n; k++) {
    let p = -1; for (const i of idx) if (!bands.some(e => Math.abs(Math.log2(freqs[i] / e.f)) < .2) && (p < 0 || cur[i] > cur[p])) p = i;
    if (p < 0) break;
    const ex = cur[p] - target; if (ex < 2.5) break;
    let a = p, b = p; while (a > idx[0] && cur[a] - target > ex / 2) a--; while (b < idx[idx.length - 1] && cur[b] - target > ex / 2) b++;
    const e = { f: freqs[p], g: -Math.min(12, ex), q: Math.max(1, Math.min(10, freqs[p] / Math.max(1, freqs[b] - freqs[a]))) };
    bands.push(e); idx.forEach(i => { cur[i] += dB(bell(e, freqs[i])); });
  }
  return bands.map(e => ({ f: Math.round(e.f * 10) / 10, g: Math.round(e.g * 2) / 2, q: Math.round(e.q * 10) / 10 }));
}

// ---- Misura: sweep esponenziale, poi rapporto tra registrazione e segnale in frequenza ----
export function sweep(fs, T = 5, f0 = 15, f1 = 20000) {
  const n = Math.floor(fs * T), x = new Float32Array(n), L = Math.log(f1 / f0);
  for (let i = 0; i < n; i++) { const t = i / fs, fade = Math.min(1, t / .05, (T - t) / .02); x[i] = .5 * fade * Math.sin(2 * Math.PI * f0 * T / L * (Math.exp(t * L / T) - 1)); }
  return x;
}
export function fft(re, im, inv) {
  const n = re.length; for (let i = 1, j = 0; i < n; i++) { let b = n >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { [re[i], re[j]] = [re[j], re[i]]; [im[i], im[j]] = [im[j], im[i]]; } }
  for (let l = 2; l <= n; l <<= 1) { const a = 2 * Math.PI / l * (inv ? 1 : -1), h = l >> 1, wr = Math.cos(a), wi = Math.sin(a); for (let i = 0; i < n; i += l) { let ur = 1, ui = 0; for (let k = 0; k < h; k++) { const p = i + k, q = p + h, tr = re[q] * ur - im[q] * ui, ti = re[q] * ui + im[q] * ur; re[q] = re[p] - tr; im[q] = im[p] - ti; re[p] += tr; im[p] += ti; const v = ur * wr - ui * wi; ui = ur * wi + ui * wr; ur = v; } } }
  if (inv) for (let i = 0; i < n; i++) { re[i] /= n; im[i] /= n; }
}
export const MF = Array.from({ length: 160 }, (_, i) => 20 * Math.pow(1000, i / 159));
export function analyse(rec, x, fs) {
  let n = 1; while (n < rec.length + x.length) n <<= 1;
  const a = new Float64Array(n), b = new Float64Array(n), c = new Float64Array(n), d = new Float64Array(n); a.set(rec); c.set(x); fft(a, b); fft(c, d);
  let mx = 0; for (let i = 0; i < n; i++) mx = Math.max(mx, c[i] ** 2 + d[i] ** 2);
  for (let i = 0; i < n; i++) { const q = c[i] ** 2 + d[i] ** 2 + mx * 1e-6, r = (a[i] * c[i] + b[i] * d[i]) / q, m = (b[i] * c[i] - a[i] * d[i]) / q; a[i] = r; b[i] = m; }
  fft(a, b, true);
  let pk = 0; for (let i = 0; i < n; i++) if (Math.abs(a[i]) > Math.abs(a[pk])) pk = i;
  const N = 1 << Math.ceil(Math.log2(fs * .7)), r = new Float64Array(N), m = new Float64Array(N), pre = Math.floor(fs * .005);
  for (let i = 0; i < N; i++) { const u = i / N, w = i < pre ? .5 - .5 * Math.cos(Math.PI * i / pre) : u > .6 ? .5 + .5 * Math.cos(Math.PI * (u - .6) / .4) : 1; r[i] = a[(pk - pre + i + n) % n] * w; }
  fft(r, m);
  const db = MF.map(f => { const w = f < 200 ? 24 : 6, lo = Math.max(1, Math.floor(f * 2 ** (-.5 / w) * N / fs)), hi = Math.max(lo, Math.ceil(f * 2 ** (.5 / w) * N / fs)); let s = 0; for (let i = lo; i <= hi; i++) s += r[i] ** 2 + m[i] ** 2; return 10 * Math.log10(s / (hi - lo + 1) + 1e-20); });
  return { db };
}
