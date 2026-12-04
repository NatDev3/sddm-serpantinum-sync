#!/usr/bin/env bash
# install.sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026
# SDDM theme by Darkkal44 / Qylock, Serpantinum by ilyamiro.
set -euo pipefail

VERSION="1.3.1"
REPO_RAW="https://raw.githubusercontent.com/NatDev3/sddm-serpantinum-sync/main/install/install.sh"
USER_NAME="${USER:-$(whoami)}"
HOME_DIR="${HOME:-/home/$USER_NAME}"
SCRIPTS_DIR="$HOME_DIR/scripts"
SERVICE_DIR="$HOME_DIR/.config/systemd/user"
THEME_DIR="/usr/share/sddm/themes/material-you"
PALETTE="$HOME_DIR/.local/state/serpantinum/qs_matugen_colors.json"
LOG_DIR="$HOME_DIR/.local/state/sddm-sync"
LOG_FILE="$LOG_DIR/install.log"

YES=0; DO_UNINSTALL=0; DO_CHECK=0; DO_UPDATE=0; DO_REINSTALL=0; MENU_CHOSE=0
for arg in "$@"; do
  case "$arg" in
    --yes|-y) YES=1 ;;
    --update) DO_UPDATE=1 ;;
    --reinstall) DO_REINSTALL=1 ;;
    --uninstall) DO_UNINSTALL=1 ;;
    --check) DO_CHECK=1 ;;
    --version) echo "install.sh $VERSION"; exit 0 ;;
    --help|-h) echo "Usage: bash install/install.sh [--yes] [--update] [--reinstall] [--uninstall] [--check] [--version]"; echo "  --yes        skip the confirm prompt (full install)"; echo "  --update     replace the scripts with this version, keep settings and backups (no prompt)"; echo "  --reinstall  full install again, no prompt"; echo "  --uninstall  remove watcher + service + sudoers rule, restore original theme"; echo "  --check      verify install only, change nothing"; echo "  --version    print version and exit"; echo "If SDDM sync is already installed and no flag is given, the installer asks what to do (update / reinstall / uninstall / cancel)."; exit 0 ;;
    *) echo "Unknown option: $arg (try --help)"; exit 1 ;;
  esac
done

# Arch / CachyOS only.
if [ ! -f /etc/arch-release ] && ! command -v pacman >/dev/null 2>&1; then
  echo "ERROR: this installer supports Arch Linux / CachyOS (pacman) only."
  echo "You are not on Arch. Install the requirements manually (matugen, ffmpeg, python3, inotify-tools, git), then copy sddm-sync.sh + sddm-watch.sh by hand."
  exit 1
fi

log() { echo "[$(date '+%H:%M:%S')] $*"; }
mkdir -p "$LOG_DIR"
# Log to install.log
exec > >(tee -a "$LOG_FILE") 2>&1

# Already installed? Ask what to do instead of blindly reinstalling.
# --uninstall / --check / --update / --reinstall / --yes skip the menu.
installed_version() {
  local cli="$HOME_DIR/.local/bin/sddm-sync"
  if [ -x "$cli" ]; then
    "$cli" version --no-check 2>/dev/null | awk 'NR==1 {print $2}'
  fi
}
# ver_cmp: -1 if $1 < $2, 0 if equal, 1 if $1 > $2
ver_cmp() {
  if [ "$1" = "$2" ]; then echo 0; return; fi
  if [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" = "$1" ]; then echo -1; else echo 1; fi
}
# Read one line from the terminal, even when piped (same trick as the confirm prompt).
read_choice() {
  if [ -t 0 ]; then
    read -r -p "$1" REPLY
  elif [ -r /dev/tty ]; then
    read -r -p "$1" REPLY < /dev/tty
  else
    echo "No terminal available - re-run with --update, --reinstall, --uninstall or --yes."
    exit 0
  fi
}
if [ "$DO_UNINSTALL" -eq 0 ] && [ "$DO_CHECK" -eq 0 ] && [ "$DO_UPDATE" -eq 0 ] && [ "$DO_REINSTALL" -eq 0 ] && [ "$YES" -eq 0 ]; then
  if [ -x "$HOME_DIR/.local/bin/sddm-sync" ] || [ -f "$SCRIPTS_DIR/sddm-sync.sh" ]; then
    INSTALLED_VER="$(installed_version)"
    # Only trust a version that looks like one (1.0.0); anything else counts as unknown.
    case "$INSTALLED_VER" in
      ''|*[!0-9.]*|.*) INSTALLED_VER="" ;;
    esac
    echo "== SDDM sync installer v$VERSION - user $USER_NAME =="
    if [ -n "$INSTALLED_VER" ]; then
      CMP="$(ver_cmp "$INSTALLED_VER" "$VERSION")"
      case "$CMP" in
        -1)
          echo "SDDM sync v$INSTALLED_VER is already installed - this installer is v$VERSION."
          echo "What do you want to do?"
          echo "  1) Update     - replace the scripts with v$VERSION, keep settings and backups"
          echo "  2) Reinstall  - full install again (fixes broken installs)"
          echo "  3) Uninstall  - remove everything, restore the original theme"
          echo "  4) Cancel     - change nothing"
          read_choice "Choice [1-4]: "
          case "$REPLY" in
            1) DO_UPDATE=1; MENU_CHOSE=1 ;;
            2) DO_REINSTALL=1; MENU_CHOSE=1 ;;
            3) DO_UNINSTALL=1; MENU_CHOSE=1 ;;
            *) echo "Cancelled. Nothing was changed."; exit 0 ;;
          esac
          ;;
        0)
          echo "SDDM sync v$VERSION is already installed - same as this installer."
          echo "What do you want to do?"
          echo "  1) Reinstall  - full install again (fixes broken installs)"
          echo "  2) Uninstall  - remove everything, restore the original theme"
          echo "  3) Cancel     - change nothing"
          read_choice "Choice [1-3]: "
          case "$REPLY" in
            1) DO_REINSTALL=1; MENU_CHOSE=1 ;;
            2) DO_UNINSTALL=1; MENU_CHOSE=1 ;;
            *) echo "Cancelled. Nothing was changed."; exit 0 ;;
          esac
          ;;
        1)
          echo "SDDM sync v$INSTALLED_VER is already installed - newer than this installer (v$VERSION)."
          echo "What do you want to do?"
          echo "  1) Reinstall  - downgrade to v$VERSION (full install again)"
          echo "  2) Uninstall  - remove everything, restore the original theme"
          echo "  3) Cancel     - change nothing"
          read_choice "Choice [1-3]: "
          case "$REPLY" in
            1) DO_REINSTALL=1; MENU_CHOSE=1 ;;
            2) DO_UNINSTALL=1; MENU_CHOSE=1 ;;
            *) echo "Cancelled. Nothing was changed."; exit 0 ;;
          esac
          ;;
      esac
    else
      echo "SDDM sync is already installed, but its version could not be read."
      echo "What do you want to do?"
      echo "  1) Reinstall  - full install again (fixes broken installs)"
      echo "  2) Uninstall  - remove everything, restore the original theme"
      echo "  3) Cancel     - change nothing"
      read_choice "Choice [1-3]: "
      case "$REPLY" in
        1) DO_REINSTALL=1; MENU_CHOSE=1 ;;
        2) DO_UNINSTALL=1; MENU_CHOSE=1 ;;
        *) echo "Cancelled. Nothing was changed."; exit 0 ;;
      esac
    fi
  fi
