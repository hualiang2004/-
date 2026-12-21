# 公路求生

安卓手机上的 3D 末世求生游戏：开着自己布置的车，往返于废土上的各个区域。用 Godot 4.8 开发。

设计以[精简 GDD](https://claude.ai/artifact/AV1qtw2jccUqzS1a4TSHRb) 为准。

## 现在能玩什么

灰盒版，所有东西都是方块，只用来验证手感和稳定性：

- 在地图上选区域，车自动巡航 75 秒，途中可以在车里走动。
- 两个约 300 米见方的区域，可以来回去，搜过的箱子会保持搜过。
- 车外是第三人称，车内是第一人称。

还没有战斗、任务、队友、车内摆放和存档。

## 在电脑上运行

1. 从 [Godot 官网](https://godotengine.org/download/windows/) 下载 4.8 标准版（不要选 .NET 版），解压后双击运行，不需要安装。
2. 点“导入”，选中本仓库里的 `project.godot`。
3. 按 F5 开始。

| 操作 | 手机 | 电脑 |
|---|---|---|
| 移动 | 左半屏拖动 | WASD |
| 转视角 | 右半屏拖动 | 在右半边按住鼠标左键拖动 |
| 按钮 | 点按 | 鼠标左键 |

## 目录

| 位置 | 内容 |
|---|---|
| `scenes/main.tscn` | 主场景 |
| `scripts/core/` | 纯规则：流程、道路循环、区域生成，不碰画面 |
| `scripts/game/` | 画面、操作和界面 |
| `tests/run_tests.gd` | 自动测试，会模拟手指走完整流程 |

## 自动测试

```
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
```

## 素材许可

中文字体裁剪自 Noto Sans CJK SC，许可见 `assets/fonts/OFL.txt`。
