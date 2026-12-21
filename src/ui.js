// HUD、制作台、弹窗。读取 Game 状态并把点击转成 Game 指令。
import * as C from './config.js';
import { PHASE_NAME } from './sim.js';
import { play, buzz } from './audio.js';

const $ = id => document.getElementById(id);
const I = {
  wood: '<path d="M4 15l9-9 5 5-9 9zM13 6l2-2 5 5-2 2M8 13l3 3"/>',
  stone: '<path d="M4 17l2-8 6-4 6 3 2 9zM12 5l1 6 5-3M13 11l-3 6"/>',
  berry: '<circle cx="8" cy="15" r="4"/><circle cx="16" cy="16" r="4"/><path d="M8 11c1-4 4-6 8-7-1 3-1 5 0 8"/>',
  water: '<path d="M12 3c4 5 6 8 6 11a6 6 0 0 1-12 0c0-3 2-6 6-11z"/>',
  ore: '<path d="M6 9l6-6 6 6-6 12zM6 9h12M12 3v18"/>',
  home: '<path d="M3 12l9-8 9 8M6 10v10h12V10M10 20v-6h4v6"/>',
  door: '<path d="M6 21V3h12v18zM14 12v1"/>',
  axe: '<path d="M6 21L15 8M12 5c4-3 7-1 8 3l-5 3z"/>',
  hand: '<path d="M8 13V6a1.5 1.5 0 0 1 3 0v5V4.500a1.500 1.500 0 0 1 3 0V11V6a1.500 1.500 0 0 1 3 0v8c0 4-2 7-6 7-3 0-5-2-7-7l1-1z"/>',
  bench: '<path d="M3 9h18v3H3zM5 12v8M19 12v8M8 9V6h5v3"/>',
  talk: '<path d="M4 5h16v11H11l-5 4v-4H4z"/>',
  claw: '<path d="M6 4c0 6 1 11 4 16M12 3c0 6 1 11 3 16M18 5c0 5 0 8 1 12"/>',
  moon: '<path d="M19 14A8 8 0 1 1 10 5a7 7 0 0 0 9 9z"/>',
};
const icon = n => `<svg viewBox="0 0 24 24" aria-hidden="true">${I[n]}</svg>`;
const mmss = t => `${Math.floor(Math.max(0, t) / 60)}:${String(Math.floor(Math.max(0, t) % 60)).padStart(2, '0')}`;
const pct = v => `${Math.round(v * 100)}%`;
const NODE_ICON = { tree: 'axe', rock: 'stone', bush: 'berry', pond: 'water', ore: 'ore' };

export class UI {
  constructor(hooks) {
    this.h = hooks; this.sheetOpen = false; this.cache = {};
    $('vitals').innerHTML = [['hp', '生命', 'var(--red)'], ['food', '饱食', 'var(--berry)'], ['water', '水分', 'var(--blue)'], ['temp', '体温', 'var(--heat)']]
      .map(([k, n, c]) => `<div id="v-${k}">${n}<span></span><i><u style="background:${c}"></u></i></div>`).join('');
    const tap = (id, fn) => $(id).addEventListener('pointerdown', e => { e.preventDefault(); if (e.button) return; buzz(8); fn(); });
    tap('home', () => this.g.inside ? this.g.toggleDoor() : this.g.goHome());
    tap('eat', () => this.g.consume('eat')); tap('drink', () => this.g.consume('drink')); tap('rest', () => this.g.toggleRest());
    $('pause').addEventListener('click', () => this.pause());
    const act = $('act');
    act.addEventListener('pointerdown', e => { e.preventDefault(); if (e.button) return; act.setPointerCapture?.(e.pointerId); this.holding = true; buzz(8); this.g.act(); });
    for (const t of ['pointerup', 'pointercancel', 'lostpointercapture']) act.addEventListener(t, () => { this.holding = false; });
    // 键盘或读屏触发的 click 没有指针事件（detail 为 0）
    for (const [id, fn] of [['home', () => this.g.inside ? this.g.toggleDoor() : this.g.goHome()], ['eat', () => this.g.consume('eat')], ['drink', () => this.g.consume('drink')], ['rest', () => this.g.toggleRest()], ['act', () => this.g.act()]])
      $(id).addEventListener('click', e => { if (e.detail === 0) fn(); });
    $('bench').addEventListener('pointerdown', () => { this.pressing = true; });
    for (const t of ['pointerup', 'pointercancel']) addEventListener(t, () => setTimeout(() => { this.pressing = false; }, 60));
    document.addEventListener('click', e => {
      const b = e.target.closest('[data-act]');
      if (!b || b.disabled) return;
      buzz(8);
      const a = b.dataset.act, v = b.dataset.v;
      ({ close: () => this.closeSheet(), repair: () => this.g.repair(), cabin: () => this.g.upgradeCabin(), tool: () => this.g.craftTool(),
        fire: () => this.g.toggleFire(), ration: () => this.g.setRation(!this.g.s.mate.ration),
        report: () => { this.g.closeReport(); this.modal(null); }, card: () => { this.g.pickCard(v); this.modal(null); },
        offer: () => { this.g.answerOffer(v === '1'); this.modal(null); },
        resume: () => { this.paused = false; this.modal(null); }, mute: () => { this.h.mute(); this.pause(); }, quit: () => { this.paused = false; this.modal(null); this.h.quit(); },
        start: () => this.h.start(v), cont: () => this.h.resume(), again: () => { this.modal(null); this.h.start(this.g.s.mode); }, title: () => { this.modal(null); this.h.quit(); },
      })[a]?.();
      if (this.sheetOpen) this.bench(true);
    });
  }

