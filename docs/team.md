# 分工约定

一个主控，五位专员，同时改一个游戏。主控接花凉的需求、拆成任务、看图把关；专员各管一块，各开各的分支和拉取请求。

## 谁管什么

| 专员 | 管的文件 | 典型任务 |
|---|---|---|
| 美术 | `assets/models`、`assets/people`、`assets/paint`、`assets/sounds`、`assets/icons.png`，`scripts/art`、`scripts/shaders`，`tools/art`、`tools/bake_models.gd`、`tools/bake_people.gd`、`tools/bake_plants.gd`、`tools/render_*.gd`、`tools/make_sounds.py`、`tools/icon_order.txt`，`tests/test_art.gd` | 建模、贴图、材质、人物动作、特效、图标、音效 |
| 界面 | `scenes/ui`、`scripts/ui`、`scripts/panels`，`assets/fonts`，`docs/ui.md`，`tests/test_ui.gd` | HUD、弹窗、背包、改造、地图和成长等整屏页面、触摸、字体 |
| 地图 | `scripts/world`，`tests/test_world.gd` | 大地图、每格摆什么、马路、地貌、天光、能拆的东西 |
| 玩法 | `scripts/core`、`scripts/game`，`scenes/main.tscn`，其余 `tests/` | 战斗、造车、开车、修车铺、解锁树、工坊、任务、难度、存档 |
| 策划 | `docs/design` 和 GDD | 方案、数值表、任务文案，不改代码 |
| 主控 | `CLAUDE.md`、`README.md`、`docs/team.md`、`tools/dev`、`.claude`、`.github`，`project.godot`、`export_presets.cfg` | 拆任务、定先后、验收、排合并顺序、定版本号 |

容易弄混的几处：

- **解锁树和从零开局归玩法**（`core/tech.gd`、`game/shop.gd`）。它们和造价、难度是同一本账。成长页的样子（`panels/tech_panel.gd`）归界面。
- **能拆的东西归地图**（`world/props.gd`），外形和拆出什么写在同一张表里。要调掉落的多少，由玩法提给地图，或按“借改”处理。
- **家具、武器、挂件分两半**：名字和造价在 `core/catalog.gd`、`core/weapon.gd`，归玩法；外形在 `art/part_models.gd`、`art/weapon_models.gd`，归美术。
- **玩家的车在 `game/car.gd`，归玩法**，车头、车轮这些模型归美术。美术要改车的样子，由主控指定这一段时间谁动这个文件。
- **HUD 上什么时候出现什么**在 `panels/hud_feed.gd`，归界面。它读 `main.gd`，不改游戏状态。

## 专员怎么干活

1. 从最新的 `main` 开始：

   ```
   git fetch origin main
   git checkout -B <自己的分支> origin/main
   tools/dev/setup.sh
   ```

   `checkout -B` 会丢掉分支上没合并的提交。先看 `git log origin/main..HEAD`，有内容就先问主控。
2. 只改自己管的文件。
3. 验收，见下面。
4. 开拉取请求，目标是 `main`，一个请求只做一件事。正文写清：改了什么、动了谁的文件和原因、验收结果；看得见的改动附上前后截图。
5. 合并以前 `main` 有了新提交，就 `git merge origin/main`，再验收一次。不要变基，也不要强推。

**借改**：非动别人的文件不可，且只有二十行以内，可以直接改，在拉取请求里点名。再多就告诉主控，由主控派给管那块的专员。

**一件事要几位专员配合**时，按“策划 → 美术 → 玩法或地图 → 界面”的先后合并。先合外形再合清单，因为清单里有、外形没有的东西，测试不让过。互相等的时候，先用现成的模型或图标顶上。

## 专员的 skill

`.claude/skills` 里装了 17 个从 GitHub 挑来的 skill，拉到 `main` 就能用。开工时先打开自己那一行里和任务对得上的，不用全读。可用列表里看不到它们，就直接读 `.claude/skills/<名字>/SKILL.md`。来源、星数和许可证见 [.claude/skills/README.md](../.claude/skills/README.md)。

| 专员 | skill | 用来做什么 |
|---|---|---|
| 美术 | `blender-core`、`blender-hardsurface-modeling`、`blender-asset-qa` | 用 bpy 建车和道具；倒角和拼接；查重叠面、悬空零件、翻面，拍多角度检查图 |
| 美术 | `game-visuals`、`godot-shaders`、`create-game-assets` | 把“想要的感觉”变成光照和特效；写着色器；一批素材保持同一种画风 |
| 界面 | `game-ui-design`、`game-ui-ux`、`godot-ui-control` | 先看同类游戏的截图再定布局，每样装饰都要有用处；HUD 层级、触摸热区、安全区、对比度；Godot 的容器和主题 |
| 地图 | `level-design`、`procedural-gen`、`godot-3d-essentials`、`performance-optimization` | 地标、引导和松紧节奏；按种子撒东西、查连通；天光和环境；查掉帧 |
| 玩法 | `survival-crafting`、`game-feel`、`godot-gdscript`、`performance-optimization` | 采集、制作、升级的循环；命中和拾取的手感；GDScript 写法；查掉帧 |
| 策划 | `game-docs`、`survival-crafting`、`level-design` | 方案怎么写、数值只放一处；生存制作类的设计要点；关卡节奏 |

