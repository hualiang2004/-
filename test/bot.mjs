// 用一个会按常识行动的机器人在 node 里跑整局，检查平衡和逻辑。
import * as C from '../src/config.js';
import { Game, isInside } from '../src/sim.js';
const D = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

export function playRun({ mode = 'std', days = 8, skill = 1, mateOk = true, log = null } = {}) {
  const g = new Game(mode), s = () => g.s, dt = 1 / 20;
  const count = {}, dayLog = [];
  let think = 0, guard = 0, want = null, wantId = null, stuck = 0, last = null;
  while (!g.s.over && g.s.day < days && guard++ < 3e6) {
    const st = g.s, p = st.player;
    if (st.report) { dayLog.push({ ...st.report, hp: p.hp | 0, temp: p.temp | 0, food: p.food | 0, water: p.water | 0, tool: st.tool, cab: st.cabin.lv, chp: st.cabin.hp | 0, store: { ...st.store }, lv: st.lv }); g.closeReport(); }
    if (st.cards) g.pickCard(st.cards[0]);
    if (st.offer) g.answerOffer(mateOk);
    think -= dt;
    if (think <= 0) {
      think = 0.25 / skill;
      if (p.food < 60) g.consume('eat');
      if (p.water < 60) g.consume('drink');
      const bag = g.bagUsed, tl = st.phaseDur - st.phaseT, far = Math.hypot(p.x, p.z) / 5;
      const out = st.phase === 'day' && !st.rain.on;
      g.input = { x: 0, z: 0 };
      if (g.inside) {
        want = wantId = null;
        g.craftTool();
        if (st.tool >= 2 || st.cabin.lv > 1) g.upgradeCabin();
        if (st.cabin.hp < g.cabinDef.hp * 0.6) g.repair();
        if (!out) {
          if (st.cabin.door && !g.breached) g.toggleDoor();
          if (g.target()?.kind === 'wolf') g.act();
          else if (st.phase === 'night' && !st.rest && !g.doorPassable && !st.wolves.length) g.toggleRest();
          if (g.breached) for (let i = 0; i < 4; i++) g.repair();
        } else {
          if (!st.cabin.door) g.toggleDoor();
          g.input = Math.abs(p.x) > 0.3 && p.z < C.CABIN.hd - 0.6 ? { x: -Math.sign(p.x), z: 0 } : { x: 0, z: 1 };
        }
      } else if (!out || bag >= g.bagCap || (st.phase === 'day' && tl < far + 1)) g.goHome();
      else if (!st.task) {
        const tot = k => st.bag[k] + st.store[k];
        if (st.mate.state === 'waiting') want = st.mate;
        else if (!want || want.n <= 0 || wantId == null) {
          const tgt = C.TOOLS[st.tool + 1], cab = C.CABINS[st.cabin.lv + 1];
          let res = tot('berry') < 9 ? 'berry' : tot('water') < 9 ? 'water' : st.tool === 2 && st.cabin.lv >= 3 && tot('ore') < C.TOOLS[3].cost.ore ? 'ore'
            : (tgt?.cost.stone || 0) > tot('stone') || st.tool >= 2 && (cab?.cost.stone || 5) > tot('stone') ? 'stone' : 'wood';
          if (st.tool === 0) res = 'wood';
          const c = st.nodes.filter(n => n.n > 0 && C.NODES[n.type].res === res).sort((a, b) => D(a, p) - D(b, p));
          want = c[0] || st.nodes.find(n => n.n > 0); wantId = want.id;
        }
        const t = g.target();
        if (t?.kind === 'mate' || t?.kind === 'wolf' || t?.kind === 'node' && (t.ref === want || C.NODES[t.ref.type].res === C.NODES[want?.type]?.res)) { g.act(); if (t.kind === 'mate') want = null; }
        else {
          const v = g.steer(p, want);
          if (last && D(last, p) < 0.05) stuck++; else stuck = 0;
          last = { x: p.x, z: p.z };
          g.input = stuck > 2 ? { x: v.z + Math.random() - 0.5, z: -v.x + Math.random() - 0.5 } : v;
          if (D(want, p) < 1.2 && want.type) want = null;
        }
      }
    }
    const rep = g.s.rest ? 6 : 1;
    for (let i = 0; i < rep; i++) g.step(dt);
    for (const e of g.drain()) count[e.type] = (count[e.type] || 0) + 1;
    if (!Object.values(p).every(v => typeof v !== 'number' || Number.isFinite(v))) throw new Error('NaN 出现在玩家状态');
  }
  return { g, count, dayLog, real: guard * dt };
}
if (process.argv[1].endsWith('bot.mjs')) {
  const [, , mode = 'std', skill = '1', mate = '1', runs = '1'] = process.argv;
  for (let i = 0; i < +runs; i++) {
    const r = playRun({ mode, days: 9, skill: +skill, mateOk: mate === '1' });
    console.log(mode, 'skill', skill, 'mate', mate, '| 天:工具/木屋/耐久/木/石/矿 ', r.dayLog.map(d => `${d.day}:${d.tool}/${d.cab}/${d.chp}/${d.store.wood}/${d.store.stone}/${d.store.ore}`).join('  '), '| 伙伴木', r.dayLog.map(d => d.mateWood).join(','), '偷', r.dayLog.map(d => d.stolen).join(','), '| 采木', r.dayLog.map(d => d.wood).join(','), '|', r.g.s.over?.cause || '存活', '| 真实分钟', (r.real / 60).toFixed(0));
  }
}
