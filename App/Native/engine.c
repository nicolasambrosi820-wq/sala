#include "engine.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>
/* Celle non cubiche: ogni asse pesa per il suo lato, cosi' la stanza e' lunga esattamente quanto quella vera. Passo di tempo al limite di stabilita'. */
typedef struct { double dt, ref, slow; float x, y, z; } Step;
static Step stepping(const double *h) {
    const double s = 1 / (h[0] * h[0]) + 1 / (h[1] * h[1]) + 1 / (h[2] * h[2]), t2 = 1 / s; double m = h[0] > h[1] ? h[0] : h[1]; if (h[2] > m) m = h[2]; Step q;
    q.dt = sqrt(t2) / 343.0; q.x = (float)(t2 / (h[0] * h[0])); q.y = (float)(t2 / (h[1] * h[1])); q.z = (float)(t2 / (h[2] * h[2]));
    /* Un metro in campo libero, e quanto la griglia rallenta le onde: meta' dell'errore peggiore, da togliere alla frequenza. */
    q.ref = h[0] * h[1] * h[2] / (4 * M_PI * t2); q.slow = (m * m - t2) / 48; return q;
}
double sala_dt(const double *h) { return stepping(h).dt; }
static double slowed(const Step *q, double f) { const double k = 2 * M_PI * f / 343.0; return f * (1 - k * k * q->slow); }
static int coeffs(int M, const float *K, const float *loss, float **c0, float **c1, float **c2) {
    *c0 = malloc(M * 4); *c1 = malloc(M * 4); *c2 = malloc(M * 4); if (!*c0 || !*c1 || !*c2) return 0;
    for (int m = 0; m < M; m++) { float d = 1.f / (1.f + loss[m]); (*c0)[m] = d; (*c1)[m] = (2.f - K[m]) * d; (*c2)[m] = (loss[m] - 1.f) * d; } return 1;
}
/* Lungo una fila le celle hanno i vicini tutti alla stessa distanza: si lavorano di seguito, senza cercarli uno per uno. Stesso conto, stesso risultato. */
typedef struct { int m, n; int32_t at[6]; } Row;
static Row *rows(int M, const int32_t *nb, int *count, int *longest) {
    Row *r = malloc(sizeof(Row) * (size_t)(M + 1)); int k = 0; *longest = 0; if (!r) return 0;
    for (int m = 0; m < M; m++) {
        const int32_t *q = nb + 6 * (size_t)m; int same = k > 0;
        if (same) { const Row *p = r + k - 1; for (int s = 0; s < 6; s++) if (p->at[s] == M ? q[s] != M : q[s] != p->at[s] + p->n) { same = 0; break; } }
        if (same) r[k - 1].n++; else { r[k].m = m; r[k].n = 1; memcpy(r[k].at, q, 24); k++; }
        if (r[k - 1].n > *longest) *longest = r[k - 1].n;
    }
    *count = k; return r;
}
#define SPREAD(T, o, a, b) for (int g = 0; g < nr; g++) { const Row *w = R0 + g; const int m = w->m, n1 = w->n; \
    const T *restrict p0 = w->at[0] == M ? zero : b + w->at[0], *restrict p1 = w->at[1] == M ? zero : b + w->at[1], *restrict p2 = w->at[2] == M ? zero : b + w->at[2], *restrict p3 = w->at[3] == M ? zero : b + w->at[3], *restrict p4 = w->at[4] == M ? zero : b + w->at[4], *restrict p5 = w->at[5] == M ? zero : b + w->at[5]; \
    const T *restrict bb = b + m, *restrict aa = a + m; T *restrict oo = o + m; const float *restrict k0 = c0 + m, *restrict k1 = c1 + m, *restrict k2 = c2 + m; \
    for (int e = 0; e < n1; e++) oo[e] = k0[e] * (X * (p0[e] + p1[e]) + Y * (p2[e] + p3[e]) + Z * (p4[e] + p5[e])) + k1[e] * bb[e] + k2[e] * aa[e]; }
