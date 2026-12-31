#!/usr/bin/env bash
# 验收：tools/dev/check.sh [美术|界面|地图|玩法|策划]
# 先列出改到了别人地盘的文件（只提醒），再同时跑各组测试，有一组不过就返回非零。
# 不写专员就跑快的几组；地图和玩法另外让机器人把整局玩一遍，要几分钟。
source "$(dirname "$0")/env.sh"

role="${1:-}"
groups=(rules world art ui touch)
case "$role" in
美术) mine='^(assets/(models|people|paint|sounds|icons)|scripts/(art|shaders)/|tools/(art/|bake_models|bake_people|render_|make_sounds|icon_order)|tests/test_art)' ;;
界面) mine='^(assets/(fonts/|ui/|LICENSE-lucide)|scenes/ui/|scripts/(ui|panels)/|docs/ui\.md|tests/test_ui)' ;;
地图)
	mine='^(scripts/world/|tests/test_world)'
	groups+=(tow story late end climb slope grade yard timber wash)
	;;
玩法)
	mine='^(scenes/main\.tscn|scripts/(core|game)/|tests/)'
	groups+=(tow story late end boss climb slope grade yard timber wash)
	;;
策划) mine='^docs/design/' ;;
"") mine='' ;;
*)
	echo "不认识的专员：$role" >&2
	exit 2
	;;
esac

if [ -n "$mine" ]; then
	git fetch -q origin main
	others=$({ git diff --name-only --no-renames origin/main...HEAD; git diff --name-only --no-renames HEAD; git ls-files --others --exclude-standard; } | sort -u | grep -vE "$mine" || true)
	if [ -n "$others" ]; then
		echo "这些文件不归$role，在拉取请求里写明为什么要动："
		sed 's/^/  /' <<<"$others" | head -30
		echo "  共 $(wc -l <<<"$others") 个"
	fi
fi

import_project
logs=$(mktemp -d)
declare -A jobs
for group in "${groups[@]}"; do
	timeout 900 "$GODOT" --headless --fixed-fps 30 --path . --script res://tests/run_tests.gd -- "$group" >"$logs/$group" 2>&1 &
	jobs[$group]=$!
done
failed=0
for group in "${groups[@]}"; do
	if wait "${jobs[$group]}"; then
		echo "通过  $group  $(grep '项检查' "$logs/$group" | tail -1)"
	else
		failed=1
		echo "没过  $group  完整记录：$logs/$group"
		grep -E '失败|ERROR' "$logs/$group" | head -20 || true
	fi
done
exit $failed
