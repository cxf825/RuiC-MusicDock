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

# Use the original SVG logo as the source; unlike the old ICNS asset it has
# a transparent canvas and correctly sized artwork.
if ! command -v rsvg-convert >/dev/null 2>&1; then
  brew install librsvg
fi
icon_png="$stage/musicdock-1024.png"
iconset="$stage/musicdock.iconset"
rsvg-convert --width 1024 --height 1024 ../assets/logo.svg --output "$icon_png"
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
codesign -s - --force --timestamp=none "$app"
codesign --verify --deep --strict "$app"
if [[ -e "$out/MusicDock.app" ]]; then mv "$out/MusicDock.app" "$stage/previous.app"; fi
mv "$app" "$out/MusicDock.app"
du -sh "$out/MusicDock.app"
