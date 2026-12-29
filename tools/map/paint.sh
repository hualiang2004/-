#!/usr/bin/env bash
# 重新画地图页的底图 assets/ui/map.webp 和 map_lines.webp，约十秒。改了地形、马路、水或者房子位置以后跑一遍。
# 要先 pip install numpy pillow。
source "$(dirname "$0")/../dev/env.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
import_project
"$GODOT" --headless --path . --script res://tools/map/export.gd -- "$work" </dev/null
python3 tools/map/paint.py "$work" assets/ui
import_project
