#!/bin/bash
# Usage: tools/build.sh <jungle> <device> <output.prg> [extra monkeyc flags...]
# Example: tools/build.sh monkey.jungle edge850 bin/SensorPage-edge850.prg -l 3
set -e
source "$(dirname "$0")/env.sh"
JUNGLE="$1"; DEV="$2"; OUT="$3"; shift 3
mkdir -p "$(dirname "$OUT")"
"$SDK/bin/monkeyc" -f "$JUNGLE" -d "$DEV" -o "$OUT" -y "$KEY" -w "$@" 2>&1 || true
[ -f "$OUT" ] && ls -la "$OUT" | awk '{print "built:", $NF, $5, "bytes"}'
