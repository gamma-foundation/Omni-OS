# Omni OS — Build & Test with Oracle VirtualBox

A step-by-step guide for building and testing Omni OS on your main machine
using Oracle VirtualBox: one Debian VM builds the ISO, a second VM boots it.

> **Architecture first — read this before anything else.**
>
> The ISO is built for the architecture of the **build machine**. Make sure
> everything matches end to end:
>
> | Your Mac | Build VM / ISO | Test VM |
> |----------|----------------|---------|
> | Intel | `amd64` | amd64 |
> | Apple Silicon (M1/M2/M3/M4) | `arm64` | arm64 |
>
> VirtualBox on Apple Silicon runs **ARM64 guests only** — there is no x86
> emulation. Check your architecture once and stick with it:
>
> ```bash
> uname -m   # arm64 → use arm64 ISOs everywhere; x86_64 → use amd64
> ```

---

## Step 1: Install VirtualBox

1. Download from https://www.virtualbox.org/wiki/Downloads
   - **macOS hosts**: pick the matching build (`macOS/Apple Silicon` vs
     `macOS/Intel` — the download page labels them).
2. Install the `.dmg`, then run the installer package it contains.
3. (Optional) Install the matching **VirtualBox Extension Pack** for
   extra USB/network features — not required for this guide.

---

## Step 2: Create the Debian 12 build VM

**Download the Debian netinst ISO** (match your architecture!):

```bash
# Intel Mac / x86_64
wget https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-12-amd64-netinst.iso

# Apple Silicon / arm64
wget https://cdimage.debian.org/debian-cd/current/arm64/iso-cd/debian-12-arm64-netinst.iso
```

**Create the VM:**

1. VirtualBox → **New**
2. Name: `omni-build`, Type: **Linux**, Version: **Debian (64-bit)**
   (on Apple Silicon: **Debian (ARM64)**)
3. Memory: **8192 MB** minimum (16 GB if you can spare it)
4. CPUs: **4** (or more)
5. Disk: **60 GB** minimum (the build needs ~50 GB)
6. Settings → Storage → attach the Debian netinst ISO to the optical drive
7. Settings → Network → **NAT** (default is fine)

**Install Debian:**

1. Boot the VM, run the installer
2. Choose a hostname, user + password (remember them!)
3. At "Software selection" make sure **SSH server** and **standard system
   utilities** are ticked
4. Reboot when done, remove the ISO from the optical drive

---

## Step 3: Enable SSH access (for getting the ISO back)

With NAT networking the VM is reachable from the host via **port forwarding**:

1. VM Settings → Network → Advanced → **Port Forwarding**
2. Add rule: Host Port `2222` → Guest Port `22` (Host IP/Guest IP blank)

From your Mac you can then reach the VM at `localhost:2222`:

```bash
ssh -p 2222 youruser@localhost   # test it once the VM is booted
```

---

## Step 4: Install build dependencies

Inside the Debian VM:

```bash
sudo apt update && sudo apt upgrade -y

# Build toolchain
sudo apt install -y \
    live-build debootstrap rsync squashfs-tools xorriso \
    isolinux syslinux-efi grub-pc-bin grub-efi-amd64-bin \
    mtools dosfstools git curl wget

# Rust — needed to build Omni Assistant / Settings / Launcher
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
source "$HOME/.cargo/env"
```

---

## Step 5: Clone and build

The repository is on GitHub now, so no manual file transfer is needed:

```bash
git clone https://github.com/gamma-foundation/Omni-OS.git
cd Omni-OS

# Build everything (assistant, Omni Settings, Omni Launcher, then the ISO)
sudo -E env "PATH=$PATH" ./build-all.sh
```

`build-all.sh` compiles the three Tauri apps first, then walks you through
the ISO build (answer `y` at the prompts). Expect **15–30 minutes** on a
4-CPU VM. Output lands in `iso/output/`:

```bash
ls -lh iso/output/*.iso
sha256sum iso/output/*.iso
```

---

## Step 6: Copy the ISO back to your Mac

From your **Mac** (note the `-P` for the forwarded port):

```bash
mkdir -p ~/Desktop/"Omni OS Builds"
scp -P 2222 youruser@localhost:"~/Omni-OS/iso/output/omni-os-*.iso" \
    ~/Desktop/"Omni OS Builds"/
```

