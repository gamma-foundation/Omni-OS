#!/usr/bin/env bash
# Omni OS — AI Assistant Installer
# Builds the Tauri app and installs it system-wide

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
    libayatana-appindicator3-dev \
    librsvg2-dev \
    libxdo-dev \
    xclip \
    xdotool \
    scrot \
    2>/dev/null
success "System dependencies installed"

# ── 2. Rust ───────────────────────────────────────────────────────────────────

if ! command -v rustup &>/dev/null; then
    info "Installing Rust…"
    sudo -u "$TARGET_USER" bash -c \
        'curl --proto "=https" --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path'
    export PATH="$USER_HOME/.cargo/bin:$PATH"
    success "Rust installed"
else
    info "Updating Rust…"
    sudo -u "$TARGET_USER" "$USER_HOME/.cargo/bin/rustup" update stable
    success "Rust up to date"
fi

export PATH="$USER_HOME/.cargo/bin:$PATH"

# ── 3. Tauri CLI ──────────────────────────────────────────────────────────────

if ! command -v cargo-tauri &>/dev/null; then
    info "Installing Tauri CLI…"
    sudo -u "$TARGET_USER" "$USER_HOME/.cargo/bin/cargo" install tauri-cli
    success "Tauri CLI installed"
fi

# ── 4. Ollama (optional, local AI) ───────────────────────────────────────────

if ! command -v ollama &>/dev/null; then
    info "Installing Ollama (local AI)…"
    curl -fsSL https://ollama.ai/install.sh | bash 2>/dev/null || true
    systemctl enable --now ollama 2>/dev/null || true
    success "Ollama installed (pull a model with: ollama pull llama3.2)"
else
    success "Ollama already installed"
fi

# ── 5. Build assistant ────────────────────────────────────────────────────────

info "Building Omni Assistant…"
cd "$SCRIPT_DIR"

sudo -u "$TARGET_USER" env \
    PATH="$USER_HOME/.cargo/bin:$PATH" \
    HOME="$USER_HOME" \
    "$USER_HOME/.cargo/bin/cargo" tauri build --release

success "Build complete"

# ── 6. Install binary ─────────────────────────────────────────────────────────

info "Installing binary…"
RELEASE_BIN="$SCRIPT_DIR/target/release/omni-assistant"

if [[ -f "$RELEASE_BIN" ]]; then
    install -m 755 "$RELEASE_BIN" /usr/local/bin/omni-assistant
    success "Binary installed to /usr/local/bin/omni-assistant"
else
    # Try deb bundle
    DEB=$(find "$SCRIPT_DIR/target/release/bundle/deb" -name "*.deb" 2>/dev/null | head -1)
    if [[ -n "$DEB" ]]; then
        dpkg -i "$DEB"
        success "Installed via .deb package"
    else
        echo "Build output not found — check target/release/"
        exit 1
    fi
fi

# ── 7. Desktop entry ──────────────────────────────────────────────────────────

info "Registering desktop entry…"
cat > /usr/share/applications/omni-assistant.desktop << 'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Omni Assistant
GenericName=AI Assistant
Comment=Your AI assistant for everything
Exec=omni-assistant
Icon=omni-assistant
Terminal=false
Categories=Utility;Productivity;
Keywords=ai;assistant;omni;
StartupNotify=false
StartupWMClass=omni-assistant
X-GNOME-Autostart-enabled=true
EOF

success "Desktop entry registered"

# ── 8. Autostart for this user ────────────────────────────────────────────────

info "Setting up autostart…"
AUTOSTART_DIR="$USER_HOME/.config/autostart"
mkdir -p "$AUTOSTART_DIR"
cp /usr/share/applications/omni-assistant.desktop "$AUTOSTART_DIR/"
chown "$TARGET_USER:$TARGET_USER" "$AUTOSTART_DIR/omni-assistant.desktop"
success "Autostart configured"

echo ""
echo -e "${GREEN}Omni Assistant installed.${RESET}"
echo "Launch it: omni-assistant &"
echo "Toggle:    Meta+."
echo ""
echo "To use a local model:  ollama pull llama3.2"
echo "To use Claude API:     open Omni → Settings → set Anthropic key"
