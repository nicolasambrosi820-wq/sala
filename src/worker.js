import { solve } from './engine.js';
onmessage = e => { const { id, room, listener, subZ, mainZ } = e.data; try { const r = solve(room, listener, subZ, mainZ); postMessage({ id, r }, [r.re.buffer, r.im.buffer]); } catch (x) { postMessage({ id, err: String(x) }); } };