---

## Step 7: Create the Omni OS test VM

1. VirtualBox → **New**
2. Name: `omni-test`, Type: **Linux**, Version: **Debian (64-bit)** (or ARM64)
3. Memory: **4096 MB** minimum (8 GB recommended)
4. CPUs: **2+**
5. Disk: **25 GB+** (or "Do not add a disk" to live-boot only)
6. Settings → System → **Enable EFI** ✅ (the Omni bootloader prefers UEFI)
7. Settings → Display → Graphics Controller: **VMSVGA**,
   Video Memory: **128 MB** — leave **3D Acceleration OFF**
   (KWin compositing glitches without it being stable; see troubleshooting)
8. Settings → Storage → attach `omni-os-*.iso` to the optical drive
9. Boot → the Omni OS live desktop should start

---

## Step 8: What to test on first boot

- [ ] Live desktop boots to the Omni dark theme (top bar + bottom dock)
- [ ] **Meta+Space** opens the Omni Launcher; search an app, a file, press Enter
- [ ] **Meta+Shift+3 / Meta+Shift+4** take full-screen / region screenshots
- [ ] **Alt+F2** still opens KRunner
- [ ] Omni Settings opens from the dock: Network page shows real devices,
      Starter page lists login items
- [ ] Install to the test VM's disk with the Calamares installer (needs a VM disk)
- [ ] **Meta+.** opens the AI Assistant (local Ollama needs configuration —
      see DOCUMENTATION.md)

> **Note on the AI Assistant / network pages in the live session:** the live
> ISO builds the Tauri apps via the `0040-omni-apps.hook.chroot` hook, which
> skips gracefully if the Rust toolchain is missing in the chroot. If the apps
> are absent from the ISO, install them inside the live session with
> `apps/settings/install-settings.sh` and `apps/launcher/install-launcher.sh`.

---

## Troubleshooting

### "This kernel requires an x86-64 CPU" (Apple Silicon)
You built/downloaded an **amd64** ISO. Rebuild inside an **arm64** Debian VM
(or run the whole flow on an Intel Mac).

### Black screen at boot
Toggle the **EFI** setting in the test VM (Step 7.6). Omni OS ships both
BIOS (isolinux) and UEFI (grub-efi) boot paths; one of the two will work —
EFI is the recommended default.

### KWin / Plasma rendering glitches in the test VM
Keep **3D Acceleration off** (VBox's OpenGL is flaky with compositors).
If the desktop still stutters, disable desktop effects:
System Settings → Appearance → Desktop Effects, or run
`qdbus org.kde.KWin /Compositor suspend`.

### Build fails: out of disk space
```bash
df -h
sudo apt clean
cd ~/Omni-OS/iso && sudo lb clean --purge
```
Also enlarge the VM disk (VirtualBox: `VBoxManage modifymedium disk <path> --resize 81920`)
or delete and recreate the VM with more space.

### Build fails: no Rust / apps skipped
The ISO build hooks degrade gracefully without Rust. Install Rust
(Step 4) and rebuild — the ISO then includes Omni Settings, Omni Launcher
and the AI Assistant.

### scp can't reach the VM
Check the port-forward rule (Step 3) and that `sshd` is running in the VM
(`sudo systemctl status ssh`). Use the VM's NAT IP only with a forwarding
rule — `localhost:2222` from the host is the reliable path.

---

## Expected build times

| VM configuration | Build time |
|------------------|-----------|
| 2 CPU, 4 GB RAM  | 45–60 min |
| 4 CPU, 8 GB RAM  | 20–30 min |
| 8 CPU, 16 GB RAM | 10–15 min |

---

## Quick reference

```bash
# Rebuild after code changes (clean ISO build)
cd ~/Omni-OS/iso && sudo lb clean --purge && cd .. && sudo ./build-all.sh

# Rebuild only a Tauri app and reinstall it in an installed test VM
cd ~/Omni-OS/apps/settings && cargo tauri build --release
sudo install -m755 target/release/omni-settings /usr/local/bin/

# Verify ISO checksum on the Mac
shasum -a 256 ~/Desktop/"Omni OS Builds"/omni-os-*.iso
```

---

**Good luck — happy testing! 🚀**
