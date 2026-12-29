#ifndef SALA_ENGINE_H
#define SALA_ENGINE_H
#include <stdint.h>
/* Onde nella stanza (FDTD). nb: 6 vicini per cella (+x -x +y -y +z -z), M = cella finta. h: lati della cella. K: somma dei pesi dei lati aperti.
   La sorgente e' sparsa su ns celle coi pesi sw, ogni punto d'ascolto e' la media pesata di 4 celle. Restituisce re/im [nrec*nf] riferiti a 1 m in campo libero. */
int sala_run(int M, const int32_t *nb, const float *K, const float *loss, int nq, const int32_t *odd, const float *ow, const double *h, int ns, const int32_t *src, const float *sw, int nrec, const int32_t *rec, const float *rw, int nf, const double *freq, double T, float *re, float *im, const volatile int32_t *stop);
int sala_run4(int M, const int32_t *nb, const float *K, const float *loss, int nq, const int32_t *odd, const float *ow, const double *h, int ns, const int32_t *src, const float *sw, int nrec, const int32_t *rec, const float *rw, int nf, const double *freq, double T, float *const *re, float *const *im, const volatile int32_t *stop);
/* odd: celle tagliate da un mobile, da un muro o da un soffitto ribassato. ow: 6 pesi per cella da aggiungere a quelli normali. */
/* Un colpo solo dalle sorgenti: pressione nelle celle rec ogni `every` passi, out [frames*nrec]. Restituisce i secondi tra due immagini, 0 se fallisce. */
double sala_movie(int M, const int32_t *nb, const float *K, const float *loss, int nq, const int32_t *odd, const float *ow, const double *h, int nsrc, const int32_t *src, const float *sw, int nrec, const int32_t *rec, int every, int frames, float *out);
/* Passo di tempo per celle di lati h. */
double sala_dt(const double *h);
/* La superficie dove f vale level, per la bolla del suono. */
int sala_shell(const int32_t *index, int nx, int ny, int nz, int up, const double *org, const double *h, const float *F, float level, float *work, int32_t *ids, float *v, int vmax, int32_t *t, int tmax, int *nt);
void sala_fft(double *re, double *im, int n, int inverse);
#endif

/// Luce su un piano: `box` ha 7 numeri per blocco (minimo xyz, massimo xyz, quanto è pieno). `lamp` è centro xyz, lato, forza da 0 a 1.
/// Sole che entra dalle finestre. Ogni finestra: x, y, direzione x e y del muro, sotto, larghezza, altezza, quanto passa, metà aperta.
void sala_sun(const float *origin, const float *du, const float *dv, int nu, int nv, const float *box, int boxes, const float *win, int wins, const float *sun, float *out);
void sala_light(const float *origin, const float *du, const float *dv, const float *normal, int nu, int nv, const float *box, int boxes, const float *lamp, int rays, int air, float *out);
