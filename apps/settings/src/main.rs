// Omni OS — Omni Settings
// macOS-style system settings. Rust backend ports the Arch-Config
// (Monochrome Settings) backends to Tauri commands:
//   Network  → NetworkManager (nmcli) + BlueZ (bluetoothctl)
//   Ethernet → nmcli or /sys/class/net directly
//   VPN      → nmcli profiles (wireguard/openvpn) + Mullvad app status
//   Starter  → XDG autostart entries in ~/.config/autostart
// Anything absent renders an honest note in the UI, never a fake control.
// Everything runs as the logged-in user; NM changes go through polkit.

#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use serde::Serialize;
use serde_json::{json, Value};
use std::path::PathBuf;
use std::process::Command;
use std::time::Duration;

// ── small helpers ─────────────────────────────────────────────────────────────

/// Run a command, return stdout trimmed; None on any failure. Never panics.
fn sh(argv: &[&str], timeout: Duration) -> Option<String> {
    // std::process::Command has no timeout; rely on the tools' own flags and
    // keep it best-effort like the original Python implementation.
    let _ = timeout;
    let out = Command::new(argv[0]).args(&argv[1..]).output().ok()?;
    if !out.status.success() {
        return None;
    }
    Some(String::from_utf8_lossy(&out.stdout).trim().to_string())
}

fn sh_ok(argv: &[&str], timeout: Duration) -> bool {
    sh(argv, timeout).is_some()
}

fn have(cmd: &str) -> bool {
    Command::new("which").arg(cmd).output().ok()
        .map(|o| o.status.success())
        .unwrap_or(false)
}

/// Split nmcli -t tabular output on unescaped colons.
fn split_t(line: &str) -> Vec<String> {
    let mut parts = Vec::new();
    let mut cur = String::new();
    let mut esc = false;
    for c in line.chars() {
        if esc {
            if c == ':' { cur.push(':'); } else { cur.push('\\'); cur.push(c); }
            esc = false;
        } else if c == '\\' {
            esc = true;
        } else if c == ':' {
            parts.push(std::mem::take(&mut cur));
        } else {
            cur.push(c);
        }
    }
    parts.push(cur);
    parts
}

fn home() -> PathBuf {
    dirs::home_dir().unwrap_or_else(|| PathBuf::from("/"))
}

// ── user info ─────────────────────────────────────────────────────────────────

#[derive(Serialize)]
struct UserInfo {
    name: String,
    host: String,
    avatar: Option<String>,
}

#[tauri::command]
fn get_user_info() -> UserInfo {
    let name = std::env::var("USER").ok()
        .or_else(|| sh_simple("whoami"))
        .unwrap_or_else(|| "user".into());
    let host = sh_simple("hostname").unwrap_or_else(|| "localhost".into());
    let face = home().join(".face");
    let avatar = face.is_file().then(|| face.to_string_lossy().into_owned());
    UserInfo { name, host, avatar }
}

fn sh_simple(cmd: &str) -> Option<String> {
    Command::new(cmd).output().ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
}

// ── Network ───────────────────────────────────────────────────────────────────

fn nmcli(argv: &[&str], timeout: Duration) -> Option<String> {
    let mut full = vec!["-t"];
    full.extend_from_slice(argv);
    sh(&full, timeout)
}

fn nm_devices() -> Vec<Value> {
    let out = match nmcli(&["-f", "DEVICE,TYPE,STATE,CONNECTION", "dev", "status"], Duration::from_secs(8)) {
        Some(o) => o,
        None => return vec![],
    };
    out.lines()
        .map(|line| {
            let mut p = split_t(line);
            while p.len() < 4 { p.push(String::new()); }
            json!({
                "device": p[0], "type": p[1],
                "state": p[2],  "connection": p[3],
            })
        })
        .collect()
}

fn wifi_iface() -> Option<String> {
    nm_devices().into_iter()
        .find(|d| d["type"] == "wifi" && d["device"] != "--")
        .map(|d| d["device"].as_str().unwrap().to_string())
}

