# 迷雾木屋（MVP 原型）

- `dist/miwu-muwu.html`：单文件版，浏览器直接打开，可离线。
- 本地开发：`npm i && npm run dev`，打开 http://localhost:8080
- 打包：`npm run build`；测试：`npm test`；平衡模拟：`node test/bot.mjs quick 1 1 4`（模式、熟练度、是否收留伙伴、局数）

| 文件 | 作用 |
| --- | --- |
| `src/config.js` | 全部数值：时长、成本、等级、狼、暴雨、伙伴、三选一 |
| `src/sim.js` | 纯玩法逻辑，不依赖 DOM 和 Three.js，移植小游戏平台时复用 |
| `src/view.js` | Three.js 场景、第三人称镜头、昼夜与迷雾、资源点实例化 |
| `src/terrain.js` / `materials.js` | 起伏地形；雾、风、草地、天空、水面和卡通着色 |
| `src/actors.js` / `cabin.js` | 人物、伙伴、雾狼、工具；三个等级的木屋 |
| `src/assets.js` | 读取 `assets/`；单文件版改读内嵌数据 |
| `src/ui.js` / `style.css` | HUD、制作台、弹窗 |
| `src/audio.js` | WebAudio 合成音效 |
| `src/main.js` | 主循环、触屏与键盘输入、存档 |

触屏：左半屏是移动摇杆，右半屏拖动转镜头，右下角大按钮交互/攻击（可长按）。

键盘：WASD 移动，空格 交互/攻击，H 回屋或开关门，E 吃，Q 喝，R 歇息，Esc 暂停。

## 假设（策划案留空或未写明，由我们先定）
- 标准一天 15 分钟：白天 5、黄昏 1、黑夜 9。快速试玩约 4 分钟一天，产出按比例放大。
- 工具与武器共用一条品阶线。青铜矿只在远处，需要石斧。
- 暴雨在第 3、6、9…天黄昏到黎明。撑过 7 夜算达成目标，之后可无尽继续。
- 夜里可以“歇息”快进，狼来了会惊醒。

## 画风与素材来源
明亮的卡通动漫风，参考《幻兽帕鲁》的观感，没有使用它的任何素材。下列素材在来源处都标为 CC0（可商用、可修改），经过裁剪、合并和压缩：

| 文件 | 来源 |
| --- | --- |
| `assets/nature.glb` | Quaternius「Stylized Nature MegaKit」，取自 github.com/tilakpatell/tilakverse-assets |
| `assets/anim.bin` | Quaternius「Universal Animation Library」1 和 2，来源同上，动作已改配到 VRoid 骨骼 |
| `assets/wolf.glb` | Quaternius「Ultimate Animated Animals」，取自 github.com/trebeljahr/quaternius-showcase |
| `assets/hero.glb`、`mate.glb` | VRoid 示例模型 HairSample_Male、Sakurada_Fumiriya，取自 github.com/madjin/vrm-samples，许可见 VRM 元数据 |

`vendor/` 是 Three.js（MIT）。木屋、背包、草帽、斧头、草地、天空和水面由代码生成。

## 未做（MVP 清单之外）
白银及以上品阶、木屋 Lv.4 到 5、暴风雪与炎热、第 2 名伙伴、忠诚与恐惧、局外成长、广告、小游戏平台打包。
