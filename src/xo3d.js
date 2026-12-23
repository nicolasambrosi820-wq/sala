// Crossover passivo in 3D: basetta, bobine di rame, condensatori, morsetti e piste. Unità: 1 = 10 cm.
import * as T from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { parts } from './audio.js';
const std = (color, roughness, o = {}) => new T.MeshStandardMaterial({ color, roughness, ...o });
const mk = (g, m, x = 0, y = 0, z = 0) => { const o = new T.Mesh(g, m); o.position.set(x, y, z); o.castShadow = o.receiveShadow = true; return o; };
const fmt = v => v.toLocaleString('it-IT', { maximumFractionDigits: v < 10 ? 2 : 1 });
const copper = std('#c8743c', .28, { metalness: .92 }), tin = std('#d9dcdf', .25, { metalness: .95 }), brass = std('#d8b05c', .28, { metalness: .95 });
function coil(v) {
  const R = Math.max(.15, Math.min(.27, .185 * Math.cbrt(v))), r0 = R * .42, h = R * .95, g = new T.Group(), wire = R * .066, turns = Math.floor((h - .03) / (wire * 2)), plastic = std('#f3f3f0', .5);
  const fl = new T.CylinderGeometry(R * 1.06, R * 1.06, .016, 64); g.add(mk(fl, plastic, 0, .012, 0), mk(fl, plastic, 0, h + .02, 0), mk(new T.CylinderGeometry(r0, r0, h, 40, 1, true), plastic, 0, h / 2 + .015, 0));
  // Ultimo strato visibile: un vero filo a spirale; dentro, il pacco dell'avvolgimento
  const pts = []; for (let i = 0; i <= turns * 48; i++) { const a = i / 48 * Math.PI * 2; pts.push(new T.Vector3(Math.cos(a) * (R - wire), .025 + wire + i / 48 * wire * 1.98, Math.sin(a) * (R - wire))); }
  g.add(mk(new T.TubeGeometry(new T.CatmullRomCurve3(pts), turns * 48, wire, 7), copper), mk(new T.CylinderGeometry(R - wire * 1.6, R - wire * 1.6, h - .01, 48), copper, 0, h / 2 + .015, 0), mk(new T.CylinderGeometry(r0 * .8, r0 * .8, .018, 40), std('#26282b', .7), 0, h + .022, 0));
  g.userData.r = R; return g;
}
function cap(v) {
  const r = Math.max(.055, Math.min(.135, .068 * Math.cbrt(v / 4))), L = r * 3.5, g = new T.Group(), c = document.createElement('canvas'); c.width = 512; c.height = 512; const x = c.getContext('2d');
  x.fillStyle = '#1d4f91'; x.fillRect(0, 0, 512, 512); x.fillStyle = '#e8edf3'; x.fillRect(0, 26, 512, 12); x.fillRect(0, 474, 512, 12); x.fillStyle = '#fff'; x.textAlign = 'center'; for (const u of [64, 192, 320, 448]) { x.save(); x.translate(u, 256); x.rotate(Math.PI / 2); x.font = '700 78px -apple-system,Inter,Arial'; x.fillText(fmt(v) + ' µF', 0, 27); x.restore(); }
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; const p = [[0, -L / 2], [r * .86, -L / 2], [r, -L / 2 + r * .14], [r, L / 2 - r * .14], [r * .86, L / 2], [0, L / 2]].map(q => new T.Vector2(...q));
  const b = mk(new T.CylinderGeometry(r, r, L * .93, 56, 1, true), new T.MeshPhysicalMaterial({ map: t, roughness: .32, clearcoat: .7, clearcoatRoughness: .25 })); b.rotation.x = 0; const inner = mk(new T.LatheGeometry(p, 48), std('#e9e6dc', .6)); inner.scale.setScalar(.985); const a = new T.Group(); a.add(b, inner);
  for (const s of [-1, 1]) a.add(mk(new T.CylinderGeometry(.012, .012, .1, 12), tin, 0, s * (L / 2 + .045), 0)); a.rotation.z = Math.PI / 2; a.rotation.x = Math.PI * .5; a.position.y = r + .015; g.add(a); g.userData.r = L / 2 + .09; g.userData.h = r; return g;
}
function terminal(n) { const g = new T.Group(); g.add(mk(new RoundedBoxGeometry(.22, .16, .2 * n, 4, .02), std('#1f2226', .45), 0, .08, 0)); for (let i = 0; i < n; i++) { const z = (i - (n - 1) / 2) * .2; g.add(mk(new T.CylinderGeometry(.056, .056, .06, 32), brass, 0, .165, z), mk(new T.BoxGeometry(.085, .014, .014), std('#5f4a1d', .6), 0, .196, z)); } return g; }
const wire = (pts, m = copper, r = .018) => mk(new T.TubeGeometry(new T.CatmullRomCurve3(pts.map(p => new T.Vector3(...p)), false, 'catmullrom', .12), 60, r, 10), m);
// Numerazione unica: prima il ramo del woofer, poi quello del tweeter (stesso ordine, stesso numero di pezzi per tipo opposto)
export const tag = (P, i, k) => { const n = P[i].n, before = P.slice(0, i).filter(q => q.n === n).length, other = k === 'hp' ? P.filter(q => q.n !== n).length : 0; return n + (before + 1 + other); };
export function crossover(pas) {
  const G = new T.Group(), items = [], W = 3.9, D = 2.7, c = document.createElement('canvas'); c.width = 1950; c.height = 1350; const x = c.getContext('2d'), X = v => (v + W / 2) * 500, Z = v => (v + D / 2) * 500; x.fillStyle = '#17382c'; x.fillRect(0, 0, 1950, 1350);
  const late = [];
  const track = (a, b) => { x.strokeStyle = '#2b6a51'; x.lineWidth = 64; x.lineCap = 'round'; x.beginPath(); x.moveTo(X(a[0]), Z(a[1])); x.lineTo(X(b[0]), Z(b[1])); x.stroke(); }, txt = (...q) => late.push(() => text(...q)), text = (s, u, v, z = 44, al = 'center', w = 600) => { x.fillStyle = '#f2f6f3'; x.font = `${w} ${z}px -apple-system,Inter,Arial`; x.textAlign = al; x.fillText(s, X(u), Z(v)); };
  const pad = (u, v) => { late.push(() => { x.fillStyle = '#d9dcdf'; x.beginPath(); x.arc(X(u), Z(v), 24, 0, 7); x.fill(); }); G.add(mk(new T.SphereGeometry(.036, 20, 12), tin, u, .058, v)); };
  const top = .055, inX = -W / 2 + .24, outX = W / 2 - .24;
  [['lp', -.66, 'WOOFER'], ['hp', .66, 'TWEETER']].forEach(([k, row, name]) => {
    const P = parts(pas.type, k, pas.fc, pas.r), sg = row - .27, gn = row + .4, x0 = -1.3, dx = P.length > 1 ? 2.6 / Math.ceil(P.length) : 0; track([inX, gn], [outX, gn]); let from = inX; txt(name, outX - .16, row + .62, 40, 'center', 700); txt('+', outX - .24, sg + .035, 46); txt('−', outX - .24, gn + .035, 46);
    const ot = terminal(1), og = terminal(1); ot.position.set(outX, top, sg); og.position.set(outX, top, gn); G.add(ot, og); const it = terminal(1), ig = terminal(1); it.position.set(inX, top, sg); ig.position.set(inX, top, gn); G.add(it, ig); txt('+', inX + .24, sg + .035, 46); txt('−', inX + .24, gn + .035, 46);
    P.forEach((p, i) => {
      const ser = i % 2 === 0, px = P.length === 1 ? 0 : x0 + dx * (i + .5), o = p.n === 'L' ? coil(p.v) : cap(p.v), pz = ser ? sg : (sg + gn) / 2 + .05, r = o.userData.r; o.position.set(px, top, pz);
      if (p.n === 'L') { const s = r + .03, y = .12; if (ser) { G.add(wire([[px - s - .06, .05, pz], [px - s, .1, pz], [px - r * .9, y, pz]]), wire([[px + r * .9, y, pz], [px + s, .1, pz], [px + s + .06, .05, pz]])); pad(px - s - .06, pz); pad(px + s + .06, pz); } else { G.add(wire([[px, y, pz - r * .9], [px, .1, pz - r - .02], [px, .05, sg]]), wire([[px, y, pz + r * .9], [px, .1, pz + r + .02], [px, .05, gn]])); pad(px, sg); pad(px, gn); } }
      else { const y = o.userData.h + .015 + top; if (ser) { G.add(wire([[px - r + .02, y, pz], [px - r - .03, y, pz], [px - r - .06, .05, pz]], tin, .012), wire([[px + r - .02, y, pz], [px + r + .03, y, pz], [px + r + .06, .05, pz]], tin, .012)); pad(px - r - .06, pz); pad(px + r + .06, pz); } else { o.rotation.y = Math.PI / 2; G.add(wire([[px, y, pz - r + .02], [px, y, Math.min(pz - r - .02, sg + .02)], [px, .05, sg]], tin, .012), wire([[px, y, pz + r - .02], [px, y, Math.max(pz + r + .02, gn - .02)], [px, .05, gn]], tin, .012)); pad(px, sg); pad(px, gn); } }
      txt(`${tag(P, i, k)}  ${fmt(p.v)} ${p.n === 'L' ? 'mH' : 'µF'}`, px, ser ? sg + (p.n === 'L' ? r + .15 : .27) : gn + .17, 42, 'center'); if (ser) { track([from, sg], [px - r - (p.n === 'L' ? .09 : .06), sg]); from = px + r + (p.n === 'L' ? .09 : .06); } const key = 'xc' + k + i; o.traverse(q => q.userData.key = key); G.add(o); items.push(o);
    });
    track([from, sg], [outX, sg]);
  });
  txt('INGRESSO', inX + .02, .02, 38, 'center', 700);
  late.forEach(f => f());
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 16; const board = mk(new RoundedBoxGeometry(W, .055, D, 4, .025), std('#17382c', .5), 0, .0275, 0), face = mk(new T.PlaneGeometry(W - .05, D - .05), new T.MeshPhysicalMaterial({ map: t, roughness: .42, clearcoat: .5, clearcoatRoughness: .35 }), 0, .0556, 0); face.rotation.x = -Math.PI / 2; face.castShadow = false; G.add(board, face);
  for (const a of [-1, 1]) for (const b of [-1, 1]) G.add(mk(new T.CylinderGeometry(.045, .045, .02, 6), tin, a * (W / 2 - .1), .07, b * (D / 2 - .1)), mk(new T.CylinderGeometry(.05, .05, .1, 24), brass, a * (W / 2 - .1), -.05, b * (D / 2 - .1)));
  G.position.y = .1; return { G, items };
}
