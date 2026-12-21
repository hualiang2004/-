// 3D 表现层：只读游戏状态，不改逻辑。
import * as THREE from 'three';
import * as C from './config.js';

const { hw: HW, hd: HD, gap: GAP } = C.CABIN;
const V3 = THREE.Vector3, M4 = THREE.Matrix4;
const CAM = new V3(0, 27, 15.5);
const lerp = (a, b, t) => a + (b - a) * t;
const rand = (a, b) => a + Math.random() * (b - a);

// 各时段的雾色、光照和视野（r0 到 r1 之间逐渐被雾吞没）
const MOOD = {
  day:   { fog: 0xaebdb4, sky: 0xe4ece2, ground: 0x6d7a5e, hemi: 1.9, sun: 0xfff0d0, sunI: 2.1, r0: 8.5, r1: 18.5, lamp: 0 },
  dusk:  { fog: 0x6e3340, sky: 0xd98a86, ground: 0x4a3540, hemi: 1.3, sun: 0xff8a5c, sunI: 1.7, r0: 6.5, r1: 14.5, lamp: 0.7 },
  night: { fog: 0x0b1418, sky: 0x5c7f8c, ground: 0x18242a, hemi: 0.75, sun: 0x8fb4c8, sunI: 0.45, r0: 3.2, r1: 8.6, lamp: 1 },
};
for (const m of Object.values(MOOD)) for (const k of ['fog', 'sky', 'ground', 'sun']) m[k] = new THREE.Color(m[k]);

// ---------- 迷雾：以玩家为中心的径向雾，木屋周围有一圈光 ----------
const U = {
  uMe: { value: new THREE.Vector2() }, uFog: { value: new THREE.Color() },
  uR: { value: new THREE.Vector2(10, 20) }, uHole: { value: 1 }, uCab: { value: 0 }, uT: { value: 0 },
};
function foggy(mat, seeThrough = true) {
  mat.onBeforeCompile = s => {
    Object.assign(s.uniforms, U);
    s.vertexShader = s.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vW;')
      .replace('#include <project_vertex>', `#include <project_vertex>
        vec4 wq = vec4(transformed, 1.0);
        #ifdef USE_INSTANCING
          wq = instanceMatrix * wq;
        #endif
        vW = (modelMatrix * wq).xyz;`);
    s.fragmentShader = s.fragmentShader
      .replace('#include <common>', `#include <common>
        varying vec3 vW; uniform vec2 uMe, uR; uniform vec3 uFog; uniform float uCab, uT, uHole;`)
      .replace('#include <clipping_planes_fragment>', `#include <clipping_planes_fragment>
        ${seeThrough ? `if (vW.y > 1.9 && uHole > .5) { // 挡在镜头和玩家之间的树冠打孔，保证看得见人
          float h = distance(vW.xz, uMe + vec2(0.0, (vW.y - 0.8) * ${(CAM.z / CAM.y).toFixed(3)}));
          if (h < 1.5 && mod(floor(gl_FragCoord.x * .5) + floor(gl_FragCoord.y * .5), 2.0) < 1.0) discard;
          if (h < 1.0) discard;
        }` : ''}`)
      .replace('#include <opaque_fragment>', `#include <opaque_fragment>
        float wob = sin(vW.x * .31 + uT * .35) * sin(vW.z * .27 - uT * .28) * 1.6 + sin(vW.x * .9 - vW.z * .7 + uT * .5) * .5;
        float fd = smoothstep(uR.x, uR.y, distance(vW.xz, uMe) + wob);
        float cd = smoothstep(uCab * .55, uCab + .01, length(vW.xz) + wob * .5);
        gl_FragColor.rgb = mix(gl_FragColor.rgb, uFog, min(fd, cd));`);
  };
  mat.customProgramCacheKey = () => 'foggy' + seeThrough;
  return mat;
}

const MAT = foggy(new THREE.MeshLambertMaterial({ vertexColors: true, flatShading: true }));
const SOLID = foggy(new THREE.MeshLambertMaterial({ vertexColors: true, flatShading: true }), false);

