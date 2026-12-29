#!/bin/bash
set +x
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -s) = Darwin && $(uname -m) = arm64 ]] || { echo "Build on an Apple Silicon Mac" >&2; exit 1; }
source scripts/release-signing.sh
identity=${APPLE_SIGNING_IDENTITY:-${CODESIGN_IDENTITY:-}}
unset APPLE_SIGNING_IDENTITY CODESIGN_IDENTITY
if [[ "${RELEASE_REQUIRE_DEVELOPER_ID:-0}" == 1 ]]; then
  require_identity "$identity"
fi
# Avoid embedding local debug paths or rewriting signed Mach-O link-edit data.
swift build -c release -Xswiftc -warnings-as-errors -debug-info-format none
products=$(swift build -c release --show-bin-path)
app=dist/AgentCurtain.app
version=$(awk -F'"' '/^public let version = / {print $2}' Sources/AgentCurtainCore/Models/CLI.swift)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
mkdir -p dist/bin
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"
helper="$app/Contents/Helpers/agent-curtain-clamshell-helper"
install -m 755 "$products/agent-curtain-clamshell-helper" "$helper"
install -m 644 scripts/lid-helper.sh "$app/Contents/Resources/lid-helper.sh"
sh -n "$app/Contents/Resources/lid-helper.sh"
install -m 755 "$products/agent-curtain" dist/bin/agent-curtain
ln -sfn agent-curtain dist/bin/curtain
install -m 755 "$products/AgentCurtain" "$app/Contents/MacOS/"
for binary in "$helper" dist/bin/agent-curtain "$app/Contents/MacOS/AgentCurtain"; do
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
  <key>CFBundleExecutable</key><string>AgentCurtain</string>
  <key>CFBundleName</key><string>AgentCurtain</string>
  <key>CFBundleIdentifier</key><string>dev.agentcurtain.app</string>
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
sign_binary() {
  if [[ -n "$identity" && "$identity" != - ]]; then
    sign_release "$identity" "$1" --options runtime
  else
    codesign --force --sign - --timestamp=none "$1"
  fi
}
sign_binary "$helper"
sign_binary dist/bin/agent-curtain
cp -p dist/bin/agent-curtain "$app/Contents/MacOS/agent-curtain"
sign_binary "$app"
for item in "$helper" "$app" dist/bin/agent-curtain "$app/Contents/MacOS/agent-curtain"; do
  codesign --verify --deep --strict --verbose=2 "$item"
  if [[ "${RELEASE_REQUIRE_DEVELOPER_ID:-0}" == 1 ]]; then
    verify_release "$item"
  fi
done
[[ $(readlink dist/bin/curtain) == agent-curtain ]] || exit 1
