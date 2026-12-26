#ifndef SALA_ENGINE_H
#define SALA_ENGINE_H
#include <stdint.h>
/* Onde nella stanza (FDTD). nb: 6 vicini per cella, M = cella finta. Restituisce re/im [nrec*nf] riferiti a 1 m in campo libero. */
int sala_run(int M, const int32_t *nb, const float *K, const float *loss, double dx, int src, int nrec, const int32_t *rec, int nf, const double *freq, double T, float *re, float *im, const volatile int32_t *stop);
int sala_run4(int M, const int32_t *nb, const float *K, const float *loss, double dx, const int32_t *src, int nrec, const int32_t *rec, int nf, const double *freq, double T, float *const *re, float *const *im, const volatile int32_t *stop);
/* Un colpo solo dalle sorgenti: pressione nelle celle rec ogni `every` passi, out [frames*nrec]. Restituisce i secondi tra due immagini, 0 se fallisce. */
double sala_movie(int M, const int32_t *nb, const float *K, const float *loss, double dx, int nsrc, const int32_t *src, int nrec, const int32_t *rec, int every, int frames, float *out);
void sala_fft(double *re, double *im, int n, int inverse);
#endif

/// Luce su un piano: `box` ha 7 numeri per blocco (minimo xyz, massimo xyz, quanto è pieno). `lamp` è centro xyz, lato, forza da 0 a 1.
/// Sole che entra dalle finestre. Ogni finestra: x, y, direzione x e y del muro, sotto, larghezza, altezza, quanto passa, metà aperta.
void sala_sun(const float *origin, const float *du, const float *dv, int nu, int nv, const float *box, int boxes, const float *win, int wins, const float *sun, float *out);
void sala_light(const float *origin, const float *du, const float *dv, const float *normal, int nu, int nv, const float *box, int boxes, const float *lamp, int rays, int air, float *out);