/* Le celle tagliate: si aggiunge solo la differenza dal conto normale. */
#define PATCH(T, o, b) for (int g = 0; g < nq; g++) { const int m = odd[g]; const int32_t *q = nb + 6 * (size_t)m; const float *w = ow + 6 * (size_t)g; const T bb = b[m]; T u = bb * 0.f; for (int e = 0; e < 6; e++) if (q[e] != M) u += (b[q[e]] - bb) * w[e]; o[m] += u * c0[m]; }
int sala_run(int M, const int32_t *nb, const float *K, const float *loss, int nq, const int32_t *odd, const float *ow, const double *h, int ns, const int32_t *src, const float *sw, int nrec, const int32_t *rec, const float *rw, int nf, const double *freq, double T, float *re, float *im, const volatile int32_t *stop) {
    const Step S = stepping(h); const double dt = S.dt, sg = 0.0009, t0 = 5 * sg; const float X = S.x, Y = S.y, Z = S.z;
    const int steps = (int)ceil(T / dt); int dec = (int)floor(0.001 / dt); if (dec < 1) dec = 1;
    float *a = calloc(M + 1, 4), *b = calloc(M + 1, 4), *c = calloc(M + 1, 4), *c0 = 0, *c1 = 0, *c2 = 0, *cs = malloc(nf * 4), *sn = malloc(nf * 4);
    double *sr = calloc(nf, 8), *si = calloc(nf, 8), *wf = malloc(nf * 8); int ok = coeffs(M, K, loss, &c0, &c1, &c2), nr = 0, top = 0; Row *R0 = rows(M, nb, &nr, &top); float *zero = calloc(top + 1, 4);
    if (!ok || !R0 || !zero || !a || !b || !c || !cs || !sn || !sr || !si || !wf) { ok = 0; goto end; }
    for (int f = 0; f < nf; f++) wf[f] = 2 * M_PI * slowed(&S, freq[f]);
    for (int n = 0; n < (int)ceil(10 * sg / dt); n++) { double t = n * dt, u = (t - t0) / sg, s = -u * exp(-u * u / 2); for (int f = 0; f < nf; f++) { sr[f] += s * cos(wf[f] * t); si[f] -= s * sin(wf[f] * t); } }
    memset(re, 0, sizeof(float) * nrec * nf); memset(im, 0, sizeof(float) * nrec * nf);
    for (int n = 0; n < steps; n++) {
        if (stop && *stop) { ok = 0; break; }
        const double t = n * dt; SPREAD(float, c, a, b) PATCH(float, c, b)
        if (t < 10 * sg) { double u = (t - t0) / sg; float g = (float)(-u * exp(-u * u / 2)); for (int s = 0; s < ns; s++) c[src[s]] += g * sw[s] * c0[src[s]]; }
        c[M] = 0; float *o = a; a = b; b = c; c = o;
        if (n % dec == 0) {
            const double u = t / T, win = u < .7 ? 1 : .5 + .5 * cos(M_PI * (u - .7) / .3), tt = t + dt;
            for (int f = 0; f < nf; f++) { cs[f] = (float)(cos(wf[f] * tt) * win); sn[f] = (float)(sin(wf[f] * tt) * win); }
            for (int r = 0; r < nrec; r++) { const int32_t *e = rec + r * 4; const float *w = rw + r * 4, p = b[e[0]] * w[0] + b[e[1]] * w[1] + b[e[2]] * w[2] + b[e[3]] * w[3]; float *R = re + r * nf, *I = im + r * nf; for (int f = 0; f < nf; f++) { R[f] += p * cs[f]; I[f] -= p * sn[f]; } }
        }
    }
    if (ok) for (int r = 0; r < nrec; r++) for (int f = 0; f < nf; f++) { const int o = r * nf + f; const double x = re[o] * (double)dec, y = im[o] * (double)dec, d = (sr[f] * sr[f] + si[f] * si[f]) * S.ref; re[o] = (float)((x * sr[f] + y * si[f]) / d); im[o] = (float)((y * sr[f] - x * si[f]) / d); }
end:
    free(R0); free(zero); free(a); free(b); free(c); free(c0); free(c1); free(c2); free(cs); free(sn); free(sr); free(si); free(wf); return ok;
}
/* Quattro ascoltatori in un colpo solo: ogni cella tiene quattro pressioni vicine in memoria, cosi' costa quasi come uno. src e sw hanno ns valori per ascoltatore. */
typedef float v4 __attribute__((vector_size(16)));
int sala_run4(int M, const int32_t *nb, const float *K, const float *loss, int nq, const int32_t *odd, const float *ow, const double *h, int ns, const int32_t *src, const float *sw, int nrec, const int32_t *rec, const float *rw, int nf, const double *freq, double T, float *const *re, float *const *im, const volatile int32_t *stop) {
    const Step S = stepping(h); const double dt = S.dt, sg = 0.0009, t0 = 5 * sg; const float X = S.x, Y = S.y, Z = S.z;
    const int steps = (int)ceil(T / dt); int dec = (int)floor(0.001 / dt); if (dec < 1) dec = 1;
    const size_t cell = (size_t)(M + 1) * sizeof(v4), out = (size_t)nrec * nf * sizeof(v4); void *A = 0, *B = 0, *C = 0, *RR = 0, *II = 0;
    float *c0 = 0, *c1 = 0, *c2 = 0, *cs = malloc(nf * 4), *sn = malloc(nf * 4); double *sr = calloc(nf, 8), *si = calloc(nf, 8), *wf = malloc(nf * 8); int ok = coeffs(M, K, loss, &c0, &c1, &c2), nr = 0, top = 0; Row *R0 = rows(M, nb, &nr, &top); void *ZZ = 0;
    if (!R0 || posix_memalign(&ZZ, 64, (size_t)(top + 1) * sizeof(v4)) || posix_memalign(&A, 64, cell) || posix_memalign(&B, 64, cell) || posix_memalign(&C, 64, cell) || posix_memalign(&RR, 64, out) || posix_memalign(&II, 64, out) || !ok || !cs || !sn || !sr || !si || !wf) { ok = 0; goto end; }
    memset(ZZ, 0, (size_t)(top + 1) * sizeof(v4)); const v4 *zero = ZZ; memset(A, 0, cell); memset(B, 0, cell); memset(C, 0, cell); memset(RR, 0, out); memset(II, 0, out);
    {
        v4 *a = A, *b = B, *c = C, *Rr = RR, *Ii = II;
        for (int f = 0; f < nf; f++) wf[f] = 2 * M_PI * slowed(&S, freq[f]);
        for (int n = 0; n < (int)ceil(10 * sg / dt); n++) { double t = n * dt, u = (t - t0) / sg, s = -u * exp(-u * u / 2); for (int f = 0; f < nf; f++) { sr[f] += s * cos(wf[f] * t); si[f] -= s * sin(wf[f] * t); } }
        for (int n = 0; n < steps; n++) {
            if (stop && *stop) { ok = 0; break; }
            const double t = n * dt; SPREAD(v4, c, a, b) PATCH(v4, c, b)
            if (t < 10 * sg) { double u = (t - t0) / sg; float g = (float)(-u * exp(-u * u / 2)); for (int k = 0; k < 4; k++) for (int s = 0; s < ns; s++) { const int o = src[k * ns + s]; c[o][k] += g * sw[k * ns + s] * c0[o]; } }
            c[M] = (v4){0, 0, 0, 0}; v4 *o = a; a = b; b = c; c = o;
            if (n % dec == 0) {
                const double u = t / T, win = u < .7 ? 1 : .5 + .5 * cos(M_PI * (u - .7) / .3), tt = t + dt;
                for (int f = 0; f < nf; f++) { cs[f] = (float)(cos(wf[f] * tt) * win); sn[f] = (float)(sin(wf[f] * tt) * win); }
                for (int r = 0; r < nrec; r++) { const int32_t *e = rec + r * 4; const float *w = rw + r * 4; const v4 p = b[e[0]] * w[0] + b[e[1]] * w[1] + b[e[2]] * w[2] + b[e[3]] * w[3]; v4 *R = Rr + (size_t)r * nf, *I = Ii + (size_t)r * nf; for (int f = 0; f < nf; f++) { R[f] += p * cs[f]; I[f] -= p * sn[f]; } }
            }
        }
        if (ok) for (int f = 0; f < nf; f++) { const float d = (float)(dec / ((sr[f] * sr[f] + si[f] * si[f]) * S.ref)), x = (float)sr[f] * d, y = (float)si[f] * d; for (int r = 0; r < nrec; r++) { const size_t o = (size_t)r * nf + f; const v4 P = Rr[o], Q = Ii[o], U = P * x + Q * y, V = Q * x - P * y; for (int k = 0; k < 4; k++) { re[k][o] = U[k]; im[k][o] = V[k]; } } }
    }
end:
    free(R0); free(ZZ); free(A); free(B); free(C); free(RR); free(II); free(c0); free(c1); free(c2); free(cs); free(sn); free(sr); free(si); free(wf); return ok;
}
void sala_fft(double *re, double *im, int n, int inverse) {
    for (int i = 1, j = 0; i < n; i++) { int b = n >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { double t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; } }
    double *wr = malloc(sizeof(double) * (n / 2 + 1)), *wi = malloc(sizeof(double) * (n / 2 + 1)); if (!wr || !wi) { free(wr); free(wi); return; }
    for (int k = 0; k < n / 2; k++) { double a = 2 * M_PI * k / n * (inverse ? 1 : -1); wr[k] = cos(a); wi[k] = sin(a); }
    for (int l = 2; l <= n; l <<= 1) { const int h = l >> 1, s = n / l; for (int i = 0; i < n; i += l) for (int k = 0; k < h; k++) { const int p = i + k, q = p + h; const double ur = wr[k * s], ui = wi[k * s], tr = re[q] * ur - im[q] * ui, ti = re[q] * ui + im[q] * ur; re[q] = re[p] - tr; im[q] = im[p] - ti; re[p] += tr; im[p] += ti; } }
    if (inverse) for (int i = 0; i < n; i++) { re[i] /= n; im[i] /= n; }
    free(wr); free(wi);
}
double sala_movie(int M, const int32_t *nb, const float *K, const float *loss, int nq, const int32_t *odd, const float *ow, const double *h, int nsrc, const int32_t *src, const float *sw, int nrec, const int32_t *rec, int every, int frames, float *out) {
    const Step S = stepping(h); const double dt = S.dt, sg = 0.0009, t0 = 5 * sg; const float X = S.x, Y = S.y, Z = S.z; if (every < 1) every = 1;
    float *a = calloc(M + 1, 4), *b = calloc(M + 1, 4), *c = calloc(M + 1, 4), *c0 = 0, *c1 = 0, *c2 = 0; double r = 0; int nr = 0, top = 0; Row *R0 = rows(M, nb, &nr, &top); float *zero = calloc(top + 1, 4);
    if (coeffs(M, K, loss, &c0, &c1, &c2) && R0 && zero && a && b && c) {
        for (int n = 0; n < frames * every; n++) {
            const double t = n * dt; SPREAD(float, c, a, b) PATCH(float, c, b)
            if (t < 10 * sg) { double u = (t - t0) / sg; float g = (float)(-u * exp(-u * u / 2)); for (int s = 0; s < nsrc; s++) c[src[s]] += g * sw[s] * c0[src[s]]; }
            c[M] = 0; float *o = a; a = b; b = c; c = o;
            if (n % every == 0) for (int k = 0; k < nrec; k++) out[(size_t)(n / every) * nrec + k] = b[rec[k]];
        }
        r = dt * every;
    }
    free(a); free(b); free(c); free(c0); free(c1); free(c2); free(R0); free(zero); return r;
}

