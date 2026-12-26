#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
# 去掉诊断信息中的本机用户目录。
export RUSTFLAGS="${RUSTFLAGS:-} --remap-path-prefix=$HOME=/build"
cargo build --locked --release
out=../dist/rust
mkdir -p "$out"
stage="$(mktemp -d "$out/.build.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/MusicDock.app"
res="$app/Contents/Resources"
mkdir -p "$res/web" "$app/Contents/MacOS"
cp "${CARGO_TARGET_DIR:-target}/release/musicdock" "$app/Contents/MacOS/MusicDock"
cp Info.plist "$app/Contents/"
cp ../LICENSE "$res/"
cp ../web/*.{js,html,css,svg,lrc,mp3} "$res/web/"

# 从仓库原始矢量 Logo 重新生成 macOS 图标，保留透明背景和完整画布。
icon_png="$stage/musicdock-1024.png"
iconset="$stage/musicdock.iconset"
sips -s format png --resampleHeightWidth 1024 1024 ../assets/logo.svg --out "$icon_png" >/dev/null
mkdir -p "$iconset"
while IFS=' ' read -r filename pixels; do
  sips -z "$pixels" "$pixels" "$icon_png" --out "$iconset/$filename" >/dev/null
done <<'ICON_SIZES'
icon_16x16.png 16
icon_16x16@2x.png 32
icon_32x32.png 32
icon_32x32@2x.png 64
icon_128x128.png 128
icon_128x128@2x.png 256
icon_256x256.png 256
icon_256x256@2x.png 512
icon_512x512.png 512
icon_512x512@2x.png 1024
ICON_SIZES
iconutil -c icns "$iconset" -o "$res/musicdock.icns"

# 检查图标确实包含透明通道，避免再次打包成白底方块。
sips -g pixelWidth -g pixelHeight "$icon_png"
codesign -s - --force --timestamp=none "$app"
codesign --verify --deep --strict "$app"
if [[ -e "$out/MusicDock.app" ]]; then mv "$out/MusicDock.app" "$stage/previous.app"; fi
mv "$app" "$out/MusicDock.app"
du -sh "$out/MusicDock.app"
