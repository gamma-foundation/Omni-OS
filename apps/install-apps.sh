#!/usr/bin/env bash
# Omni OS — Base Apps Installer
# Installs packages, copies configs, registers .desktop files

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

GREEN='\033[0;32m'; BLUE='\033[0;34m'; RESET='\033[0m'
info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }

if [[ "$EUID" -ne 0 ]]; then
    echo "Run as root (sudo ./install-apps.sh)"
    exit 1
fi

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "$USER")}"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
CONFIG_DIR="$USER_HOME/.config"
LOCAL_SHARE="$USER_HOME/.local/share"

# ── 1. Install packages ───────────────────────────────────────────────────────

info "Installing base app packages…"
apt-get update -qq
apt-get install -y \
    konsole \
    dolphin \
    kate \
    kcalc \
    gwenview \
    elisa \
    kmail \
    gnome-calendar \
    ark \
    spectacle \
    systemsettings \
    kdeconnect \
    fonts-inter \
    fonts-jetbrains-mono \
    2>/dev/null
success "Packages installed"

# ── 2. Register .desktop files ────────────────────────────────────────────────

info "Registering application entries…"
APPS_DIR="/usr/share/applications"
cp "$SCRIPT_DIR/desktop-files/"*.desktop "$APPS_DIR/"
chmod 644 "$APPS_DIR/omni-"*.desktop
update-desktop-database "$APPS_DIR" 2>/dev/null || true
success "Desktop entries registered"

# ── 3. Terminal (Konsole) ─────────────────────────────────────────────────────

info "Configuring terminal…"
KONSOLE_DIR="$CONFIG_DIR"
KONSOLE_PROFILES="$LOCAL_SHARE/konsole"
mkdir -p "$KONSOLE_PROFILES"

cp "$SCRIPT_DIR/terminal/konsole/omni.profile"   "$KONSOLE_PROFILES/"
cp "$SCRIPT_DIR/terminal/konsole/Omni.colorscheme" "$KONSOLE_PROFILES/"
cp "$SCRIPT_DIR/terminal/konsole/konsolerc"      "$CONFIG_DIR/"

# Set Omni as default profile
sudo -u "$TARGET_USER" kwriteconfig5 \
    --file konsolerc --group "Desktop Entry" \
    --key "DefaultProfile" "omni.profile"

chown -R "$TARGET_USER:$TARGET_USER" "$KONSOLE_PROFILES"
success "Terminal configured"

# ── 4. File manager (Dolphin) ─────────────────────────────────────────────────

info "Configuring file manager…"
mkdir -p "$CONFIG_DIR" "$LOCAL_SHARE/user-places.xbel"

cp "$SCRIPT_DIR/files/dolphin/dolphinrc" "$CONFIG_DIR/"

# Expand $USER in bookmarks and copy
sed "s/\$USER/$TARGET_USER/g" \
    "$SCRIPT_DIR/files/dolphin/dolphin-bookmarks.xbel" \
    > "$LOCAL_SHARE/user-places.xbel"

chown "$TARGET_USER:$TARGET_USER" \
    "$CONFIG_DIR/dolphinrc" \
    "$LOCAL_SHARE/user-places.xbel"
success "File manager configured"

# ── 5. Launcher (KRunner) ─────────────────────────────────────────────────────

info "Configuring launcher…"
cp "$SCRIPT_DIR/launcher/krunnerrc" "$CONFIG_DIR/"
chown "$TARGET_USER:$TARGET_USER" "$CONFIG_DIR/krunnerrc"

# Meta+Space belongs to Omni Launcher (Tauri, global shortcut built into the
# app). KRunner stays available as the advanced runner on Alt+F2.
sudo -u "$TARGET_USER" kwriteconfig5 \
    --file kglobalshortcutsrc \
    --group "org.kde.krunner.desktop" \
    --key "_launch" "Alt+F2,Alt+Space,KRunner"
