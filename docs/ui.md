# 手机界面

界面全部放在 `scenes/ui/` 和 `scripts/ui/`，不引用任何 3D 节点。游戏只做两件事：往 `UiData` 里写数值，接界面发出来的信号。

单独看效果：在 Godot 里打开 `scenes/ui/ui_demo.tscn`，按 F6 运行。左侧有测试按钮，电脑上也能用快捷键。

| 键 | 作用 | 键 | 作用 |
|---|---|---|---|
| F1、F2、F3 | 巡航、搜刮、建造 | F8 | 路障事件 |
| F4、F5、F6 | 扣油、扣耐久、扣血 | F9 | 酸雨事件 |
| F11 | 加用电，直到超载 | F10 | 背包和车载箱对倒 |
| | | F12 | 换车的等级 |

## 找参考

改界面以前先去 [Interface In Game](https://interfaceingame.com/) 看同类游戏的截图（花凉 2026-12-26 指定的参考网站），做法照 skill `game-ui-design`。

- 按画面找：[背包](https://interfaceingame.com/screenshots/?elements=inventory)、[地图](https://interfaceingame.com/screenshots/?elements=map)、[技能树](https://interfaceingame.com/screenshots/?elements=skill-tree)、[教学](https://interfaceingame.com/screenshots/?elements=tutorial)、[任务](https://interfaceingame.com/screenshots/?elements=quest)、[设置](https://interfaceingame.com/screenshots/?elements=settings)。网站没有“求生”和“手机”的分类，要按游戏名找。
- 只学布局和做法。截图、图标、商标归各家游戏所有，不放进游戏，也不放进仓库；网站禁止批量抓取。
- 这个网站会拦自动访问，云端的专员只读得到文字，看不到图，不要去绕验证。要看图就用 Steam 商店页的官方截图找同一款游戏，或者请花凉截几张发来。
- 记下学了谁的哪一处、为什么适合我们，写在拉取请求里，附上链接。

## 节点层级

```
GameUI                        game_ui.tscn，整套界面的入口
├─ UIStateManager             四种模式，决定谁显示、哪些操作允许
├─ SafeArea                   避开刘海、挖孔和圆角
│  ├─ CruiseHUD               cruise_hud.tscn
│  │  ├─ Top                  HudTop，三个 HUD 共用。左上：等级、血条、饱食、感染、主线、正在攒；右上：菜单、车的耐久和油、时钟
│  │  ├─ RoutePanel           顶部中央：路线进度、下一个地点和距离
│  │  ├─ Side                 右下：停车、车内管理
│  │  └─ Keys                 右下角：油门、刹车、车速
│  ├─ ExploreHUD              explore_hud.tscn
│  │  ├─ Stick                左下：虚拟摇杆
│  │  ├─ Top                  同上
│  │  ├─ Compass、Crosshair   顶部中央的方位条，准星
│  │  ├─ Prompt/Interact      人物右边的提示“拾取 [物品名]”，靠近才出现
│  │  ├─ Bar                  Hotbar，底部中央八个快捷格，左边手电，右边背包
│  │  └─ Keys                 右下角：攻击（画着手上的武器）、跳，站在炮台后面时是换炮台
│  └─ BuildHUD                build_hud.tscn
│     ├─ Top                  同上，进改造页时收起
│     ├─ StockPanel           左上：StockBoard，家的情况和九种材料；选中一件时标出缺哪几样
│     ├─ Middle/PowerPanel    顶部中央：用电，超载变红
│     ├─ TopActions           右上：完成、焊接部件
│     ├─ ManageBox            右下：站在车里时的入口按钮
│     ├─ Catalog              底部：分类标签和横向滚动的格子
│     ├─ Detail               右下：选中一件的说明，造价是 NeedGrid 一样一格
│     ├─ PlaceButtons         右下，和攻击键同一个位置：放下、转一下、收回
│     └─ Bar                  边走边摆时（siting）底部的快捷格
├─ Pages                      整屏的几页和标题画面，由 Hud 放进来
└─ Popups
   ├─ EventPopup              event_popup.tscn，标题、描述、1 到 3 个选择
   └─ InventoryTransferPopup  inventory_transfer_popup.tscn，背包和车载箱两列
```

## 快捷栏

花凉 2026-12-24 选的甲方案：武器、工具、药、吃的、等着摆的东西混着放，点哪格就用哪格。2026-12-25 工具也要拿在手上才能用，八格不够，改成两排各八格，一次露一排。

- 每格放着什么记在 `scripts/core/quick_bar.gd`，跟着存档走。武器记的是那把武器本身，拆掉别的武器不会错位；别的记编号，`tool:axe`、`supply:medkit`、`kit:home:bench`。工具升级不换格子，只换名字和图标。
- 新东西自己进空格：第一排是两把武器、斧头、镐子、撬棍、扳手、急救包、食物；多的武器、血清和等着摆的去第二排，纯装饰的不自动进。撬棍和扳手没做出来以前，那两格先借给等着摆的。玩家拿掉的不会自己回来。
- 武器和工具一碰就换；别的原地松手才算，手指划开就把它让出来，照左右半屏去走路或转视角（`UiTouchable.wants()`）。
- “拿在手上”的武器一定进快捷栏（`GameState.take_up()`）：先用第一排武器格的空格，再顶掉那里自己排进来的武器，被顶掉的挪去第二排。玩家亲手放的格子不动，全是亲手放的就请玩家点一格换。新武器没地方放时提示一次。
- 走路时和背包页各有一个 `Hotbar`，大小和位置一样，格子右边的箭头翻排。手上换到另一排的东西、该换的工具在另一排，都会自己翻过去；玩家自己翻的不会被拉回来。拖着东西在箭头上停一下也会翻。背包页里按住格子拎起来往下拖，或者选中以后点“放进快捷栏”；拖出去就是拿掉。
- 走近东西没拿对工具（`state.tool_for()`），浮动按钮变成“换斧头”，点一下就换，那一格同时闪黄。变成丧尸或者快要变时，血清那一格也这样闪。
- 屏幕窄时格子自己缩小，给右边的跳和攻击键让位。

## 3D 那边在哪里接

| 需求里的名字 | 信号 | 3D 要做的事 |
|---|---|---|
| `SwitchMode(newMode)` | 调用 `ui.state.switch_mode(mode)` | 流程变化时调用一次 |
| 镜头、控制器、输入权限 | `ui.state.mode_changed(previous, current)`、`permissions_changed(permissions)` | 换镜头，开关控制器；也可以随时问 `ui.state.can(...)` |
| `OnParkingClicked` | `ui.cruise.parking_pressed` | 停车，切到搜刮 |
| 车内管理 | `ui.cruise.cabin_pressed` | 切到车内镜头 |
| 加速、刹车 | `ui.cruise.pedal_changed(id, on)` | 改车速 |
| 摇杆 | `ui.explore.move_changed(direction)` | 移动人物，y 朝前 |
| 攻击 | `ui.explore.attack_changed(on)` | 出手 |
| 拾取、交互 | `ui.explore.interact_changed(on)` | 捡起准星对着的东西 |
| 快捷栏 | `ui.explore.bar.slot_pressed(index)`、`ui.build.slot_pressed(index)` | `hud.action_pressed` 发 `slot:第几格`，武器拿到手上，药和吃的用掉，能摆的开始摆 |
| 换炮台 | `ui.explore.swap_pressed` | 换下一座，只在操作炮台时出现 |
| 跳 | `ui.explore.jump_pressed` | `hud.action_pressed` 发一次 `jump`，操作炮台时收起来 |
| 技能键 | `ui.explore.skill_pressed` | `hud.action_pressed` 发 `skill:dash`、`skill:stomp`、`skill:brace`，暗着也会发，由规则那边说为什么不能用 |
| 手电 | `ui.explore.flashlight_toggled(on)` | 开关灯 |
| `OnFurnitureSelected` | `ui.build.furniture_selected(id)` | 生成半透明预览，然后调 `ui.build.show_placing(能不能放)` |
| 旋转、确认、收回、取消 | `rotate_pressed(degrees)`、`confirm_pressed`、`remove_pressed`、`cancel_pressed` | 转动、落地、收回背包、放弃预览 |
| 事件卡片 | `ui.event_popup.open(id, 标题, 描述, [[文字, 回调], …])` | 回调里写后果，也可以统一接 `choice_made(id, index)` |
| 背包对倒 | `transfer_requested(id, to_vehicle)`、`store_all_requested(category)` | 改库存，再调 `show_stock(...)` 刷新 |

反过来，3D 只写数据，界面自己刷新：

```gdscript
ui.data.fuel = 42.0
ui.data.hull = 80.0                    # 比刚才低，耐久条会抖一下变红
ui.explore.set_interact("拾取 罐头")   # 传空字符串就隐藏
```

在这个游戏里，`scripts/panels/hud.gd`、`hud_feed.gd` 和 `build_panel.gd` 就是中间的翻译：把 `GameState` 写进 `UiData`，把信号转成 `main.gd`、`build_mode.gd` 认识的动作。换掉 3D 部分时只改这三个文件。

## 整屏的几页

背包（含装备、属性）、成长、地图、工坊都继承 `scripts/panels/page.gd` 的 `Page`：底是后面的游戏画面虚化压暗（`page_back.gdshader`，白天夜里亮度都压在同一档，字才看得清）、顶上左边是等级、生命、饱食（被咬过才多写感染），正中一排页名，右边是叉，中间放内容。每一页左右都空 96（`PageFrame.SIDE`），分类是左上一排图标，说明在右边同一处。只有焊接要透出 3D，还是两边侧栏。规矩都一样：只画 `GameState` 里的数据，点了什么就发信号，由 `main.gd` 去改状态再刷新。

- 右边的说明卡是 `InfoCard`：标题、图、几行数字、要用的东西、最多六个按钮（躺平时四个以内排一行，再多排两行），整屏页都用它。
- 成长 `tech_panel.gd`：左上一排图标切车辆和工坊，右半排是只有字的小分类。工坊中间是 `LadderView`（一根轴、六角螺母、每一级的卡片），车辆中间是 `GarageView`（大图、能造什么、7 级车）。数据分别来自 `tech.gd`、`garage.gd`。`invest_pressed` 投料，编号是节点名、`Garage.CAR` 或 `Garage.WAGON`。
- 装备是 `BagPanel` 的一个分页（`open(state, BagPanel.Tab.GEAR, near_car)`，外面发 `gear`）：武器、防具、特殊图纸全在一起不分类，先是手上有的，再是会做的（能做的写黄色“可做”），最后是等级不到的（写着几级）。做、拿、穿、强化、装炮台、镶晶体、拆都在说明卡上，没做过的由 `gear_card.gd` 填。工具还在背包里。
- 随机合成收起来了（花凉 2026-12-30 要求），`forge_panel.gd` 和 `forge.gd` 留着没有入口。
- 顶上页名旁边的小菱形由 `Page.show_marks()` 统一亮：装备看 `BagPanel.gear_news()`，成长看 `TechPanel.has_news()`。
- 地图 `map_panel.gd`（排法照《旷野之息》的地图）：铺满整屏，一根手指拖、两根手指缩放，右下角三个圆键是回到自己、放大、缩小。底图 `assets/ui/map.webp` 是等高线地形，由 `tools/map/paint.sh` 照着真地图的高低、水、树和房子画出来，改了地形、马路、水或者房子位置要重画一遍。`map.gdshader` 按去过的格子露出来，坐标先推歪再查，所以边沿像海岸；没去过的是深蓝格线，只有路和山脊（`map_lines.webp`）。图上只写去过的地方的名字。点一下，说明和按钮浮在那个点旁边，没有框：`go_pressed` 让车沿路自动开过去，`pin_pressed` 只在方位条上标出来。左下角是现在的目标，接了活多一行。清掉以后住上自己人的营地也标出来（`_camps()`，图标和营地编号同名），有活等着人接时图标右上角多一个黄色小菱形；接下的活要去的地方是两只手握着，方位条上也是它。没清掉的营地不标。
- 背包 `bag_panel.gd`（排法照《旷野之息》）：一次只看一类，`PageGrid` 一页五列三行，左右滑或点箭头翻页，右边淡淡露出下一页，翻过这类最后一页就到下一类；顶上一排图标能直接跳。背着的大件是其中一类，一件占一格，空格子也画，格数就是 `bag_size()`，散木头、散石头攒满一堆才占一格。车里的储物箱是最后一类。快捷栏和格子一样宽，左右对齐；武器格右下角是伤害。右边站着人，左上三格是头、身体、手上，点了跳到装备页，脚边半透明的一条是说明（`InfoCard.lie_down()`，底板由背包页画在人后面）。装备页和属性页用同一套排法。
- 工坊 `factory_panel.gd` 和合成 `forge_panel.gd` 同一套排法：左上 `Page._kind_row()` 一排分类，中间 `PageGrid`，最底下和背包快捷栏同一处是仓库材料，或者炉子八格加合成键。工坊分机器、订单、后备箱，正在干活的机器格子底边有绿色进度（`UiItem.fill`）；顶栏右边是工坊等级。合成分部件和武器，点部件就丢进炉子。
- 右边那一块都是 `CardStage`：底板、站着或转着的东西、说明的字，从后往前。工坊和合成放的是 `BenchView`，自己一间摄影棚，手指拖着转、两指缩放；离开页面就停画。
- 要用的材料都用 `NeedGrid` 画：图标、名字、有多少/要多少，不够的写红字。说明卡和改造页共用。
- 武器、防具和车的大图由 `Portraits` 现拍现存：先给一张空白的，一帧拍一张，拍好自己显出来。背包里站着的主角是 `HeroView`。没有显示器时（自动测试）退回图标。

- 没拿到的特殊图纸只画剪影，不写名字和来处；地图只标自己碰见过的首领。

## 打首领

只有六个首领有这一套，普通丧尸还是头顶的小血条。

- `scripts/ui/boss_bar.gd` 是大血条，只管画：头像、金边、十格刻度、当前和总血量，掉血以后浅色的一层等 0.45 秒再追上来。
- 砍一下得多少：`hud.gain(at, id, amount, have)`，砍中一下、每样东西叫一次，`GainFeel` 在砍的地方左边（右边是按住砍的提示）蹦出图标、+几、名字和一共几个，每下一行往上顶。左边那列 `hud.feed()` 只留给机器做出来的和搬进料堆的。
- `scripts/panels/boss_feel.gd` 决定什么时候亮血条，还管飘字和碎片。首领发现人或者先挨了打才亮，它回地盘、倒下或者离远了就收，不提前预告。
- 战斗那边只报两件事：`battle.boss_hit` 和 `battle.boss_struck`。打在盾上数字又小又灰，打中破绽是黄的、更大。
- 碎片用四个 `CPUParticles3D` 轮着发，一把算一次绘制；50 帧以上飞 22 片，30 帧以上 13 片，再低 6 片。
- 标题画面 `title_page.gd`：暖色底、等高线和刷痕全在 `title_back.gdshader` 里画，左边是 `HeroView`，拿着存档里手上那把武器，空手时拿砍刀；右边一列纯文字菜单。
- 震屏在标题页能关，存在 `Comfort.shaking`，新加的震动都要先看它。
- 头像照着模型现拍（`Portraits.face()`）。美术把首领的模型加进 `ActorModel.LOOKS`、编号和 `Bosses.ALL` 一样，头像就自动换。

## 调按键

玩家能自己挪按键、改大小、调转视角快慢。标题页的“调按键”和背包、成长、地图、工坊右上角的“按键”都能进，走路和开车分开调。

- 调成什么样记在 `scripts/core/touch_layout.gd`，跟着 `Comfort.keys` 和 `Comfort.look_speed` 存进设置文件，不跟存档走。
- 位置记的是“离最近的那条边多远”，不记坐标，所以换一台宽窄不同的手机，键还在手边。没动过的键不记，以后改场景里的默认位置，这些键跟着变。
- 一起动的几个控件算一组（`scripts/ui/key_group.gd`），例如“跳”和“换”。哪几个一组写在各 HUD 的 `_key_groups()`，新加的键也写进去才能调。改造画面借用走路时的位置。
- 按键大小从 80% 到 160%，挪到哪、放多大都不会出屏幕。两个键压在一起只提醒，不拦着。
- 调的那一页是 `scripts/panels/key_page.gd`，照着真的 HUD 再摆一份来拖。在空白处划动能试转视角的快慢。“恢复默认”按错了，再按一下能撤销。
- 摇杆不用调，左半屏按在哪就在哪。背包页里的快捷栏位置固定，不跟着挪。
- 做法参考了 Luanti（LGPL-2.1）和 osu!（MIT）的按键编辑器，只看了思路，没有搬代码。

## 技能键

- 三个小圆键围在攻击键左上方，从下往上是急闪、震开、硬撑，学会一个才出现一个。样子在 `scripts/ui/skill_key.gd`，图标和技能编号同名。
- `HudFeed` 每帧用 `UiSkill` 填好，交给 `hud.show_skills()`，列表里没有的键就收起来。操作炮台、变成丧尸时传空的。
- 冷却时图标换成还剩几秒，一圈白的慢慢转满，好的那一下圈会亮一亮。硬撑生效时是绿的，圈往回收，数完再接着数冷却。
- “开车”因此挪到硬撑上方。调过“开车”位置的玩家不受影响，压着了调按键那页会提醒。
- 圆键之间按圆算有没有压着，方框的角搭着不算。

## 触摸

- 所有控件的 `mouse_filter` 都是 `IGNORE`，不会挡住 3D 射线。只有继承 `UiTouchable` 的按钮、摇杆和格子收手指。
- 手指按下时 `GameUI.press()` 看它落在谁身上，没人要就留给 3D 的 `_unhandled_input`。
- 不用 Godot 自带的 `Button`，因为它只认第一根手指，边走边打会失灵。

## 样式

透出画面的深色玻璃（花凉 2026-12-29 指定照《塞尔达传说：旷野之息》的背包画面；只学做法，不用它的素材）：整屏页没有底色，后面是虚化的游戏画面；面板和格子是半透明的黑，线两个像素宽，字是暖白。面板是方角，不用渐变色块、斜纹和粗边。

| 状态 | 样子 |
| --- | --- |
| 选中的格子 | 亮白细框，四角填实，外面一层淡光 |
| 正拿着、穿着的 | 格子蓝底，`UiItem.held` |
| 当前页名 | 又大又亮，底下的小圆点亮一颗 |
| 当前分类 | 图标亮起来，上面写名字，下面一条亮线 |
| 主按钮 | 底亮一点，外面一圈亮白细框 |
| 主线任务、进度、提醒 | 暖黄，按钮不用 |
| 品质 | 格子底边一条细线，名字的颜色 |
| 数量 | 格子右下角的小黑框，`UiTheme.draw_count()` |

- 颜色和画法写在 `scripts/ui/ui_theme.gd`，所有底板都是 `Plate`。`scenes/ui/wasteland_theme.tres` 是同一套数值，测试会核对两边一致。
- `TouchButton` 的样子由 `look`（主要、普通、会丢东西的）和 `shape`（方块、圆键、分类签、`KIND` 图标分类等）决定。按不了的主按钮退回普通样子。
- 格子都由 `ItemView.draw_cell()` 画，品质只画在底边。
- 等级一律装在六角螺母里，`UiTheme.draw_nut()`。
- `UiGlyph` 的实心图标在 `assets/ui`，来自 game-icons.net（CC BY 3.0，标题画面有署名，不能删）；零碎的小图标是 Lucide 转成的折线。
- 数字和拉丁字母用 Barlow Condensed，中文用裁剪过的 Noto Sans SC Bold。新文案用到字体里没有的字，`-- ui` 测试会报出来。
- 步行时画面中间留空：“正在攒”和左边的拾取提示几秒后自动淡出，站在车里才一直显示。
- **不提醒危险**：没有天黑倒计时、尸潮字幕、丧尸逼近和指方向的箭头，花凉要玩家自己看、自己听。人挨打屏幕边泛红，车挨打耐久条抖一下，都不指方向。

酸雨和路障目前只在演示场景里有，正式游戏还没有这些玩法。
