#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${DEVELOPER_ID:?Set DEVELOPER_ID to your Developer ID Application identity}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to an existing Keychain profile}"
app=dist/AgentCurtainGuardian.app
cli=dist/bin/agent-curtain
version=$("$cli" --version)
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
for item in "$app" "$cli"; do
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$item"
  codesign --verify --deep --strict "$item"
done
submit() {
  xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json > "$stage/result.json"
  cat "$stage/result.json"
  [[ $(plutil -extract status raw "$stage/result.json") == Accepted ]]
}
ditto -c -k --keepParent "$app" "$stage/Guardian.zip"
submit "$stage/Guardian.zip"
xcrun stapler staple "$app"
xcrun stapler validate "$app"
./scripts/package-release.sh "$version"
submit "dist/release/AgentCurtain-v$version-macos-arm64.zip"
