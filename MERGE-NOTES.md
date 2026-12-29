# Arch-Config → Omni-OS Merge Notes

This repository is the continuation of **Omni-OS** (Debian 12 + KDE Plasma)
after merging the useful parts of **gamma-foundation/Arch-Config** (a monochrome
Arch + Hyprland setup). The base stack decision was: **stay on Debian +
KDE Plasma**, and re-implement Arch-Config's flagship desktop apps as
**Tauri apps** so the whole custom-app layer shares one stack (Rust + web
UI, same as the Omni Assistant).

## What was ported

| Arch-Config | Omni-OS | Notes |
|---|---|---|
| `settings/` — macOS-style System Settings (GTK3/Python) | `apps/settings/` — **Omni Settings** (Tauri/Rust) | Same sidebar layout (search + user card + grouped sections) and same live pages: Network (nmcli/BlueZ), VPN, login items. Login items moved from `user-startup.conf` to standard **XDG autostart** (`~/.config/autostart`). Placeholder pages hand off to the real Plasma modules via `kcmshell5`. |
| `scripts/launcher.sh` + `rofi-*.sh` — two-pane rofi launcher | `apps/launcher/` — **Omni Launcher** (Tauri/Rust) | Spotlight-style instead of two-pane: Meta+Space, apps + files + quick actions, Flathub search fallback (ported from `rofi-apps.sh`). |
| macOS-style screenshot binds (`SUPER+SHIFT+3/4`) | KWin global shortcuts | Bound in `apps/install-apps.sh`: `Meta+Shift+3` full screen, `Meta+Shift+4` region (Spectacle). |
| `installer/` — Monochrome Installer GUI | — (not ported) | Omni-OS already ships Calamares for disk installation and an app installer; a Debian equivalent of the Essentials tab can reuse the patterns later. |
| Hyprland/waybar/mako/greetd/awww configs | — (not ported) | Hyprland-specific; Omni-OS uses Plasma + KWin + SDDM on Debian. |
| Monochrome blocky visual language | Omni palette | The apps keep the "status is glyph + word, never color alone" convention (● / ◐ / ○) but use the Omni dark palette (`OmniDark.colors`: `#16161c` bg, `#5b8dee` accent). |

## Stack decisions

- **Base**: Debian 12 + KDE Plasma (unchanged). Arch/Hyprland was not carried over.
- **App tech**: all custom desktop apps are now Tauri 2 (Rust + HTML/CSS/JS):
  Omni Assistant, Omni Settings, Omni Launcher. One toolchain, one visual language.
- **Keybinds**: `Meta+Space` → Omni Launcher, `Alt+F2` → KRunner,
  `Meta+.` → Omni Assistant, `Meta+Shift+3/4` → screenshots.

## Files added in this merge

```
apps/settings/            Omni Settings (Tauri): src, ui, icons, install script
apps/launcher/            Omni Launcher  (Tauri): src, ui, icons, install script
apps/tools/gen-icons.py   stdlib PNG icon generator for both apps
apps/desktop-files/omni-launcher.desktop
iso/config/hooks/0040-omni-apps.hook.chroot   builds the Tauri apps into the ISO
MERGE-NOTES.md            this file
```

Plus integration edits in `apps/install-apps.sh`, `apps/launcher/krunnerrc`,
`build-all.sh`, `README.md`, `DOCUMENTATION.md` and a Tauri-2 bridge fix in
`assistant/` (`window.__TAURI__.core` + `withGlobalTauri`).
