#!/usr/bin/env bash
# Omni OS — Master Reskin Script
# Installs icons, Kvantum theme, LibreOffice skin, Plymouth splash,
# and ties together all previously installed theme components.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

GREEN='\033[0;32m'; BLUE='\033[0;34m'; YELLOW='\033[0;33m'; RESET='\033[0m'
info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }
warn()    { echo -e "${YELLOW}!${RESET} $*"; }

if [[ "$EUID" -ne 0 ]]; then
    echo "Run as root (sudo ./apply-reskin.sh)"
    exit 1
fi

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "$USER")}"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
USER_ID="$(id -u "$TARGET_USER")"
DBUS_ADDR="unix:path=/run/user/${USER_ID}/bus"

run_as_user() {
    sudo -u "$TARGET_USER" \
        DISPLAY="${DISPLAY:-:0}" \
        DBUS_SESSION_BUS_ADDRESS="$DBUS_ADDR" \
        HOME="$USER_HOME" \
        "$@"
}

# ── 1. Dependencies ───────────────────────────────────────────────────────────

info "Installing theme dependencies…"
apt-get update -qq
apt-get install -y \
    kvantum \
    qt5-style-kvantum \
    qt6-style-kvantum \
    inkscape \
    librsvg2-bin \
    imagemagick \
    plymouth \
    plymouth-themes \
    libreoffice-style-sugarcoat \
    fonts-inter \
    fonts-jetbrains-mono \
    2>/dev/null || true
success "Dependencies installed"

# ── 2. App icons — rasterise SVGs to PNG sizes ────────────────────────────────

info "Installing app icons…"

ICON_SRC="$SCRIPT_DIR/icons/apps"
ICON_DEST_BASE="/usr/share/icons/omni-icons"

for size in 16 24 32 48 64 128 256 512; do
    dest="$ICON_DEST_BASE/apps/${size}x${size}"
    mkdir -p "$dest"

    for svg in "$ICON_SRC"/*.svg; do
        name="$(basename "$svg" .svg)"
        png="$dest/${name}.png"

        if command -v rsvg-convert &>/dev/null; then
            rsvg-convert -w "$size" -h "$size" "$svg" -o "$png" 2>/dev/null
        elif command -v inkscape &>/dev/null; then
            inkscape --export-type=png \
                     --export-filename="$png" \
                     -w "$size" -h "$size" \
                     "$svg" 2>/dev/null
        elif command -v convert &>/dev/null; then
            convert -background none -resize "${size}x${size}" "$svg" "$png" 2>/dev/null
        fi
    done
done

# Rebuild icon cache
gtk-update-icon-cache -f -t "$ICON_DEST_BASE" 2>/dev/null || true
success "Icons installed and rasterised (16→512px)"

# ── 3. Kvantum theme ──────────────────────────────────────────────────────────

info "Installing Kvantum theme…"

KV_SYSTEM="/usr/share/Kvantum"
KV_USER="$USER_HOME/.config/Kvantum"
mkdir -p "$KV_SYSTEM/Omni" "$KV_USER/Omni"

cp "$SCRIPT_DIR/kvantum/Omni/Omni.kvconfig" "$KV_SYSTEM/Omni/"
cp "$SCRIPT_DIR/kvantum/Omni/Omni.kvconfig" "$KV_USER/Omni/"
chown -R "$TARGET_USER:$TARGET_USER" "$KV_USER"

# Set Omni as active Kvantum theme
run_as_user kvantummanager --set Omni 2>/dev/null || \
    run_as_user kwriteconfig5 --file kvantum.kvconfig \
        --group "General" --key "theme" "Omni" || true

# Tell Qt apps to use Kvantum
run_as_user kwriteconfig5 --file kdeglobals \
    --group "KDE" --key "widgetStyle" "kvantum" || true

success "Kvantum theme installed"

# ── 4. LibreOffice skin ───────────────────────────────────────────────────────

info "Applying LibreOffice skin…"

LO_USER_CFG="$USER_HOME/.config/libreoffice/4/user"
LO_PALETTE_DIR="$LO_USER_CFG/config"
mkdir -p "$LO_USER_CFG" "$LO_PALETTE_DIR"

cp "$SCRIPT_DIR/libreoffice/registrymodifications.xcu" "$LO_USER_CFG/"
cp "$SCRIPT_DIR/libreoffice/omni-palette.soc"          "$LO_PALETTE_DIR/"
chown -R "$TARGET_USER:$TARGET_USER" "$USER_HOME/.config/libreoffice"

success "LibreOffice skin applied"

# ── 5. Plymouth boot splash ───────────────────────────────────────────────────

info "Installing Plymouth splash…"

PLYMOUTH_DEST="/usr/share/plymouth/themes/omni-splash"
mkdir -p "$PLYMOUTH_DEST"

cp "$SCRIPT_DIR/plymouth/omni-splash/omni-splash.plymouth" "$PLYMOUTH_DEST/"
cp "$SCRIPT_DIR/plymouth/omni-splash/omni-splash.script"   "$PLYMOUTH_DEST/"

# Rasterise the sparkle logo for Plymouth (128×128 PNG)
if [[ -f "$SCRIPT_DIR/icons/apps/omni-assistant.svg" ]]; then
    if command -v rsvg-convert &>/dev/null; then
        rsvg-convert -w 128 -h 128 \
            "$SCRIPT_DIR/icons/apps/omni-assistant.svg" \
            -o "$PLYMOUTH_DEST/logo.png" 2>/dev/null
    elif command -v convert &>/dev/null; then
        convert -background none -resize 128x128 \
            "$SCRIPT_DIR/icons/apps/omni-assistant.svg" \
            "$PLYMOUTH_DEST/logo.png" 2>/dev/null
    fi
fi

# Register as default splash
plymouth-set-default-theme omni-splash 2>/dev/null || \
    update-alternatives --set default.plymouth \
        "$PLYMOUTH_DEST/omni-splash.plymouth" 2>/dev/null || true

# Rebuild initramfs so the new theme is included
if command -v update-initramfs &>/dev/null; then
    update-initramfs -u 2>/dev/null || warn "Could not rebuild initramfs — run manually"
fi

success "Plymouth splash installed"

# ── 6. GRUB quiet splash ──────────────────────────────────────────────────────

info "Configuring GRUB for silent boot…"

GRUB_CFG="/etc/default/grub"
if [[ -f "$GRUB_CFG" ]]; then
    # Set quiet splash and remove verbose output
    sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT="quiet splash loglevel=3 udev.log_level=3 vt.global_cursor_default=0"/' "$GRUB_CFG"
    sed -i 's/^#GRUB_BACKGROUND=.*/GRUB_BACKGROUND=""/' "$GRUB_CFG"

    # Dark GRUB colours
    if ! grep -q "GRUB_COLOR_NORMAL" "$GRUB_CFG"; then
        cat >> "$GRUB_CFG" << 'EOF'
