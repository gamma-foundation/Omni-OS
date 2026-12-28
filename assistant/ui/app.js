/* Omni OS — AI Assistant frontend */

'use strict';

// ── Tauri bridge ──────────────────────────────────────────────────────────────

const { invoke, convertFileSrc } = window.__TAURI__.core;
const { listen }        = window.__TAURI__.event;

// ── DOM refs ──────────────────────────────────────────────────────────────────

const messagesEl    = document.getElementById('messages');
const welcome       = document.getElementById('welcome');
const userInput     = document.getElementById('userInput');
const sendBtn       = document.getElementById('sendBtn');
const clearBtn      = document.getElementById('clearBtn');
const closeBtn      = document.getElementById('closeBtn');
const settingsBtn   = document.getElementById('settingsBtn');
const screenshotBtn = document.getElementById('screenshotBtn');
const settingsPanel = document.getElementById('settingsPanel');
const settingsBody  = document.getElementById('settingsBody');
const closeSettings = document.getElementById('closeSettings');
const toolIndicator = document.getElementById('toolIndicator');
const toolLabel     = document.getElementById('toolLabel');

// ── State ─────────────────────────────────────────────────────────────────────

let isStreaming   = false;
let streamingBubble = null;
let streamingText   = '';
let abortStream     = false;
let config = {};

// ── Startup ───────────────────────────────────────────────────────────────────

async function init() {
  config = await invoke('get_config');
  setupSuggestions();
  setupInput();
  setupButtons();
  setupTauriEvents();
}

// ── Suggestions ───────────────────────────────────────────────────────────────

function setupSuggestions() {
  document.querySelectorAll('.suggestion').forEach(btn => {
    btn.addEventListener('click', () => {
      userInput.value = btn.textContent;
      autoResizeInput();
      sendMessage();
    });
  });
}

// ── Input ─────────────────────────────────────────────────────────────────────

function setupInput() {
  userInput.addEventListener('input', () => {
    autoResizeInput();
    sendBtn.disabled = !userInput.value.trim() || isStreaming;
  });

  userInput.addEventListener('keydown', e => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault();
      if (!sendBtn.disabled) sendMessage();
    }
  });
}

function autoResizeInput() {
  userInput.style.height = 'auto';
  userInput.style.height = Math.min(userInput.scrollHeight, 140) + 'px';
}

// ── Buttons ───────────────────────────────────────────────────────────────────

function setupButtons() {
  sendBtn.addEventListener('click', () => {
    if (isStreaming) {
      abortStream = true;
    } else {
      sendMessage();
    }
  });

  clearBtn.addEventListener('click', async () => {
    await invoke('clear_conversation');
    messagesEl.innerHTML = '';
    messagesEl.appendChild(welcome);
    welcome.style.display = 'flex';
    streamingText   = '';
    streamingBubble = null;
  });

  closeBtn.addEventListener('click', () => {
    window.__TAURI__.window.getCurrentWindow().hide();
  });

  settingsBtn.addEventListener('click', openSettings);
  closeSettings.addEventListener('click', closeSettingsPanel);

  screenshotBtn.addEventListener('click', async () => {
    try {
      const b64 = await invoke('take_screenshot');
      appendMessage('user', '📸 Screenshot attached');
      userInput.value = 'Describe what you see in this screenshot.';
      autoResizeInput();
      sendBtn.disabled = false;
    } catch (e) {
      showError('Could not take screenshot: ' + e);
    }
  });
}

// ── Tauri event listeners ─────────────────────────────────────────────────────

function setupTauriEvents() {
  listen('ai-stream', ({ payload }) => {
    handleStreamChunk(payload);
  });

  listen('ai-error', ({ payload }) => {
    finishStreaming();
    showError(payload);
  });

  listen('open-settings', openSettings);
}

// ── Send message ──────────────────────────────────────────────────────────────