  set(id, prop, v) {
    const k = id + prop;
    if (this.cache[k] === v) return;
    this.cache[k] = v;
    const el = $(id);
    if (prop === 'html') el.innerHTML = v; else if (prop === 'text') el.textContent = v; else if (prop === 'cls') el.className = v;
    else if (prop === 'hidden') el.hidden = v; else el.style.transform = `scaleX(${v})`;
  }
  bar(id, v) { this.set(id, 'bar', Math.max(0, Math.min(1, v)).toFixed(3)); }

  attach(g) { this.g = g; this.modalKind = null; this.modal(null); this.closeSheet(); $('feed').textContent = ''; }

  // ---------- 每帧 HUD ----------
  update(view) {
    const g = this.g, s = g.s, p = s.player, left = s.phaseDur - s.phaseT;
    if (this.holding && !s.task && !g.inside) { const t = g.target(); if (t?.kind === 'node' && g.bagUsed < g.bagCap || t?.kind === 'wolf') g.act(); }
    if (this.holding && g.inside && g.target()?.kind === 'wolf' && !s.task) g.act();
    this.set('day', 'text', `第 ${s.day} 天`);
    this.set('phase', 'text', `${PHASE_NAME[s.phase]} ${mmss(left)}`);
    this.set('clock', 'cls', s.phase);
    this.bar('phaseBar', left / s.phaseDur);
    const r = g.rainIn(), days = s.rain.next - s.day;
    this.set('rain', 'text', s.rain.on ? '暴雨中' : days > 0 ? `暴雨 ${days} 天后` : `暴雨 ${mmss(r)}`);
    this.set('rain', 'cls', s.rain.on || days < 1 ? 'soon' : '');
    for (const [k, max] of [['hp', g.maxHp], ['food', 100], ['water', 100], ['temp', 100]]) {
      const el = $('v-' + k), v = Math.max(0, Math.ceil(p[k]));
      if (this.cache['v' + k] !== v + '/' + max) {
        this.cache['v' + k] = v + '/' + max;
        el.children[0].textContent = v; el.querySelector('u').style.transform = `scaleX(${Math.min(1, v / max)})`;
        el.classList.toggle('low', v < max * 0.25);
      }
    }
    const def = g.cabinDef;
    this.set('houseName', 'text', `木屋 Lv.${s.cabin.lv}`);
    this.bar('houseBar', s.cabin.hp / def.hp);
    this.set('houseHp', 'text', s.cabin.broken ? '门已破' : `${Math.ceil(s.cabin.hp)}/${def.hp}`);
    this.set('house', 'cls', s.cabin.hp < def.hp * 0.25 ? 'bad' : '');
    this.set('lv', 'text', `Lv.${s.lv}`); this.bar('xpBar', s.xp / C.XP.need(s.lv));
    const res = Object.keys(C.RES).filter(k => k !== 'ore' || s.tool >= 2);
    this.set('bag', 'html', res.map(k => `<span title="${C.RES[k].name}">${icon(k)}${s.store[k]}${s.bag[k] ? `<b>+${s.bag[k]}</b>` : ''}</span>`).join('')
      + (g.inside ? '' : `<span class="${g.bagUsed >= g.bagCap ? 'full' : ''}">背包 ${g.bagUsed}/${g.bagCap}</span>`));
    this.set('goal', 'text', g.objective());

    const t = g.target(), act = $('act');
    this.set('act', 'html', t ? icon(t.kind === 'wolf' ? 'claw' : t.kind === 'bench' ? 'bench' : t.kind === 'mate' ? 'talk' : NODE_ICON[t.ref.type]) + t.label : icon('hand') + '靠近');
    this.set('act', 'cls', !t || t.kind === 'locked' ? 'off' : t.kind === 'wolf' ? 'fight' : '');
    act.setAttribute('aria-disabled', !t);
    this.set('home', 'html', g.inside ? icon('door') + (s.cabin.broken ? '门坏了' : s.cabin.door ? '关门' : '开门') : icon('home') + (s.auto ? '回屋中' : '回屋'));
    this.set('home', 'cls', s.phase !== 'day' && (!g.inside || s.cabin.door) && !s.auto ? 'urge' : '');
    const have = k => s.bag[k] + (g.inside ? s.store[k] : 0);
    this.set('eat', 'html', icon('berry') + `吃 ${have('berry')}`); this.set('drink', 'html', icon('water') + `喝 ${have('water')}`);
    this.set('rest', 'hidden', !(g.inside && s.phase !== 'day'));
    this.set('rest', 'html', icon('moon') + (s.rest ? '起身' : '歇息')); this.set('rest', 'cls', s.rest ? 'on' : '');
    const dl = $('danger'), dv = s.fogHurt ? 0.9 : p.hp < g.maxHp * 0.25 ? 0.55 : this.hitFlash > 0 ? 0.7 : 0;
    this.hitFlash = Math.max(0, (this.hitFlash || 0) - 0.016);
    if (this.cache.dl !== dv) { this.cache.dl = dv; dl.style.opacity = dv; }
    this.arrows(view);
    if (this.sheetOpen) { if (!g.inside) this.closeSheet(); else this.bench(); }
    this.autoModal();
  }

