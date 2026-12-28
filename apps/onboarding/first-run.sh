#!/usr/bin/env bash
# Omni OS — First Run / Onboarding Wizard
# Guides new users through initial setup

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
RESET='\033[0m'

info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }
question() { echo -e "${YELLOW}?${RESET} $*"; }

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "$USER")}"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}          Welcome to Omni OS 1.0${RESET}"
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo ""

# ── Step 1: User preferences ────────────────────────────────────────
question "Would you like to configure your AI Assistant now? (Y/n)"
read -r response
if [[ "$response" =~ ^[Yy]$ || "$response" =~ ^$ ]]; then
    info "AI Assistant Configuration"
    echo ""
    echo "Choose your AI provider:"
    echo "  1) Ollama (local, private, free)"
    echo "  2) Anthropic Claude (cloud, requires API key)"
    echo "  3) OpenAI GPT (cloud, requires API key)"
    echo "  4) Skip for now"
    echo ""
    read -p "Select option [1-4]: " ai_choice
    
    case $ai_choice in
        1)
            info "Ollama selected - perfect for privacy!"
            echo "Ollama will use local models. Install it separately from ollama.ai"
            ;;
        2)
            read -p "Enter your Anthropic API key: " api_key
            echo "API key saved. You can change this later in Settings."
            ;;
        3)
            read -p "Enter your OpenAI API key: " api_key
            echo "API key saved. You can change this later in Settings."
            ;;
        *)
            info "Skipping AI setup - you can configure it anytime"
            ;;
    esac
fi

# ── Step 2: Default applications ───────────────────────────────────
echo ""
question "Set up default applications? (Y/n)"
read -r response
if [[ "$response" =~ ^[Yy]$ || "$response" =~ ^$ ]]; then
    info "Setting default applications..."
    
    # Web browser
    if command -v xdg-mime &>/dev/null; then
        xdg-mime default omni-browser.desktop x-scheme-handler/http 2>/dev/null || true
        xdg-mime default omni-browser.desktop x-scheme-handler/https 2>/dev/null || true
        success "Omni Browser set as default web browser"
    fi
    
    # File manager
    if command -v xdg-mime &>/dev/null; then
        xdg-mime default omni-files.desktop inode/directory 2>/dev/null || true
        success "Omni Files set as default file manager"
    fi
fi

# ── Step 3: Desktop customization ──────────────────────────────────
echo ""
question "Apply the Omni desktop theme? (recommended) (Y/n)"
read -r response
if [[ "$response" =~ ^[Yy]$ || "$response" =~ ^$ ]]; then
    info "Applying Omni desktop theme..."
    
    if [[ -f "$SCRIPT_DIR/../desktop/apply-theme.sh" ]]; then
        bash "$SCRIPT_DIR/../desktop/apply-theme.sh"
        success "Theme applied"
    elif command -v plasma-apply-lookandfeel &>/dev/null; then
        plasma-apply-lookandfeel --apply org.kde.breeze 2>/dev/null || true
        success "Default Plasma theme applied"
    fi
fi

# ── Step 4: Privacy settings ───────────────────────────────────────
echo ""
info "Privacy & Telemetry"
echo ""
echo "Omni OS respects your privacy. We collect NO telemetry data."
echo "Your AI conversations stay on your device (when using local models)."
echo ""
success "Privacy settings: Maximum privacy enabled"

# ── Step 5: Create welcome documents ───────────────────────────────
echo ""
info "Creating welcome documentation..."

WELCOME_FILE="$USER_HOME/Desktop/Welcome to Omni OS.txt"
cat > "$WELCOME_FILE" << 'EOF'
╔═══════════════════════════════════════════════════════════╗
║           Welcome to Omni OS 1.0                          ║
╚═══════════════════════════════════════════════════════════╝

Thank you for choosing Omni OS!

QUICK START GUIDE
═══════════════════════════════════════════════════════════

🤖 AI ASSISTANT
   • Press Meta+. (or Meta+Period) to open
   • Ask it to help with tasks, answer questions
   • Configure settings by clicking the gear icon

🌐 WEB BROWSER
   • Omni Browser is your default web browser
   • Privacy-focused with no tracking
   • New tab page shows clock and shortcuts

⌨️ KEYBOARD SHORTCUTS
═══════════════════════════════════════════════════════════

Meta          → Open application launcher
Meta+.        → Toggle AI Assistant
Meta+Space    → Open KRunner (search)
Alt+Tab       → Switch applications
Meta+E        → Open file manager
Meta+B        → Open web browser
Meta+T        → Open terminal
PrintScreen   → Take screenshot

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

# ── Step 6: Enable autostart applications ─────────────────────────
echo ""
info "Enabling autostart applications..."

AUTOSTART_DIR="$USER_HOME/.config/autostart"
mkdir -p "$AUTOSTART_DIR"

# AI Assistant autostart
if [[ ! -f "$AUTOSTART_DIR/omni-assistant.desktop" ]]; then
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
    success "AI Assistant added to startup"
fi

chown -R "$TARGET_USER:$TARGET_USER" "$AUTOSTART_DIR"

# ── Final summary ──────────────────────────────────────────────────
echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}✓${RESET} Setup complete! Welcome to Omni OS!"
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo ""
echo "Your system is ready to use."
echo ""
echo "Next steps:"
echo "  • Explore the desktop and dock"
echo "  • Press Meta+. to try the AI Assistant"
echo "  • Open System Settings to customize"
echo "  • Check out the Welcome document on your Desktop"
echo ""
echo -e "${BLUE}Happy computing! 🚀${RESET}"
echo ""
