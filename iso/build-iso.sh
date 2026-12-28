#!/usr/bin/env bash
# Omni OS — Build Script for Live ISO
# Uses live-build to create bootable installation media

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[0;33m'
RESET='\033[0m'

info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }
error()   { echo -e "${RED}✗${RESET} $*"; exit 1; }
warn()    { echo -e "${YELLOW}!${RESET} $*"; }

# Configuration
export LB_PROJECT_NAME="omni-os"
export LB_DISTRIBUTION="bookworm"
export LB_ARCHIVE_MIRROR="https://deb.debian.org/debian"
export LB_DEBIAN_INSTALLER="false"
export LB_BOOTAPPEND_LIVE="boot=live components quiet splash"
export LB_ISO_APPLICATION="Omni OS"
export LB_ISO_PUBLISHER="Omni OS Project"
export LB_VOLUME_ID="OMNI_OS"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"
ISO_OUTPUT="$SCRIPT_DIR/output"

# Target architecture: amd64 (default, for end-user PCs) or arm64 (Apple Silicon)
ARCH="${ARCH:-amd64}"

# Check if running as root
if [[ "$EUID" -ne 0 ]]; then
    error "This script must be run as root (sudo ./build-iso.sh)"
fi

info "Omni OS ISO Builder"
echo ""

# ── 1. Install dependencies ───────────────────────────────────────────────────
info "Installing build dependencies..."
apt-get update -qq
if [[ "$ARCH" == "arm64" ]]; then
    apt-get install -y \
        live-build debootstrap rsync squashfs-tools xorriso \
        grub-efi-arm64-bin mtools dosfstools 2>/dev/null || true
else
    apt-get install -y \
        live-build debootstrap rsync squashfs-tools xorriso \
        isolinux syslinux-efi grub-pc-bin grub-efi-amd64-bin \
        mtools dosfstools 2>/dev/null || true
fi
success "Dependencies installed"

# ── 2. Clean previous builds ──────────────────────────────────────────────────
info "Cleaning previous builds..."
rm -rf "$BUILD_DIR"
rm -rf "$ISO_OUTPUT"
mkdir -p "$BUILD_DIR" "$ISO_OUTPUT"
cd "$BUILD_DIR"
success "Cleaned"

# ── 3. Initialize live-build configuration ────────────────────────────────────
info "Initializing build configuration..."

# Select bootloaders explicitly (Debian 12 live-build warns otherwise)
if [[ "$ARCH" == "arm64" ]]; then
    EXTRA_LB_OPTS=(--bootloaders "grub-efi")
else
    EXTRA_LB_OPTS=(--bootloaders "syslinux,grub-efi")
fi

# NOTE: no nomodeset (breaks VM graphics — no framebuffer driver for X) and
# no quiet/splash (hides boot errors) in the live boot line.
lb config \
    --mode debian \
    --distribution bookworm \
    --archive-areas "main contrib non-free non-free-firmware" \
    --architectures "$ARCH" \
    --binary-images iso-hybrid \
    --bootappend-live "boot=live components rootdelay=10" \
    --debian-installer none \
    --memtest none \
    --iso-application "Omni OS" \
    --iso-publisher "Omni OS Project <https://omnios.ai>" \
    --iso-volume "OMNI_OS" \
    --debian-installer-gui false \
    --firmware-chroot true \
    --security true \
    --updates true \
    --backports true \
    --apt-recommends false \
    --debootstrap-options "--include=ca-certificates,apt-transport-https" \
    --parent-archive-areas "main contrib non-free non-free-firmware" \
    --parent-debian-installer none \
    "${EXTRA_LB_OPTS[@]}"

success "Configuration initialized"

# ── 4. Copy custom configurations ─────────────────────────────────────────────
info "Copying custom configurations..."

# Package lists
# NOTE: config lives beside this script in iso/config/ — NOT in the repo root.
cp -r "$SCRIPT_DIR/config/package-lists/"* config/package-lists/

# Includes (create dirs if absent so the cp never fails)
mkdir -p config/includes.binary config/includes.chroot config/includes.installer
cp -r "$SCRIPT_DIR/config/includes.binary/"* config/includes.binary/ 2>/dev/null || true
cp -r "$SCRIPT_DIR/config/includes.chroot/"* config/includes.chroot/ 2>/dev/null || true
cp -r "$SCRIPT_DIR/config/includes.installer/"* config/includes.installer/ 2>/dev/null || true