success "Launcher configured (Meta+Space = Omni Launcher, Alt+F2 = KRunner)"

# macOS-style screenshot binds (ported from Arch-Config):
#   Meta+Shift+3 → full screen, Meta+Shift+4 → region
info "Binding macOS-style screenshots (Meta+Shift+3 / Meta+Shift+4)…"
sudo -u "$TARGET_USER" kwriteconfig5 \
    --file kglobalshortcutsrc \
    --group "org.kde.spectacle.desktop" \
    --key "_launch_fullscreen" "Meta+Shift+3,Print,Spectacle Fullscreen"
sudo -u "$TARGET_USER" kwriteconfig5 \
    --file kglobalshortcutsrc \
    --group "org.kde.spectacle.desktop" \
    --key "RectangularRegionCapture" "Meta+Shift+4,Meta+Shift+Print,Spectacle Rectangle"
success "Screenshot binds configured"

# ── 6. Text editor (Kate) ─────────────────────────────────────────────────────

info "Configuring text editor…"
cp "$SCRIPT_DIR/editor/katerc" "$CONFIG_DIR/"

# Install Omni Dark syntax theme
KATE_THEME_DIR="$LOCAL_SHARE/org.kde.syntax-highlighting/themes"
mkdir -p "$KATE_THEME_DIR"
cp "$SCRIPT_DIR/editor/omni-dark.theme" "$KATE_THEME_DIR/"
chown -R "$TARGET_USER:$TARGET_USER" \
    "$CONFIG_DIR/katerc" \
    "$KATE_THEME_DIR"
success "Text editor configured"

# ── 7. Calculator (KCalc) ─────────────────────────────────────────────────────

info "Configuring calculator…"
cp "$SCRIPT_DIR/calculator/kcalcrc" "$CONFIG_DIR/"
chown "$TARGET_USER:$TARGET_USER" "$CONFIG_DIR/kcalcrc"
success "Calculator configured"

# ── 8. System Settings ────────────────────────────────────────────────────────

info "Configuring System Preferences…"
cp "$SCRIPT_DIR/settings/systemsettingsrc" "$CONFIG_DIR/"
chown "$TARGET_USER:$TARGET_USER" "$CONFIG_DIR/systemsettingsrc"
success "System Preferences configured"

# ── 9. Default applications ───────────────────────────────────────────────────

info "Setting default applications…"
sudo -u "$TARGET_USER" kwriteconfig5 \
    --file kdeglobals --group "General" \
    --key "TerminalApplication" "konsole"

XDG_DEFAULTS="$CONFIG_DIR/mimeapps.list"
cat > "$XDG_DEFAULTS" << 'EOF'
[Default Applications]
inode/directory=omni-files.desktop
text/plain=omni-editor.desktop
image/jpeg=omni-photos.desktop
image/png=omni-photos.desktop
image/gif=omni-photos.desktop
audio/mpeg=omni-music.desktop
audio/x-flac=omni-music.desktop
audio/ogg=omni-music.desktop
message/rfc822=omni-mail.desktop
x-scheme-handler/mailto=omni-mail.desktop

[Added Associations]
inode/directory=omni-files.desktop;
text/plain=omni-editor.desktop;
EOF

chown "$TARGET_USER:$TARGET_USER" "$XDG_DEFAULTS"
success "Default applications set"

# ── 10. Create standard user directories ─────────────────────────────────────

info "Creating user directories…"
sudo -u "$TARGET_USER" xdg-user-dirs-update 2>/dev/null || true
for dir in Desktop Documents Downloads Music Pictures Videos; do
    mkdir -p "$USER_HOME/$dir"
    chown "$TARGET_USER:$TARGET_USER" "$USER_HOME/$dir"
done
success "User directories created"

echo ""
echo -e "${GREEN}Base apps installed and configured.${RESET}"
echo "Log out and back in for all changes to take effect."
