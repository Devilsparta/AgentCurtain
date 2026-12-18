#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
cli=./dist/bin/agent-curtain
"$cli" --help
"$cli" status --json | jq -e '
  .ok and .command == "status" and .version == "0.1.0" and
  (.data | .hotkey_hijacked == false and
    (if .session == "off_console" then .state == null and .desktop_available == false
     elif .os_screen_locked then .state == "os_screen_locked" and (.curtain_visible | not)
     elif .curtain_visible then .state == "curtain_active"
     else .state == "unlocked" end))'
"$cli" doctor --json | jq -e '.ok and .command == "doctor" and (.data.checks | length >= 3) and (.data.next_steps | type == "array")'
