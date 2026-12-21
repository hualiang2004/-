// 纯游戏逻辑：不依赖 DOM 和 Three.js，可直接在 node 里跑，移植到小游戏平台时原样复用。
import * as C from './config.js';

const { hw: HW, hd: HD, gap: GAP } = C.CABIN;
const rand = (a, b) => a + Math.random() * (b - a);
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const DOOR = { x: 0, z: HD };
const PORCH = { x: 0, z: HD + 1.6 };

export const PHASE_NAME = { day: '白天', dusk: '黄昏', night: '黑夜' };
export const isInside = a => Math.abs(a.x) < HW && Math.abs(a.z) < HD;

export class Game {
  constructor(mode = 'std', saved = null) {
    this.events = [];
    this.input = { x: 0, z: 0 };
    this.s = saved || newState(mode);
    this.mode = C.MODES[this.s.mode];
  }

  emit(type, data = {}) { this.events.push({ type, ...data }); }
  drain() { const e = this.events; this.events = []; return e; }

  // ---------- 派生数值 ----------
  perk(id) { return this.s.perks[id] || 0; }
  get inside() { return isInside(this.s.player); }
  get maxHp() { return 100 + 20 * this.perk('hardy'); }
  get bagCap() { return Math.round(this.mode.bag * (1 + 0.4 * this.perk('bag'))); }
  get bagUsed() { return Object.values(this.s.bag).reduce((a, b) => a + b, 0); }
  get cabinDef() { return C.CABINS[this.s.cabin.lv]; }
  get breached() { return this.s.cabin.broken; }
  get doorPassable() { return this.s.cabin.door || this.breached; }
  get sheltered() { return this.inside && !this.breached; }
  get blocked() { return !!(this.s.over || this.s.report || this.s.cards || this.s.offer); }
  get raining() { return this.s.rain.on; }
  has(cost) { return Object.entries(cost).every(([k, v]) => this.s.store[k] >= v); }
  pay(cost) { for (const k in cost) this.s.store[k] -= cost[k]; }

  /** 距下一次暴雨的真实秒数 */
  rainIn() {
    const s = this.s, m = this.mode;
    if (s.rain.on) return 0;
    if (s.phase === 'day' && s.day === s.rain.next) return s.phaseDur - s.phaseT;
    let t = s.phaseDur - s.phaseT;
    if (s.phase === 'day') t += m.dusk + m.night * (s.day === 1 ? C.FIRST_DAY.night : 1);
    if (s.phase === 'dusk') t += m.night * (s.day === 1 ? C.FIRST_DAY.night : 1);
    return t + (s.rain.next - s.day - 1) * (m.day + m.dusk + m.night) + m.day;
  }

  /** 当前主按钮对应的动作 */
  target() {
    const s = this.s, p = s.player;
    let best = null, bd = 1e9;
    for (const w of s.wolves) {
      if (w.flee) continue;
      const d = dist(w, p);
      if (d < C.PLAYER.reach + (this.inside ? 1.9 : 0.6) && d < bd) { best = w; bd = d; }
    }
    if (best) return { kind: 'wolf', ref: best, label: this.inside && !this.doorPassable ? '隔门击退' : '攻击' };
    if (s.mate.state === 'waiting' && dist(s.mate, p) < 2.6) return { kind: 'mate', ref: s.mate, label: '交谈' };
    if (this.inside) return { kind: 'bench', label: '制作台' };
    for (const n of s.nodes) {
      if (n.n <= 0) continue;
      const d = dist(n, p) - C.NODES[n.type].r;
      if (d < 1.5 && d < bd) { best = n; bd = d; }
    }
    if (!best) return null;
    const def = C.NODES[best.type];
    if (def.tool && s.tool < def.tool) return { kind: 'locked', ref: best, label: '需要石斧' };
    return { kind: 'node', ref: best, label: def.verb };
  }

  // ---------- 玩家指令 ----------
  act() {
    const t = this.target(), s = this.s;
    if (!t || this.blocked) return;
    s.auto = null;
    if (t.kind === 'bench') return this.emit('openBench');
    if (t.kind === 'locked') return this.emit('toast', { text: '青铜矿太硬了，先造一把石斧' });
    if (t.kind === 'mate') { s.offer = true; return; }
    if (t.kind === 'node' && this.bagUsed >= this.bagCap) return this.emit('toast', { text: '背包满了，先回屋放下', bad: 1 });
    s.task = t.kind === 'wolf' ? { wolf: t.ref.id } : { node: t.ref.id };
  }

  goHome() { if (!this.inside && !this.blocked) { this.s.auto = 'home'; this.s.task = null; this.flow = null; } }

