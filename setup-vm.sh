#!/usr/bin/env bash
# Omni OS - macOS to Debian VM Setup Helper
# This script helps you prepare for building Omni OS on macOS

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

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}    Omni OS - Debian VM Setup Helper${RESET}"
echo -e "${GREEN}═══════════════════════════════════════════════════${RESET}"
echo ""

# Check if running on macOS
if [[ "$(uname)" != "Darwin" ]]; then
    error "This script is designed for macOS. If you're on Linux, just run ./build-all.sh directly."
    exit 1
fi

success "macOS detected - proceeding with VM setup"
echo ""

# Step 1: Check for UTM
info "Step 1: Checking for UTM..."
if command -v utm &>/dev/null || [[ -d "/Applications/UTM.app" ]]; then
    success "UTM is installed"
else
    warn "UTM not found"
    echo ""
    echo "Please install UTM:"
    echo "  1. Visit: https://mac.getutm.app/"
    echo "  2. Download and install"
    echo "  3. Run this script again"
    echo ""
    read -p "Continue anyway? (y/N): " response
    if [[ ! "$response" =~ ^[Yy]$ ]]; then
        exit 0
    fi
fi

echo ""

# Step 2: Prepare Debian installation files
info "Step 2: Preparing Debian installation files..."

DOWNLOAD_DIR=~/Downloads
mkdir -p "$DOWNLOAD_DIR"

# Check if Debian ISO already exists
if [[ -f "$DOWNLOAD_DIR/debian-12"*".iso" ]]; then
    success "Debian ISO already downloaded"
    ls -lh "$DOWNLOAD_DIR"/debian-12*.iso
else
    info "Debian ISO not found. Download options:"
    echo ""
    echo "Option A: Netinst ISO (Recommended - 400MB)"
    echo "  wget https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-12.5.0-amd64-netinst.iso"
    echo ""
    echo "Option B: Cloud Image (Faster - 500MB)"
    echo "  wget https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2"
    echo ""
    echo "Option C: Full ISO (Complete - 4GB)"
    echo "  wget https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-12.5.0-amd64-DVD-1.iso"
    echo ""
    
    read -p "Download Netinst ISO now? (recommended) (Y/n): " download_choice
    if [[ ! "$download_choice" =~ ^[Nn]$ ]]; then
        cd "$DOWNLOAD_DIR"
        wget https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-12.5.0-amd64-netinst.iso
        success "Debian ISO downloaded"
    fi
fi

echo ""

# Step 3: Create project archive for transfer
info "Step 3: Preparing Omni OS project for VM transfer..."

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARCHIVE_NAME="omni-os-transfer.tar.gz"

cd "$PROJECT_DIR"

# Create compressed archive
tar -czf "$DOWNLOAD_DIR/$ARCHIVE_NAME" \
    --exclude=".DS_Store" \
    --exclude=".git" \
    .

success "Project archived: $DOWNLOAD_DIR/$ARCHIVE_NAME"
ls -lh "$DOWNLOAD_DIR/$ARCHIVE_NAME"

echo ""

# Step 4: Generate setup instructions
info "Step 4: Generating VM setup instructions..."

cat > "$DOWNLOAD_DIR/VM-SETUP-INSTRUCTIONS.txt" << 'EOF'
=================================================================
Omni OS - Debian VM Setup Instructions
=================================================================

STEP 1: Create Debian 12 VM in UTM
-----------------------------------------------------------------
1. Open UTM
2. Click "Create a New Virtual Machine"
3. Choose "Virtualize" → "Linux"
4. Select "Debian 12" or use the ISO you downloaded

VM Configuration:
- RAM: 8192 MB (8GB)
- CPU: 4 cores
- Storage: 60 GB minimum
- Network: Shared Network (NAT)

If using ISO:
- Mount the debian-12*.iso file
- Boot and follow installer
- Install ssh and sudo when prompted
- Remember your user credentials!

=================================================================

STEP 2: Transfer Files to VM
-----------------------------------------------------------------

Method A: Using SCP (after VM is running)
------------------------------------------
1. Start your Debian VM
2. Find VM's IP address:
   ip addr
   
3. On macOS, run:
   scp ~/Downloads/omni-os-transfer.tar.gz user@VM-IP:~/

Method B: Using UTM Shared Folder
------------------------------------------
1. In UTM VM settings → Sharing
2. Enable "Share Directory"
3. Add your Omni OS project folder
4. In Debian VM, access at /mnt/host

=================================================================

STEP 3: Install Build Dependencies (in Debian VM)
-----------------------------------------------------------------

SSH into your VM or open terminal in Debian:

# Update system
sudo apt update && sudo apt upgrade -y

# Install build tools
sudo apt install -y \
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

# Extract Omni OS project
cd ~
tar -xzf omni-os-transfer.tar.gz
cd "Omni OS"

# Optional: Install Rust for AI Assistant
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
source $HOME/.cargo/env

=================================================================

STEP 4: Build the ISO (in Debian VM)
-----------------------------------------------------------------

cd ~/Omni\ OS

# Make scripts executable
chmod +x *.sh

# Build!
sudo ./build-all.sh

This will take 20-30 minutes. The ISO will be in:
~/Omni OS/iso/output/omni-os-*.iso

=================================================================

STEP 5: Retrieve ISO (back on macOS)
-----------------------------------------------------------------

From macOS, run:
scp user@VM-IP:"~/Omni OS/iso/output/omni-os-*.iso" ~/Desktop/

=================================================================

For complete documentation, see:
- SETUP-UTM.md (in project directory)
- BUILD.md (complete build guide)
- DOCUMENTATION.md (user manual)

=================================================================
EOF

success "Instructions saved: $DOWNLOAD_DIR/VM-SETUP-INSTRUCTIONS.txt"

echo ""

# Step 5: Summary
echo -e "${GREEN}═══════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}✓ Setup Preparation Complete!${RESET}"
echo -e "${GREEN}═══════════════════════════════════════════════════${RESET}"
echo ""

info "What's been prepared:"
echo "  ✓ Debian ISO location: $DOWNLOAD_DIR/debian-12*.iso"
echo "  ✓ Project archive: $DOWNLOAD_DIR/$ARCHIVE_NAME"
echo "  ✓ Setup instructions: $DOWNLOAD_DIR/VM-SETUP-INSTRUCTIONS.txt"
echo ""

info "Next Steps:"
echo "  1. Install UTM if not already installed"
echo "  2. Create Debian 12 VM following the instructions"
echo "  3. Transfer the project archive to the VM"
echo "  4. Install dependencies and run: sudo ./build-all.sh"
echo ""

info "Documentation created:"
echo "  📄 SETUP-UTM.md - Complete step-by-step guide"
echo "  📄 VM-SETUP-INSTRUCTIONS.txt - Quick reference"
echo ""

read -p "Open the setup instructions now? (Y/n): " open_instructions
if [[ ! "$open_instructions" =~ ^[Nn]$ ]]; then
    open "$DOWNLOAD_DIR/VM-SETUP-INSTRUCTIONS.txt"
    open "$PROJECT_DIR/SETUP-UTM.md"
fi

echo ""
echo -e "${BLUE}Ready to build Omni OS! Follow the instructions to set up your VM.${RESET}"
echo ""
