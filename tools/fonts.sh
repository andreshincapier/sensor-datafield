#!/bin/bash
# Usage: tools/fonts.sh
# Makes the fonts of the field into resources/fonts, from art/fonts/Roboto-wdth-wght.ttf
# (Roboto, SIL Open Font License: art/fonts/OFL-Roboto.txt):
#
#   f19, f16, f14        the figures, semibold: f19 standard, f16 and f14 for narrow readings
#   c13                 the small texts ("Radar", "3 s"), medium, capitals 13 px high
#
# The Edge 850 has no scalable fonts for apps and its own sizes jump from 19 to 23 px, so every
# size is drawn here, once, as the bitmap font the Connect IQ compiler takes (tools/bmfont.swift).
# It also writes resources/fonts/fonts.xml and source/Fonts.mc, the sizes the code uses.
# Run it again after changing the sizes below.
set -e
cd "$(dirname "$0")/.."
mkdir -p bin resources/fonts
[ bin/bmfont -nt tools/bmfont.swift ] || swiftc -O -o bin/bmfont tools/bmfont.swift
TTF=art/fonts/Roboto-wdth-wght.ttf
OUT=resources/fonts
FIG=(19 16 14)          # the standard size matches the reading icons in tools/icons.sh
FIG_W=600
CAP=13                  # capital height of the small texts
CAP_W=500
DIGITS='0123456789Z×-—' # only f16 also needs text for empty-field messages
rm -f "$OUT"/*.fnt "$OUT"/*.png
tops=()
for k in "${!FIG[@]}"; do
  s="${FIG[$k]}"
  if [ "$s" -eq 16 ]; then
    m=$(bin/bmfont "$TTF" "$FIG_W" "$s" "$OUT" "f$s")
  else
    m=$(bin/bmfont "$TTF" "$FIG_W" "$s" "$OUT" "f$s" "$DIGITS")
  fi
  set -- $m
  tops+=("$3")
done
set -- $(bin/bmfont "$TTF" "$CAP_W" "$CAP" "$OUT" "c$CAP")
captop="$3"
{
  echo '<fonts>'
  echo '    <!-- Written by tools/fonts.sh -->'
  for s in "${FIG[@]}"; do echo "    <font id=\"f$s\" filename=\"f$s.fnt\" antialias=\"true\" />"; done
  echo "    <font id=\"c$CAP\" filename=\"c$CAP.fnt\" antialias=\"true\" />"
  echo '</fonts>'
} > "$OUT/fonts.xml"
join() { local IFS=,; echo "$*" | sed 's/,/, /g'; }
ids=(); for s in "${FIG[@]}"; do ids+=("Rez.Fonts.f$s"); done
{
  echo 'import Toybox.Lang;'
  echo
  echo '// Written by tools/fonts.sh: do not edit. The fonts of the field and their measures.'
  echo 'module Fnt {'
  echo '    //! Figures: height (px) of the digits of each size, largest first.'
  echo "    const FIG = [$(join "${FIG[@]}")] as Array<Number>;"
  echo '    //! How far below the top of its line the digits of each size start.'
  echo "    const FIG_TOP = [$(join "${tops[@]}")] as Array<Number>;"
  echo '    //! Small texts: height (px) of the capitals, and how far below the top of the line they start.'
  echo "    const CAP = $CAP;"
  echo "    const CAP_TOP = $captop;"
  echo
  echo '    function fig(k as Number) as ResourceId {'
  echo "        var ids = [$(join "${ids[@]}")];"
  echo '        return ids[k];'
  echo '    }'
  echo
  echo '    function cap() as ResourceId {'
  echo "        return Rez.Fonts.c$CAP;"
  echo '    }'
  echo '}'
} > source/Fonts.mc
ls "$OUT"/*.fnt | wc -l | awk '{print $1, "fonts written, and source/Fonts.mc"}'
