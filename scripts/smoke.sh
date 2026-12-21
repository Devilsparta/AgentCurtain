#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
cli=./dist/bin/agent-curtain
"$cli" --help
"$cli" status --json | jq -e '
  .ok and .command == "status" and .version == "0.3.1" and
  (.data | .hotkey_hijacked == false and
    (.lock_pending | type == "boolean") and (.security | contains("Control-Command-Q")) and
    (.theme | test("^(aurelia|yunagi|kyoto|solaris|aurora|cyber|minimal|random)$")) and
    has("active_theme") and (.active_theme == null or (.active_theme | test("^(aurelia|yunagi|kyoto|solaris|aurora|cyber|minimal)$"))) and
    (.keep_awake_active | type == "boolean") and
    (if .session == "off_console" then .state == null and .desktop_available == false
     elif .os_screen_locked then .state == "os_screen_locked" and (.curtain_visible | not)
     elif .curtain_visible then .state == "curtain_active"
     else .state == "unlocked" end))'
"$cli" doctor --json | jq -e '.ok and .command == "doctor" and (.data.checks | length >= 3) and (.data.next_steps | type == "array")'
