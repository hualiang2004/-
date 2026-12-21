// 3D 表现层：第三人称镜头，只读游戏状态，不改逻辑。
import * as THREE from 'three';
import * as C from './config.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { U, world, toon, makeGrass, makeSky } from './materials.js';
import { Terrain, SIZE } from './terrain.js';
import { Person, Wolf, dressHero, dressMate, wolfTemplate, part } from './actors.js';
import { makeCabin } from './cabin.js';

const { hw: HW, hd: HD } = C.CABIN;
const V3 = THREE.Vector3, PI = Math.PI;
const lerp = (a, b, t) => a + (b - a) * t, rand = (a, b) => a + Math.random() * (b - a), clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const wrap = a => Math.atan2(Math.sin(a), Math.cos(a));
const hash = n => { const x = Math.sin(n * 127.1 + 11.7) * 43758.5453; return x - Math.floor(x); };
const isIn = a => Math.abs(a.x) < HW && Math.abs(a.z) < HD;

// fog 地平线雾色，glow 太阳方向的光晕，f0→f1 雾从开始到完全遮住的距离
const MOOD = {
  day:   { top: 0x2f8fe0, fog: 0xbfe3ee, glow: 0xfff3cf, cloud: 0xffffff, shade: 0xb7cfe6, hemi: 0xdff1ff, floor: 0x8aa35c, hi: 1.75, sun: 0xfff0cf, si: 2.7, el: 0.95, f0: 24, f1: 74, lamp: 0, star: 0, mist: 0.22, cover: 0.5 },
  dusk:  { top: 0x5b4a9a, fog: 0xf0906a, glow: 0xffd08a, cloud: 0xffc3a0, shade: 0x9a628f, hemi: 0xf6b9b0, floor: 0x7a5f66, hi: 1.6, sun: 0xff9a55, si: 2.5, el: 0.3, f0: 11, f1: 40, lamp: 0.6, star: 0.1, mist: 0.6, cover: 0.44 },
  night: { top: 0x0b1433, fog: 0x1b2d4d, glow: 0x6f8fd0, cloud: 0x33456f, shade: 0x18233f, hemi: 0x6385dc, floor: 0x1c2740, hi: 0.62, sun: 0x86a9ff, si: 0.62, el: 0.8, f0: 4, f1: 17, lamp: 1, star: 1, mist: 0.95, cover: 0.5 },
};
const COLS = ['top', 'fog', 'glow', 'cloud', 'shade', 'hemi', 'floor', 'sun'], NUMS = ['hi', 'si', 'el', 'f0', 'f1', 'lamp', 'star', 'mist', 'cover'];
for (const m of Object.values(MOOD)) for (const k of COLS) m[k] = new THREE.Color(m[k]);
const cloneMood = m => Object.fromEntries(Object.entries(m).map(([k, v]) => [k, v.isColor ? v.clone() : v]));

export class View {
  constructor(canvas, assets) {
    const r = this.r = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    r.shadowMap.enabled = true; r.shadowMap.type = THREE.PCFShadowMap;
    this.dpr = Math.min(devicePixelRatio || 1, 2);
    this.scene = new THREE.Scene(); this.cam = new THREE.PerspectiveCamera(56, 1, 0.15, 400);
    this.yaw = 0; this.pitch = 0.33; this.dist = 6; this.focus = new V3(0, 1.4, 9); this.mood = cloneMood(MOOD.day);
    this.hemi = new THREE.HemisphereLight(); this.sun = new THREE.DirectionalLight();
    this.sun.castShadow = true; this.sun.shadow.mapSize.set(2048, 2048); this.sun.shadow.bias = -0.0008; this.sun.shadow.normalBias = 0.05; this.sun.shadow.intensity = 0.85;
    Object.assign(this.sun.shadow.camera, { left: -17, right: 17, top: 17, bottom: -17, near: 1, far: 80 });
    this.lamp = new THREE.PointLight(0xffb066, 0, 15, 1.3); this.lamp.position.set(0, 2.3, 0.2);
    this.porch = new THREE.PointLight(0xffa552, 0, 16, 1.3); this.porch.position.set(0.9, 2.1, HD + 1.5);
    this.hand = new THREE.PointLight(0xffd29a, 0, 9, 1.4);
    this.sky = makeSky(); this.grass = makeGrass(9000);
    this.scene.add(this.hemi, this.sun, this.sun.target, this.lamp, this.porch, this.hand, this.sky, this.grass);
    this.models(assets);
    this.hero = new Person(assets.hero, assets.anim, dressHero); this.mate = new Person(assets.mate, assets.anim, dressMate);
    this.wolfTpl = wolfTemplate(assets.wolf); this.scene.add(this.hero.root, this.mate.root);
    this.wolves = new Map(); this.corpses = []; this.bits = []; this.falls = []; this.kick = 0; this.cabLv = 0;
    this.hills(); this.weather(); this.resize();
  }

