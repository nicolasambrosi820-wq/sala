// Motore acustico: simulazione alle differenze finite (FDTD) dell'equazione delle onde.
// Funziona con qualsiasi pianta, soffitto inclinato, materiali e mobili. Valido per i bassi (fino a circa 200 Hz).
export const C = 343;
export const NF = 96, FMIN = 16, FMAX = 200;
export const FREQS = Array.from({ length: NF }, (_, i) => FMIN * Math.pow(FMAX / FMIN, i / (NF - 1)));

export function inside(poly, x, y) {
  let r = false;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [xi, yi] = poly[i], [xj, yj] = poly[j];
    if ((yi > y) !== (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) r = !r;
  }
  return r;
}
export function bounds(poly) {
  const xs = poly.map(p => p[0]), ys = poly.map(p => p[1]);
  return { x0: Math.min(...xs), x1: Math.max(...xs), y0: Math.min(...ys), y1: Math.max(...ys) };
}
// Altezza del soffitto nel punto (x,y). type: flat | slope | gable ; dir: x | y
export function ceilingAt(room, x, y) {
  const { h, hLow, type, dir } = room.ceiling, b = bounds(room.poly);
  if (type === 'flat') return h;
  const t = dir === 'y' ? (y - b.y0) / (b.y1 - b.y0) : (x - b.x0) / (b.x1 - b.x0);
  if (type === 'slope') return hLow + (h - hLow) * t;
  return hLow + (h - hLow) * (1 - Math.abs(2 * t - 1));
}
function distSeg(px, py, a, b) {
  const dx = b[0] - a[0], dy = b[1] - a[1], l = dx * dx + dy * dy || 1e-9;
  const t = Math.max(0, Math.min(1, ((px - a[0]) * dx + (py - a[1]) * dy) / l));
  return Math.hypot(px - a[0] - t * dx, py - a[1] - t * dy);
}
// Ammettenza dal coefficiente di assorbimento (incidenza normale)
export const admittance = a => { const R = Math.sqrt(1 - Math.min(0.999, Math.max(0, a))); return (1 - R) / (1 + R); };

function pickDx(b, h, V) {
  const min = Math.max(0.125, Math.cbrt(V / 45000)), dims = [b.x1 - b.x0, b.y1 - b.y0, h];
  let best = min, err = 1e9;
  for (let d = min; d <= min * 1.3; d += min * 0.004) {
    let e = 0;
    for (const L of dims) { const n = L / d; e = Math.max(e, Math.abs(n - Math.round(n)) * d / L); }
    e += (d / min - 1) * 0.004;
    if (e < err) { err = e; best = d; }
  }
  return best;
}

