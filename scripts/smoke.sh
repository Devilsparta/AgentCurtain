#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
cli=./dist/bin/agent-curtain
"$cli" --help
"$cli" doctor --json | jq -e '.ok and (.data.checks | length >= 3)'
"$cli" enable --dry-run --json | jq -e '.ok and .data.dry_run and .data.guardian_ready and (.data.system_changes == [])'
./dist/bin/curtain status --json | jq -e '.ok and (.data.supports_unlock == false)'
session=$("$cli" status --json | jq -er '.data.session')
if [[ "$session" == unlocked ]]; then
  output=$("$cli" exec -- echo "hello curtain")
  echo "$output"
  [[ $output == 'hello curtain' ]]
  "$cli" exec --json -- /usr/bin/true | jq -e '.ok and .data.mode == "passthrough" and .data.exit_code == 0'
  [[ $("$cli" exec -- /usr/bin/printf '%s' --json) == --json ]]
  code=0
  "$cli" exec -- /bin/sh -c 'exit 37' || code=$?
  [[ $code == 37 ]]
else
  reply=$("$cli" exec --json -- /usr/bin/true) && exit 1
  jq -e --arg state "$session" '.ok == false and .error.code == $state' <<< "$reply"
fi
