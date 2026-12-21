import { Game } from './sim.js';
import { View } from './view.js';
import { UI } from './ui.js';
import * as snd from './audio.js';
import { loadAll } from './assets.js';

const KEY = 'miwu.save', STEP = 1 / 30, REST_SPEED = 8;
const store = {
  get() { try { const s = JSON.parse(localStorage.getItem(KEY)); return s?.v === 1 && !s.over ? revive(s) : null; } catch { return null; } },
  put(s) { try { s.over ? localStorage.removeItem(KEY) : localStorage.setItem(KEY, JSON.stringify(s)); } catch { /* 无存储时只是不能续玩 */ } },
};
// JSON 会把水源的 Infinity 存成 null
const revive = s => { for (const n of s.nodes) if (n.type === 'pond') n.n = Infinity; return s; };

let view, ui, game, playing = false, acc = 0, last = 0, saveT = 0;
const canvas = document.getElementById('view');

const hooks = {
  start(mode) { snd.unlock(); begin(new Game(mode)); },
  resume() { snd.unlock(); const s = store.get(); begin(s ? new Game(s.mode, s) : new Game('quick')); },
  quit() { store.put(game.s); playing = false; ui.menu(store.get()); },
  mute() { snd.mute(!snd.sound.muted); },
  muted: () => snd.sound.muted,
};

function begin(g) {
  game = g; view.load(g); ui.attach(g); ui.play(); playing = true; acc = 0;
}

// ---------- 输入：左半屏任意位置起手是摇杆，右半屏拖动转镜头；另有键盘 ----------
const stick = document.getElementById('stick'), knob = stick.firstElementChild;
let pid = null, ox = 0, oy = 0, lid = null, lx = 0, ly = 0;
const joy = { x: 0, z: 0 }, keys = new Set();
canvas.addEventListener('pointerdown', e => {
  snd.unlock();
  if (!playing) return;
  const r = document.getElementById('hud').getBoundingClientRect();
  try { canvas.setPointerCapture(e.pointerId); } catch { /* 合成事件 */ }
  ui.closeSheet();
  if (e.clientX > r.left + r.width * 0.55 || pid !== null) { if (lid === null) { lid = e.pointerId; lx = e.clientX; ly = e.clientY; } return; }
  pid = e.pointerId; ox = e.clientX; oy = e.clientY;
  stick.className = 'on'; stick.style.left = ox - r.left + 'px'; stick.style.top = oy + 'px';
});
canvas.addEventListener('pointermove', e => {
  if (e.pointerId === lid) { view.look(e.clientX - lx, e.clientY - ly); lx = e.clientX; ly = e.clientY; return; }
  if (e.pointerId !== pid) return;
  let dx = e.clientX - ox, dy = e.clientY - oy;
  const d = Math.hypot(dx, dy), R = 46;
  if (d > R) { dx *= R / d; dy *= R / d; }
  joy.x = dx / R; joy.z = dy / R;
  knob.style.transform = `translate(${dx}px,${dy}px)`;
});
const drop = e => {
  if (e.pointerId === lid) lid = null;
  if (e.pointerId !== pid) return;
  pid = null; joy.x = joy.z = 0; knob.style.transform = '';
  stick.className = ''; stick.style.left = stick.style.top = '';
};
for (const n of ['pointerup', 'pointercancel', 'lostpointercapture']) canvas.addEventListener(n, drop);
addEventListener('contextmenu', e => e.preventDefault());
addEventListener('keydown', e => {
  if (!playing || e.repeat) return;
  keys.add(e.code);
  if (e.target.closest?.('button') && (e.code === 'Space' || e.code === 'Enter')) return;
  const f = { Space: () => { ui.holding = true; game.act(); }, KeyH: () => game.inside ? game.toggleDoor() : game.goHome(), KeyE: () => game.consume('eat'), KeyQ: () => game.consume('drink'), KeyR: () => game.toggleRest(), Escape: () => ui.sheetOpen ? ui.closeSheet() : ui.pause() }[e.code];
  if (f) { e.preventDefault(); f(); }
});
addEventListener('keyup', e => { keys.delete(e.code); if (e.code === 'Space') ui.holding = false; });
addEventListener('blur', () => { keys.clear(); ui && (ui.holding = false); });
const readInput = () => {
  const k = (...c) => c.some(x => keys.has(x)) ? 1 : 0;
  const x = k('KeyD', 'ArrowRight') - k('KeyA', 'ArrowLeft'), z = k('KeyS', 'ArrowDown') - k('KeyW', 'ArrowUp');
  game.input = x || z ? view.toWorld(x, z) : view.toWorld(joy.x, joy.z);
};

