// 统一的着色：卡通打光、方向性雾、风、挡镜头时打孔。所有材质都经过 world() 处理。
import * as THREE from 'three';
import { SIZE } from './terrain.js';

export const U = {
  uT: { value: 0 }, uMe: { value: new THREE.Vector3() }, uHead: { value: new THREE.Vector3() }, uHole: { value: 1 },
  uFog: { value: new THREE.Color() }, uGlow: { value: new THREE.Color() }, uSun: { value: new THREE.Vector3(0, 1, 0) },
  uF: { value: new THREE.Vector2(20, 60) }, uLamp: { value: 0 }, uMist: { value: 0 }, uWind: { value: 1 },
  uLand: { value: null }, uRim: { value: new THREE.Color() },
};
const NOISE = `
  float h21(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
  float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
    return mix(mix(h21(i), h21(i+vec2(1,0)), f.x), mix(h21(i+vec2(0,1)), h21(i+vec2(1,1)), f.x), f.y); }`;
// 草和地面共用的颜色，保证草根和地面融在一起
export const GROUND = `
  vec3 grassTone(vec2 p){ float a = vn(p * .07), b = vn(p * .33 + 7.);
    vec3 c = mix(vec3(.115,.30,.035), vec3(.215,.44,.05), a); c = mix(c, vec3(.36,.47,.07), smoothstep(.55,.95,b) * .55); return c; }`;
const flat1 = THREE.ShaderChunk.normal_fragment_begin.replace(/gl_FrontFacing \? 1\.0 : - ?1\.0/, '1.0');

