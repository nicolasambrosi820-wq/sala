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
