#!/bin/bash
# Installs Critter to ~/Applications, or updates it.
#
#   curl -fsSL https://raw.githubusercontent.com/kaistokes/critter/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/kaistokes/critter/main/install.sh | bash -s -- --uninstall
#
# It downloads the latest release, checks its checksum, and never asks for your password.
set -euo pipefail

RELEASE="${CRITTER_RELEASE:-https://github.com/kaistokes/critter/releases/latest/download}"
DEST="${CRITTER_DEST:-$HOME/Applications}/Critter.app"
ID=io.github.kaistokes.critter

stop_running() {
  pkill -f "^$DEST/Contents/MacOS/Critter" || return 0
  for _ in $(seq 50); do pgrep -f "^$DEST/Contents/MacOS/Critter" >/dev/null || return 0; sleep 0.1; done
}

fail() { echo "$1" >&2; exit 1; }

# In a function, so a download cut off halfway runs nothing.
main() {
  [ "$(uname)" = Darwin ] || fail "Critter only runs on a Mac."

  if [ "${1:-}" = --uninstall ]; then
    stop_running
    rm -rf "$DEST"
    defaults delete "$ID" >/dev/null 2>&1 || true
    echo "Removed Critter and its settings."
    return
  fi

  [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 ] || fail "Critter needs macOS 15 or later."

  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  app="${CRITTER_APP:-}"
  if [ -z "$app" ]; then
    echo "Downloading Critter..."
    curl -fsSL "$RELEASE/Critter.zip" -o "$work/Critter.zip"
    curl -fsSL "$RELEASE/Critter.zip.sha256" -o "$work/Critter.zip.sha256"
    (cd "$work" && shasum -a 256 -c Critter.zip.sha256 >/dev/null 2>&1) || fail "The download doesn't match its checksum, so nothing was installed."
    ditto -xk "$work/Critter.zip" "$work"
    app="$work/Critter.app"
  fi
  codesign --verify "$app" || fail "The app is damaged, so nothing was installed."

  mkdir -p "$(dirname "$DEST")"
  stop_running
  rm -rf "$DEST"
  cp -R "$app" "$DEST"
  if [ -z "${CRITTER_NO_OPEN:-}" ]; then open "$DEST"; fi
  echo "Installed $DEST"
  echo "Look for the critter in your menu bar."
}

main "$@"
