// Synthesises every sound in the game. Usage: node make_audio.mjs <outDir> [name]
import fs from 'node:fs'; import path from 'node:path';
const out = process.argv[2], only = process.argv[3], SR = 32000;
let seed = 7; const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296) * 2 - 1;
const buf = s => new Float32Array(Math.round(s * SR));
function lp(x, fc) { let y = 0; const o = new Float32Array(x.length); for (let i = 0; i < x.length; i++) { const f = typeof fc === 'function' ? fc(i / SR) : fc; y += (1 - Math.exp(-6.2832 * f / SR)) * (x[i] - y); o[i] = y; } return o; }
const hp = (x, f) => { const l = lp(x, f); return x.map((v, i) => v - l[i]); };
const noise = s => buf(s).map(() => rnd());
const map = (x, f) => x.map((v, i) => f(v, i / SR));
const mix = (...a) => { const o = new Float32Array(Math.max(...a.map(x => x.length))); for (const x of a) for (let i = 0; i < x.length; i++) o[i] += x[i]; return o; };
function loopify(x, fade) { const n = Math.round(fade * SR), L = x.length - n, o = x.slice(0, L); for (let i = 0; i < n; i++) { const k = i / n; o[i] = x[i] * Math.sqrt(k) + x[L + i] * Math.sqrt(1 - k); } return o; }
function reverb(x, wet, tail = 2.2, sp = 0) { const o = new Float32Array(x.length + tail * SR | 0); for (const [d, g] of [[1557, .84], [1617, .83], [1491, .85], [1422, .845], [1277, .86], [1356, .85]]) { const D = d + sp, b = new Float32Array(D); let l = 0; for (let i = 0; i < o.length; i++) { const r = b[i % D]; l = r * .6 + l * .4; b[i % D] = (x[i] || 0) + l * g; o[i] += r / 6; } } for (const D of [225 + sp, 556 + sp]) { const b = new Float32Array(D); for (let i = 0; i < o.length; i++) { const r = b[i % D], v = o[i] + r * .5; b[i % D] = v; o[i] = r - v * .5; } } for (let i = 0; i < o.length; i++) o[i] = o[i] * wet + (x[i] || 0) * (1 - wet * .4); return o; }
function save(name, chans, peak = .8) { const n = Math.min(...chans.map(c => c.length)); let m = 0; for (const c of chans) for (let i = 0; i < n; i++) m = Math.max(m, Math.abs(c[i])); const k = peak / m, C = chans.length, b = Buffer.alloc(44 + n * C * 2); b.write('RIFF', 0); b.writeUInt32LE(36 + n * C * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(C, 22); b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * C * 2, 28); b.writeUInt16LE(C * 2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * C * 2, 40); for (let i = 0; i < n; i++) for (let c = 0; c < C; c++) b.writeInt16LE(Math.round(chans[c][i] * k * 32767), 44 + (i * C + c) * 2); fs.writeFileSync(path.join(out, name + '.wav'), b); console.log(name, (n / SR).toFixed(1) + 's'); }
const bell = (f, s, d) => map(buf(s), (_, t) => [[1, 1, 1], [2.01, .55, .7], [2.76, .4, .5], [4.07, .25, .3], [5.43, .14, .2]].reduce((a, [r, g, k]) => a + g * Math.sin(6.2832 * f * r * t) * Math.exp(-t / (d * k)), 0) * Math.min(1, t * 400));
const st = (f) => [f(0), f(1)];
const J = {
 sea() { save('sea', st(() => { const a = lp(noise(18), 420), b = hp(lp(noise(18), 2600), 500); const p = rnd() * 3; return loopify(map(mix(map(a, v => v * 5), map(b, (v, t) => v * .8 * Math.pow(.5 + .5 * Math.sin(t * .7 + p), 3))), (v, t) => v * (.65 + .35 * Math.sin(t * .47 + p))), 3); }), .6); },
 wind() { save('wind', st(() => { const p = rnd() * 6; const n = noise(17); const a = lp(lp(n, t => 330 + 210 * Math.sin(t * .6 + p) + 90 * Math.sin(t * 1.7)), t => 420 + 200 * Math.sin(t * .6 + p)); return loopify(hp(a, 110), 3); }), .6); },
 rain() { save('rain', st(() => { const b = hp(lp(noise(9), 7000), 1100); const d = buf(9); for (let i = 0; i < 1400; i++) { const o = Math.floor((rnd() + 1) / 2 * (d.length - 400)), f = 1800 + 2200 * (rnd() + 1), g = .2 + Math.abs(rnd()) * .5; for (let k = 0; k < 300; k++) d[o + k] += g * Math.sin(k / SR * 6.2832 * f) * Math.exp(-k / 50); } return loopify(mix(map(b, v => v * .5), d), 1.5); }), .5); },
 thunder() { save('thunder', st(() => { const n = noise(6); const a = map(lp(lp(n, t => 80 + 900 * Math.exp(-t * 2.2)), 300), (v, t) => v * Math.min(1, t * 18) * Math.exp(-t * .75) * (1 + .7 * Math.sin(t * 9 + 3 * Math.sin(t * 4)))); return reverb(a, .5); }), .9); },
 dock() { save('dock', st(c => reverb(mix(bell(587.3, 3.2, 1.1), map(new Float32Array(.16 * SR | 0), () => 0), (() => { const o = buf(3.4), b = bell(880, 3.1, .9); for (let i = 0; i < b.length; i++) o[i + .17 * SR | 0] = b[i] * .8; return o; })()), .45, 2, c * 23)), .7); },
 wreck() { save('wreck', st(c => { const imp = map(lp(noise(2.6), t => 260 + 2600 * Math.exp(-t * 9)), (v, t) => v * 3 * Math.exp(-t * 3.2)); const cr = buf(2.6); for (let i = 0; i < 26; i++) { const o = Math.pow(Math.abs(rnd()), 1.6) * 1.5 * SR | 0, f = 140 + 500 * Math.abs(rnd()); for (let k = 0; k < 2600; k++) cr[o + k] += .5 * Math.sin(k / SR * 6.2832 * f * (1 - k / 9000)) * Math.exp(-k / 330) * (1 + .6 * rnd()); } const wash = map(hp(lp(noise(2.6), 3000), 300), (v, t) => v * .9 * Math.sin(Math.min(1, t / 1.2) * 1.57) * Math.exp(-t * 1.1)); return reverb(mix(imp, cr, wash), .35, 1.5, c * 23); }), .9); },
 horn() { save('horn', st(c => { const a = lp(map(buf(2.4), (_, t) => { let v = 0; for (let k = 1; k < 9; k++) v += Math.sin(6.2832 * 98 * k * t * (1 + .002 * c)) / k + .8 * Math.sin(6.2832 * 123.5 * k * t) / k; return v * Math.min(1, t * 7) * Math.min(1, Math.max(0, (2.1 - t) * 5)); }), 620); return reverb(a, .6, 2.4, c * 23); }), .6); },
 raid() { save('raid', st(c => { const a = lp(map(buf(1.8), (_, t) => { let v = 0; for (const f of [73.4, 77.8, 110]) for (let k = 1; k < 7; k++) v += Math.sin(6.2832 * f * k * t) / k; return v * Math.min(1, t * 20) * Math.exp(-t * 1.6); }), 700); return reverb(a, .5, 1.6, c * 23); }), .8); },
 lit() { save('lit', [reverb(map(bell(1174.7, .7, .16), v => v), .4, .8)], .35); },
 click() { save('click', [map(lp(noise(.09), 2400), (v, t) => (v * 2 + .5 * Math.sin(6.2832 * 420 * t)) * Math.exp(-t * 70))], .45); },
 red() { save('red', [reverb(map(buf(.9), (_, t) => (Math.sin(6.2832 * 146.8 * t) + .5 * Math.sin(6.2832 * 220 * t)) * Math.min(1, t * 30) * Math.exp(-t * 4)), .4, .8)], .5); },
 win() { save('win', st(c => { const o = buf(5.5); [293.7, 370, 440, 587.3, 740].forEach((f, i) => { const b = bell(f, 4, 1.5), s = i * .16 * SR | 0; for (let k = 0; k < b.length; k++) o[s + k] += b[k] * .6; }); return reverb(o, .5, 1.5, c * 23); }), .65); },
 lose() { save('lose', st(c => { const o = buf(5); [220, 174.6, 146.8].forEach((f, i) => { const b = bell(f, 3.6, 1.6), s = i * .42 * SR | 0; for (let k = 0; k < b.length; k++) o[s + k] += b[k] * .6; }); return reverb(o, .55, 1.5, c * 23); }), .6); },
 music() {
  const bar = 8, chords = [[38, 57, 62, 65, 69], [34, 58, 62, 65, 69], [41, 57, 60, 64, 67], [36, 55, 60, 62, 67], [38, 57, 62, 65, 72], [31, 58, 62, 65, 70], [33, 57, 61, 64, 67], [38, 57, 62, 64, 69]];
  const mel = [[1, 81, 2.5, 77, 5, 76], [1, 74, 4, 77], [.5, 76, 3, 79, 5.5, 77], [2, 74, 5, 72], [1, 81, 2.5, 84, 5, 81], [1.5, 82, 4, 79], [1, 76, 3.5, 73, 6, 76], [1, 74]];
  const hz = m => 440 * 2 ** ((m - 69) / 12), L = bar * chords.length * SR;
  save('music', st(c => { const o = new Float32Array(L);
   const add = (t0, d, f) => { const s = t0 * SR | 0, n = d * SR | 0; for (let i = 0; i < n; i++) o[(s + i) % L] += f(i / SR, d); };
   chords.forEach((ch, b) => { ch.forEach((m, j) => { const f = hz(m) * (1 + (c ? 1 : -1) * .0012 * (j + 1)), ph = j * 1.3 + c;
     add(b * bar, bar + 3, (t, d) => { const e = Math.min(1, t / 2.6) * Math.min(1, (d - t) / 3); let v = 0; for (let k = 1; k < 6; k++) v += Math.sin(6.2832 * f * k * t + ph * k) / (k * k) * (1 + .3 * Math.sin(t * .8 + k)); return v * e * (j ? .07 : .17); }); });
    [0, 1, 2, 3, 4, 5, 6, 7].forEach(q => { const m = ch[1 + [0, 2, 1, 3, 2, 1, 3, 2][q]] + (q % 4 === 3 ? 12 : 0); add(b * bar + q + rnd() * .012, 3, t => { const f = hz(m); return .075 * (c === q % 2 ? 1 : .6) * Math.min(1, t * 200) * (Math.sin(6.2832 * f * t) * Math.exp(-t * 1.5) + .35 * Math.sin(12.566 * f * t) * Math.exp(-t * 2.6) + .12 * Math.sin(18.85 * f * t) * Math.exp(-t * 4)); }); });
    for (let i = 0; i < mel[b].length; i += 2) add(b * bar + mel[b][i], 5, t => { const f = hz(mel[b][i + 1]); return .15 * Math.min(1, t * 120) * (Math.sin(6.2832 * f * t) * Math.exp(-t * .9) + .4 * Math.sin(12.566 * f * t) * Math.exp(-t * 2) + .15 * Math.sin(25.13 * f * t) * Math.exp(-t * 5)); }); });
   const two = new Float32Array(L * 2); two.set(o); two.set(o, L); return reverb(two, .5, 0.1, c * 23).slice(L, 2 * L); }), .75);
 }
};
for (const k in J) if (!only || only === k) J[k]();
