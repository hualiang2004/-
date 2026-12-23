# 手机界面

界面全部放在 `scenes/ui/` 和 `scripts/ui/`，不引用任何 3D 节点。游戏只做两件事：往 `UiData` 里写数值，接界面发出来的信号。

单独看效果：在 Godot 里打开 `scenes/ui/ui_demo.tscn`，按 F6 运行。左侧有测试按钮，电脑上也能用快捷键。

| 键 | 作用 | 键 | 作用 |
|---|---|---|---|
| F1、F2、F3 | 巡航、搜刮、建造 | F8 | 路障事件 |
| F4、F5、F6 | 扣油、扣耐久、扣血 | F9 | 酸雨事件 |
| F7 | 换一种威胁 | F10 | 背包和车载箱对倒 |
| F11 | 加用电，直到超载 | F12 | 换车阶段 |

## 节点层级

```
GameUI                        game_ui.tscn，整套界面的入口
├─ UIStateManager             四种模式，决定谁显示、哪些操作允许
├─ SafeArea                   避开刘海、挖孔和圆角
│  ├─ CruiseHUD               cruise_hud.tscn
│  │  ├─ StatBars             左上：燃油、车体、生命、饱食
│  │  ├─ Top                  顶部中央：路线进度、下一个地点和距离
│  │  ├─ Status               右上：时钟、威胁灯、快捷按钮
│  │  └─ BottomRight          右下：停车搜刮、车内管理、刹车、加速
│  ├─ ExploreHUD              explore_hud.tscn
│  │  ├─ Stick                左下：虚拟摇杆
│  │  ├─ StatBars、Status     左上和右上
│  │  ├─ Top/Compass          顶部中央：方位条，下面是载具的方向和米数，再下面是现在的目标
│  │  ├─ Crosshair            准星
│  │  ├─ Prompt/Interact      浮动按钮“拾取 [物品名]”，靠近才出现
│  │  ├─ Quick                底部中央：手上的武器、下一把武器、急救包、食物、血清
│  │  └─ BottomRight          右下：攻击、手电、背包
│  └─ BuildHUD                build_hud.tscn
│     ├─ Top/PowerPanel       顶部中央：用电，超载变红
│     ├─ StockPanel           左上：材料（进改造后代替状态条）
│     ├─ ManageBox            右下：车内管理的入口按钮
│     ├─ Catalog              底部：分类标签和横向滚动的格子
│     ├─ Detail               右下：选中一件的说明和造价
│     └─ PlaceButtons         右侧：旋转 90°、确认放置、拆除或取消
└─ Popups
   ├─ EventPopup              event_popup.tscn，标题、描述、2 到 3 个选择
   └─ InventoryTransferPopup  inventory_transfer_popup.tscn，背包和车载箱两列
```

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
| 手电 | `ui.explore.flashlight_toggled(on)` | 开关灯 |
| `OnFurnitureSelected` | `ui.build.furniture_selected(id)` | 生成半透明预览，然后调 `ui.build.show_placing(能不能放)` |
| 旋转、确认、拆除、取消 | `rotate_pressed(degrees)`、`confirm_pressed`、`remove_pressed`、`cancel_pressed` | 转动、落地、拆掉、放弃预览 |
| 事件卡片 | `ui.event_popup.open(id, 标题, 描述, [[文字, 回调], …])` | 回调里写后果，也可以统一接 `choice_made(id, index)` |
| 背包对倒 | `transfer_requested(id, to_vehicle)`、`store_all_requested(category)` | 改库存，再调 `show_stock(...)` 刷新 |

反过来，3D 只写数据，界面自己刷新：

```gdscript
ui.data.fuel = 42.0
ui.data.threat_level = UiData.ThreatLevel.ZOMBIE
ui.explore.set_interact("拾取 罐头")   # 传空字符串就隐藏
```

在这个游戏里，`scripts/panels/hud.gd`、`hud_feed.gd` 和 `build_panel.gd` 就是中间的翻译：把 `GameState` 写进 `UiData`，把信号转成 `main.gd`、`build_mode.gd` 认识的动作。换掉 3D 部分时只改这三个文件。

## 整屏的几页

背包、改造、工坊、武器、地图和成长这几页由 `scripts/panels/*_panel.gd` 自己画，都是一样的规矩：只画 `GameState` 里的数据，点了什么就发信号，由 `main.gd` 去改状态再刷新。

- 地图 `map_panel.gd`：去过的格子才画地貌，没去过的只有路。点一下选目的地，`go_pressed` 让车沿路自动开过去，`pin_pressed` 只在方位条上标出来。
- 成长 `tech_panel.gd`：一行一条线，一列一个时代，节点写在 `scripts/core/tech.gd`。`invest_pressed` 把手上的材料投进去，投满就点亮。

## 触摸

- 所有控件的 `mouse_filter` 都是 `IGNORE`，不会挡住 3D 射线。只有继承 `UiTouchable` 的按钮、摇杆和格子收手指。
- 手指按下时 `GameUI.press()` 看它落在谁身上，没人要就留给 3D 的 `_unhandled_input`。
- 不用 Godot 自带的 `Button`，因为它只认第一根手指，边走边打会失灵。

## 样式

白线极简：没有大块底板，只有白字、白色细线和很淡的深色衬底。数值正常时是白色，偏低变黄、危险变红。

- 颜色和线框写在 `scripts/ui/ui_theme.gd`，`scenes/ui/wasteland_theme.tres` 是同一套数值，测试会核对两边一致。
- `TouchButton` 自己挑样子：有图标的是白圈，只有字的是左边带白线的横条，`slot` 是底部的格子（选中时四角有直角），`tab` 是分类标签。
- `UiGlyph` 的线条图标由 Lucide 转成折线，写在代码里。
- 压在天空上的小字用 `UiTheme.halo()` 加描边和淡影，不垫底。改造页左侧的材料清单行数多、背后是墙，用 `UiTheme.shade_box()` 垫一片淡出的暗色。
- 整屏页面的按钮用 `TouchUi.set_look()`：主要的是白底黑字，会丢东西的是红线红字，其余是深色加白线。选中的格子四角有直角。
- 成长页没够着的节点是灰色图标，够得着的才有颜色。
- 谁在打车、打人、啃护栏由 `ThreatMarks` 画：在画面里的头顶一个小标，在画面外的在屏幕边缘画箭头。红色实心是打车和打人，橙色空心是啃护栏。同方向合成一个，最多四个，左下、右下角让开摇杆和按键。数据来自 `Battle.threats()`，由 `Hud.show_threats` 换算成屏幕位置。
- 顶部方位条是 `Compass`，黄色三角指着自己的车，下面的小图标是修车铺、任务和地图上标的点。
- 新文案用到字体里没有的字，`-- ui` 测试会报出来。

酸雨、路障和掠夺者目前只在演示场景里有，正式游戏还没有这些玩法。
