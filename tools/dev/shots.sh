#!/usr/bin/env bash
# 拍一组固定的截图：tools/dev/shots.sh [-o 目录] [画面名字…]，画面有哪些见 shots.gd。
source "$(dirname "$0")/env.sh"
out=builds/shots
if [ "${1:-}" = -o ]; then
	out=$2
	shift 2
fi
mkdir -p "$out"
out=$(realpath "$out")

command -v xvfb-run >/dev/null || { echo "要先装 xvfb" >&2; exit 1; }
# 没有显卡时用软件 Vulkan。
if [ -z "${VK_ICD_FILENAMES:-}" ] && [ -f /opt/lavapipe/lvp_icd.json ]; then
	export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
fi
import_project
timeout 900 xvfb-run -a -s "-screen 0 1600x900x24" "$GODOT" --path . --resolution 1600x900 --fixed-fps 30 \
	--script res://tools/dev/shots.gd -- "$out" "$@" 2> >(grep -vE "ALSA|audio" >&2)