fn eth_info() -> Vec<Value> {
    let devs = nm_devices();
    let sys = home(); // placeholder to keep imports minimal
    let _ = sys;
    let mut infos = Vec::new();
    let candidates = match std::fs::read_dir("/sys/class/net") {
        Ok(rd) => rd
            .filter_map(|e| e.ok())
            .map(|e| e.file_name().to_string_lossy().into_owned())
            .filter(|n| n != "lo")
            .collect::<Vec<_>>(),
        Err(_) => vec![],
    };
    let mut candidates = candidates;
    candidates.sort();
    for iface in candidates {
        let iftype = std::fs::read_to_string(format!("/sys/class/net/{iface}/type"))
            .map(|s| s.trim().to_string())
            .unwrap_or_default();
        if iftype != "1" {
            continue; // not ethernet (skips wifi/wlan, wwans, bridges)
        }
        let d = devs.iter().find(|d| d["device"] == json!(iface));
        let (tone, word) = match d.map(|d| d["state"].as_str().unwrap_or("")) {
            Some("connected") => ("ok", "Connected".to_string()),
            Some(s) if ["connecting", "disconnecting", "deactivating"].contains(&s) => {
                ("mid", format!("{}{}", s[..1].to_uppercase(), &s[1..]))
            }
            Some("unavailable") => ("dim", "Unplugged".to_string()),
            Some("unmanaged") | Some("disconnected") => ("dim", "Off".to_string()),
            _ => {
                let op = std::fs::read_to_string(format!("/sys/class/net/{iface}/operstate"))
                    .map(|s| s.trim().to_string())
                    .unwrap_or_default();
                match op.as_str() {
                    "up" => ("ok", "Connected".to_string()),
                    "dormant" | "unknown" => ("mid", "Limited".to_string()),
                    _ => ("dim", "Off".to_string()),
                }
            }
        };
        let ip = sh(&["ip", "-o", "-4", "addr", "show", &iface], Duration::from_secs(4))
            .and_then(|out| {
                out.split_whitespace()
                    .skip_while(|w| *w != "inet")
                    .nth(1)
                    .map(|s| s.to_string())
            })
            .unwrap_or_else(|| "—".into());
        infos.push(json!({"iface": iface, "word": word, "tone": tone, "ip": ip}));
    }
    infos
}

#[derive(Serialize)]
struct NetStatus {
    nm: bool,
    ethernet: Vec<Value>,
    wifi_iface: Option<String>,
    wifi_radio: Option<bool>,
    active_ssid: Option<String>,
    bt_available: bool,
    bt: Option<Value>,
}

#[tauri::command]
fn net_status() -> NetStatus {
    let nm = have("nmcli");
    let iface = if nm { wifi_iface() } else { None };
    let radio = if nm {
        nmcli(&["radio", "wifi"], Duration::from_secs(4))
            .map(|o| o.trim() == "enabled")
    } else { None };
    let active = iface.as_deref().and_then(|i| {
        nm_devices().into_iter().find(|d| d["device"] == json!(i) && d["state"] == "connected")
            .map(|d| d["connection"].as_str().unwrap_or("").to_string())
    });
    let bt_available = have("bluetoothctl");
    let bt = if bt_available { bt_controller() } else { None };
    NetStatus {
        nm,
        ethernet: if nm { eth_info() } else { vec![] },
        wifi_iface: iface,
        wifi_radio: radio,
        active_ssid: active,
        bt_available,
        bt,
    }
}

#[tauri::command]
fn wifi_known() -> Vec<Value> {
    let out = match nmcli(&["-f", "NAME,UUID,TYPE", "con", "show"], Duration::from_secs(8)) {
        Some(o) => o,
        None => return vec![],
    };
    let mut rows: Vec<Value> = out
        .lines()
        .filter_map(|line| {
            let p = split_t(line);
            if p.len() >= 3 && (p[2] == "802-11-wireless" || p[2] == "wifi") {
                Some(json!({"name": p[0], "uuid": p[1]}))
            } else { None }
        })
        .collect();
    rows.sort_by_key(|r| r["name"].as_str().unwrap_or("").to_lowercase());
    rows
}