  toggleDoor() {
    const c = this.s.cabin;
    if (this.breached) return this.emit('toast', { text: '门已经被撞坏，先修屋', bad: 1 });
    c.door = !c.door;
    this.emit('door', { open: c.door });
  }

  toggleRest() {
    const s = this.s;
    if (s.rest) { s.rest = false; return; }
    if (!this.inside || this.doorPassable) return this.emit('toast', { text: '先回屋把门关好' });
    if (s.wolves.some(w => !w.flee)) return this.emit('toast', { text: '外面有动静，睡不着' });
    s.rest = true;
  }

  consume(kind) {
    const s = this.s, p = s.player;
    const res = kind === 'eat' ? 'berry' : 'water', stat = kind === 'eat' ? 'food' : 'water';
    const src = s.bag[res] > 0 ? s.bag : this.inside && s.store[res] > 0 ? s.store : null;
    if (!src) return this.emit('toast', { text: `${this.inside ? '' : '身上'}没有${C.RES[res].name}了`, bad: 1 });
    if (p[stat] > 97) return this.emit('toast', { text: kind === 'eat' ? '已经吃饱了' : '还不渴' });
    src[res]--;
    p[stat] = Math.min(100, p[stat] + (kind === 'eat' ? C.VITALS.berry : C.VITALS.drink));
    this.emit('consume', { kind });
  }

  repair() {
    const c = this.s.cabin;
    if (c.hp >= this.cabinDef.hp || !this.has(C.REPAIR.cost)) return;
    this.pay(C.REPAIR.cost);
    c.hp = Math.min(this.cabinDef.hp, c.hp + C.REPAIR.hp * (1 + 0.4 * this.perk('fixer')));
    if (c.broken && c.hp >= this.cabinDef.hp * 0.2) { c.broken = false; c.door = false; this.emit('toast', { text: '门修好了' }); }
    this.emit('build', { kind: 'repair' });
  }

  upgradeCabin() {
    const c = this.s.cabin, next = C.CABINS[c.lv + 1];
    if (!next || !this.has(next.cost)) return;
    this.pay(next.cost);
    c.hp = c.hp + next.hp - this.cabinDef.hp;
    c.lv++;
    if (c.broken && c.hp >= next.hp * 0.2) { c.broken = false; c.door = false; }
    this.emit('build', { kind: 'cabin', name: next.name });
  }

  craftTool() {
    const s = this.s, next = C.TOOLS[s.tool + 1];
    if (!next || !this.has(next.cost) || (next.cabin || 0) > s.cabin.lv) return;
    this.pay(next.cost);
    s.tool++;
    this.emit('build', { kind: 'tool', name: next.name });
  }

  toggleFire() { if (this.s.cabin.lv >= 2) this.s.cabin.fire = !this.s.cabin.fire; }
  setRation(on) { this.s.mate.ration = on; }

  answerOffer(yes) {
    const s = this.s, m = s.mate;
    s.offer = null;
    if (!yes) { m.state = 'gone'; return this.emit('toast', { text: `${m.name}转身走进了雾里` }); }
    m.state = 'idle'; m.hunger = 60; m.ration = true;
    this.emit('toast', { text: `${m.name}加入了，白天会自己去捡木头` });
  }

  closeReport() { this.s.report = null; this.checkLevel(); }

  pickCard(id) {
    const s = this.s;
    if (!s.cards?.includes(id)) return;
    s.cards = null;
    s.perks[id] = this.perk(id) + 1;
    if (id === 'hardy') s.player.hp = Math.min(this.maxHp, s.player.hp + 20);
    this.emit('perk', { id });
    this.checkLevel();
  }

  // ---------- 主循环 ----------
  step(dt) {
    const s = this.s;
    if (this.blocked) return;
    const k = dt * this.mode.k;
    s.time += dt;
    s.phaseT += dt;
    if (s.phaseT >= s.phaseDur) this.nextPhase();
    if (this.blocked) return;
    this.movePlayer(dt);
    this.doTask(dt);
    this.vitals(dt, k);
    this.cabinTick(k);
    this.spawnWolves(dt);
    for (const w of s.wolves) this.wolfTick(w, dt);
    s.wolves = s.wolves.filter(w => !w.dead);
    this.mateTick(dt, k);
    if (s.player.hp <= 0 && !s.over) {
      s.over = { day: s.day, cause: s.lastHurt || '倒在了迷雾里' };
      this.emit('over');
    }
  }

