#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
hirsel="${HIRSEL:-hirsel}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
"$hirsel" eval --in-package . tests/schema.hirsel --json > "$tmp/code.json"
python3 -c 'import json,sys; print(json.load(sys.stdin)["json"]["Ok"],end="")' < "$tmp/code.json" > "$tmp/raw"
"$hirsel" fmt --stdin < "$tmp/raw" > "$tmp/generated.hirsel"
diff -u tests/generated.hirsel "$tmp/generated.hirsel"