fi

# Uninstall
if [ "$DO_UNINSTALL" -eq 1 ]; then
  echo "== Uninstalling SDDM sync v$VERSION =="
  systemctl --user disable --now sddm-sync-watcher.service 2>/dev/null || true
  rm -f "$SERVICE_DIR/sddm-sync-watcher.service"
  systemctl --user daemon-reload 2>/dev/null || true
  sudo rm -f /etc/sudoers.d/sddm-sync 2>/dev/null || true
  # Restore the original theme
  if [ -f "$THEME_DIR/Main.qml.orig" ]; then
    sudo cp "$THEME_DIR/Main.qml.orig" "$THEME_DIR/Main.qml"
    sudo rm -f "$THEME_DIR/Main.qml.orig"
    echo "Restored original Main.qml from Main.qml.orig"
  elif [ -f "$THEME_DIR/Main.qml.bak" ]; then
    sudo cp "$THEME_DIR/Main.qml.bak" "$THEME_DIR/Main.qml"
    echo "Restored original Main.qml from Main.qml.bak"
  else
    echo "NOTE: no Main.qml backup found - theme colours stay as they are."
  fi
  if [ -f "$THEME_DIR/bg_dark.jpg.bak" ]; then
    sudo cp "$THEME_DIR/bg_dark.jpg.bak" "$THEME_DIR/bg_dark.jpg"
    sudo cp "$THEME_DIR/bg_dark.jpg.bak" "$THEME_DIR/bg.jpg"
    echo "Restored original SDDM background."
  fi
  sudo chmod 644 "$THEME_DIR/Main.qml" "$THEME_DIR/bg_dark.jpg" "$THEME_DIR/bg.jpg" 2>/dev/null || true
  # Delete the scripts and backups we made.
  rm -f "$SCRIPTS_DIR/sddm-sync.sh" "$SCRIPTS_DIR/sddm-watch.sh"
  rm -f "$SCRIPTS_DIR/sddm-sync.sh.bak" "$SCRIPTS_DIR/sddm-watch.sh.bak"
  rm -f "$HOME_DIR/.local/bin/sddm-sync"
  sudo rm -f "$THEME_DIR/Main.qml.bak" "$THEME_DIR/bg_dark.jpg.bak" 2>/dev/null || true
  rm -rf "$LOG_DIR"
  rm -rf "$HOME_DIR/.local/share/sddm-sync"
  # Delete the stored installer copy last.
  rm -rf "${XDG_CACHE_HOME:-$HOME_DIR/.cache}/sddm-serpantinum-sync"
  echo "Done. SDDM is back to its original theme - nothing left behind."
  exit 0
fi

# Check only
check_one() { command -v "$1" >/dev/null 2>&1 && echo "OK   $1" || echo "MISS $1 ($2)"; }
if [ "$DO_CHECK" -eq 1 ]; then
  echo "== Check (no changes) =="
  check_one serpantinum "Serpantinum - required, install it first"
  check_one matugen "pacman: matugen"
  check_one ffmpeg "pacman: ffmpeg"
  check_one python3 "pacman: python"
  check_one inotifywait "pacman: inotify-tools"
  check_one git "pacman: git"
  [ -d "$THEME_DIR" ] && echo "OK   theme $THEME_DIR" || echo "MISS theme $THEME_DIR (auto-downloaded on install)"
  [ -f "$PALETTE" ] && echo "OK   palette $PALETTE" || echo "MISS palette (appears after first wallpaper change)"
  systemctl --user is-active --quiet sddm-sync-watcher.service && echo "OK   watcher running" || echo "MISS watcher not running"
  [ -f /etc/sudoers.d/sddm-sync ] && echo "OK   sudoers rule" || echo "MISS sudoers rule"
  ls -l --time-style=+%H:%M "$THEME_DIR/bg_dark.jpg" 2>/dev/null || true
  exit 0
