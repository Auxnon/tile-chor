#!/usr/bin/env bash
# tests/run.sh <scenario> [seconds]
#
# Runs tests/<scenario>.lua (scenario_draw, ...) as scripts/zz_test.lua in a
# scratch copy of the editor, saves frames with CHOR_SNAP, and prints the
# scenario's TEST lines and any Lua errors. CHOR picks the engine binary
# (default: chor on the PATH).
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
NAME="${1:?scenario name, e.g. scenario_draw}"
SECS="${2:-14}"
CHOR="${CHOR:-chor}"
OUT="$(mktemp -d /tmp/tile-chor-test.XXXX)"
cp -r "$HERE/scripts" "$HERE/assets" "$HERE/icon.png" "$OUT/"
cp "$HERE/tests/$NAME.lua" "$OUT/scripts/zz_test.lua"
echo "running $NAME in $OUT"
CHOR_SNAP="$OUT/shot" CHOR_SNAP_AT="${SNAP_AT:-60,150,300}" \
  timeout "$SECS" "$CHOR" "$OUT" > "$OUT/log.txt" 2>&1 || true
grep -E 'TEST|~error|panic' "$OUT/log.txt" || true
ls "$OUT"/shot-*.png "$OUT"/assets "$OUT"/exports 2>/dev/null || true
