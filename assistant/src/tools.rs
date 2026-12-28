// Omni OS Assistant — System tools
// Shell, files, clipboard, screenshot, active window

use serde::{Deserialize, Serialize};
use anyhow::{anyhow, Result};
use base64::{Engine as _, engine::general_purpose::STANDARD as B64};
use std::process::Command;

// ── Tool result ───────────────────────────────────────────────────────────────

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolResult {
    pub name:    String,
    pub output:  String,
    pub error:   bool,
}

impl ToolResult {
    fn ok(name: impl Into<String>, output: impl Into<String>) -> Self {
        Self { name: name.into(), output: output.into(), error: false }
    }
    fn err(name: impl Into<String>, msg: impl Into<String>) -> Self {
        Self { name: name.into(), output: msg.into(), error: true }
    }
}

// ── Tool definitions (passed to AI providers) ─────────────────────────────────

pub static TOOL_DEFINITIONS: &[serde_json::Value] = &[];

// We define them at runtime to avoid const-eval complexity, but the AI
// receives them via the system prompt's capability list.
pub fn tool_schemas() -> serde_json::Value {
    serde_json::json!([
        {
            "name": "run_command",
            "description": "Run a shell command on the user's system and return stdout/stderr. Use for file ops, installs, git, etc.",
            "input_schema": {
                "type": "object",
                "properties": {
                    "command": { "type": "string", "description": "Shell command to run" },
                    "cwd":     { "type": "string", "description": "Working directory (optional)" }
                },
                "required": ["command"]
            }
        },
        {
            "name": "read_file",
            "description": "Read a file and return its contents.",
            "input_schema": {
                "type": "object",
                "properties": {
                    "path": { "type": "string" }
                },
                "required": ["path"]
            }
        },
        {
            "name": "write_file",
            "description": "Write content to a file. Creates parent dirs if needed.",
            "input_schema": {
                "type": "object",
                "properties": {
                    "path":    { "type": "string" },
                    "content": { "type": "string" }
                },
                "required": ["path", "content"]
            }
        },
        {
            "name": "search_files",
            "description": "Search for files by name or content under a directory.",
            "input_schema": {
                "type": "object",
                "properties": {
                    "query": { "type": "string",  "description": "Search term" },
                    "path":  { "type": "string",  "description": "Directory to search (default: $HOME)" },
                    "content_search": { "type": "boolean", "description": "Search inside files (default false)" }
                },
                "required": ["query"]
            }
        },
        {
            "name": "get_clipboard",
            "description": "Get the current clipboard text.",
            "input_schema": { "type": "object", "properties": {} }
        },
        {
            "name": "set_clipboard",
            "description": "Set clipboard to given text.",
            "input_schema": {
                "type": "object",
                "properties": {
                    "text": { "type": "string" }
                },
                "required": ["text"]
            }
        },
        {
            "name": "take_screenshot",
            "description": "Take a screenshot of the current screen. Returns base64 PNG.",
            "input_schema": { "type": "object", "properties": {} }
        },
        {
            "name": "get_active_window",
            "description": "Get the title and app name of the currently focused window.",
            "input_schema": { "type": "object", "properties": {} }
        },
        {
            "name": "open_url",
            "description": "Open a URL or file path in the default app.",
            "input_schema": {
                "type": "object",
                "properties": {
                    "url": { "type": "string" }
                },
                "required": ["url"]
            }
        }
    ])
}

// ── Tool dispatcher ───────────────────────────────────────────────────────────

pub async fn run(name: &str, input: serde_json::Value) -> Result<ToolResult> {
    match name {
        "run_command"      => tool_run_command(input).await,
        "read_file"        => tool_read_file(input),
        "write_file"       => tool_write_file(input),
        "search_files"     => tool_search_files(input).await,
        "get_clipboard"    => tool_get_clipboard(),
        "set_clipboard"    => tool_set_clipboard(input),
        "take_screenshot"  => tool_take_screenshot().await,
        "get_active_window"=> tool_get_active_window(),
        "open_url"         => tool_open_url(input),
        _                  => Err(anyhow!("Unknown tool: {name}")),
    }
}

// ── Individual tools ──────────────────────────────────────────────────────────

async fn tool_run_command(input: serde_json::Value) -> Result<ToolResult> {
    let cmd = input["command"].as_str()
        .ok_or_else(|| anyhow!("missing command"))?;
    let cwd = input["cwd"].as_str();

    let mut builder = Command::new("bash");
    builder.args(["-c", cmd]);
    if let Some(dir) = cwd { builder.current_dir(dir); }

    // Capture combined stdout + stderr, 30s timeout via shell
    let output = tokio::time::timeout(
        std::time::Duration::from_secs(30),
        tokio::task::spawn_blocking(move || builder.output()),
    )
    .await
    .map_err(|_| anyhow!("command timed out after 30s"))?
    .map_err(|e| anyhow!(e))??;

    let stdout = String::from_utf8_lossy(&output.stdout).to_string();
    let stderr = String::from_utf8_lossy(&output.stderr).to_string();
    let combined = if stderr.is_empty() { stdout }
                   else if stdout.is_empty() { stderr }
                   else { format!("{stdout}\nSTDERR:\n{stderr}") };

    if output.status.success() {
        Ok(ToolResult::ok("run_command", combined.trim()))
    } else {
        Ok(ToolResult::err("run_command",
            format!("Exit {}: {}", output.status.code().unwrap_or(-1), combined.trim())))
    }
}