  nextPhase() {
    const s = this.s, m = this.mode, first = s.day === 1;
    s.phaseT = 0;
    if (s.phase === 'day') {
      s.phase = 'dusk'; s.phaseDur = m.dusk;
      this.emit('dusk');
      if (s.day === s.rain.next) { s.rain.on = true; this.emit('rain'); }
    } else if (s.phase === 'dusk') {
      s.phase = 'night'; s.phaseDur = m.night * (first ? C.FIRST_DAY.night : 1);
      s.outT = 0;
      const base = C.WOLF.perNight, extra = s.mate.state !== 'none' && s.mate.state !== 'waiting' && s.mate.state !== 'gone' ? 1 : 0;
      const n = Math.min(C.WOLF.max, (base[s.day] ?? base.at(-1) + (s.day - base.length + 1)) + extra);
      s.spawns = Array.from({ length: n }, (_, i) => s.phaseDur * (0.08 + 0.78 * (i + rand(0.1, 0.9)) / n));
      this.emit('night');
    } else {
      this.dawn();
    }
  }

  dawn() {
    const s = this.s;
    s.phase = 'day'; s.phaseDur = this.mode.day; s.rest = false; s.outT = 0; s.spawns = [];
    let xp = C.XP.dawn(s.day);
    const survivedRain = s.rain.on;
    if (survivedRain) { s.rain.on = false; s.rain.count++; s.rain.next += C.RAIN.every; xp += C.RAIN.xp; }
    s.day++;
    if (s.cabin.lv >= 2) s.store.water += C.COLLECTOR.perDay + (survivedRain ? C.COLLECTOR.rain : 0);
    for (const n of s.nodes) if (n.n <= 0 && n.re <= s.day) n.n = C.NODES[n.type].n;
    for (const w of s.wolves) w.flee = true;
    const m = s.mate;
    if (m.state === 'none' && s.day >= C.MATE.arrive) {
      const a = rand(0, Math.PI * 2);
      Object.assign(m, { state: 'waiting', x: Math.cos(a) * 17, z: Math.sin(a) * 17 });
    }
    s.xp += xp;
    s.report = { day: s.day, xp, rain: survivedRain, ...s.today, mateHere: m.state === 'waiting' && s.day === C.MATE.arrive, goal: s.day === C.GOAL_DAY };
    s.today = freshToday();
    this.emit('dawn');
  }

  gainXp(n) { this.s.xp += n; this.checkLevel(); }

  checkLevel() {
    const s = this.s;
    if (s.cards || s.report || s.xp < C.XP.need(s.lv)) return;
    const pool = Object.keys(C.PERKS).filter(id => this.perk(id) < C.PERKS[id].max);
    s.xp -= C.XP.need(s.lv);
    s.lv++;
    s.cards = pool.sort(() => Math.random() - 0.5).slice(0, 3);
    if (!s.cards.length) s.cards = null;
    this.emit('level');
  }

  // ---------- 移动与碰撞 ----------
  /** 绕开木屋走向目标；返回单位方向 */
  steer(a, goal) {
    const inA = isInside(a), inG = isInside(goal);
    let g = goal;
    if (inA !== inG) {
      const edge = inA ? { x: 0, z: HD + 1.2 } : Math.abs(a.x) < 0.45 && a.z > 0 ? { x: 0, z: HD - 1 } : PORCH;
      g = inA && Math.abs(a.x) > 0.4 ? { x: 0, z: HD - 0.8 } : edge;
    }
    if (!inA && !inG && Math.abs(a.x) < GAP && a.z > 0 && a.z < HD + 1) g = PORCH; // 先完全走出门洞
    else if (!inA && (!inG || g === PORCH)) g = aroundCabin(a, g);
    const dx = g.x - a.x, dz = g.z - a.z, d = Math.hypot(dx, dz) || 1;
    return { x: dx / d, z: dz / d };
  }

  /** 自动回屋：从门口向外做一次网格寻路，沿距离递减的方向走 */
  homeward(p) {
    const inner = { x: 0, z: 0.6 };
    if (isInside(p) || Math.hypot(p.x, p.z - PORCH.z) < 1 || (Math.abs(p.x) < 0.45 && p.z > 0 && p.z < PORCH.z + 1)) return this.steer(p, inner);
    this.flow ||= buildFlow(this.s.nodes);
    const { size: N, cell, next } = this.flow;
    const idx = v => clamp(Math.round(v / cell) + (N >> 1), 0, N - 1);
    let c = idx(p.z) * N + idx(p.x);
    if (next[c] < 0) return this.steer(p, PORCH);
    c = next[c];
    if (next[c] >= 0) c = next[c];
    const g = { x: ((c % N) - (N >> 1)) * cell, z: (Math.floor(c / N) - (N >> 1)) * cell };
    const d = dist(g, p) || 1;
    return { x: (g.x - p.x) / d, z: (g.z - p.z) / d };
  }