#[tauri::command]
fn wifi_scan() -> Vec<Value> {
    let iface = match wifi_iface() { Some(i) => i, None => return vec![] };
    let out = match nmcli(
        &["-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list",
          "ifname", &iface, "--rescan", "yes"],
        Duration::from_secs(25),
    ) {
        Some(o) => o,
        None => return vec![],
    };
    let mut seen: std::collections::HashMap<String, (bool, i64, String)> =
        std::collections::HashMap::new();
    for line in out.lines() {
        let p = split_t(line);
        if p.len() < 4 || p[1].is_empty() { continue; }
        let sig: i64 = p[2].parse().unwrap_or(0);
        let in_use = p[0] == "*";
        let e = seen.entry(p[1].clone()).or_insert((in_use, sig, p[3].clone()));
        if sig > e.1 { *e = (in_use, sig, p[3].clone()); }
    }
    let mut rows: Vec<Value> = seen
        .into_iter()
        .map(|(ssid, (in_use, sig, sec))| {
            json!({"ssid": ssid, "signal": sig, "security": sec, "in_use": in_use})
        })
        .collect();
    rows.sort_by_key(|r| -r["signal"].as_i64().unwrap_or(0));
    rows
}

#[tauri::command]
fn wifi_set_radio(on: bool) -> bool {
    sh_ok(&["nmcli", "radio", "wifi", if on { "on" } else { "off" }], Duration::from_secs(8))
}

#[tauri::command]
fn wifi_connect_ssid(ssid: String, password: Option<String>) -> bool {
    let iface = match wifi_iface() { Some(i) => i, None => return false };
    let mut argv = vec!["nmcli", "dev", "wifi", "connect", &ssid, "ifname", &iface];
    let pw;
    if let Some(p) = &password {
        pw = p.clone();
        argv.push("password");
        argv.push(&pw);
    }
    sh_ok(&argv, Duration::from_secs(30))
}

#[tauri::command]
fn wifi_connect_uuid(uuid: String) -> bool {
    sh_ok(&["nmcli", "-w", "15", "con", "up", "uuid", &uuid], Duration::from_secs(25))
}

// ── Bluetooth ─────────────────────────────────────────────────────────────────

fn bt_controller() -> Option<Value> {
    let out = sh(&["bluetoothctl", "show"], Duration::from_secs(6))?;
    if !out.contains("Controller") {
        return None;
    }
    let mut name = String::new();
    let mut powered = false;
    for line in out.lines() {
        let s = line.trim();
        if let Some(v) = s.strip_prefix("Name:") { name = v.trim().to_string(); }
        if let Some(v) = s.strip_prefix("Powered:") { powered = v.trim() == "yes"; }
    }
    Some(json!({"name": if name.is_empty() { "Bluetooth".to_string() } else { name }, "powered": powered}))
}

#[tauri::command]
fn bt_set_power(on: bool) -> bool {
    sh_ok(&["bluetoothctl", "power", if on { "on" } else { "off" }], Duration::from_secs(8))
}

fn bt_device_list(cmd: &[&str]) -> Vec<Value> {
    let out = match sh(cmd, Duration::from_secs(6)) { Some(o) => o, None => return vec![] };
    out.lines()
        .filter_map(|line| {
            let s = line.trim();
            let rest = s.strip_prefix("Device ")?;
            let mut it = rest.splitn(2, ' ');
            let mac = it.next()?;
            let name = it.next().unwrap_or("").trim().to_string();
            Some(json!({"mac": mac, "name": name}))
        })
        .collect()
}

#[tauri::command]
fn bt_devices() -> Value {
    let paired = bt_device_list(&["bluetoothctl", "paired-devices"]);
    let known = bt_device_list(&["bluetoothctl", "devices"]);
    let paired_macs: std::collections::HashSet<String> = paired
        .iter()
        .filter_map(|d| d["mac"].as_str().map(|s| s.to_string()))
        .collect();
    let nearby: Vec<&Value> = known
        .iter()
        .filter(|d| !paired_macs.contains(d["mac"].as_str().unwrap_or("")))
        .collect();
    let states: std::collections::HashMap<String, bool> = paired
        .iter()
        .filter_map(|d| {
            let mac = d["mac"].as_str()?.to_string();
            let connected = sh(&["bluetoothctl", "info", &mac], Duration::from_secs(6))
                .map(|o| o.lines().any(|l| l.trim() == "Connected: yes"))
                .unwrap_or(false);
            Some((mac, connected))
        })
        .collect();
    json!({"paired": paired, "nearby": nearby, "states": states})
}

