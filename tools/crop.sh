#!/bin/bash
# Usage: tools/crop.sh <simulator-shot.png> <out.png>
# Cuts the device screen (420x600) out of a simulator window screenshot.
# The window is 592 pt wide with the screen at (81,184) pt, 420x600 pt; captures come at 2x on
# a Retina display but can also arrive at other scales, so the scale is taken from the width.
IN="$1"; OUT="$2"
W=$(sips -g pixelWidth "$IN" | awk '/pixelWidth/{print $2}')
read CH CW OY OX < <(awk -v w="$W" 'BEGIN{s=w/592; printf "%d %d %d %d\n", 600*s+0.5, 420*s+0.5, 184*s+0.5, 81*s+0.5}')
sips -c "$CH" "$CW" --cropOffset "$OY" "$OX" "$IN" --out "$OUT" >/dev/null
sips -z 600 420 "$OUT" >/dev/null
echo "$OUT"
