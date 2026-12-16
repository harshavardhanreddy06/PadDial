#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || {
  echo "Build on an Apple Silicon Mac or GitHub macos-15 runner." >&2; exit 1;
}
version="$(tr -d '[:space:]' < VERSION)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid VERSION"; exit 1; }
build_number="${GITHUB_RUN_NUMBER:-1}"
[[ "$build_number" =~ ^[0-9]+$ ]] || { echo "Invalid build number"; exit 1; }
swift build --arch arm64 -c release --product PadDial
bin_dir="$(swift build --arch arm64 -c release --show-bin-path)"
binary="$bin_dir/PadDial"
[[ -x "$binary" ]] || { echo "Compiled executable not found"; exit 1; }
[[ "$(lipo -archs "$binary")" == arm64 ]] || { echo "Wrong binary architecture"; exit 1; }
dist="$PWD/dist"
mkdir -p "$dist"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
app="$stage/PadDial.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/PadDial"
chmod 755 "$app/Contents/MacOS/PadDial"
cp Resources/Info.plist "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $build_number" "$app/Contents/Info.plist"
iconutil -c icns Resources/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
ln -s /Applications "$stage/Applications"
dmg="$dist/PadDial-$version-arm64.dmg"
hdiutil create -volname "PadDial" -srcfolder "$stage" -format UDZO -ov "$dmg"
hdiutil verify "$dmg"
(cd "$dist" && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")
echo "Created $dmg"
