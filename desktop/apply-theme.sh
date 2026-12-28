#!/usr/bin/env bash
# Omni OS — Desktop Theme Installer
# Copies all theme assets to correct system + user dirs and applies them

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Colours for output ────────────────────────────────────────────────────────

GREEN='\033[0;32m'; BLUE='\033[0;34m'; RESET='\033[0m'
info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }

# ── Privilege check ───────────────────────────────────────────────────────────

if [[ "$EUID" -ne 0 ]]; then
    echo "Run as root (sudo ./apply-theme.sh)"
    exit 1
fi

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "$USER")}"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

# ── 1. Plasma look-and-feel ───────────────────────────────────────────────────

info "Installing Plasma look-and-feel…"
PLASMA_THEMES="/usr/share/plasma/look-and-feel"
mkdir -p "$PLASMA_THEMES"
cp -r "$SCRIPT_DIR/plasma/look-and-feel/omni.desktop" "$PLASMA_THEMES/"
success "Look-and-feel installed"

# ── 2. Plasma color scheme ────────────────────────────────────────────────────

info "Installing color scheme…"
COLOR_DIR="/usr/share/color-schemes"
mkdir -p "$COLOR_DIR"
cp "$SCRIPT_DIR/plasma/colorscheme/OmniDark.colors" "$COLOR_DIR/"
success "Color scheme installed"

# ── 3. Plasma theme ───────────────────────────────────────────────────────────

info "Installing Plasma theme…"
PLASMA_THEME_DIR="/usr/share/plasma/desktoptheme"
mkdir -p "$PLASMA_THEME_DIR"
cp -r "$SCRIPT_DIR/plasma/theme/omni" "$PLASMA_THEME_DIR/"
success "Plasma theme installed"

# ── 4. GTK themes ─────────────────────────────────────────────────────────────

info "Installing GTK themes…"
GTK_THEME_DIR="/usr/share/themes/Omni"
mkdir -p "$GTK_THEME_DIR/gtk-3.0" "$GTK_THEME_DIR/gtk-4.0"
cp "$SCRIPT_DIR/gtk/gtk-3.0/gtk.css" "$GTK_THEME_DIR/gtk-3.0/"
cp "$SCRIPT_DIR/gtk/gtk-4.0/gtk.css" "$GTK_THEME_DIR/gtk-4.0/"

# index.theme for the GTK theme package
cat > "$GTK_THEME_DIR/index.theme" << 'EOF'
[Desktop Entry]
Type=X-GNOME-Metatheme
Name=Omni
Comment=Omni OS GTK Theme
Encoding=UTF-8

[X-GNOME-Metatheme]
GtkTheme=Omni
MetacityTheme=Omni
IconTheme=omni-icons
CursorTheme=Breeze_Light
ButtonLayout=close,minimize,maximize:
EOF
success "GTK themes installed"

# ── 5. Icon theme ─────────────────────────────────────────────────────────────

info "Installing icon theme…"
ICON_DIR="/usr/share/icons"
mkdir -p "$ICON_DIR"
cp -r "$SCRIPT_DIR/icons/omni-icons" "$ICON_DIR/"
# Rebuild icon cache
gtk-update-icon-cache -f -t "$ICON_DIR/omni-icons" 2>/dev/null || true
success "Icon theme installed"

# ── 6. KWin config ───────────────────────────────────────────────────────────

info "Applying KWin configuration…"
USER_KWIN="$USER_HOME/.config/kwinrc"
mkdir -p "$(dirname "$USER_KWIN")"

