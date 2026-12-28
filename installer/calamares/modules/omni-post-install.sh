#!/usr/bin/env bash
# Omni OS — Post-Installation Script
# Runs after Calamares installation completes

set -euo pipefail

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
RESET='\033[0m'

info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }
warn()    { echo -e "${YELLOW}!${RESET} $*"; }

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "$USER")}"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

info "Running Omni OS post-installation setup..."

# ── 0. Regenerate initramfs + GRUB for the installed disk ────────────────────
# unpackfs copies the live squashfs verbatim, including /boot/initrd.img-*
# built for the live-boot environment. Without this, the shipped initramfs
# and grub.cfg can be stale for the target machine's actual root UUID/disk
# controller, which is what sends a fresh install straight to an
# "(initramfs)" busybox prompt on first boot. Runs first, unconditionally,
# so it still happens even if a later step aborts.
info "Regenerating initramfs for the installed system..."
update-initramfs -u -k all
success "Initramfs regenerated"

info "Updating GRUB configuration..."
update-grub
success "GRUB configuration updated"

# ── 1. Update package database ───────────────────────────────────────────────
info "Updating package database..."
apt-get update -qq
success "Package database updated"

# ── 2. Install Omni OS apps and configurations ────────────────────────────────
info "Installing Omni OS applications..."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OMNI_APPS_DIR="/usr/share/omni/apps"

if [[ -f "$SCRIPT_DIR/../apps/install-apps.sh" ]]; then
    bash "$SCRIPT_DIR/../apps/install-apps.sh"
elif [[ -f "/usr/share/omni/install-apps.sh" ]]; then
    bash "/usr/share/omni/install-apps.sh"
fi
success "Applications installed"

# ── 3. Install browser ────────────────────────────────────────────────────────
info "Installing Omni Browser..."
if [[ -f "$SCRIPT_DIR/../browser/install-browser.sh" ]]; then
    bash "$SCRIPT_DIR/../browser/install-browser.sh"
elif [[ -f "/usr/share/omni/install-browser.sh" ]]; then
    bash "/usr/share/omni/install-browser.sh"
fi
success "Browser installed"

# ── 4. Apply desktop theme ────────────────────────────────────────────────────
info "Applying desktop theme..."
if [[ -f "$SCRIPT_DIR/../desktop/apply-theme.sh" ]]; then
    bash "$SCRIPT_DIR/../desktop/apply-theme.sh"
elif [[ -f "/usr/share/omni/apply-theme.sh" ]]; then
    bash "/usr/share/omni/apply-theme.sh"
fi
success "Theme applied"

# ── 5. Install AI Assistant ───────────────────────────────────────────────────
info "Setting up AI Assistant..."
if [[ -f "$SCRIPT_DIR/../assistant/install-assistant.sh" ]]; then
    bash "$SCRIPT_DIR/../assistant/install-assistant.sh"
elif [[ -f "/usr/share/omni/install-assistant.sh" ]]; then
    bash "/usr/share/omni/install-assistant.sh"
fi
success "AI Assistant installed"

# ── 6. Enable essential services ──────────────────────────────────────────────
info "Enabling system services..."

# Network Manager
systemctl enable NetworkManager 2>/dev/null || true
systemctl start NetworkManager 2>/dev/null || true

# Bluetooth
systemctl enable bluetooth 2>/dev/null || true
systemctl start bluetooth 2>/dev/null || true

# Display Manager (SDDM)
systemctl enable sddm 2>/dev/null || true

# Pipewire audio
systemctl --user enable pipewire 2>/dev/null || true
systemctl --user start pipewire 2>/dev/null || true

success "Services enabled"

# ── 7. Configure auto-login for live user (optional) ─────────────────────────
# Uncomment to enable auto-login in live mode
# if [[ -f /etc/systemd/system/sddm.service.d/autologin.conf ]]; then
#     info "Configuring auto-login..."
#     mkdir -p /etc/systemd/system/sddm.service.d
#     cat > /etc/systemd/system/sddm.service.d/autologin.conf << EOF
# [Service]
# ExecStart=
# ExecStart=/usr/bin/sddm --autologin ${TARGET_USER}
# EOF
# fi

