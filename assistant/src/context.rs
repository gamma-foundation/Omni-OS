// Omni OS Assistant — Context gathering
// Collects active window, clipboard, etc. to prepend to messages

use crate::config::Config;
use crate::tools;

pub async fn gather(config: &Config) -> Option<String> {
    let mut parts: Vec<String> = Vec::new();

    if config.context.include_active_window {
        if let Ok(result) = tools::run("get_active_window", serde_json::json!({})).await {
            if !result.error && !result.output.is_empty() {
                parts.push(format!("Active window:\n{}", result.output));
            }
        }
    }

    if config.context.include_clipboard {
        if let Ok(result) = tools::run("get_clipboard", serde_json::json!({})).await {
            if !result.error {
                let clip = result.output.trim();
                if !clip.is_empty() && clip.len() < 2000 {
                    parts.push(format!("Clipboard:\n{clip}"));
                }
            }
        }
    }

    if parts.is_empty() { None } else { Some(parts.join("\n\n")) }
}
