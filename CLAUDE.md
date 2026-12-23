# 公路求生

Godot 4.8 安卓游戏，GDScript。用中文交流，注释和提交说明也用中文。

开工前读 [docs/team.md](docs/team.md)：你是哪位专员、能改哪些文件、怎么验收、怎么合并。任务里没写你是谁，就问主控。

- 第一步 `tools/dev/setup.sh`，会装好 Godot 并导入工程。
- 验收 `tools/dev/check.sh <美术|界面|地图|玩法|策划>`，截图 `tools/dev/shots.sh [-o 目录] [画面名字…]`。
- `.claude/skills` 里有给各专员挑的 skill，谁用哪些见 docs/team.md 的“专员的 skill”；和本项目约定冲突时听本项目的。
- 单跑一组测试见 README 的“自动测试”。直接用 `godot --script` 时前面加 `timeout`，脚本有语法错误时它不会自己退出。
- `scripts/core` 不碰画面；`scripts/ui` 不引用 3D 节点。
- 新文案用到字体里没有的字，`ui` 组测试会报出来。