// ---------- 低模拼装 ----------
/** 把若干基础体合成一个带顶点色的几何体：[几何, 颜色, 位置, 旋转, 缩放] */
function build(parts) {
  const pos = [], nor = [], col = [], c = new THREE.Color();
  for (const [g0, color, p = [0, 0, 0], r = [0, 0, 0], s = [1, 1, 1]] of parts) {
    const g = g0.index ? g0.toNonIndexed() : g0.clone();
    g.applyMatrix4(new M4().compose(new V3(...p), new THREE.Quaternion().setFromEuler(new THREE.Euler(...r)), new V3(...s)));
    c.set(color);
    pos.push(...g.attributes.position.array); nor.push(...g.attributes.normal.array);
    for (let i = 0; i < g.attributes.position.count; i++) col.push(c.r, c.g, c.b);
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  out.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
  out.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
  return out;
}
const box = (x, y, z) => new THREE.BoxGeometry(x, y, z);
const cyl = (a, b, h, n = 7) => new THREE.CylinderGeometry(a, b, h, n);
const cone = (r, h, n = 7) => new THREE.ConeGeometry(r, h, n);
const ico = (r, d = 0) => new THREE.IcosahedronGeometry(r, d);
const sph = (r, a = 8, b = 6) => new THREE.SphereGeometry(r, a, b);
const mesh = (parts, mat = SOLID, shadow = true) => {
  const m = new THREE.Mesh(build(parts), mat);
  m.castShadow = shadow; m.receiveShadow = true;
  return m;
};

const GEO = {
  tree: [
    [cyl(0.2, 0.34, 1.7, 6), 0x5d4636, [0, 0.85, 0]],
    [cone(1.55, 2.1, 8), 0x34564a, [0, 2.2, 0], [0.04, 0, 0.03]],
    [cone(1.2, 1.9, 8), 0x3f6654, [0.05, 3.3, 0], [0, 0.4, -0.05]],
    [cone(0.78, 1.7, 7), 0x4c7760, [0, 4.4, 0.03], [0.04, 0.8, 0.02]],
  ],
  stump: [[cyl(0.32, 0.42, 0.42, 7), 0x5d4636, [0, 0.21, 0]], [cyl(0.27, 0.27, 0.03, 7), 0xc79a66, [0, 0.43, 0]]],
  rock: [
    [ico(0.85), 0x8c9391, [0, 0.42, 0], [0.4, 0.2, 0], [1.1, 0.82, 1]],
    [ico(0.5), 0x767e7f, [0.7, 0.24, 0.32], [1, 0.4, 0]],
    [ico(0.34), 0x9aa19d, [-0.62, 0.18, 0.5], [0, 1, 0.3]],
  ],
  ore: [
    [ico(0.9), 0x5a6263, [0, 0.45, 0], [0.4, 0.2, 0], [1.1, 0.9, 1]],
    [ico(0.3), 0xd98a4a, [0.45, 0.8, 0.42], [1, 0.4, 0]], [ico(0.24), 0xe7a35c, [-0.4, 0.85, 0.3], [0, 1, 0]],
    [ico(0.26), 0x4fa08a, [0.05, 0.62, 0.8], [0.5, 0, 0]], [ico(0.2), 0xd98a4a, [-0.75, 0.42, 0.45]],
  ],
  bush: [
    [ico(0.62, 1), 0x4a6e46, [0, 0.42, 0], [0, 0, 0], [1.1, 0.8, 1]],
    [ico(0.42, 1), 0x587f4f, [0.48, 0.36, 0.2]], [ico(0.4, 1), 0x3f6241, [-0.45, 0.32, 0.22]],
  ],
  berries: [[0.1, 0.92, 0.2], [0.42, 0.72, 0.42], [-0.35, 0.7, 0.46], [0, 0.6, 0.66], [0.72, 0.6, 0.12], [-0.62, 0.6, 0.02], [-0.15, 0.88, -0.2], [0.36, 0.5, 0.6]]
    .map(p => [ico(0.115, 1), 0xd43d51, p]),
  pond: [
    [cyl(2.25, 2.4, 0.12, 14), 0x6b6a52, [0, 0.02, 0]],
    [cyl(1.95, 1.95, 0.06, 14), 0x4d8fa3, [0, 0.08, 0]],
    [cyl(1.2, 1.2, 0.02, 12), 0x66abba, [0.25, 0.12, -0.2]],
    ...[[2.1, 0.4], [2, 0.9], [-1.9, -0.8], [-2.05, -0.3], [0.5, -2.05]].map(([x, z], i) => [cone(0.07, 1 + i % 3 * 0.2, 4), 0x7f8c55, [x, 0.55, z], [0.08 * i, 0, 0.1]]),
    [ico(0.35), 0x8c9391, [-1.4, 0.15, 1.6]], [ico(0.25), 0x767e7f, [-1, 0.12, 1.9]],
  ],
};

function person(coat, trim, hat) {
  const g = new THREE.Group();
  const body = mesh([
    [cone(0.5, 1.15, 9), coat, [0, 0.82, 0]],
    [sph(0.33, 9, 7), coat, [0, 1.42, -0.03]],
    [sph(0.24, 8, 6), 0xf0c9a2, [0, 1.4, 0.15]],
    [box(0.05, 0.08, 0.04), 0x2b2320, [-0.09, 1.43, 0.375]], [box(0.05, 0.08, 0.04), 0x2b2320, [0.09, 1.43, 0.375]],
    [box(0.5, 0.42, 0.26), trim, [0, 0.95, -0.36]], [cyl(0.08, 0.08, 0.54, 6), 0xc9b48a, [0, 1.21, -0.36], [0, 0, Math.PI / 2]],
    ...(hat ? [[cyl(0.52, 0.52, 0.05, 10), hat, [0, 1.62, 0]], [cyl(0.27, 0.32, 0.26, 10), hat, [0, 1.76, 0]]] : [[cone(0.2, 0.34, 7), coat, [0, 1.74, -0.14], [-0.5, 0, 0]]]),
  ]);
  const leg = x => { const l = mesh([[box(0.17, 0.34, 0.26), 0x3a3230, [0, -0.14, 0.03]]]); l.position.set(x, 0.32, 0); return l; };
  const L = leg(-0.15), R = leg(0.15);
  const arm = new THREE.Group();
  arm.position.set(0.4, 1.08, 0.05);
  arm.add(mesh([[cyl(0.09, 0.11, 0.5, 6), coat, [0, -0.2, 0.06], [-0.3, 0, 0]]]));
  g.add(body, L, R, arm);
  g.userData = { body, L, R, arm, t: 0, sw: 0 };
  return g;
}
const TOOL_COL = [null, 0xb98a58, 0xa3abab, 0xdd9450];
function axe(tier) {
  const g = new THREE.Group();
  if (tier) g.add(mesh([
    [cyl(0.035, 0.045, 0.85, 5), 0x7b5a3c, [0, 0, 0]],
    [box(0.07, 0.28, 0.36), TOOL_COL[tier], [0, 0.32, 0.16]], [box(0.09, 0.2, 0.14), TOOL_COL[tier], [0, 0.32, -0.04]],
  ]));
  g.position.set(0, -0.42, 0.26); g.rotation.x = 1.1;
  return g;
}
const EYES = new THREE.MeshBasicMaterial({ color: 0xff5a3c });
function wolfMesh() {
  const g = new THREE.Group(), F = 0x39424a, D = 0x2a3138;
  const body = mesh([
    [box(0.52, 0.52, 1.25), F, [0, 0.72, -0.05], [0.05, 0, 0]], [box(0.6, 0.58, 0.5), D, [0, 0.8, 0.42]],
    [box(0.42, 0.4, 0.45), F, [0, 1.0, 0.86]], [box(0.2, 0.18, 0.34), D, [0, 0.92, 1.18]],
    [cone(0.1, 0.26, 4), D, [-0.14, 1.3, 0.78]], [cone(0.1, 0.26, 4), D, [0.14, 1.3, 0.78]],
    [cone(0.14, 0.75, 5), D, [0, 0.82, -0.95], [-2.1, 0, 0]],
  ]);
  const legs = [[-0.18, 0.4], [0.18, 0.4], [-0.18, -0.5], [0.18, -0.5]].map(([x, z]) => {
    const l = mesh([[box(0.14, 0.52, 0.16), D, [0, -0.24, 0]]]); l.position.set(x, 0.52, z); return l;
  });
  g.add(body, ...legs);
  for (const x of [-0.13, 0.13]) { const e = new THREE.Mesh(box(0.09, 0.06, 0.05), EYES); e.position.set(x, 1.06, 1.1); g.add(e); }
  g.userData = { legs, body, t: Math.random() * 9 };
  return g;
}

// ---------- 木屋 ----------
function cabin(lv) {
  const g = new THREE.Group(), top = new THREE.Group(), stat = [], front = [], roof = [];
  const log = [0x7d6a55, 0x9a6b42, 0x9b6a40][lv - 1], log2 = [0x6d5c4b, 0x885c37, 0x85592f][lv - 1];
  const rows = 6, lh = 0.42;
  for (let i = 0; i < rows; i++) {
    const y = 0.21 + i * lh, col = lv === 3 && i < 2 ? (i ? 0x8a8f8d : 0x787e7e) : i % 2 ? log : log2;
    const T = lv === 3 && i < 2 ? 0.46 : 0.36;
    const side = (x) => [box(T, lh * 0.96, HD * 2 + 0.7), col, [x, y, 0]];
    stat.push(side(-HW), side(HW), [box(HW * 2 + 0.7, lh * 0.96, T), col, [0, y, -HD]]);
    const seg = (HW - GAP), list = i < 2 ? stat : front;
    if (i < 5) for (const s of [-1, 1]) list.push([box(seg + 0.3, lh * 0.96, T), col, [s * (GAP + seg / 2 + 0.12), y, HD]]);
    else list.push([box(HW * 2 + 0.7, lh * 0.96, T), col, [0, y, HD]]);
  }
  const H = rows * lh, rc = [0x5a5148, 0x6f4a38, 0x7a3f34][lv - 1], rc2 = [0x4d463f, 0x5f3e30, 0x68342c][lv - 1];
  const slope = Math.atan2(1.9, HD + 0.7), len = Math.hypot(1.9, HD + 0.7) / 4;
  for (const s of [-1, 1]) for (let i = 0; i < 4; i++) {
    const t = (i + 0.5) / 4;
    roof.push([box(HW * 2 + 1.3, 0.16, len + 0.18), i % 2 ? rc : rc2, [0, H + 1.9 * t + 0.06, s * (HD + 0.7) * (1 - t)], [s * slope, 0, 0]]);
  }
  for (const s of [-1, 1]) for (let i = 0; i < 4; i++) roof.push([box(0.3, 0.46, (HD * 2) * (1 - i / 4)), i % 2 ? log : log2, [s * HW, H + 0.2 + i * 0.44, 0]]);
  roof.push([box(HW * 2 + 1.4, 0.2, 0.3), rc2, [0, H + 2.02, 0]]);
  if (lv === 1) roof.push([box(1.5, 0.1, 1.1), 0x8d7a5c, [1.4, H + 0.95, 2.2], [slope, 0.12, 0]], [box(1.2, 0.1, 0.9), 0x7c6d58, [-1.7, H + 1.35, 1.5], [slope, -0.1, 0]]);
  if (lv === 3) for (let i = 0; i < 5; i++) roof.push([box(0.95 - i * 0.04, 0.5, 0.95 - i * 0.04), i % 2 ? 0x868c8a : 0x747a7a, [2.4, H + 0.3 + i * 0.48, -1.7]]);
  // 地板与家具
  stat.push([box(HW * 2, 0.1, HD * 2), 0x8a6a49, [0, 0.03, 0]]);
  for (let i = -3; i <= 3; i++) stat.push([box(0.04, 0.02, HD * 2), 0x6d5238, [i, 0.09, 0]]);
  stat.push([box(1.8, 0.03, 1.3), 0xa3483c, [0, 0.1, 0.3]], [box(1.4, 0.03, 0.95), 0xd9b36a, [0, 0.115, 0.3]]);
  stat.push([box(1.7, 0.14, 0.8), 0xb98a58, [-2.1, 0.86, -2.2]], ...[[-2.8, -2.5], [-1.4, -2.5], [-2.8, -1.9], [-1.4, -1.9]].map(([x, z]) => [box(0.12, 0.8, 0.12), 0x7b5a3c, [x, 0.42, z]]));
  stat.push([box(0.3, 0.12, 0.2), 0xa3abab, [-2.4, 0.98, -2.2], [0, 0.5, 0]], [cyl(0.04, 0.04, 0.6, 5), 0x7b5a3c, [-1.8, 0.96, -2.2], [0, 0, 1.4]]);
  stat.push([box(1.1, 0.35, 2), 0x7b5a3c, [2.7, 0.24, 1.4]], [box(1, 0.2, 1.3), 0x4e7480, [2.7, 0.48, 1.7]], [box(0.8, 0.16, 0.45), 0xe9e0cc, [2.7, 0.48, 0.72]]);
  stat.push([box(0.9, 0.55, 0.6), 0x8d6238, [-2.9, 0.34, 1.6]], [box(0.94, 0.16, 0.64), 0x6d4a2b, [-2.9, 0.66, 1.6]], [box(0.12, 0.16, 0.04), 0xdd9450, [-2.9, 0.56, 1.92]]);
  if (lv === 2) { for (let i = 0; i < 7; i++) { const a = i / 7 * 6.28; stat.push([ico(0.2), 0x858b88, [2.3 + Math.cos(a) * 0.55, 0.18, -1.9 + Math.sin(a) * 0.55]]); } stat.push([cyl(0.08, 0.08, 0.8, 5), 0x5d4636, [2.3, 0.2, -1.9], [0, 0.6, 1.5]], [cyl(0.08, 0.08, 0.8, 5), 0x5d4636, [2.3, 0.26, -1.9], [0, 2, 1.5]]); }
  if (lv === 3) stat.push([box(1.7, 1.5, 0.9), 0x7f8584, [2.3, 0.78, -2.35]], [box(0.95, 0.85, 0.3), 0x241c1a, [2.3, 0.6, -1.98]], [box(1.9, 0.2, 1), 0x9a9f9c, [2.3, 1.6, -2.35]]);
  if (lv >= 2) stat.push([cyl(0.55, 0.48, 1.1, 10), 0x8d6238, [4.55, 0.55, 1.6]], [cyl(0.57, 0.57, 0.08, 10), 0x55504a, [4.55, 0.85, 1.6]], [cyl(0.57, 0.57, 0.08, 10), 0x55504a, [4.55, 0.3, 1.6]], [cyl(0.46, 0.46, 0.04, 10), 0x4d8fa3, [4.55, 1.08, 1.6]]);
  // 门廊台阶
  stat.push([box(2, 0.12, 0.9), 0x8a6a49, [0, 0.04, HD + 0.6]]);
  g.add(mesh(stat));
  top.add(mesh(front, MAT), mesh(roof, MAT));
  const glow = new THREE.MeshBasicMaterial({ color: 0xffc36b });
  for (const [x, z, w, d] of [[-2.2, HD + 0.2, 0.8, 0.04], [2.2, HD + 0.2, 0.8, 0.04]]) {
    const win = new THREE.Mesh(box(w, 0.62, d), glow); win.position.set(x, 1.5, z); top.add(win);
    top.add(new THREE.Mesh(build([[box(0.06, 0.66, 0.06), 0x4a3526], [box(0.86, 0.06, 0.06), 0x4a3526]]), SOLID).translateX(x).translateY(1.5).translateZ(z + 0.02));
  }
  const door = new THREE.Group();
  door.position.set(-GAP - 0.02, 0, HD);
  door.add(mesh([[box(GAP * 2 + 0.04, 2.05, 0.14), 0x6b4a2e, [GAP, 1.03, 0]], [box(GAP * 2, 0.14, 0.2), 0x4e3521, [GAP, 0.5, 0]], [box(GAP * 2, 0.14, 0.2), 0x4e3521, [GAP, 1.6, 0]], [ico(0.08), 0xdd9450, [GAP * 2 - 0.2, 1.05, 0.13]]]));
  const fire = new THREE.Group();
  const fm = c => new THREE.MeshBasicMaterial({ color: c });
  for (const [r, h, c] of [[0.3, 0.8, 0xff7a2e], [0.18, 0.55, 0xffd267]]) { const f = new THREE.Mesh(cone(r, h, 6), fm(c)); f.position.y = h / 2; fire.add(f); }
  fire.position.set(2.3, 0.25, lv === 3 ? -1.85 : -1.9);
  g.add(top, door, fire);
  g.userData = { top, door, fire, glow };
  return g;
}

export class View {
  constructor(canvas) {
    const r = this.r = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    r.shadowMap.enabled = true; r.shadowMap.type = THREE.PCFShadowMap;
    this.dpr = Math.min(devicePixelRatio || 1, 2);
    this.scene = new THREE.Scene();
    this.cam = new THREE.PerspectiveCamera(38, 1, 1, 120);
    this.focus = new V3(0, 0, 4);
    this.mood = { ...MOOD.day, fog: MOOD.day.fog.clone(), sky: MOOD.day.sky.clone(), ground: MOOD.day.ground.clone(), sun: MOOD.day.sun.clone() };
    this.hemi = new THREE.HemisphereLight(0xffffff, 0x445544, 1.5);
    this.sun = new THREE.DirectionalLight(0xffffff, 2);
    this.sun.castShadow = true; this.sun.shadow.mapSize.set(1024, 1024);
    Object.assign(this.sun.shadow.camera, { left: -17, right: 17, top: 20, bottom: -20, near: 1, far: 70 });
    this.sun.shadow.bias = -0.002; this.sun.shadow.normalBias = 0.04;
    this.lamp = new THREE.PointLight(0xffa552, 0, 17, 1.4); this.lamp.position.set(0, 2.6, 0.5);
    this.porch = new THREE.PointLight(0xffa552, 0, 13, 1.5); this.porch.position.set(0, 2.4, HD + 1.8);
    this.hand = new THREE.PointLight(0xffc98a, 0, 12, 1.3);
    this.scene.add(this.hemi, this.sun, this.sun.target, this.lamp, this.porch, this.hand);
    this.ground();
    this.player = person(0xe6b53a, 0x7a4b32); this.scene.add(this.player);
    this.mate = person(0x4f7d8c, 0x6b5138, 0xb58b52); this.scene.add(this.mate);
    this.wolves = new Map(); this.bits = []; this.kick = 0; this.cabLv = 0; this.tool = -1;
    this.weather(); this.mist();
    this.resize();
  }

  ground() {
    const g = new THREE.PlaneGeometry(150, 150, 125, 125).rotateX(-Math.PI / 2).toNonIndexed();
    const p = g.attributes.position, col = new Float32Array(p.count * 3), c = new THREE.Color();
    const A = new THREE.Color(0x66785a), B = new THREE.Color(0x4d6350), P = new THREE.Color(0x8f7d5e);
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i), z = p.getZ(i);
      const n = Math.sin(x * 0.21) * Math.cos(z * 0.17) * 0.5 + Math.sin(x * 0.07 + z * 0.09) * 0.5 + Math.sin(x * 1.7 + z * 2.3) * 0.22;
      c.copy(A).lerp(B, 0.5 + n * 0.45);
      const wind = Math.abs(x - Math.sin(z * 0.35) * 0.7) / 2.3 + 0.15 + Math.max(0, z - 13) * 0.12;
      const path = Math.min(Math.hypot(x, z * 0.95) / 7.5, z > 0 ? wind : 9);
      if (path < 1) c.lerp(P, Math.min(0.85, (1 - path) * 1.6));
      c.toArray(col, i * 3);
    }
    g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    const m = new THREE.Mesh(g, SOLID); m.receiveShadow = true; this.scene.add(m);
    // 草丛与碎石点缀
    const tuft = build([[cone(0.06, 0.42, 4), 0x7c9166, [0, 0.2, 0]], [cone(0.05, 0.34, 4), 0x6b8259, [0.12, 0.16, 0.04], [0, 0, -0.35]], [cone(0.05, 0.3, 4), 0x8a9c6d, [-0.11, 0.14, 0], [0, 0, 0.4]]]);
    const grass = new THREE.InstancedMesh(tuft, SOLID, 900), q = new THREE.Quaternion(), up = new V3(0, 1, 0);
    for (let i = 0; i < 900; i++) {
      const a = rand(0, 6.28), d = Math.sqrt(rand(60, 3000)), s = rand(0.7, 1.5);
      grass.setMatrixAt(i, new M4().compose(new V3(Math.cos(a) * d, 0, Math.sin(a) * d), q.setFromAxisAngle(up, rand(0, 6.28)), new V3(s, s, s)));
    }
    grass.frustumCulled = false; this.scene.add(grass);
  }

  mist() {
    const c = document.createElement('canvas'); c.width = c.height = 128;
    const x = c.getContext('2d'), g = x.createRadialGradient(64, 64, 0, 64, 64, 64);
    g.addColorStop(0, 'rgba(255,255,255,.55)'); g.addColorStop(1, 'rgba(255,255,255,0)');
    x.fillStyle = g; x.fillRect(0, 0, 128, 128);
    this.mistMat = new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(c), transparent: true, depthWrite: false, opacity: 0.4 });
    this.mists = Array.from({ length: 14 }, () => {
      const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1).rotateX(-1), this.mistMat);
      m.scale.set(rand(9, 16), 1, rand(5, 8)); m.position.set(rand(-20, 20), rand(0.8, 2.4), rand(-22, 22));
      m.userData.v = rand(0.2, 0.7); m.renderOrder = 5; this.scene.add(m); return m;
    });
  }

  weather() {
    const N = 420, p = new Float32Array(N * 6);
    for (let i = 0; i < N; i++) {
      const x = rand(-13, 13), y = rand(0, 18), z = rand(-17, 17);
      p.set([x, y, z, x + 0.12, y + 0.95, z], i * 6);
    }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(p, 3));
    this.rain = new THREE.LineSegments(g, new THREE.LineBasicMaterial({ color: 0xbfd6dd, transparent: true, opacity: 0.45 }));
    this.rain.frustumCulled = false; this.rain.visible = false; this.scene.add(this.rain);
  }

  /** 新开一局或读档时，重建资源点 */
  load(game) {
    this.g = game;
    for (const m of this.inst ? Object.values(this.inst) : []) { this.scene.remove(m); m.dispose(); }
    for (const w of this.wolves.values()) this.scene.remove(w);
    this.wolves.clear(); this.inst = {}; this.slot = {};
    const by = {};
    for (const n of game.s.nodes) { (by[n.type] ||= []).push(n); this.slot[n.id] = by[n.type].length - 1; }
    const add = (key, type) => {
      const m = new THREE.InstancedMesh(build(GEO[key]), key === 'tree' ? MAT : SOLID, by[type].length);
      m.castShadow = key !== 'pond' && key !== 'berries'; m.receiveShadow = true; m.frustumCulled = false;
      this.inst[key] = m; this.scene.add(m);
    };
    for (const t of Object.keys(by)) add(t, t);
    add('stump', 'tree'); add('berries', 'bush');
    this.shown = {}; this.shake = {};
    for (const n of game.s.nodes) this.place(n);
    this.focus.set(game.s.player.x, 0, game.s.player.z);
    this.cabLv = 0; this.tool = -1;
  }

  place(n, lean = 0) {
    const m = new M4(), q = new THREE.Quaternion().setFromEuler(new THREE.Euler(lean, n.rot, lean * 0.7)), i = this.slot[n.id];
    const put = (key, s) => { m.compose(new V3(n.x, 0, n.z), q, new V3(s, s, s)); this.inst[key].setMatrixAt(i, m); this.inst[key].instanceMatrix.needsUpdate = true; };
    const on = n.n > 0, z = n.size;
    if (n.type === 'tree') { put('tree', on ? z : 0.0001); put('stump', on ? 0.0001 : z); }
    else if (n.type === 'bush') { put('bush', z); put('berries', on ? z : 0.0001); }
    else put(n.type, n.type === 'pond' ? 1 : on ? z : z * 0.3);
    this.shown[n.id] = on;
  }

  /** 掉落碎屑 */
  burst(x, z, color, n = 6, y = 1) {
    for (let i = 0; i < n && this.bits.length < 60; i++) {
      const b = new THREE.Mesh(this.bitGeo ||= box(0.13, 0.13, 0.13), new THREE.MeshBasicMaterial({ color }));
      b.position.set(x + rand(-0.3, 0.3), y, z + rand(-0.3, 0.3));
      b.userData = { v: new V3(rand(-2.4, 2.4), rand(2.5, 5), rand(-1.5, 2.8)), t: rand(0.4, 0.75) };
      this.scene.add(b); this.bits.push(b);
    }
  }

  onEvent(e) {
    if (e.type === 'swing') { this.shake[e.id] = 0.28; const n = this.g.s.nodes[e.id]; this.burst(n.x, n.z, { tree: 0xc79a66, rock: 0xb8bfbc, ore: 0xe7a35c, bush: 0x6d9a5a, pond: 0x9fd0dc }[e.node], 3, 0.9); }
    if (e.type === 'hit') this.burst(e.x, e.z, 0xe8ded0, 5);
    if (e.type === 'kill') this.burst(e.x, e.z, 0x39424a, 14);
    if (e.type === 'scratch') { this.doorHit = 0.25; this.kick = Math.max(this.kick, 0.1); }
    if (e.type === 'bitten') this.kick = 0.35;
    if (e.type === 'breach') { this.kick = 0.8; this.burst(0, HD, 0x7b5a3c, 20); }
    if (e.type === 'build') { this.kick = 0.12; this.burst(this.g.s.player.x, this.g.s.player.z - 0.8, 0xe7b96b, 12); }
  }

  resize() {
    const w = innerWidth, h = innerHeight;
    this.r.setPixelRatio(this.dpr); this.r.setSize(w, h, false);
    this.cam.aspect = w / h;
    // 竖屏固定纵向视角；横屏时收窄，保证看到的范围不会超过雾边
    this.cam.fov = w < h ? 44 : 34;
    this.cam.updateProjectionMatrix();
  }

  /** 世界坐标转屏幕像素 */
  project(x, y, z) {
    const v = new V3(x, y, z).project(this.cam);
    return { x: (v.x + 1) / 2 * innerWidth, y: (1 - v.y) / 2 * innerHeight };
  }

  walk(o, a, dt, speed) {
    const u = o.userData;
    o.position.set(a.x, isIn(a) ? 0.08 : 0, a.z);
    let d = a.dir - o.rotation.y; d = Math.atan2(Math.sin(d), Math.cos(d));
    o.rotation.y += d * Math.min(1, dt * 12);
    if (a.moving) u.t += dt * speed;
    const s = a.moving ? Math.sin(u.t) : 0;
    u.L.rotation.x = s * 0.9; u.R.rotation.x = -s * 0.9;
    u.body.position.y = a.moving ? Math.abs(Math.cos(u.t)) * 0.08 : Math.sin(performance.now() / 600) * 0.015;
    u.sw = Math.max(0, u.sw - dt / 0.38);
    u.arm.rotation.x = u.sw > 0 ? -2.2 + (1 - u.sw) * 2.9 : -s * 0.6;
  }

  render(dt, title) {
    const g = this.g, s = g.s, p = s.player, M = this.mood, target = MOOD[title ? 'dusk' : s.phase];
    const time = performance.now() / 1000, inside = g.inside && !title;
    // 氛围过渡；白天最后一段提前向黄昏靠拢
    const k = Math.min(1, dt * 0.9);
    for (const c of ['fog', 'sky', 'ground', 'sun']) M[c].lerp(target[c], k);
    for (const c of ['hemi', 'sunI', 'r0', 'r1', 'lamp']) M[c] = lerp(M[c], target[c] * (s.rain.on && c !== 'lamp' ? 0.78 : 1), k);
    this.hemi.color.copy(M.sky); this.hemi.groundColor.copy(M.ground); this.hemi.intensity = M.hemi;
    this.sun.color.copy(M.sun); this.sun.intensity = M.sunI;
    const flick = 1 + Math.sin(time * 9) * 0.06 + Math.sin(time * 23) * 0.04;
    this.lamp.intensity = (M.lamp * 15 + (s.cabin.lit ? 7 : 0) + (inside ? 4 : 0)) * flick;
    this.porch.intensity = M.lamp * 20 * flick;
    this.hand.intensity = inside ? 0 : M.lamp * 17 * flick;
    this.hand.position.set(p.x + 0.8, 3.4, p.z + 1.4);
    U.uFog.value.copy(M.fog);
    U.uT.value = time; U.uHole.value = title ? 0 : 1;
    U.uCab.value = lerp(U.uCab.value, M.lamp > 0.3 ? 9 + s.cabin.lv : 0.01, k);
    this.scene.background = null; this.r.setClearColor(M.fog);
    if (this.flash > 0) { this.flash -= dt; this.hemi.intensity += this.flash * 9; }
    if (s.rain.on && !title && Math.random() < dt * 0.07) { this.flash = 0.3; this.onThunder?.(); }

    // 镜头：略微前移，给下方的拇指区留空间
    const fx = title ? 0 : p.x, fz = title ? 2.2 : p.z;
    this.focus.x = lerp(this.focus.x, fx, Math.min(1, dt * 7)); this.focus.z = lerp(this.focus.z, fz, Math.min(1, dt * 7));
    this.kick = Math.max(0, this.kick - dt * 1.6);
    const kx = rand(-1, 1) * this.kick * 0.5, kz = rand(-1, 1) * this.kick * 0.5;
    this.zoom = lerp(this.zoom || 1, title ? 0.92 : inside ? 0.74 : 1, Math.min(1, dt * 3));
    this.cam.position.set(this.focus.x + CAM.x * this.zoom + kx, CAM.y * this.zoom, this.focus.z + CAM.z * this.zoom + 1 + kz);
    this.cam.lookAt(this.focus.x + kx, 0, this.focus.z + 1 + kz);
    U.uMe.value.set(this.focus.x, this.focus.z); U.uR.value.set(M.r0, M.r1);
    this.sun.target.position.copy(this.focus); this.sun.position.set(this.focus.x - 12, 24, this.focus.z + 7);

    // 木屋
    if (this.cabLv !== s.cabin.lv) { if (this.cab) this.scene.remove(this.cab); this.cab = cabin(this.cabLv = s.cabin.lv); this.scene.add(this.cab); }
    const cu = this.cab.userData;
    cu.top.visible = !inside;
    cu.door.visible = !s.cabin.broken;
    this.doorHit = Math.max(0, (this.doorHit || 0) - dt);
    const open = s.cabin.door ? -1.75 : 0;
    cu.door.rotation.y = lerp(cu.door.rotation.y, open, Math.min(1, dt * 10)) + (this.doorHit > 0 ? rand(-0.06, 0.06) : 0);
    cu.fire.visible = s.cabin.lit; cu.fire.scale.set(flick, 0.9 + Math.sin(time * 13) * 0.18, flick);
    cu.glow.color.set(M.lamp > 0.3 ? 0xffc36b : 0x5b6f74);

    // 角色
    if (this.tool !== s.tool) { this.tool = s.tool; const arm = this.player.userData.arm; if (this.axe) arm.remove(this.axe); arm.add(this.axe = axe(s.tool)); }
    this.player.visible = !title;
    if (p.swing !== this.lastSwing) { this.lastSwing = p.swing; this.player.userData.sw = 1; }
    this.walk(this.player, p, dt, 13);
    const m = s.mate, here = !['none', 'gone'].includes(m.state) && !title;
    this.mate.visible = here;
    if (here) {
      if (m.working && this.mate.userData.sw <= 0) { this.mate.userData.sw = 1; if (m.node != null) this.shake[m.node] = 0.2; }
      this.walk(this.mate, m, dt, 11);
    }
    for (const w of s.wolves) {
      let o = this.wolves.get(w.id);
      if (!o) { o = wolfMesh(); this.wolves.set(w.id, o); this.scene.add(o); o.rotation.y = w.dir; }
      const u = o.userData;
      o.position.set(w.x, 0, w.z);
      let d = w.dir - o.rotation.y; d = Math.atan2(Math.sin(d), Math.cos(d)); o.rotation.y += d * Math.min(1, dt * 9);
      if (w.moving) u.t += dt * 14;
      u.legs.forEach((l, i) => { l.rotation.x = w.moving ? Math.sin(u.t + (i % 3 ? Math.PI : 0)) * 0.8 : 0; });
      const lunge = w.biting ? Math.max(0, Math.sin(time * 9 + w.id)) : 0;
      u.body.position.z = lunge * 0.25; u.body.rotation.x = -lunge * 0.3;
      o.scale.setScalar(w.stun > 0 ? 0.92 : 1);
      o.visible = !title;
    }
    for (const [id, o] of this.wolves) if (!s.wolves.some(w => w.id === id)) { this.scene.remove(o); this.wolves.delete(id); }

    // 资源点变化与受击晃动
    for (const n of s.nodes) if ((n.n > 0) !== this.shown[n.id]) this.place(n);
    for (const id in this.shake) {
      const t = this.shake[id] -= dt, n = s.nodes[id];
      if (t <= 0) { delete this.shake[id]; this.place(n); } else if (n.type !== 'pond') this.place(n, Math.sin(t * 45) * t * 0.35);
    }
    for (const b of this.bits) { const u = b.userData; u.t -= dt; u.v.y -= 14 * dt; b.position.addScaledVector(u.v, dt); if (b.position.y < 0.06) { b.position.y = 0.06; u.v.set(0, 0, 0); } }
    this.bits = this.bits.filter(b => b.userData.t > 0 || (this.scene.remove(b), b.material.dispose(), false));

    // 天气与低雾
    this.rain.visible = s.rain.on && !inside && !title;
    this.rain.position.set(this.focus.x, -((time * 26) % 9), this.focus.z + 4);
    this.mistMat.color.copy(M.fog).lerp(M.sky, 0.35); this.mistMat.opacity = inside ? 0.12 : 0.34;
    for (const q of this.mists) {
      q.position.x += q.userData.v * dt;
      if (q.position.x > this.focus.x + 20) q.position.x -= 40; if (q.position.x < this.focus.x - 20) q.position.x += 40;
      if (q.position.z > this.focus.z + 22) q.position.z -= 44; if (q.position.z < this.focus.z - 22) q.position.z += 44;
    }
    this.r.render(this.scene, this.cam);
    this.adapt(dt);
  }

  /** 帧率持续偏低时，逐级降低分辨率，再关阴影 */
  adapt(dt) {
    this.ft = lerp(this.ft || 0.016, dt, 0.03); this.fn = (this.fn || 0) + 1;
    if (this.fn < 150 || this.ft < 0.027) return;
    this.fn = 0; this.ft = 0.016;
    if (this.dpr > 1) { this.dpr = Math.max(1, this.dpr - 0.5); this.resize(); }
    else if (this.sun.castShadow) this.sun.castShadow = false;
  }
}
const isIn = a => Math.abs(a.x) < HW && Math.abs(a.z) < HD;
