#!/usr/bin/env bash
# Omni OS — Update Manager
# Handles system updates and package management

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
RESET='\033[0m'

info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }
warn()    { echo -e "${YELLOW}!${RESET} $*"; }
error()   { echo -e "${RED}✗${RESET} $*"; }

if [[ "$EUID" -ne 0 ]]; then
    error "This script must be run as root (sudo ./update-manager.sh)"
    exit 1
fi

TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "$USER")}"

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}          Omni OS Update Manager${RESET}"
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo ""

# ── Check for updates ───────────────────────────────────────────────
info "Checking for available updates..."
apt-get update -qq

# Get available updates count
UPDATES=$(apt list --upgradable 2>/dev/null | wc -l)
UPDATES=$((UPDATES - 1))  # Subtract header line

if [[ $UPDATES -eq 0 ]]; then
    success "Your system is up to date!"
    exit 0
fi

echo ""
info "Found $UPDATES available update(s)"
echo ""

# ── Show what will be updated ───────────────────────────────────────
echo "The following packages will be updated:"
echo "─────────────────────────────────────────"
apt list --upgradable 2>/dev/null | tail -n +2
echo ""

# ── Ask user ────────────────────────────────────────────────────────
read -p "Do you want to proceed with the update? (Y/n): " response

if [[ ! "$response" =~ ^[Yy]$ && ! "$response" =~ ^$ ]]; then
    info "Update cancelled"
    exit 0
fi

# ── Perform upgrade ─────────────────────────────────────────────────
echo ""
info "Downloading and installing updates..."
echo ""

apt-get upgrade -y

echo ""
success "System updated successfully!"

# ── Clean up ────────────────────────────────────────────────────────
echo ""
info "Cleaning up..."
apt-get autoremove -y
apt-get clean

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}✓${RESET} Update complete!"
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo ""
echo "Summary:"
echo "  • Updated $UPDATES package(s)"
echo "  • Removed unnecessary dependencies"
echo "  • Cleaned package cache"
echo ""
echo -e "${BLUE}Your Omni OS is now running the latest software!${RESET}"
echo ""
