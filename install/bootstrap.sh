#!/usr/bin/env bash
# Bootstrap for SDDM Serpantinum Sync.
# Downloads the installer, then runs it.
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/NatDev3/sddm-serpantinum-sync/main/install/bootstrap.sh | bash
set -e

main() {
  local slug="${REPO_SLUG:-NatDev3/sddm-serpantinum-sync}"
  local branch="${SDDM_SYNC_BRANCH:-main}"
  local dir
  dir="$(mktemp -d)"
  trap 'rm -rf "$dir"' EXIT

  curl -fsSL "https://raw.githubusercontent.com/${slug}/${branch}/install/install.sh" -o "$dir/install.sh"

  # Leave a stored copy so update/uninstall work without re-downloading.
  CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/sddm-serpantinum-sync"
  mkdir -p "$CACHE_DIR" 2>/dev/null || true
  cp "$dir/install.sh" "$CACHE_DIR/install.sh" 2>/dev/null || true

  if [ -t 0 ]; then
    bash "$dir/install.sh" "$@"
  elif [ -r /dev/tty ]; then
    bash "$dir/install.sh" "$@" < /dev/tty
  else
    bash "$dir/install.sh" "$@"
  fi
}

main "$@"