# ── 8. Set up user autostart applications ────────────────────────────────────
info "Configuring user autostart..."

AUTOSTART_DIR="$USER_HOME/.config/autostart"
mkdir -p "$AUTOSTART_DIR"

# AI Assistant autostart
cat > "$AUTOSTART_DIR/omni-assistant.desktop" << 'EOF'
[Desktop Entry]
Type=Application
Name=Omni Assistant
Exec=omni-assistant
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
Comment=Start Omni AI Assistant on login
EOF

# Notification daemon
cat > "$AUTOSTART_DIR/org.kde.plasma-workspace.desktop" << 'EOF'
[Desktop Entry]
Type=Application
Name=Plasma Workspace
Exec=/usr/bin/plasmashell
Hidden=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF

chown -R "$TARGET_USER:$TARGET_USER" "$AUTOSTART_DIR"
success "Autostart configured"

# ── 9. Create welcome document ───────────────────────────────────────────────
info "Creating welcome document..."

WELCOME_FILE="$USER_HOME/Desktop/Welcome to Omni OS.txt"
cat > "$WELCOME_FILE" << 'EOF'
╔═══════════════════════════════════════════════════════════╗
║                                                           ║
║           Welcome to Omni OS 1.0                          ║
║                                                           ║
╚═══════════════════════════════════════════════════════════╝

Thank you for choosing Omni OS!

QUICK START GUIDE
═══════════════════════════════════════════════════════════

🤖 AI ASSISTANT
   • Press Meta+. (or Meta+Period) to open
   • Ask it to help with tasks, answer questions, or control your system
   • Configure settings by clicking the gear icon

🌐 WEB BROWSER
   • Omni Browser is your default web browser
   • Privacy-focused with no tracking
   • New tab page shows clock and quick shortcuts

📁 FILE MANAGER
   • Omni Files (Dolphin) for browsing files
   • Bookmarks configured for easy access
   • Integration with cloud storage services

⚙️ SYSTEM SETTINGS
   • Access from application menu or dock
   • Customize appearance, behavior, and preferences
   • Configure displays, sound, network, and more

🎨 DESKTOP CUSTOMIZATION
   • Right-click desktop for context menu
   • Add widgets, change wallpaper, configure desktop
   • Panel settings for top bar and bottom dock

📦 SOFTWARE CENTER
   • Discover and install new applications
   • Manage updates
   • Browse categories or search

KEYBOARD SHORTCUTS
═══════════════════════════════════════════════════════════

Meta          → Open application launcher
Meta+.        → Toggle AI Assistant
Meta+Space    → Open KRunner (search)
Alt+Tab       → Switch applications
Meta+E        → Open file manager
Meta+B        → Open web browser
Meta+T        → Open terminal
PrintScreen   → Take screenshot
Alt+F4        → Close window
Meta+D        → Show desktop

GETTING HELP
═══════════════════════════════════════════════════════════

• Documentation: https://docs.omnios.ai
• Community: https://community.omnios.ai
• Support: https://omnios.ai/support

Enjoy your new operating system!

The Omni OS Team
═══════════════════════════════════════════════════════════
EOF

chown "$TARGET_USER:$TARGET_USER" "$WELCOME_FILE"
success "Welcome document created"

# ── 10. Clean up ─────────────────────────────────────────────────────────────
info "Cleaning up..."

# Remove temporary files
rm -rf /tmp/calamares/* 2>/dev/null || true
rm -rf /var/tmp/calamares/* 2>/dev/null || true

# Clear package cache
apt-get clean 2>/dev/null || true

# Remove installer from desktop if present
rm -f "$USER_HOME/Desktop/calamares.desktop" 2>/dev/null || true

success "Cleanup complete"

# ── 11. Final summary ────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}✓${RESET} Omni OS installation complete!"
echo -e "${GREEN}═══════════════════════════════════════════════════════════${RESET}"
echo ""
echo "Your system is ready to use."
echo ""
echo "Next steps:"
echo "  1. Restart your computer"
echo "  2. Remove the installation media"
echo "  3. Boot into Omni OS"
echo "  4. Press Meta+. to try the AI Assistant"
echo ""
echo -e "${BLUE}Welcome to Omni OS! 🚀${RESET}"
echo ""