export function buildGrid(room) {
  const b = bounds(room.poly), H = Math.max(room.ceiling.h, room.ceiling.type === 'flat' ? 0 : room.ceiling.hLow);
  const dx = pickDx(b, H, (b.x1 - b.x0) * (b.y1 - b.y0) * H);
  const nx = Math.round((b.x1 - b.x0) / dx), ny = Math.round((b.y1 - b.y0) / dx), nz = Math.round(H / dx);
  const X = nx + 2, Y = ny + 2, Z = nz + 2, N = X * Y * Z;
  const sx = (b.x1 - b.x0) / nx, sy = (b.y1 - b.y0) / ny, sz = H / nz;
  const air = new Uint8Array(N), id = (i, j, k) => i + X * (j + Y * k);
  const pos = (i, j, k) => [b.x0 + (i - .5) * sx, b.y0 + (j - .5) * sy, (k - .5) * sz];
  for (let j = 1; j <= ny; j++) for (let i = 1; i <= nx; i++) {
    const [x, y] = pos(i, j, 1);
    if (!inside(room.poly, x, y)) continue;
    const top = ceilingAt(room, x, y);
    for (let k = 1; k <= nz; k++) {
      const z = (k - .5) * sz;
      if (z > top) break;
      let solid = false;
      for (const f of room.furniture || []) if (f.solid && Math.abs(x - f.x) < f.w / 2 && Math.abs(y - f.y) < f.d / 2 && z < f.h) solid = true;
      if (!solid) air[id(i, j, k)] = 1;
    }
  }
  const cells = [], index = new Int32Array(N).fill(-1);
  for (let q = 0; q < N; q++) if (air[q]) { index[q] = cells.length; cells.push(q); }
  const M = cells.length, nb = new Int32Array(M * 6), loss = new Float32Array(M), K = new Float32Array(M), L = 1 / Math.sqrt(3);
  const step = [1, -1, X, -X, X * Y, -X * Y];
  const mats = room.poly.map((_, i) => admittance(room.alpha.walls[i] ?? 0.05)), bf = admittance(room.alpha.floor), bc = admittance(room.alpha.ceiling);
  for (let m = 0; m < M; m++) {
    const q = cells[m], k = Math.floor(q / (X * Y)), j = Math.floor(q / X) % Y, i = q % X, [x, y, z] = pos(i, j, k);
    let n = 0, l = 0;
    for (let s = 0; s < 6; s++) {
      const o = index[q + step[s]];
      if (o >= 0) { nb[m * 6 + s] = o; n++; continue; }
      nb[m * 6 + s] = M; // cella finta sempre a zero
      let be = 0.01;
      if (s === 5 && k === 1) be = bf;
      else if (s === 4) be = bc;
      else {
        const ni = i + (s === 0 ? 1 : s === 1 ? -1 : 0), nj = j + (s === 2 ? 1 : s === 3 ? -1 : 0), [ox, oy] = pos(ni, nj, k);
        if (s === 5) be = 0.03;
        else if (inside(room.poly, ox, oy)) be = z > ceilingAt(room, ox, oy) ? bc : 0.03;
        else { let d = 1e9; room.poly.forEach((p, w) => { const e = distSeg(x, y, p, room.poly[(w + 1) % room.poly.length]); if (e < d) { d = e; be = mats[w]; } }); }
      }
      l += L * be / 2;
    }
    K[m] = n; loss[m] = l;
  }
  const near = (x, y, z) => {
    let bst = 0, bd = 1e9;
    for (let m = 0; m < M; m++) {
      const q = cells[m], p = pos(q % X, Math.floor(q / X) % Y, Math.floor(q / (X * Y)));
      const d = (p[0] - x) ** 2 + (p[1] - y) ** 2 + (p[2] - z) ** 2;
      if (d < bd) { bd = d; bst = m; }
    }
    return bst;
  };
  return { dx, nx, ny, nz, sx, sy, sz, M, nb, loss, K, near, index, id, pos, b, vol: M * sx * sy * sz };
}