# Hooks
cp -r "$SCRIPT_DIR/config/hooks/"* config/hooks/

# Bootloader theme
cp -r "$SCRIPT_DIR/config/includes.binary/boot/grub/" config/includes.binary/boot/grub/ 2>/dev/null || true

# Calamares installer config (settings.conf, modules, branding).
# NOTE: this previously wasn't copied anywhere, so the ISO shipped only
# calamares-settings-debian's stock config — Omni's custom sequence
# (including the post-install initramfs/grub regen step) never ran.
mkdir -p config/includes.chroot/etc/calamares
cp -r "$SCRIPT_DIR/../installer/calamares/"* config/includes.chroot/etc/calamares/

success "Configurations copied"

# ── 5. Add custom bootstrap packages ──────────────────────────────────────────
info "Adding base system packages..."

cat >> config/package-lists/omni-base.list.chroot << 'EOF'

# Additional recommended packages
gnome-disk-utility
gparted
timeshift
grub-customizer
EOF

success "Base packages added"

# ── 6. Build the image ────────────────────────────────────────────────────────
info "Building Omni OS live system..."
echo ""
echo -e "${YELLOW}This process may take 15-30 minutes depending on your internet speed.${RESET}"
echo ""

# Build stage 1: Bootstrap
info "[Stage 1/4] Bootstrapping base system..."
lb bootstrap 2>&1 | tee -p /tmp/lb-bootstrap.log || {
    warn "Bootstrap completed with warnings (check /tmp/lb-bootstrap.log)"
}
success "Bootstrap complete"

# Build stage 2: Chroot
info "[Stage 2/4] Building chroot environment..."
lb chroot 2>&1 | tee -p /tmp/lb-chroot.log || {
    warn "Chroot completed with warnings (check /tmp/lb-chroot.log)"
}
success "Chroot complete"

# Build stage 3: Binary
info "[Stage 3/4] Creating binary image..."
lb binary 2>&1 | tee -p /tmp/lb-binary.log || {
    warn "Binary stage completed with warnings (check /tmp/lb-binary.log)"
}
success "Binary stage complete"

# ── 7. Copy ISO to output directory ───────────────────────────────────────────
info "[Stage 4/4] Finalizing ISO..."

# Find and copy the ISO
find . -name "*.iso" -type f -exec cp {} "$ISO_OUTPUT/" \;

# Rename with version
VERSION="1.0"
DATE=$(date +%Y%m%d)
for iso in "$ISO_OUTPUT"/*.iso; do
    if [[ -f "$iso" ]]; then
        NEW_NAME="$ISO_OUTPUT/omni-os-${VERSION}-${DATE}.iso"
        mv "$iso" "$NEW_NAME"
        success "Created: $NEW_NAME"
        
        # Generate checksums
        cd "$ISO_OUTPUT"
        sha256sum "$(basename "$NEW_NAME")" > "$(basename "$NEW_NAME").sha256"
        md5sum "$(basename "$NEW_NAME")" > "$(basename "$NEW_NAME").md5"
        success "Checksums generated"
    fi
done

# ── 8. Summary ────────────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}✓${RESET} Omni OS ISO build complete!"
echo -e "${GREEN}═══════════════════════════════════════════════════════════${RESET}"
echo ""
echo "ISO Location: $ISO_OUTPUT/"
ls -lh "$ISO_OUTPUT"/*.iso 2>/dev/null || true
echo ""
echo "Checksums:"
cat "$ISO_OUTPUT"/*.sha256 2>/dev/null || true
echo ""
echo "Next steps:"
echo "  1. Verify the ISO checksum"
echo "  2. Write to USB drive using:"
echo "     sudo dd if=omni-os-*.iso of=/dev/sdX bs=4M status=progress oflag=sync"
echo "  3. Or use Etcher/Rufus for easier USB creation"
echo "  4. Boot from USB and try/install Omni OS"
echo ""
echo -e "${BLUE}Happy computing! 🚀${RESET}"
echo ""
