#!/bin/sh
# This sealed resource is read into memory by the installer before elevation.
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
umask 022
dir='/Library/Application Support/AgentCurtain'
job=dev.agentcurtain.clamshell-helper
plist="/Library/LaunchDaemons/$job.plist"
binary=agent-curtain-clamshell-helper
src="/Applications/AgentCurtain.app/Contents/Helpers/$binary"
[ "$(id -u)" = 0 ]
[ "$1" = install-helper ] || [ "$1" = uninstall-helper ]
[ ! -L "$dir" ] && [ ! -L "$plist" ] || exit 1
if [ -e "$dir" ]; then
  [ "$(stat -f '%u:%Lp' "$dir")" = 0:755 ] && [ -d "$dir" ] || exit 1
else
  mkdir -m 755 "$dir"
fi
if launchctl print "system/$job" >/dev/null 2>&1; then
  launchctl bootout "system/$job"
fi
# Never discard a pending journal. Bootout can return before the old job exits.
if [ -e "$dir/lease-state.json" ]; then
  tries=0
  until "$dir/$binary" --recover; do
    tries=$((tries + 1))
    [ "$tries" -lt 30 ] || exit 1
    sleep 0.1
  done
fi
rm -f "/var/run/dev.agentcurtain.clamshell.sock" "$plist"
if [ "$1" = uninstall-helper ]; then
  rm -f "$dir/$binary" "$dir/lease-state.json" "$dir/client-pin" "$dir/version"
  rmdir "$dir"
  exit 0
fi
stage=$(mktemp -d "$dir/.stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT
install -o root -g wheel -m 0755 "$src" "$stage/$binary"
[ "$(shasum -a 256 "$stage/$binary" | cut -d ' ' -f 1)" = "$2" ]
codesign --verify --strict "$stage/$binary"
printf '%s\n' "$3" > "$stage/client-pin"
printf '%s\n' "$4" > "$stage/version"
cat > "$stage/job.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Label</key><string>$job</string>
<key>ProgramArguments</key><array><string>$dir/$binary</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>ThrottleInterval</key><integer>2</integer>
</dict></plist>
PLIST
plutil -lint "$stage/job.plist"
mv -f "$stage/$binary" "$stage/client-pin" "$stage/version" "$dir/"
install -o root -g wheel -m 0644 "$stage/job.plist" "$plist"
launchctl bootstrap system "$plist"