fi

if [ "$MENU_CHOSE" -eq 0 ]; then
  echo "== SDDM sync installer v$VERSION - user $USER_NAME =="
fi
if [ "$YES" -eq 0 ] && [ "$MENU_CHOSE" -eq 0 ] && [ "$DO_UPDATE" -eq 0 ] && [ "$DO_REINSTALL" -eq 0 ]; then
  # Read from /dev/tty when piped, so the prompt still works.
  if [ -t 0 ]; then
    read -r -p "Do you want to install SDDM Serpantinum theme sync? [y/N] " answer
  elif [ -r /dev/tty ]; then
    read -r -p "Do you want to install SDDM Serpantinum theme sync? [y/N] " answer < /dev/tty
  else
    echo "No terminal available for the confirm prompt - re-run with --yes."
    exit 0
  fi
  case "$answer" in y|Y|yes|YES) echo "Installing..." ;; *) echo "Cancelled. Nothing was changed."; exit 0 ;; esac
fi

# Requirements - skipped on update, the scripts are the only thing changing.
ensure_pkg() {
  local cmd="$1" pkg="$2" aur_pkg="${3:-$2}"
  if command -v "$cmd" >/dev/null 2>&1; then log "OK: $cmd"; return 0; fi
  log "Missing: $cmd - installing $pkg..."
  if sudo pacman -Sy --noconfirm --needed "$pkg" 2>/dev/null; then
    command -v "$cmd" >/dev/null 2>&1 && return 0
  fi
  if command -v paru >/dev/null 2>&1; then
    paru -S --noconfirm --needed "$aur_pkg" && return 0
  elif command -v yay >/dev/null 2>&1; then
    yay -S --noconfirm --needed "$aur_pkg" && return 0
  else
    log "No AUR helper - cloning AUR package $aur_pkg via git..."
    local tmp; tmp="$(mktemp -d)"
    git clone "https://aur.archlinux.org/$aur_pkg.git" "$tmp/$aur_pkg" && (cd "$tmp/$aur_pkg" && makepkg -si --noconfirm)
    local rc=$?; rm -rf "$tmp"; [ "$rc" -eq 0 ] && return 0
  fi
  echo "ERROR: could not install $pkg ($cmd still missing)."; exit 1
}

if [ "$DO_UPDATE" -eq 0 ]; then
  # git first, the self-update below needs it
  ensure_pkg git git
  # Self-update: if this installer lives in a git repo, pull the latest version first
  if [ -d "$(dirname "$0")/.git" ]; then
    log "Updating installer from git..."
    git -C "$(dirname "$0")" pull --ff-only || log "NOTE: git pull failed - continuing with the local copy."
  fi
fi
# Keep a copy of this installer, so update/uninstall work without the Downloads folder.
SHARE_DIR="${XDG_CACHE_HOME:-$HOME_DIR/.cache}/sddm-serpantinum-sync"
mkdir -p "$SHARE_DIR"
# Only copy when $0 is a real file and differs from the stored copy.
# (When update runs the stored copy itself, $0 IS the stored copy - skip it.)
if [ -f "$0" ]; then
  if cmp -s "$0" "$SHARE_DIR/install.sh"; then
    log "Stored installer copy already up to date at $SHARE_DIR/install.sh"
  else
    cp "$0" "$SHARE_DIR/install.sh"
    chmod +x "$SHARE_DIR/install.sh"
    log "Stored installer copy at $SHARE_DIR/install.sh"
  fi
else
  # Piped install ($0 is not a file): fetch our own copy so update/uninstall work later.
  DL_TMP="$(mktemp)" || DL_TMP=""
  if [ -n "$DL_TMP" ] && curl -fsSL --max-time 30 "$REPO_RAW" -o "$DL_TMP" && [ -s "$DL_TMP" ] && bash -n "$DL_TMP"; then
    cp "$DL_TMP" "$SHARE_DIR/install.sh"
    chmod +x "$SHARE_DIR/install.sh"
    log "Stored installer copy at $SHARE_DIR/install.sh (fetched, piped install)"
  else
    log "WARNING: piped install, could not store an installer copy - update/uninstall will download it when needed."
  fi
  [ -n "$DL_TMP" ] && rm -f "$DL_TMP" || true
fi

if [ "$DO_UPDATE" -eq 0 ]; then
  ensure_pkg python3 python
  ensure_pkg ffmpeg ffmpeg
  ensure_pkg matugen matugen
  ensure_pkg inotifywait inotify-tools

  # Serpantinum is required, this installer does not install it.
  command -v serpantinum >/dev/null 2>&1 || { echo "ERROR: 'serpantinum' not found. This sync is for Serpantinum users - install Serpantinum first (curl -fsSL install.serpantinum.dev | bash), then re-run."; exit 1; }
fi

