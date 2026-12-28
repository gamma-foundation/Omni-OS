// Omni OS Assistant — AI provider abstraction
// Supports: Ollama (local), Anthropic Claude, OpenAI

use serde::{Deserialize, Serialize};
use anyhow::{anyhow, Result};
use reqwest::Client;
use futures::StreamExt;

use crate::config::{Config, Provider};
use crate::tools::TOOL_DEFINITIONS;

// ── Message types ─────────────────────────────────────────────────────────────

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Message {
    pub role:    Role,
    pub content: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Role {
    System,
    User,
    Assistant,
}

impl Message {
    pub fn system(content: impl Into<String>) -> Self {
        Self { role: Role::System, content: content.into() }
    }
    pub fn user(content: impl Into<String>, ctx: Option<String>) -> Self {
        let mut text = content.into();
        if let Some(c) = ctx {
            text = format!("{text}\n\n<context>\n{c}\n</context>");
        }
        Self { role: Role::User, content: text }
    }
    pub fn assistant(content: impl Into<String>) -> Self {
        Self { role: Role::Assistant, content: content.into() }
    }
}

// ── System prompt ─────────────────────────────────────────────────────────────

fn system_prompt() -> String {
    r#"You are Omni, an AI assistant built into Omni OS.
You have access to the user's entire system: files, terminal, browser, and running apps.
You are concise, direct, and helpful. You prefer short answers unless detail is asked for.

When you need to take an action, use the provided tools. Always explain what you're about to do before doing it.

Available capabilities:
- Run shell commands (run_command)
- Read and write files (read_file, write_file)
- Search files by name or content (search_files)
- Get and set clipboard (get_clipboard, set_clipboard)
- Take a screenshot of the current screen (take_screenshot)
- Open files or URLs (open_url)
- Get active window info (get_active_window)

Be careful with destructive operations. Ask for confirmation before deleting files or running risky commands.
"#.into()
}

// ── Stream completion ─────────────────────────────────────────────────────────

pub struct StreamDelta {
    pub delta: String,
    pub done:  bool,
}

pub async fn stream_completion<F>(
    config:   &Config,
    messages: Vec<Message>,
    mut on_chunk: F,
) -> Result<String>
where
    F: FnMut(crate::StreamChunk) + Send + 'static,
{
    let client = Client::builder()
        .timeout(std::time::Duration::from_secs(120))
        .build()?;

    match config.provider {
        Provider::Ollama  => ollama_stream(&client, config, messages, on_chunk).await,
        Provider::Claude  => claude_stream(&client, config, messages, on_chunk).await,
        Provider::OpenAI  => openai_stream(&client, config, messages, on_chunk).await,
    }
}

// ── Ollama ─────────────────────────────────────────────────────────────────────

async fn ollama_stream<F>(
    client:   &Client,
    config:   &Config,
    messages: Vec<Message>,
    mut on_chunk: F,
) -> Result<String>
where
    F: FnMut(crate::StreamChunk),
{
    #[derive(Serialize)]
    struct OllamaRequest<'a> {
        model:    &'a str,
        messages: Vec<OllamaMessage>,
        stream:   bool,
        tools:    &'static [serde_json::Value],
    }
    #[derive(Serialize)]
    struct OllamaMessage { role: String, content: String }

    let mut ollama_msgs: Vec<OllamaMessage> = vec![
        OllamaMessage { role: "system".into(), content: system_prompt() }
    ];
    for m in &messages {
        ollama_msgs.push(OllamaMessage {
            role:    format!("{:?}", m.role).to_lowercase(),
            content: m.content.clone(),
        });
    }

    let req = OllamaRequest {
        model:    &config.ollama.model,
        messages: ollama_msgs,
        stream:   true,
        tools:    TOOL_DEFINITIONS,
    };

    let url = format!("{}/api/chat", config.ollama.base_url);
    let mut resp = client.post(&url).json(&req).send().await?;

    if !resp.status().is_success() {
        return Err(anyhow!("Ollama error {}: {}", resp.status(), resp.text().await?));
    }

    let mut full = String::new();

    // Ollama streams newline-delimited JSON
    let mut stream = resp.bytes_stream();
    let mut buf = String::new();

    while let Some(chunk) = stream.next().await {
        let chunk = chunk?;
        buf.push_str(&String::from_utf8_lossy(&chunk));

        while let Some(pos) = buf.find('\n') {
            let line: String = buf.drain(..=pos).collect();
            let line = line.trim();
            if line.is_empty() { continue; }

            if let Ok(val) = serde_json::from_str::<serde_json::Value>(line) {
                let delta = val["message"]["content"].as_str().unwrap_or("").to_string();
                let done  = val["done"].as_bool().unwrap_or(false);

                if !delta.is_empty() {
                    full.push_str(&delta);
                    on_chunk(crate::StreamChunk { delta, done: false, tool: None });
                }
                if done {
                    on_chunk(crate::StreamChunk { delta: String::new(), done: true, tool: None });
                    break;
                }
            }
        }
    }

    Ok(full)
}

// ── Anthropic Claude ──────────────────────────────────────────────────────────