# Merge our kwinrc into the user's existing one
if command -v kwriteconfig5 &>/dev/null; then
    while IFS='=' read -r key value; do
        [[ "$key" =~ ^\[ ]] && current_group="${key//[\[\]]/}" && continue
        [[ -z "$key" || "$key" =~ ^# ]] && continue
        sudo -u "$TARGET_USER" kwriteconfig5 --file kwinrc \
            --group "$current_group" --key "$key" "$value"
    done < "$SCRIPT_DIR/kwin/kwinrc"
else
    cp "$SCRIPT_DIR/kwin/kwinrc" "$USER_KWIN"
    chown "$TARGET_USER:$TARGET_USER" "$USER_KWIN"
fi
success "KWin configured"

# ── 7. KWin decoration colours ────────────────────────────────────────────────

info "Configuring window decoration…"
if command -v kwriteconfig5 &>/dev/null; then
    # Traffic-light close/min/max colours via Breeze decoration
    sudo -u "$TARGET_USER" kwriteconfig5 --file breezerc \
        --group "Common" --key "ButtonSize" "1"
    sudo -u "$TARGET_USER" kwriteconfig5 --file breezerc \
        --group "Windeco" --key "ButtonsOnLeft"  "XIA"
    sudo -u "$TARGET_USER" kwriteconfig5 --file breezerc \
        --group "Windeco" --key "ButtonsOnRight" ""
    sudo -u "$TARGET_USER" kwriteconfig5 --file breezerc \
        --group "Windeco" --key "DrawBorderOnMaximizedWindows" "false"
fi
success "Window decoration configured"

# ── 8. Apply look-and-feel via plasma-apply-lookandfeel ───────────────────────

info "Activating look-and-feel…"
if command -v plasma-apply-lookandfeel &>/dev/null; then
    sudo -u "$TARGET_USER" plasma-apply-lookandfeel --apply omni.desktop
    success "Look-and-feel activated"
else
    # Fallback: write directly to kdeglobals
    sudo -u "$TARGET_USER" kwriteconfig5 --file kdeglobals \
        --group "General" --key "ColorScheme" "OmniDark"
    sudo -u "$TARGET_USER" kwriteconfig5 --file kdeglobals \
        --group "Icons" --key "Theme" "omni-icons"
    sudo -u "$TARGET_USER" kwriteconfig5 --file kdeglobals \
        --group "KDE" --key "widgetStyle" "kvantum"
    sudo -u "$TARGET_USER" kwriteconfig5 --file plasmarc \
        --group "Theme" --key "name" "omni"
    success "Settings written to kdeglobals"
fi

# ── 9. GTK settings for this user ────────────────────────────────────────────

info "Applying GTK settings…"
GTK3_CFG="$USER_HOME/.config/gtk-3.0/settings.ini"
GTK4_CFG="$USER_HOME/.config/gtk-4.0/settings.ini"
mkdir -p "$(dirname "$GTK3_CFG")" "$(dirname "$GTK4_CFG")"

GTK_SETTINGS="[Settings]
gtk-theme-name=Omni
gtk-icon-theme-name=omni-icons
gtk-font-name=Inter 13
gtk-cursor-theme-name=Breeze_Light
gtk-cursor-theme-size=24
gtk-toolbar-style=GTK_TOOLBAR_BOTH_HORIZ
gtk-menu-images=0
gtk-button-images=0
gtk-enable-event-sounds=0
gtk-enable-input-feedback-sounds=0
gtk-xft-antialias=1
gtk-xft-hinting=1
gtk-xft-hintstyle=hintslight
gtk-xft-rgba=rgb
gtk-decoration-layout=close,minimize,maximize:
"

echo "$GTK_SETTINGS" > "$GTK3_CFG"
echo "$GTK_SETTINGS" > "$GTK4_CFG"
chown "$TARGET_USER:$TARGET_USER" "$GTK3_CFG" "$GTK4_CFG"
success "GTK settings applied"

# ── 10. Fonts ─────────────────────────────────────────────────────────────────

info "Installing fonts…"
FONT_DIR="/usr/share/fonts/omni"
mkdir -p "$FONT_DIR"

# Inter font (download if not present)
if ! fc-list | grep -qi "Inter"; then
    if command -v apt-get &>/dev/null; then
        apt-get install -y fonts-inter 2>/dev/null || true
    fi
fi

fc-cache -f 2>/dev/null || true
success "Fonts ready"

# ── 11. Reload running Plasma session ────────────────────────────────────────

info "Reloading Plasma…"
if pgrep -x plasmashell &>/dev/null; then
    sudo -u "$TARGET_USER" DISPLAY="${DISPLAY:-:0}" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u "$TARGET_USER")/bus" \
        kquitapp5 plasmashell 2>/dev/null || true
    sleep 1
    sudo -u "$TARGET_USER" DISPLAY="${DISPLAY:-:0}" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u "$TARGET_USER")/bus" \
        nohup plasmashell --replace &>/dev/null &
    success "Plasma reloaded"
else
    success "Plasma not running — theme will apply on next login"
fi

echo ""
echo -e "${GREEN}Omni OS desktop theme installed.${RESET}"
