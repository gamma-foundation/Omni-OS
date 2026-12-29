# Omni OS 1.0

<div align="center">

![Omni OS Banner](desktop/wallpapers/default.jpg)

**A modern, privacy-focused desktop operating system with built-in AI assistance**

[Website](https://omnios.ai) • [Documentation](DOCUMENTATION.md) • [Build Guide](BUILD.md) • [Support](https://omnios.ai/support)

[![License](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
[![Debian](https://img.shields.io/badge/based%20on-Debian-red.svg)](https://debian.org)
[![Plasma](https://img.shields.io/badge/desktop-Plasma%205-blue.svg)](https://kde.org/plasma-desktop)
[![Release](https://img.shields.io/badge/release-1.0-green.svg)](https://github.com/omnios/omni-os/releases)

</div>

---

## ✨ Features

### 🤖 AI-Powered Desktop
Built-in AI assistant that can see your screen, run commands, manage files, and help you work faster. Press `Meta+.` to activate.

### 🎨 Beautiful Design
macOS-inspired dark theme with smooth animations, frosted glass effects, and meticulous attention to detail.

### 🔒 Privacy First
- No telemetry or tracking
- Local AI processing with Ollama support
- Your data stays on your device
- Open-source and auditable

### 📦 Complete Application Suite
- **Omni Browser**: Privacy-focused web browser
- **Omni Files**: Powerful file manager
- **Omni Editor**: Code/text editor with syntax highlighting
- **Omni Terminal**: Modern terminal emulator
- **Omni Settings**: macOS-style system settings (Network, VPN, login items live; deep modules hand off to Plasma)
- **Omni Launcher**: Spotlight-style launcher — apps, files and quick actions on `Meta+Space`, with Flathub search fallback
- **Omni Music**, **Photos**, **Mail**, **Calendar**, **Calculator**, and more

### ⚡ Performance
- Lightweight Debian base
- Optimized KDE Plasma desktop
- Fast boot times
- Low resource usage (4GB RAM minimum)

---

## 🚀 Quick Start

### Download Pre-built ISO
```bash
# Visit https://omnios.ai/download
# Or use direct link (example)
wget https://releases.omnios.ai/omni-os-1.0.iso
```

### Create Installation USB
```bash
# Using dd (Linux/macOS)
sudo dd if=omni-os-1.0.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

Or use [Balena Etcher](https://balena.io/etcher/) for a GUI option.

### Build from Source
See [BUILD.md](BUILD.md) for complete build instructions.

```bash
git clone https://github.com/gamma-foundation/Omni-OS.git
cd Omni-OS/iso
sudo ./build-iso.sh   # Debian/Linux host only — see BUILD.md
```

---

## 📸 Screenshots

### Desktop
![Desktop](screenshots/desktop.png)
*Clean, macOS-inspired interface with top panel and bottom dock*

### AI Assistant
![Assistant](screenshots/assistant.png)
*AI assistant helping with system tasks*

### File Manager
![Files](screenshots/files.png)
*Powerful file management with intuitive interface*

---

## 🖥️ System Requirements

### Minimum
- **CPU**: Dual-core 64-bit processor
- **RAM**: 4 GB
- **Storage**: 20 GB free space
- **Display**: 1280x720 resolution

### Recommended
- **CPU**: Quad-core processor
- **RAM**: 8 GB or more
- **Storage**: 50 GB SSD
- **Display**: 1920x1080 resolution

---

## 📋 What's Included

### Base System
- Debian GNU/Linux 12 (Bookworm)
- Linux Kernel 6.1 LTS
- systemd init system
- APT package manager

### Desktop Environment
- KDE Plasma 5.27
- KWin compositor with blur effects
- Dolphin file manager
- Konsole terminal
- Kate text editor
- System Settings

### Applications
| Category | Applications |
|----------|-------------|
| **Internet** | Omni Browser (Chromium), KMail |
| **Multimedia** | Elisa (Music), Gwenview (Photos), VLC |
| **Productivity** | LibreOffice, Ark (archiver), Okular (PDF) |
| **Utilities** | Spectacle (screenshots), GParted, Timeshift |
| **Development** | Kate, Git, Python 3, Node.js (optional) |

### Custom Components
- **Omni Assistant**: Tauri-based AI assistant
- **Omni Settings**: Tauri-based macOS-style settings app (merged from Arch-Config)
- **Omni Launcher**: Tauri-based Spotlight-style launcher (merged from Arch-Config)
- **Omni Theme**: Custom Plasma/GTK theme
- **SDDM Theme**: Custom login screen
- **Plymouth**: Boot splash animation
- **Icons**: Custom icon set

> See [MERGE-NOTES.md](MERGE-NOTES.md) for what was ported from the
> Arch-Config (Monochrome Hyprland) project and how.

---

## 🛠️ Architecture

```
Omni OS/
├── apps/                    # Application configurations
│   ├── calculator/
│   ├── calendar/
│   ├── editor/
│   ├── files/
│   ├── music/
│   ├── photos/
│   ├── settings/            # Omni Settings (Tauri) — macOS-style settings app
│   ├── launcher/            # Omni Launcher (Tauri) — Spotlight-style launcher
│   ├── tools/               # Dev tools (icon generator)
│   └── install-apps.sh     # Apps installer script
├── assistant/               # AI Assistant (Tauri + Rust)
│   ├── src/
│   │   ├── ai.rs           # AI provider logic
│   │   ├── tools.rs        # System tools integration
│   │   ├── config.rs       # Configuration management
│   │   └── main.rs         # Tauri application
│   ├── ui/
│   │   ├── index.html      # Frontend HTML
│   │   ├── app.js          # Frontend JavaScript
│   │   └── styles/
│   │       └── app.css     # UI styling
│   └── tauri.conf.json     # Tauri configuration
├── browser/                 # Web browser customization
│   ├── chrome-theme/       # Browser theme extension
│   ├── new-tab/            # New tab page
│   ├── policies/           # Enterprise policies
│   └── install-browser.sh  # Browser installer
├── desktop/                 # Desktop theming
│   ├── gtk/                # GTK themes
│   ├── icons/              # Icon theme
│   ├── kwin/               # Window manager config
│   ├── plasma/             # Plasma theme
│   └── apply-theme.sh      # Theme installer
├── installer/               # Calamares installer
│   └── calamares/
│       ├── branding/omni/  # Installer branding
│       ├── modules/        # Installation modules
│       └── settings.conf   # Installer config
├── iso/                     # Live ISO build
│   ├── config/
│   │   ├── package-lists/  # Package lists
│   │   ├── hooks/          # Build hooks (incl. Tauri app builds)
│   │   └── includes/       # Chroot includes
│   └── build-iso.sh        # ISO build script
├── login/                   # SDDM login theme
│   └── sddm-theme/
├── theme/                   # Additional theming
│   ├── plymouth/           # Boot splash
│   ├── kvantum/            # Qt theme
│   └── libreoffice/        # Office theme
├── MERGE-NOTES.md           # What was merged from Arch-Config
├── DOCUMENTATION.md         # User documentation
├── BUILD.md                 # Build instructions
└── README.md                # This file
```

---

## 🔧 Customization

### Changing the Theme
Edit files in `desktop/` and `theme/` directories, then rebuild:
```bash
cd iso
sudo ./build-iso.sh
```

### Adding Packages
Add to `iso/config/package-lists/omni-desktop.list.chroot`:
```
your-package-name
```

### Modifying AI Assistant
The assistant is in `assistant/` directory:
```bash
cd assistant
# Edit source files
cargo build --release
```

---

## 🤝 Contributing

We welcome contributions! See these ways to help:

### Development
- Fix bugs
- Add features
- Improve performance
- Write tests

### Documentation
- Improve user docs
- Write tutorials
- Translate content

### Design
- Create wallpapers
- Design icons
- Improve UI/UX

### Testing
- Test releases
- Report bugs
- Verify fixes

### Community
- Help users on forums
- Create videos
- Spread the word

**Get Started:**
1. Fork the repository
2. Create a branch
3. Make changes
4. Test thoroughly
5. Submit PR

---

## 📞 Support

### Documentation
- [User Guide](DOCUMENTATION.md)
- [Build Instructions](BUILD.md)
- [FAQ](https://docs.omnios.ai/faq)

### Community
- [Forum](https://forum.omnios.ai)
- [Discord](https://discord.gg/omnios)
- [Reddit](https://reddit.com/r/OmniOS)
- [Matrix](https://matrix.to/#/#omnios:matrix.org)

### Issue Tracking
- [Bug Reports](https://github.com/omnios/omni-os/issues)
- [Feature Requests](https://github.com/omnios/omni-os/discussions)

### Commercial Support
Contact: support@omnios.ai

---

## 🔐 Security

### Reporting Vulnerabilities
Email: security@omnios.ai

**Please include:**
- Description of vulnerability
- Steps to reproduce
- Potential impact
- Suggested fix (if any)

We aim to respond within 48 hours.

### Security Features
- No telemetry
- Regular security updates
- AppArmor profiles
- Firewall (UFW) included
- Encrypted installation option

---

## 📄 License

Omni OS is licensed under the **GNU General Public License v3.0**.

```
Copyright © 2024 Omni OS Project

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.
```

### Component Licenses
- **Debian**: GPL
- **KDE Plasma**: GPL
- **Tauri**: Apache 2.0 / MIT
- **Inter Font**: SIL Open Font License
- **JetBrains Mono**: OFL

See individual component licenses for details.

---

## 🙏 Acknowledgments

Omni OS builds upon amazing open-source projects:

- [Debian](https://debian.org) - Base system
- [KDE](https://kde.org) - Desktop environment
- [Tauri](https://tauri.app) - AI Assistant framework
- [Live-Build](https://salsa.debian.org/live-team/live-build) - ISO creation
- And hundreds of other contributors

Thank you all!

---

## 📊 Statistics

- **Lines of Code**: ~15,000
- **Packages**: ~1,200
- **ISO Size**: ~3.5 GB
- **Installed Size**: ~12 GB
- **Boot Time**: ~15 seconds (SSD)
- **RAM Usage**: ~800 MB idle

---

## 🗺️ Roadmap

### Version 1.0 (Current)
- ✅ Core system
- ✅ AI Assistant
- ✅ Desktop environment
- ✅ Essential applications

### Version 1.1 (Planned)
- [ ] OTA updates
- [ ] Improved Wayland support
- [ ] Mobile companion app
- [ ] Cloud sync integration

### Version 2.0 (Future)
- [ ] Custom desktop environment
- [ ] Proprietary driver support
- [ ] ARM architecture support
- [ ] Server edition

---

## 📬 Stay Updated

- **Newsletter**: Subscribe at [omnios.ai/newsletter](https://omnios.ai/newsletter)
- **Twitter**: [@OmniOSProject](https://twitter.com/OmniOSProject)
- **Mastodon**: [@omnios@fosstodon.org](https://fosstodon.org/@omnios)

---

<div align="center">

**Made with ❤️ by the Omni OS Team**

[Download](https://omnios.ai/download) • [Donate](https://omnios.ai/donate) • [Blog](https://omnios.ai/blog)

</div>