GRUB_COLOR_NORMAL="white/black"
GRUB_COLOR_HIGHLIGHT="white/blue"
EOF
    fi

    update-grub 2>/dev/null || grub-mkconfig -o /boot/grub/grub.cfg 2>/dev/null || \
        warn "GRUB update failed — run update-grub manually"
fi
success "GRUB configured"

# ── 7. Fonts ──────────────────────────────────────────────────────────────────

info "Configuring fonts…"

FONTS_CONF="/etc/fonts/conf.d/99-omni.conf"
cat > "$FONTS_CONF" << 'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <!-- Omni OS — default fonts -->
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <edit name="family" mode="prepend" binding="strong">
      <string>Inter</string>
    </edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>monospace</string></test>
    <edit name="family" mode="prepend" binding="strong">
      <string>JetBrains Mono</string>
    </edit>
  </match>
  <!-- Subpixel rendering -->
  <match target="font">
    <edit name="rgba"       mode="assign"><const>rgb</const></edit>
    <edit name="hinting"    mode="assign"><bool>true</bool></edit>
    <edit name="hintstyle"  mode="assign"><const>hintslight</const></edit>
    <edit name="antialias"  mode="assign"><bool>true</bool></edit>
    <edit name="lcdfilter"  mode="assign"><const>lcddefault</const></edit>
  </match>
</fontconfig>
EOF

fc-cache -f 2>/dev/null || true
success "Font configuration applied"

# ── 8. Reload live session ────────────────────────────────────────────────────

info "Reloading session…"

# Kvantum + KDE
run_as_user kbuildsycoca5 --noincremental 2>/dev/null || true

# Reload Plasma if running
if pgrep -x plasmashell &>/dev/null; then
    run_as_user kquitapp5 plasmashell 2>/dev/null || true
    sleep 1
    run_as_user nohup plasmashell --replace &>/dev/null &
    success "Plasma reloaded"
fi

echo ""
echo -e "${GREEN}Omni OS reskin complete.${RESET}"
echo ""
echo "Icons:       /usr/share/icons/omni-icons/"
echo "Qt theme:    Kvantum → Omni"
echo "LibreOffice: dark mode, Inter font, Omni palette"
echo "Boot splash: omni-splash (active on next boot)"
echo ""
echo "Log out and back in for all changes to take effect."
