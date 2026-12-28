#!/usr/bin/env bash
# Omni OS — Omni Settings Installer
# Builds the macOS-style Tauri settings app and installs it system-wide

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GREEN='\033[0;32m'; BLUE='\033[0;34m'; RESET='\033[0m'
info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "$USER")}"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

# ── 1. System dependencies ────────────────────────────────────────────────────

info "Installing build dependencies…"
apt-get update -qq
apt-get install -y \
    curl \
    build-essential \
    pkg-config \
    libwebkit2gtk-4.1-dev \
    libssl-dev \
    libgtk-3-dev \
    librsvg2-dev \
    2>/dev/null
success "System dependencies installed"

# ── 2. Rust ───────────────────────────────────────────────────────────────────

if ! command -v rustup &>/dev/null && [[ ! -x "$USER_HOME/.cargo/bin/rustup" ]]; then
    info "Installing Rust…"
    sudo -u "$TARGET_USER" bash -c \
        'curl --proto "=https" --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path'
    success "Rust installed"
fi

export PATH="$USER_HOME/.cargo/bin:$PATH"

# ── 3. Tauri CLI ──────────────────────────────────────────────────────────────

if ! command -v cargo-tauri &>/dev/null && [[ ! -x "$USER_HOME/.cargo/bin/cargo-tauri" ]]; then
    info "Installing Tauri CLI…"
    sudo -u "$TARGET_USER" "$USER_HOME/.cargo/bin/cargo" install tauri-cli
    success "Tauri CLI installed"
fi

# ── 4. Build settings app ─────────────────────────────────────────────────────

info "Building Omni Settings…"
cd "$SCRIPT_DIR"

sudo -u "$TARGET_USER" env \
    PATH="$USER_HOME/.cargo/bin:$PATH" \
    HOME="$USER_HOME" \
    "$USER_HOME/.cargo/bin/cargo" tauri build --release

success "Build complete"

# ── 5. Install binary ─────────────────────────────────────────────────────────

info "Installing binary…"
RELEASE_BIN="$SCRIPT_DIR/target/release/omni-settings"

if [[ -f "$RELEASE_BIN" ]]; then
    install -m 755 "$RELEASE_BIN" /usr/local/bin/omni-settings
    success "Binary installed to /usr/local/bin/omni-settings"
else
    DEB=$(find "$SCRIPT_DIR/target/release/bundle/deb" -name "*.deb" 2>/dev/null | head -1)
    if [[ -n "$DEB" ]]; then
        dpkg -i "$DEB"
        success "Installed via .deb package"
    else
        echo "Build output not found — check target/release/"
        exit 1
    fi
fi

# ── 6. Desktop entry ──────────────────────────────────────────────────────────

info "Registering desktop entry…"
cat > /usr/share/applications/omni-settings.desktop << 'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Omni Settings
GenericName=System Settings
Comment=macOS-style settings for Omni OS
Exec=omni-settings
Icon=omni-settings
Terminal=false
Categories=Qt;KDE;Settings;
Keywords=settings;system;preferences;configuration;
StartupNotify=true
StartupWMClass=omni-settings
EOF

# Use the Omni icon set version if present
if [[ -f "/usr/share/omni/icons/omni-settings.svg" ]]; then
    mkdir -p /usr/share/pixmaps
    cp /usr/share/omni/icons/omni-settings.svg /usr/share/pixmaps/omni-settings.svg
fi

update-desktop-database /usr/share/applications 2>/dev/null || true
success "Desktop entry registered"

echo ""
echo -e "${GREEN}Omni Settings installed.${RESET}"
echo "Launch it from the dock, the launcher, or: omni-settings &"
