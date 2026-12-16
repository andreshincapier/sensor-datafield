#!/bin/bash
# Usage: tools/package.sh [--store]
# Builds the Edge 850 .prg for USB, or a signed .iq for the Connect IQ Store.
set -e
cd "$(dirname "$0")/.."

case "${1:-}" in
    --store)
        source tools/env.sh
        mkdir -p bin
        stage=$(mktemp -d bin/.store.XXXXXX)
        trap 'rm -f "$stage/SensorPage.iq"; rmdir "$stage"' EXIT
        "$SDK/bin/monkeyc" -f monkey.jungle -e -r -w -l 3 -o "$stage/SensorPage.iq" -y "$KEY"
        mv "$stage/SensorPage.iq" bin/SensorPage.iq
        echo "built: bin/SensorPage.iq"
        ;;
    '')
        rm -f bin/SensorPage-edge850.prg
        tools/build.sh monkey.jungle edge850 bin/SensorPage-edge850.prg -l 3 -r
        ;;
    *)
        echo "Usage: $0 [--store]" >&2
        exit 2
        ;;
esac
