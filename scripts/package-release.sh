#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:?Pass a version such as 0.1.0}
[[ "$version" == "$(dist/bin/agent-curtain --version)" ]] || { echo "Version mismatch" >&2; exit 1; }
name="AgentCurtain-v$version-macos-arm64"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
target="$stage/$name"
mkdir -p "$target/bin" dist/release
cp -p dist/bin/agent-curtain "$target/bin/"
ln -s agent-curtain "$target/bin/curtain"
ditto --norsrc --noextattr dist/AgentCurtainGuardian.app "$target/AgentCurtainGuardian.app"
cp LICENSE README.md README.zh-CN.md "$target/"
cp -R skills "$target/"
for item in "$target/bin/agent-curtain" "$target/AgentCurtainGuardian.app"; do
  codesign --verify --deep --strict "$item"
done
out="$PWD/dist/release"
rm -f "$out/$name.zip"
(
  cd "$stage"
  COPYFILE_DISABLE=1 tar --uid 0 --gid 0 --uname root --gname wheel -czf "$out/$name.tar.gz" "$name"
  zip -qryX "$out/$name.zip" "$name"
)
(
  cd "$out"
  shasum -a 256 "$name.tar.gz" "$name.zip" > SHA256SUMS.txt
  shasum -a 256 -c SHA256SUMS.txt
)
