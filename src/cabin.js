// 木屋：圆角原木、木纹贴图、层叠木瓦。三级外观不同；屋顶和前墙单独成组，进屋时隐藏。
import * as THREE from 'three';
import * as C from './config.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { toon } from './materials.js';

const { hw: HW, hd: HD, gap: GAP } = C.CABIN;
const PI = Math.PI;

function grain() {
  const c = document.createElement('canvas'); c.width = 256; c.height = 128; const x = c.getContext('2d');
  x.fillStyle = '#e9e2d8'; x.fillRect(0, 0, 256, 128);
  for (let i = 0; i < 46; i++) {
    const y = Math.random() * 128, a = 0.08 + Math.random() * 0.2; x.strokeStyle = Math.random() < 0.65 ? `rgba(96,58,30,${a})` : `rgba(255,246,225,${a + 0.12})`; x.lineWidth = 1 + Math.random() * 4;
    x.beginPath(); x.moveTo(0, y); x.bezierCurveTo(80, y + Math.random() * 12 - 6, 170, y + Math.random() * 12 - 6, 256, y); x.stroke();
  }
  for (let i = 0; i < 3; i++) { const X = 30 + Math.random() * 200, Y = 15 + Math.random() * 98; for (let r = 11; r > 1; r -= 3) { x.strokeStyle = 'rgba(92,52,26,.4)'; x.lineWidth = 1.6; x.beginPath(); x.ellipse(X, Y, r * 1.7, r * 0.7, 0, 0, 7); x.stroke(); } }
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.wrapS = t.wrapT = THREE.RepeatWrapping; t.anisotropy = 4; return t;
}

/** 收集零件，最后按材质合并，减少绘制次数 */
class Kit {
  constructor() { this.bins = { wood: [], stone: [], plain: [] }; }
  add(bin, geo, color, p = [0, 0, 0], r = [0, 0, 0], s = [1, 1, 1]) {
    const g = geo.index ? geo.toNonIndexed() : geo.clone();
    g.applyMatrix4(new THREE.Matrix4().compose(new THREE.Vector3(...p), new THREE.Quaternion().setFromEuler(new THREE.Euler(...r)), new THREE.Vector3(...s)));
    const c = new THREE.Color(color), j = 0.93 + Math.random() * 0.14, n = g.attributes.position.count, a = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) { a[i * 3] = c.r * j; a[i * 3 + 1] = c.g * j; a[i * 3 + 2] = c.b * j; }
    g.setAttribute('color', new THREE.BufferAttribute(a, 3)); this.bins[bin].push(g); return this;
  }
  build(mats) { const o = new THREE.Group(); for (const k in this.bins) if (this.bins[k].length) { const m = new THREE.Mesh(mergeGeometries(this.bins[k]), mats[k]); m.castShadow = m.receiveShadow = true; o.add(m); } return o; }
}
const rb = (x, y, z, r = 0.05) => new RoundedBoxGeometry(x, y, z, 2, Math.min(r, x / 2.1, y / 2.1, z / 2.1));
const cy = (a, b, h, n = 14) => new THREE.CylinderGeometry(a, b, h, n);
let mats;

