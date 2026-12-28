/*
 * Omni OS — Plasma Desktop Layout
 *
 * Produces a macOS-like layout:
 *   • Top: full-width menu bar  (global menu, spacer, tray, clock)
 *   • Bottom: floating centered dock  (pinned apps + task manager)
 */

// ─────────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────────

function addWidget(panel, name, config) {
    var w = panel.addWidget(name);
    if (config) {
        for (var k in config) {
            w.currentConfigGroup = [k];
            for (var key in config[k]) {
                w.writeConfig(key, config[k][key]);
            }
        }
    }
    return w;
}

// ─────────────────────────────────────────────────────────────────────────────
// 1. TOP MENU BAR
//    Full-width, 28px, opaque-dark, pinned to top edge
// ─────────────────────────────────────────────────────────────────────────────

var topPanel = new Panel("org.kde.panel");
topPanel.location  = "top";
topPanel.height    = 28;
topPanel.hiding    = "none";
topPanel.floating  = false;
topPanel.maximumLength = desktopWidget.width;
topPanel.minimumLength = desktopWidget.width;
topPanel.alignment = "left";

// Omni logo / launcher
addWidget(topPanel, "org.kde.plasma.kickoff", {
    General: {
        useCustomButtonImage: "true",
        customButtonImage:    "/usr/share/omni/icons/omni-logo-tray.svg",
        showAppsByName:       "true"
    }
});

// Global application menu (shows the active app's menu bar)
addWidget(topPanel, "org.kde.plasma.appmenu", {
    General: { compactView: "false" }
});

// Flexible spacer pushes right-side widgets to the right
addWidget(topPanel, "org.kde.plasma.panelspacer");

// System tray (wifi, bluetooth, volume, battery, notifications)
addWidget(topPanel, "org.kde.plasma.systemtray", {
    General: {
        iconSize:        "16",
        scaleIconsToFit: "true"
    }
});

// Digital clock — matches macOS menubar clock style
addWidget(topPanel, "org.kde.plasma.digitalclock", {
    Appearance: {
        showDate:          "false",
        showSeconds:       "false",
        use24hFormat:      "0",
        dateFormat:        "longDate",
        fontSize:          "13",
        fontWeight:        "400",
        fontStyleName:     "Regular",
        customFontFamily:  "Inter"
    }
});

// ─────────────────────────────────────────────────────────────────────────────
// 2. BOTTOM DOCK
//    Floating, centered, auto-hide on overlap, macOS Dock feel
// ─────────────────────────────────────────────────────────────────────────────

var dock = new Panel("org.kde.panel");
dock.location  = "bottom";
dock.height    = 72;
dock.hiding    = "dodgewindows";   // auto-hide when a window overlaps
dock.floating  = true;             // floating pill shape
dock.alignment = "center";
dock.maximumLength = 900;
dock.minimumLength = 200;

// Pinned application launchers — macOS Dock apps
var launchers = addWidget(dock, "org.kde.plasma.taskmanager", {
    General: {
        launchers:               [
            "applications:omni-files.desktop",
            "applications:omni-browser.desktop",
            "applications:omni-mail.desktop",
            "applications:omni-calendar.desktop",
            "applications:omni-music.desktop",
            "applications:omni-photos.desktop",
            "applications:omni-settings.desktop",
            "applications:omni-terminal.desktop",
            "applications:omni-office-writer.desktop",
            "applications:omni-office-calc.desktop",
            "applications:omni-assistant.desktop"
        ].join(","),
        showOnlyCurrentScreen:   "false",
        showOnlyCurrentDesktop:  "false",
        showOnlyCurrentActivity: "false",
        groupingStrategy:        "1",      // group by app
        sortingStrategy:         "1",      // manual (pinned order)
        iconSize:                "48",
        taskSpacing:             "4"
    }
});

// Separator between pinned + running apps
addWidget(dock, "org.kde.plasma.panelspacer");

// Trash / bin at far right of dock (macOS style)
addWidget(dock, "org.kde.plasma.trash");

// ─────────────────────────────────────────────────────────────────────────────
// 3. DESKTOP WALLPAPER + WIDGETS
// ─────────────────────────────────────────────────────────────────────────────

var desktop = desktopWidget;
desktop.wallpaperPlugin = "org.kde.image";
desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
desktop.writeConfig("Image", "file:///usr/share/omni/wallpapers/default.jpg");
desktop.writeConfig("FillMode", "2");   // PreserveAspectCrop

// No desktop icons by default (macOS clean desktop)
desktop.currentConfigGroup = ["General"];
desktop.writeConfig("showToolbox", "false");
