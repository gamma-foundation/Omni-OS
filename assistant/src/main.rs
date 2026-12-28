// Omni OS — AI Assistant
// Transparent floating window, global hotkey, system tray

#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod ai;
mod config;
mod context;
mod tools;

use std::sync::Mutex;
use tauri::{
    AppHandle, Emitter, Manager, State,
    menu::{Menu, MenuItem},
    tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent},
};
use tauri_plugin_global_shortcut::{Code, GlobalShortcutExt, Modifiers, Shortcut};
use serde::{Deserialize, Serialize};
use anyhow::Result;

// ── Shared state ──────────────────────────────────────────────────────────────

pub struct AssistantState {
    pub config:       Mutex<config::Config>,
    pub conversation: Mutex<Vec<ai::Message>>,
    pub visible:      Mutex<bool>,
}

// ── IPC command types ─────────────────────────────────────────────────────────

#[derive(Deserialize)]
struct SendMessagePayload {
    content: String,
}

#[derive(Serialize, Clone)]
struct StreamChunk {
    delta:  String,
    done:   bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    tool:   Option<tools::ToolResult>,
}

// ── Tauri commands ────────────────────────────────────────────────────────────

/// Send a user message; streams AI response tokens back via event
#[tauri::command]
async fn send_message(
    payload:  SendMessagePayload,
    state:    State<'_, AssistantState>,
    app:      AppHandle,
) -> Result<(), String> {
    let config = state.config.lock().unwrap().clone();

    // Gather context (active window, clipboard if opted in)
    let ctx = context::gather(&config).await;

    // Append user turn
    {
        let mut conv = state.conversation.lock().unwrap();
        conv.push(ai::Message::user(payload.content, ctx));
    }

    let messages = state.conversation.lock().unwrap().clone();

    // Stream response
    let app_clone = app.clone();
    let mut response_text = String::new();

    match ai::stream_completion(&config, messages, move |chunk| {
        response_text.push_str(&chunk.delta);
        let _ = app_clone.emit("ai-stream", &chunk);
    })
    .await
    {
        Ok(full_response) => {
            // Append assistant turn to history
            state.conversation.lock().unwrap().push(
                ai::Message::assistant(full_response)
            );
        }
        Err(e) => {
            let _ = app.emit("ai-error", e.to_string());
            return Err(e.to_string());
        }
    }

    Ok(())
}

/// Clear conversation history
#[tauri::command]
fn clear_conversation(state: State<'_, AssistantState>) {
    state.conversation.lock().unwrap().clear();
}

/// Get current config
#[tauri::command]
fn get_config(state: State<'_, AssistantState>) -> config::Config {
    state.config.lock().unwrap().clone()
}

/// Save updated config
#[tauri::command]
fn save_config(
    new_config: config::Config,
    state: State<'_, AssistantState>,
) -> Result<(), String> {
    config::save(&new_config).map_err(|e| e.to_string())?;
    *state.config.lock().unwrap() = new_config;
    Ok(())
}

/// Run a shell tool (called by AI via tool-use)
#[tauri::command]
async fn run_tool(
    name:  String,
    input: serde_json::Value,
) -> Result<tools::ToolResult, String> {
    tools::run(&name, input).await.map_err(|e| e.to_string())
}

/// Take a screenshot and return base64 PNG
#[tauri::command]
async fn take_screenshot() -> Result<String, String> {
    tools::screenshot().await.map_err(|e| e.to_string())
}

// ── Window helpers ────────────────────────────────────────────────────────────

fn toggle_window(app: &AppHandle) {
    let window = app.get_webview_window("assistant").unwrap();

    if window.is_visible().unwrap_or(false) {
        let _ = window.hide();
    } else {
        position_window(app);
        let _ = window.show();
        let _ = window.set_focus();
    }
}

fn position_window(app: &AppHandle) {
    let window = app.get_webview_window("assistant").unwrap();

    if let Some(monitor) = window.current_monitor().ok().flatten()
        .or_else(|| window.primary_monitor().ok().flatten())
    {
        let screen_size = monitor.size();
        let screen_pos  = monitor.position();
        let win_size    = window.outer_size().unwrap_or_default();

        // Right side, vertically centered — like Cluely
        let margin = 20_i32;
        let x = screen_pos.x + screen_size.width  as i32 - win_size.width  as i32 - margin;
        let y = screen_pos.y + (screen_size.height as i32 - win_size.height as i32) / 2;

        let _ = window.set_position(tauri::PhysicalPosition::new(x, y));
    }
}

// ── Main ──────────────────────────────────────────────────────────────────────

fn main() {
    tracing_subscriber::fmt::init();

    let config = config::load().unwrap_or_default();

    tauri::Builder::default()
        .plugin(tauri_plugin_global_shortcut::Builder::new().build())
        .plugin(tauri_plugin_clipboard_manager::init())
        .plugin(tauri_plugin_shell::init())
        .plugin(tauri_plugin_fs::init())
        .plugin(tauri_plugin_http::init())
        .plugin(tauri_plugin_notification::init())
        .plugin(tauri_plugin_autostart::init(
            tauri_plugin_autostart::MacosLauncher::LaunchAgent,
            Some(vec![]),
        ))
        .manage(AssistantState {
            config:       Mutex::new(config),
            conversation: Mutex::new(Vec::new()),
            visible:      Mutex::new(false),
        })
        .invoke_handler(tauri::generate_handler![
            send_message,
            clear_conversation,
            get_config,
            save_config,
            run_tool,
            take_screenshot,
        ])
        .setup(|app| {
            // ── Global hotkey: Meta+. to toggle ──
            let handle = app.handle().clone();
            app.global_shortcut()
                .on_shortcut(
                    Shortcut::new(Some(Modifiers::SUPER), Code::Period),
                    move |_app, _shortcut, _event| {
                        toggle_window(&handle);
                    },
                )?;

            // ── System tray ──
            let quit  = MenuItem::with_id(app, "quit",   "Quit Omni",     true, None::<&str>)?;
            let toggle = MenuItem::with_id(app, "toggle", "Show / Hide",   true, None::<&str>)?;
            let settings = MenuItem::with_id(app, "settings", "Settings…", true, None::<&str>)?;

            let menu = Menu::with_items(app, &[&toggle, &settings, &quit])?;

            let _tray = TrayIconBuilder::new()
                .icon(app.default_window_icon().unwrap().clone())
                .tooltip("Omni Assistant  (Meta+.)")
                .menu(&menu)
                .on_menu_event({
                    let app = app.handle().clone();
                    move |_tray, event| match event.id.as_ref() {
                        "toggle"   => toggle_window(&app),
                        "settings" => {
                            if let Some(w) = app.get_webview_window("assistant") {
                                let _ = w.emit("open-settings", ());
                            }
                        }
                        "quit" => app.exit(0),
                        _ => {}
                    }
                })
                .on_tray_icon_event({
                    let app = app.handle().clone();
                    move |_tray, event| {
                        if let TrayIconEvent::Click {
                            button:       MouseButton::Left,
                            button_state: MouseButtonState::Up,
                            ..
                        } = event
                        {
                            toggle_window(&app);
                        }
                    }
                })
                .build(app)?;

            // Start hidden
            if let Some(w) = app.get_webview_window("assistant") {
                let _ = w.hide();
            }

            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error running omni-assistant");
}
