#!/bin/bash
# Usage: tools/sim-tap.sh <x> <y> [<x> <y> ...]
# Taps the simulated screen at (x, y) in device pixels (0-419, 0-599), as a finger would on the Edge,
# one tap a second. The clicks go to the simulator process only (see sim-tap.swift): nothing moves on
# your screen and the simulator stays where it is. Needs the accessibility permission that
# tools/sim-menu.sh also uses, and Settings > Toggle Touch Screen on (it is by default).
# In the coordinates of these clicks the device screen starts 81 pt from the left and 238 pt from the
# top of the window frame (window captures put it at 184: they do not count the same way).
set -e
cd "$(dirname "$0")/.."
BIN=bin/sim-tap
mkdir -p bin
[ "$BIN" -nt tools/sim-tap.swift ] || swiftc -O -o "$BIN" tools/sim-tap.swift
read PID WID WH <<< "$(osascript -l JavaScript -e 'ObjC.import("CoreGraphics"); var a = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo($.kCGWindowListOptionAll, 0))); var m = a.filter(function(w){return w.kCGWindowOwnerName=="Connect IQ Device Simulator" && w.kCGWindowLayer==0 && /CIQ Simulator/.test(w.kCGWindowName||"");}); m.length ? [m[0].kCGWindowOwnerPID, m[0].kCGWindowNumber, m[0].kCGWindowBounds.Height].join(" ") : ""')"
[ -n "$WID" ] || { echo "no simulator window"; exit 1; }
while [ $# -ge 2 ]; do
  "$BIN" "$PID" "$WID" "$WH" $((81 + $1)) $((238 + $2)) >/dev/null
  echo "tapped $1,$2"
  shift 2
  [ $# -ge 2 ] && sleep 1
done
exit 0
