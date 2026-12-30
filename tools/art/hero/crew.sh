#!/usr/bin/env bash
# 重做丧尸和队友：HERO_SRC=素材文件夹 HERO_WORK=空文件夹 tools/art/hero/crew.sh [名字…]，不写名字就全做。
# 名字：walker walker_b worker runner spitter screamer bomber riot fat brute lin can xiaoman dashan raider_blade raider_bow raider_boss folk_old folk_woman folk_boy。要的 Python 库同 build.sh。
# 素材都是 CC0，自己下载好放进 HERO_SRC：
#   outfit/   Quaternius 的 Modular Character Outfits - Fantasy：男女两款 Peasant 和 Ranger（Mesh2Motion/mesh2motion-assets）
#   base/     Quaternius 的 Universal Base Characters：Superhero_Male、Superhero_Female 和贴图
#   hair/     同一套里的 Hair_Long
#   boy.glb   VRoid 官方样例 HairSample_Male，阿灿和大山的脸；aunt.glb 是 Victoria_Rubin，林婶的脸；girl.glb 是 Vivi，小满的脸；shino.glb 是 Sendagaya_Shino，弩手和 folk_woman 的脸（madjin/vrm-samples）
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
source "$here/../../dev/env.sh"
all=(walker walker_b worker runner spitter screamer bomber riot fat brute lin can xiaoman dashan raider_blade raider_bow raider_boss folk_old folk_woman folk_boy)
[ $# -gt 0 ] || set -- "${all[@]}"
printf '%s\n' "$@" | xargs -P4 -I{} sh -c 'case {} in raider*) f=raiders;; folk*) f=folk;; *) f=people;; esac; python3 "$0/$f.py" {}' "$here"
"$GODOT" --headless --path "$here/../../.." --script res://tools/bake_people.gd -- "$HERO_WORK/crew"
