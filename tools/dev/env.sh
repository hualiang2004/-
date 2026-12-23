# 供同目录的脚本引用：找到或下载 Godot。不要单独运行。
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

GODOT_VERSION=4.8-stable
GODOT_SHA512=3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b
GODOT_HOME="${GODOT_HOME:-$HOME/.cache/road-survival/godot}"
GODOT="$GODOT_HOME/Godot_v${GODOT_VERSION}_linux.x86_64"

if [ ! -x "$GODOT" ]; then
	echo "下载 Godot $GODOT_VERSION"
	mkdir -p "$GODOT_HOME"
	curl -sSfL --retry 4 -o "$GODOT.zip" \
		"https://github.com/godotengine/godot/releases/download/$GODOT_VERSION/$(basename "$GODOT").zip"
	echo "$GODOT_SHA512  $GODOT.zip" | sha512sum --check --quiet
	unzip -qo "$GODOT.zip" -d "$GODOT_HOME"
	rm "$GODOT.zip"
fi

# 导入素材，并确认没有脚本错误。第一次导入会先报字体找不到，第二次才算数；
# 切换分支后旧缓存会指着已经搬走的文件，清掉重来。
import_project() {
	local log
	log=$(mktemp)
	timeout 300 "$GODOT" --headless --path . --import >"$log" 2>&1 || true
	timeout 300 "$GODOT" --headless --path . --import >"$log" 2>&1 || true
	if grep -q ERROR "$log"; then
		rm -rf .godot
		timeout 300 "$GODOT" --headless --path . --import >"$log" 2>&1 || true
		timeout 300 "$GODOT" --headless --path . --import >"$log" 2>&1 || true
	fi
	if grep -q ERROR "$log"; then
		grep -A3 ERROR "$log" >&2
		echo "工程有错误，先改好上面这些" >&2
		return 1
	fi
}
