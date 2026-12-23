#!/bin/bash
# Quits Blue Awake and removes the app, its settings and its folder.
set -euo pipefail

main() {
  # As soon as the app is gone, its watcher lets the Mac sleep again.
  if pkill -x "Blue Awake"; then sleep 3; fi
  rm -rf "/Applications/Blue Awake.app" "$HOME/Applications/Blue Awake.app" "$HOME/Library/Application Support/Blue Awake"
  defaults delete com.blaubeermus.awake 2>/dev/null || true
  if pmset -g | grep -Eq "SleepDisabled[[:space:]]+1"; then
    echo "Blue Awake is gone, but something else still keeps this Mac awake."
    echo "To switch that off: sudo pmset -a disablesleep 0"
  else
    echo "Blue Awake is gone. Your Mac sleeps as usual."
  fi
}

main