  moveActor(a, dx, dz, r, solid) {
    const was = isInside(a);
    a.x += dx; a.z += dz;
    const ex = HW + r, ez = HD + r;
    const gapOk = this.doorPassable || a.ghost;
    const inGap = Math.abs(a.x) < GAP && a.z > 0;
    if (Math.abs(a.x) < ex && Math.abs(a.z) < ez) {
      if (inGap && gapOk) {
        if (a.z > HD - r) a.x = clamp(a.x, -(GAP - r * 0.6), GAP - r * 0.6);
      } else if (was) {
        a.x = clamp(a.x, -HW + r, HW - r);
        if (a.z > HD - r && a === this.s.player && Math.abs(a.x) < GAP) this.emit('bump');
        a.z = clamp(a.z, -HD + r, HD - r);
      } else {
        const px = ex - Math.abs(a.x), pz = ez - Math.abs(a.z);
        if (px < pz) a.x = Math.sign(a.x) * ex; else a.z = Math.sign(a.z) * ez;
      }
    }
    if (solid && !isInside(a)) {
      for (const n of this.s.nodes) {
        if (n.n <= 0 && n.type !== 'pond') continue;
        const d = dist(n, a), min = C.NODES[n.type].r + r;
        if (d < min) {
          const nx = (a.x - n.x) / (d || 1), nz = (a.z - n.z) / (d || 1);
          a.x = n.x + nx * min;
          a.z = n.z + nz * min;
        }
      }
    }
    const d = Math.hypot(a.x, a.z), R = C.WORLD.radius;
    if (d > R) { a.x *= R / d; a.z *= R / d; }
  }

  movePlayer(dt) {
    const s = this.s, p = s.player, was = this.inside;
    let { x, z } = this.input;
    const mag = Math.hypot(x, z);
    if (mag > 0.15) { s.auto = null; s.task = null; s.rest = false; if (mag > 1) { x /= mag; z /= mag; } }
    else if (s.auto === 'home') {
      if (!this.doorPassable && Math.hypot(p.x, p.z - PORCH.z) < 1.2) this.toggleDoor();
      const v = this.homeward(p);
      x = v.x; z = v.z;
      if (this.inside && p.z < 1) {
        s.auto = null; x = z = 0;
        if (s.cabin.door && !this.breached) this.toggleDoor();
      }
    } else x = z = 0;
    p.moving = Math.hypot(x, z) > 0.05;
    if (p.moving) {
      p.dir = Math.atan2(x, z);
      const sp = C.PLAYER.speed * (1 + 0.08 * this.perk('swift')) * (p.food <= 0 || p.water <= 0 ? 0.8 : 1);
      this.moveActor(p, x * sp * dt, z * sp * dt, C.PLAYER.r, true);
    }
    if (this.inside && !was) this.unload();
  }

  unload() {
    const s = this.s, got = {};
    for (const k in s.bag) if (s.bag[k]) { got[k] = s.bag[k]; s.store[k] += s.bag[k]; s.bag[k] = 0; }
    if (Object.keys(got).length) this.emit('unload', { got });
  }

  // ---------- 采集与战斗 ----------
  doTask(dt) {
    const s = this.s, p = s.player;
    p.cd = Math.max(0, p.cd - dt);
    if (!s.task || p.cd > 0) return;
    if (s.task.wolf != null) {
      const w = s.wolves.find(w => w.id === s.task.wolf);
      s.task = null;
      if (!w || dist(w, p) > C.PLAYER.reach + (this.inside ? 2.4 : 1.2)) return;
      p.cd = C.PLAYER.swing; p.swing = (p.swing || 0) + 1;
      p.dir = Math.atan2(w.x - p.x, w.z - p.z);
      const dmg = C.PLAYER.dmg * C.TOOLS[s.tool].dmg * (1 + 0.25 * this.perk('strong')) * rand(0.9, 1.1);
      w.hp -= dmg;
      w.stun = 0.35;
      const d = dist(w, p) || 1;
      this.moveActor(w, (w.x - p.x) / d * 1.3, (w.z - p.z) / d * 1.3, 0.5);
      this.emit('hit', { x: w.x, z: w.z, dmg: Math.round(dmg) });
      if (w.hp <= 0) {
        w.dead = true; s.kills++; s.today.kills++;
        this.emit('kill', { x: w.x, z: w.z });
        this.gainXp(C.WOLF.xp);
      }
      return;
    }
    const n = s.nodes[s.task.node], def = C.NODES[n.type];
    if (n.n <= 0 || dist(n, p) - def.r > 1.7) { s.task = null; return; }
    p.cd = C.PLAYER.swing; p.swing = (p.swing || 0) + 1;
    p.dir = Math.atan2(n.x - p.x, n.z - p.z);
    let eff = C.PLAYER.unitPerSwing;
    if (n.type === 'tree' || n.type === 'rock' || n.type === 'ore') eff *= C.TOOLS[s.tool].eff;
    if (n.type === 'rock' || n.type === 'ore') eff *= 1 + 0.35 * this.perk('mason');
    n.prog = (n.prog || 0) + eff;
    this.emit('swing', { node: n.type, id: n.id });
    while (n.prog >= 1 && n.n > 0) {
      n.prog -= 1;
      if (n.type !== 'pond') n.n--;
      s.frac += this.mode.yield;
      let got = Math.floor(s.frac);
      s.frac -= got;
      if (n.type === 'tree' && Math.random() < 0.35 * this.perk('lumber')) got *= 2;
      got = Math.min(got, this.bagCap - this.bagUsed);
      if (got > 0) {
        s.bag[def.res] += got; s.today[def.res] += got;
        this.emit('gain', { res: def.res, n: got, x: n.x, z: n.z });
      }
      if (this.bagUsed >= this.bagCap) {
        s.task = null;
        this.emit('toast', { text: '背包满了，回屋放下吧' });
        break;
      }
    }
    if (n.n <= 0) { n.re = s.day + def.regrow; n.prog = 0; s.task = null; this.emit('deplete', { id: n.id }); }
  }

