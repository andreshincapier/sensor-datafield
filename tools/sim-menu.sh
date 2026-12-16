#!/bin/bash
# Usage: tools/sim-menu.sh <Menu> <Item> [Subitem]
# Clicks an entry of the Connect IQ simulator's menu bar (needs macOS accessibility permission),
# e.g.  tools/sim-menu.sh Settings "Trigger App Settings"
#       tools/sim-menu.sh "Data Fields" Layout "2 Fields D"
if [ -n "$3" ]; then
  osascript -e "tell application \"System Events\" to tell (first process whose name is \"simulator\") to click menu item \"$3\" of menu 1 of menu item \"$2\" of menu 1 of menu bar item \"$1\" of menu bar 1" >/dev/null
else
  osascript -e "tell application \"System Events\" to tell (first process whose name is \"simulator\") to click menu item \"$2\" of menu 1 of menu bar item \"$1\" of menu bar 1" >/dev/null
fi
