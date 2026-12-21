// 全部音效用 WebAudio 合成，不需要音频文件。
let ctx, out, noiseBuf, wind, windGain, rainGain;
export const sound = { muted: false };

export function unlock() {
  if (ctx) { if (ctx.state === 'suspended') ctx.resume().catch(() => {}); return; }
  const AC = window.AudioContext || window.webkitAudioContext;
  if (!AC) return;
  try {
    ctx = new AC(); out = ctx.createGain(); out.gain.value = sound.muted ? 0 : 0.8; out.connect(ctx.destination);
    noiseBuf = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate);
    const d = noiseBuf.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    const loop = (type, freq, q) => {
      const s = ctx.createBufferSource(), f = ctx.createBiquadFilter(), g = ctx.createGain();
      s.buffer = noiseBuf; s.loop = true; f.type = type; f.frequency.value = freq; f.Q.value = q; g.gain.value = 0;
      s.connect(f).connect(g).connect(out); s.start(); return [g, f];
    };
    [windGain, wind] = loop('bandpass', 320, 0.8); [rainGain] = loop('highpass', 2400, 0.3);
  } catch { ctx = null; }
}
export function mute(on) { sound.muted = on; if (ctx) out.gain.setTargetAtTime(on ? 0 : 0.8, ctx.currentTime, 0.05); }
export function sleep(on) { if (ctx) (on ? ctx.suspend() : ctx.resume()).catch(() => {}); }

export function ambience(phase, rain, inside) {
  if (!ctx) return;
  const t = ctx.currentTime, soft = inside ? 0.4 : 1;
  windGain.gain.setTargetAtTime({ day: 0.05, dusk: 0.11, night: 0.16 }[phase] * soft * (1 + Math.sin(t * 0.5) * 0.3), t, 0.8);
  wind.frequency.setTargetAtTime({ day: 420, dusk: 320, night: 230 }[phase] + Math.sin(t * 0.7) * 60, t, 0.8);
  rainGain.gain.setTargetAtTime(rain ? 0.09 * (inside ? 0.45 : 1) : 0, t, 0.8);
}
function tone(f0, f1, dur, vol, type = 'sine', at = 0) {
  if (!ctx) return;
  const t = ctx.currentTime + at, o = ctx.createOscillator(), g = ctx.createGain();
  o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f1, t + dur);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + Math.min(0.02, dur / 4)); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  o.connect(g).connect(out); o.start(t); o.stop(t + dur + 0.05);
}
function noise(freq, dur, vol, q = 1, at = 0) {
  if (!ctx) return;
  const t = ctx.currentTime + at, s = ctx.createBufferSource(), f = ctx.createBiquadFilter(), g = ctx.createGain();
  s.buffer = noiseBuf; f.type = 'bandpass'; f.frequency.value = freq; f.Q.value = q;
  g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  s.connect(f).connect(g).connect(out); s.start(t, Math.random()); s.stop(t + dur);
}
const FX = {
  chop: () => { noise(700, 0.1, 0.6, 1.2); tone(170, 70, 0.1, 0.35, 'triangle'); },
  mine: () => { noise(2600, 0.06, 0.4, 3); tone(900, 500, 0.09, 0.14, 'square'); },
  rustle: () => noise(3200, 0.13, 0.25, 0.8),
  splash: () => { noise(1100, 0.16, 0.25, 0.7); tone(420, 720, 0.1, 0.12); },
  fell: () => { noise(220, 0.5, 1.1, 0.7); noise(900, 0.35, 0.4, 0.6, 0.05); tone(90, 40, 0.4, 0.6, 'triangle'); },
  gain: () => tone(620, 930, 0.09, 0.13),
  unload: () => { for (let i = 0; i < 4; i++) tone(300 + i * 90, 260 + i * 90, 0.09, 0.2, 'triangle', i * 0.06); },
  door: () => { noise(300, 0.18, 0.7, 1.5); tone(110, 55, 0.2, 0.5, 'triangle', 0.04); },
  dusk: () => { for (let i = 0; i < 3; i++) { tone(196, 194, 1.5, 0.35, 'sine', i * 0.75); tone(392, 388, 0.9, 0.14, 'triangle', i * 0.75); } },
  night: () => { tone(82, 55, 2.6, 0.5, 'sine'); tone(87, 58, 2.6, 0.3, 'sine'); },
  howl: () => { tone(260, 520, 0.55, 0.13, 'sine'); tone(520, 330, 1.2, 0.13, 'sine', 0.5); },
  scratch: () => { for (let i = 0; i < 3; i++) noise(1500 - i * 200, 0.09, 0.5, 2.5, i * 0.085); tone(80, 50, 0.14, 0.4, 'triangle', 0.1); },
  hit: () => { noise(480, 0.1, 0.8, 1); tone(230, 80, 0.12, 0.4, 'sawtooth'); },
  bitten: () => { noise(900, 0.14, 0.7, 1); tone(150, 60, 0.24, 0.55, 'sawtooth'); },
  thunder: () => { noise(90, 1.8, 1.6, 0.5); noise(160, 0.8, 1, 0.5, 0.1); },
  dawn: () => [392, 494, 587, 784].forEach((f, i) => tone(f, f, 0.9, 0.15, 'sine', i * 0.16)),
  level: () => [523, 659, 784].forEach((f, i) => tone(f, f, 0.35, 0.17, 'triangle', i * 0.09)),
  build: () => { for (let i = 0; i < 3; i++) { noise(850, 0.07, 0.5, 2, i * 0.13); tone(240, 130, 0.08, 0.3, 'triangle', i * 0.13); } },
  steal: () => { tone(420, 300, 0.2, 0.25, 'square'); tone(320, 180, 0.35, 0.25, 'square', 0.2); },
  eat: () => { noise(1700, 0.06, 0.3, 2); noise(1500, 0.06, 0.3, 2, 0.1); },
  over: () => { tone(220, 55, 2.4, 0.5, 'triangle'); tone(207, 52, 2.4, 0.4, 'triangle', 0.1); },
};
export const play = name => { if (ctx && !sound.muted) FX[name]?.(); };
export const buzz = p => { try { navigator.vibrate?.(p); } catch { /* 不支持震动 */ } };
