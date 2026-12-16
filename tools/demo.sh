#!/bin/bash
# Usage: tools/demo.sh <scenario> [seconds=40] [device=edge850] [shot-at-seconds[,more]] [shot.png]
# Builds the demo variant with the given scenario (see source-demo/Demo.mc), runs it in the
# simulator and optionally saves the device screen (420x600) while it runs.
set -e
cd "$(dirname "$0")/.."
N="${1:-1}"; SECS="${2:-40}"; DEV="${3:-edge850}"; AT="${4:-}"; SHOT="${5:-logs/demo-$N.png}"
printf 'import Toybox.Lang;\n\n// Written by tools/demo.sh\n(:demo)\nconst DEMO_SCENARIO = %s;\n' "$N" > source-demo/Scenario.mc
rm -f "bin/demo-$DEV.prg"
tools/build.sh demo.jungle "$DEV" "bin/demo-$DEV.prg" -l 3
[ -f "bin/demo-$DEV.prg" ] || { echo "build failed"; exit 1; }
# AT may be a comma-separated list of seconds; with more than one, files get a -<seconds> suffix
if [ -n "$AT" ]; then
  for a in ${AT//,/ }; do
    out="$SHOT"; [ "$a" != "$AT" ] && out="${SHOT%.png}-$a.png"
    ( sleep "$a"; tools/sim-capture.sh "$out" ) &
  done
fi
tools/sim-run.sh "bin/demo-$DEV.prg" "$DEV" "$SECS"
wait
