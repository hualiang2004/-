// 地形：高度函数 + 一张给地面和草共用的数据图（R 高度，G 草密度，B 泥土程度）
import * as THREE from 'three';
import * as C from './config.js';

export const SIZE = 200, RES = 400;
const ss = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

export class Terrain {
  constructor(ponds) {
    this.ponds = ponds.map(p => ({ x: p.x, z: p.z }));
    for (const p of this.ponds) p.y = this.base(p.x, p.z);
    const data = new Float32Array(RES * RES * 4);
    for (let j = 0; j < RES; j++) for (let i = 0; i < RES; i++) {
      const x = ((i + 0.5) / RES - 0.5) * SIZE, z = ((j + 0.5) / RES - 0.5) * SIZE, k = (j * RES + i) * 4;
      const dirt = this.dirt(x, z);
      let pond = 1; for (const p of this.ponds) pond = Math.min(pond, ss(2.3, 3.3, Math.hypot(x - p.x, z - p.z)));
      data[k] = this.h(x, z); data[k + 1] = (1 - ss(0.25, 0.7, dirt)) * pond; data[k + 2] = Math.max(dirt, (1 - pond) * 0.8); data[k + 3] = 1;
    }
    const t = this.map = new THREE.DataTexture(new Uint16Array(data.length), RES, RES, THREE.RGBAFormat, THREE.HalfFloatType);
    for (let i = 0; i < data.length; i++) t.image.data[i] = THREE.DataUtils.toHalfFloat(data[i]);
    t.minFilter = t.magFilter = THREE.LinearFilter; t.needsUpdate = true;
  }
  base(x, z) {
    const r = Math.hypot(x, z), a = Math.atan2(z, x);
    const hill = 1.15 * Math.sin(x * 0.075 + 0.6) * Math.cos(z * 0.066) + 0.55 * Math.sin(x * 0.15 - z * 0.11);
    return hill * ss(8, 20, r) + ss(56, 96, r) * (9 + 4 * Math.sin(a * 5 + 1) + 3 * Math.sin(a * 9));
  }
  h(x, z) {
    let h = this.base(x, z);
    for (const p of this.ponds) { const d = Math.hypot(x - p.x, z - p.z); if (d < 6.5) h = p.y + (h - p.y) * ss(2.8, 6.5, d) - 0.5 * (1 - ss(2.1, 3.9, d)); }
    return h;
  }
  /** 屋前空地和一条弯弯的小路 */
  dirt(x, z) {
    const n = Math.sin(x * 1.3 + z * 0.7) * 0.12 + Math.sin(z * 1.9 - x * 0.8) * 0.1;
    const yard = 1 - ss(0.62, 1.05, Math.hypot(x / 6.4, z / 6) + n);
    const path = z > 0 && z < 40 ? (1 - ss(0.7, 1.7, Math.abs(x - Math.sin(z * 0.22) * 1.5 * ss(4, 12, z)) + n * 2)) * (1 - ss(24, 38, z)) : 0;
    return Math.max(yard, path * 0.9);
  }
}
