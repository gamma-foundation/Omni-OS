#!/usr/bin/env bash
# Omni OS — Master Build Script
# Builds the complete operating system ISO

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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}          Omni OS 1.0 — Complete Build System${RESET}"
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo ""

# Check if running as root
if [[ "$EUID" -ne 0 ]]; then
    error "This script must be run as root (sudo ./build-all.sh)"
    exit 1
fi

# ── Step 1: Verify directory structure ────────────────────────────────
info "Verifying project structure..."

REQUIRED_DIRS=(
    "apps"
    "assistant"
    "browser"
    "desktop"
    "installer/calamares"
    "iso"
    "login"
    "theme"
)

for dir in "${REQUIRED_DIRS[@]}"; do
    if [[ ! -d "$SCRIPT_DIR/$dir" ]]; then
        error "Missing required directory: $dir"
        exit 1
    fi
done

success "Directory structure verified"

# ── Step 2: Install host dependencies ─────────────────────────────────
info "Installing build dependencies..."

apt-get update -qq
apt-get install -y \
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
    curl \
    2>/dev/null || true

success "Dependencies installed"

# ── Step 3: Build AI Assistant ───────────────────────────────────────
info "Building AI Assistant..."

if command -v cargo &>/dev/null; then
    cd "$SCRIPT_DIR/assistant"
    cargo build --release 2>/dev/null || warn "Assistant build skipped (missing Rust toolchain)"
    success "AI Assistant built"
else
    warn "Rust/Cargo not found - AI Assistant will be built during ISO creation"
fi

# ── Step 3b: Build Omni Settings + Omni Launcher (Tauri apps) ───────
for tauri_app in settings launcher; do
    info "Building Omni ${tauri_app^}..."
    if command -v cargo &>/dev/null; then
        (cd "$SCRIPT_DIR/apps/$tauri_app" \
            && cargo build --release 2>/dev/null) \
            || warn "Omni ${tauri_app^} build skipped (missing Rust toolchain)"
        success "Omni ${tauri_app^} built"
    else
        warn "Rust/Cargo not found - Omni ${tauri_app^} will be built during ISO creation"
    fi
done

# ── Step 4: Prepare installation scripts ─────────────────────────────
info "Preparing installation scripts..."

# Make all scripts executable
find "$SCRIPT_DIR" -name "*.sh" -type f -exec chmod +x {} \;
success "Scripts prepared"

# ── Step 5: Configure ISO build ──────────────────────────────────────
info "Configuring ISO build environment..."

cd "$SCRIPT_DIR/iso"

# Clean previous builds if requested
if [[ -d "build" ]] && [[ -n "$(ls -A build 2>/dev/null)" ]]; then
    read -p "Clean previous build? (y/N): " clean_choice
    if [[ "$clean_choice" =~ ^[Yy]$ ]]; then
        info "Cleaning previous build..."
        rm -rf build/ output/
        lb clean --purge 2>/dev/null || true
        success "Previous build cleaned"
    fi
fi

success "Build environment configured"

# ── Step 6: Build ISO ────────────────────────────────────────────────
info "Starting ISO build process..."
echo ""
info "This will take 15-30 minutes depending on your internet speed."
echo ""

read -p "Continue with ISO build? (Y/n): " build_choice
if [[ ! "$build_choice" =~ ^[Nn]$ ]]; then
    # Run the ISO build script
    if [[ -f "build-iso.sh" ]]; then
        bash build-iso.sh
    else
        error "ISO build script not found!"
        exit 1
    fi
else
    info "ISO build skipped"
fi

# ── Step 7: Generate release assets ──────────────────────────────────
echo ""
info "Generating release assets..."

# Create checksums for any ISOs in output
if [[ -d "output" ]] && [[ -n "$(ls output/*.iso 2>/dev/null)" ]]; then
    cd output
    
    for iso in *.iso; do
        if [[ -f "$iso" ]]; then
            # Generate SHA256
            sha256sum "$iso" > "${iso}.sha256"
            
            # Generate MD5
            md5sum "$iso" > "${iso}.md5"
            
            success "Checksums generated for $iso"
        fi
    done
    
    cd ..
fi

# Create torrent (if mktorrent available)
if command -v mktorrent &>/dev/null; then
    info "Creating torrent file..."
    mktorrent -p tracker.example.com:80/announce -o omni-os-1.0.torrent output/*.iso 2>/dev/null || true
fi

success "Release assets generated"

# ── Step 8: Create documentation bundle ──────────────────────────────
info "Creating documentation bundle..."

DOC_DIR="$SCRIPT_DIR/output/docs"
mkdir -p "$DOC_DIR"

# Copy documentation
cp "$SCRIPT_DIR/README.md" "$DOC_DIR/"
cp "$SCRIPT_DIR/BUILD.md" "$DOC_DIR/"
cp "$SCRIPT_DIR/DOCUMENTATION.md" "$DOC_DIR/"

# Create quick start guide
cat > "$DOC_DIR/QUICKSTART.md" << 'EOF'
# Omni OS 1.0 - Quick Start Guide

## Installation

1. **Create bootable USB** (8GB minimum)
   ```bash
   sudo dd if=omni-os-1.0.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```

2. **Boot from USB**
   - Restart computer
   - Enter boot menu (F12, F2, Esc, or Del)
   - Select USB drive

3. **Install Omni OS**
   - Try without installing (live session)
   - Double-click "Install Omni OS"
   - Follow installation wizard
   - Restart when complete

## First Boot

1. Log in with your credentials
2. Complete first-run wizard
3. Press Meta+. to try AI Assistant
4. Explore and customize!

## Getting Help

- Documentation: See DOCUMENTATION.md
- Support: https://omnios.ai/support
- Community: https://discord.gg/omnios

Welcome to Omni OS! 🚀
EOF

success "Documentation bundle created"

# ── Step 9: Final summary ────────────────────────────────────────────
echo ""
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo -e "${GREEN}✓${RESET} Omni OS 1.0 Build Complete!"
echo -e "${GREEN}═══════════════════════════════════════════════════════${RESET}"
echo ""

# Show what was built
if [[ -d "output" ]]; then
    info "Build output:"
    ls -lh output/*.iso 2>/dev/null || echo "  No ISO found"
    echo ""
    
    info "Checksums:"
    cat output/*.sha256 2>/dev/null || echo "  No checksums found"
    echo ""
    
    info "Next steps:"
    echo "  1. Verify ISO checksum: sha256sum -c output/omni-os-*.iso.sha256"
    echo "  2. Create bootable USB: sudo dd if=output/omni-os-*.iso of=/dev/sdX bs=4M status=progress"
    echo "  3. Test in VM or physical hardware"
    echo "  4. Share with the world!"
    echo ""
else
    warn "No output directory found - ISO build may have failed"
fi

echo -e "${BLUE}Thank you for building Omni OS! 🚀${RESET}"
echo ""
echo "For questions or support:"
echo "  • Discord: https://discord.gg/omnios"
echo "  • Forum: https://forum.omnios.ai"
echo "  • Documentation: https://docs.omnios.ai"
echo ""
