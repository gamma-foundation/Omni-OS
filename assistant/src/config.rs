// Omni OS Assistant — User configuration

use serde::{Deserialize, Serialize};
use anyhow::Result;
use std::path::PathBuf;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Config {
    /// Which AI provider to use
    pub provider: Provider,

    /// Ollama settings (used when provider == Ollama)
    pub ollama: OllamaConfig,

    /// Cloud API settings
    pub cloud: CloudConfig,

    /// Context options
    pub context: ContextConfig,

    /// Hotkey (stored as string, e.g. "Meta+.")
    pub hotkey: String,

    /// Whether to start with the OS
    pub autostart: bool,

    /// UI position: "right" | "left" | "center"
    pub position: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Provider {
    Ollama,
    Claude,
    OpenAI,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct OllamaConfig {
    pub base_url: String,
    pub model:    String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CloudConfig {
    pub anthropic_api_key: String,
    pub openai_api_key:    String,
    pub anthropic_model:   String,
    pub openai_model:      String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ContextConfig {
    /// Automatically include active window title in system prompt
    pub include_active_window: bool,
    /// Include clipboard contents when relevant
    pub include_clipboard: bool,
    /// Allow running shell commands
    pub allow_shell: bool,
    /// Allow reading/writing files
    pub allow_files: bool,
    /// Allow taking screenshots
    pub allow_screenshots: bool,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            provider: Provider::Ollama,
            ollama: OllamaConfig {
                base_url: "http://localhost:11434".into(),
                model:    "llama3.2".into(),
            },
            cloud: CloudConfig {
                anthropic_api_key: String::new(),
                openai_api_key:    String::new(),
                anthropic_model:   "claude-sonnet-4-6".into(),
                openai_model:      "gpt-4o".into(),
            },
            context: ContextConfig {
                include_active_window: true,
                include_clipboard:     false,
                allow_shell:           true,
                allow_files:           true,
                allow_screenshots:     true,
            },
            hotkey:    "Meta+.".into(),
            autostart: true,
            position:  "right".into(),
        }
    }
}

pub fn config_path() -> PathBuf {
    dirs::config_dir()
        .unwrap_or_else(|| PathBuf::from("."))
        .join("omni-assistant")
        .join("config.json")
}

pub fn load() -> Result<Config> {
    let path = config_path();
    if path.exists() {
        let text = std::fs::read_to_string(&path)?;
        Ok(serde_json::from_str(&text)?)
    } else {
        Ok(Config::default())
    }
}

pub fn save(config: &Config) -> Result<()> {
    let path = config_path();
    if let Some(parent) = path.parent() {
        std::fs::create_dir_all(parent)?;
    }
    std::fs::write(&path, serde_json::to_string_pretty(config)?)?;
    Ok(())
}
