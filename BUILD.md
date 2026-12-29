# Omni OS 1.0 - Build from Source

This guide will help you build a complete bootable Omni OS ISO from source.

## Building on macOS (Docker — no VM)

On a Mac you do not need a VM or Debian: Docker provides the Linux layer
transparently. Install [Docker Desktop](https://docker.com) (or OrbStack),
then run **one command** from the repo root:

```bash
./docker/build-on-mac.sh
```

It auto-detects your architecture — Apple Silicon builds an **arm64 ISO**
(what VirtualBox on Apple Silicon runs), Intel builds amd64 — compiles the
three Tauri apps inside the container, and drops the ISO into `iso/output/`.

> **For users:** none of this is needed to *use* Omni OS. Download the
> ready-made ISO from the
> [GitHub Releases](https://github.com/gamma-foundation/Omni-OS/releases) page —
> CI builds and publishes it automatically for every version tag.

## Prerequisites

### Hardware Requirements
- **Host System**: Linux (Debian/Ubuntu recommended) — the build uses
  live-build/apt and **will not run on macOS or Windows natively**. On a Mac,
  build inside a Debian VM — see [SETUP-VIRTUALBOX.md](SETUP-VIRTUALBOX.md)
  (VirtualBox, includes arch-matching notes for Apple Silicon) or
  [SETUP-UTM.md](SETUP-UTM.md) (UTM).
- **RAM**: Minimum 8 GB (16 GB recommended)
- **Storage**: At least 50 GB free space
- **Internet**: Required for downloading packages

### Software Dependencies

```bash
# Update your system
sudo apt update && sudo apt upgrade -y

# Install build dependencies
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
```

## Quick Start

```bash
# Clone the repository
git clone https://github.com/gamma-foundation/Omni-OS.git
cd Omni-OS

# Navigate to ISO directory
cd iso

# Run the build script (as root)
sudo ./build-iso.sh

# Wait 15-30 minutes for build to complete
# ISO will be in iso/output/
```

## Detailed Build Process

### Step 1: Repository Setup

```bash
# Clone with submodules (if any)
git clone --recursive https://github.com/gamma-foundation/Omni-OS.git
cd omni-os

# Verify structure
ls -la
# Should see: apps, assistant, browser, desktop, installer, iso, theme, etc.
```

### Step 2: Configure Build Environment

Edit `iso/config/package-lists/` to customize included packages:

```bash
# Add custom packages
echo "your-package" >> iso/config/package-lists/omni-desktop.list.chroot
```

### Step 3: Build the ISO

```bash
cd iso
sudo ./build-iso.sh
```

The build process:
1. Installs dependencies
2. Cleans previous builds
3. Initializes live-build configuration
4. Bootstraps Debian base system
5. Installs packages in chroot
6. Applies custom configurations
7. Creates bootable ISO
8. Generates checksums

**Build time**: 15-30 minutes depending on internet speed

### Step 4: Verify the ISO

```bash
cd iso/output

# Check file size (should be ~3-4 GB)
ls -lh omni-os-*.iso

# Verify checksum
sha256sum -c omni-os-*.iso.sha256
```

### Step 5: Create Installation Media

#### Option A: Using Etcher (GUI - Recommended)
1. Download [Balena Etcher](https://www.balena.io/etcher/)
2. Insert USB drive (8GB minimum)
3. Select Omni OS ISO
4. Select USB drive
5. Click "Flash!"

#### Option B: Using dd (Command Line)
```bash
# Identify USB device (CAREFUL - this erases the drive!)
lsblk

# Write ISO (replace /dev/sdX with actual device)
sudo dd if=omni-os-1.0.iso of=/dev/sdX bs=4M status=progress oflag=sync
sync

# Safely eject
sudo eject /dev/sdX
```

#### Option C: Using Ventoy (Multi-boot USB)
1. Install Ventoy to USB: https://www.ventoy.net
2. Copy ISO to Ventoy partition
3. Boot and select Omni OS from menu

## Testing

### Virtual Machine Testing (Recommended Before Physical Install)

#### QEMU/KVM (Linux)
```bash
# Install QEMU
sudo apt install qemu-kvm virt-manager

# Run ISO in VM
qemu-system-x86_64 \
    -cdrom iso/output/omni-os-1.0.iso \
    -m 4096 \
    -cpu host \
    -enable-kvm \
    -vga virtio \
    -boot d
```

#### VirtualBox
```bash
# Create new VM
VBoxManage createvm --name "Omni OS Test" --register
VBoxManage modifyvm "Omni OS Test" --memory 4096 --vram 128
VBoxManage storagectl "Omni OS Test" --name "IDE Controller" --add ide
VBoxManage storageattach "Omni OS Test" --storagectl "IDE Controller" \
    --port 0 --device 0 --type dvddrive \
    --medium iso/output/omni-os-1.0.iso
VBoxManage startvm "Omni OS Test" --type gui
```

#### VMware
1. Create new virtual machine
2. Select "Installer disc image file"
3. Browse to Omni OS ISO
4. Set Linux → Debian 12.x 64-bit
5. Allocate 4GB+ RAM, 50GB+ disk
6. Finish and power on

### Physical Hardware Testing

1. **Boot from USB**
   - Insert USB drive
   - Power on computer
   - Press boot menu key (F12, F2, Esc, or Del)
   - Select USB drive

2. **Try Without Installing**
   - Omni OS boots to live session
   - Test WiFi, Bluetooth, sound, display
   - Ensure hardware compatibility

3. **Install When Ready**
   - Double-click "Install Omni OS"
   - Follow installation wizard
   - Restart when complete

## Customization

### Adding Custom Packages

Edit `iso/config/package-lists/omni-desktop.list.chroot`:

```bash
# Add your favorite apps
vim iso/config/package-lists/omni-desktop.list.chroot

# Examples:
vlc
gimp
steam
discord
```

### Changing Default Settings

Modify files in:
- `apps/` - Application configurations
- `desktop/` - Desktop theme settings
- `theme/` - Icons, colors, wallpapers

### Including Custom Scripts

Add scripts to `iso/config/includes.chroot/usr/local/bin/`:

```bash
#!/bin/bash
# Your custom setup script
echo "Welcome to Omni OS!"
```

Make executable:
```bash
chmod +x iso/config/includes.chroot/usr/local/bin/your-script.sh
```

### Custom Wallpaper

Replace `desktop/wallpapers/default.jpg` with your image:
```bash
cp your-wallpaper.jpg desktop/wallpapers/default.jpg
```

## Troubleshooting

### Build Fails: "Could not find package"
```bash
# Update package lists
sudo lb clean --cache
sudo apt update

# Retry build
sudo ./build-iso.sh
```

### Build Too Slow
```bash
# Use faster mirror
export LB_DEBIAN_MIRROR="http://mirror.your-country.debian.net/debian"

# Limit packages to essentials
# Edit iso/config/package-lists/ and remove unnecessary packages
```

### ISO Won't Boot
```bash
# Rebuild with different bootloader
sudo lb clean --binary
sudo lb config --bootloader syslinux
sudo ./build-iso.sh
```

### Out of Disk Space
```bash
# Clean build cache
sudo lb clean --all

# Remove old ISOs
rm -rf iso/output/*

# Free up space
sudo apt clean
```

### GRUB Doesn't Detect Omni OS
After installation, update GRUB from another Linux installation:
```bash
sudo os-prober
sudo update-grub
```

## Distribution

### Sharing Your Custom ISO

1. Upload to cloud storage (Google Drive, Dropbox, etc.)
2. Seed via torrent
3. Host on your website
4. Share on community forums

**Note**: Respect Debian GPL and included software licenses

### Creating a Release

1. Update version in `installer/calamares/branding/omni/branding.desc`
2. Tag release in git:
```bash
git tag -a v1.0 -m "Omni OS 1.0 Release"
git push origin v1.0
```

3. Create GitHub release with ISO attached
4. Announce on social media/forums

## Performance Optimization

### Faster Builds with Ccache
```bash
# Install ccache
sudo apt install ccache

# Enable in build
export CCACHE_DIR="/path/to/ccache"
export USE_CCACHE=1

# Rebuild
sudo ./build-iso.sh
```

### Parallel Downloads
```bash
# Edit /etc/apt/apt.conf.d/99custom
APT::Acquire::Retries "3";
Acquire::http::Pipeline-Depth "0";
Acquire::http::No-Cache "true";
Acquire::BrokenProxy    "true";
```

## Security Considerations

### Secure Boot
Omni OS currently doesn't support Secure Boot. Disable it in BIOS if enabled.

### Encryption
During installation, choose "Manual partitioning" to enable LUKS encryption.

### Firewall
Enable firewall post-installation:
```bash
sudo apt install ufw
sudo ufw enable
sudo ufw status
```

## Contributing

### Reporting Issues
```bash
# Gather system info
neofetch --stdout > system-info.txt

# Include in bug report:
- Hardware specs
- Steps to reproduce
- Expected vs actual behavior
- Logs: /var/log/installer/*
```

### Submitting Patches
1. Fork repository
2. Create feature branch
3. Make changes
4. Test thoroughly
5. Submit pull request

## Resources

- **Documentation**: See DOCUMENTATION.md
- **Website**: https://omnios.ai
- **GitHub**: https://github.com/omnios/omni-os
- **Forum**: https://forum.omnios.ai
- **Discord**: https://discord.gg/omnios

## License

Omni OS is licensed under GPL-3.0. See LICENSE file for details.

Components may have their own licenses:
- Debian: GPL
- KDE Plasma: GPL
- Tauri: Apache 2.0 / MIT
- Icons/themes: Various (see individual files)

---

**Happy Building! 🚀**

For questions or help, join our Discord: https://discord.gg/omnios