// MARK: luce morbida
static inline float hitbox(const float *b, float ox, float oy, float oz, float dx, float dy, float dz, float far) {
    float ix = 1.0f / (fabsf(dx) < 1e-7f ? 1e-7f : dx), iy = 1.0f / (fabsf(dy) < 1e-7f ? 1e-7f : dy), iz = 1.0f / (fabsf(dz) < 1e-7f ? 1e-7f : dz);
    float a = (b[0] - ox) * ix, c = (b[3] - ox) * ix, t0 = fminf(a, c), t1 = fmaxf(a, c); a = (b[1] - oy) * iy; c = (b[4] - oy) * iy; t0 = fmaxf(t0, fminf(a, c)); t1 = fminf(t1, fmaxf(a, c));
    a = (b[2] - oz) * iz; c = (b[5] - oz) * iz; t0 = fmaxf(t0, fminf(a, c)); t1 = fminf(t1, fmaxf(a, c)); return t1 > fmaxf(t0, 0.0f) && t0 < far ? fmaxf(t0, 0.0f) : -1.0f;
}
// La lampada: centro (0-2), quanto conta (4), e i suoi due lati, uno in piano (3, 5) e uno libero (6-8).
void sala_light(const float *o, const float *du, const float *dv, const float *n, int nu, int nv, const float *box, int boxes, const float *lamp, int rays, int air, float *out) {
    // Base per i raggi verso l'aria.
    float tx = fabsf(n[2]) > 0.5f ? 1 : 0, tz = fabsf(n[2]) > 0.5f ? 0 : 1, ux = -n[1] * tz, uy = n[0] * tz - n[2] * tx, uz = n[1] * tx, l = sqrtf(ux * ux + uy * uy + uz * uz); ux /= l; uy /= l; uz /= l; float vx = n[1] * uz - n[2] * uy, vy = n[2] * ux - n[0] * uz, vz = n[0] * uy - n[1] * ux;
    for (int j = 0; j < nv; j++) for (int i = 0; i < nu; i++) {
        float a = (i + 0.5f) / nu, b = (j + 0.5f) / nv, x = o[0] + du[0] * a + dv[0] * b + n[0] * 0.004f, y = o[1] + du[1] * a + dv[1] * b + n[1] * 0.004f, z = o[2] + du[2] * a + dv[2] * b + n[2] * 0.004f;
        // Rumore ordinato: cambia da punto a punto e sparisce con una sfocatura leggera.
        float s0 = fmodf(52.9829189f * fmodf(0.06711056f * i + 0.00583715f * j, 1.0f), 1.0f), s1 = fmodf(s0 * 7.13f + 0.37f, 1.0f), key = 0, sky = 0;
        for (int k = 0; k < rays; k++) {
            float p = fmodf(s0 + k * 0.754877666f, 1.0f) - 0.5f, q = fmodf(s1 + k * 0.569840291f, 1.0f) - 0.5f, dx = lamp[0] + p * lamp[3] + q * lamp[6] - x, dy = lamp[1] + p * lamp[5] + q * lamp[7] - y, dz = lamp[2] + q * lamp[8] - z, d = sqrtf(dx * dx + dy * dy + dz * dz), g = 1; dx /= d; dy /= d; dz /= d;
            for (int m = 0; m < boxes && g > 0.01f; m++) if (hitbox(box + m * 7, x, y, z, dx, dy, dz, d) >= 0) g *= 1 - box[m * 7 + 6]; key += g;
        }
        for (int k = 0; k < air; k++) {
            float p = fmodf(s1 + k * 0.618034f, 1.0f) * 6.2831853f, q = (k + s0) / air, r = sqrtf(q), h = sqrtf(1 - q), c = cosf(p) * r, e = sinf(p) * r, dx = ux * c + vx * e + n[0] * h, dy = uy * c + vy * e + n[1] * h, dz = uz * c + vz * e + n[2] * h, g = 1;
            for (int m = 0; m < boxes; m++) { float t = hitbox(box + m * 7, x, y, z, dx, dy, dz, 2.2f); if (t >= 0) { float w = 1 - t / 2.2f; g = fminf(g, 1 - box[m * 7 + 6] * w); } } sky += g;
        }
        out[j * nu + i] = lamp[4] * key / rays + (1 - lamp[4]) * sky / air;
    }
}