  arrows(view) {
    const g = this.g, s = g.s, list = [];
    if (!g.inside) list.push(['home', 0, C.CABIN.hd, '木屋']);
    if (s.mate.state === 'waiting') list.push(['mate', s.mate.x, s.mate.z, '有人']);
    const w = innerWidth, h = innerHeight, box = $('arrows'), left = $('hud').getBoundingClientRect().left;
    let i = 0;
    for (const [cls, x, z, name] of list) {
      const q = view.project(x, 1, z);
      if (!q.back && q.x > 20 && q.x < w - 20 && q.y > 190 && q.y < h - 30) continue;
      const cx = w / 2, cy = h * 0.47, a = view.bearing(x, z) - Math.PI / 2, R = Math.min(w, 560) / 2 - 40, el = box.children[i] || box.appendChild(document.createElement('div'));
      if (el.dataset.c !== cls) { el.dataset.c = cls; el.className = cls; el.innerHTML = '<svg viewBox="0 0 24 24"><path d="M4 5l17 7-17 7 4-7z"/></svg><span></span>'; }
      el.style.transform = `translate(${cx - left + Math.cos(a) * R}px,${Math.max(232, cy + Math.sin(a) * R * 1.1)}px)`;
      el.firstChild.style.transform = `rotate(${a}rad)`;
      const d = `${name} ${Math.round(Math.hypot(x - s.player.x, z - s.player.z))}`;
      if (el.lastChild.textContent !== d) el.lastChild.textContent = d;
      i++;
    }
    while (box.children.length > i) box.lastChild.remove();
  }

  toast(text, cls = '', ms = 2200) {
    const f = $('feed');
    if ([...f.children].some(p => p.textContent === text)) return;
    const p = document.createElement('p'); p.textContent = text; p.className = cls; f.append(p);
    while (f.children.length > 3) f.firstChild.remove();
    setTimeout(() => p.remove(), ms);
  }

  float(view, x, z, text, color = '#fff') {
    const q = view.project(x, 1.7, z); if (q.back) return;
    const b = document.createElement('b');
    b.textContent = text; b.style.cssText = `left:${q.x + (Math.random() - 0.5) * 24}px;top:${q.y}px;color:${color}`;
    $('floats').append(b); setTimeout(() => b.remove(), 900);
  }

