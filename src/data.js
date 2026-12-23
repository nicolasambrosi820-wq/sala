// Assorbimento tipico a 125 Hz (valori da manuale, indicativi). look: colore e tipo di superficie
export const MATS = {
  muro: { n: 'Muro intonacato', a: .02, c: '#faf8f4' }, mattone: { n: 'Mattone o cemento', a: .01, c: '#c98f74', t: 'brick' },
  gesso: { n: 'Cartongesso', a: .25, c: '#fbfbfa' }, vetro: { n: 'Finestra o vetro', a: .2, c: '#cfe6f2', glass: 1 },
  legno: { n: 'Pannelli di legno', a: .28, c: '#c79c6b', t: 'wood' }, parquet: { n: 'Parquet', a: .12, c: '#dcc3a0', t: 'wood' },
  piastrelle: { n: 'Piastrelle', a: .01, c: '#e6e7e6', t: 'tile' }, moquette: { n: 'Moquette o tappeto', a: .04, c: '#cfd2d6', t: 'cloth' },
  tenda: { n: 'Tenda pesante', a: .1, c: '#b9c0cc', t: 'cloth' }, trappola: { n: 'Pannelli per bassi', a: .6, c: '#7d848e', t: 'cloth' },
  aperto: { n: 'Aperto', a: .99, c: '#ffffff', open: 1 },
};
// Misure in mm. f3: limite basso dichiarato (±3 dB, salvo quando la scheda dà solo -6 dB)
const s = (b, m, h, w, d, f3, dr) => ({ b, m, h, w, d, f3, dr });
export const SPEAKERS = [
  s('B&W', '685 S2', 345, 190, 324, 52, [[25, .82], [165, .4]]), s('B&W', '686 S2', 315, 160, 229, 62, [[25, .82], [130, .5]]),
  s('B&W', '683 S2', 985, 190, 364, 52, [[25, .93], [150, .8], [165, .6], [165, .4]]), s('B&W', '685', 340, 198, 331, 49, [[25, .82], [165, .4]]),
  s('B&W', '686', 265, 170, 284, 55, [[25, .82], [130, .4]]), s('B&W', '684', 985, 198, 340, 44, [[25, .93], [165, .79], [165, .59]]),
  s('B&W', '703 S2', 990, 200, 300, 46, [[25, .93], [150, .8], [165, .6], [165, .4]]),
  s('KEF', 'Q150', 303, 180, 278, 51, [[130, .5]]), s('KEF', 'Q350', 358, 210, 306, 63, [[165, .5]]), s('KEF', 'Q550', 873, 180, 278, 58, [[130, .75], [130, .9], [130, .58], [130, .42]]),
  s('KEF', 'Q750', 923, 210, 306, 48, [[165, .73], [165, .91], [165, .54], [165, .36]]), s('KEF', 'LS50 Meta', 302, 200, 280, 58, [[130, .5]]),
  s('Yamaha', 'HS5', 285, 170, 222, 74, [[25, .8], [127, .38]]), s('Yamaha', 'HS7', 332, 210, 284, 55, [[25, .8], [165, .38]]), s('Yamaha', 'HS8', 390, 250, 334, 47, [[25, .8], [203, .37]]),
  s('Generica', 'Da scaffale piccola', 260, 160, 200, 70, [[25, .8], [130, .38]]), s('Generica', 'Da scaffale grande', 380, 220, 300, 48, [[25, .82], [165, .4]]), s('Generica', 'Da pavimento', 1000, 200, 320, 40, [[25, .92], [165, .77], [165, .58]]),
];
const u = (b, m, h, w, d, f3, inch, ord = 2) => ({ b, m, h, w, d, f3, ord, dr: [[inch * 25.4, .5]] });
export const SUBS = [
  u('SVS', 'SB-1000 Pro', 343, 330, 353, 20, 12), u('SVS', 'PB-1000 Pro', 480, 381, 488, 17, 12, 4), u('SVS', 'SB-2000 Pro', 371, 361, 396, 19, 12), u('SVS', 'SB-3000', 396, 386, 452, 18, 13),
  u('B&W', 'ASW610XP', 310, 310, 373, 25, 10), u('Yamaha', 'HS8S', 350, 300, 389, 30, 8, 4), u('Generica', 'Sub da 10 pollici', 380, 340, 380, 30, 10),
];
export const DRIVERS = [
  { n: 'Eminence LAB 12', fs: 22, qts: .38, qes: .39, vas: 125.2, re: 4.29, sd: 506.7, xmax: 13, pe: 400 },
];
export const FURN = {
  letto: { n: 'Letto', w: 1.0, d: 2.0, h: .5 }, lettoM: { n: 'Letto doppio', w: 1.7, d: 2.05, h: .5 }, scrivania: { n: 'Scrivania', w: 1.3, d: .65, h: .74 },
  armadio: { n: 'Armadio', w: 1.2, d: .6, h: 2.1, solid: 1 }, divano: { n: 'Divano', w: 1.9, d: .9, h: .75 }, libreria: { n: 'Libreria', w: .9, d: .32, h: 1.9, solid: 1 }, mobile: { n: 'Mobile TV', w: 1.5, d: .42, h: .45, solid: 1 }, tappeto: { n: 'Tappeto', w: 2, d: 1.4, h: .02 },
};
export const SHAPES = {
  rett: { n: 'Rettangolo', p: (a, b) => [[0, 0], [a, 0], [a, b], [0, b]] }, elle: { n: 'A L', p: (a, b) => [[0, 0], [a, 0], [a, b * .55], [a * .55, b * .55], [a * .55, b], [0, b]] },
  trap: { n: 'Trapezio', p: (a, b) => [[0, 0], [a, 0], [a * .8, b], [0, b]] }, ti: { n: 'A T', p: (a, b) => [[0, 0], [a, 0], [a, b * .5], [a * .72, b * .5], [a * .72, b], [a * .28, b], [a * .28, b * .5], [0, b * .5]] },
  bow: { n: 'Angolo tagliato', p: (a, b) => [[0, 0], [a, 0], [a, b * .7], [a * .75, b], [0, b]] },
};
export const initial = () => ({
  room: { poly: [[0, 0], [4, 0], [4, 3], [0, 3]], ceiling: { type: 'flat', h: 3, hLow: 1.6, dir: 'x' }, mat: { walls: ['muro', 'muro', 'muro', 'muro'], floor: 'parquet', ceiling: 'muro' }, furniture: [{ k: 'lettoM', x: 2.96, y: 2.1, r: 1 }, { k: 'mobile', x: 1.5, y: .28, r: 0 }] },
  spk: { model: SPEAKERS[0], z: .6, color: 'nero', at: [{ x: .4, y: .35 }, { x: 2.6, y: .35 }] },
  sub: { model: null, color: 'legno', at: [{ x: 3.7, y: .35 }] }, listener: { x: 1.5, y: 2.3, z: 1.05 },
  driver: { ...DRIVERS[0] }, box: { type: 'closed', w: 40, h: 45, d: 40, t: 2.2, loss: 5, fb: 22, dia: 10, watt: 200 },
  xo: { on: true, type: 'lr4', fc: 80, gain: 0, delay: 0, invert: false }, pas: { type: 'lr2', fc: 2500, r: 8 }, eq: { on: false, bands: [] }, meas: null, ref: null,
});
