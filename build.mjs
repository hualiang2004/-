// 打包成单个 HTML：双击或发到手机即可离线运行。
import { build } from 'esbuild';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
const out = await build({ entryPoints: ['src/main.js'], bundle: true, minify: true, format: 'iife', target: 'es2021', write: false, legalComments: 'inline', alias: { three: './vendor/three.module.js', 'three/addons': './vendor/addons' } });
const js = out.outputFiles[0].text.replaceAll('</script', '<\\/script');
let html = readFileSync('index.html', 'utf8');
const assets = ['nature.glb', 'hero.glb', 'mate.glb', 'wolf.glb', 'anim.bin'].map(n => `<script type="text/plain" id="asset-${n.split('.')[0]}">${readFileSync('assets/' + n).toString('base64')}</script>\n`).join('');
const swap = (from, to) => { if (!html.includes(from)) throw new Error('index.html 里找不到：' + from); html = html.replace(from, () => to); };
swap('<link rel="stylesheet" href="./src/style.css">', `<style>\n${readFileSync('src/style.css', 'utf8')}</style>`);
swap('<script type="importmap">{"imports":{"three":"./vendor/three.module.js","three/addons/":"./vendor/addons/"}}</script>\n', '');
swap('<script type="module" src="./src/main.js"></script>', assets + `<script>${js}</script>`);
mkdirSync('dist', { recursive: true });
writeFileSync('dist/miwu-muwu.html', html);
console.log('dist/miwu-muwu.html', (html.length / 1024).toFixed(0) + ' KB');
