// 所有可调数值都在这里。改平衡只需要动这个文件。
// 生存类速率以“标准秒”计（标准模式一天 900 秒）；快速模式用 k 把它们等比加速。

export const MODES = {
  std:   { name: '标准', day: 300, dusk: 60, night: 540, yield: 1,   bag: 30, k: 1 },
  quick: { name: '快速试玩', day: 80, dusk: 20, night: 140, yield: 2.5, bag: 70, k: 3.75 },
};
export const FIRST_DAY = { day: 1.25, night: 0.5 }; // 新手保护：第 1 天白天更长、黑夜更短
export const GOAL_DAY = 8;                          // 活到第 8 天黎明 = 撑过 7 夜

export const WORLD = { radius: 54 };
export const CABIN = { hw: 3.6, hd: 3.0, gap: 0.75 }; // 半宽、半深、门洞半宽；门朝 +z

export const RES = {
  wood:  { name: '木头' },
  stone: { name: '石头' },
  berry: { name: '浆果' },
  water: { name: '水' },
  ore:   { name: '青铜矿' },
};

export const NODES = {
  tree: { res: 'wood',  verb: '砍树',   r: 0.45, n: 6, count: 150, near: 9, min: 9,  max: 52, regrow: 2 },
  rock: { res: 'stone', verb: '采石',   r: 0.85, n: 7, count: 42,  near: 4, min: 10, max: 50, regrow: 3 },
  bush: { res: 'berry', verb: '采浆果', r: 0.6,  n: 4, count: 30,  near: 3, min: 9,  max: 48, regrow: 2 },
  pond: { res: 'water', verb: '打水',   r: 2.1,  n: Infinity, count: 6, near: 1, min: 12, max: 44, regrow: 0 },
  ore:  { res: 'ore',   verb: '采矿',   r: 0.85, n: 6, count: 10,  near: 0, min: 30, max: 50, regrow: 3, tool: 2 },
};

export const TOOLS = [
  { name: '徒手', eff: 0.6, dmg: 0.6 },
  { name: '木斧', eff: 1.0, dmg: 1.0, cost: { wood: 8 }, note: '砍伐更快，能防身' },
  { name: '石斧', eff: 1.5, dmg: 1.6, cost: { wood: 40, stone: 24 }, note: '可开采远处的青铜矿' },
  { name: '青铜斧', eff: 2.2, dmg: 2.5, cost: { wood: 80, ore: 30 }, cabin: 3, note: '两三下击退一只狼' },
];

export const CABINS = [
  null,
  { name: '破旧小木屋', hp: 100, cold: 0,   heat: 0,   rain: 0 },
  { name: '加固原木屋', hp: 220, cold: 0.2, heat: 0,   rain: 0.3, cost: { wood: 110, stone: 50 }, note: '解锁营火和雨水桶' },
  { name: '石基壁炉屋', hp: 400, cold: 0.5, heat: 0.3, rain: 0.6, cost: { wood: 320, stone: 180 }, note: '解锁石炉，可炼青铜' },
];
export const REPAIR = { cost: { wood: 4, stone: 1 }, hp: 25 };
export const COLLECTOR = { perDay: 3, rain: 6 };    // 雨水桶每天产水、暴雨夜额外产水

export const VITALS = {
  food: 65 / 900, water: 90 / 900,
  berry: 10, drink: 15,
  tempDayOut: 0.25, tempDayIn: 0.15, tempNightOut: -0.3, tempNightIn: -0.09,
  tempRainOut: -0.35, tempRainIn: -0.08,
  fire: 0.16, fireWoodEvery: 45,
  coldAt: 20, coldHp: -0.25, starveHp: -0.15, thirstHp: -0.2,
  regen: 0.07, regenAt: 35,
};
export const NIGHT_FOG = { grace: 4, dps: 2, ramp: 0.12, max: 6 }; // 真实秒：黑夜在屋外掉血，越久越疼

export const PLAYER = { speed: 5.6, r: 0.4, swing: 0.45, unitPerSwing: 0.4, dmg: 8, reach: 2.7 };
export const WOLF = {
  hp: 24, hpPerDay: 3, speed: 5.0, bite: 8, biteEvery: 1.2,
  cabinBite: 1.3, cabinEvery: 1.5, xp: 12,
  perNight: [0, 1, 3, 4, 5, 6, 7, 8], max: 10, stalkEvery: 9,
};
export const RAIN = { first: 3, every: 3, cabin: 90, ramp: 0.35, xp: 30 }; // 第 3、6、9…天黄昏到黎明

export const MATE = {
  name: '阿木', arrive: 2, speed: 4.2, carry: 3, perWood: 4, range: 26,
  hungerPerDay: 75, meal: { berry: 3, water: 2 }, stealAt: 35, stealEvery: 60,
};

export const XP = { need: lv => 40 + (lv - 1) * 35, dawn: day => 40 + day * 6 };

export const PERKS = {
  lumber: { name: '好木匠', text: '砍树有 35% 几率掉双倍木头', max: 3 },
  mason:  { name: '开山手', text: '采石、采矿速度 +35%', max: 3 },
  warm:   { name: '厚皮袄', text: '体温流失 -25%', max: 3 },
  hardy:  { name: '硬骨头', text: '生命上限 +20，并立刻回复 20', max: 4 },
  strong: { name: '猎人之臂', text: '对野兽伤害 +25%', max: 4 },
  swift:  { name: '林间快步', text: '移动速度 +8%', max: 3 },
  bag:    { name: '大背篓', text: '背包容量 +40%', max: 3 },
  thrift: { name: '省着过', text: '饱食和水分消耗 -15%', max: 3 },
  fixer:  { name: '老房东', text: '每次修屋多恢复 40% 耐久', max: 3 },
  fog:    { name: '不怕雾', text: '黑夜在屋外掉血 -30%', max: 2 },
};
