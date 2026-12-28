#!/usr/bin/env bash
# Omni OS — Omni Launcher Installer
# Builds the Spotlight-style Tauri launcher and installs it system-wide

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

# ── 4. Build launcher ─────────────────────────────────────────────────────────

info "Building Omni Launcher…"
cd "$SCRIPT_DIR"

sudo -u "$TARGET_USER" env \
    PATH="$USER_HOME/.cargo/bin:$PATH" \
    HOME="$USER_HOME" \
    "$USER_HOME/.cargo/bin/cargo" tauri build --release

success "Build complete"

# ── 5. Install binary ─────────────────────────────────────────────────────────

info "Installing binary…"
RELEASE_BIN="$SCRIPT_DIR/target/release/omni-launcher"

if [[ -f "$RELEASE_BIN" ]]; then
    install -m 755 "$RELEASE_BIN" /usr/local/bin/omni-launcher
    success "Binary installed to /usr/local/bin/omni-launcher"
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
cat > /usr/share/applications/omni-launcher.desktop << 'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Omni Launcher
GenericName=Application Launcher
Comment=Spotlight-style launcher (Meta+Space)
Exec=omni-launcher
Icon=omni-launcher
Terminal=false
Categories=Qt;KDE;Utility;
Keywords=launcher;search;spotlight;apps;
StartupNotify=false
StartupWMClass=omni-launcher
NoDisplay=true
EOF

if [[ -f "/usr/share/omni/icons/omni-launcher.svg" ]]; then
    mkdir -p /usr/share/pixmaps
    cp /usr/share/omni/icons/omni-launcher.svg /usr/share/pixmaps/omni-launcher.svg
fi

update-desktop-database /usr/share/applications 2>/dev/null || true
success "Desktop entry registered"

# ── 7. Autostart (so Meta+Space is live from login) ───────────────────────────

info "Setting up autostart…"
AUTOSTART_DIR="$USER_HOME/.config/autostart"
mkdir -p "$AUTOSTART_DIR"
cp /usr/share/applications/omni-launcher.desktop "$AUTOSTART_DIR/"
chown "$TARGET_USER:$TARGET_USER" "$AUTOSTART_DIR/omni-launcher.desktop"
success "Autostart configured"

echo ""
echo -e "${GREEN}Omni Launcher installed.${RESET}"
echo "Toggle it with Meta+Space."