  hurt(n, cause) { this.s.player.hp -= n; this.s.lastHurt = cause; }

  // ---------- 生存数值 ----------
  vitals(dt, k) {
    const s = this.s, p = s.player, V = C.VITALS, inside = this.inside, night = s.phase === 'night';
    const thrift = 1 - 0.15 * this.perk('thrift');
    p.food = Math.max(0, p.food - V.food * thrift * k);
    p.water = Math.max(0, p.water - V.water * thrift * k);

    let t = 0;
    const cab = this.cabinDef, shelter = this.sheltered;
    if (s.phase === 'day') t = inside ? V.tempDayIn : V.tempDayOut;
    if (night) t = shelter ? V.tempNightIn * (1 - cab.cold) : V.tempNightOut;
    if (s.rain.on) t += shelter ? V.tempRainIn * this.rainPower() * (1 - cab.rain) : V.tempRainOut;
    if (t < 0) t *= Math.max(0.25, 1 - 0.25 * this.perk('warm'));
    s.warm = inside && s.cabin.lit;
    if (s.warm) t += V.fire;
    p.temp = clamp(p.temp + t * k, 0, 100);

    if (p.food <= 0) this.hurt(-V.starveHp * k, '饿倒了');
    if (p.water <= 0) this.hurt(-V.thirstHp * k, '渴倒了');
    if (p.temp < V.coldAt) this.hurt(-V.coldHp * k, '冻僵了');
    if (Math.min(p.food, p.water, p.temp) > V.regenAt) p.hp = Math.min(this.maxHp, p.hp + V.regen * k);

    s.fogHurt = false;
    if (night && !shelter) {
      s.outT += dt;
      const F = C.NIGHT_FOG;
      if (s.outT > F.grace) {
        const f = Math.min(F.max, F.dps + (s.outT - F.grace) * F.ramp) * (1 - 0.3 * this.perk('fog')) * (inside ? 0.3 : 1);
        this.hurt(f * dt, '被黑夜的迷雾吞没了');
        s.fogHurt = true;
      }
    } else s.outT = Math.max(0, s.outT - dt * 2);
  }

  rainPower() { return 1 + C.RAIN.ramp * this.s.rain.count; }

  cabinTick(k) {
    const s = this.s, c = s.cabin;
    const wants = c.fire && c.lv >= 2 && (s.phase !== 'day' || s.rain.on);
    if (wants) {
      c.fuel -= k;
      if (c.fuel <= 0) {
        if (s.store.wood > 0) { s.store.wood--; c.fuel = C.VITALS.fireWoodEvery; } else c.fuel = 0;
      }
    }
    c.lit = !!wants && c.fuel > 0;
    if (s.rain.on) this.damageCabin(C.RAIN.cabin * this.rainPower() * (1 - this.cabinDef.rain) / 600 * k);
  }

  damageCabin(n) {
    const c = this.s.cabin;
    if (c.broken) return;
    c.hp -= n; this.s.today.cabinLost += n;
    if (c.hp <= 0) {
      c.hp = 0; c.broken = true; this.s.rest = false;
      this.emit('breach');
    }
  }

