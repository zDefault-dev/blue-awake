#!/bin/bash
# Installs Blue Awake: downloads the newest release, checks it, puts it into Applications and opens it.
# It changes nothing else on your Mac. uninstall.sh removes everything again.
set -euo pipefail

FROM="${BLUE_AWAKE_FROM:-https://github.com/zDefault-dev/blue-awake/releases/latest/download}"

fail() { echo "Blue Awake: $1" >&2; exit 1; }

# Everything is inside a function, so a download that stops halfway runs nothing.
main() {
  [ "$(uname -s)" = "Darwin" ] || fail "this app only runs on a Mac."
  local version; version="$(sw_vers -productVersion)"
  [ "${version%%.*}" -ge 13 ] || fail "you need macOS 13 or newer. This Mac has $version."

  work="$(mktemp -d)"
  trap 'rm -rf "$work"' EXIT

  echo "Downloading Blue Awake"
  curl -fL --progress-bar -o "$work/Blue-Awake.zip" "$FROM/Blue-Awake.zip" || fail "the download did not work."
  curl -fsSL -o "$work/Blue-Awake.zip.sha256" "$FROM/Blue-Awake.zip.sha256" || fail "the download did not work."
  (cd "$work" && shasum -a 256 -c Blue-Awake.zip.sha256 >/dev/null) || fail "the download is damaged. Please try again."
  ditto -x -k "$work/Blue-Awake.zip" "$work"
  codesign --verify --strict "$work/Blue Awake.app" || fail "the download is damaged. Please try again."

  local folder="/Applications"
  if [ ! -w "$folder" ]; then folder="$HOME/Applications"; mkdir -p "$folder"; fi

  if pkill -x "Blue Awake"; then sleep 2; fi
  rm -rf "$folder/Blue Awake.app"
  ditto "$work/Blue Awake.app" "$folder/Blue Awake.app"
  open "$folder/Blue Awake.app"

  echo "Done. Look for the eye in your menu bar, at the top right."
}

main