static inline float band(float v, float a, float b, float e) { float p = (v - a) / e + 0.5f, q = (b - v) / e + 0.5f; p = p < 0 ? 0 : p > 1 ? 1 : p; q = q < 0 ? 0 : q > 1 ? 1 : q; return p * q; }
void sala_sun(const float *o, const float *du, const float *dv, int nu, int nv, const float *box, int boxes, const float *win, int wins, const float *sun, float *out) {
    for (int j = 0; j < nv; j++) for (int i = 0; i < nu; i++) {
        float a = (i + 0.5f) / nu, b = (j + 0.5f) / nv, x = o[0] + du[0] * a + dv[0] * b, y = o[1] + du[1] * a + dv[1] * b, z = o[2] + du[2] * a + dv[2] * b + 0.004f, r = 0;
        for (int k = 0; k < wins; k++) {
            const float *w = win + k * 9; float det = sun[0] * -w[3] + sun[1] * w[2]; if (fabsf(det) < 0.05f) continue;
            float px = w[0] - x, py = w[1] - y, t = (px * -w[3] + py * w[2]) / det; if (t < 0.02f || t > 14) continue;
            float s = (x + sun[0] * t - w[0]) * w[2] + (y + sun[1] * t - w[1]) * w[3], h = z + sun[2] * t - w[4], e = 0.02f + 0.022f * t, half = w[5] / 2;
            float g = band(s, -half * w[8] + 0.06f, half * w[8] - 0.06f, e) * band(h, 0.07f, w[6] - 0.07f, e) * (1 - 0.8f * band(s, -0.05f, 0.05f, e)) * (1 - 0.7f * band(h, w[6] * 0.66f - 0.02f, w[6] * 0.66f + 0.02f, e)); if (g < 0.01f) continue;
            // Due raggi vicini bastano per un bordo morbido dietro ai mobili.
            float open = 0; for (int q = 0; q < 6; q++) { float u = ((q % 3) - 1) * 0.02f, v = (q / 3 - 0.5f) * 0.03f, dx = sun[0] + u * w[2], dy = sun[1] + u * w[3], dz = sun[2] + v, f = 1; for (int m = 0; m < boxes && f > 0.01f; m++) if (hitbox(box + m * 7, x, y, z, dx, dy, dz, t) >= 0) f *= 1 - box[m * 7 + 6]; open += f / 6; }
            float n = g * open * w[7]; if (n > r) r = n;
        }
        out[j * nu + i] = r;
    }
}

