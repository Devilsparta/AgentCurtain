#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -s) = Darwin && $(uname -m) = arm64 ]] || { echo "Build on an Apple Silicon Mac" >&2; exit 1; }
swift build -c release
products=$(swift build -c release --show-bin-path)
app=dist/AgentCurtainGuardian.app
mkdir -p dist/bin
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
install -m 755 "$products/agent-curtain" dist/bin/agent-curtain
ln -sfn agent-curtain dist/bin/curtain
install -m 755 "$products/AgentCurtainGuardian" "$app/Contents/MacOS/"
version=$(dist/bin/agent-curtain --version)
# Remove debug paths from the Mach-O symbol tables before distribution.
for binary in dist/bin/agent-curtain "$app/Contents/MacOS/AgentCurtainGuardian"; do
  codesign --remove-signature "$binary"
  xcrun strip -S "$binary"
  if LC_ALL=C grep -aFq "$PWD/" "$binary"; then
    echo "Build path leaked into $binary" >&2
    exit 1
  fi
done
cat >"$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>AgentCurtainGuardian</string>
  <key>CFBundleName</key><string>AgentCurtain Guardian</string>
  <key>CFBundleIdentifier</key><string>dev.agentcurtain.guardian</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
for item in "$app" dist/bin/agent-curtain; do
  codesign --force --sign - --timestamp=none "$item"
  codesign --verify --deep --strict --verbose=2 "$item"
done
test "$(dist/bin/curtain --version)" = "$version"