export function world(mat, { wind = 0, leaf = false, hole = false, rim = 0, land = false, up = false, key = '' } = {}) {
  mat.onBeforeCompile = s => {
    Object.assign(s.uniforms, U);
    s.vertexShader = s.vertexShader.replace('#include <common>', `#include <common>\nvarying vec3 vW; uniform float uT, uWind;`)
      .replace('#include <begin_vertex>', `#include <begin_vertex>
        ${wind ? `{ vec2 o = vec2(0.);
          #ifdef USE_INSTANCING
            o = instanceMatrix[3].xz;
          #endif
          float k = max(position.y, 0.) * ${wind.toFixed(3)} * uWind;
          transformed.x += (sin(uT * 1.3 + o.x * .25 + o.y * .2) + .4 * sin(uT * 3.7 + position.x * 2. + o.y)) * k;
          transformed.z += (cos(uT * 1.1 + o.y * .3) * .6 + .4 * sin(uT * 4.1 + position.z * 2.3)) * k; }` : ''}`)
      .replace('#include <project_vertex>', `#include <project_vertex>
        vec4 wq = vec4(transformed, 1.0);
        #ifdef USE_INSTANCING
          wq = instanceMatrix * wq;
        #endif
        vW = (modelMatrix * wq).xyz;`);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>
        varying vec3 vW; uniform vec3 uMe, uHead, uFog, uGlow, uSun, uRim; uniform vec2 uF; uniform float uLamp, uMist, uHole, uT; uniform sampler2D uLand;
        ${NOISE}${GROUND}`)
      .replace('#include <clipping_planes_fragment>', `#include <clipping_planes_fragment>
        ${hole ? `if (uHole > .5) { vec3 ab = uHead - cameraPosition; float t = dot(vW - cameraPosition, ab) / dot(ab, ab);
          float d = length(vW - cameraPosition - ab * t);
          if (t > -.1 && t < .88 && d < .95 && (d < .6 || mod(floor(gl_FragCoord.x * .5) + floor(gl_FragCoord.y * .5), 2.) < 1.)) discard; }` : ''}`)
      .replace('#include <map_fragment>', leaf ? `#include <map_fragment>
        { float l = dot(diffuseColor.rgb, vec3(.34)); diffuseColor.rgb = vec3(mix(.72, 1.22, smoothstep(.02, .3, l))); }` : land ? `
        { vec4 m = texture2D(uLand, vW.xz / ${SIZE.toFixed(1)} + .5); vec3 g = grassTone(vW.xz) * .82;
          vec3 dirt = mix(vec3(.40,.25,.115), vec3(.54,.37,.185), vn(vW.xz * 1.6)); dirt *= .88 + .24 * vn(vW.xz * 7.);
          diffuseColor.rgb = mix(g, dirt, smoothstep(.12, .62, m.b + (vn(vW.xz * 3.) - .5) * .3)); }` : '#include <map_fragment>')
      .replace('#include <normal_fragment_begin>', leaf || up ? flat1 : '#include <normal_fragment_begin>')
      .replace('#include <opaque_fragment>', `
        ${rim ? `{ float r = pow(1. - max(dot(normalize(vViewPosition), normal), 0.), 3.); outgoingLight += uRim * r * ${rim.toFixed(2)}; }` : ''}
        #include <opaque_fragment>
        { vec3 v = normalize(vW - cameraPosition); float d = distance(vW.xz, uMe.xz);
          float f = smoothstep(uF.x, uF.y, d + (vn(vW.xz * .12 + uT * .25) - .5) * uF.x * .7);
          f = max(f, uMist * exp(-max(vW.y - uMe.y, 0.) * .55) * smoothstep(5., 26., d) * (.55 + .6 * vn(vW.xz * .09 - uT * .12)));
          f *= 1. - uLamp * .82 * (1. - smoothstep(5., 13., length(vW.xz)));
          vec3 fc = mix(uFog, uGlow, pow(max(dot(v, uSun), 0.), 5.) * .65);
          gl_FragColor.rgb = mix(gl_FragColor.rgb, fc, clamp(f, 0., 1.)); }`);
  };
  mat.customProgramCacheKey = () => 'w' + [wind, leaf, hole, rim, land, up, key];
  return mat;
}

const ramp = (() => {
  const t = new THREE.DataTexture(new Uint8Array([118, 118, 128, 225, 255, 255]), 6, 1, THREE.RedFormat);
  t.minFilter = t.magFilter = THREE.LinearFilter; t.needsUpdate = true; return t;
})();
export const toon = (o, w = {}) => world(new THREE.MeshToonMaterial({ gradientMap: ramp, ...o }), { rim: 0.35, ...w });

// ---------- 草：一块跟着镜头走的草皮，位置按世界坐标取模，走动时不会跳 ----------
export function makeGrass(count) {
  const blades = 4, pos = [], idx = [], side = [];
  for (let b = 0; b < blades; b++) {
    const a = b / blades * 6.283 + 0.4, ox = Math.cos(a * 2.3) * 0.13, oz = Math.sin(a * 1.7) * 0.13, o = pos.length / 3;
    for (const [s, h] of [[-1, 0], [1, 0], [-0.8, 0.5], [0.8, 0.5], [0, 1]]) { pos.push(ox, h, oz); side.push(Math.cos(a) * s, Math.sin(a) * s, 0.75 + 0.25 * Math.sin(b * 2.1), a); }
    idx.push(o, o + 1, o + 2, o + 1, o + 3, o + 2, o + 2, o + 3, o + 4);
  }
  const g = new THREE.InstancedBufferGeometry(), at = new Float32Array(count * 4);
  for (let i = 0; i < at.length; i++) at[i] = Math.random();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('normal', new THREE.Float32BufferAttribute(pos.map((_, i) => i % 3 === 1 ? 1 : 0), 3));
  g.setAttribute('aS', new THREE.Float32BufferAttribute(side, 4));
  g.setAttribute('aI', new THREE.InstancedBufferAttribute(at, 4));
  g.setIndex(idx); g.instanceCount = count;
  const mat = world(new THREE.MeshLambertMaterial({ side: THREE.DoubleSide }), { up: true, key: 'grass' }), prev = mat.onBeforeCompile;
  const own = { uMid: { value: new THREE.Vector2() }, uSpan: { value: 44 } };
  mat.onBeforeCompile = s => {
    prev(s); Object.assign(s.uniforms, own);
    s.vertexShader = s.vertexShader.replace('#include <common>', `#include <common>
      attribute vec4 aS, aI; uniform vec2 uMid; uniform float uSpan; uniform vec3 uMe; uniform sampler2D uLand; varying vec3 vG; varying float vTip; ${NOISE}${GROUND}`)
      .replace('#include <begin_vertex>', `
        vec2 c = (fract(aI.xy - uMid / uSpan) - .5) * uSpan + uMid;
        vec4 m = texture2D(uLand, c / ${SIZE.toFixed(1)} + .5);
        float e = 1. - smoothstep(.36, .5, max(abs(c.x - uMid.x), abs(c.y - uMid.y)) / uSpan);
        float tall = (.2 + .24 * aI.z + .3 * smoothstep(.5, .9, vn(c * .16))) * e * smoothstep(.15, .8, m.g + aI.w * .25 - .12);
        float a = aI.w * 6.283; mat2 R = mat2(cos(a), -sin(a), sin(a), cos(a));
        float y = position.y;
        vec2 off = R * (position.xz * 1.5 + aS.xy * .03 * (1. - y * .5) * (1. + e));
        vec2 lean = R * vec2(cos(aS.w + 1.57), sin(aS.w + 1.57)) * .22;
        float gust = vn(c * .13 - vec2(uT * .9, uT * .5)); lean += vec2(.55, .3) * (gust - .25) * uWind + .05 * sin(uT * 4. + aI.z * 20.);
        vec2 away = c - uMe.xz; float push = 1. - smoothstep(.15, .95, length(away)); lean += normalize(away + .001) * push * 1.1; tall *= 1. - push * .35;
        vec3 transformed = vec3(c.x + off.x + lean.x * y * y * tall * 1.3, m.r + y * tall * aS.z - .02, c.y + off.y + lean.y * y * y * tall * 1.3);
        vTip = y; vG = grassTone(c) * (.92 + .22 * aI.z) * (1. + .35 * (gust - .3) * y);`);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vG; varying float vTip;')
      .replace('#include <color_fragment>', 'diffuseColor.rgb = vG * mix(.74, 1.75, vTip) + vec3(.05,.045,0.) * vTip * vTip;');
  };
  const m = new THREE.Mesh(g, mat); m.frustumCulled = false; m.receiveShadow = true; m.userData.own = own; return m;
}

// ---------- 天空：渐变 + 卡通云 + 太阳/月亮 + 星星 ----------
export function makeSky() {
  const u = { uTop: { value: new THREE.Color() }, uLow: U.uFog, uGlow: U.uGlow, uSun: U.uSun, uT: U.uT, uCloud: { value: new THREE.Color() }, uShade: { value: new THREE.Color() }, uCover: { value: 0.5 }, uStar: { value: 0 } };
  const m = new THREE.Mesh(new THREE.SphereGeometry(300, 24, 16), new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, uniforms: u,
    vertexShader: 'varying vec3 vD; void main(){ vD = position; vec4 p = projectionMatrix * mat4(mat3(modelViewMatrix)) * vec4(position, 1.); gl_Position = p.xyww; }',
    fragmentShader: `varying vec3 vD; uniform vec3 uTop, uLow, uGlow, uSun, uCloud, uShade; uniform float uT, uCover, uStar; ${NOISE}
      float fbm(vec2 p){ float a = .5, s = 0.; for (int i = 0; i < 4; i++) { s += a * vn(p); p = p * 2.07 + 3.1; a *= .5; } return s; }
      void main(){ vec3 d = normalize(vD); float y = max(d.y, 0.);
        vec3 c = mix(uLow, uTop, pow(smoothstep(0., .55, y), .75)); float s = max(dot(d, uSun), 0.);
        c = mix(c, uGlow, pow(s, 5.) * .65 * (1. - y * .6)); c += uGlow * (smoothstep(.9992, .9996, s) * 2. + pow(s, 300.) * .6);
        vec2 q = d.xz / (y + .16) * 1.15 + uT * vec2(.006, .003); float n = fbm(q), k = smoothstep(uCover, uCover + .09, n) * smoothstep(.02, .16, y);
        float lit = smoothstep(-.04, .12, n - fbm(q + uSun.xz * .22)); c = mix(c, mix(uShade, uCloud, lit), k * .94);
        vec2 g = d.xz / (y + .3) * 60.; float r = h21(floor(g)); c += uStar * (1. - k) * step(.985, r) * smoothstep(.45, .0, length(fract(g) - .5)) * (.6 + .4 * sin(uT * 2. + r * 90.)) * smoothstep(.05, .3, y);
        gl_FragColor = vec4(c, 1.);
        #include <colorspace_fragment>
      }` }));
  m.frustumCulled = false; m.renderOrder = -10; return m;
}
