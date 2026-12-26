#include "engine.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>
int sala_run(int M, const int32_t *nb, const float *K, const float *loss, double dx, int src, int nrec, const int32_t *rec, int nf, const double *freq, double T, float *re, float *im, const volatile int32_t *stop) {
    const double L = 1.0 / sqrt(3.0), dt = dx * L / 343.0, sg = 0.0009, t0 = 5 * sg;
    const int steps = (int)ceil(T / dt); int dec = (int)floor(0.00125 / dt); if (dec < 1) dec = 1;
    float *a = calloc(M + 1, 4), *b = calloc(M + 1, 4), *c = calloc(M + 1, 4), *c0 = malloc(M * 4), *c1 = malloc(M * 4), *c2 = malloc(M * 4), *cs = malloc(nf * 4), *sn = malloc(nf * 4);
    double *sr = calloc(nf, 8), *si = calloc(nf, 8); int ok = 1;
    if (!a || !b || !c || !c0 || !c1 || !c2 || !cs || !sn || !sr || !si) { ok = 0; goto end; }
    for (int m = 0; m < M; m++) { float d = 1.f / (1.f + loss[m]); c0[m] = d / 3.f; c1[m] = (2.f - K[m] / 3.f) * d; c2[m] = (loss[m] - 1.f) * d; }
    for (int n = 0; n < (int)ceil(10 * sg / dt); n++) { double t = n * dt, u = (t - t0) / sg, s = -u * exp(-u * u / 2); for (int f = 0; f < nf; f++) { double w = 2 * M_PI * freq[f] * t; sr[f] += s * cos(w); si[f] -= s * sin(w); } }
    memset(re, 0, sizeof(float) * nrec * nf); memset(im, 0, sizeof(float) * nrec * nf);
    for (int n = 0; n < steps; n++) {
        if (stop && *stop) { ok = 0; break; }
        const double t = n * dt; const int32_t *q = nb;
        for (int m = 0; m < M; m++, q += 6) c[m] = c0[m] * (b[q[0]] + b[q[1]] + b[q[2]] + b[q[3]] + b[q[4]] + b[q[5]]) + c1[m] * b[m] + c2[m] * a[m];
        if (t < 10 * sg) { double u = (t - t0) / sg; c[src] += (float)(-u * exp(-u * u / 2)); }
        c[M] = 0; float *o = a; a = b; b = c; c = o;
        if (n % dec == 0) {
            const double u = t / T, win = u < .7 ? 1 : .5 + .5 * cos(M_PI * (u - .7) / .3), tt = t + dt;
            for (int f = 0; f < nf; f++) { double w = 2 * M_PI * freq[f] * tt; cs[f] = (float)(cos(w) * win); sn[f] = (float)(sin(w) * win); }
            for (int r = 0; r < nrec; r++) { const float p = b[rec[r]]; float *R = re + r * nf, *I = im + r * nf; for (int f = 0; f < nf; f++) { R[f] += p * cs[f]; I[f] -= p * sn[f]; } }
        }
    }
    if (ok) { const double ref = dx * 3 / (4 * M_PI); for (int r = 0; r < nrec; r++) for (int f = 0; f < nf; f++) { const int o = r * nf + f; const double x = re[o] * (double)dec, y = im[o] * (double)dec, d = (sr[f] * sr[f] + si[f] * si[f]) * ref; re[o] = (float)((x * sr[f] + y * si[f]) / d); im[o] = (float)((y * sr[f] - x * si[f]) / d); } }
end:
    free(a); free(b); free(c); free(c0); free(c1); free(c2); free(cs); free(sn); free(sr); free(si); return ok;
}
/* Quattro ascoltatori in un colpo solo: ogni cella tiene quattro pressioni vicine in memoria, cosi' costa quasi come uno. */
typedef float v4 __attribute__((vector_size(16)));
int sala_run4(int M, const int32_t *nb, const float *K, const float *loss, double dx, const int32_t *src, int nrec, const int32_t *rec, int nf, const double *freq, double T, float *const *re, float *const *im, const volatile int32_t *stop) {
    const double L = 1.0 / sqrt(3.0), dt = dx * L / 343.0, sg = 0.0009, t0 = 5 * sg;
    const int steps = (int)ceil(T / dt); int dec = (int)floor(0.00125 / dt); if (dec < 1) dec = 1;
    const size_t cell = (size_t)(M + 1) * sizeof(v4), out = (size_t)nrec * nf * sizeof(v4); void *A = 0, *B = 0, *C = 0, *RR = 0, *II = 0; int ok = 1;
    float *c0 = malloc(M * 4), *c1 = malloc(M * 4), *c2 = malloc(M * 4), *cs = malloc(nf * 4), *sn = malloc(nf * 4); double *sr = calloc(nf, 8), *si = calloc(nf, 8);
    if (posix_memalign(&A, 64, cell) || posix_memalign(&B, 64, cell) || posix_memalign(&C, 64, cell) || posix_memalign(&RR, 64, out) || posix_memalign(&II, 64, out) || !c0 || !c1 || !c2 || !cs || !sn || !sr || !si) { ok = 0; goto end; }
    memset(A, 0, cell); memset(B, 0, cell); memset(C, 0, cell); memset(RR, 0, out); memset(II, 0, out);
    {
        v4 *a = A, *b = B, *c = C, *Rr = RR, *Ii = II;
        for (int m = 0; m < M; m++) { float d = 1.f / (1.f + loss[m]); c0[m] = d / 3.f; c1[m] = (2.f - K[m] / 3.f) * d; c2[m] = (loss[m] - 1.f) * d; }
        for (int n = 0; n < (int)ceil(10 * sg / dt); n++) { double t = n * dt, u = (t - t0) / sg, s = -u * exp(-u * u / 2); for (int f = 0; f < nf; f++) { double w = 2 * M_PI * freq[f] * t; sr[f] += s * cos(w); si[f] -= s * sin(w); } }
        for (int n = 0; n < steps; n++) {
            if (stop && *stop) { ok = 0; break; }
            const double t = n * dt; const int32_t *q = nb;
            for (int m = 0; m < M; m++, q += 6) c[m] = c0[m] * (b[q[0]] + b[q[1]] + b[q[2]] + b[q[3]] + b[q[4]] + b[q[5]]) + c1[m] * b[m] + c2[m] * a[m];
            if (t < 10 * sg) { double u = (t - t0) / sg; float g = (float)(-u * exp(-u * u / 2)); for (int k = 0; k < 4; k++) c[src[k]][k] += g; }
            c[M] = (v4){0, 0, 0, 0}; v4 *o = a; a = b; b = c; c = o;
            if (n % dec == 0) {
                const double u = t / T, win = u < .7 ? 1 : .5 + .5 * cos(M_PI * (u - .7) / .3), tt = t + dt;
                for (int f = 0; f < nf; f++) { double w = 2 * M_PI * freq[f] * tt; cs[f] = (float)(cos(w) * win); sn[f] = (float)(sin(w) * win); }
                for (int r = 0; r < nrec; r++) { const v4 p = b[rec[r]]; v4 *R = Rr + (size_t)r * nf, *I = Ii + (size_t)r * nf; for (int f = 0; f < nf; f++) { R[f] += p * cs[f]; I[f] -= p * sn[f]; } }
            }
        }
        if (ok) { const double ref = dx * 3 / (4 * M_PI); for (int f = 0; f < nf; f++) { const float d = (float)(dec / ((sr[f] * sr[f] + si[f] * si[f]) * ref)), x = (float)sr[f] * d, y = (float)si[f] * d; for (int r = 0; r < nrec; r++) { const size_t o = (size_t)r * nf + f; const v4 P = Rr[o], Q = Ii[o], X = P * x + Q * y, Y = Q * x - P * y; for (int k = 0; k < 4; k++) { re[k][o] = X[k]; im[k][o] = Y[k]; } } } }
    }
end:
    free(A); free(B); free(C); free(RR); free(II); free(c0); free(c1); free(c2); free(cs); free(sn); free(sr); free(si); return ok;
}
void sala_fft(double *re, double *im, int n, int inverse) {
    for (int i = 1, j = 0; i < n; i++) { int b = n >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { double t = re[i]; re[i] = re[j]; re[j] = t; t = im[i]; im[i] = im[j]; im[j] = t; } }
    double *wr = malloc(sizeof(double) * (n / 2 + 1)), *wi = malloc(sizeof(double) * (n / 2 + 1)); if (!wr || !wi) { free(wr); free(wi); return; }
    for (int k = 0; k < n / 2; k++) { double a = 2 * M_PI * k / n * (inverse ? 1 : -1); wr[k] = cos(a); wi[k] = sin(a); }
    for (int l = 2; l <= n; l <<= 1) { const int h = l >> 1, s = n / l; for (int i = 0; i < n; i += l) for (int k = 0; k < h; k++) { const int p = i + k, q = p + h; const double ur = wr[k * s], ui = wi[k * s], tr = re[q] * ur - im[q] * ui, ti = re[q] * ui + im[q] * ur; re[q] = re[p] - tr; im[q] = im[p] - ti; re[p] += tr; im[p] += ti; } }
    if (inverse) for (int i = 0; i < n; i++) { re[i] /= n; im[i] /= n; }
    free(wr); free(wi);
}
double sala_movie(int M, const int32_t *nb, const float *K, const float *loss, double dx, int nsrc, const int32_t *src, int nrec, const int32_t *rec, int every, int frames, float *out) {
    const double L = 1.0 / sqrt(3.0), dt = dx * L / 343.0, sg = 0.0009, t0 = 5 * sg; if (every < 1) every = 1;
    float *a = calloc(M + 1, 4), *b = calloc(M + 1, 4), *c = calloc(M + 1, 4), *c0 = malloc(M * 4), *c1 = malloc(M * 4), *c2 = malloc(M * 4); double r = 0;
    if (a && b && c && c0 && c1 && c2) {
        for (int m = 0; m < M; m++) { float d = 1.f / (1.f + loss[m]); c0[m] = d / 3.f; c1[m] = (2.f - K[m] / 3.f) * d; c2[m] = (loss[m] - 1.f) * d; }
        for (int n = 0; n < frames * every; n++) {
            const double t = n * dt; const int32_t *q = nb;
            for (int m = 0; m < M; m++, q += 6) c[m] = c0[m] * (b[q[0]] + b[q[1]] + b[q[2]] + b[q[3]] + b[q[4]] + b[q[5]]) + c1[m] * b[m] + c2[m] * a[m];
            if (t < 10 * sg) { double u = (t - t0) / sg; for (int s = 0; s < nsrc; s++) c[src[s]] += (float)(-u * exp(-u * u / 2)); }
            c[M] = 0; float *o = a; a = b; b = c; c = o;
            if (n % every == 0) for (int k = 0; k < nrec; k++) out[(size_t)(n / every) * nrec + k] = b[rec[k]];
        }
        r = dt * every;
    }
    free(a); free(b); free(c); free(c0); free(c1); free(c2); return r;
}