# Theme missing, download it - skipped on update, the theme is already there.
if [ "$DO_UPDATE" -eq 0 ] && [ ! -d "$THEME_DIR" ]; then
  log "Theme missing - downloading automatically from Darkkal44/qylock..."
  QYLOCK_TMP="$(mktemp -d)"
  git clone --depth 1 https://github.com/Darkkal44/qylock.git "$QYLOCK_TMP/qylock"
  THEME_SRC="$(find "$QYLOCK_TMP/qylock/themes" -maxdepth 2 -type d -iname "*material-you*" -print -quit)"
  [ -n "$THEME_SRC" ] || { rm -rf "$QYLOCK_TMP"; echo "ERROR: material-you theme not found in qylock repo."; exit 1; }
  sudo mkdir -p "$THEME_DIR"
  sudo cp -r "$THEME_SRC"/. "$THEME_DIR"/
  sudo chmod -R a+r "$THEME_DIR"
  sudo mkdir -p /etc/sddm.conf.d
  printf '[Theme]\nCurrent=material-you\nThemeDir=/usr/share/sddm/themes\n' | sudo tee /etc/sddm.conf.d/serpantinum-theme.conf >/dev/null
  log "Theme installed."
fi
# Pristine Main.qml.orig - the sync patches Main.qml from it, and a theme
# reinstall deletes it. Keep a stored copy and restore from it whenever
# the theme one is missing. Runs on install, update and reinstall.
PRISTINE_STORE="$HOME_DIR/.local/share/sddm-sync/Main.qml.orig"
PRISTINE_RAW="https://raw.githubusercontent.com/NatDev3/sddm-serpantinum-sync/main/install/Main.qml.orig"
mkdir -p "$(dirname "$PRISTINE_STORE")"
BUNDLE_SRC=""
if [ -f "$(dirname "$0")/Main.qml.orig" ]; then
  BUNDLE_SRC="$(dirname "$0")/Main.qml.orig"
fi
if [ -n "$BUNDLE_SRC" ]; then
  cp "$BUNDLE_SRC" "$PRISTINE_STORE"
  log "Stored pristine Main.qml.orig"
elif curl -fsSL --max-time 30 "$PRISTINE_RAW" -o "$PRISTINE_STORE" && [ -s "$PRISTINE_STORE" ] && grep -q 'cDark' "$PRISTINE_STORE"; then
  log "Stored pristine Main.qml.orig (downloaded)"
  BUNDLE_SRC="$PRISTINE_STORE"
else
  rm -f "$PRISTINE_STORE"
  log "WARNING: could not obtain the pristine Main.qml.orig - sync recovery will be unavailable"
fi
# Drift guard: upstream Qylock moved on, and the patcher only knows the
# version this bundle came from. If the theme's Main.qml is not that
# version, replace it with the bundled pristine file.
if [ -n "$BUNDLE_SRC" ] && [ -f "$THEME_DIR/Main.qml" ] && ! grep -q 'cDark' "$THEME_DIR/Main.qml"; then
  log "Theme Main.qml is not the expected version - replacing it with the bundled pristine copy..."
  sudo cp "$BUNDLE_SRC" "$THEME_DIR/Main.qml" || log "WARNING: could not replace Main.qml"
  sudo cp "$BUNDLE_SRC" "$THEME_DIR/Main.qml.orig" || log "WARNING: could not save Main.qml.orig"
  sudo cp "$BUNDLE_SRC" "$THEME_DIR/Main.qml.bak" || log "WARNING: could not save Main.qml.bak"
fi
# Restore a missing .orig from the stored pristine copy.
if [ -d "$THEME_DIR" ] && [ ! -f "$THEME_DIR/Main.qml.orig" ] && [ -f "$PRISTINE_STORE" ]; then
  log "Main.qml.orig is missing - restoring the pristine copy..."
  sudo cp "$PRISTINE_STORE" "$THEME_DIR/Main.qml.orig" || log "WARNING: could not restore Main.qml.orig"
fi
[ -f "$PALETTE" ] || log "NOTE: palette file not found yet - it appears after first wallpaper change."

mkdir -p "$SCRIPTS_DIR" "$SERVICE_DIR" "$LOG_DIR"

# Backups - keep the untouched theme file, patch from that every time.
# Theme backups are skipped on update, they already exist from the first install.
if [ "$DO_UPDATE" -eq 0 ]; then
  if [ ! -f "$THEME_DIR/Main.qml.orig" ]; then
    if [ -f "$THEME_DIR/Main.qml.bak" ]; then
      log "Using existing Main.qml.bak as pristine template..."
      sudo cp "$THEME_DIR/Main.qml.bak" "$THEME_DIR/Main.qml.orig"
    else
      log "Saving pristine Main.qml.orig..."
      sudo cp "$THEME_DIR/Main.qml" "$THEME_DIR/Main.qml.orig"
      sudo cp "$THEME_DIR/Main.qml" "$THEME_DIR/Main.qml.bak"
    fi
  fi
  [ -f "$THEME_DIR/bg_dark.jpg.bak" ] || sudo cp "$THEME_DIR/bg_dark.jpg" "$THEME_DIR/bg_dark.jpg.bak" 2>/dev/null || true
fi
[ -f "$SCRIPTS_DIR/sddm-sync.sh" ] && cp "$SCRIPTS_DIR/sddm-sync.sh" "$SCRIPTS_DIR/sddm-sync.sh.bak"
[ -f "$SCRIPTS_DIR/sddm-watch.sh" ] && cp "$SCRIPTS_DIR/sddm-watch.sh" "$SCRIPTS_DIR/sddm-watch.sh.bak"

