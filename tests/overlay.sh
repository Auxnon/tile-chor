#!/usr/bin/env bash
# tests/overlay.sh [seconds]
#
# Opens the editor (this checkout, with tests/overlay_scene.lua as its
# zz_test.lua) over a scratch copy of tests/game, paints into the game's
# tiles and saves into its assets/. Prints the TEST lines and Lua errors.
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SECS="${1:-12}"
CHOR="${CHOR:-chor}"
OUT="$(mktemp -d /tmp/tile-chor-overlay.XXXX)"
cp -r "$HERE/tests/game" "$OUT/game"
mkdir -p "$OUT/editor"
cp -r "$HERE/scripts" "$HERE/assets" "$OUT/editor/"
cp "$HERE/tests/overlay_scene.lua" "$OUT/editor/scripts/zz_test.lua"
echo "running over $OUT/game"
CHOR_SNAP="$OUT/shot" CHOR_SNAP_AT="${SNAP_AT:-60,120,200}" \
  timeout "$SECS" "$CHOR" "$OUT/game" --overlay "$OUT/editor" > "$OUT/log.txt" 2>&1 || true
grep -E 'TEST|~error|panic' "$OUT/log.txt" || true
ls "$OUT"/shot-*.png "$OUT/game/assets" 2>/dev/null || true
