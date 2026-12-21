// 读取模型与动作。单文件版把素材以 base64 内嵌在页面里，开发版直接 fetch。
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

async function bytes(name) {
  const el = document.getElementById('asset-' + name.split('.')[0]);
  if (!el) { const r = await fetch('./assets/' + name); if (!r.ok) throw new Error('缺少素材 ' + name); return r.arrayBuffer(); }
  const s = atob(el.textContent), a = new Uint8Array(s.length);
  for (let i = 0; i < s.length; i++) a[i] = s.charCodeAt(i);
  el.remove();
  return a.buffer;
}

const loader = new GLTFLoader();
// 用 <img> 解码内嵌贴图，不走 fetch(blob:)，在限制严格的 WebView 和小游戏容器里也能用
loader.register(parser => ({ name: 'img-textures', beforeRoot() { parser.textureLoader = new THREE.TextureLoader(parser.options.manager); return null; } }));

export async function loadAll(progress) {
  const names = ['nature.glb', 'hero.glb', 'mate.glb', 'wolf.glb', 'anim.bin'], out = {};
  let done = 0;
  for (const n of names) {
    const b = await bytes(n), k = n.split('.')[0];
    out[k] = n.endsWith('.glb') ? await loader.parseAsync(b, '') : clips(b);
    progress(++done / names.length);
    await new Promise(r => setTimeout(r));
  }
  return out;
}

/** 解出动作：每个骨骼一条四元数轨道，髋部另有相对位移（以髋高为单位） */
function clips(buf) {
  const n = new DataView(buf).getUint32(0, true), head = JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 4, n))), d = new Int16Array(buf, 4 + n);
  return (hips, restY) => Object.fromEntries(Object.entries(head.clips).map(([name, c]) => {
    let at = c.at;
    const times = f => f === 1 ? [0] : Array.from({ length: f }, (_, i) => i / (f - 1) * c.d), tracks = [];
    head.bones.forEach((b, i) => {
      const f = c.s[i] === '1' ? c.n : 1, v = new Float32Array(f * 4);
      for (let j = 0; j < v.length; j++) v[j] = d[at++] / 32767;
      tracks.push(new THREE.QuaternionKeyframeTrack('J_Bip_' + b + '.quaternion', times(f), v));
    });
    const p = new Float32Array(c.n * 3);
    for (let i = 0; i < p.length; i++) p[i] = d[at++] / 8000 * restY + [hips.x, hips.y, hips.z][i % 3];
    tracks.push(new THREE.VectorKeyframeTrack('J_Bip_C_Hips.position', times(c.n), p));
    return [name, new THREE.AnimationClip(name, c.d, tracks)];
  }));
}