# sddm-sync.sh
cat > "$SCRIPTS_DIR/sddm-sync.sh" << 'EOF'
#!/usr/bin/env bash
# SDDM sync - dark from the Serpantinum palette, light from its accent
# Usage: bash ~/scripts/sddm-sync.sh [--force] [--dry-run]
set -euo pipefail
THEME_DIR="/usr/share/sddm/themes/material-you"
PALETTE="$HOME/.local/state/serpantinum/qs_matugen_colors.json"
LOG_DIR="$HOME/.local/state/sddm-sync"
LOG_FILE="$LOG_DIR/sync.log"
LOCK_FILE="$LOG_DIR/sync.lock"
FORCE=0; DRY_RUN=0
for arg in "$@"; do case "$arg" in --force) FORCE=1 ;; --dry-run) DRY_RUN=1 ;; esac; done

mkdir -p "$LOG_DIR"
exec 9>"$LOCK_FILE"
flock -n 9 || { echo "$(date '+%H:%M:%S') sync already running, skipping" >> "$LOG_FILE"; exit 0; }
log() {
  # Rotate the log if it passes 1 MB, keep the last 500 lines.
  if [ -f "$LOG_FILE" ] && [ "$(stat -c%s "$LOG_FILE")" -gt 1048576 ]; then
    tail -n 500 "$LOG_FILE" > "$LOG_FILE.tmp" && mv "$LOG_FILE.tmp" "$LOG_FILE"
    echo "$(date '+%Y-%m-%d %H:%M:%S') [log] rotated sync.log (was over 1 MB, kept last 500 lines)" >> "$LOG_FILE"
  fi
  echo "$(date '+%Y-%m-%d %H:%M:%S') $*" | tee -a "$LOG_FILE";
}
trap 'log "ERROR: sync failed at line $LINENO"' ERR

# Skip if nothing changed, unless --force
STATE_FILE="$LOG_DIR/last-state"
# The wallpaper query talks to the running serpantinum shell, so it needs the
# graphical session (WAYLAND_DISPLAY). if the watcher starts before the
# session was ready, fail clearly instead of dying silently at the query.
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
  log "ERROR: WAYLAND_DISPLAY not set - the watcher is not running in grapichal session (service must be WantedBy=graphical-session.target)"
  exit 1
fi
WALLPAPER="$(serpantinum info wallpaper)"
[ -n "$WALLPAPER" ] || { log "ERROR: serpantinum info wallpaper returned empty"; exit 1; }
[ -f "$WALLPAPER" ] || { log "ERROR: wallpaper file not found: $WALLPAPER"; exit 1; }
CURRENT_STATE="$WALLPAPER|$(sha256sum "$PALETTE" 2>/dev/null | cut -d' ' -f1)"
if [ "$FORCE" -eq 0 ] && [ -f "$STATE_FILE" ] && [ "$(cat "$STATE_FILE")" = "$CURRENT_STATE" ]; then
  log "Wallpaper + palette unchanged - skipping (use --force to re-sync)"
  exit 0
fi

# Private temp dir, not /tmp
TMPDIR_WORK="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_WORK"' EXIT
TMP_BG="$TMPDIR_WORK/sddm-bg.jpg"
TMP_QML="$TMPDIR_WORK/Main.qml"
TMP_JSON="$TMPDIR_WORK/matugen.json"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/sddm-sync"
SRC_QML="$THEME_DIR/Main.qml.orig"
PRISTINE_STORE="$HOME/.local/share/sddm-sync/Main.qml.orig"
PRISTINE_RAW="https://raw.githubusercontent.com/NatDev3/sddm-serpantinum-sync/main/install/Main.qml.orig"
# Never patch Main.qml itself: it is already patched, so the patcher would
# fail on it. If the pristine template is gone (theme reinstalled), restore
# it from the stored copy, or download it, before patching.
if [ ! -f "$SRC_QML" ]; then
  log "Main.qml.orig is missing (theme was reinstalled?) - restoring the pristine copy..."
  mkdir -p "$RUNTIME_DIR"
  if [ -f "$PRISTINE_STORE" ]; then
    cp "$PRISTINE_STORE" "$RUNTIME_DIR/Main.qml.orig" || { log "ERROR: could not read the stored pristine copy - re-run the installer (Reinstall) to restore Main.qml.orig"; exit 1; }
  elif curl -fsSL --max-time 30 "$PRISTINE_RAW" -o "$RUNTIME_DIR/Main.qml.orig" && [ -s "$RUNTIME_DIR/Main.qml.orig" ] && grep -q 'cDark' "$RUNTIME_DIR/Main.qml.orig"; then
    log "Downloaded pristine Main.qml.orig"
    mkdir -p "$(dirname "$PRISTINE_STORE")"
    cp "$RUNTIME_DIR/Main.qml.orig" "$PRISTINE_STORE"
  else
    rm -f "$RUNTIME_DIR/Main.qml.orig"
    log "ERROR: Main.qml.orig is missing and no pristine copy is available - re-run the installer (Reinstall) to restore Main.qml.orig"
    exit 1
  fi
  sudo cp "$RUNTIME_DIR/Main.qml.orig" "$THEME_DIR/Main.qml.orig" || { log "ERROR: could not restore Main.qml.orig - re-run the installer (Reinstall) to restore Main.qml.orig"; exit 1; }
  log "Restored Main.qml.orig from the pristine copy"
fi

# Background - frame 10 for video, copy for image
case "$WALLPAPER" in
  *.mp4|*.webm|*.mkv|*.mov)
    ffmpeg -y -loglevel error -i "$WALLPAPER" -vf "select=eq(n\,10)" -vframes 1 "$TMP_BG" ;;
  *) cp "$WALLPAPER" "$TMP_BG" ;;