没有找到又热门又合适的数值平衡 skill，策划的数值表还是照 `docs/design` 的要求写，用试玩机器人的结果核对。

**和本项目的约定冲突时，听本项目的。** 会碰到的几处：

- 画风已经定了：低多边形废土（花凉 2026-12-25 定，地面颜色在 `tools/art/palette.py`，光影在 `scripts/art/moods.gd`）、蓝图加路牌黄的界面（见 docs/ui.md 的“样式”）。skill 里“先定方向、换配色、换字体”的步骤跳过。
- 按钮用自写的多指按钮，不用 Godot 的 `Button` 和 `VirtualJoystick`。游戏没有手柄，焦点导航那几节跳过。
- `game-ui-design` 里的 Paper 画稿和 DESIGN.md 都不用：样稿直接用游戏截图，界面规范只有 docs/ui.md 一份。别的游戏的截图只学布局，不搬图案、图标和商标，也不放进仓库。
- 渲染器是 Mobile：没有 SSAO、SSR、SDFGI 和体积雾。
- 模型由 `tools/art` 的脚本生成，没有 UV；人物例外，带骨骼、UV 和一套贴图，单个不超过 4500 个三角面。skill 里的面数、材质数和 UV 要求不算数。
- 策划一个系统一个文件，放在 `docs/design`，不建 `features/` 目录，也不搬动 GDD。
- 验收以 `tools/dev/check.sh` 为准，skill 自带的检查只作参考。

### 检查模型

云端没有 Blender 程序，`tools/dev/blender` 用 bpy 模块顶替它，skill 里的命令因此能直接跑，还可以直接打开 `.glb`。第一次用先装：

```
pip install bpy
apt-get update && apt-get install -y libegl1 mesa-vulkan-drivers   # 只有拍图要用
```

```
python3 tools/art/vehicles.py /tmp/models      # 先建好这个目录
python3 tools/art/rigs.py /tmp/models          # 拖斗、车厢、大件，后面可以加名字只做几个
export BLENDER_EXE="$PWD/tools/dev/blender"
RUN=.claude/skills/blender-core/scripts/run_in_blender.py
python3 $RUN --blend /tmp/models/sedan.glb --tool qa_check -- --profile game --no-uv
python3 $RUN --blend /tmp/models/sedan.glb --tool review_shots -- --mode wire --out /tmp/models/sedan.png
```

skill 文里写的 `python skills/…` 都换成 `.claude/skills/…`。

## 验收

| 专员 | 命令 | 还要看 |
|---|---|---|
| 美术 | `tools/dev/check.sh 美术` | `tools/dev/shots.sh` 前后各拍一组。单个模型不超过 4500 个三角面；同一画面的绘制次数和三角面不比改前多一成以上 |
| 界面 | `tools/dev/check.sh 界面` | 截图 `town drive cabin build bag map tree`。画面至少七成不遮挡 |
| 地图 | `tools/dev/check.sh 地图` | 截图 `shop town forest dusk night map`，绘制次数的要求同美术 |
| 玩法 | `tools/dev/check.sh 玩法` | 改了难度，用三个不同的 `STORY_SEED` 各跑一遍 |
| 策划 | 主控通读 | 每个关键系统写一条“最容易烂尾的坑” |

`check.sh` 会先列出动了哪些不归自己的文件，只提醒，不算失败。每个拉取请求在 GitHub 上还会自动跑快的几组。

截图每次都在同样的地点和时间拍，打印的绘制次数和三角面可以直接前后比。云端用软件渲染，图上的 fps 不算数，帧率以手机为准。

## 怎么合到一起

1. 专员的拉取请求验收通过，主控看过截图和改动，排好先后。
2. 花凉同意后合并进 `main`。用“合并提交”，**不要压缩合并**：压缩后各分支认不出自己已经合并过的提交，下次会冲突。
3. 一批都合完，在 `main` 上跑一遍 `tools/dev/check.sh 玩法`。
4. 出安装包由玩法专员做：版本号由主控定，`export_presets.cfg` 的 `version/code` 加一，然后跑 `tools/dev/apk.sh`。它打的是发布版，会自己核对签名；fps 和“测试加料”靠里面的 `playtest` 标记保留，正式上架时去掉。

### 几个只能一人动的文件

- `assets/icons.png` 是一整张图，两边都重画就会冲突。冲突时随便留一份，合完重跑 `tools/art/icons.sh`，它会连 `tools/icon_order.txt` 一起更新。
- 存档里的编号只增不改。旧存档接不上时，才由玩法把 `core/save_file.gd` 的 `VERSION` 加一。
- 移动 `.gd` 文件要连同 `.gd.uid` 一起移。