// ---------- 事件 → 画面、声音、震动 ----------
function onEvent(e) {
  view.onEvent(e);
  const p = game.s.player;
  const T = {
    toast: () => ui.toast(e.text, e.bad ? 'bad' : ''),
    openBench: () => ui.openSheet(),
    swing: () => snd.play({ tree: 'chop', rock: 'mine', ore: 'mine', bush: 'rustle', pond: 'splash' }[e.node]),
    gain: () => { ui.float(view, e.x, e.z, `+${e.n} ${{ wood: '木头', stone: '石头', berry: '浆果', water: '水', ore: '青铜矿' }[e.res]}`); snd.play('gain'); },
    unload: () => { ui.toast('物资已放进储物箱'); snd.play('unload'); },
    door: () => { snd.play('door'); if (!e.open && game.s.phase !== 'day') ui.toast('门关上了，暂时安全'); snd.buzz(20); },
    bump: () => ui.toast('门关着，点“开门”出去'),
    dusk: () => { ui.toast('黄昏了，快回木屋！', 'bad big', 3500); snd.play('dusk'); snd.buzz([200, 100, 200, 100, 400]); },
    night: () => { ui.toast('黑夜降临', 'big', 2600); snd.play('night'); snd.buzz(300); },
    rain: () => { ui.toast('暴雨来了，木屋正在漏水', 'bad', 3500); snd.play('thunder'); },
    howl: () => snd.play('howl'),
    scratch: () => { snd.play('scratch'); snd.buzz(30); },
    hit: () => { ui.float(view, e.x, e.z, e.dmg, '#ffd98a'); snd.play('hit'); },
    kill: () => ui.float(view, e.x, e.z, '+12 经验', '#8bd6e4'),
    bitten: () => { ui.hitFlash = 0.25; ui.float(view, p.x, p.z, '-8', '#ff8d84'); snd.play('bitten'); snd.buzz(80); },
    breach: () => { ui.toast('木屋的门被撞坏了！', 'bad big', 3500); snd.play('thunder'); snd.buzz([300, 100, 300]); },
    build: () => { ui.toast(e.kind === 'repair' ? '木屋修好了一些' : `${e.name}完成`); snd.play('build'); snd.buzz(40); },
    consume: () => snd.play('eat'),
    steal: () => { ui.toast(`阿木偷吃了 ${e.n} 份浆果！`, 'bad big', 4000); snd.play('steal'); snd.buzz([60, 60, 60]); },
    mateAte: () => ui.toast('阿木吃了 1 份口粮'),
    mateDrop: () => ui.toast(`阿木带回 ${e.n} 根木头`),
    dawn: () => { snd.play('dawn'); store.put(game.s); },
    level: () => snd.play('level'),
    over: () => { snd.play('over'); snd.buzz(500); store.put(game.s); },
  };
  T[e.type]?.();
}

export function advance(dt) {
  readInput();
  acc += Math.min(dt, 0.1) * (game.s.rest ? REST_SPEED : 1);
  while (acc >= STEP) { acc -= STEP; game.step(STEP); if (!game.s.rest) acc = Math.min(acc, STEP * 4); }
  for (const e of game.drain()) onEvent(e);
}

function frame(t) {
  requestAnimationFrame(frame);
  const dt = Math.min(0.1, (t - last) / 1000 || 0.016); last = t;
  if (playing && !ui.paused) {
    advance(dt);
    saveT += dt; if (saveT > 5) { saveT = 0; store.put(game.s); }
  }
  view.render(dt, !playing);
  if (playing) { ui.update(view); snd.ambience(game.s.phase, game.s.rain.on, game.inside); }
}

document.addEventListener('visibilitychange', () => {
  snd.sleep(document.hidden);
  if (document.hidden && playing) { store.put(game.s); if (!game.blocked) ui.pause(); }
});
addEventListener('resize', () => view?.resize());

async function boot() {
  const note = document.getElementById('loading');
  const assets = await loadAll(f => { note.textContent = `正在走进森林 ${Math.round(f * 100)}%`; });
  view = new View(canvas, assets);
  view.onThunder = () => snd.play('thunder'); view.onFell = () => { snd.play('fell'); snd.buzz(40); };
  ui = new UI(hooks);
  const saved = store.get();
  game = saved ? new Game(saved.mode, saved) : new Game('quick');
  view.load(game); ui.g = game;
  ui.menu(saved);
  requestAnimationFrame(frame);
  // 调试入口：在控制台用 miwu.game.s 查看或修改状态
  window.miwu = { get game() { return game; }, view, ui, advance, begin, Game };
}
boot().catch(err => {
  console.error(err);
  document.getElementById('menu').textContent = '画面没能加载出来（需要支持 WebGL 2 的浏览器）。请换用系统浏览器或更新后再试。';
});