esac

# Light palette from the accent
ACCENT="$(python3 -c "import json; print(json.load(open('$PALETTE'))['mauve'])")"
matugen color hex "$ACCENT" --mode dark --json hex --dry-run > "$TMP_JSON"

# Patch both sides, from the untouched file
python3 - "$PALETTE" "$TMP_JSON" "$SRC_QML" "$TMP_QML" << 'PYEOF'
import json, sys, re
p = json.load(open(sys.argv[1]))
m = json.load(open(sys.argv[2]))['colors']
qml = open(sys.argv[3]).read()
def rgba(hexcol, alpha):
    h = hexcol.lstrip('#'); r,g,b = (int(h[i:i+2],16)/255 for i in (0,2,4))
    return f"Qt.rgba({r:.3f}, {g:.3f}, {b:.3f}, {alpha})"
def light(role): return m[role]['light']['color']
dark = {'cText': p['text'], 'cDark': p['mauve'], 'cMid': p['green'],
  'cSurfaceHover': p['surface1'], 'cField': p['surface1'],
  'cFieldBox': p['surface2'], 'cSurfaceSolid': p['mantle'],
  'cOnAccent': p['crust'], 'cRed': p['red'], 'cBusy': p['mauve'],
  'cMenu1': p['green'], 'cMenu2': p['mauve'], 'cMenuDanger': p['red']}
light_map = {'cText': 'on_surface', 'cDark': 'primary', 'cMid': 'secondary',
  'cSurfaceHover': 'surface_container_high', 'cField': 'surface_container_high',
  'cFieldBox': 'surface_container_highest', 'cSurfaceSolid': 'surface',
  'cOnAccent': 'on_primary', 'cRed': 'error', 'cBusy': 'primary',
  'cMenu1': 'secondary', 'cMenu2': 'primary', 'cMenuDanger': 'error'}
failed = []
for key, dval in dark.items():
    lval = light(light_map[key])
    new, n = re.subn(rf'({key}:\s*isDark \?\s*")[^"]+"\s*:\s*"[^"]+(")',
                     rf'\g<1>{dval}" : "{lval}\g<2>', qml, count=1)
    if n == 0:
        failed.append(key)
    qml = new
for label, pat, rep in [
    ("cSurface-dark",  r'(cSurface:\s*isDark \?\s*)Qt\.rgba\([^)]+\)', rgba(p["surface0"],0.9)),
    ("cSurface-light", r'(cSurface:\s*isDark \?\s*Qt\.rgba\([^)]+\)\s*:\s*)Qt\.rgba\([^)]+\)', rgba(light("surface_container"),0.92)),
]:
    new, n = re.subn(pat, rf'\g<1>{rep}', qml, count=1)
    if n == 0: failed.append(label)
    qml = new
# Clock digits use the accent
old_clock = 'readonly property color tint: (row + col) % 2 === 0 ? root.cText : root.cMid'
new_clock = 'readonly property color tint: (row + col) % 2 === 0 ? root.cText : root.cDark'
if old_clock in qml:
    qml = qml.replace(old_clock, new_clock)
else:
    failed.append("clock-line-561")
if failed:
    print("FAILED to patch (theme file changed format?): " + ", ".join(failed), file=sys.stderr)
    sys.exit(2)
open(sys.argv[4],'w').write(qml)
print(f"dark cDark={dark['cDark']} light cDark={light('primary')}")
PYEOF

if [ "$DRY_RUN" -eq 1 ]; then
  log "DRY RUN - patched QML would be installed, stopping here: $TMP_QML"
  cp "$TMP_QML" "$LOG_DIR/Main.qml.preview"
  exit 0
fi

# Install
mkdir -p "$RUNTIME_DIR"; chmod 700 "$RUNTIME_DIR"
cp "$TMP_BG" "$RUNTIME_DIR/sddm-bg.jpg"
cp "$TMP_QML" "$RUNTIME_DIR/Main.qml"
sudo cp "$RUNTIME_DIR/sddm-bg.jpg" "$THEME_DIR/bg_dark.jpg"
sudo cp "$RUNTIME_DIR/sddm-bg.jpg" "$THEME_DIR/bg.jpg"
sudo cp "$RUNTIME_DIR/Main.qml" "$THEME_DIR/Main.qml"
sudo chmod 644 "$THEME_DIR/bg_dark.jpg" "$THEME_DIR/bg.jpg" "$THEME_DIR/Main.qml"
# Check the install worked
[ -s "$THEME_DIR/bg_dark.jpg" ] || { log "ERROR: bg_dark.jpg is empty after install"; exit 1; }
grep -q "$ACCENT" "$THEME_DIR/Main.qml" 2>/dev/null || log "WARNING: new accent $ACCENT not found in installed Main.qml - check $LOG_FILE"
echo "$CURRENT_STATE" > "$STATE_FILE"
log "SDDM synced (dark+light): $WALLPAPER"
EOF
chmod +x "$SCRIPTS_DIR/sddm-sync.sh"
log "Wrote $SCRIPTS_DIR/sddm-sync.sh (v$VERSION)"

# sddm-watch.sh
cat > "$SCRIPTS_DIR/sddm-watch.sh" << 'EOF'
#!/usr/bin/env bash
# Watch the palette file, sync when it changes.
PALETTE="$HOME/.local/state/serpantinum/qs_matugen_colors.json"
PALETTE_DIR="$(dirname "$PALETTE")"
LOG_FILE="$HOME/.local/state/sddm-sync/sync.log"
mkdir -p "$(dirname "$LOG_FILE")"
log() { echo "$(date '+%Y-%m-%d %H:%M:%S') [watch] $*" >> "$LOG_FILE"; }

