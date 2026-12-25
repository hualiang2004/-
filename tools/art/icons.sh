#!/usr/bin/env bash
# 重新渲染物品图标：tools/art/icons.sh 图标名…  例如 supply:food；全部重画写 all，四核约十分钟。
# 不写名字就只画新加的。要先 pip install bpy numpy pillow。
source "$(dirname "$0")/../dev/env.sh"
work=${ICON_DIR:-$(mktemp -d)}
import_project
"$GODOT" --headless --path . --script res://tools/art/icon_export.gd -- "$work/parts.json" </dev/null
keys=("$@")
if [ $# = 0 ]; then
	mapfile -t keys < <(python3 -c 'import json, sys
drawn = open("tools/icon_order.txt").read().split("\n")
print(*[k for k in json.load(open(sys.argv[1]))["order"] if k not in drawn], sep="\n")' "$work/parts.json")
elif [ "$1" = all ]; then
	keys=()
fi
if [ $# -gt 0 ] || [ -n "${keys[0]:-}" ]; then
	jobs=()
	count=$(nproc)
	for ((i = 0; i < count; i++)); do
		python3 -W ignore tools/art/icon_paint.py "$work/parts.json" "$work/out" --slice "$i/$count" "${keys[@]}" >"$work/log$i.txt" 2>&1 &
		jobs+=($!)
	done
	for job in "${jobs[@]}"; do
		wait "$job" || { tail -n 5 "$work"/log*.txt; exit 1; }
	done
fi
python3 tools/art/icon_sheet.py "$work/parts.json" "$work/out"