  // ---------- 制作台 ----------
  openSheet() { this.sheetOpen = true; $('sheet').hidden = false; this.bench(true); }
  closeSheet() { this.sheetOpen = false; $('sheet').hidden = true; }

  cost(c, factor = this.g.s.store) {
    return `<small>${Object.entries(c).map(([k, v]) => `<span class="${factor[k] >= v ? '' : 'no'}">${C.RES[k].name} ${factor[k]}/${v}</span>`).join('')}</small>`;
  }

  bench(force) {
    if (this.pressing && !force) return;
    const g = this.g, s = g.s, d = g.cabinDef, nx = C.CABINS[s.cabin.lv + 1], tl = C.TOOLS[s.tool], nt = C.TOOLS[s.tool + 1], m = s.mate;
    const btn = (act, label, cost, ok, cls = '') => `<button class="cta ${cls}" data-act="${act}" ${ok ? '' : 'disabled'}>${label}${cost ? this.cost(cost) : ''}</button>`;
    const heal = Math.round(C.REPAIR.hp * (1 + 0.4 * g.perk('fixer')));
    const parts = [`<article><h3>${d.name} Lv.${s.cabin.lv}</h3>
      <div class="bar"><u style="display:block;height:100%;background:var(--coat);width:${pct(s.cabin.hp / d.hp)}"></u></div>
      <div class="res"><span><b>${pct(d.rain)}</b>防雨</span><span><b>${pct(d.cold)}</b>防寒</span><span><b>${pct(d.heat)}</b>防热</span></div>
      ${btn('repair', `修屋 +${heal}`, C.REPAIR.cost, g.has(C.REPAIR.cost) && s.cabin.hp < d.hp, 'plain')}
      ${nx ? `<p>${nx.name}：耐久 ${nx.hp}，防雨 ${pct(nx.rain)}，防寒 ${pct(nx.cold)}。${nx.note}。</p>${btn('cabin', `升到 Lv.${s.cabin.lv + 1}`, nx.cost, g.has(nx.cost))}` : '<p>木屋已是原型的最高等级。</p>'}</article>`];
    parts.push(`<article><h3>${tl.name}</h3><p>采集 ${tl.eff}x，伤害 ${tl.dmg}x</p>
      ${nt ? `<p>${nt.name}：采集 ${nt.eff}x，伤害 ${nt.dmg}x。${nt.note}。</p>${(nt.cabin || 0) > s.cabin.lv ? `<button class="cta" disabled>需要石炉（木屋 Lv.${nt.cabin}）${this.cost(nt.cost)}</button>` : btn('tool', `打造${nt.name}`, nt.cost, g.has(nt.cost))}` : '<p>已是原型的最高品阶。</p>'}</article>`);
    if (s.cabin.lv >= 2) parts.push(`<article><h3>${s.cabin.lv === 3 ? '壁炉' : '营火'}</h3><p>${s.cabin.lit ? '正在烧。' : ''}黄昏到黎明自动点燃，每夜约烧 13 根木头，能保住体温。</p>${btn('fire', s.cabin.fire ? '今晚不生火' : '今晚生火', null, true, 'plain')}</article>`);
    if (!['none', 'waiting', 'gone'].includes(m.state)) {
      const meal = C.MATE.meal, mood = m.hunger < C.MATE.stealAt ? '饿得发慌，会偷吃储备粮' : m.hunger < 60 ? '有点饿' : '吃饱了，干活利索';
      parts.push(`<article><h3>${m.name}</h3><div class="bar"><u style="display:block;height:100%;background:var(--berry);width:${pct(m.hunger / 100)}"></u></div><p>饱食 ${Math.round(m.hunger)}：${mood}。</p>
        <p>白天自动捡木头，每天吃 1 份粮（浆果 ${meal.berry}、水 ${meal.water}）。</p>${btn('ration', m.ration ? '停掉口粮' : '恢复口粮', null, true, 'plain')}</article>`);
    }
    const html = parts.join('');
    if (this.cache.bench !== html) { this.cache.bench = html; $('bench').innerHTML = html; }
  }

  // ---------- 弹窗 ----------
  modal(html, kind = null) { this.modalKind = html ? kind : null; $('modal').hidden = !html; if (html) $('modal').innerHTML = html; }