// Una corsa della simulazione da un punto. Restituisce la risposta complessa (riferita a 1 m in campo libero) nei punti rec.
export function run(g, src, rec, T = 1.2) {
  const L = 1 / Math.sqrt(3), dt = g.dx * L / C, steps = Math.ceil(T / dt), dec = Math.max(1, Math.floor(0.00125 / dt));
  const { M, nb, loss, K } = g;
  let a = new Float32Array(M + 1), b = new Float32Array(M + 1), c = new Float32Array(M + 1);
  const c0 = new Float32Array(M), c1 = new Float32Array(M), c2 = new Float32Array(M);
  for (let m = 0; m < M; m++) { const d = 1 / (1 + loss[m]); c0[m] = d / 3; c1[m] = (2 - K[m] / 3) * d; c2[m] = (loss[m] - 1) * d; }
  const sg = 0.0009, t0 = 5 * sg, S = t => -(t - t0) / sg * Math.exp(-((t - t0) ** 2) / (2 * sg * sg));
  const R = rec.length, re = new Float32Array(R * NF), im = new Float32Array(R * NF), sr = new Float64Array(NF), si = new Float64Array(NF);
  const w = FREQS.map(f => 2 * Math.PI * f);
  for (let n = 0; n < Math.ceil(10 * sg / dt); n++) { const t = n * dt, s = S(t); for (let f = 0; f < NF; f++) { sr[f] += s * Math.cos(w[f] * t); si[f] -= s * Math.sin(w[f] * t); } }
  const cs = new Float32Array(NF), sn = new Float32Array(NF);
  for (let n = 0; n < steps; n++) {
    const t = n * dt;
    for (let m = 0, q = 0; m < M; m++, q += 6)
      c[m] = c0[m] * (b[nb[q]] + b[nb[q + 1]] + b[nb[q + 2]] + b[nb[q + 3]] + b[nb[q + 4]] + b[nb[q + 5]]) + c1[m] * b[m] + c2[m] * a[m];
    if (t < 10 * sg) c[src] += S(t);
    c[M] = 0;
    const o = a; a = b; b = c; c = o;
    if (n % dec === 0) {
      const u = t / T, win = u < .7 ? 1 : .5 + .5 * Math.cos(Math.PI * (u - .7) / .3), tt = t + dt;
      for (let f = 0; f < NF; f++) { cs[f] = Math.cos(w[f] * tt) * win; sn[f] = Math.sin(w[f] * tt) * win; }
      for (let r = 0; r < R; r++) { const p = b[rec[r]]; if (p === 0) continue; const o2 = r * NF; for (let f = 0; f < NF; f++) { re[o2 + f] += p * cs[f]; im[o2 + f] -= p * sn[f]; } }
    }
  }
  // Campo libero a 1 m: una sorgente unitaria in una cella vale dx*3/(4*pi) (lambda^2 = 1/3)
  const ref = g.dx * 3 / (4 * Math.PI);
  for (let r = 0; r < R; r++) for (let f = 0; f < NF; f++) {
    const x = re[r * NF + f] * dec, y = im[r * NF + f] * dec, d = (sr[f] ** 2 + si[f] ** 2) * ref;
    re[r * NF + f] = (x * sr[f] + y * si[f]) / d; im[r * NF + f] = (y * sr[f] - x * si[f]) / d;
  }
  return { re, im };
}

// Calcolo completo. Per reciprocità basta partire dal punto d'ascolto: ogni cella dice come suonerebbe una cassa messa lì.
export function solve(room, listener, subZ, mainZ) {
  const g = buildGrid(room), src = g.near(...listener), rec = [], layers = [];
  for (const z of [subZ, mainZ]) {
    const k = Math.max(1, Math.min(g.nz, Math.round(z / g.sz + .5))), map = new Int32Array(g.nx * g.ny).fill(-1);
    for (let j = 1; j <= g.ny; j++) for (let i = 1; i <= g.nx; i++) { const m = g.index[g.id(i, j, k)]; if (m >= 0) { map[(j - 1) * g.nx + i - 1] = rec.length; rec.push(m); } }
    layers.push(map);
  }
  const h = run(g, src, rec);
  return { ...h, layers, nx: g.nx, ny: g.ny, sx: g.sx, sy: g.sy, x0: g.b.x0, y0: g.b.y0, dx: g.dx, vol: g.vol };
}
export function cellAt(s, layer, x, y) {
  const i0 = (x - s.x0) / s.sx - .5, j0 = (y - s.y0) / s.sy - .5; let best = -1, bd = 1e9;
  for (let j = 0; j < s.ny; j++) for (let i = 0; i < s.nx; i++) { const r = s.layers[layer][j * s.nx + i]; if (r < 0) continue; const d = (i - i0) ** 2 + (j - j0) ** 2; if (d < bd) { bd = d; best = r; } }
  return best;
}
export function responseAt(s, layer, x, y) {
  const r = cellAt(s, layer, x, y), o = r * NF;
  return { re: s.re.subarray(o, o + NF), im: s.im.subarray(o, o + NF) };
}