fn tool_read_file(input: serde_json::Value) -> Result<ToolResult> {
    let path = input["path"].as_str().ok_or_else(|| anyhow!("missing path"))?;
    let expanded = shellexpand::tilde(path).to_string();

    match std::fs::read_to_string(&expanded) {
        Ok(contents) => {
            // Truncate huge files
            let out = if contents.len() > 50_000 {
                format!("{}\n\n[... truncated at 50KB ...]", &contents[..50_000])
            } else {
                contents
            };
            Ok(ToolResult::ok("read_file", out))
        }
        Err(e) => Ok(ToolResult::err("read_file", e.to_string())),
    }
}

fn tool_write_file(input: serde_json::Value) -> Result<ToolResult> {
    let path    = input["path"].as_str().ok_or_else(|| anyhow!("missing path"))?;
    let content = input["content"].as_str().ok_or_else(|| anyhow!("missing content"))?;
    let expanded = shellexpand::tilde(path).to_string();

    if let Some(parent) = std::path::Path::new(&expanded).parent() {
        std::fs::create_dir_all(parent)?;
    }

    match std::fs::write(&expanded, content) {
        Ok(_)  => Ok(ToolResult::ok("write_file", format!("Written: {expanded}"))),
        Err(e) => Ok(ToolResult::err("write_file", e.to_string())),
    }
}

async fn tool_search_files(input: serde_json::Value) -> Result<ToolResult> {
    let query   = input["query"].as_str().ok_or_else(|| anyhow!("missing query"))?;
    let dir     = input["path"].as_str().unwrap_or("~");
    let content = input["content_search"].as_bool().unwrap_or(false);
    let expanded = shellexpand::tilde(dir).to_string();

    let cmd = if content {
        format!("grep -rl {:?} {:?} 2>/dev/null | head -30", query, expanded)
    } else {
        format!("find {:?} -iname \"*{}*\" 2>/dev/null | head -30", expanded, query)
    };

    let out = Command::new("bash").args(["-c", &cmd]).output()?;
    let text = String::from_utf8_lossy(&out.stdout).to_string();

    Ok(ToolResult::ok("search_files", if text.trim().is_empty() {
        "No results found.".into()
    } else {
        text
    }))
}

fn tool_get_clipboard() -> Result<ToolResult> {
    let out = Command::new("xclip")
        .args(["-selection", "clipboard", "-o"])
        .output()
        .or_else(|_| Command::new("xsel").args(["--clipboard", "--output"]).output())?;

    Ok(ToolResult::ok("get_clipboard",
        String::from_utf8_lossy(&out.stdout).trim()))
}

fn tool_set_clipboard(input: serde_json::Value) -> Result<ToolResult> {
    let text = input["text"].as_str().ok_or_else(|| anyhow!("missing text"))?;

    let result = std::process::Command::new("bash")
        .args(["-c", &format!("echo -n {} | xclip -selection clipboard", shell_escape(text))])
        .output();

    match result {
        Ok(_)  => Ok(ToolResult::ok("set_clipboard", "Clipboard updated.")),
        Err(e) => Ok(ToolResult::err("set_clipboard", e.to_string())),
    }
}

pub async fn screenshot() -> Result<String> {
    let tmp = format!("/tmp/omni-screenshot-{}.png", std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)?.as_millis());

    // Try scrot, then gnome-screenshot, then import (ImageMagick)
    let captured = Command::new("scrot").arg(&tmp).output().is_ok()
        || Command::new("gnome-screenshot")
            .args(["-f", &tmp]).output()
            .map(|o| o.status.success()).unwrap_or(false)
        || Command::new("import")
            .args(["-window", "root", &tmp]).output()
            .map(|o| o.status.success()).unwrap_or(false);

    if !captured {
        return Err(anyhow!("No screenshot tool available (install scrot)"));
    }

    let bytes = std::fs::read(&tmp)?;
    let _ = std::fs::remove_file(&tmp);
    Ok(B64.encode(&bytes))
}

async fn tool_take_screenshot() -> Result<ToolResult> {
    match screenshot().await {
        Ok(b64) => Ok(ToolResult::ok("take_screenshot",
            format!("Screenshot captured ({} bytes base64)", b64.len()))),
        Err(e)  => Ok(ToolResult::err("take_screenshot", e.to_string())),
    }
}

fn tool_get_active_window() -> Result<ToolResult> {
    // xdotool is the simplest cross-DE approach
    let wid = Command::new("xdotool").arg("getactivewindow").output();
    let id = match wid {
        Ok(o) => String::from_utf8_lossy(&o.stdout).trim().to_string(),
        Err(_) => return Ok(ToolResult::err("get_active_window", "xdotool not available")),
    };

    let title = Command::new("xdotool")
        .args(["getwindowname", &id])
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_default();

    let app = Command::new("bash")
        .args(["-c", &format!("xprop -id {} WM_CLASS 2>/dev/null | cut -d'\"' -f4", id)])
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_default();

    Ok(ToolResult::ok("get_active_window",
        format!("App: {app}\nTitle: {title}")))
}

fn tool_open_url(input: serde_json::Value) -> Result<ToolResult> {
    let url = input["url"].as_str().ok_or_else(|| anyhow!("missing url"))?;
    Command::new("xdg-open").arg(url).spawn()?;
    Ok(ToolResult::ok("open_url", format!("Opened: {url}")))
}

// ── Helpers ───────────────────────────────────────────────────────────────────

fn shell_escape(s: &str) -> String {
    format!("'{}'", s.replace('\'', "'\\''"))
}
