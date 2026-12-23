#!/usr/bin/env bash
# 新任务第一步：装好 Godot，导入工程。可以重复运行。
source "$(dirname "$0")/env.sh"
import_project
echo "准备好了：$GODOT"
