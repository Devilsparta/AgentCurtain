#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:?Pass a version such as 0.5.0}
[[ "$version" == "$(plutil -extract CFBundleShortVersionString raw dist/AgentCurtain.app/Contents/Info.plist)" ]] || { echo "Version mismatch" >&2; exit 1; }
name="AgentCurtain-$version-macos-arm64"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
target="$stage/$name"
mkdir -p "$target/bin" "$target/docs/assets" dist/release
cp -p dist/bin/agent-curtain "$target/bin/"
ln -s agent-curtain "$target/bin/curtain"
ditto --norsrc --noextattr dist/AgentCurtain.app "$target/AgentCurtain.app"
cp LICENSE README.md README.zh-CN.md "$target/"
cp -R skills "$target/"
cp docs/USER_GUIDE*.md "$target/docs/"
cp docs/assets/*.jpg "$target/docs/assets/"
for item in "$target/AgentCurtain.app/Contents/Helpers/agent-curtain-clamshell-helper" "$target/bin/agent-curtain" "$target/AgentCurtain.app/Contents/MacOS/agent-curtain" "$target/AgentCurtain.app"; do
  codesign --verify --deep --strict "$item"
done
out="$PWD/dist/release"
(
  cd "$stage"
  COPYFILE_DISABLE=1 tar --uid 0 --gid 0 --uname root --gname wheel -czf "$name.tar.gz" "$name"
  zip -qryX "$name.zip" "$name"
  # DiskImages can report a transient resource-busy error on hosted runners.
  for attempt in 1 2 3; do
    if hdiutil create -ov -volname "AgentCurtain $version" -srcfolder "$target" -fs HFS+ -format UDZO "$name.dmg" &&
       hdiutil verify "$name.dmg"; then
      break
    fi
    if [[ "$attempt" == 3 ]]; then exit 1; fi
    sleep 2
  done
  if [[ -n "${APPLE_SIGNING_IDENTITY:-}" ]]; then
    codesign --sign "$APPLE_SIGNING_IDENTITY" --timestamp "$name.dmg"
    codesign --verify --strict "$name.dmg"
  fi
  shasum -a 256 "$name.dmg" "$name.tar.gz" "$name.zip" > SHA256SUMS.txt
  mv "$name.dmg" "$name.tar.gz" "$name.zip" SHA256SUMS.txt "$out/"
)
(cd "$out" && shasum -a 256 -c SHA256SUMS.txt)