async fn claude_stream<F>(
    client:   &Client,
    config:   &Config,
    messages: Vec<Message>,
    mut on_chunk: F,
) -> Result<String>
where
    F: FnMut(crate::StreamChunk),
{
    if config.cloud.anthropic_api_key.is_empty() {
        return Err(anyhow!("Anthropic API key not set. Add it in Settings."));
    }

    #[derive(Serialize)]
    struct ClaudeRequest<'a> {
        model:      &'a str,
        max_tokens: u32,
        system:     String,
        messages:   Vec<ClaudeMessage>,
        stream:     bool,
        tools:      &'static [serde_json::Value],
    }
    #[derive(Serialize)]
    struct ClaudeMessage { role: String, content: String }

    let system = system_prompt();
    let claude_msgs: Vec<ClaudeMessage> = messages.iter()
        .filter(|m| m.role != Role::System)
        .map(|m| ClaudeMessage {
            role:    format!("{:?}", m.role).to_lowercase(),
            content: m.content.clone(),
        })
        .collect();

    let req = ClaudeRequest {
        model:      &config.cloud.anthropic_model,
        max_tokens: 4096,
        system,
        messages:   claude_msgs,
        stream:     true,
        tools:      TOOL_DEFINITIONS,
    };

    let mut resp = client
        .post("https://api.anthropic.com/v1/messages")
        .header("x-api-key", &config.cloud.anthropic_api_key)
        .header("anthropic-version", "2023-06-01")
        .header("content-type", "application/json")
        .json(&req)
        .send()
        .await?;

    if !resp.status().is_success() {
        return Err(anyhow!("Claude error {}: {}", resp.status(), resp.text().await?));
    }

    let mut full = String::new();
    let mut stream = resp.bytes_stream();
    let mut buf = String::new();

    while let Some(chunk) = stream.next().await {
        buf.push_str(&String::from_utf8_lossy(&chunk?));

        while let Some(pos) = buf.find('\n') {
            let line: String = buf.drain(..=pos).collect();
            let line = line.trim().to_string();

            if let Some(data) = line.strip_prefix("data: ") {
                if data == "[DONE]" { break; }
                if let Ok(val) = serde_json::from_str::<serde_json::Value>(data) {
                    let t = val["type"].as_str().unwrap_or("");
                    if t == "content_block_delta" {
                        let delta = val["delta"]["text"].as_str().unwrap_or("").to_string();
                        if !delta.is_empty() {
                            full.push_str(&delta);
                            on_chunk(crate::StreamChunk { delta, done: false, tool: None });
                        }
                    } else if t == "message_stop" {
                        on_chunk(crate::StreamChunk { delta: String::new(), done: true, tool: None });
                    }
                }
            }
        }
    }

    Ok(full)
}

// ── OpenAI ────────────────────────────────────────────────────────────────────

async fn openai_stream<F>(
    client:   &Client,
    config:   &Config,
    messages: Vec<Message>,
    mut on_chunk: F,
) -> Result<String>
where
    F: FnMut(crate::StreamChunk),
{
    if config.cloud.openai_api_key.is_empty() {
        return Err(anyhow!("OpenAI API key not set. Add it in Settings."));
    }

    #[derive(Serialize)]
    struct OAIRequest<'a> {
        model:    &'a str,
        messages: Vec<OAIMessage>,
        stream:   bool,
        tools:    &'static [serde_json::Value],
    }
    #[derive(Serialize)]
    struct OAIMessage { role: String, content: String }

    let mut oai_msgs = vec![
        OAIMessage { role: "system".into(), content: system_prompt() }
    ];
    for m in &messages {
        oai_msgs.push(OAIMessage {
            role:    format!("{:?}", m.role).to_lowercase(),
            content: m.content.clone(),
        });
    }

    let req = OAIRequest {
        model:    &config.cloud.openai_model,
        messages: oai_msgs,
        stream:   true,
        tools:    TOOL_DEFINITIONS,
    };

    let mut resp = client
        .post("https://api.openai.com/v1/chat/completions")
        .bearer_auth(&config.cloud.openai_api_key)
        .json(&req)
        .send()
        .await?;

    if !resp.status().is_success() {
        return Err(anyhow!("OpenAI error {}: {}", resp.status(), resp.text().await?));
    }

    let mut full = String::new();
    let mut stream = resp.bytes_stream();
    let mut buf = String::new();

    while let Some(chunk) = stream.next().await {
        buf.push_str(&String::from_utf8_lossy(&chunk?));

        while let Some(pos) = buf.find('\n') {
            let line: String = buf.drain(..=pos).collect();
            let line = line.trim().to_string();

            if let Some(data) = line.strip_prefix("data: ") {
                if data == "[DONE]" {
                    on_chunk(crate::StreamChunk { delta: String::new(), done: true, tool: None });
                    break;
                }
                if let Ok(val) = serde_json::from_str::<serde_json::Value>(data) {
                    let delta = val["choices"][0]["delta"]["content"]
                        .as_str().unwrap_or("").to_string();
                    if !delta.is_empty() {
                        full.push_str(&delta);
                        on_chunk(crate::StreamChunk { delta, done: false, tool: None });
                    }
                }
            }
        }
    }

    Ok(full)
}
