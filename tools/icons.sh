#!/bin/bash
# Usage: tools/icons.sh
# Makes the pictures of the field from art/ into resources/drawables:
#
#   the sensor inside each arc                  art/power, radar, di2, hr
#       i<type 0-3><a active | g dimmed><size index>.png
#       (the dimmed one is for a sensor without connection)
#   the small icon beside the reading: art/m-power, m-radar, m-di2, m-hr
#       m<type 0-3>.png                                  same 19 px box height
#   dark-mode versions have a d prefix and edges blended over the dark background.
#
# Each one is a .png of yours (square, transparent background: a photo of your own sensor, say)
# or else the .svg that comes with the project. The sizes are those the field asks for
# (Pics.SIZES and ICON_HEIGHT): every size is drawn on its own, nothing is scaled on the Edge.
# Needs ImageMagick (magick); the .svg ones are drawn by macOS itself (tools/svg2png.swift).
# It also writes source/Pics.mc, the list of those pictures and sizes that the code uses.
# Run it again after changing art/.
set -e
cd "$(dirname "$0")/.."
mkdir -p bin
[ bin/svg2png -nt tools/svg2png.swift ] || swiftc -O -o bin/svg2png tools/svg2png.swift
OUT=resources/drawables
SIZES=(24 32 40 48 56 66 74 16)  # the compact size is last to keep the existing resource IDs
ICON_HEIGHT=19        # same height as the standard digits in tools/fonts.sh
ICON_INK=16           # height of the silhouette inside the box
NAMES=(power radar di2 hr)
ICON_TYPES=(0 1 2 3)    # the types whose reading takes an icon
LIGHT_BG='#F7F7F7'    # Col.BG in source/Blocks.mc
DARK_BG='#101819'     # Col.DARK_BG in source/Blocks.mc
scratch=$(mktemp -d -t sensorpage-icons)
trap 'rm -f "$scratch/icon.svg"; rmdir "$scratch"' EXIT

dark_svg() {
  # Recolour the artwork before antialiasing its edges. The screen-coloured cutouts are dark,
  # with lighter sensor bodies and accents that still read on a dark screen.
  sed -e "s/#F7F7F7/$DARK_BG/g" \
    -e 's/#2B2F36/#BEC7D0/g' -e 's/#3E444E/#98A4AF/g' -e 's/#4A515A/#929DA8/g' \
    -e 's/#5C6470/#7C8896/g' -e 's/#636B78/#737F8C/g' -e 's/#7D8590/#596675/g' \
    -e 's/#8B949E/#495563/g' -e 's/#8C95A2/#475261/g' -e 's/#A3ACB8/#354250/g' \
    -e 's/#E4E7EC/#394651/g' -e 's/#292B40/#9AA5B4/g' -e 's/#E53935/#FF625D/g' "$1"
}

draw() {    # <name> <out.png> <size> <theme prefix>
  local size="$3"
  if [ -f "art/$1.png" ]; then
    magick "art/$1.png" -background none -resize "${size}x${size}" -gravity center -extent "${size}x${size}" -strip "PNG32:$2"
  else
    local artwork="art/$1.svg"
    if [ "$4" = d ]; then
      dark_svg "$artwork" > "$scratch/icon.svg"
      artwork="$scratch/icon.svg"
    fi
    bin/svg2png "$artwork" "$2" "$((size * 4))"
    magick "$2" -filter Box -resize "${size}x${size}" -strip "PNG32:$2"
  fi
}
smooth_edges() {
  # The Edge darkens pixels with partial alpha. Blend their colors over the field's background
  # in advance while retaining a transparent mask outside the silhouette.
  magick \( "$1" -background "$2" -alpha remove -alpha off \) \
    \( "$1" -alpha extract -threshold 4% \) -compose CopyOpacity -composite -strip "PNG32:$1"
}
for prefix in '' d; do
  bg="$LIGHT_BG"
  if [ "$prefix" = d ]; then bg="$DARK_BG"; fi
  for t in 0 1 2 3; do
    n="${NAMES[$t]}"
    for k in "${!SIZES[@]}"; do
      a="$OUT/${prefix}i${t}a${k}.png"
      g="$OUT/${prefix}i${t}g${k}.png"
      draw "$n" "$a" "${SIZES[$k]}" "$prefix"
      # Fade the ink and leave the alpha channel alone, including the antialiased edges.
      magick "$a" -colorspace Gray -colorspace sRGB -channel RGB -fill "$bg" -colorize 62% +channel -strip "PNG32:$g"
      smooth_edges "$a" "$bg"
      smooth_edges "$g" "$bg"
    done
  done
  for t in "${ICON_TYPES[@]}"; do
    out="$OUT/${prefix}m${t}.png"
    draw "m-${NAMES[$t]}" "$out" "$((ICON_HEIGHT * 4))" "$prefix"
    magick "$out" -trim +repage -filter Box -resize "x$ICON_INK" \
      -background none -gravity center -extent "x$ICON_HEIGHT" -strip "PNG32:$out"
    smooth_edges "$out" "$bg"
  done
