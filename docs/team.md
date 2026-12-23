# 分工约定

一个主控，五位专员，同时改一个游戏。主控接花凉的需求、拆成任务、看图把关；专员各管一块，各开各的分支和拉取请求。

## 谁管什么

| 专员 | 管的文件 | 典型任务 |
|---|---|---|
| 美术 | `assets/models`、`assets/paint`、`assets/sounds`、`assets/icons.png`，`scripts/art`、`scripts/shaders`，`tools/art`、`tools/bake_models.gd`、`tools/render_*.gd`、`tools/make_sounds.py`、`tools/icon_order.txt`，`tests/test_art.gd` | 建模、贴图、材质、人物动作、特效、图标、音效 |
| 界面 | `scenes/ui`、`scripts/ui`、`scripts/panels`，`assets/fonts`，`docs/ui.md`，`tests/test_ui.gd` | HUD、弹窗、背包、改造、地图和成长等整屏页面、触摸、字体 |
| 地图 | `scripts/world`，`tests/test_world.gd` | 大地图、每格摆什么、马路、地貌、天光、能拆的东西 |
| 玩法 | `scripts/core`、`scripts/game`，`scenes/main.tscn`，其余 `tests/` | 战斗、造车、开车、修车铺、解锁树、工坊、任务、难度、存档 |
| 策划 | `docs/design` 和 GDD | 方案、数值表、任务文案，不改代码 |
| 主控 | `CLAUDE.md`、`README.md`、`docs/team.md`、`tools/dev`、`.github`，`project.godot`、`export_presets.cfg` | 拆任务、定先后、验收、排合并顺序、定版本号 |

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
4. 出安装包由玩法专员做：版本号由主控定，`export_presets.cfg` 的 `version/code` 加一。

### 几个只能一人动的文件

- `assets/icons.png` 是一整张图，两边都重画就会冲突。冲突时随便留一份，合完重跑 `tools/render_icons.gd`，它会连 `tools/icon_order.txt` 一起更新。
- 存档里的编号只增不改。旧存档接不上时，才由玩法把 `core/save_file.gd` 的 `VERSION` 加一。
- 移动 `.gd` 文件要连同 `.gd.uid` 一起移。