// MARK: la bolla dell'onda
/* La superficie dove f vale `level`, dentro la sola aria della stanza. index e f: griglia con un bordo di una cella, index -1 dove non c'e' aria. up: 1 o 2, punti per lato. v: xyz e normale per vertice (altezza in mezzo, come nella scena), t: triangoli. Rende i vertici, -1 se non c'e' posto. */
int sala_shell(const int32_t *index, int nx, int ny, int nz, int up, const double *org, const double *h, const float *F, float level, float *work, int32_t *ids, float *v, int vmax, int32_t *t, int tmax, int *nt) {
    const int X = nx + 2, Y = ny + 2, Z = nz + 2, A = up == 2 ? 2 * (nx + 1) : X, B = up == 2 ? 2 * (ny + 1) : Y, C = up == 2 ? 2 * (nz + 1) : Z, AB = A * B; const double grain = up == 2 ? 0.5 : 1, lead = up == 2 ? 0.25 : 0.5; float *G = work; int nv = 0, n3 = 0; *nt = 0;
    if (up != 2) for (int q = 0; q < X * Y * Z; q++) G[q] = F[q] - level;
    // Il doppio dei punti per lato, sfumati: la superficie viene liscia.
    else for (int k = 0; k < C; k++) { const int c = k >> 1; const float w = k & 1 ? 0.75f : 0.25f; for (int j = 0; j < B; j++) { const int b = j >> 1; const float u = j & 1 ? 0.75f : 0.25f; const float *q0 = F + X * (b + Y * c), *q1 = q0 + X, *q2 = q0 + X * Y, *q3 = q2 + X; float *o = G + A * (j + B * k);
        float l = 0; for (int i = 0; i < X; i++) { const float r = (q0[i] * (1 - u) + q1[i] * u) * (1 - w) + (q2[i] * (1 - u) + q3[i] * u) * w - level; if (i) { o[2 * i - 2] = l * 0.75f + r * 0.25f; o[2 * i - 1] = l * 0.25f + r * 0.75f; } l = r; } } }
    const double side[3] = {nx * h[0], ny * h[1], nz * h[2]};
    for (int k = 0; k + 1 < C; k++) for (int j = 0; j + 1 < B; j++) { const float *g = G + A * (j + B * k); int32_t *id = ids + A * (j + B * k); for (int i = 0; i + 1 < A; i++) {
        const float e[8] = {g[i], g[i + 1], g[i + A], g[i + A + 1], g[i + AB], g[i + AB + 1], g[i + AB + A], g[i + AB + A + 1]}; int m = 0; for (int s = 0; s < 8; s++) m |= (e[s] > 0) << s; id[i] = -1; if (m == 0 || m == 255) continue;
        float c[3] = {0, 0, 0}; int n = 0; for (int a = 0; a < 8; a++) for (int s = 0; s < 3; s++) { const int b = a | (1 << s); if (b == a || (e[a] > 0) == (e[b] > 0)) continue; const float f = e[a] / (e[a] - e[b]); for (int d = 0; d < 3; d++) c[d] += d == s ? f : (float)((a >> d) & 1); n++; }
        double w[3]; const int at[3] = {i, j, k}; int near[3]; for (int d = 0; d < 3; d++) { w[d] = ((at[d] + c[d] / n) * grain - lead) * h[d]; const int most = d == 0 ? nx : d == 1 ? ny : nz; near[d] = (int)floor(w[d] / h[d]) + 1; if (near[d] < 1) near[d] = 1; if (near[d] > most) near[d] = most; w[d] = w[d] < 0 ? 0 : w[d] > side[d] ? side[d] : w[d]; }
        const int own = near[0] + X * (near[1] + Y * near[2]);
        // Appena dentro un mobile il punto torna sulla sua faccia: il bordo segue il mobile invece di finire a dentelli.
        if (index[own] < 0) { const int hop[3] = {1, X, X * Y}; int bd = -1; double bw = 0, best = 1e9; for (int d = 0; d < 3; d++) for (int s = -1; s <= 1; s += 2) { if (index[own + s * hop[d]] < 0) continue; const double face = (near[d] - (s < 0 ? 1 : 0)) * h[d], gap = fabs(w[d] - face); if (gap < best && gap < 0.8 * h[d]) { best = gap; bd = d; bw = face; } } if (bd < 0) continue; w[bd] = bw; }
        if (nv >= vmax) return -1;
        const float fx = c[0] / n, fy = c[1] / n, fz = c[2] / n;
        float N[3] = {((e[1] - e[0]) * (1 - fy) + (e[3] - e[2]) * fy) * (1 - fz) + ((e[5] - e[4]) * (1 - fy) + (e[7] - e[6]) * fy) * fz, ((e[2] - e[0]) * (1 - fx) + (e[3] - e[1]) * fx) * (1 - fz) + ((e[6] - e[4]) * (1 - fx) + (e[7] - e[5]) * fx) * fz, ((e[4] - e[0]) * (1 - fx) + (e[5] - e[1]) * fx) * (1 - fy) + ((e[6] - e[2]) * (1 - fx) + (e[7] - e[3]) * fx) * fy};
        float l = 0; for (int d = 0; d < 3; d++) { N[d] = (float)(-N[d] / h[d]); l += N[d] * N[d]; } l = l > 0 ? 1 / sqrtf(l) : 0;
        // Come nella scena: x, altezza, y.
        float *o = v + nv * 6; o[0] = (float)(org[0] + w[0]); o[1] = (float)w[2]; o[2] = (float)(org[1] + w[1]); o[3] = N[0] * l; o[4] = N[2] * l; o[5] = N[1] * l; id[i] = nv++;
    } }
    const int off[3] = {1, A, AB};
    for (int k = 1; k + 1 < C; k++) for (int j = 1; j + 1 < B; j++) for (int i = 1; i + 1 < A; i++) { const int q = i + A * (j + B * k); const int s = G[q] > 0; for (int d = 0; d < 3; d++) {
        if ((G[q + off[d]] > 0) == s) continue; const int u = off[(d + 1) % 3], w = off[(d + 2) % 3], a = ids[q], b = ids[q - u], c = ids[q - u - w], e = ids[q - w]; if (a < 0 || b < 0 || c < 0 || e < 0) continue; if (n3 + 6 > tmax) return -1;
        const int32_t f[6] = {a, b, c, a, c, e}, r[6] = {a, c, b, a, e, c}; memcpy(t + n3, s ? r : f, sizeof f); n3 += 6;
    } }
    *nt = n3; return nv;
}