  autoModal() {
    const g = this.g, s = g.s;
    const kind = s.over ? 'over' : s.report ? 'report' : s.cards ? 'cards' + s.lv : s.offer ? 'offer' : null;
    if (!kind || this.modalKind === kind) return;
    this.closeSheet();
    if (s.over) {
      let best = 0; try { best = +localStorage.getItem('miwu.best') || 0; if (s.day > best) localStorage.setItem('miwu.best', s.day); } catch { /* 无存储 */ }
      this.modal(`<h2>你没能等到天亮</h2><p>第 ${s.day} 天，${s.over.cause}。</p><ul><li>角色等级<b>${s.lv}</b></li><li>击退野狼<b>${s.kills}</b></li><li>木屋<b>${g.cabinDef.name}</b></li><li>工具<b>${C.TOOLS[s.tool].name}</b></li><li>最好成绩<b>第 ${Math.max(best, s.day)} 天</b></li></ul>
        <button class="cta" data-act="again">再来一局</button><button class="cta plain" data-act="title">回到标题</button>`, kind);
    } else if (s.report) {
      const r = s.report, li = (n, v, c = '') => v ? `<li class="${c}">${n}<b>${v}</b></li>` : '';
      this.modal(`<h2>${r.goal ? '你撑过了七个黑夜' : `第 ${r.day} 天，天亮了`}</h2><p>${r.goal ? '原型目标达成，之后可以继续无尽生存。' : r.rain ? '暴雨过去了，木屋还在。' : '雾散了一些。'}</p>
        <ul>${li('经验', '+' + r.xp)}${li('采集', ['wood', 'stone', 'berry', 'water', 'ore'].filter(k => r[k]).map(k => `${C.RES[k].name} ${r[k]}`).join('，'))}${li('击退野狼', r.kills)}${li('阿木捡回木头', r.mateWood)}${li('阿木偷吃浆果', r.stolen, 'bad')}${li('木屋受损', Math.round(r.cabinLost), 'bad')}</ul>
        ${r.mateHere ? '<p>远处有人在喊。跟着蓝色箭头，可以找到他。</p>'.replace('他', '对方') : ''}${s.rain.next === s.day ? '<p>今天黄昏有暴雨，记得修屋、备柴。</p>' : ''}
        <button class="cta" data-act="report">开始新的一天</button>`, kind);
    } else if (s.cards) {
      this.modal(`<h2>升到 Lv.${s.lv}</h2><p>选一项带走</p>${s.cards.map(id => `<button class="card" data-act="card" data-v="${id}"><b>${C.PERKS[id].name}</b><span>${C.PERKS[id].text}</span></button>`).join('')}`, kind);
    } else {
      const meal = C.MATE.meal;
      this.modal(`<h2>收留${s.mate.name}？</h2><p>“我会砍树，给口吃的就行。”</p><ul><li>白天<b>自动捡木头</b></li><li>每天吃<b>浆果 ${meal.berry}、水 ${meal.water}</b></li><li>夜里动静更大<b>多引来 1 只狼</b></li><li class="bad">饿了<b>会偷吃储备粮</b></li></ul>
        <button class="cta" data-act="offer" data-v="1">一起回木屋</button><button class="cta plain" data-act="offer" data-v="0">独自离开</button>`, kind);
    }
  }

  pause() {
    if (this.modalKind && this.modalKind !== 'pause') return;
    this.paused = true;
    this.modal(`<h2>暂停</h2><ul><li>移动<b>按住左侧拖动</b></li><li>转镜头<b>右侧空白处拖动</b></li><li>采集、攻击<b>右下大按钮，可按住</b></li><li>回屋<b>自动走回并关门</b></li><li>歇息<b>夜里快进时间</b></li></ul>
      <button class="cta" data-act="resume">继续</button><button class="cta plain" data-act="mute">${this.h.muted() ? '打开声音' : '关闭声音'}</button><button class="cta plain" data-act="quit">保存并回到标题</button>`, 'pause');
  }

  menu(saved) {
    $('title').hidden = false; $('hud').hidden = true;
    const b = (act, v, t, d, c = '') => `<button class="cta ${c}" data-act="${act}" data-v="${v}">${t}<small>${d}</small></button>`;
    $('menu').innerHTML = (saved ? b('cont', '', '继续', `第 ${saved.day} 天，${C.MODES[saved.mode].name}`) : '')
      + b('start', 'quick', '快速试玩', '约 4 分钟一天', saved ? 'plain' : '') + b('start', 'std', '标准节奏', '约 15 分钟一天', 'plain');
  }
  play() { $('title').hidden = true; $('hud').hidden = false; }
}