async function sendMessage() {
  const text = userInput.value.trim();
  if (!text || isStreaming) return;

  // Hide welcome
  welcome.style.display = 'none';

  // Show user bubble
  appendMessage('user', escapeHtml(text));

  // Reset input
  userInput.value = '';
  autoResizeInput();
  sendBtn.disabled = true;

  // Create empty assistant bubble
  streamingText   = '';
  streamingBubble = createAssistantBubble();
  isStreaming     = true;
  abortStream     = false;

  // Switch send btn to stop
  sendBtn.classList.add('stop');
  sendBtn.disabled = false;
  sendBtn.querySelector('svg').innerHTML = `
    <rect x="5" y="5" width="10" height="10" rx="2" fill="currentColor"/>
  `;

  try {
    await invoke('send_message', { payload: { content: text } });
  } catch (e) {
    finishStreaming();
    showError(String(e));
  }
}

// ── Stream handling ───────────────────────────────────────────────────────────

function handleStreamChunk(chunk) {
  if (abortStream) {
    finishStreaming();
    return;
  }

  if (chunk.tool) {
    renderToolResult(chunk.tool);
    return;
  }

  if (chunk.delta) {
    streamingText += chunk.delta;
    renderMarkdown(streamingBubble, streamingText, /* streaming= */ !chunk.done);
    scrollToBottom();
  }

  if (chunk.done) {
    finishStreaming();
  }
}

function finishStreaming() {
  isStreaming = false;

  if (streamingBubble) {
    renderMarkdown(streamingBubble, streamingText, false);
    addCodeCopyButtons(streamingBubble);
    streamingBubble = null;
  }

  toolIndicator.classList.remove('visible');

  // Restore send button
  sendBtn.classList.remove('stop');
  sendBtn.disabled = !userInput.value.trim();
  sendBtn.querySelector('svg').innerHTML = `
    <path d="M10 15V5M5 10l5-5 5 5" stroke="currentColor" stroke-width="1.8"
          stroke-linecap="round" stroke-linejoin="round"/>
  `;
}

// ── Message rendering ─────────────────────────────────────────────────────────

function appendMessage(role, htmlContent) {
  const msg = document.createElement('div');
  msg.className = `message ${role}`;

  const bubble = document.createElement('div');
  bubble.className = 'bubble';
  bubble.innerHTML = htmlContent;

  msg.appendChild(bubble);
  messagesEl.appendChild(msg);
  scrollToBottom();
  return bubble;
}

function createAssistantBubble() {
  const msg = document.createElement('div');
  msg.className = 'message assistant';

  const bubble = document.createElement('div');
  bubble.className = 'bubble';
  bubble.innerHTML = '<span class="streaming-cursor"></span>';

  msg.appendChild(bubble);
  messagesEl.appendChild(msg);
  scrollToBottom();
  return bubble;
}

function renderToolResult(tool) {
  toolLabel.textContent = `Running: ${tool.name}…`;
  toolIndicator.classList.add('visible');

  if (!tool.output) return;

  const card = document.createElement('div');
  card.className = 'tool-card';

  const header = document.createElement('div');
  header.className = 'tool-card-header';
  header.innerHTML = `
    <span class="dot ${tool.error ? 'error' : ''}"></span>
    ${escapeHtml(tool.name)}
  `;

  const output = document.createElement('pre');
  output.style.cssText = 'margin:0;font-size:11.5px;white-space:pre-wrap;word-break:break-word;';
  output.textContent = tool.output;

  card.appendChild(header);
  card.appendChild(output);

  // Append to last assistant message or create one
  const lastAssistant = [...messagesEl.querySelectorAll('.message.assistant')].pop();
  if (lastAssistant) {
    lastAssistant.appendChild(card);
  } else {
    messagesEl.appendChild(card);
  }

  scrollToBottom();
}

// ── Markdown renderer (lightweight) ──────────────────────────────────────────

