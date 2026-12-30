# 公路求生

安卓手机上的 3D 末世求生游戏：开着自己改造的车去捡垃圾，车上的工坊把垃圾分解、加工，越做越大。用 Godot 4.8 开发。

设计以[精简 GDD](https://claude.ai/artifact/AV1qtw2jccUqzS1a4TSHRb) 为准。

## 现在能玩什么

1.9.0，从两手空空到结局可以完整玩一遍：

- **从零开始**：开局没有车、没有炮台、没有武器，在家里醒来，只有一台收音机还响着，车棚里悬着一辆蓝色虚影的车。拆椅子，捡树枝石头，砍树，敲矿石，一点点攒。
- **拼出第一辆车**：车架、发动机、电瓶、四个轮子、方向盘、座椅、油箱，七样东西都有明确的线索。装上一样，虚影就变实一样，装齐了是一辆没有壳的骨架车；开着它离开城市，在山林里盖上铁皮，才是能进去住的小屋。
- **成长**：右上角的解锁树分车、工具、工坊、武器和防御、生存五条线，从徒手、铁器、机械到电力四个时代。每个节点能分很多次投料，点亮当场生效；面包车、消防车和电弧塔还要先在外面找到图纸。
- **人和车各升各的级**：人物 12 级，拆东西、打丧尸、走新地方、做任务都涨经验，等级决定能造哪些武器和防具；车辆 7 级，投材料就升，从骨架车、铁皮小屋、加固小屋、面包车、双层面包车、消防车到移动堡垒，越往上越大、越硬，车载武器和配件也跟着解锁。
- **车后面能挂车厢**：先是拉货的小拖斗，再是能走进去住人的车厢，最多两节，沿着车走过的路跟着拐弯，随时能卸下。
- **边砍边得**：砍树、敲石头、拆废车，掰下来的东西每一下就进背包，放倒时给剩下的；砍到一半走开或者读档，回来接着砍，不会多给也不会少给。
- **越往后越快**：斧头砍树，镐子敲矿，撬棍和扳手拆铁家伙，工具要拿在手上才用得了。徒手只能捡，铁的比石头的快近两倍、多得一半，电锯眨眼放倒一棵，最后有无人机自己去捡。树和石头三天长回来，屋里的东西六天。
- **整块的开放世界**：1.2 公里见方，没有分区，没有读条。小镇、农场、工地、公路加油站、黑松山林和研究所都在同一张地图上，走过的地方才会在地图上亮起来。顶上的指南针标着家、车、任务和自己打的标记。
- **沿路自动巡航**：在地图上点一处，车顺着马路自己开过去，人在车里走动、做饭、管工坊，随时能接过方向盘或者叫停。停在哪里都能下车、扎营。
- **黑夜慢慢变难**：头两夜没有尸潮，封上家门就能睡到天亮；骨架车的发动机声引来第一小波；住进小屋以后每守一夜就多来几只。没有倒计时和预告，要靠听和看：虫子忽然不叫了，远处有嚎叫，黑暗里亮起眼睛，声音在哪边，丧尸就从哪边来。第 5 到 8 夜各有各的来法：两头夹、吐酸的先堵炮台、全是大个子、防暴尸压阵；车不到 6 级时第 8 夜来得少些，也没有防暴尸。守到一半退出，没打完的那几只还在。没守住的话，天亮后会说是谁砸的车、最缺的一两样是什么。
- **昏倒不清零**：背着的东西掉在倒下的地方，地图上有标记，走回去能捡。守最后一夜例外：人倒下、车烂了或者离开研究所，合成机就停，要再守一夜。
- **感染不会一开局就逼你**：住进小屋以前最多涨到 90，急救包能压下去 15；做得了血清以后涨满才要在血清和变丧尸之间选。
- **什么都能拆**：按住攻击键就能拆身边的东西，有丧尸扑过来会先打丧尸。整张地图七千八百多件，能拆成 9 种材料和 49 种部件。
- **装备一页管**：19 种武器、7 件防具按人物等级解锁，全在“装备”页里照配方做，能用晶体强化，枪还能装到炮台上。随机合成暂时收起来了。
- **车载炮台和营地**：机枪塔、霰弹炮、喷火塔、榴弹炮、电弧塔，自动开火，也能自己上去瞄准；护栏、地刺、高台、炮架和篝火一键展开。
- **车就是家**：六十多种家具、机器和摆设随意摆放，最高盖到三层。家布置得越温馨，在床上睡醒第二天手越快、血越厚。
- **工坊**：分解机、熔炉、车床、电子台、弹药机、炼油炉、制药台，关掉游戏时也在生产（离线最多算 4 小时）。
- **六个首领**：五个守在各自的地盘上，先后随意，各有破绽。平时皮厚打不进，躲开它的招、引它撞上东西，露出破绽的几秒（血条闪亮黄）才疼，枪打破绽尤其疼；越残连招越长。血量不跟人物等级涨，武器越好越轻松，但打倒过两个以后，剩下的更经打。打倒了掉特殊晶体、武器图纸和一份血样，五份血样凑齐才能启动合成机；零号在最后一夜压轴。
- **跳跃**：能跳过地上的酸水和火，也能翻过篱笆、栅栏这些腰高以下的东西；翻不过墙和营地护栏。
- **山能爬，房子能进**：九座大山都能走到山顶；全图九十多栋房子，七成能进去搜。车能开上缓坡，太陡就慢慢停下，大山只能走上去。
- **十种丧尸、人物六项属性、感染和变成丧尸、能上车的机械师阿灿**，以及收集样本和草药、切开隧道、把冷却机和大发电机拉回研究所、守一整夜的主线。
- **自动存档**：1.0.0 换了整套玩法，以前版本的存档不能接着玩。

步行和开车是第三人称，在车内是第一人称。改造界面里的“测试加料”会装满材料，只出现在试玩包里，左上角的帧率也是。

## 在电脑上运行

1. 从 [Godot 官网](https://godotengine.org/download/windows/) 下载 4.8 标准版（不要选 .NET 版），解压后双击运行，不需要安装。
2. 点“导入”，选中本仓库里的 `project.godot`。
3. 按 F5 开始。

| 操作 | 手机 | 电脑 |
|---|---|---|
| 移动、打方向 | 左半屏拖动 | WASD |
| 油门、刹车倒车 | 按住右下角踏板 | W、S |
| 转视角 | 右半屏拖动 | 在右半边按住鼠标左键拖动 |
| 按钮 | 点按 | 鼠标左键 |
| 换武器和工具、用药、吃东西、摆东西 | 点底部的快捷格；在背包里把东西拖进格子 | 鼠标左键 |
| 手电 | 快捷格左边的“手电” | 鼠标左键 |
| 摆家具 | 点一下底部的格子，或者把它往上拖进画面 | 鼠标左键 |
| 焊部件 | 从左边按住拖进画面 | 鼠标左键拖动 |
| 调按键大小、位置和转视角快慢 | 标题页的“调按键”，或背包、装备、成长、地图右上角的“按键” | 鼠标左键 |
| 改造时转视角、缩放 | 拖空白处、两指张合 | 拖空白处 |

## 目录

几个人同时改时谁管哪一块、怎么验收和合并，见 [docs/team.md](docs/team.md)。

| 位置 | 内容 |
|---|---|
| `scenes/main.tscn` | 主场景 |
| `scripts/core/catalog.gd` | 车身、车体升级、挂件、家具的清单和造价，**调改造数值改这里** |
| `scripts/core/factory.gd` | 工坊：机器、配方、产量、等级和订单，**调经营节奏改这里** |
| `scripts/world/props.gd` | 能拆的东西和拆出来的材料、部件 |
| `scripts/core/components.gd` | 部件的外形和属性 |
| `scripts/core/weapon.gd` | 部件能变成哪些武器，品质、词条和强化的数值 |
| `scripts/core/hero.gd` | 晶体和人物属性，**调成长快慢改这里** |
| `scripts/core/day_clock.gd` | 一天多长，几点天黑 |
| `scripts/core/car_build.gd`、`placement.gd` | 车的改造和车内摆放的规则 |
| `scripts/game/camp.gd`、`gunner.gd` | 车外营地的展开、挡路和挨打；自己操作炮台 |
| `scripts/core/foes.gd` | 丧尸的数值、本事、掉的晶体和每波的组成，**调难度改这里** |
| `scripts/core/tech.gd` | 解锁树、第一辆车的部件和工具的快慢，**调成长节奏改这里** |
| `scripts/core/quests.gd` | 主线的每一步 |
| `scripts/world/world_map.gd` | 整张地图：哪一格是什么地方，马路怎么走，任务地点在哪 |
| `scripts/world/zone_plan.gd` | 每一格里摆些什么 |
| `scripts/world/city_plan.gd`、`wild_plan.gd` | 城区，还有湖边、隧道、放升级大件的院子这些要一处处摆的地方 |
| `scripts/world/lairs.gd` | 首领的地盘和痕迹：空地、骨头、爪印、烧过的车 |
| `scripts/world/sights.gd` | 城外路边能停车搜刮的小景点：摆在哪、长什么样、放几样东西 |
| `scripts/world/lands.gd` | 十一种地形各自的颜色、树、土坡和丧尸 |
| `scripts/world/water.gd`、`backdrop.gd` | 湖和江；天边的群山、城市天际线和烟 |
| `scripts/core/` 其余 | 纯规则：流程、拼装、存档，不碰画面 |
| `scripts/world/world.gd` | 边走边把附近的格子摆出来，走远了收掉 |
| `scripts/game/shop.gd` | 开局的家：工作台、床、门、料堆 |
| `scripts/core/garage.gd`、`gear.gd` | 车辆升级和车厢；人物等级、武器配方和防具，**调等级和花费改这里和 `catalog.gd`** |
| `scripts/game/wagons.gd`、`scripts/core/trail.gd` | 车厢沿着车走过的路跟着走 |
| `scripts/game/dread.gd` | 夜里的动静：虫鸣、嚎叫、眼睛、脚步，砸车时车晃灯闪，车快烂时冒烟掉火星，炮台哑火时冒烟垂头 |
| `scripts/core/bosses.gd`、`scripts/game/boss.gd` | 首领的数值和掉落；首领的招式和破绽，**调首领难度改前一个** |
| `scripts/panels/` | 背包、改造、工坊、地图、成长这些整屏页面，还有触摸 |
| `scripts/game/driver.gd` | 开车的手感、碰撞和沿路自动巡航 |
| `scripts/art/part_models.gd` | 家具、摆设和车外挂件的外形 |
| `scripts/art/weapon_models.gd` | 每种武器的外形 |
| `scenes/ui/`、`scripts/ui/` | 手机界面，不碰 3D，说明见 [docs/ui.md](docs/ui.md) |
| `scripts/panels/hud.gd`、`hud_feed.gd`、`build_panel.gd` | 把游戏状态翻译给界面，把按钮翻译给游戏 |
| `scripts/game/` 其余 | 画面、操作和战斗 |
| `tools/art/icons.sh` | 用 Blender 精细渲染物品图标，加了新部件或新家具后要运行，只画新加的；图标专用的模型在 `tools/art/icon_details.py` |
| `tools/map/paint.sh` | 照着真地图画地图页的底图 `assets/ui/map.webp`，改了地形、马路、水或者房子位置后要运行 |
| `assets/models/`、`tools/art/` | 雕好的模型和生成它们的 Blender 脚本，改完用 `tools/bake_models.gd` 转成游戏格式 |
| `tools/art/tools.py` | 斧头、镐子等手里的工具，和石头矿、铁矿这些矿点（完整、裂开、碎块） |
| `tools/art/blood.py` | 六个首领的血样、合成机旁的试管架，摆法在 `scripts/art/blood.gd` |
| `assets/people/`、`tools/art/people.py`、`crowd.py`、`moves.py`、`undead.py` | 带骨骼的人物、贴图和动作，用 `tools/bake_people.gd` 转 |
| `scripts/shaders/` | 低多边形材质、草、树叶、地面、天空、天气、车灯和预览的着色器 |
| `tools/render_far_trees.gd` | 重新渲染远处的树片，改了树以后要运行 |
| `tools/make_sounds.py` | 重新合成音效 |
| `scripts/art/` | 模型、图标、特效和声音 |
| `tools/dev/` | 一键安装、验收和截图 |
| `tests/` | 自动测试 |

## 自动测试

在 Linux 上 `tools/dev/check.sh` 会装好 Godot 并同时跑快的几组。手动跑：

```
godot --headless --path . --import
godot --headless --fixed-fps 30 --path . --script res://tests/run_tests.gd
```

结尾加 `-- rules`、`-- world`、`-- art`、`-- ui`、`-- touch`、`-- tow`、`-- story`、`-- late`、`-- end`、`-- boss`、`-- climb` 或 `-- slope` 只跑一组，几组可以同时运行：

- `rules` 只测规则和清单。
- `world` 测整张地图走得通、马路都连着；`art` 测外形齐全、图标没过期、模型没超面数。
- `ui` 单独测 `scenes/ui/`：模式切换、多指、空白处不挡 3D、遮挡面积、弹窗、缺字。
- `touch` 用模拟手指把每个界面点一遍。
- `tow` 测车厢：拐弯、倒车、自动行驶、卸下再挂、住进去、过夜。
- `story` 让机器人从家里醒来玩到开着小屋守住第一波尸潮，`late` 从住进小屋玩到换面包车，`end` 从隧道玩到结局（环境变量 `STORY_SEED` 换一局），并打印每一步花的时间和受的伤，调难度时看它。
- `boss` 让一个会躲的和一个硬拼的机器人各打一遍五个首领，打印打了多久、挨了几下（环境变量 `BOSS` 只打一个）。

## 素材许可

模型由 `tools/art` 的脚本生成，人物的走、跑、攻击等动作取自 [KayKit 角色包](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0)（Kay Lousberg，CC0），丧尸的站、慢走和挨打取自 [Quaternius](https://quaternius.com) 的 Universal Animation Library（CC0），图标由模型渲染，音效一部分由脚本合成，夜里的嚎叫、狗叫、虫鸣、脚步和砸铁皮是 CC0 录音，来源见 `assets/sounds/SOURCES.md`。树、灌木和石头由 `tools/bake_plants.gd` 现捏，蕨和野草改自 [Quaternius](https://quaternius.com) 的 Stylized Nature（CC0），噪声贴图和地面、岩石、树皮、木板的材质（`tools/art/surfaces.py`）用 [Poly Haven](https://polyhaven.com) 的贴图（CC0）处理而来。主角的衣服改自 [Quaternius](https://quaternius.com) 的 Modular Character Outfits - Fantasy（CC0），脸和头发改自 VRoid 官方样例 Sakurada Fumiriya（CC0），动作取自 Universal Animation Library 1 和 2（CC0），重做见 `tools/art/hero/build.sh`。丧尸和队友用同一套衣服，身体和头发改自 Quaternius 的 Universal Base Characters（CC0），阿灿和林婶的脸改自 VRoid 官方样例 HairSample_Male 和 Victoria Rubin（CC0），重做见 `tools/art/hero/crew.sh`。中文字体裁剪自 Noto Sans CJK SC，数字和拉丁字母用 Barlow Condensed，两者都是 SIL OFL 1.1，许可见 `assets/fonts/OFL.txt`。界面的实心图标来自 [game-icons.net](https://game-icons.net)（CC BY 3.0，作者名单见 `assets/ui/LICENSE-game-icons.txt`），线条图标来自 [Lucide](https://lucide.dev)，许可见 `assets/LICENSE-lucide.txt`。
