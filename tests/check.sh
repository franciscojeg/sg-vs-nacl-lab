#!/bin/bash
# Local checks: shell syntax of the user data, JSON validity of the rules,
# and the Logs Insights parse pattern has one field per flow log format field.
set -euo pipefail
cd "$(dirname "$0")/.."
bash -n scripts/user-data.sh && echo "user-data.sh: syntax OK"
for f in rules/*.json; do python3 -m json.tool "$f" > /dev/null && echo "$f: valid JSON"; done
fields=$(wc -w < queries/flow-log-format.txt)
for q in queries/*.logsinsights; do
  stars=$(grep -o '"[* ]*"' "$q" | tr -cd '*' | wc -c)
  names=$(grep "^| parse" "$q" | sed -n "s/.* as \\(.*\\)$/\\1/p" | tr ',' '\n' | grep -c .)
  [ "$stars" -eq "$fields" ] && [ "$names" -eq "$fields" ] || { echo "$q: expected $fields fields, got $stars stars and $names names"; exit 1; }
  echo "$q: $fields fields OK"
done
echo "All checks passed"