function renderMarkdown(bubble, text, isStreaming) {
  let html = escapeHtml(text)
    // Code blocks
    .replace(/```(\w*)\n([\s\S]*?)```/g, (_, lang, code) =>
      `<pre data-lang="${lang}"><code>${code.trimEnd()}</code></pre>`)
    // Inline code
    .replace(/`([^`]+)`/g, '<code>$1</code>')
    // Bold
    .replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')
    // Italic
    .replace(/\*(.+?)\*/g, '<em>$1</em>')
    // Headers
    .replace(/^### (.+)$/gm, '<h3>$1</h3>')
    .replace(/^## (.+)$/gm,  '<h2>$1</h2>')
    .replace(/^# (.+)$/gm,   '<h1>$1</h1>')
    // Unordered list
    .replace(/^[•\-\*] (.+)$/gm, '<li>$1</li>')
    .replace(/(<li>[\s\S]*?<\/li>)/g, '<ul>$1</ul>')
    // Links
    .replace(/\[([^\]]+)\]\((https?:\/\/[^\)]+)\)/g,
      '<a href="$2" target="_blank" rel="noopener">$1</a>')
    // Line breaks → paragraphs (simple)
    .split(/\n\n+/)
    .map(p => p.trim())
    .filter(Boolean)
    .map(p => p.startsWith('<') ? p : `<p>${p.replace(/\n/g, '<br>')}</p>`)
    .join('');

  bubble.innerHTML = html + (isStreaming ? '<span class="streaming-cursor"></span>' : '');
}

function addCodeCopyButtons(bubble) {
  bubble.querySelectorAll('pre').forEach(pre => {
    const btn = document.createElement('button');
    btn.className   = 'code-copy';
    btn.textContent = 'Copy';
    btn.addEventListener('click', () => {
      const code = pre.querySelector('code')?.textContent || pre.textContent;
      navigator.clipboard.writeText(code).then(() => {
        btn.textContent = 'Copied!';
        btn.classList.add('copied');
        setTimeout(() => {
          btn.textContent = 'Copy';
          btn.classList.remove('copied');
        }, 1500);
      });
    });
    pre.appendChild(btn);
  });
}

// ── Settings panel ────────────────────────────────────────────────────────────

function openSettings() {
  renderSettings();
  settingsPanel.classList.add('visible');
}

function closeSettingsPanel() {
  settingsPanel.classList.remove('visible');
}

function renderSettings() {
  settingsBody.innerHTML = `
    <div class="settings-section">
      <div class="settings-section-title">AI Provider</div>

      <div class="settings-row">
        <label class="settings-label">Provider</label>
        <select class="settings-select" id="cfg-provider">
          <option value="ollama" ${config.provider === 'ollama' ? 'selected' : ''}>Ollama (local)</option>
          <option value="claude" ${config.provider === 'claude' ? 'selected' : ''}>Anthropic Claude</option>
          <option value="openai" ${config.provider === 'openai' ? 'selected' : ''}>OpenAI</option>
        </select>
      </div>

      <div class="settings-row" id="cfg-ollama-section">
        <label class="settings-label">Ollama URL</label>
        <input type="text" class="settings-input" id="cfg-ollama-url"
               value="${config.ollama?.baseUrl || 'http://localhost:11434'}">
      </div>

      <div class="settings-row" id="cfg-ollama-model-section">
        <label class="settings-label">Ollama Model</label>
        <input type="text" class="settings-input" id="cfg-ollama-model"
               value="${config.ollama?.model || 'llama3.2'}" placeholder="llama3.2">
      </div>

      <div class="settings-row" id="cfg-claude-section">
        <label class="settings-label">Anthropic API Key</label>
        <input type="password" class="settings-input" id="cfg-anthropic-key"
               value="${config.cloud?.anthropicApiKey || ''}" placeholder="sk-ant-…">
      </div>

      <div class="settings-row" id="cfg-claude-model-section">
        <label class="settings-label">Claude Model</label>
        <input type="text" class="settings-input" id="cfg-anthropic-model"
               value="${config.cloud?.anthropicModel || 'claude-sonnet-4-6'}">
      </div>

      <div class="settings-row" id="cfg-openai-section">
        <label class="settings-label">OpenAI API Key</label>
        <input type="password" class="settings-input" id="cfg-openai-key"
               value="${config.cloud?.openaiApiKey || ''}" placeholder="sk-…">
      </div>

      <div class="settings-row" id="cfg-openai-model-section">
        <label class="settings-label">OpenAI Model</label>
        <input type="text" class="settings-input" id="cfg-openai-model"
               value="${config.cloud?.openaiModel || 'gpt-4o'}">
      </div>
    </div>

    <div class="settings-section">
      <div class="settings-section-title">Permissions</div>
      ${settingsToggle('allow-shell',       'Run shell commands',       config.context?.allowShell)}
      ${settingsToggle('allow-files',       'Read & write files',       config.context?.allowFiles)}
      ${settingsToggle('allow-screenshots', 'Take screenshots',         config.context?.allowScreenshots)}
      ${settingsToggle('include-window',    'Include active window',    config.context?.includeActiveWindow)}
      ${settingsToggle('include-clipboard', 'Include clipboard',        config.context?.includeClipboard)}
    </div>

    <div class="settings-section">
      <div class="settings-section-title">General</div>
      ${settingsToggle('autostart', 'Start with system', config.autostart)}
    </div>

    <button class="settings-save-btn" id="saveSettingsBtn">Save Settings</button>
  `;

  // Show/hide provider-specific fields
  const providerSel = document.getElementById('cfg-provider');
  updateProviderFields(providerSel.value);
  providerSel.addEventListener('change', () => updateProviderFields(providerSel.value));

  document.getElementById('saveSettingsBtn').addEventListener('click', saveSettings);
}

function settingsToggle(id, label, checked) {
  return `
    <div class="settings-toggle-row">
      <span class="settings-toggle-label">${label}</span>
      <label class="toggle">
        <input type="checkbox" id="cfg-${id}" ${checked ? 'checked' : ''}>
        <span class="toggle-track"></span>
      </label>
    </div>
  `;
}

function updateProviderFields(provider) {
  const show = id => {
    const el = document.getElementById(id);
    if (el) el.style.display = 'flex';
  };
  const hide = id => {
    const el = document.getElementById(id);
    if (el) el.style.display = 'none';
  };

  hide('cfg-ollama-section'); hide('cfg-ollama-model-section');
  hide('cfg-claude-section'); hide('cfg-claude-model-section');
  hide('cfg-openai-section'); hide('cfg-openai-model-section');

  if (provider === 'ollama') {
    show('cfg-ollama-section'); show('cfg-ollama-model-section');
  } else if (provider === 'claude') {
    show('cfg-claude-section'); show('cfg-claude-model-section');
  } else if (provider === 'openai') {
    show('cfg-openai-section'); show('cfg-openai-model-section');
  }
}

async function saveSettings() {
  const newConfig = {
    ...config,
    provider: document.getElementById('cfg-provider').value,
    ollama: {
      baseUrl: document.getElementById('cfg-ollama-url').value,
      model:   document.getElementById('cfg-ollama-model').value,
    },
    cloud: {
      ...config.cloud,
      anthropicApiKey: document.getElementById('cfg-anthropic-key').value,
      anthropicModel:  document.getElementById('cfg-anthropic-model').value,
      openaiApiKey:    document.getElementById('cfg-openai-key').value,
      openaiModel:     document.getElementById('cfg-openai-model').value,
    },
    context: {
      allowShell:           document.getElementById('cfg-allow-shell').checked,
      allowFiles:           document.getElementById('cfg-allow-files').checked,
      allowScreenshots:     document.getElementById('cfg-allow-screenshots').checked,
      includeActiveWindow:  document.getElementById('cfg-include-window').checked,
      includeClipboard:     document.getElementById('cfg-include-clipboard').checked,
    },
    autostart: document.getElementById('cfg-autostart').checked,
  };

  try {
    await invoke('save_config', { newConfig });
    config = newConfig;
    closeSettingsPanel();
  } catch (e) {
    showError('Failed to save settings: ' + e);
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────

function scrollToBottom() {
  messagesEl.scrollTop = messagesEl.scrollHeight;
}

function showError(msg) {
  appendMessage('assistant', `<span style="color:var(--danger)">⚠ ${escapeHtml(msg)}</span>`);
  scrollToBottom();
}

function escapeHtml(str) {
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

// ── Boot ──────────────────────────────────────────────────────────────────────

init().catch(console.error);