log "watcher started (pid $$), syncing once on login..."
bash "$HOME/scripts/sddm-sync.sh" --force >> "$LOG_FILE" 2>&1 || log "initial sync failed, will retry on next change"

inotifywait -m -q -e close_write,moved_to,create --format '%e %f' "$PALETTE_DIR" 2>>"$LOG_FILE" | while read -r EVENT; do
  case "$EVENT" in
    *qs_matugen_colors.json*) ;;
    *) continue ;;
  esac
  # Wait until no palette event arrives for 2 seconds, then sync once.
  while read -t 2 -r _EXTRA; do
    case "$_EXTRA" in *qs_matugen_colors.json*) continue ;; *) continue ;; esac
  done
  bash "$HOME/scripts/sddm-sync.sh" >> "$LOG_FILE" 2>&1 || log "sync failed after wallpaper change (see above)"
done
EOF
chmod +x "$SCRIPTS_DIR/sddm-watch.sh"
log "Wrote $SCRIPTS_DIR/sddm-watch.sh (v$VERSION)"

# systemd service
cat > "$SERVICE_DIR/sddm-sync-watcher.service" << EOF
[Unit]
Description=Auto-sync SDDM theme on wallpaper change (inotify)
After=graphical-session.target
PartOf=graphical-session.target

[Service]
Environment=PATH=$HOME_DIR/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/bin:/bin
ExecStart=/usr/bin/bash $HOME_DIR/scripts/sddm-watch.sh
Restart=always
RestartSec=5

[Install]
WantedBy=graphical-session.target
EOF
log "Wrote $SERVICE_DIR/sddm-sync-watcher.service"

# sddm-sync command
mkdir -p "$HOME_DIR/.local/bin"
cat > "$HOME_DIR/.local/bin/sddm-sync" << 'EOF'
#!/usr/bin/env bash
# sddm-sync - sync, check, log, status, version, uninstall
set -euo pipefail
SCRIPTS_DIR="$HOME/scripts"
LOG_FILE="$HOME/.local/state/sddm-sync/sync.log"
THEME_DIR="/usr/share/sddm/themes/material-you"
PALETTE="$HOME/.local/state/serpantinum/qs_matugen_colors.json"
REPO_RAW="https://raw.githubusercontent.com/NatDev3/sddm-serpantinum-sync/main/install/install.sh"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/sddm-serpantinum-sync"
CLI_VERSION="@@VERSION@@"

# -1 if $1 < $2, 0 if equal, 1 if $1 > $2
ver_cmp() {
  if [ "$1" = "$2" ]; then echo 0; return; fi
  if [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" = "$1" ]; then echo -1; else echo 1; fi
}

# Print the latest release tag (without the leading v), or nothing on failure.
latest_tag() {
  local tag
  if command -v git >/dev/null 2>&1; then
    tag="$(timeout 15 git ls-remote --tags https://github.com/NatDev3/sddm-serpantinum-sync.git 2>/dev/null | awk '{print $2}' | grep -v '\^{}' | sed 's|refs/tags/v\?||' | sort -V | tail -n1)"
    [ -n "$tag" ] && { echo "$tag"; return 0; }
  fi
  if command -v curl >/dev/null 2>&1; then
    tag="$(curl -fsSL --max-time 15 "https://api.github.com/repos/NatDev3/sddm-serpantinum-sync/tags?per_page=100" 2>/dev/null | grep -o '"name": *"v\?[0-9][^"]*"' | sed 's/.*"name": *"v\?//; s/"//' | sort -V | tail -n1)"
    [ -n "$tag" ] && { echo "$tag"; return 0; }
  fi
  return 1
}

# Print the update-notice line ("cannot check for updates" on failure). Always exits 0.
update_notice() {
  local latest
  if latest="$(latest_tag 2>/dev/null)" && [ -n "$latest" ]; then
    if [ "$(ver_cmp "$CLI_VERSION" "$latest")" = "-1" ]; then
      echo "UPDATE available: v$latest - run 'sddm-sync update'"
    else
      echo "OK   up to date (latest v$latest)"
    fi
  else
    echo "cannot check for updates"
  fi
  return 0
}

# Download the latest installer into the cache dir. Prints its path on success.
fetch_installer() {
  local tmp
  tmp="$(mktemp)" || return 1
  if curl -fsSL --max-time 30 "$REPO_RAW" -o "$tmp" && [ -s "$tmp" ] && bash -n "$tmp"; then
    mkdir -p "$CACHE_DIR"
    cp "$tmp" "$CACHE_DIR/install.sh"
    chmod +x "$CACHE_DIR/install.sh"
    rm -f "$tmp"
    echo "$CACHE_DIR/install.sh"
    return 0
  fi
  rm -f "$tmp"
  return 1
}

case "${1:-help}" in
  sync) bash "$SCRIPTS_DIR/sddm-sync.sh" --force ;;
  check)
    echo "== Check (no changes) =="
    systemctl --user is-active --quiet sddm-sync-watcher.service && echo "OK   watcher running" || echo "MISS watcher not running"
    [ -f "$THEME_DIR/Main.qml" ] && [ -f "$THEME_DIR/bg_dark.jpg" ] && echo "OK   theme files" || echo "MISS theme files ($THEME_DIR)"
    [ -f "$THEME_DIR/Main.qml.orig" ] && echo "OK   Main.qml.orig present" || echo "MISS Main.qml.orig missing (sync restores it from the pristine copy)"
    [ -r "$PALETTE" ] && echo "OK   palette readable" || echo "MISS palette not readable (appears after first wallpaper change)"
    [ -f /etc/sudoers.d/sddm-sync ] && echo "OK   sudoers rule" || echo "MISS sudoers rule"
    echo "OK   installed version $CLI_VERSION"
    update_notice
    ;;
  log) tail -f "$LOG_FILE" ;;
  status) systemctl --user status sddm-sync-watcher.service --no-pager ;;
  version)
    echo "sddm-sync $CLI_VERSION"
    # --no-check skips the network lookup (used by the installer to read the version).
    if [ "${2:-}" != "--no-check" ]; then
      if latest="$(latest_tag 2>/dev/null)" && [ -n "$latest" ]; then
        if [ "$(ver_cmp "$CLI_VERSION" "$latest")" = "-1" ]; then
          echo "Update available: v$latest - run 'sddm-sync update'"
        fi
      else
        echo "cannot check for updates"
      fi
    fi
    ;;
  update)
    # One-command upgrade: fetch the latest installer and run it.
    # exec replaces this process: the installer rewrites this very file,
    # and returning to re-read it afterwards would see changed bytes.
    if installer="$(fetch_installer)"; then
      exec bash "$installer" --update
    else
      echo "ERROR: could not download the latest installer (check your network) - nothing was changed."
      exit 1
    fi
    ;;
  uninstall)
    if [ -f "$CACHE_DIR/install.sh" ]; then
      bash "$CACHE_DIR/install.sh" --uninstall
    elif installer="$(fetch_installer)"; then
      # No stored copy - fetch the latest installer and use it to uninstall.
      bash "$installer" --uninstall
    else
      echo "ERROR: could not download the installer (check your network) - nothing was changed."
      exit 1
    fi
    ;;
  *) echo "Usage: sddm-sync {sync|check|log|status|version|update|uninstall}" ;;