export function makeCabin(lv) {
  if (!mats) {
    const w = grain();
    mats = { wood: toon({ map: w, vertexColors: true }, { hole: true, rim: 0.2, key: 'cab' }), stone: toon({ vertexColors: true }, { hole: true, rim: 0.2, key: 'cab' }), plain: toon({ vertexColors: true }, { hole: true, rim: 0.2, key: 'cab' }) };
  }
  const base = new Kit(), top = new Kit();
  const P = [{ log: 0xa58a6b, trim: 0x7f6549, roof: 0x8a7a63, floor: 0xb28d62 }, { log: 0xc98d52, trim: 0x8a5630, roof: 0x4f8278, floor: 0xc99a63 }, { log: 0xc88a4e, trim: 0x8a5630, roof: 0xc4553f, floor: 0xd0a068 }][lv - 1];
  const rows = 6, R = 0.225, step = 0.41, H = rows * step + 0.05;
  const log = (k, len, p, alongZ) => k.add('wood', cy(R, R, len, 12), P.log, p, alongZ ? [PI / 2, 0, 0] : [0, 0, PI / 2]).add('plain', cy(R * 0.8, R * 0.8, len + 0.02, 12), 0xe8c48e, p, alongZ ? [PI / 2, 0, 0] : [0, 0, PI / 2]);
  for (let i = 0; i < rows; i++) {
    const y = 0.24 + i * step, st = lv === 3 && i < 2, k = i < 2 ? base : top, seg = HW - GAP;
    if (st) {
      const br = (kk, x0, x1, z0, z1) => { const n = Math.max(1, Math.round(Math.max(Math.abs(x1 - x0), Math.abs(z1 - z0)) / 0.72)), al = Math.abs(x1 - x0) > 0.1;
        for (let j = 0; j < n; j++) { const t = (j + 0.5) / n, l = (al ? Math.abs(x1 - x0) : Math.abs(z1 - z0)) / n; kk.add('stone', rb(al ? l - 0.03 : 0.52, step - 0.02, al ? 0.52 : l - 0.03, 0.1), i ? 0xb9b8ae : 0xa3a49d, [x0 + (x1 - x0) * t, y, z0 + (z1 - z0) * t], [Math.random() * 0.06, 0, Math.random() * 0.06]); } };
      br(base, -HW, -HW, -HD - 0.2, HD + 0.2); br(base, HW, HW, -HD - 0.2, HD + 0.2); br(base, -HW, HW, -HD, -HD); br(base, -HW, -GAP - 0.1, HD, HD); br(base, GAP + 0.1, HW, HD, HD);
    } else {
      log(base, HD * 2 + 0.95, [-HW, y, 0], true); log(base, HD * 2 + 0.95, [HW, y, 0], true); log(base, HW * 2 + 0.95, [0, y + 0.03, -HD]);
      if (i < 5) for (const s of [-1, 1]) log(k, seg + 0.42, [s * (GAP + seg / 2 + 0.17), y + 0.03, HD]); else log(top, HW * 2 + 0.95, [0, y + 0.03, HD]);
    }
  }
  // 门框、窗
  for (const s of [-1, 1]) {
    top.add('wood', rb(0.17, 2.15, 0.6, 0.04), P.trim, [s * (GAP + 0.06), 1.1, HD]);
    top.add('wood', rb(1.12, 0.12, 0.2, 0.04), P.trim, [s * 2.2, 1.98, HD + 0.2]).add('wood', rb(1.2, 0.12, 0.28, 0.04), P.trim, [s * 2.2, 1.12, HD + 0.23]);
    for (const x of [-0.52, 0.52, 0]) top.add('wood', rb(x ? 0.11 : 0.06, 0.86, 0.17, 0.03), P.trim, [s * 2.2 + x, 1.55, HD + 0.21]);
    top.add('wood', rb(0.95, 0.05, 0.1, 0.02), P.trim, [s * 2.2, 1.55, HD + 0.23]);
    if (lv > 1) { base.add('wood', rb(1.15, 0.24, 0.32, 0.05), 0x9a6238, [s * 2.2, 0.86, HD + 0.42]); for (let i = 0; i < 9; i++) top.add('plain', new THREE.SphereGeometry(0.085, 8, 6), [0xff7d8c, 0xffd25e, 0xfff3e2, 0x6aa84a][i % 4], [s * 2.2 - 0.48 + i * 0.12, 1.03 + (i % 2) * 0.06, HD + 0.44 + (i % 3) * 0.05]); }
  }
  top.add('wood', rb(GAP * 2 + 0.4, 0.2, 0.62, 0.05), P.trim, [0, 2.2, HD]);
  // 屋顶：每排错缝的木瓦
  const rise = 2.15, run = HD + 0.95, ang = Math.atan2(rise, run), L = Math.hypot(rise, run), n = 6;
  for (const s of [-1, 1]) {
    top.add('wood', rb(HW * 2 + 1.5, 0.1, L, 0.03), P.trim, [0, H + rise / 2 - 0.06, s * run / 2], [s * ang, 0, 0]);
    for (let i = 0; i < n; i++) { const t = (i + 0.42) / n, cols = 10, wd = (HW * 2 + 1.7) / cols;
      for (let j = 0; j < cols + (i % 2); j++) { const x = (j - (cols - 1 + (i % 2)) / 2) * wd, edge = i % 2 && (j === 0 || j === cols);
        top.add('wood', rb(edge ? wd * 0.5 : wd - 0.03, 0.12, L / n + 0.16, 0.05), P.roof, [edge ? x - Math.sign(x) * wd * 0.25 : x, H + rise * (1 - t) + 0.08 + (Math.random() - 0.5) * 0.03, s * run * t], [s * (ang - 0.07), 0, (Math.random() - 0.5) * (lv === 1 ? 0.09 : 0.02)]); } }
    for (let i = 0; i < 5; i++) log(top, (HD * 2 + 0.5) * (1 - i / 5), [s * HW, H + 0.14 + i * step, 0], true);
    for (const z of [-1, 1]) top.add('wood', rb(0.14, 0.24, L + 0.3, 0.05), P.trim, [s * (HW + 0.82), H + rise / 2 + 0.06, z * run / 2], [z * ang, 0, 0]);
  }
  top.add('wood', cy(0.13, 0.13, HW * 2 + 1.9, 10), P.trim, [0, H + rise + 0.14, 0], [0, 0, PI / 2]);
  if (lv === 1) for (const [x, t, a] of [[1.5, 0.55, 0.15], [-1.9, 0.72, -0.2]]) top.add('wood', rb(1.3, 0.07, 0.34, 0.02), 0xc7b08a, [x, H + rise * (1 - t) + 0.24, run * t], [ang, a, 0]).add('wood', rb(1.1, 0.07, 0.3, 0.02), 0xb59b74, [x + 0.1, H + rise * (1 - t) + 0.42, run * t - 0.36], [ang, a * 0.4, 0]);
  if (lv === 3) for (let i = 0; i < 7; i++) top.add('stone', rb(1.02 - (i % 2) * 0.08, 0.44, 0.96 - (i % 2) * 0.08, 0.12), 0xb3b2a8, [2.35, H + 0.2 + i * 0.42, -1.7]);
  // 门廊
  for (let i = 0; i < 5; i++) base.add('wood', rb(0.44, 0.12, 1.25, 0.04), P.floor, [-0.92 + i * 0.46, 0.03, HD + 0.85]);
  for (const s of [-1, 1]) { base.add('wood', cy(0.09, 0.11, 1, 10), P.trim, [s * 1.3, 0.45, HD + 1.35]); }
  // 屋内
  for (let i = 0; i < 12; i++) base.add('wood', rb(HW * 2 / 12 - 0.02, 0.1, HD * 2, 0.03), P.floor, [-HW + (i + 0.5) * HW / 6, 0.03, 0], [0, 0, 0]);
  base.add('plain', cy(1.15, 1.15, 0.03, 32), 0xc9503f, [0, 0.095, 0.2]).add('plain', cy(0.9, 0.9, 0.03, 32), 0xf0d9a0, [0, 0.1, 0.2]).add('plain', cy(0.55, 0.55, 0.03, 32), 0x4f8f8a, [0, 0.105, 0.2]);
  base.add('wood', rb(1.9, 0.14, 0.85), 0xd39a5c, [-2.05, 0.88, -2.2]); for (const [x, z] of [[-2.85, -2.5], [-1.25, -2.5], [-2.85, -1.9], [-1.25, -1.9]]) base.add('wood', rb(0.15, 0.85, 0.15, 0.03), 0x8a5630, [x, 0.45, z]);
  base.add('wood', rb(1.6, 0.08, 0.6, 0.03), 0xb27a45, [-2.05, 0.3, -2.2]).add('plain', rb(0.3, 0.16, 0.18, 0.04), 0x8f9ba0, [-2.4, 1.03, -2.2], [0, 0.5, 0]).add('wood', cy(0.03, 0.03, 0.5, 8), 0x8a5630, [-1.75, 0.98, -2.15], [0, 0.4, PI / 2]).add('plain', cy(0.1, 0.08, 0.2), 0x4f8f8a, [-1.4, 1.05, -2.35]);
  for (let i = 0; i < 3; i++) base.add('wood', rb(1.8, 0.07, 0.3, 0.02), 0xb27a45, [-2.05, 1.55 + i * 0.42, -2.75]); for (let i = 0; i < 9; i++) base.add('plain', i % 3 ? cy(0.08, 0.07, 0.2 + i % 2 * 0.08) : new THREE.SphereGeometry(0.1, 10, 8), [0xc9503f, 0x4f8f8a, 0xe9b83c, 0xf0e4cc][i % 4], [-2.8 + (i % 5) * 0.36, 1.7 + (i % 2) * 0.42, -2.72]);
  base.add('wood', rb(1.2, 0.34, 2.15, 0.07), 0x9a6238, [2.75, 0.28, 1.35]).add('plain', rb(1.08, 0.24, 2, 0.1), 0xf6efe0, [2.75, 0.5, 1.35]).add('plain', rb(1.14, 0.22, 1.35, 0.1), 0x4f8f8a, [2.75, 0.56, 1.68]).add('plain', rb(1.15, 0.1, 0.26, 0.05), 0xf0d9a0, [2.75, 0.66, 1.05]).add('plain', rb(0.72, 0.2, 0.42, 0.09), 0xffffff, [2.75, 0.68, 0.62], [0.2, 0, 0]).add('wood', rb(1.25, 0.7, 0.14, 0.06), 0x8a5630, [2.75, 0.55, 0.28]);
  base.add('wood', rb(1, 0.5, 0.65, 0.06), 0xb27a45, [-2.85, 0.33, 1.6]).add('wood', cy(0.34, 0.34, 1.02, 16), 0x9a6238, [-2.85, 0.56, 1.6], [0, 0, PI / 2], [0.7, 1, 0.95]).add('plain', rb(0.15, 0.2, 0.06, 0.02), 0xe9b83c, [-2.85, 0.55, 1.95]);
  if (lv === 2) { for (let i = 0; i < 9; i++) { const a = i / 9 * 2 * PI; base.add('stone', new THREE.IcosahedronGeometry(0.2, 1), 0xa9aaa3, [2.3 + Math.cos(a) * 0.6, 0.18, -1.9 + Math.sin(a) * 0.6], [a, a, 0]); } }
  if (lv >= 2) for (let i = 0; i < 3; i++) base.add('wood', cy(0.09, 0.09, 0.8, 9), 0x7a4b2a, [2.3, 0.25, -1.9], [0, i * 1.05, PI / 2]);
  if (lv === 3) { for (const s of [-1, 1]) for (let i = 0; i < 4; i++) base.add('stone', rb(0.42, 0.38, 0.9, 0.09), 0xb3b2a8, [2.3 + s * 0.72, 0.26 + i * 0.37, -2.35]); base.add('stone', rb(2, 0.3, 1.05, 0.1), 0xc4c2b6, [2.3, 1.72, -2.32]).add('plain', rb(1.1, 1.4, 0.2, 0.02), 0x2a2020, [2.3, 0.8, -2.7]).add('stone', rb(1.3, 1, 0.7, 0.12), 0xb3b2a8, [2.3, 2.25, -2.45]); }
  if (lv >= 2) base.add('wood', cy(0.5, 0.42, 1.15, 16), 0xb27a45, [4.75, 0.55, 1.7]).add('plain', cy(0.515, 0.515, 0.08, 16), 0x5d666b, [4.75, 0.92, 1.7]).add('plain', cy(0.465, 0.465, 0.08, 16), 0x5d666b, [4.75, 0.25, 1.7]).add('plain', cy(0.43, 0.43, 0.03, 16), 0x59c4dd, [4.75, 1.12, 1.7]);

  const g = new THREE.Group(), topG = top.build(mats); g.add(base.build(mats), topG);
  const glow = new THREE.MeshBasicMaterial({ color: 0xffc36b });
  for (const s of [-1, 1]) { const w = new THREE.Mesh(new THREE.PlaneGeometry(1, 0.8), glow); w.position.set(s * 2.2, 1.55, HD + 0.235); topG.add(w); }
  // 门廊灯
  const lan = new THREE.Mesh(new THREE.SphereGeometry(0.12, 12, 10), glow); lan.position.set(1.05, 1.95, HD + 0.42); topG.add(lan);
  const dk = new Kit(); for (let i = 0; i < 4; i++) dk.add('wood', rb(GAP / 2 - 0.02, 2.06, 0.1, 0.03), 0xa9713f, [GAP / 4 + i * GAP / 2, 1.09, 0], [0, 0, 0]); for (const y of [0.5, 1.65]) dk.add('wood', rb(GAP * 2 - 0.05, 0.17, 0.17, 0.03), 0x7a4b2a, [GAP, y, 0]); dk.add('plain', new THREE.SphereGeometry(0.07, 10, 8), 0xe9b83c, [GAP * 2 - 0.18, 1.08, 0.12]);
  const door = dk.build(mats); door.position.set(-GAP, 0, HD);
  const fire = new THREE.Group(); for (const [r, h, c] of [[0.34, 0.95, 0xff6a24], [0.23, 0.7, 0xffa531], [0.13, 0.42, 0xfff0a0]]) { const f = new THREE.Mesh(new THREE.SphereGeometry(r, 10, 10), new THREE.MeshBasicMaterial({ color: c })); const p = f.geometry.attributes.position; for (let i = 0; i < p.count; i++) { const t = (p.getY(i) / r + 1) / 2; p.setXYZ(i, p.getX(i) * (1 - t * 0.8), t * h, p.getZ(i) * (1 - t * 0.8)); } f.position.z = r * 0.3; fire.add(f); }
  fire.position.set(2.3, 0.25, lv === 3 ? -2.1 : -1.9);
  g.add(door, fire); g.userData = { top: topG, door, fire, glow };
  return g;
}