  // ---------- 狼 ----------
  spawnWolf(stalk) {
    const s = this.s, a = rand(0, Math.PI * 2);
    const c = stalk ? s.player : { x: 0, z: 0 }, r = stalk ? 15 : 24;
    s.wolves.push({
      id: ++s.uid, x: c.x + Math.cos(a) * r, z: c.z + Math.sin(a) * r, dir: 0,
      hp: s.day === 1 ? 14 : C.WOLF.hp + C.WOLF.hpPerDay * s.day, cd: 1, stun: 0,
      slot: rand(-1, 1),
    });
    this.emit('howl');
  }

  spawnWolves(dt) {
    const s = this.s;
    if (s.phase !== 'night') return;
    while (s.spawns.length && s.spawns[0] <= s.phaseT) { s.spawns.shift(); this.spawnWolf(false); }
    if (!this.inside && s.outT > C.NIGHT_FOG.grace) {
      s.stalkT = (s.stalkT || 0) + dt;
      if (s.stalkT > C.WOLF.stalkEvery && s.wolves.length < C.WOLF.max) { s.stalkT = 0; this.spawnWolf(true); }
    }
  }

  wolfTick(w, dt) {
    const s = this.s, p = s.player;
    w.cd -= dt;
    w.biting = false;
    if (w.stun > 0) { w.stun -= dt; w.moving = false; return; }
    if (w.flee) {
      const d = Math.hypot(w.x, w.z) || 1;
      const v = isInside(w) ? this.steer(w, { x: 0, z: 30 }) : aroundVec(w, { x: w.x / d * 60, z: w.z / d * 60 });
      this.moveActor(w, v.x * 7 * dt, v.z * 7 * dt, 0.5);
      w.dir = Math.atan2(v.x, v.z); w.moving = true;
      if (d > 34) w.dead = true;
      return;
    }
    const canReach = !this.inside || this.doorPassable || isInside(w);
    const goal = canReach ? p : { x: w.slot * 1.7, z: HD + 1.4 };
    const d = dist(w, goal);
    if (canReach ? d > 1.25 : d > 0.35) {
      const v = this.steer(w, goal), sp = C.WOLF.speed * (d > 14 ? 0.75 : 1);
      this.moveActor(w, v.x * sp * dt, v.z * sp * dt, 0.5);
      w.dir = Math.atan2(v.x, v.z); w.moving = true;
      return;
    }
    w.moving = false;
    w.dir = canReach ? Math.atan2(p.x - w.x, p.z - w.z) : Math.PI;
    if (canReach && isInside(w) !== this.inside && Math.abs(w.x) > GAP) return;
    w.biting = true;
    if (s.rest) { s.rest = false; this.emit('toast', { text: '有东西在扒门！', bad: 1 }); }
    if (w.cd > 0) return;
    if (canReach) {
      w.cd = C.WOLF.biteEvery;
      this.hurt(C.WOLF.bite, '被狼扑倒了');
      this.emit('bitten');
    } else {
      w.cd = C.WOLF.cabinEvery;
      this.damageCabin(C.WOLF.cabinBite * (1 + 0.08 * s.day));
      this.emit('scratch');
    }
  }

  // ---------- 伙伴 ----------
  mateTick(dt, k) {
    const s = this.s, m = s.mate;
    if (['none', 'waiting', 'gone'].includes(m.state)) return;
    m.ghost = true;
    m.hunger = Math.max(0, m.hunger - C.MATE.hungerPerDay / 900 * k);
    m.moving = false; m.working = false;

    // 吃饭：配给打开时，饿了就领 1 份粮
    if (m.ration && m.hunger < 45 && isInside(m)) {
      const meal = C.MATE.meal;
      if (this.has(meal)) {
        this.pay(meal); m.hunger = Math.min(100, m.hunger + 75);
        this.emit('mateAte');
      }
    }
    // 偷吃：饿过头时，会从储备里拿
    if (m.hunger < C.MATE.stealAt && isInside(m)) {
      m.stealT += k;
      if (m.stealT > C.MATE.stealEvery) {
        m.stealT = 0;
        const n = Math.min(s.store.berry, 3 + Math.floor(Math.random() * 4));
        if (n > 0) {
          s.store.berry -= n; s.today.stolen += n;
          m.hunger = Math.min(100, m.hunger + n * 9);
          this.emit('steal', { n });
        } else this.emit('toast', { text: `${m.name}饿得翻遍了储物箱，什么也没找到`, bad: 1 });
      }
    }

    const go = (goal, stop) => {
      if (dist(m, goal) <= stop) return true;
      const v = this.steer(m, goal), sp = C.MATE.speed * (m.hunger < 25 ? 0.6 : 1);
      this.moveActor(m, v.x * sp * dt, v.z * sp * dt, 0.35);
      m.dir = Math.atan2(v.x, v.z); m.moving = true;
      return false;
    };
    const home = { x: 0.7, z: -1.7 };
    const work = s.phase === 'day' && !s.rain.on && m.hunger > 8;
    if (!work || m.load >= C.MATE.carry) {
      if (go(home, 0.4) && m.load) {
        const n = Math.round(m.load * this.mode.yield);
        s.store.wood += n; s.today.mateWood += n; m.load = 0;
        this.emit('mateDrop', { n });
      }
      if (m.load === 0) m.node = null;
      return;
    }
    let n = m.node != null ? s.nodes[m.node] : null;
    // 天亮后肚子饿、家里有粮且开了配给，就先吃再出门
    if (isInside(m) && m.hunger < 45 && m.ration && this.has(C.MATE.meal)) return;
    if (!n || n.n <= 0) {
      let bd = C.MATE.range; n = null;
      for (const t of s.nodes) if (t.type === 'tree' && t.n > 0 && Math.hypot(t.x, t.z) < C.MATE.range) {
        const d = dist(t, m);
        if (d < bd || !n) { n = t; bd = d; }
      }
      m.node = n ? n.id : null; m.t = 0;
      if (!n) { go(home, 0.4); return; }
    }
    if (go(n, 1.2)) {
      m.working = true; m.dir = Math.atan2(n.x - m.x, n.z - m.z);
      m.t += dt * (m.hunger < 35 ? 0.5 : 1);
      if (m.t > C.MATE.perWood) {
        m.t = 0; m.load++; n.n--;
        if (n.n <= 0) { n.re = s.day + C.NODES.tree.regrow; this.emit('deplete', { id: n.id }); }
      }
    }
  }