esac
EOF
sed -i "s/@@VERSION@@/$VERSION/" "$HOME_DIR/.local/bin/sddm-sync"
chmod +x "$HOME_DIR/.local/bin/sddm-sync"
log "Wrote $HOME_DIR/.local/bin/sddm-sync (v$VERSION)"

# Sudoers rule - only the copy commands, from the private runtime dir.
# Refreshed whenever the rule differs (e.g. after an update that adds a
# command), otherwise left alone.
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/sddm-sync"
SUDOERS_FILE="/etc/sudoers.d/sddm-sync"
SUDOERS_LINE="$USER_NAME ALL=(ALL) NOPASSWD: /usr/bin/cp $RUNTIME_DIR/sddm-bg.jpg $THEME_DIR/bg_dark.jpg, /usr/bin/cp $RUNTIME_DIR/sddm-bg.jpg $THEME_DIR/bg.jpg, /usr/bin/cp $RUNTIME_DIR/Main.qml $THEME_DIR/Main.qml, /usr/bin/cp $RUNTIME_DIR/Main.qml.orig $THEME_DIR/Main.qml.orig, /usr/bin/chmod 644 $THEME_DIR/bg_dark.jpg $THEME_DIR/bg.jpg $THEME_DIR/Main.qml"
if [ -f "$SUDOERS_FILE" ] && grep -qxF "$SUDOERS_LINE" "$SUDOERS_FILE"; then
  log "Sudoers rule already present."
else
  log "Installing sudoers rule (password asked once)..."
  echo "$SUDOERS_LINE" | sudo tee "$SUDOERS_FILE" >/dev/null
  sudo chmod 440 "$SUDOERS_FILE"
  sudo visudo -cf "$SUDOERS_FILE"
fi

# Enable the watcher, run one sync
# Disable first to drop stale enable symlinks. v1.0.0 used default.target, v1.1.0+ uses graphical-session.target.
# Use graphical-session.target, and leftover default.target link
# would start the watcher too early (before the graphical session is ready).
systemctl --user daemon-reload
systemctl --user disable sddm-sync-watcher.service 2>/dev/null || true
systemctl --user enable --now sddm-sync-watcher.service
systemctl --user restart sddm-sync-watcher.service
log "Watcher restarted. Running one sync now..."
bash "$SCRIPTS_DIR/sddm-sync.sh" --force

echo ""
if [ "$DO_UPDATE" -eq 1 ]; then
  echo "Updated to v$VERSION. Test it:"
else
  echo "Done (v$VERSION). Test it:"
fi
echo "  sddm-greeter-qt6 --test-mode --theme $THEME_DIR"
echo "  tail -f $LOG_DIR/sync.log"
echo "Then change wallpaper in Super+W - SDDM should follow within ~3 seconds."
# Repo checkout? .git beside the script, or one level up (install/install.sh).
if [ -f "$0" ] && { [ -d "$(dirname "$0")/.git" ] || [ -d "$(dirname "$0")/../.git" ]; }; then
  echo "Run again any time: bash install/install.sh   # asks update / reinstall / uninstall"
  echo "Check: bash install/install.sh --check   |   Uninstall: bash install/install.sh --uninstall"
else
  echo "Manage it with: sddm-sync check | sddm-sync update | sddm-sync uninstall"
  echo "Or re-run the installer any time:"
  echo "  curl -fsSL https://raw.githubusercontent.com/NatDev3/sddm-serpantinum-sync/main/install/bootstrap.sh | bash"
fi
