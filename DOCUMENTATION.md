# Omni OS 1.0 - Complete Documentation

## Table of Contents

1. [Introduction](#introduction)
2. [Installation](#installation)
3. [Getting Started](#getting-started)
4. [AI Assistant](#ai-assistant)
5. [Desktop Environment](#desktop-environment)
6. [Applications](#applications)
7. [System Settings](#system-settings)
8. [Troubleshooting](#troubleshooting)

---

## Introduction

### What is Omni OS?

Omni OS is a modern, privacy-focused desktop operating system based on Debian Linux. It features:

- **Beautiful Dark Theme**: macOS-inspired design with smooth animations
- **Built-in AI Assistant**: Context-aware AI that can see your screen and run commands
- **Privacy First**: No telemetry, no tracking, your data stays on your device
- **Complete App Suite**: Browser, office tools, media players, and more
- **Easy Installation**: User-friendly installer with guided setup

### System Requirements

**Minimum:**
- CPU: Dual-core 64-bit processor (Intel or AMD)
- RAM: 4 GB
- Storage: 20 GB free space
- Display: 1280x720 resolution

**Recommended:**
- CPU: Quad-core processor
- RAM: 8 GB or more
- Storage: 50 GB SSD
- Display: 1920x1080 or higher

---

## Installation

### Creating Installation Media

#### Using Etcher (Recommended)
1. Download the Omni OS ISO from omnios.ai
2. Download and install [Etcher](https://balena.io/etcher)
3. Insert a USB drive (8GB minimum)
4. Open Etcher and select the Omni OS ISO
5. Select your USB drive
6. Click "Flash!" and wait for completion

#### Using Command Line (Linux/macOS)
```bash
# Identify your USB device (BE CAREFUL - this will erase the drive!)
lsblk

# Write ISO to USB (replace /dev/sdX with your actual device)
sudo dd if=omni-os-1.0.iso of=/dev/sdX bs=4M status=progress oflag=sync
sync
```

### Installing Omni OS

1. **Boot from USB**
   - Insert the USB drive
   - Restart your computer
   - Enter BIOS/UEFI (usually F2, F12, or Del during boot)
   - Set USB as first boot device
   - Save and exit

2. **Try or Install**
   - Omni OS will boot into a live environment
   - Test hardware compatibility
   - Double-click "Install Omni OS" when ready

3. **Installation Steps**
   - Select your language and keyboard layout
   - Choose installation type:
     - **Erase disk**: Install Omni OS on entire disk (recommended for beginners)
     - **Manual partitioning**: Advanced users can create custom partitions
   - Select your timezone
   - Create your user account
   - Wait for installation to complete (~15-30 minutes)
   - Restart and remove USB

### Post-Installation

On first boot, you'll be greeted by the Omni OS welcome wizard. Follow the prompts to:
- Configure your AI Assistant
- Set default applications
- Apply the Omni theme
- Create welcome documents

---

## Getting Started

### Desktop Overview

**Top Panel (Menu Bar)**
- Left: Application launcher (Omni logo), application menu
- Right: System tray (WiFi, Bluetooth, volume, battery), clock

**Bottom Dock**
- Pinned applications (left side)
- Running applications (center)
- Trash (right side)
- Hover over icons to see previews

**Desktop**
- Clean, minimal workspace
- Right-click for context menu
- Drag and drop files

### Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| `Meta` | Open application launcher |
| `Meta+.` | Toggle AI Assistant |
| `Meta+Space` | Open Omni Launcher (Spotlight-style search) |
| `Alt+F2` | Open KRunner (advanced runner) |
| `Alt+Tab` | Switch applications |
| `Meta+E` | Open file manager |
| `Meta+B` | Open web browser |
| `Meta+T` | Open terminal |
| `Meta+C` | Open calendar |
| `PrintScreen` | Take screenshot |
| `Meta+Shift+3` | Take full-screen screenshot (macOS-style) |
| `Meta+Shift+4` | Take region screenshot (macOS-style) |
| `Alt+F4` | Close window |
| `Meta+D` | Show desktop |
| `Meta+L` | Lock screen |
| `Meta+Left/Right` | Snap window to side |

### Touchpad Gestures

- **Two-finger scroll**: Scroll up/down
- **Three-finger swipe up**: Show all windows
- **Three-finger swipe left/right**: Switch virtual desktops
- **Pinch**: Zoom in/out (supported apps)

---

## AI Assistant

### Overview

Omni's built-in AI assistant can help you with tasks, answer questions, and even control your system.

### Opening the Assistant

- Press `Meta+.` (Meta key + Period)
- Or click the sparkle icon in the system tray

### Features

**Natural Language Commands**
- "What files are in my Downloads folder?"
- "Find all PDFs modified this week"
- "Summarize what's in my clipboard"

**System Control**
- "Open a new Python project in VS Code"
- "Take a screenshot and describe it"
- "Clean up my desktop"

**File Operations**
- Read and write files
- Search by name or content
- Organize folders

**Context Awareness**
- Sees your active window title
- Can access clipboard (with permission)
- Takes screenshots on request

### Configuration

Click the gear icon in the Assistant window to configure:

**AI Provider**
- **Ollama** (local, private, free) - runs on your device
- **Anthropic Claude** (cloud) - requires API key
- **OpenAI GPT** (cloud) - requires API key

**Permissions**
- Allow shell commands
- Allow file read/write
- Allow screenshots
- Include active window info
- Include clipboard content

**General**
- Start with system
- Hotkey configuration

### Privacy

- Local models (Ollama) keep everything on your device
- Cloud providers have their own privacy policies
- You control what permissions to grant
- No data is sent to Omni OS developers

---

## Desktop Environment

### Customization

**Changing Wallpaper**
1. Right-click on desktop
2. Select "Configure Desktop"
3. Choose wallpaper or color
4. Click "Apply"

**Panel Settings**
1. Right-click on panel
2. Select "Enter Edit Mode"
3. Add/remove widgets
4. Adjust size and position

**Theme Settings**
1. Open System Settings
2. Go to "Appearance" → "Global Theme"
3. Choose Omni Dark or other themes
4. Customize colors, fonts, icons

### Widgets

Add widgets by:
1. Right-click desktop or panel
2. Select "Add Widgets"
3. Drag desired widget to desktop/panel

**Popular Widgets:**
- Weather forecast
- System monitor (CPU, RAM, network)
- Calendar and events
- News feeds
- Sticky notes

### Virtual Desktops

Omni OS supports multiple virtual desktops:

- **Add desktop**: Click "+" in task switcher
- **Switch desktops**: Three-finger swipe or `Ctrl+F1/F2/F3...`
- **Move window**: Right-click title bar → "More Actions" → "Move to Desktop"

---

## Applications

### Included Applications

**Internet**
- **Omni Browser**: Privacy-focused web browser (Chromium-based)
- **Omni Mail**: Email client

**Multimedia**
- **Omni Music**: Music player (Elisa)
- **Omni Photos**: Image viewer and organizer (Gwenview)

**Productivity**
- **Omni Editor**: Text/code editor (Kate)
- **Omni Files**: File manager (Dolphin)
- **Omni Calendar**: Calendar and scheduling
- **Omni Calculator**: Scientific calculator

**Utilities**
- **Omni Terminal**: Terminal emulator (Konsole)
- **Omni Settings**: System configuration
- **Ark**: Archive manager (zip, tar, etc.)
- **Spectacle**: Screenshot tool

### Installing Additional Software

#### Discover Software Center (Recommended)
1. Open application launcher
2. Search for "Discover"
3. Browse categories or search
4. Click "Install"

#### Command Line
```bash
# Update package list
sudo apt update

# Search for packages
apt search package-name

# Install package
sudo apt install package-name

# Remove package
sudo apt remove package-name
```

#### Flatpak Support
```bash
# Install Flatpak
sudo apt install flatpak

# Add Flathub repository
flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo

# Install app
flatpak install flathub app-id
```

---

## System Settings

### Accessing Settings

- Click application launcher → "Settings"
- Or press `Meta`, type "settings", press Enter
- Or press `Meta+Space` and type "settings"

### Omni Settings (macOS-style)

Omni Settings is a custom macOS-style settings app with a searchable
sidebar, your user card, and grouped sections:

- **Live pages** — Network (Wi-Fi scan/join, Ethernet, Bluetooth), VPN
  (WireGuard/OpenVPN profiles, Mullvad status), and Starter (login items).
- **Hand-off pages** — Appearance, Displays, Sound, Users & Groups, and the
  rest open the matching Plasma System Settings module, so nothing is a dead
  placeholder.
- **Honest states** — if a backend (NetworkManager, BlueZ) is missing you get
  an explanatory note, never a fake control.

The full Plasma System Settings remains available for every module.

### Omni Launcher

Press `Meta+Space` for the Spotlight-style launcher:

- **Apps** — search installed applications (including Flatpaks)
- **Files** — search your Desktop, Documents, Downloads, Music, Pictures and
  Videos folders
- **Actions** — open Omni Settings, lock the screen, or search Flathub for
  anything that isn't installed yet

Keyboard: `↑/↓` (or `Ctrl+N/P`) to navigate, `Enter` to activate, `Esc` to
dismiss. The launcher also dismisses when it loses focus.

### Categories

**Appearance**
- Global Theme: Overall look and feel
- Colors: Color schemes
- Fonts: System fonts
- Icons: Icon themes
- Cursor: Mouse cursor themes

**Workspace**
- Desktop Behavior: Click behavior, focus settings
- Window Management: Window rules, tiling
- Task Manager: Dock settings
- Virtual Desktops: Number and naming

**Hardware**
- Display: Resolution, scaling, multiple monitors
- Sound: Output/input devices, volume
- Power: Battery management, sleep settings
- Input Devices: Keyboard, mouse, touchpad

**Network & Internet**
- WiFi: Wireless networks
- Bluetooth: Pair devices
- Network Settings: Wired connections, proxy

**Users**
- Account Details: Name, password, avatar
- Login Screen: SDDM theme
- Autologin: Automatic login options

**Security & Privacy**
- Firewall: Enable/configure UFW
- File Encryption: Encrypt home directory
- Privacy: Telemetry (none!), data collection

**Updates**
- Check for updates
- Configure automatic updates
- View update history

---

## Troubleshooting

### Common Issues

**WiFi Not Working**
```bash
# Check if WiFi is blocked
rfkill list

# Unblock if needed
sudo rfkill unblock wifi

# Restart network manager
sudo systemctl restart NetworkManager
```

**Bluetooth Issues**
```bash
# Check Bluetooth service
sudo systemctl status bluetooth

# Restart if needed
sudo systemctl restart bluetooth

# Pair device
bluetoothctl
scan on
pair XX:XX:XX:XX:XX:XX
trust XX:XX:XX:XX:XX:XX
connect XX:XX:XX:XX:XX:XX
```

**Display/Resolution Problems**
```bash
# Detect displays
xrandr

# Set resolution (example: 1920x1080)
xrandr --output HDMI-1 --mode 1920x1080

# Make permanent: add to ~/.profile
```

**Sound Not Working**
```bash
# Check audio devices
aplay -l

# Unmute channels
alsamixer  # Use arrow keys, press M to unmute

# Restart PulseAudio/PipeWire
systemctl --user restart pipewire
```

**Slow Performance**
1. Check RAM usage: Open System Monitor
2. Disable unnecessary startup apps
3. Clear cache: `sudo apt clean`
4. Check disk space: `df -h`
5. Consider upgrading to SSD

**Application Crashes**
```bash
# Check logs
journalctl -xe

# Reinstall app
sudo apt install --reinstall app-name

# Check for missing dependencies
ldd /path/to/app
```

### Recovery Mode

If Omni OS won't boot:

1. **GRUB Menu**: Hold Shift during boot
2. **Advanced Options**: Select "Advanced options for Omni OS"
3. **Recovery Mode**: Select kernel with "(recovery mode)"
4. **Options**:
   - Resume: Continue normal boot
   - Root: Drop to root shell
   - fsck: Check filesystem
   - dpkg: Fix broken packages

### Getting Help

**Official Resources**
- Documentation: https://docs.omnios.ai
- Community Forum: https://community.omnios.ai
- Issue Tracker: https://github.com/omnios/issues
- Support: https://omnios.ai/support

**Community**
- Reddit: r/OmniOS
- Discord: discord.gg/omnios
- Matrix: #omnios:matrix.org

### Reporting Bugs

When reporting issues, include:
1. Omni OS version (`cat /etc/os-release`)
2. Hardware specs (CPU, RAM, GPU)
3. Steps to reproduce
4. Expected vs actual behavior
5. Screenshots/logs if applicable

---

## Appendix

### Keyboard Layout Reference

Omni OS supports hundreds of keyboard layouts. To change:
1. System Settings → Input Devices → Keyboard
2. Select your layout
3. Apply

### Command Line Tips

```bash
# Navigate
cd ~/Documents      # Change directory
ls -la             # List all files
pwd                # Show current path

# File operations
cp file.txt backup.txt    # Copy
mv file.txt Documents/    # Move
rm file.txt              # Remove
mkdir new-folder         # Create directory

# Search
grep "text" file.txt     # Search in file
find ~ -name "*.pdf"     # Find files

# System info
neofetch                 # System summary
htop                     # Process viewer
df -h                    # Disk usage
free -h                  # Memory usage
```

### Partitioning Scheme (Recommended)

For manual partitioning:
- `/boot/efi`: 512 MB (EFI System Partition)
- `/`: 30-50 GB (root filesystem)
- `/home`: Remaining space (user data)
- `swap`: Equal to RAM (optional, for hibernation)

### Backup Strategy

Use Timeshift for system backups:
```bash
# Install Timeshift
sudo apt install timeshift

# Create snapshot
sudo timeshift --create --comments "Before update"

# Restore from live USB
timeshift --restore
```

Backup user data separately:
```bash
# Backup home directory
tar -czf backup.tar.gz /home/username

# Restore
tar -xzf backup.tar.gz -C /
```

---

## License & Credits

Omni OS is free and open-source software licensed under GPL-3.0.

**Built with:**
- Debian GNU/Linux
- KDE Plasma Desktop
- Tauri (AI Assistant)
- Many amazing open-source projects

**Contributors:**
- Lead Developer: [Your Name]
- Design Team: [Names]
- Community Contributors: See GitHub

© 2024 Omni OS Project

---

*Last updated: January 2024*  
*Version: 1.0*
