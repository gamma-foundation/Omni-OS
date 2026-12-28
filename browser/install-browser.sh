#!/usr/bin/env bash
# Omni OS — Browser Installer
# Installs ungoogled-chromium as the base, applies Omni branding + config

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

GREEN='\033[0;32m'; BLUE='\033[0;34m'; RESET='\033[0m'
info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }

if [[ "$EUID" -ne 0 ]]; then
    echo "Run as root (sudo ./install-browser.sh)"
    exit 1
fi

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "$USER")}"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

# ── 1. Install ungoogled-chromium from OBS repo ───────────────────────────────

info "Adding ungoogled-chromium repository…"
apt-get install -y curl apt-transport-https gnupg 2>/dev/null

# ungoogled-chromium Debian repo (deb.debian.org community builds)
curl -fsSL "https://download.opensuse.org/repositories/home:/ungoogled_chromium/Debian_Bookworm/Release.key" \
    | gpg --dearmor -o /usr/share/keyrings/ungoogled-chromium.gpg

echo "deb [arch=amd64 signed-by=/usr/share/keyrings/ungoogled-chromium.gpg] \
https://download.opensuse.org/repositories/home:/ungoogled_chromium/Debian_Bookworm /" \
    > /etc/apt/sources.list.d/ungoogled-chromium.list

apt-get update -qq
apt-get install -y ungoogled-chromium 2>/dev/null
success "ungoogled-chromium installed"

# ── 2. Install Omni theme extension ──────────────────────────────────────────

info "Installing Omni browser theme…"
EXT_DIR="/usr/share/chromium/extensions"
mkdir -p "$EXT_DIR"

THEME_ID="omni-browser-theme"
THEME_DEST="$EXT_DIR/$THEME_ID"
mkdir -p "$THEME_DEST"
cp -r "$SCRIPT_DIR/chrome-theme/"* "$THEME_DEST/"
chmod -R 644 "$THEME_DEST"

# Register extension for all users
cat > "$EXT_DIR/$THEME_ID.json" << EOF
{
  "external_crx": "$THEME_DEST",
  "external_version": "1.0"
}
EOF
success "Theme installed"

# ── 3. Install new tab page extension ────────────────────────────────────────

info "Installing new tab page…"
NTP_ID="omni-new-tab"
NTP_DEST="$EXT_DIR/$NTP_ID"
mkdir -p "$NTP_DEST"
cp -r "$SCRIPT_DIR/new-tab/"* "$NTP_DEST/"
chmod -R 644 "$NTP_DEST"

cat > "$EXT_DIR/$NTP_ID.json" << EOF
{
  "external_crx": "$NTP_DEST",
  "external_version": "1.0"
}
EOF
success "New tab page installed"

# ── 4. Master preferences ─────────────────────────────────────────────────────

info "Applying master preferences…"
CHROME_CFG="/etc/chromium"
mkdir -p "$CHROME_CFG"
cp "$SCRIPT_DIR/master_preferences" "$CHROME_CFG/Initial Preferences"
chmod 644 "$CHROME_CFG/Initial Preferences"
success "Preferences applied"

# ── 5. Enterprise policies ────────────────────────────────────────────────────

info "Applying browser policies…"
POLICY_DIR="/etc/chromium/policies/managed"
mkdir -p "$POLICY_DIR"
cp "$SCRIPT_DIR/policies/omni-policies.json" "$POLICY_DIR/omni.json"
chmod 644 "$POLICY_DIR/omni.json"
success "Policies applied"

# ── 6. Desktop entry ──────────────────────────────────────────────────────────

info "Registering browser desktop entry…"
cat > /usr/share/applications/omni-browser.desktop << 'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Omni Browser
GenericName=Web Browser
Comment=Browse the web with Omni
Exec=chromium --new-window %U
Icon=omni-browser
Terminal=false
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;application/xml;application/rss+xml;x-scheme-handler/http;x-scheme-handler/https;
StartupNotify=true
StartupWMClass=chromium
EOF

chmod 644 /usr/share/applications/omni-browser.desktop

# Set as default browser
update-alternatives --set x-www-browser /usr/bin/chromium 2>/dev/null || true
xdg-mime default omni-browser.desktop x-scheme-handler/http  2>/dev/null || true
xdg-mime default omni-browser.desktop x-scheme-handler/https 2>/dev/null || true
xdg-mime default omni-browser.desktop text/html               2>/dev/null || true
success "Browser registered as default"

# ── 7. Set default browser for this user ─────────────────────────────────────

MIME_FILE="$USER_HOME/.config/mimeapps.list"
if [[ -f "$MIME_FILE" ]]; then
    sed -i '/x-scheme-handler\/http/d'  "$MIME_FILE"
    sed -i '/x-scheme-handler\/https/d' "$MIME_FILE"
    sed -i '/text\/html/d'              "$MIME_FILE"
fi

sudo -u "$TARGET_USER" bash -c "
    xdg-settings set default-web-browser omni-browser.desktop 2>/dev/null || true
"

success "Default browser set for $TARGET_USER"

echo ""
echo -e "${GREEN}Omni Browser installed.${RESET}"