  /** 新手引导：一句话说明现在该做什么 */
  objective() {
    const s = this.s, bagWood = s.bag.wood + s.store.wood;
    if (this.breached) return '门被撞坏了，快去制作台修屋';
    if (s.phase === 'night' && !this.inside) return '天黑了，立刻回屋！';
    if (s.phase === 'dusk' && !this.inside) return '黄昏了，带上物资回屋关门';
    if (this.inside && s.phase !== 'day' && s.cabin.door) return '把门关上';
    if (s.day > 2) return '';
    if (s.tool === 0) return bagWood < 8 ? `靠近树，按右下按钮砍 8 根木头（${bagWood}/8）` : this.inside ? '打开制作台，造一把木斧' : '木头够了，回屋造木斧';
    if (s.tool === 1) {
      const c = C.TOOLS[2].cost, st = s.bag.stone + s.store.stone;
      return bagWood < c.wood || st < c.stone ? `为石斧备料：木 ${Math.min(bagWood, c.wood)}/${c.wood}，石 ${Math.min(st, c.stone)}/${c.stone}` : '材料齐了，回屋造石斧';
    }
    if (s.mate.state === 'waiting') return '林子里有人在等你，跟着箭头去看看';
    if (s.cabin.lv === 1) return '攒木头和石头升级木屋，第 3 天有暴雨';
    return '';
  }
}