#[tauri::command]
fn bt_scan(seconds: u64) -> bool {
    sh_ok(
        &["timeout", &seconds.to_string(), "bluetoothctl", "scan", "on"],
        Duration::from_secs(seconds + 5),
    )
}

#[tauri::command]
fn bt_connect(mac: String) -> bool {
    sh(&["bluetoothctl", "connect", &mac], Duration::from_secs(25))
        .map(|o| o.contains("Connection successful"))
        .unwrap_or(false)
}

#[tauri::command]
fn bt_disconnect(mac: String) -> bool {
    sh_ok(&["bluetoothctl", "disconnect", &mac], Duration::from_secs(12))
}

// ── VPN ───────────────────────────────────────────────────────────────────────

#[tauri::command]
fn vpn_list() -> Vec<Value> {
    let out = match nmcli(&["-f", "NAME,UUID,TYPE", "con", "show"], Duration::from_secs(8)) {
        Some(o) => o,
        None => return vec![],
    };
    let active: std::collections::HashSet<String> = nmcli(
        &["-f", "UUID", "con", "show", "--active"], Duration::from_secs(8),
    )
    .map(|o| o.lines().map(|l| l.to_string()).collect())
    .unwrap_or_default();
    let mut rows: Vec<Value> = out
        .lines()
        .filter_map(|line| {
            let p = split_t(line);
            if p.len() >= 3 && !p[1].is_empty() && (p[2] == "vpn" || p[2] == "wireguard") {
                Some(json!({
                    "name": p[0], "uuid": p[1], "kind": p[2],
                    "active": active.contains(&p[1]),
                }))
            } else { None }
        })
        .collect();
    rows.sort_by_key(|r| (!r["active"].as_bool().unwrap_or(false), r["name"].as_str().unwrap_or("").to_lowercase()));
    rows
}

#[tauri::command]
fn vpn_connect(uuid: String) -> bool {
    sh_ok(&["nmcli", "-w", "15", "con", "up", "uuid", &uuid], Duration::from_secs(25))
}

#[tauri::command]
fn vpn_disconnect(uuid: String) -> bool {
    sh_ok(&["nmcli", "con", "down", "uuid", &uuid], Duration::from_secs(20))
}

#[tauri::command]
fn vpn_delete(uuid: String) -> bool {
    sh_ok(&["nmcli", "con", "delete", "uuid", &uuid], Duration::from_secs(12))
}

#[tauri::command]
fn vpn_import(path: String) -> bool {
    let kind = if path.ends_with(".conf") { "wireguard" } else { "openvpn" };
    sh_ok(&["nmcli", "con", "import", "type", kind, "file", &path], Duration::from_secs(20))
}

#[tauri::command]
fn mullvad_status() -> Option<String> {
    if !have("mullvad") { return None; }
    sh(&["mullvad", "status"], Duration::from_secs(6))
        .and_then(|o| o.lines().next().map(|l| l.trim().to_string()))
}

// ── Starter (XDG autostart login items) ───────────────────────────────────────

fn autostart_dir() -> PathBuf {
    home().join(".config/autostart")
}

fn parse_desktop(path: &std::path::Path) -> Option<Value> {
    let text = std::fs::read_to_string(path).ok()?;
    let mut name = String::new();
    let mut exec = String::new();
    let mut hidden = false;
    let mut enabled = true;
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
            match k.trim() {
                "Name" if name.is_empty() => name = v.trim().to_string(),
                "Exec" if exec.is_empty() => exec = v.trim().to_string(),
                "Hidden" => hidden = v.trim() == "true",
                "X-GNOME-Autostart-enabled" => enabled = v.trim() != "false",
                _ => {}
            }
        }
    }
    if exec.is_empty() { return None; }
    let display = if name.is_empty() {
        path.file_stem()?.to_string_lossy().into_owned()
    } else {
        name
    };
    Some(json!({
        "name": display,
        "exec": exec,
        "file": path.to_string_lossy(),
        "enabled": !hidden && enabled,
    }))
}

