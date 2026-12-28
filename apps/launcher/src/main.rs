// Omni OS — Omni Launcher
// Spotlight-style launcher: apps + files + quick actions in one keystroke.
// Ports the Arch-Config two-pane launcher idea to a Tauri window:
//   • apps   → .desktop index over system/local/flatpak dirs, grouped view
//   • files  → home folders (Documents/Downloads/…) substring search
//   • actions→ lock, settings, wallpaper, Flathub search fallback
// Global hotkey Meta+Space toggles the window; it hides on blur / Escape.

#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use serde_json::{json, Value};
use std::path::PathBuf;
use std::process::Command;
use tauri::{AppHandle, Manager};
use tauri_plugin_global_shortcut::{Code, GlobalShortcutExt, Modifiers, Shortcut};

// ── helpers ───────────────────────────────────────────────────────────────────

fn home() -> PathBuf {
    dirs::home_dir().unwrap_or_else(|| PathBuf::from("/"))
}

fn app_dirs() -> Vec<PathBuf> {
    vec![
        home().join(".local/share/applications"),
        PathBuf::from("/usr/share/applications"),
        PathBuf::from("/var/lib/flatpak/exports/share/applications"),
        home().join(".local/share/flatpak/exports/share/applications"),
    ]
}

/// Parse a .desktop file into (name, exec, icon, terminal, categories, comment).
fn parse_desktop(path: &std::path::Path) -> Option<Value> {
    let text = std::fs::read_to_string(path).ok()?;
    let mut name = String::new();
    let mut exec = String::new();
    let mut icon = String::new();
    let mut terminal = false;
    let mut categories = String::new();
    let mut comment = String::new();
    let mut in_entry = false;
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            if in_entry { break; }
            in_entry = line == "[Desktop Entry]";
            continue;
        }
        if !in_entry { continue; }
        if let Some((k, v)) = line.split_once('=') {
            let v = v.trim();
            match k.trim() {
                "Name" if name.is_empty() => name = v.to_string(),
                "Exec" if exec.is_empty() => exec = v.to_string(),
                "Icon" if icon.is_empty() => icon = v.to_string(),
                "Comment" if comment.is_empty() => comment = v.to_string(),
                "Categories" if categories.is_empty() => categories = v.to_string(),
                "Terminal" => terminal = v.eq_ignore_ascii_case("true"),
                "NoDisplay" | "Hidden" if v.eq_ignore_ascii_case("true") => return None,
                _ => {}
            }
        }
    }
    if name.is_empty() || exec.is_empty() {
        return None;
    }
    Some(json!({
        "name": name,
        "exec": exec,
        "icon": icon,
        "terminal": terminal,
        "categories": categories,
        "comment": comment,
        "path": path.to_string_lossy(),
    }))
}

fn app_index() -> Vec<Value> {
    let mut seen = std::collections::HashSet::new();
    let mut apps = Vec::new();
    for dir in app_dirs() {
        if let Ok(rd) = std::fs::read_dir(&dir) {
            let mut files: Vec<_> = rd.filter_map(|e| e.ok()).map(|e| e.path()).collect();
            files.sort();
            for f in files {
                if f.extension().map(|x| x == "desktop").unwrap_or(false) {
                    let base = f.file_name().unwrap().to_string_lossy().into_owned();
                    if !seen.insert(base) {
                        continue; // first dir wins (user overrides system)
                    }
                    if let Some(v) = parse_desktop(&f) {
                        apps.push(v);
                    }
                }
            }
        }
    }
    apps
}

/// Spawn fully detached (own session, survives launcher exit).
fn spawn_detached(cmd: &str) -> bool {
    use std::os::unix::process::CommandExt;
    Command::new("/bin/sh")
        .arg("-c")
        .arg(cmd)
        .process_group(0)
        .stdin(std::process::Stdio::null())
        .spawn()
        .is_ok()
}

/// Strip Desktop-Entry % field codes and flatpak @@ file-forwarding wrappers.
fn clean_exec(exec: &str) -> String {
    let mut out = String::new();
    let mut chars = exec.chars().peekable();
    while let Some(c) = chars.next() {
        if c == '%' {
            match chars.next() {
                Some('%') => out.push('%'),
                Some(f) if "fFuUdDnNickvm".contains(f) => {}
                Some(other) => { out.push('%'); out.push(other); }
                None => {}
            }
        } else {
            out.push(c);
        }
    }
    out.split_whitespace()
        .filter(|w| !w.starts_with("@@") && !w.starts_with('@'))
        .collect::<Vec<_>>()
        .join(" ")
}

const TERMINALS: &[&str] = &["konsole", "gnome-terminal", "xterm", "kitty", "alacritty", "ghostty"];

#[tauri::command]
fn launch(desktop_path: String) -> bool {
    let Some(app) = parse_desktop(std::path::Path::new(&desktop_path)) else {
        return false;
    };
    let mut cmd = clean_exec(app["exec"].as_str().unwrap());
    if cmd.is_empty() {
        return false;
    }
    // terminal apps get wrapped unless the exec already IS a terminal
    if app["terminal"].as_bool().unwrap_or(false) {
        let bin = cmd.split_whitespace().next().unwrap_or("");
        if !TERMINALS.contains(&bin) {
            cmd = format!("konsole -e sh -c 'exec {}'", cmd.replace('\'', "'\\''"));
        }
    }
    spawn_detached(&cmd)
}

#[tauri::command]
fn open_path(target: String) -> bool {
    spawn_detached(&format!("xdg-open {}", shell_quote(&target)))
}