// ---------- 工具函数 ----------
function buildFlow(nodes) {
  const cell = 0.6, half = Math.ceil((C.WORLD.radius + 1) / cell), N = half * 2 + 1;
  const wall = new Uint8Array(N * N), next = new Int32Array(N * N).fill(-1);
  const fill = (x, z, rx, rz, round) => {
    for (let j = Math.floor((z - rz) / cell) + half; j <= Math.ceil((z + rz) / cell) + half; j++)
      for (let i = Math.floor((x - rx) / cell) + half; i <= Math.ceil((x + rx) / cell) + half; i++) {
        if (i < 0 || j < 0 || i >= N || j >= N) continue;
        const dx = (i - half) * cell - x, dz = (j - half) * cell - z;
        if (round ? dx * dx + dz * dz < rx * rx : Math.abs(dx) < rx && Math.abs(dz) < rz) wall[j * N + i] = 1;
      }
  };
  for (const n of nodes) if (n.n > 0 || n.type === 'pond') { const r = C.NODES[n.type].r + 0.42; fill(n.x, n.z, r, r, true); }
  fill(0, 0, HW + 0.42, HD + 0.42, false);
  const start = (Math.round(PORCH.z / cell) + half) * N + half;
  const near = Array.from({ length: 48 }, () => []), cost = new Float32Array(N * N).fill(1e9);
  // 桶式 Dijkstra：直走 5、斜走 7。先扩展空地，墙内的格子只作为“走出来”的起点
  cost[start] = 0; near[0].push(start); next[start] = -1;
  for (let c = 0, idle = 0; idle < 48; c++) {
    const q = near[c % 48];
    idle = q.length ? 0 : idle + 1;
    for (const at of q.splice(0)) {
      if (cost[at] !== c) continue;
      const x = at % N, z = (at / N) | 0;
      for (let dz = -1; dz <= 1; dz++) for (let dx = -1; dx <= 1; dx++) {
        if (!dx && !dz) continue;
        const X = x + dx, Z = z + dz, to = Z * N + X;
        if (X < 0 || Z < 0 || X >= N || Z >= N) continue;
        if (wall[at] && !wall[to]) continue;
        if (dx && dz && !wall[at] && !wall[to] && (wall[z * N + X] || wall[Z * N + x])) continue;
        const nc = c + (dx && dz ? 7 : 5) + (wall[to] ? 30 : 0);
        if (nc < cost[to]) { cost[to] = nc; next[to] = at; near[nc % 48].push(to); }
      }
    }
  }
  return { size: N, cell, next };
}
function aroundCabin(a, g) {
  // 线段穿过木屋时，先走到最近的拐角；拐角比碰撞体更靠外，避免在墙角来回抖动
  const bx = HW + 1.1, bz = HD + 1.1;
  const hit = (p, q) => {
    let t0 = 0, t1 = 1;
    for (const [o, d, b] of [[p.x, q.x - p.x, HW + 0.3], [p.z, q.z - p.z, HD + 0.3]]) {
      if (Math.abs(d) < 1e-6) { if (Math.abs(o) >= b) return false; continue; }
      let u = (-b - o) / d, v = (b - o) / d;
      if (u > v) [u, v] = [v, u];
      t0 = Math.max(t0, u); t1 = Math.min(t1, v);
      if (t0 >= t1) return false;
    }
    return true;
  };
  if (!hit(a, g)) return g;
  let best = null, bd = 1e9;
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
    const c = { x: sx * bx, z: sz * bz };
    if (dist(a, c) < 0.3 || hit(a, c)) continue;
    const d = dist(a, c) + dist(c, g) + (hit(c, g) ? 6 : 0);
    if (d < bd) { bd = d; best = c; }
  }
  return best || g;
}
function aroundVec(a, g) {
  const t = aroundCabin(a, g), dx = t.x - a.x, dz = t.z - a.z, d = Math.hypot(dx, dz) || 1;
  return { x: dx / d, z: dz / d };
}

const empty = () => ({ wood: 0, stone: 0, berry: 0, water: 0, ore: 0 });
const freshToday = () => ({ ...empty(), kills: 0, mateWood: 0, stolen: 0, cabinLost: 0 });

function makeNodes() {
  const nodes = [];
  const place = (type, min, max) => {
    const def = C.NODES[type];
    for (let i = 0; i < 80; i++) {
      const a = rand(0, Math.PI * 2), r = Math.sqrt(rand(min * min, max * max));
      const n = { x: Math.cos(a) * r, z: Math.sin(a) * r };
      if (Math.abs(n.x) < 2.2 && n.z > 0 && n.z < 16) continue; // 门前留一条路
      if (nodes.some(o => dist(o, n) < def.r + C.NODES[o.type].r + 1.3)) continue;
      nodes.push({ id: nodes.length, type, x: n.x, z: n.z, n: def.n, re: 0, rot: rand(0, 6.28), size: rand(0.85, 1.25) });
      return;
    }
  };
  for (const type of ['pond', 'ore', 'rock', 'bush', 'tree']) {
    const d = C.NODES[type];
    for (let i = 0; i < d.count; i++) i < d.near ? place(type, d.min - 1, d.min + 5) : place(type, d.min, d.max);
  }
  return nodes;
}

function newState(mode) {
  return {
    v: 1, mode, time: 0, uid: 0, day: 1, phase: 'day', phaseT: 0, phaseDur: C.MODES[mode].day * C.FIRST_DAY.day,
    player: { x: 0, z: HD + 6.5, dir: Math.PI, hp: 100, food: 85, water: 80, temp: 90, cd: 0 },
    lv: 1, xp: 0, perks: {}, tool: 0, kills: 0, frac: 0,
    bag: empty(), store: { ...empty(), berry: 3, water: 3 },
    cabin: { lv: 1, hp: 80, door: true, broken: false, fire: true, fuel: 0, lit: false },
    nodes: makeNodes(), wolves: [], spawns: [], outT: 0,
    mate: { name: C.MATE.name, state: 'none', x: 0, z: 0, dir: 0, hunger: 60, ration: true, load: 0, t: 0, stealT: 0, node: null },
    rain: { next: C.RAIN.first, on: false, count: 0 },
    today: freshToday(), report: null, cards: null, offer: null, over: null, task: null, auto: null, rest: false,
  };
}
