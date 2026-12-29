#!/usr/bin/env bash
# 重做主角：HERO_SRC=素材文件夹 HERO_WORK=空文件夹 tools/art/hero/build.sh，要 Python 的 bpy、numpy、scipy、Pillow。
# 素材都是 CC0，自己下载好放进 HERO_SRC：
#   outfit/   Quaternius 的 Modular Character Outfits - Fantasy 里的 Male_Ranger.gltf 和贴图（Mesh2Motion/mesh2motion-assets）
#   face.glb  VRoid 官方样例 Sakurada_Fumiriya（madjin/vrm-samples），AvatarSample_A 到 C 不是 CC0，别用
#   ual/      UAL1_Standard.glb、UAL1_Standard_RM.glb、UAL2_Standard.glb（Quaternius 的 Universal Animation Library）
# 防具仍由 ../gear.py 照旧身材做，HERO_GEAR 指到它的输出文件夹时顺便改成现在的身材。
# ../people.py 里还留着老主角，别把它输出的 hero 和 zombie_hero 放进来。
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
source "$here/../../dev/env.sh"
mkdir -p "$HERO_WORK/t" "$HERO_WORK/bake"
for step in tex atlas hero moves; do
	python3 "$here/$step.py"
done
if [ -n "${HERO_GEAR:-}" ]; then
	mkdir -p "$HERO_WORK/gear"
	cp "$HERO_GEAR"/gear_*.json "$HERO_WORK/gear"
	cp "$HERO_GEAR"/gear_*.png "$HERO_WORK/bake"
	python3 "$here/refit.py" "$HERO_WORK/gear" "$HERO_WORK/bake/hero.json" "$HERO_WORK/bake"
fi
"$GODOT" --headless --path "$here/../../.." --script res://tools/bake_people.gd -- "$HERO_WORK/bake"
