#!/bin/zsh
# Wraps the SwiftPM executable in a minimal .app bundle so macOS applies
# Info.plist (local-network and Bonjour declarations).
# Usage: mac/Scripts/bundle.sh [debug|release]
set -euo pipefail
cd "$(dirname "$0")/.."
config="${1:-debug}"
swift build -c "$config"
bin=".build/$config/McAnLink"
app="McAnLink.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/McAnLink"
cp Info.plist "$app/Contents/Info.plist"
# Build number = 1000 + commits, the same as the Android versionCode; the updaters compare it.
build=$((1000 + $(git rev-list --count HEAD 2>/dev/null || echo 0)))
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $build" "$app/Contents/Info.plist"
if [[ "${MCANLINK_CHANNEL:-stable}" == nightly ]]; then
  /usr/libexec/PlistBuddy -c "Add :McAnLinkChannel string nightly" "$app/Contents/Info.plist"
fi
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app" >/dev/null 2>&1 || true
echo "Built $app (open it with: open $app)"
