// 会动的角色：玩家、伙伴（VRoid 人物 + Quaternius 动作）和雾狼。
import * as THREE from 'three';
import * as SkeletonUtils from 'three/addons/utils/SkeletonUtils.js';
import { mergeVertices, deinterleaveGeometry } from 'three/addons/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { toon } from './materials.js';

const V3 = THREE.Vector3;
export const part = (geo, color, p = [0, 0, 0], r = [0, 0, 0], s = [1, 1, 1], extra = {}) => {
  const m = new THREE.Mesh(geo, toon({ color, ...extra })); m.position.set(...p); m.rotation.set(...r); m.scale.set(...s); m.castShadow = true; m.receiveShadow = true; return m;
};
const rbox = (x, y, z, r = 0.03) => new RoundedBoxGeometry(x, y, z, 2, r);

const METAL = [null, 0xb07a43, 0x9aa6ab, 0xe0903c];
function axe(tier) {
  const g = new THREE.Group();
  if (!tier) return g;
  g.add(part(new THREE.CylinderGeometry(0.018, 0.024, 0.78, 8), 0x8a5a32, [0, 0, -0.2], [Math.PI / 2, 0, 0]));
  // 斧头：外弧刃口的挤出形状
  const s = new THREE.Shape(); s.moveTo(-0.05, -0.05); s.lineTo(0.06, -0.06); s.quadraticCurveTo(0.14, -0.1, 0.2, -0.14); s.quadraticCurveTo(0.25, 0, 0.2, 0.14); s.quadraticCurveTo(0.14, 0.09, 0.06, 0.05); s.lineTo(-0.05, 0.05);
  const head = new THREE.ExtrudeGeometry(s, { depth: 0.035, bevelEnabled: true, bevelSize: 0.012, bevelThickness: 0.012, bevelSegments: 2 }); head.rotateX(Math.PI / 2);
  g.add(part(head, METAL[tier], [0, 0.018, -0.5]), part(rbox(0.07, 0.07, 0.1, 0.02), tier === 1 ? 0x6e4626 : 0x7b4a2a, [0, 0, -0.5]));
  g.position.set(0.075, -0.035, 0);
  return g;
}

export class Person {
  constructor(gltf, makeClips, dress) {
    this.root = new THREE.Group();
    const body = gltf.scene; body.rotation.y = Math.PI; this.root.add(body); // 模型朝 -Z，游戏里朝 +Z
    body.traverse(o => {
      if (!o.isMesh) return;
      const m = o.material, n = m.name, t = m.map;
      const face = /Face|Eye/.test(n), clear = /Brow|Eyelash|Eyeline|Highlight/.test(n);
      o.material = toon({ map: t, color: m.color, side: /HAIR|CLOTH/.test(n) ? THREE.DoubleSide : THREE.FrontSide, alphaTest: clear ? 0.35 : m.alphaTest || (m.transparent ? 0.3 : 0) }, { rim: face ? 0.08 : /HAIR/.test(n) ? 0.18 : 0.35, key: face ? 'f' : '' });
      if (/Eye|Mouth|Brow|line|lash/.test(n)) { o.material.emissive = new THREE.Color(0x222222); o.castShadow = false; } else o.castShadow = true;
      if (/Highlight/.test(n)) o.renderOrder = 2;
      if (/Body/.test(n)) Object.assign(o.material, { polygonOffset: true, polygonOffsetFactor: 2, polygonOffsetUnits: 6 }); // 皮肤别从衣服里透出来
      o.receiveShadow = !face; o.frustumCulled = false;
    });
    this.bone = n => body.getObjectByName('J_Bip_' + n);
    const hips = this.bone('C_Hips');
    this.bone('C_Head').scale.setScalar(1.14); // 略大的头，远看更好认
    this.mix = new THREE.AnimationMixer(body);
    this.acts = Object.fromEntries(Object.entries(makeClips(hips.position.clone(), hips.position.y)).map(([k, c]) => [k, this.mix.clipAction(c)]));
    for (const k of ['death', 'hit', 'scoop', 'eat']) { this.acts[k].setLoop(THREE.LoopOnce); this.acts[k].clampWhenFinished = true; }
    dress(this);
    this.cur = null; this.busy = 0; this.play('idle');
  }
  play(name, fade = 0.18, speed = 1) {
    const a = this.acts[name]; a.timeScale = speed;
    if (this.cur === name) return;
    a.reset().setEffectiveWeight(1).fadeIn(this.cur ? fade : 0).play();
    if (this.cur) this.acts[this.cur].fadeOut(fade);
    this.cur = name;
  }
  /** 临时动作，持续 t 秒后回到走跑待机 */
  act(name, t, speed = 1) { if (this.cur !== name && this.acts[name].loop === THREE.LoopOnce) this.acts[name].reset(); this.want = name; this.busy = t; this.speed = speed; }
  hold(tier) { if (this.tier === tier) return; this.tier = tier; const h = this.bone('R_Hand'); if (this.tool) h.remove(this.tool); h.add(this.tool = axe(tier)); }
  update(a, y, dt, idle = 'idle', run = 'run', rs = 1) {
    this.root.position.set(a.x, y, a.z);
    let d = a.dir - this.root.rotation.y; d = Math.atan2(Math.sin(d), Math.cos(d)); this.root.rotation.y += d * Math.min(1, dt * 11);
    this.busy -= dt;
    if (a.moving) { this.busy = 0; this.play(run, 0.15, rs); } else if (this.busy > 0) this.play(this.want, 0.1, this.speed); else this.play(idle, 0.22);
    this.mix.update(dt);
  }
}

