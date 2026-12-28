#!/usr/bin/env bash
# Omni OS — Quick Start Guide (Executable)
# Run this to get started immediately

set -euo pipefail

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
RESET='\033[0m'

echo ""
echo -e "${GREEN}╔═══════════════════════════════════════════════════╗${RESET}"
echo -e "${GREEN}║     Omni OS 1.0 — Quick Start Guide              ║${RESET}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════╝${RESET}"
echo ""

echo "Welcome to Omni OS development!"
echo ""
echo "This script will help you get started."
echo ""

# Check if running on macOS (since we're on Darwin)
if [[ "$(uname)" == "Darwin" ]]; then
    echo -e "${YELLOW}Note: You're currently on macOS.${RESET}"
    echo "To build Omni OS, you'll need a Linux system or VM."
    echo ""
    echo "Options:"
    echo "  1. Set up a Linux VM (Ubuntu/Debian recommended)"
    echo "  2. Use a cloud instance (AWS, DigitalOcean, etc.)"
    echo "  3. Dual-boot Linux on your machine"
    echo ""
    read -p "Continue anyway to see requirements? (y/N): " response
    if [[ ! "$response" =~ ^[Yy]$ ]]; then
        exit 0
    fi
fi

echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo "Step 1: Verify System Requirements"
echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo ""

# Check RAM
RAM_GB=$(($(grep MemTotal /proc/meminfo 2>/dev/null | awk '{print $2}' || echo 0) / 1024 / 1024))
echo "Available RAM: ${RAM_GB} GB"
if [[ $RAM_GB -lt 8 ]]; then
    echo -e "${YELLOW}⚠ Warning: Less than 8GB RAM. Build may be slow.${RESET}"
else
    echo -e "${GREEN}✓ RAM sufficient${RESET}"
fi

# Check disk space
DISK_GB=$(df -BG . | tail -1 | awk '{print $4}' | tr -d 'G')
echo "Free disk space: ${DISK_GB} GB"
if [[ $DISK_GB -lt 50 ]]; then
    echo -e "${YELLOW}⚠ Warning: Less than 50GB free. Consider freeing space.${RESET}"
else
    echo -e "${GREEN}✓ Disk space sufficient${RESET}"
fi

echo ""
echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo "Step 2: Install Dependencies"
echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo ""

read -p "Install required packages? (recommended) (Y/n): " install_deps
if [[ "$install_deps" =~ ^[Yy]$ || "$install_deps" =~ ^$ ]]; then
    echo "Installing dependencies..."
    
    if command -v apt-get &>/dev/null; then
        sudo apt-get update
        sudo apt-get install -y \
            live-build \
            debootstrap \
            rsync \
            squashfs-tools \
            xorriso \
            isolinux \
            syslinux-efi \
            grub-pc-bin \
            grub-efi-amd64-bin \
            mtools \
            dosfstools \
            git \
            wget \
            curl
        
        echo -e "${GREEN}✓ Dependencies installed${RESET}"
    else
        echo -e "${YELLOW}⚠ apt-get not found. Please install dependencies manually.${RESET}"
        echo "See BUILD.md for details."
    fi
fi

echo ""
echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo "Step 3: Explore Documentation"
echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo ""

echo "Essential reading:"
echo "  📖 README.md         - Project overview"
echo "  📖 BUILD.md          - Complete build guide"
echo "  📖 DOCUMENTATION.md  - User manual"
echo "  📖 SUMMARY.md        - What we've built"
echo ""

read -p "Open README.md now? (Y/n): " open_readme
if [[ "$open_readme" =~ ^[Yy]$ || "$open_readme" =~ ^$ ]]; then
    if command -v xdg-open &>/dev/null; then
        xdg-open README.md
    elif command -v open &>/dev/null; then
        open README.md
    else
        echo "README.md is in the current directory"
    fi
fi

echo ""
echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo "Step 4: Build the ISO"
echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo ""

echo "When ready to build, run:"
echo "  sudo ./build-all.sh"
echo ""
echo "Or for just the ISO:"
echo "  cd iso"
echo "  sudo ./build-iso.sh"
echo ""

read -p "Build ISO now? (requires ~30 min) (y/N): " build_now
if [[ "$build_now" =~ ^[Yy]$ ]]; then
    echo ""
    echo "Starting build process..."
    echo "This will take 15-30 minutes."
    echo ""
    
    if [[ -f "build-all.sh" ]]; then
        sudo ./build-all.sh
    elif [[ -d "iso" ]] && [[ -f "iso/build-iso.sh" ]]; then
        cd iso
        sudo ./build-iso.sh
    else
        echo -e "${RED}✗ Build script not found!${RESET}"
    fi
else
    echo "You can build anytime by running: sudo ./build-all.sh"
fi

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════${RESET}"
echo "Getting Help"
echo -e "${GREEN}═══════════════════════════════════════════════════${RESET}"
echo ""

echo "Resources:"
echo "  💬 Discord:    https://discord.gg/omnios"
echo "  🌐 Forum:      https://forum.omnios.ai"
echo "  📚 Docs:       https://docs.omnios.ai"
echo "  🐛 Issues:     https://github.com/omnios/issues"
echo ""

echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo "Next Steps"
echo -e "${BLUE}═══════════════════════════════════════════════════${RESET}"
echo ""

echo "After building:"
echo "  1. Test ISO in a VM (QEMU/VirtualBox)"
echo "  2. Create bootable USB"
echo "  3. Install on hardware"
echo "  4. Customize and share!"
echo ""

echo -e "${GREEN}Thank you for building Omni OS! 🚀${RESET}"
echo ""
echo "Your journey to creating a complete operating system starts now!"
echo ""