done
{
  echo '<drawables>'
  echo '    <bitmap id="LauncherIcon" filename="launcher_icon.svg" dithering="none" />'
  echo '    <!-- Written by tools/icons.sh. Keep the transparent mask and blended edge colors. -->'
  for prefix in '' d; do
    for t in 0 1 2 3; do
      for st in a g; do for k in "${!SIZES[@]}"; do
        id="${prefix}i${t}${st}${k}"
        echo "    <bitmap id=\"$id\" filename=\"$id.png\" packingFormat=\"png\" automaticPalette=\"false\" />"
      done; done
    done
    for t in "${ICON_TYPES[@]}"; do
      id="${prefix}m${t}"
      echo "    <bitmap id=\"$id\" filename=\"$id.png\" packingFormat=\"png\" automaticPalette=\"false\" />"
    done
  done
  echo '</drawables>'
} > "$OUT/drawables.xml"
# The same list for the code: sizes and resource ids.
ids() {     # <prefix and states...> : resource ids, comma separated
  local out=""
  for id in "$@"; do out="$out${out:+, }Rez.Drawables.$id"; done
  echo "$out"
}
{
  echo 'import Toybox.Lang;'
  echo
  echo '// Written by tools/icons.sh: do not edit. The pictures of the field and their sizes.'
  echo 'module Pics {'
  echo '    //! Sizes (px) of the sensor pictures that go inside the arcs.'
  echo "    const SIZES = [$(IFS=,; echo "${SIZES[*]}" | sed 's/,/, /g')] as Array<Number>;"
  echo '    //! Height of the box used by all reading icons.'
  echo "    const ICON_HEIGHT = $ICON_HEIGHT;"
  echo "    const ICON_COUNT = ${#ICON_TYPES[@]};"
  echo '    const POWER_ICON = 0;'
  echo '    const RADAR_ICON = 1;'
  echo '    const DI2_ICON = 2;'
  echo '    const HR_ICON = 3;'
  echo
  echo '    //! Picture in size SIZES[k], with the current theme and connection state.'
  echo '    function sensor(type as Number, grey as Boolean, k as Number, dark as Boolean) as ResourceId {'
  echo '        var ids = dark ? ['
  for prefix in d ''; do
    if [ -z "$prefix" ]; then echo '        ] : ['; fi
    for t in 0 1 2 3; do for st in a g; do
      list=(); for k in "${!SIZES[@]}"; do list+=("${prefix}i${t}${st}${k}"); done
      sep=","; [ "$t$st" = "3g" ] && sep=""
      echo "            $(ids "${list[@]}")$sep"
    done; done
  done
  echo '        ];'
  echo "        return ids[(type * 2 + (grey ? 1 : 0)) * ${#SIZES[@]} + k];"
  echo '    }'
  echo
  echo '    //! Icon beside a reading in the current theme.'
  echo '    function icon(index as Number, dark as Boolean) as ResourceId {'
  for prefix in d ''; do
    list=(); for t in "${ICON_TYPES[@]}"; do list+=("${prefix}m${t}"); done
    if [ "$prefix" = d ]; then
      echo "        var ids = dark ? [$(ids "${list[@]}")] :"
    else
      echo "            [$(ids "${list[@]}")];"
    fi
  done
  echo '        return ids[index];'
  echo '    }'
  echo '}'
} > source/Pics.mc
echo "$((2 * (8 * ${#SIZES[@]} + ${#ICON_TYPES[@]}))) pictures written, and source/Pics.mc"