  // ---------- 自然素材 → 可实例化的零件 ----------
  models({ nature }) {
    nature.scene.updateMatrixWorld(true);
    const maps = {}, src = {};
    nature.scene.traverse(o => { if (o.isMesh) { let n = o; while (n && !/^[A-Z]\w+_\w+/.test(n.name)) n = n.parent; const k = o.parent?.isGroup && o.parent !== nature.scene && o.parent.name ? o.parent.name : o.name; (src[k] ||= []).push(o); maps[o.material.name] ||= o.material.map; } });
    const bark = toon({ map: maps.Bark_NormalTree }, { hole: true, rim: 0.15 });
    const leafMat = (map, wind, hole = true) => world(new THREE.MeshLambertMaterial({ map, alphaTest: 0.42, side: THREE.DoubleSide, vertexColors: true }), { leaf: true, wind, hole });
    const L1 = leafMat(maps.Leaves_NormalTree, 0.012), L2 = leafMat(maps.Leaves_Pine, 0.008), L3 = leafMat(maps.Leaves_NormalTree, 0.03, false);
    const herb = world(new THREE.MeshLambertMaterial({ map: maps.Leaves, alphaTest: 0.4, side: THREE.DoubleSide }), { wind: 0.05, up: true, hole: true }), flower = world(new THREE.MeshLambertMaterial({ map: maps.Flowers, alphaTest: 0.4, side: THREE.DoubleSide }), { wind: 0.05, up: true, hole: true });
    const rock = toon({ map: maps.Rocks }, { rim: 0.25 }), peb = toon({ map: maps.PathRocks }, { rim: 0.1 }), mush = toon({ map: maps.Mushrooms }, { rim: 0.2 });
    const flat = c => toon({ color: c }, { rim: 0.3 });
    const geo = o => { const g = new THREE.BufferGeometry(); for (const k of ['position', 'normal', 'uv']) { const a = o.geometry.attributes[k], f = new Float32Array(a.count * a.itemSize); for (let i = 0; i < a.count; i++) for (let j = 0; j < a.itemSize; j++) f[i * a.itemSize + j] = a.getComponent(i, j); g.setAttribute(k, new THREE.BufferAttribute(f, a.itemSize)); } g.setIndex(o.geometry.index.clone()); g.applyMatrix4(o.matrixWorld); return g; };
    // 树冠：法线改成从树心向外（打光柔和蓬松），再加上深下浅的颜色渐变
    const fluff = (g, lo, hi) => {
      g.computeBoundingBox(); const b = g.boundingBox, c = b.getCenter(new V3()), s = b.getSize(new V3()), p = g.attributes.position, n = g.attributes.normal, col = new Float32Array(p.count * 3), A = new THREE.Color(lo), B = new THREE.Color(hi), v = new V3(), k = new THREE.Color();
      for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i); const t = (v.y - b.min.y) / s.y; v.sub(c); v.y += s.y * 0.18; const out = Math.min(1, Math.hypot(v.x / s.x, v.z / s.z) * 2); v.normalize(); n.setXYZ(i, v.x, v.y, v.z); k.copy(A).lerp(B, clamp(t * 0.75 + out * 0.3, 0, 1)).toArray(col, i * 3); }
      g.setAttribute('color', new THREE.BufferAttribute(col, 3)); return g;
    };
    const parts = (name, fn) => { if (!src[name]) throw new Error('素材缺少 ' + name); return src[name].map(o => fn(o, geo(o))); };
    const tree = (name, lo, hi, L) => parts(name, (o, g) => /Bark/.test(o.material.name) ? [g, bark] : [fluff(g, lo, hi), L]);
    const G1 = [0x2f7d1f, 0xa6dc3a], G2 = [0x2b7030, 0x86cf4a], P1 = [0x17583c, 0x5fae52];
    // 远处的树：每三片叶子留一片并放大，看上去差不多，面数只剩三分之一
    const sparse = g => {
      const ix = g.index.array, p = g.attributes.position, par = new Int32Array(p.count).map((_, i) => i), find = i => { while (par[i] !== i) i = par[i] = par[par[i]]; return i; };
      for (let i = 0; i < ix.length; i += 3) { const a = find(ix[i]); par[find(ix[i + 1])] = a; par[find(ix[i + 2])] = a; }
      const grp = new Map(); for (let i = 0; i < p.count; i++) { const r = find(i); let e = grp.get(r); if (!e) grp.set(r, e = { n: 0, c: new V3(), id: grp.size }); e.c.add(new V3().fromBufferAttribute(p, i)); e.n++; }
      if (grp.size < 12) return g; const o = g.clone(), q = o.attributes.position, keep = [], v = new V3();
      for (const e of grp.values()) e.c.divideScalar(e.n);
      for (let i = 0; i < p.count; i++) { const e = grp.get(find(i)); v.fromBufferAttribute(p, i).sub(e.c).multiplyScalar(1.65).add(e.c); q.setXYZ(i, v.x, v.y, v.z); }
      for (let i = 0; i < ix.length; i += 3) if (grp.get(find(ix[i])).id % 3 === 0) keep.push(ix[i], ix[i + 1], ix[i + 2]);
      o.setIndex(keep); return o;
    };
    const K = this.kinds = {};
    const kind = (k, list, o = {}) => { K[k] = { parts: list, cap: 90, shadow: true, near: 60, ...o }; };
    kind('t0', tree('CommonTree_1', ...G1, L1)); kind('t1', tree('CommonTree_3', ...G2, L1)); kind('t2', tree('CommonTree_5', ...G1, L1)); kind('t3', tree('Pine_1', ...P1, L2)); kind('t4', tree('Pine_3', ...P1, L2)); kind('t5', tree('CommonTree_2', 0xd9698a, 0xffc9d6, L1));
    for (let i = 0; i < 6; i++) kind('T' + i, K['t' + i].parts.map(([g, m]) => m === bark ? [g, m] : [sparse(g), m]), { cap: 130, shadow: false });
    kind('stump', [[new THREE.CylinderGeometry(0.36, 0.5, 0.5, 12, 1, true).translate(0, 0.2, 0), bark], [new THREE.CylinderGeometry(0.36, 0.36, 0.03, 16).translate(0, 0.45, 0), flat(0xe8bf83)], [new THREE.CylinderGeometry(0.2, 0.2, 0.035, 16).translate(0, 0.45, 0), flat(0xd09f62)]]);
    const one = (n, m) => parts(n, (o, g) => [g, m]);
    kind('r0', one('Rock_Medium_1', rock)); kind('r1', one('Rock_Medium_2', rock));
    // 六棱晶体：每个切面一种颜色，卡通光照下也能看出棱角
    const xt = (x, y, z, s, r) => {
      const g = mergeGeometries([new THREE.CylinderGeometry(0.13, 0.1, 0.42, 6, 1, true), new THREE.ConeGeometry(0.13, 0.2, 6, 1, true).translate(0, 0.31, 0)]).toNonIndexed(); g.computeVertexNormals();
      const n = g.attributes.normal, p = g.attributes.position, c = new Float32Array(n.count * 3), k = new THREE.Color(), lo = new THREE.Color(0xc4531c), hi = new THREE.Color(0xffd27a);
      for (let i = 0; i < n.count; i++) k.lerpColors(lo, hi, Math.min(1, Math.max(0, 0.35 + n.getX(i) * 0.35 + n.getY(i) * 0.3 + p.getY(i) * 0.5))).toArray(c, i * 3);
      return g.setAttribute('color', new THREE.BufferAttribute(c, 3)).scale(s, s, s).rotateZ(r).translate(x, y, z);
    };
    const cr = mergeGeometries([xt(0.5, 0.95, 0.35, 1.2, -0.5), xt(-0.45, 1.02, 0.2, 1.3, 0.4), xt(0.05, 1.2, -0.1, 1.6, 0.05), xt(0.25, 1.12, 0.1, 1, -0.3), xt(-0.78, 0.5, 0.5, 1, 0.8), xt(0.75, 0.45, 0.7, 1, -0.7), xt(0.2, 0.66, 0.85, 1.1, -0.1), xt(-0.05, 0.55, 0.92, 0.8, 0.35)]);
    const crystal = toon({ vertexColors: true, emissive: 0x4a1a04 }, { rim: 1 });
    kind('ore', [...one('Rock_Medium_1', rock).map(([g, m]) => [g.clone().scale(0.62, 0.62, 0.62), m]), [cr, crystal]]);
    kind('bush', parts('Bush_Common', (o, g) => [fluff(g, 0x2f7a35, 0x8fd24a), L3]));
    const bb = new THREE.Box3().setFromBufferAttribute(K.bush.parts[0][0].attributes.position), bs = bb.getSize(new V3());
    kind('berry', [[mergeGeometries(Array.from({ length: 13 }, (_, i) => { const a = i * 2.4, y = 0.35 + 0.55 * hash(i + 3), q = Math.sqrt(1 - (y - 0.35) ** 2 * 1.7); return new THREE.SphereGeometry(0.085, 10, 8).translate(Math.cos(a) * bs.x * 0.47 * q, bb.min.y + bs.y * y, Math.sin(a) * bs.z * 0.47 * q); })), toon({ color: 0xff3f5e, emissive: 0x4a0010 }, { rim: 0.9 })]]);
    kind('fern', one('Fern_1', herb), { near: 34 }); kind('plant', one('Plant_1_Big', herb), { near: 34 }); kind('reed', one('Plant_7', herb), { near: 40 }); kind('clover', one('Clover_1', herb), { near: 22, shadow: false });
    for (const [k, n] of [['f0', 'Flower_3_Group'], ['f1', 'Flower_4_Group']]) kind(k, parts(n, (o, g) => [g, /Flower/.test(o.material.name) ? flower : herb]), { near: 26, shadow: false, cap: 70 });
    kind('mush', one('Mushroom_Common', mush), { near: 26 }); kind('p0', one('Pebble_Round_1', peb), { near: 30, shadow: false, cap: 140 }); kind('p1', one('Pebble_Round_3', peb), { near: 30, shadow: false, cap: 140 });
    for (const k in K) {
      const d = K[k], box = new THREE.Box3(); for (const [g] of d.parts) { g.computeBoundingBox(); box.union(g.boundingBox); } d.size = box.getSize(new V3()); d.minY = box.min.y;
      d.mesh = d.parts.map(([g, m]) => { const q = new THREE.InstancedMesh(g, m, d.cap); q.frustumCulled = false; q.castShadow = d.shadow; q.receiveShadow = true; q.count = 0; this.scene.add(q); return q; });
    }
  }

  hills() { // 远山剪影
    this.far = new THREE.Group();
    for (const [R, h, mix, s] of [[190, 34, 0.45, 1], [150, 19, 0.24, 5]]) {
      const n = 96, p = [], ix = []; for (let i = 0; i <= n; i++) { const a = i / n * 2 * PI, y = h * (0.45 + 0.3 * Math.sin(a * 5 + s) + 0.22 * Math.sin(a * 11 + s * 2) + 0.12 * Math.sin(a * 23 + s)); p.push(Math.cos(a) * R, -12, Math.sin(a) * R, Math.cos(a) * R, Math.max(3, y) + 4, Math.sin(a) * R); if (i < n) ix.push(i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2); }
      const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(p, 3)); g.setIndex(ix);
      const m = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ side: THREE.DoubleSide })); m.userData.mix = mix; m.renderOrder = -9; m.frustumCulled = false; this.far.add(m);
    }
    this.scene.add(this.far);
  }

  weather() {
    const N = 520, p = new Float32Array(N * 6);
    for (let i = 0; i < N; i++) { const x = rand(-9, 9), y = rand(0, 12), z = rand(-9, 9); p.set([x, y, z, x + 0.06, y + 0.7, z], i * 6); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(p, 3));
    this.rain = new THREE.LineSegments(g, new THREE.LineBasicMaterial({ color: 0xd4ecff, transparent: true, opacity: 0.5 })); this.rain.frustumCulled = false; this.scene.add(this.rain);
    // 白天飘的花粉、夜里的萤火虫
    const c = document.createElement('canvas'); c.width = c.height = 32; const x = c.getContext('2d'), gr = x.createRadialGradient(16, 16, 0, 16, 16, 16); gr.addColorStop(0, '#fff'); gr.addColorStop(0.3, 'rgba(255,255,255,.8)'); gr.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = gr; x.fillRect(0, 0, 32, 32);
    const q = new Float32Array(70 * 3); for (let i = 0; i < 70; i++) q.set([rand(-13, 13), rand(0.2, 3.5), rand(-13, 13)], i * 3);
    const m = new THREE.BufferGeometry(); m.setAttribute('position', new THREE.BufferAttribute(q, 3));
    this.motes = new THREE.Points(m, new THREE.PointsMaterial({ size: 0.09, map: new THREE.CanvasTexture(c), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending })); this.motes.frustumCulled = false; this.scene.add(this.motes);
  }

  /** 新开一局或读档时，按资源点布置场景 */
  load(game) {
    this.g = game; const s = game.s;
    for (const w of this.wolves.values()) this.scene.remove(w.root); for (const c of this.corpses) this.scene.remove(c.w.root); for (const f of this.falls) this.scene.remove(f.o);
    this.wolves.clear(); this.corpses = []; this.falls = [];
    const seed = Math.round(s.nodes[0].x * 1000);
    if (this.seed !== seed) {
      this.seed = seed; if (this.land) { this.scene.remove(this.land, this.pools); this.land.geometry.dispose(); this.T.map.dispose(); }
      const T = this.T = new Terrain(s.nodes.filter(n => n.type === 'pond')); U.uLand.value = T.map;
      const g = new THREE.PlaneGeometry(SIZE, SIZE, 200, 200).rotateX(-PI / 2), p = g.attributes.position; for (let i = 0; i < p.count; i++) p.setY(i, T.h(p.getX(i), p.getZ(i))); g.computeVertexNormals();
      this.land = new THREE.Mesh(g, this.landMat ||= world(new THREE.MeshLambertMaterial(), { land: true })); this.land.receiveShadow = true; this.scene.add(this.land);
      this.water(s.nodes.filter(n => n.type === 'pond')); this.plant(s);
    }
    this.items = this.nodeItems.concat(this.deco); this.shown = {}; for (const n of s.nodes) this.shown[n.id] = n.n > 0; this.shake = {};
    this.cabLv = 0; this.focus.set(s.player.x, this.T.h(s.player.x, s.player.z) + 1.4, s.player.z); this.yaw = isIn(s.player) || s.player.z > 0 && Math.abs(s.player.x) < 5 ? 0 : Math.atan2(s.player.x, s.player.z);
    this.hero.act('idle', 0); this.lastSwing = s.player.swing;
  }

  water(ponds) {
    this.pools = new THREE.Group();
    const m = this.waterMat ||= world(new THREE.MeshLambertMaterial({ transparent: true, opacity: 0.93 }), { key: 'water' });
    if (!m.userData.w) { m.userData.w = 1; const prev = m.onBeforeCompile; m.onBeforeCompile = s => { prev(s);
      s.vertexShader = s.vertexShader.replace('varying vec3 vW;', 'varying vec3 vW; varying float vR;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvR = length(position.xz);');
      s.fragmentShader = s.fragmentShader.replace('varying vec3 vW;', 'varying vec3 vW; varying float vR;').replace('#include <color_fragment>', `
        { vec2 p = vW.xz; float a = vn(p * 1.4 + uT * .35), b = vn(p * 1.4 - uT * .3 + 5.), k = abs(a - b); float e = vR + (vn(p * 2.) - .5) * .35;
          vec3 c = mix(vec3(.05,.42,.60), vec3(.16,.72,.78), smoothstep(.6, 2.2, e)); c = mix(c, vec3(.85,.98,1.), (1. - smoothstep(.02, .06, k)) * .55);
          float ring = sin(e * 7. - uT * 1.6); c = mix(c, vec3(1.), smoothstep(2.12, 2.3, e) * .7 + smoothstep(.93, .99, ring) * smoothstep(1.2, 2., e) * .5); diffuseColor.rgb = c; diffuseColor.a *= 1. - smoothstep(2.32, 2.5, vR); }`); }; }
    for (const p of ponds) { const w = new THREE.Mesh(this.discGeo ||= new THREE.CircleGeometry(2.5, 48).rotateX(-PI / 2), m); w.position.set(p.x, this.T.base(p.x, p.z) - 0.1, p.z); w.receiveShadow = true; this.pools.add(w); }
    this.scene.add(this.pools);
  }

  /** 资源点与装饰统一成 item，每帧挑可见的写进实例缓冲 */
  plant(s) {
    const T = this.T, K = this.kinds, put = (k, x, z, h, rot, y = 0, tint = null) => ({ k, x, z, y: T.h(x, z) - K[k].minY * h + y, h, rot, tint });
    this.nodeItems = []; this.byNode = {}; this.deco = [];
    const tints = [0xffffff, 0xf2ffd8, 0xe2f7d0, 0xfff6c8, 0xffffff].map(c => new THREE.Color(c)), white = tints[0];
    for (const n of s.nodes) {
      const a = hash(n.id), b = hash(n.id + 0.5), list = []; let on, off;
      if (n.type === 'tree') { const k = a < 0.24 ? 't0' : a < 0.42 ? 't1' : a < 0.6 ? 't2' : a < 0.77 ? 't3' : a < 0.93 ? 't4' : 't5'; on = put(k, n.x, n.z, (0.72 + b * 0.32) * (k > 't2' && k < 't5' ? 1.1 : 1), n.rot, -0.05, k === 't5' ? white : tints[Math.floor(b * 5)]); off = put('stump', n.x, n.z, 0.95 + b * 0.25, n.rot); }
      else if (n.type === 'rock') { const k = a < 0.5 ? 'r0' : 'r1', h = 1.9 / Math.max(K[k].size.x, K[k].size.z) * n.size; on = put(k, n.x, n.z, h, n.rot, -0.08); off = put(k, n.x, n.z, h * 0.32, n.rot, -0.03); }
      else if (n.type === 'ore') { const h = 1.95 / Math.max(K.ore.size.x, K.ore.size.z) * n.size; on = put('ore', n.x, n.z, h, n.rot, -0.08); off = put('r1', n.x, n.z, h * 0.25, n.rot); }
      else if (n.type === 'bush') { const h = 1.45 / K.bush.size.x * n.size; list.push(put('bush', n.x, n.z, h, n.rot, -0.05)); on = { ...list[0], k: 'berry' }; }
      else { for (let i = 0; i < 9; i++) { const q = i / 9 * 6.28 + a, R = 2.35 + hash(i + n.id) * 0.5; this.deco.push(put(i % 3 ? 'p' + i % 2 : 'reed', n.x + Math.cos(q) * R, n.z + Math.sin(q) * R, i % 3 ? 0.9 + a : 0.9, q)); } }
      if (on) { on.n = n; on.on = true; list.push(on); } if (off) { off.n = n; off.on = false; list.push(off); }
      this.nodeItems.push(...list); this.byNode[n.id] = on;
    }
    const free = (x, z, r) => T.dirt(x, z) < 0.3 && !s.nodes.some(n => Math.hypot(n.x - x, n.z - z) < r + C.NODES[n.type].r);
    const rnd = (i, k) => hash(i * 3.17 + k * 91.3 + this.seed * 0.001);
    const scatter = (k, count, lo, hi, r, clump = 1) => { for (let i = 0; i < count; i++) { const c = Math.floor(i / clump), a = rnd(c, k.length + k.charCodeAt(1)) * 6.283, R = Math.sqrt(lerp(64, 4200, rnd(c, k.charCodeAt(0)))), x = Math.cos(a) * R + (rnd(i, 7) - 0.5) * clump * 0.9, z = Math.sin(a) * R + (rnd(i, 8) - 0.5) * clump * 0.9; if (free(x, z, r)) this.deco.push(put(k, x, z, lerp(lo, hi, rnd(i, 9)), rnd(i, 10) * 6.28)); } };
    scatter('fern', 130, 0.6, 1, 0.3); scatter('plant', 50, 0.35, 0.6, 0.3); scatter('f0', 280, 0.3, 0.48, 0.1, 6); scatter('f1', 240, 0.26, 0.42, 0.1, 5); scatter('mush', 60, 0.6, 1, 0.1, 3); scatter('clover', 160, 0.8, 1.2, 0.1, 4); scatter('p0', 90, 0.8, 1.5, 0); scatter('p1', 90, 0.8, 1.5, 0);
    // 活动范围外的密林，只做背景
    for (let i = 0; i < 170; i++) { const a = rnd(i, 1) * 6.283, R = 56 + rnd(i, 2) * 26, b = rnd(i, 3); this.deco.push(put('t' + Math.floor(rnd(i, 4) * 5), Math.cos(a) * R, Math.sin(a) * R, 0.95 + b * 0.55, b * 6, -0.1, tints[i % 5])); }
  }

  fill() {
    const K = this.kinds, m = this.m4 ||= new THREE.Matrix4(), q = this.q4 ||= new THREE.Quaternion(), e = this.e3 ||= new THREE.Euler(), v = this.v1 ||= new V3(), sc = this.v2 ||= new V3();
    for (const k in K) K[k].i = 0;
    const cx = this.cam.position.x, cz = this.cam.position.z, fx = -Math.sin(this.camYaw), fz = -Math.cos(this.camYaw), px = this.focus.x, pz = this.focus.z, tan = Math.tan(this.cam.fov * PI / 360) * Math.max(this.cam.aspect, 0.5) + 0.12;
    const far = Math.min(90, U.uF.value.y + 6);
    for (const it of this.items) {
      if (it.n && (it.n.n > 0) !== it.on) continue;
      let d = K[it.k];
      const dx = it.x - cx, dz = it.z - cz, f = dx * fx + dz * fz, side = Math.abs(dx * fz - dz * fx), pd = Math.abs(it.x - px) + Math.abs(it.z - pz), pad = d.size.x * it.h * 0.7 + 1;
      if (!(f > -3 && f < Math.min(far, d.near + (it.k[0] === 't' ? 30 : 0)) && side < Math.max(f, 0) * tan + pad) && !(d.shadow && pd < 14)) continue;
      if (this.wasTitle && d.size.y * it.h > 1.2 && f < 24 && side < 7) continue; // 标题画面别让树挡住木屋
      if (it.k[0] === 't' && pd > 20) d = K['T' + it.k[1]]; if (d.i >= d.cap) continue;
      let lean = 0, grow = 1; const sh = it.n && this.shake[it.n.id]; if (sh) lean = Math.sin(sh * 42) * sh * 0.22;
      m.compose(v.set(it.x, it.y, it.z), q.setFromEuler(e.set(lean, it.rot, lean * 0.7)), sc.setScalar(it.h * grow));
      const i = d.i++; for (const o of d.mesh) { o.setMatrixAt(i, m); if (it.tint) o.setColorAt(i, it.tint); }
    }
    for (const k in K) for (const o of K[k].mesh) { o.count = K[k].i; if (K[k].i) { o.instanceMatrix.needsUpdate = true; if (o.instanceColor) o.instanceColor.needsUpdate = true; } }
  }

  burst(x, y, z, color, n = 6, up = 4) {
    for (let i = 0; i < n && this.bits.length < 70; i++) {
      const b = new THREE.Mesh(this.bitGeo ||= new THREE.IcosahedronGeometry(0.06, 0), new THREE.MeshBasicMaterial({ color })); b.position.set(x + rand(-0.2, 0.2), y, z + rand(-0.2, 0.2)); b.scale.setScalar(rand(0.6, 1.6));
      b.userData = { v: new V3(rand(-2, 2), rand(up * 0.5, up), rand(-2, 2)), t: rand(0.4, 0.8), y: this.T.h(x, z) + 0.04 }; this.scene.add(b); this.bits.push(b);
    }
  }

  onEvent(e) {
    const s = this.g.s, p = s.player, py = this.y(p), fx = Math.sin(p.dir) * 0.6, fz = Math.cos(p.dir) * 0.6, H = this.hero;
    if (e.type === 'swing') {
      this.shake[e.id] = 0.3; const [clip, sp, col] = { tree: ['chop', 1.55, 0xe3bb80], rock: ['mine', 1.45, 0xc4ccc9], ore: ['mine', 1.45, 0xffa64d], bush: ['pick', 1.6, 0x8fd24a], pond: ['pick', 1.6, 0xa5ecff] }[e.node];
      H.act(clip, 0.62, sp); this.burst(p.x + fx * 1.4, py + 0.9, p.z + fz * 1.4, col, 4, 3.4);
    }
    if (e.type === 'hit') { H.play('idle', 0.02); H.act(this.alt = this.alt === 'slash' ? 'slash2' : 'slash', 0.4, 1.25); this.burst(e.x, this.y(e) + 0.7, e.z, 0xfff0c0, 7); }
    if (e.type === 'kill') this.burst(e.x, this.y(e) + 0.6, e.z, 0x8fa0ff, 14, 5);
    if (e.type === 'consume') H.act('eat', 1.1, 1.2);
    if (e.type === 'deplete') { const it = this.byNode[e.id], n = s.nodes[e.id]; if (n.type === 'tree' && it) this.fell(it, p); else this.burst(n.x, this.y(n) + 0.5, n.z, 0xd8dedb, 10); }
    if (e.type === 'scratch') { this.doorHit = 0.25; this.kick = Math.max(this.kick, 0.08); }
    if (e.type === 'bitten') { this.kick = 0.3; if (!p.moving) H.act('hit', 0.33); }
    if (e.type === 'breach') { this.kick = 0.7; this.burst(0, 1.2, HD, 0xc98d52, 24, 6); }
    if (e.type === 'build') { this.kick = 0.1; H.act('fix', 0.9); this.burst(p.x, py + 1, p.z, 0xffd66e, 16, 5); }
  }

  /** 砍倒的树朝远离玩家的方向倒下 */
  fell(it, p) {
    const o = new THREE.Group(), inner = new THREE.Group(); for (const [g, m] of this.kinds[it.k].parts) { const q = new THREE.Mesh(g, m); q.castShadow = true; inner.add(q); }
    inner.scale.setScalar(it.h); inner.rotation.y = it.rot; o.add(inner); o.position.set(it.x, it.y, it.z); const a = Math.atan2(it.x - p.x, it.z - p.z);
    this.scene.add(o); this.falls.push({ o, t: 0, ax: new V3(Math.cos(a), 0, -Math.sin(a)), a, len: this.kinds[it.k].size.y * it.h });
  }

  resize() { const w = innerWidth, h = innerHeight; this.r.setPixelRatio(this.dpr); this.r.setSize(w, h, false); this.cam.aspect = w / h; this.cam.fov = w < h ? 58 : 46; this.cam.updateProjectionMatrix(); }

  y(a) { return isIn(a) || Math.abs(a.x) < 1.15 && a.z > 0 && a.z < HD + 1.45 ? 0.09 : this.T.h(a.x, a.z); }

  /** 世界坐标转屏幕；back 表示在镜头背后 */
  project(x, y, z) { const v = new V3(x, y + (this.T ? this.T.h(x, z) : 0), z), back = v.clone().sub(this.cam.position).dot(this.cam.getWorldDirection(new V3())) < 0.2; v.project(this.cam); return { x: (v.x + 1) / 2 * innerWidth, y: (1 - v.y) / 2 * innerHeight, back }; }
  /** 目标相对镜头的方位角，0 为正前方，顺时针为正 */
  bearing(x, z) { return wrap(this.camYaw + PI - Math.atan2(x - this.focus.x, z - this.focus.z)); }
  /** 手动转镜头 */
  look(dx, dy) { this.yaw -= dx * 0.0065; this.pitch = clamp(this.pitch + dy * 0.004, 0.06, 1.05); this.free = 1.6; }
  /** 屏幕方向的摇杆 → 世界方向 */
  toWorld(x, z) { const y = this.camYaw || 0; return { x: x * Math.cos(y) + z * Math.sin(y), z: -x * Math.sin(y) + z * Math.cos(y) }; }

  camera(dt, title, inside) {
    const s = this.g.s, p = s.player, k = 1 - Math.exp(-dt * 9);
    this.free = Math.max(0, (this.free || 0) - dt);
    if (p.moving && !title && !inside && !this.free) { const d = wrap(p.dir + PI - this.yaw), a = Math.abs(d); if (a < 2.5) this.yaw += clamp(d, -1, 1) * dt * (s.auto ? 2.2 : 1.15); this.pitch += (0.33 - this.pitch) * dt * 0.8; } // 只有往前或侧向走时镜头才慢慢跟上
    let T;
    if (title) { const a = performance.now() / 1000 * 0.035 + 0.45; T = { x: 0, y: 2.5, z: 0, yaw: a, pitch: 0.15, dist: 18 }; }
    else if (inside) T = { x: p.x * 0.35, y: 0.5, z: p.z * 0.25 + 0.35, yaw: 0, pitch: 0.93, dist: innerWidth < innerHeight ? 14.6 : 11 };
    else T = { x: p.x, y: this.y(p) + 1.42, z: p.z, yaw: this.yaw, pitch: this.pitch, dist: 5.9 };
    if (inside) this.yaw = 0;
    const jump = !this.ready || title !== this.wasTitle; this.ready = true; this.wasTitle = title; const kk = jump ? 1 : k, ks = jump ? 1 : 1 - Math.exp(-dt * 5.5);
    this.focus.x = lerp(this.focus.x, T.x, kk); this.focus.y = lerp(this.focus.y, T.y, kk); this.focus.z = lerp(this.focus.z, T.z, kk);
    this.camYaw = (this.camYaw ?? T.yaw) + wrap(T.yaw - (this.camYaw ?? T.yaw)) * (jump ? 1 : 1 - Math.exp(-dt * 12)); this.camPitch = lerp(this.camPitch ?? T.pitch, T.pitch, ks);
    let D = T.dist; const f = this.focus, cp = Math.cos(this.camPitch), sx = Math.sin(this.camYaw) * cp, sz = Math.cos(this.camYaw) * cp;
    if (!inside && !title) for (let i = 1; i <= 24; i++) { const d = D * i / 24, x = f.x + sx * d, z = f.z + sz * d, y = f.y + Math.sin(this.camPitch) * d; if (Math.abs(x) < HW + 1 && Math.abs(z) < HD + 1.15 && y < 5) { D = Math.max(1.5, d - 0.35); break; } } // 镜头不穿进木屋
    this.camDist = D < (this.camDist ?? D) ? lerp(this.camDist, D, kk) : lerp(this.camDist ?? D, D, ks); D = this.camDist;
    this.kick = Math.max(0, this.kick - dt * 1.6); const j = this.kick * 0.35;
    const y = f.y + Math.sin(this.camPitch) * D, x = f.x + sx * D, z = f.z + sz * D;
    this.cam.position.set(x + rand(-j, j), Math.max(y, inside ? y : this.T.h(x, z) + 0.45), z + rand(-j, j)); this.cam.lookAt(f.x, f.y + (title ? 0.6 : inside ? 0 : 0.18), f.z);
  }

  render(dt, title) {
    const g = this.g, s = g.s, p = s.player, M = this.mood, now = performance.now() / 1000, inside = g.inside && !title;
    let goal = MOOD[title ? 'day' : s.phase], k = Math.min(1, dt * 0.8);
    if (this.moodOf !== title) { k = 1; this.moodOf = title; }
    for (const c of COLS) M[c].lerp(goal[c], k); for (const c of NUMS) M[c] = lerp(M[c], goal[c], k);
    const wet = this.wet = lerp(this.wet || 0, s.rain.on && !title ? 1 : 0, Math.min(1, dt)), flick = 1 + Math.sin(now * 9) * 0.05 + Math.sin(now * 23) * 0.03;
    this.camera(dt, title, inside);

    // 光照与天气
    const az = title ? 0.9 : 0.75, el = M.el, sd = U.uSun.value.set(Math.sin(az) * Math.cos(el), Math.sin(el), Math.cos(az) * Math.cos(el)).normalize();
    this.sun.color.copy(M.sun); this.sun.intensity = M.si * (1 - wet * 0.65) * (inside ? 0.55 : 1); this.hemi.color.copy(M.hemi); this.hemi.groundColor.copy(M.floor); this.hemi.intensity = M.hi * (1 - wet * 0.2) * (inside ? 0.8 : 1);
    this.sun.target.position.set(this.focus.x, this.focus.y - 1, this.focus.z).addScaledVector(this.fwd ||= new V3(), 1); this.sun.position.copy(this.sun.target.position).addScaledVector(sd, 38);
    U.uT.value = now; U.uF.value.set(M.f0 * (1 - wet * 0.4), M.f1 * (1 - wet * 0.45)); U.uLamp.value = M.lamp; U.uMist.value = M.mist; U.uWind.value = 1 + wet * 1.6; U.uHole.value = title || inside ? 0 : 1;
    if (title) U.uF.value.set(34, 95);
    const gray = this.gray ||= new THREE.Color(), lum = M.fog.r * 0.3 + M.fog.g * 0.5 + M.fog.b * 0.2; gray.setRGB(lum * 0.62, lum * 0.72, lum * 0.8);
    U.uFog.value.copy(M.fog).lerp(gray, wet * 0.8); U.uGlow.value.copy(M.glow).lerp(U.uFog.value, wet * 0.9); U.uRim.value.copy(M.hemi).multiplyScalar(M.hi * 0.5);
    U.uMe.value.set(title ? 0 : p.x, this.y(p), title ? 0 : p.z); U.uHead.value.set(p.x, this.y(p) + 1.2, p.z);
    const su = this.sky.material.uniforms; su.uTop.value.copy(M.top).lerp(gray, wet * 0.75); su.uCloud.value.copy(M.cloud).lerp(gray, wet * 0.6); su.uShade.value.copy(M.shade).lerp(gray, wet * 0.5); su.uCover.value = M.cover - wet * 0.22; su.uStar.value = M.star * (1 - wet);
    this.sky.position.copy(this.cam.position); this.far.position.set(this.cam.position.x, 0, this.cam.position.z); for (const m of this.far.children) m.material.color.copy(U.uFog.value).lerp(su.uTop.value, m.userData.mix);
    if (this.flash > 0) { this.flash -= dt; this.hemi.intensity += this.flash * 12; } if (s.rain.on && !title && Math.random() < dt * 0.07) { this.flash = 0.3; this.onThunder?.(); }
    this.lamp.intensity = (M.lamp * 4.5 + (s.cabin.lit ? 2.5 : 0) + (inside ? 1 : 0)) * flick; this.porch.intensity = M.lamp * 10 * flick; this.hand.intensity = inside || title ? 0 : M.lamp * 4 * flick; this.hand.position.set(p.x + Math.sin(this.camYaw) * 1.1, this.y(p) + 2.1, p.z + Math.cos(this.camYaw) * 1.1);

    // 草地跟随镜头前方
    const own = this.grass.userData.own; own.uMid.value.set(this.focus.x - Math.sin(this.camYaw) * (title ? 4 : 13), this.focus.z - Math.cos(this.camYaw) * (title ? 4 : 13));

    // 木屋
    const cl = title ? Math.max(2, s.cabin.lv) : s.cabin.lv; if (this.cabLv !== cl) { if (this.cab) { this.scene.remove(this.cab); this.cab.traverse(o => o.geometry?.dispose()); } this.cab = makeCabin(this.cabLv = cl); this.scene.add(this.cab); }
    const cu = this.cab.userData; cu.top.visible = !inside; cu.door.visible = !s.cabin.broken; this.doorHit = Math.max(0, (this.doorHit || 0) - dt);
    this.doorA = lerp(this.doorA ?? 0, s.cabin.door ? -1.9 : 0, Math.min(1, dt * 9)); cu.door.rotation.y = this.doorA + (this.doorHit > 0 ? rand(-0.05, 0.05) : 0);
    cu.fire.visible = s.cabin.lit; cu.fire.children.forEach((f, i) => f.scale.set(1 + Math.sin(now * 11 + i) * 0.08, 0.95 + Math.sin(now * 13 + i * 2) * 0.16, 1)); cu.glow.color.set(M.lamp > 0.3 ? 0xffd07a : 0x9fd0e6);

    // 角色
    const H = this.hero; H.root.visible = !title; H.hold(s.tool);
    if (!title) { this.lastSwing = p.swing; const rs = 1.05 + 0.08 * (s.perks.swift || 0); if (s.over) { H.busy = 9; H.want = 'death'; H.speed = 1; } H.update(p, this.y(p), dt, s.rest ? 'sit' : Math.min(p.food, p.water, p.temp) < 20 || p.hp < 30 ? 'tired' : 'idle', 'run', rs); }
    const m = s.mate, here = !['none', 'gone'].includes(m.state) && !title, A = this.mate; A.root.visible = here;
    if (here) { A.hold(m.working ? 1 : 0); A.bundle.visible = m.load > 0; if (m.working) { A.act('chop', 0.3, 1); if (m.node != null && Math.random() < dt * 2) this.shake[m.node] = 0.2; } const slow = m.hunger < 25; A.update(m, this.y(m), dt, m.state === 'waiting' ? 'talk' : slow ? 'tired' : 'idle', m.load >= C.MATE.carry || slow ? 'walk' : 'run', m.load >= C.MATE.carry ? 1.9 : slow ? 1.3 : 0.85); }
    for (const w of s.wolves) { let o = this.wolves.get(w.id); if (!o) { o = new Wolf(this.wolfTpl); o.root.rotation.y = w.dir; this.wolves.set(w.id, o); this.scene.add(o.root); } o.root.visible = !title; o.update(w, this.y(w), dt); }
    for (const [id, o] of this.wolves) if (!s.wolves.some(w => w.id === id)) { this.wolves.delete(id); this.corpses.push({ w: o, t: 0 }); o.play('Death', 1.4); }
    this.corpses = this.corpses.filter(c => { c.t += dt; c.w.mix.update(dt); if (c.t > 1.1) c.w.root.position.y -= dt * 0.9; if (c.t > 2) this.scene.remove(c.w.root); return c.t <= 2; });

    // 倒树、碎屑、晃动
    this.falls = this.falls.filter(f => { f.t += dt; const a = Math.min(1.5, f.t * f.t * 1.9); f.o.quaternion.setFromAxisAngle(f.ax, a); if (a >= 1.5 && !f.hit) { f.hit = true; this.kick = 0.16; this.onFell?.(); for (let i = 1; i < 5; i++) { const x = f.o.position.x + Math.sin(f.a) * f.len * i / 5, z = f.o.position.z + Math.cos(f.a) * f.len * i / 5; this.burst(x, this.T.h(x, z) + 0.3, z, i % 2 ? 0x9ddb4a : 0xe3bb80, 6, 4); } } if (f.t > 1.25) f.o.scale.setScalar(Math.max(0.01, 1 - (f.t - 1.25) * 3)); if (f.t > 1.58) this.scene.remove(f.o); return f.t <= 1.58; });
    for (const id in this.shake) if ((this.shake[id] -= dt) <= 0) delete this.shake[id];
    this.bits = this.bits.filter(b => { const u = b.userData; u.t -= dt; u.v.y -= 13 * dt; b.position.addScaledVector(u.v, dt); if (b.position.y < u.y) { b.position.y = u.y; u.v.set(0, 0, 0); } if (u.t > 0) return true; this.scene.remove(b); b.material.dispose(); return false; });
    this.rain.visible = s.rain.on && !inside && !title; this.rain.position.set(this.cam.position.x - Math.sin(this.camYaw) * 5, this.focus.y - 2 - (now * 15) % 4, this.cam.position.z - Math.cos(this.camYaw) * 5);
    const mo = this.motes; mo.visible = !inside && !s.rain.on; mo.material.color.set(M.lamp > 0.5 ? 0xd8ff7a : 0xfff6d0); mo.material.opacity = M.lamp > 0.5 ? 0.9 : 0.55; mo.material.size = M.lamp > 0.5 ? 0.13 : 0.06; mo.position.set(this.focus.x + Math.sin(now * 0.2) * 1.5, this.focus.y - 1.4 + Math.sin(now * 0.5) * 0.3, this.focus.z + Math.cos(now * 0.17) * 1.5);
    this.fill(); this.r.render(this.scene, this.cam); this.adapt(dt);
  }

  /** 帧率持续偏低时逐级降画质：分辨率 → 草量 → 阴影 */
  adapt(dt) {
    this.ft = lerp(this.ft || 0.016, dt, 0.03); this.fn = (this.fn || 0) + 1; if (this.fn < 140 || this.ft < 0.027) return; this.fn = 0; this.ft = 0.016; const g = this.grass.geometry;
    if (this.dpr > 1.5) { this.dpr = 1.5; this.resize(); } else if (g.instanceCount > 6000) g.instanceCount = 6000; else if (this.dpr > 1) { this.dpr = 1; this.resize(); } else if (g.instanceCount > 3500) g.instanceCount = 3500; else if (this.sun.castShadow) this.sun.castShadow = false;
  }
}
