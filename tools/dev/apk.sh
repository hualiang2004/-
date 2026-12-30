#!/usr/bin/env bash
# 打安装包：tools/dev/apk.sh [输出文件]，默认 builds/road-survival-<版本号>.apk。
# 用发布版引擎，没有调试包的额外开销；打完核对签名、包名和是不是真的发布版，不对就返回非零。
# 要先装 apksigner、aapt 和 Java 17：apt-get install -y apksigner aapt openjdk-17-jdk-headless
source "$(dirname "$0")/env.sh"

# 签名文件不进仓库。同目录的 keystore.env 写着用户名和密码。
keystore="${KEYSTORE:-/mnt/project-files/build-tools/debug.keystore}"
# 手机上装着的就是这个签名，换一个就不能覆盖安装，存档也会没。
CERT_SHA256=8cb63c423f6892872d432cc1967587013380984f8100d7ad1220ef68f921d40b
PACKAGE=com.roadsurvival.greybox
TEMPLATES_SHA512=1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307

for tool in apksigner aapt2 java; do
	command -v $tool >/dev/null || { echo "缺 $tool，安装办法见本文件开头" >&2; exit 1; }
done
[ -f "$keystore" ] || { echo "找不到签名文件 $keystore" >&2; exit 1; }

version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
code=$(sed -n 's/^version\/code=//p' export_presets.cfg)
out=${1:-builds/road-survival-$version.apk}
mkdir -p "$(dirname "$out")"
out=$(realpath -m "$out")

# 导出模板、假的安卓 SDK 和编辑器设置都放在自己的目录里，不碰本机的 Godot 设置。
export XDG_DATA_HOME="$GODOT_HOME/apk/data" XDG_CONFIG_HOME="$GODOT_HOME/apk/config"
templates="$XDG_DATA_HOME/godot/export_templates/${GODOT_VERSION/-/.}"
if [ ! -f "$templates/android_release.apk" ]; then
	echo "下载导出模板（1.3 GB）"
	mkdir -p "$templates"
	pack="$GODOT_HOME/templates.tpz"
	curl -sSfL --retry 4 -o "$pack" \
		"https://github.com/godotengine/godot/releases/download/$GODOT_VERSION/Godot_v${GODOT_VERSION}_export_templates.tpz"
	echo "$TEMPLATES_SHA512  $pack" | sha512sum --check --quiet
	unzip -qoj "$pack" templates/android_debug.apk templates/android_release.apk templates/version.txt -d "$templates"
	rm "$pack"
fi

# 不走 Gradle 时 Godot 只用 SDK 里的 apksigner，其余目录在就行。
sdk="$GODOT_HOME/apk/sdk"
mkdir -p "$sdk"/{build-tools/36.1.0,platform-tools,platforms/android-36,cmdline-tools/latest,ndk,cmake}
ln -sf "$(command -v apksigner)" "$sdk/build-tools/36.1.0/apksigner"
printf '#!/bin/sh\n' >"$sdk/platform-tools/adb"
chmod +x "$sdk/platform-tools/adb"
mkdir -p "$XDG_CONFIG_HOME/godot"
cat >"$XDG_CONFIG_HOME/godot/editor_settings-${GODOT_VERSION%-*}.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
export/android/android_sdk_path = "$sdk"
EOF

import_project
set -a
GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$keystore
source "$(dirname "$keystore")/keystore.env"
set +a
log=$(mktemp)
rm -f "$out"
timeout 600 "$GODOT" --headless --path . --export-release Android "$out" >"$log" 2>&1 || true
[ -f "$out" ] || { cat "$log" >&2; exit 1; }
# 贴图再压一遍，压完要重新签名。
python3 tools/dev/slim_apk.py "$out" "$out.slim"
apksigner sign --ks "$keystore" --ks-key-alias "$GODOT_ANDROID_KEYSTORE_RELEASE_USER" \
	--ks-pass env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD --out "$out" "$out.slim"
rm -f "$out.idsig" "$out.slim"

wrong() { echo "安装包不对：$1" >&2; exit 1; }
badging=$(aapt2 dump badging "$out" 2>/dev/null)
grep -q "^package: name='$PACKAGE' versionCode='$code' versionName='$version'" <<<"$badging" || wrong "包名或版本号 $(head -1 <<<"$badging")"
! grep -q application-debuggable <<<"$badging" || wrong "打成调试包了"
apksigner verify --print-certs "$out" 2>/dev/null | grep -q "certificate SHA-256 digest: $CERT_SHA256" || wrong "签名和手机上装着的不一样"
echo "打好了：$out（$version，编号 $code，$(du -h "$out" | cut -f1)），发布版，签名没变"
