#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
cli=./dist/bin/agent-curtain
"$cli" --help
"$cli" status --json | jq -e '.ok and .command == "status" and .data.curtain_locked == false and .data.hotkey_hijacked == false'
"$cli" doctor --json | jq -e '.ok and .command == "doctor" and (.data.checks | length >= 3) and (.data.next_steps | type == "array")'
"$cli" hotkey status --json | jq -e '.ok and .command == "hotkey status" and .data.hotkey_hijacked == false'
