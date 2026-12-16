#!/bin/bash
# Usage: tools/sim-capture.sh <out.png>
# Saves the simulated device screen (420x600, exactly as drawn) through the simulator's own
# File > Save Screen Capture dialog, driven through accessibility (no keystrokes, no focus change).
# Unlike a window screenshot it does not depend on the window size, which macOS Stage Manager
# shrinks while the simulator is not the active stage.
# The dialog saves into its last used folder; the file gets a unique name there and is moved
# to <out.png> straight away.
OUT="${1:-logs/screen.png}"
NAME="sp-capture-$$-$RANDOM"
# The menu item only works once the app is up in the simulator: ask again until the dialog opens.
for try in 1 2 3 4 5 6 7 8 9 10; do
  osascript -e 'tell application "System Events" to tell (first process whose name is "simulator") to click menu item "Save Screen Capture" of menu 1 of menu bar item "File" of menu bar 1' >/dev/null 2>&1
  for w in 1 2 3 4 5 6 7 8; do
    UP=$(osascript -e 'tell application "System Events" to tell (first process whose name is "simulator") to return (exists window "Save")' 2>/dev/null)
    [ "$UP" = "true" ] && break 2
    sleep 0.25
  done
  sleep 1.5
done
R=$(osascript - "$NAME" <<'OSA' 2>&1
on run argv
  tell application "System Events"
    tell (first process whose name is "simulator")
      set t0 to current date
      repeat until (exists window "Save") or ((current date) - t0 > 10)
        delay 0.2
      end repeat
      -- the panel enables Save only after it has loaded its folder (about a second, more while
      -- the simulator is busy or is not the active app): wait for that before naming the file
      set t0 to current date
      repeat until (enabled of button "Save" of splitter group 1 of window "Save") or ((current date) - t0 > 8)
        delay 0.2
      end repeat
      set value of text field "Save As:" of splitter group 1 of window "Save" to ((item 1 of argv) & ".png")
      delay 0.3
      set t0 to current date
      repeat until (enabled of button "Save" of splitter group 1 of window "Save") or ((current date) - t0 > 5)
        delay 0.2
      end repeat
      if not (enabled of button "Save" of splitter group 1 of window "Save") then return "disabled"
      perform action "AXPress" of button "Save" of splitter group 1 of window "Save"
      return "pressed"
    end tell
  end tell
end run
OSA
)
F=""
[ "$R" = "pressed" ] && for i in $(seq 1 30); do
  F=$(find "$HOME/Downloads" "$HOME/Desktop" "$HOME/Documents" "$HOME/Pictures" -maxdepth 1 -name "$NAME.png" 2>/dev/null | head -1)
  [ -n "$F" ] && break
  sleep 0.3
done
if [ -z "$F" ]; then
  # leave no dialog behind
  osascript -e 'tell application "System Events" to tell (first process whose name is "simulator") to perform action "AXPress" of button "Cancel" of splitter group 1 of window "Save"' >/dev/null 2>&1
  if [ "$R" = "disabled" ]; then
    echo "screen capture failed ($OUT): the dialog's Save button stayed disabled; bring the simulator to the front and retry"
  else
    echo "screen capture failed ($OUT) $R"
  fi
  exit 1
fi
mkdir -p "$(dirname "$OUT")"
mv -f "$F" "$OUT"
sips -g pixelWidth -g pixelHeight "$OUT" | tail -2 | tr '\n' ' '; echo "-> $OUT"
