import assert from 'node:assert/strict';
import * as C from '../src/config.js';
import { Game } from '../src/sim.js';
import { playRun } from './bot.mjs';
const run = (g, sec, dt = 1 / 30) => { const ev = []; for (let t = 0; t < sec; t += dt) { g.step(dt); ev.push(...g.drain()); } return ev; };
const at = (g, phase, inside = true) => { g.s.phase = phase; g.s.phaseT = 0; g.s.phaseDur = 9999; g.s.spawns = []; Object.assign(g.s.player, inside ? { x: 0, z: 0 } : { x: 14, z: 14 }); g.s.cabin.door = false; };
const T = {
  '黑夜在屋外掉血并被追击，屋内关门安全'() {
    const a = new Game('std'); at(a, 'night', false); run(a, 15);
    assert(a.s.player.hp < 90); assert(a.s.wolves.length > 0);
    const b = new Game('std'); at(b, 'night'); run(b, 15); assert(b.s.player.hp > 99); assert.equal(b.s.wolves.length, 0);
  },
  '狼撞门，耐久归零后破门，修理后恢复'() {
    const g = new Game('std'); at(g, 'night'); g.s.cabin.hp = 6; g.spawnWolf(false); g.s.player.hp = 1e6;
    const ev = run(g, 40); assert(ev.some(e => e.type === 'breach')); assert(g.breached && g.s.player.hp < 1e6);
    g.s.store.wood = g.s.store.stone = 99; g.repair(); assert(!g.breached); assert.equal(g.s.cabin.hp, 25);
  },
  '隔门能击退狼并得经验'() {
    const g = new Game('std'); at(g, 'night'); g.s.player.z = 2; g.spawnWolf(false); Object.assign(g.s.wolves[0], { x: 0, z: 6, slot: 0 });
    for (let i = 0; i < 400 && g.s.wolves.length; i++) { g.act(); run(g, 0.1); g.drain(); g.s.report = null; }
    assert.equal(g.s.kills, 1); assert.equal(g.s.xp, C.WOLF.xp);
  },
  '暴雨掉耐久和体温，木屋等级能抵消'() {
    const loss = lv => { const g = new Game('std'); at(g, 'night'); g.s.cabin.lv = lv; g.s.cabin.hp = C.CABINS[lv].hp; g.s.cabin.fire = false; g.s.rain.on = true; run(g, 200); return [C.CABINS[lv].hp - g.s.cabin.hp, 90 - g.s.player.temp]; };
    const [a, b] = [loss(1), loss(3)]; assert(a[0] > b[0] * 2 && b[0] > 0, a + ' ' + b); assert(a[1] > b[1] * 1.5);
  },
  '伙伴停粮后会偷吃；给粮则正常领一份'() {
    const mk = ration => { const g = new Game('std'); at(g, 'night'); Object.assign(g.s.mate, { state: 'idle', x: 2.2, z: -1.2, hunger: 30, ration }); g.s.store.berry = 20; g.s.store.water = 20; return [g, run(g, 90)]; };
    const [g, ev] = mk(false); assert(ev.some(e => e.type === 'steal')); assert(g.s.store.berry < 20);
    const [h, ev2] = mk(true); assert(!ev2.some(e => e.type === 'steal')); assert.equal(h.s.store.berry, 17);
  },
  '存档往返一致'() {
    const g = new Game('quick'); run(g, 20); const s = JSON.parse(JSON.stringify(g.s)); for (const n of s.nodes) if (n.type === 'pond') n.n = Infinity;
    assert.deepEqual(new Game(s.mode, s).s, JSON.parse(JSON.stringify(g.s), (k, v) => k === 'n' && v === null ? Infinity : v)); run(new Game(s.mode, s), 5);
  },
  '背包有上限，进屋自动入库'() {
    const g = new Game('std'), t = g.s.nodes.find(n => n.type === 'tree'); g.s.bag.wood = g.bagCap - 1; g.s.player.x = t.x + 0.9; g.s.player.z = t.z;
    g.act(); run(g, 8); assert.equal(g.bagUsed, g.bagCap); g.goHome(); run(g, 40); assert(g.inside); assert.equal(g.bagUsed, 0); assert.equal(g.s.store.wood, g.bagCap); assert(!g.s.cabin.door);
  },
  '任意位置都能自动回屋'() {
    for (let i = 0; i < 60; i++) { const g = new Game('std'), a = Math.random() * 6.28, r = 12 + Math.random() * 40; Object.assign(g.s.player, { x: Math.cos(a) * r, z: Math.sin(a) * r }); g.goHome(); run(g, 25, 0.05); assert(g.inside, `卡在 ${g.s.player.x},${g.s.player.z}`); }
  },
  '机器人能完成 8 天的完整一局'() {
    const rs = [0, 1, 2, 3].map(() => playRun({ mode: 'quick', days: 9 })); assert(rs.some(r => r.g.s.day >= 8 && r.dayLog.some(d => d.goal)), rs.map(r => r.g.s.day + (r.g.s.over?.cause || '')).join());
  },
};
let bad = 0;
for (const [n, f] of Object.entries(T)) try { f(); console.log('✓', n); } catch (e) { bad++; console.log('✗', n, '\n', e.message.slice(0, 500)); }
console.log(bad ? `${bad} 项失败` : '全部通过'); process.exit(bad ? 1 : 0);