export function dressHero(p) {
  const back = p.bone('C_UpperChest'), g = new THREE.Group();
  const cloth = 0x4f8f8a, strap = 0x7b4a2a;
  g.add(part(rbox(0.3, 0.36, 0.17, 0.06), cloth, [0, 0.02, 0.2]), part(rbox(0.31, 0.13, 0.19, 0.05), 0x3f7672, [0, 0.17, 0.205]), part(rbox(0.2, 0.15, 0.08, 0.03), 0x5fa39d, [0, -0.06, 0.3]),
    part(rbox(0.05, 0.05, 0.03, 0.01), 0xe9b83c, [0, 0.1, 0.31]), part(new THREE.CapsuleGeometry(0.065, 0.3, 4, 10), 0xd9c49a, [0, 0.27, 0.2], [0, 0, Math.PI / 2]));
  for (const x of [-0.1, 0.1]) g.add(part(new THREE.TorusGeometry(0.068, 0.012, 6, 14), strap, [x, 0.27, 0.2], [0, Math.PI / 2, 0]));
  back.add(g);
  p.bone('C_Neck').add(part(new THREE.TorusGeometry(0.082, 0.036, 8, 18), 0xd8433b, [0, -0.005, 0.012], [Math.PI / 2 + 0.25, 0, 0]), part(rbox(0.09, 0.2, 0.03, 0.012), 0xd8433b, [0.07, -0.13, -0.105], [-0.18, 0, 0.14]));
}
export function dressMate(p) {
  const g = new THREE.Group(), straw = 0xe2bd68;
  const brim = new THREE.CylinderGeometry(0.3, 0.33, 0.02, 24); const bp = brim.attributes.position;
  for (let i = 0; i < bp.count; i++) bp.setY(i, bp.getY(i) - 0.35 * (bp.getX(i) ** 2 + bp.getZ(i) ** 2) + 0.03 * Math.sin(Math.atan2(bp.getZ(i), bp.getX(i)) * 3)); brim.computeVertexNormals();
  g.add(part(brim, straw, [0, 0, 0]), part(new THREE.SphereGeometry(0.155, 16, 8, 0, 6.3, 0, 1.6), straw, [0, 0, 0], [0, 0, 0], [1, 0.95, 1]), part(new THREE.CylinderGeometry(0.157, 0.162, 0.045, 20), 0x3f7f5a, [0, 0.03, 0]));
  g.position.set(0, 0.165, 0.015); g.rotation.x = 0.1; p.bone('C_Head').add(g);
  p.bundle = new THREE.Group();
  for (const [x, y] of [[-0.09, 0], [0.09, 0], [0, 0.15]]) p.bundle.add(part(new THREE.CylinderGeometry(0.085, 0.085, 0.75, 9), 0x8a5a35, [0, y, 0.22 + x * 0.6], [0, 0, Math.PI / 2 + x]), part(new THREE.CylinderGeometry(0.075, 0.075, 0.76, 9), 0xe3bb80, [0, y, 0.22 + x * 0.6], [0, 0, Math.PI / 2 + x]));
  p.bone('C_UpperChest').add(p.bundle);
}

// ---------- 雾狼 ----------
export function wolfTemplate(gltf) {
  const s = gltf.scene;
  s.traverse(o => {
    if (!o.isMesh) return;
    const n = o.material.name, g = o.geometry.clone(); deinterleaveGeometry(g); g.deleteAttribute('normal'); for (const k of ['uv', 'color', 'color_0']) g.deleteAttribute(k);
    o.geometry = mergeVertices(g, 1e-3); o.geometry.computeVertexNormals();
    o.material = n === 'Eyes_Black' ? new THREE.MeshBasicMaterial({ color: 0xff5b2e }) : toon({ color: { Main: 0x46507a, Main_Light: 0xaab4dc, Nose: 0x1c1c2a }[n] }, { rim: 0.9, key: 'wolf' });
    o.castShadow = n !== 'Eyes_Black'; o.frustumCulled = false;
  });
  return { scene: s, clips: Object.fromEntries(gltf.animations.map(a => [a.name, a])) };
}
export class Wolf {
  constructor(tpl) {
    this.root = SkeletonUtils.clone(tpl.scene); this.mix = new THREE.AnimationMixer(this.root); this.root.scale.setScalar(0.48); this.root.visible = true;
    this.acts = Object.fromEntries(Object.entries(tpl.clips).map(([k, c]) => [k, this.mix.clipAction(c)]));
    this.acts.Death.setLoop(THREE.LoopOnce); this.acts.Death.clampWhenFinished = true;
    this.play('Idle');
  }
  play(n, sp = 1) { const a = this.acts[n]; a.timeScale = sp; if (this.cur === n) return; a.reset().fadeIn(this.cur ? 0.15 : 0).play(); if (this.cur) this.acts[this.cur].fadeOut(0.15); this.cur = n; }
  update(w, y, dt) {
    this.root.position.set(w.x, y, w.z);
    let d = w.dir - this.root.rotation.y; d = Math.atan2(Math.sin(d), Math.cos(d)); this.root.rotation.y += d * Math.min(1, dt * 9);
    this.play(w.stun > 0 ? 'Idle_HitReact_Left' : w.biting ? 'Attack' : w.moving ? 'Gallop' : 'Idle', w.biting ? 1.3 : 1);
    this.mix.update(dt);
  }
}
