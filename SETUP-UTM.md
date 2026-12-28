# Omni OS Build Setup Guide for macOS

## Quick Start: Building with UTM VM

### Step 1: Install UTM

**Download UTM:**
- Visit: https://mac.getutm.app/
- Click "Download" (free)
- Or support development: https://buy.stripe.com/test_28o7vy4bXaTJ3Gg000

**Install:**
1. Open the downloaded `.dmg` file
2. Drag UTM to Applications folder
3. Launch UTM from Applications

---

### Step 2: Create Debian 12 VM

**VM Configuration:**
1. Click **"Create a New Virtual Machine"** in UTM
2. Choose **"Virtualize"** → **"Linux"**
3. Select **"Debian 12 (bookworm)"** or use ISO method below

**Alternative: Download Pre-made Debian Image**
```bash
# Download Debian 12 cloud image
cd ~/Downloads
wget https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2
```

**VM Settings:**
- **RAM**: 8192 MB (8GB minimum, 16GB recommended)
- **CPU**: 4 cores (or all available cores)
- **Storage**: 60 GB minimum (100GB recommended)
- **Network**: Shared Network (NAT)

---

### Step 3: Install Debian 12 (If using ISO)

**Download ISO:**
```bash
cd ~/Downloads
wget https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-12.5.0-amd64-netinst.iso
```

**Installation Steps:**
1. In UTM, create new VM with the ISO
2. Boot and follow Debian installer
3. **Important**: Install `ssh` and `sudo` during installation
4. Set up user account (remember credentials!)
5. Complete installation (~20 minutes)

---

### Step 4: Prepare Debian VM for Omni OS Build

Once Debian is installed, run these commands:

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install essential tools
sudo apt install -y \
    git \
    wget \
    curl \
    vim \
    htop \
    qemu-guest-agent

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
    dosfstools

# Install Rust for AI Assistant (optional but recommended)
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
source $HOME/.cargo/env

# Verify installation
rustc --version
cargo --version
```

---

### Step 5: Transfer Omni OS Project to VM

**Option A: Using SCP (Recommended)**

On your **macOS host**, run:
```bash
cd "/Users/benas/Desktop/Work/Products/Omni OS"
tar -czf omni-os.tar.gz ./*
```

Then transfer to VM (replace IP with your VM's IP):
```bash
# Find VM IP (in Debian VM, run: ip addr)
scp omni-os.tar.gz user@vm-ip:~/
```

In the **Debian VM**:
```bash
cd ~
tar -xzf omni-os.tar.gz
cd "Omni OS"
```

**Option B: Using Shared Folder (UTM)**
1. In UTM, go to VM Settings → Sharing
2. Enable "Share Directory"
3. Add your Omni OS project folder
4. In Debian VM, mount at `/mnt/host`

**Option C: Git Clone**
```bash
# If your project is in a Git repository
cd ~
git clone <your-repo-url> "Omni OS"
cd "Omni OS"
```

---

### Step 6: Build the ISO

In your **Debian VM**:

```bash
cd ~/Omni\ OS

# Make scripts executable
chmod +x *.sh

# Run the master build script
sudo ./build-all.sh
```

**Build Process:**
1. Verifies directory structure ✓
2. Installs dependencies ✓
3. Builds AI Assistant (if Rust installed) ✓
4. Configures live-build environment ✓
5. **Builds ISO** (15-30 minutes) ← This is the long part
6. Generates checksums ✓

**Monitor Progress:**
```bash
# Watch build logs in real-time
tail -f /var/log/live/build.log
```

---

### Step 7: Retrieve the Built ISO

Once build completes successfully:

**In Debian VM:**
```bash
cd ~/Omni\ OS/iso/output
ls -lh *.iso
sha256sum *.iso
```

**Transfer ISO back to macOS:**

From **macOS host**:
```bash
# Create output directory
mkdir -p ~/Desktop/"Omni OS Builds"

# Copy ISO from VM (replace IP and path)
scp user@vm-ip:"~/Omni OS/iso/output/omni-os-*.iso" ~/Desktop/"Omni OS Builds"/

# Copy checksums too
scp user@vm-ip:"~/Omni OS/iso/output/*.sha256" ~/Desktop/"Omni OS Builds"/
```

---

### Step 8: Test the ISO

**Option A: Test in UTM**
1. Create new VM in UTM
2. Select the built ISO as boot media
3. Boot and test Omni OS

**Option B: Create Bootable USB**
```bash
# On macOS (requires USB drive 8GB+)
# Identify USB device
diskutil list

# Write ISO (CAREFUL - replace diskX with correct device!)
sudo dd if=~/Desktop/"Omni OS Builds"/omni-os-1.0.iso of=/dev/rdiskX bs=4M status=progress
sync
```

**Option C: Use Balena Etcher**
1. Download: https://www.balena.io/etcher/
2. Select Omni OS ISO
3. Select USB drive
4. Flash!

---

## Troubleshooting

### Build Fails: "Out of Disk Space"
```bash
# In Debian VM
df -h
sudo apt clean
sudo lb clean --all
```

### Build Too Slow
- Increase VM CPU cores to 4-8
- Increase RAM to 8-16GB
- Use faster storage (SSD preferred)

### Network Issues in VM
```bash
# Restart networking
sudo systemctl restart networking

# Or reboot VM
sudo reboot
```

### AI Assistant Build Fails
```bash
# Install Rust toolchain
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
source $HOME/.cargo/env

# Build manually
cd assistant
cargo build --release
```

---

## Expected Build Times

| VM Configuration | Build Time |
|-----------------|------------|
| 2 CPU, 4GB RAM  | 45-60 min  |
| 4 CPU, 8GB RAM  | 20-30 min  |
| 8 CPU, 16GB RAM | 10-15 min  |

---

## Next Steps After Building

1. ✅ Verify ISO checksum
2. ✅ Test in VM (QEMU/VirtualBox/UTM)
3. ✅ Test hardware compatibility
4. ✅ Install on physical hardware (optional)
5. ✅ Customize and share!

---

## Quick Reference Commands

**In Debian VM:**
```bash
# Check build progress
watch -n 5 'du -sh ~/Omni\ OS/iso/build/*'

# View logs
tail -f /var/log/live/build.log

# Clean and rebuild
sudo lb clean --purge
sudo ./build-all.sh
```

**On macOS:**
```bash
# Compress project for transfer
cd "/Users/benas/Desktop/Work/Products/Omni OS"
tar -czf omni-os-backup.tar.gz ./*

# Extract ISO from VM
scp user@vm-ip:"~/Omni OS/iso/output/*.iso" ./
```

---

## Resources

- **Documentation**: See README.md, BUILD.md
- **Support**: https://discord.gg/omnios
- **Debian Docs**: https://www.debian.org/doc/
- **UTM Docs**: https://docs.getutm.app/

---

**Good luck building Omni OS! 🚀**
