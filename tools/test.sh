#!/bin/bash
# Usage: tools/test.sh [device=edge850]
# Builds the unit-test variant and runs it in the simulator.
set -e
cd "$(dirname "$0")/.."
DEV="${1:-edge850}"
rm -f "bin/test-$DEV.prg"
tools/build.sh monkey.jungle "$DEV" "bin/test-$DEV.prg" -l 3 -t
[ -f "bin/test-$DEV.prg" ] || { echo "build failed"; exit 1; }
tools/sim-run.sh "bin/test-$DEV.prg" "$DEV" 90 -t
