# Changelog

## 1.3.0 - 30 Nov 2026

- `sddm-sync update` downloads and installs the latest version, one command
- `sddm-sync version` and `sddm-sync check` tell you when an update is available
- Piped installs now store a copy, so update and uninstall work afterwards
- `sddm-sync check` no longer runs a real sync, it only checks
- Fixed `sddm-sync update` failing when it rewrites its own file
- Version is now in one place only, and the closing message fits how you installed it

## 1.2.0 - 28 Nov 2026

- Fixed the watcher never sync after reboot
- Sync now reports clear eror instead line number
- The watcher restart automaticly if it ever exist
- Instaler no longer hardcodes the username as a fallback

## 1.1.0 - 28 Nov 2026

- Re-running the installer no longer reinstalls blindly 
- Update replaces only the scripts, keeps settings and backups, and skips the dependency and sudoers steps
- `sddm-sync update` re-applies the stored installer version

## 1.0.0 - 26 Nov 2026

- SDDM follows your Serpantinum wallpaper, background and colours sync automaticall in dark and light mode
- Image wallpapers are copied; video wallpapers get a still frame extracted 
- Syncs once on login
- Clean uninstall 


Known issues:

- Light-mode palette is approximate when the desktop is in Light mode
- A wallpaper change can sync twice in the log - harmless, same colours both times
- If the SDDM theme format changes, the sync fails loudly instead of silently patching the wrong thing