// MARK: luce morbida
static inline float hitbox(const float *b, float ox, float oy, float oz, float dx, float dy, float dz, float far) {
    float ix = 1.0f / (fabsf(dx) < 1e-7f ? 1e-7f : dx), iy = 1.0f / (fabsf(dy) < 1e-7f ? 1e-7f : dy), iz = 1.0f / (fabsf(dz) < 1e-7f ? 1e-7f : dz);
    float a = (b[0] - ox) * ix, c = (b[3] - ox) * ix, t0 = fminf(a, c), t1 = fmaxf(a, c); a = (b[1] - oy) * iy; c = (b[4] - oy) * iy; t0 = fmaxf(t0, fminf(a, c)); t1 = fminf(t1, fmaxf(a, c));
    a = (b[2] - oz) * iz; c = (b[5] - oz) * iz; t0 = fmaxf(t0, fminf(a, c)); t1 = fminf(t1, fmaxf(a, c)); return t1 > fmaxf(t0, 0.0f) && t0 < far ? fmaxf(t0, 0.0f) : -1.0f;
}
void sala_light(const float *o, const float *du, const float *dv, const float *n, int nu, int nv, const float *box, int boxes, const float *lamp, int rays, int air, float *out) {
    // Base per i raggi verso l'aria.
    float tx = fabsf(n[2]) > 0.5f ? 1 : 0, tz = fabsf(n[2]) > 0.5f ? 0 : 1, ux = -n[1] * tz, uy = n[0] * tz - n[2] * tx, uz = n[1] * tx, l = sqrtf(ux * ux + uy * uy + uz * uz); ux /= l; uy /= l; uz /= l; float vx = n[1] * uz - n[2] * uy, vy = n[2] * ux - n[0] * uz, vz = n[0] * uy - n[1] * ux;
    for (int j = 0; j < nv; j++) for (int i = 0; i < nu; i++) {
        float a = (i + 0.5f) / nu, b = (j + 0.5f) / nv, x = o[0] + du[0] * a + dv[0] * b + n[0] * 0.004f, y = o[1] + du[1] * a + dv[1] * b + n[1] * 0.004f, z = o[2] + du[2] * a + dv[2] * b + n[2] * 0.004f;
        // Rumore ordinato: cambia da punto a punto e sparisce con una sfocatura leggera.
        float s0 = fmodf(52.9829189f * fmodf(0.06711056f * i + 0.00583715f * j, 1.0f), 1.0f), s1 = fmodf(s0 * 7.13f + 0.37f, 1.0f), key = 0, sky = 0;
        for (int k = 0; k < rays; k++) {
            float p = fmodf(s0 + k * 0.754877666f, 1.0f) - 0.5f, q = fmodf(s1 + k * 0.569840291f, 1.0f) - 0.5f, dx = lamp[0] + p * lamp[3] - x, dy = lamp[1] + q * lamp[3] - y, dz = lamp[2] - z, d = sqrtf(dx * dx + dy * dy + dz * dz), g = 1; dx /= d; dy /= d; dz /= d;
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