fn shell_quote(s: &str) -> String {
    format!("'{}'", s.replace('\'', "'\\''"))
}

// ── search ────────────────────────────────────────────────────────────────────

#[tauri::command]
fn search(query: String) -> Value {
    let q = query.trim().to_lowercase();
    let mut results = json!({"apps": [], "files": [], "actions": []});

    if q.is_empty() {
        // default view: recently relevant = all apps, limited
        let apps: Vec<Value> = app_index().into_iter().take(8).collect();
        results["apps"] = json!(apps);
        return results;
    }

    // apps (name match, then comment/category match)
    let mut apps: Vec<Value> = app_index()
        .into_iter()
        .filter(|a| {
            let name = a["name"].as_str().unwrap_or("").to_lowercase();
            let comment = a["comment"].as_str().unwrap_or("").to_lowercase();
            let cats = a["categories"].as_str().unwrap_or("").to_lowercase();
            name.contains(&q) || comment.contains(&q) || cats.contains(&q)
        })
        .take(8)
        .collect();
    apps.sort_by_key(|a| !a["name"].as_str().unwrap_or("").to_lowercase().starts_with(&q));
    results["apps"] = json!(apps);

    // files in common user folders
    let mut files = Vec::new();
    for sub in ["Desktop", "Documents", "Downloads", "Music", "Pictures", "Videos"] {
        let dir = home().join(sub);
        if !dir.is_dir() { continue; }
        let out = Command::new("find")
            .arg(&dir)
            .arg("-maxdepth").arg("3")
            .arg("-iname").arg(format!("*{}*", q))
            .output();
        if let Ok(o) = out {
            if o.status.success() {
                for line in String::from_utf8_lossy(&o.stdout).lines().take(8) {
                    if files.len() >= 8 { break; }
                    let p = line.trim();
                    if !p.is_empty() {
                        files.push(json!({
                            "name": std::path::Path::new(p)
                                .file_name()
                                .map(|n| n.to_string_lossy().into_owned())
                                .unwrap_or_else(|| p.to_string()),
                            "path": p,
                        }));
                    }
                }
            }
        }
        if files.len() >= 8 { break; }
    }
    results["files"] = json!(files);

    // actions: always useful entries + Flathub fallback for unknown queries
    let actions = vec![
        json!({"name": "Open Omni Settings", "action": "settings"}),
        json!({"name": "Lock Screen",        "action": "lock"}),
        json!({"name": format!("Search Flathub for “{}”", q), "action": format!("flathub:{}", q)}),
    ];
    results["actions"] = json!(actions);

    results
}

#[tauri::command]
fn run_action(action: String) -> bool {
    match action.as_str() {
        "settings" => spawn_detached("omni-settings"),
        "lock" => spawn_detached("loginctl lock-session"),
        a if a.starts_with("flathub:") => {
            let q = shell_quote(&a["flathub:".len()..]);
            spawn_detached(&format!(
                "konsole -e bash -c 'flatpak search {}; echo; read -p \"Press Enter to close…\"'",
                q
            ))
        }
        _ => false,
    }
}

#[tauri::command]
fn flathub_install(app_id: String) -> bool {
    spawn_detached(&format!(
        "konsole -e bash -c 'pkexec flatpak install -y flathub {}; echo; read -p \"Press Enter to close…\"'",
        shell_quote(&app_id)
    ))
}

// ── window management ─────────────────────────────────────────────────────────

fn position_window(app: &AppHandle) {
    let Some(window) = app.get_webview_window("launcher") else { return };
    if let Some(monitor) = window.current_monitor().ok().flatten()
        .or_else(|| window.primary_monitor().ok().flatten())
    {
        let screen = monitor.size();
        let pos = monitor.position();
        let win = window.outer_size().unwrap_or_default();
        // Spotlight placement: top-centered
        let x = pos.x + (screen.width as i32 - win.width as i32) / 2;
        let y = pos.y + screen.height as i32 / 6;
        let _ = window.set_position(tauri::PhysicalPosition::new(x, y));
    }
}

fn toggle_window(app: &AppHandle) {
    let Some(window) = app.get_webview_window("launcher") else { return };
    if window.is_visible().unwrap_or(false) {
        let _ = window.hide();
    } else {
        position_window(app);
        let _ = window.show();
        let _ = window.set_focus();
    }
}

#[tauri::command]
fn hide_window(app: AppHandle) {
    if let Some(w) = app.get_webview_window("launcher") {
        let _ = w.hide();
    }
}

// ── main ──────────────────────────────────────────────────────────────────────

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_global_shortcut::Builder::new().build())
        .invoke_handler(tauri::generate_handler![
            search,
            launch,
            open_path,
            run_action,
            flathub_install,
            hide_window,
        ])
        .setup(|app| {
            // ── Global hotkey: Meta+Space (Spotlight-style) ──
            let handle = app.handle().clone();
            app.global_shortcut().on_shortcut(
                Shortcut::new(Some(Modifiers::SUPER), Code::Space),
                move |_app, _shortcut, _event| {
                    toggle_window(&handle);
                },
            )?;

            // hide when the window loses focus (click-away dismiss)
            let handle = app.handle().clone();
            let window = handle.get_webview_window("launcher").unwrap();
            window.on_window_event(move |event| {
                if let tauri::WindowEvent::Focused(false) = event {
                    if let Some(w) = handle.get_webview_window("launcher") {
                        let _ = w.hide();
                    }
                }
            });

            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error running omni-launcher");
}