#[tauri::command]
fn startup_list() -> Vec<Value> {
    let dir = autostart_dir();
    let mut rows: Vec<Value> = Vec::new();
    if let Ok(rd) = std::fs::read_dir(&dir) {
        for e in rd.filter_map(|e| e.ok()) {
            let p = e.path();
            if p.extension().map(|x| x == "desktop").unwrap_or(false) {
                if let Some(v) = parse_desktop(&p) {
                    rows.push(v);
                }
            }
        }
    }
    rows.sort_by_key(|r| r["name"].as_str().unwrap_or("").to_lowercase());
    rows
}

fn write_desktop(name: &str, exec: &str, enabled: bool) -> std::io::Result<PathBuf> {
    let dir = autostart_dir();
    std::fs::create_dir_all(&dir)?;
    let slug: String = name
        .chars()
        .map(|c| if c.is_ascii_alphanumeric() { c.to_ascii_lowercase() } else { '-' })
        .collect::<String>()
        .trim_matches('-')
        .to_string();
    let path = dir.join(format!("omni-starter-{slug}.desktop"));
    std::fs::write(
        &path,
        format!(
            "[Desktop Entry]\nType=Application\nName={name}\nExec={exec}\nHidden={}\nX-GNOME-Autostart-enabled={}\nTerminal=false\n",
            if enabled { "false" } else { "true" },
            if enabled { "true" } else { "false" },
        ),
    )?;
    Ok(path)
}

#[tauri::command]
fn startup_toggle(file: String, enabled: bool) -> bool {
    let path = PathBuf::from(&file);
    if !path.starts_with(autostart_dir()) {
        return false; // only touch our own autostart dir
    }
    let text = match std::fs::read_to_string(&path) { Ok(t) => t, Err(_) => return false };
    let mut out = String::new();
    let mut seen_hidden = false;
    let mut seen_enabled = false;
    for line in text.lines() {
        if line.starts_with("Hidden=") {
            out.push_str(&format!("Hidden={}\n", if enabled { "false" } else { "true" }));
            seen_hidden = true;
        } else if line.starts_with("X-GNOME-Autostart-enabled=") {
            out.push_str(&format!("X-GNOME-Autostart-enabled={}\n", if enabled { "true" } else { "false" }));
            seen_enabled = true;
        } else {
            out.push_str(line);
            out.push('\n');
        }
    }
    if !seen_hidden {
        out.push_str(&format!("Hidden={}\n", if enabled { "false" } else { "true" }));
    }
    if !seen_enabled {
        out.push_str(&format!("X-GNOME-Autostart-enabled={}\n", if enabled { "true" } else { "false" }));
    }
    std::fs::write(&path, out).is_ok()
}

#[tauri::command]
fn startup_add(name: String, exec: String) -> bool {
    write_desktop(&name, &exec, true).is_ok()
}

#[tauri::command]
fn startup_remove(file: String) -> bool {
    let path = PathBuf::from(&file);
    if !path.starts_with(autostart_dir()) {
        return false;
    }
    std::fs::remove_file(&path).is_ok()
}

// ── misc actions ──────────────────────────────────────────────────────────────

/// Open a Plasma System Settings module (kcmshell5) for placeholder pages.
#[tauri::command]
fn open_kcm(module: String) -> bool {
    Command::new("kcmshell5")
        .arg(&module)
        .spawn()
        .map(|_| true)
        .unwrap_or(false)
}

/// Open a URL or path with xdg-open.
#[tauri::command]
fn open_path(target: String) -> bool {
    Command::new("xdg-open")
        .arg(&target)
        .spawn()
        .map(|_| true)
        .unwrap_or(false)
}

// ── main ──────────────────────────────────────────────────────────────────────

fn main() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![
            get_user_info,
            net_status,
            wifi_known,
            wifi_scan,
            wifi_set_radio,
            wifi_connect_ssid,
            wifi_connect_uuid,
            bt_devices,
            bt_set_power,
            bt_scan,
            bt_connect,
            bt_disconnect,
            vpn_list,
            vpn_connect,
            vpn_disconnect,
            vpn_delete,
            vpn_import,
            mullvad_status,
            startup_list,
            startup_toggle,
            startup_add,
            startup_remove,
            open_kcm,
            open_path,
        ])
        .run(tauri::generate_context!())
        .expect("error running omni-settings");
}
