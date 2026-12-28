// Omni Launcher — frontend logic
// One input, three sections (Apps / Files / Actions), keyboard-first.

const { invoke } = window.__TAURI__.core;

const searchEl = document.getElementById("search");
const resultsEl = document.getElementById("results");

let flat = [];          // [{type, ...payload}] in render order
let selected = 0;
let debounce = null;

// category → glyph (stands in for themed icons)
function glyph(app) {
  const cats = (app.categories || "").toLowerCase();
  if (cats.includes("webbrowser")) return "🌐";
  if (cats.includes("terminalemulator")) return "❯_";
  if (cats.includes("development")) return "⌥";
  if (cats.includes("graphics")) return "🖼";
  if (cats.includes("audio") || cats.includes("video")) return "♪";
  if (cats.includes("office")) return "📄";
  if (cats.includes("settings") || cats.includes("system")) return "⚙";
  if (cats.includes("game")) return "🎮";
  return "◆";
}

function debounceSearch(fn) {
  clearTimeout(debounce);
  debounce = setTimeout(fn, 120);
}

async function runQuery() {
  const q = searchEl.value;
  let data;
  try {
    data = await invoke("search", { query: q });
  } catch {
    return;
  }
  flat = [];
  let html = "";

  if (data.apps.length) {
    html += `<div class="section">Applications</div>`;
    for (const a of data.apps) {
      html += resultHtml({
        type: "app", icon: glyph(a), name: a.name,
        sub: a.comment || a.exec, path: a.path,
      });
    }
  }

  if (data.files.length) {
    html += `<div class="section">Files</div>`;
    for (const f of data.files) {
      html += resultHtml({
        type: "file", icon: "📁", name: f.name, sub: "", path: f.path,
      });
    }
  }

  if (data.actions.length && q.trim()) {
    html += `<div class="section">Actions</div>`;
    for (const a of data.actions) {
      html += resultHtml({
        type: "action", icon: "⚡", name: a.name, sub: "", path: a.action,
      });
    }
  }

  if (!html) {
    html = `<div class="empty">${q.trim() ? "No results" : "Type to search — Meta+Space toggles the launcher"}</div>`;
  }

  resultsEl.innerHTML = html;
  bindResults();
  selected = 0;
  updateSelection();
}

function resultHtml(r) {
  const i = flat.length;
  flat.push(r);
  return `
    <div class="result" data-i="${i}">
      <div class="icon">${r.icon}</div>
      <div class="meta">
        <div class="name">${escapeHtml(r.name)}</div>
        ${r.sub ? `<div class="sub">${escapeHtml(r.sub)}</div>` : ""}
      </div>
      ${r.type === "file" ? `<div class="path">${escapeHtml(shorten(r.path))}</div>` : ""}
    </div>`;
}

function shorten(p) {
  const home = p.split("/").slice(0, 3).join("/");
  return p.replace(home, "~");
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  }[c]));
}

function bindResults() {
  resultsEl.querySelectorAll(".result").forEach((n) => {
    n.addEventListener("click", () => activate(flat[+n.dataset.i]));
    n.addEventListener("mousemove", () => {
      selected = +n.dataset.i;
      updateSelection();
    });
  });
}

function updateSelection() {
  resultsEl.querySelectorAll(".result").forEach((n) => {
    n.classList.toggle("selected", +n.dataset.i === selected);
  });
  const sel = resultsEl.querySelector(`.result[data-i="${selected}"]`);
  if (sel) sel.scrollIntoView({ block: "nearest" });
}

async function activate(r) {
  if (!r) return;
  try {
    if (r.type === "app") await invoke("launch", { desktopPath: r.path });
    else if (r.type === "file") await invoke("open_path", { target: r.path });
    else if (r.type === "action") await invoke("run_action", { action: r.path });
  } catch (e) {
    console.error(e);
  }
  searchEl.value = "";
  await invoke("hide_window");
}

// ── keyboard ──────────────────────────────────────────────────────────────────

searchEl.addEventListener("input", () => debounceSearch(runQuery));

window.addEventListener("keydown", (e) => {
  if (e.key === "Escape") {
    invoke("hide_window");
  } else if (e.key === "ArrowDown" || (e.key === "n" && e.ctrlKey)) {
    e.preventDefault();
    selected = Math.min(selected + 1, flat.length - 1);
    updateSelection();
  } else if (e.key === "ArrowUp" || (e.key === "p" && e.ctrlKey)) {
    e.preventDefault();
    selected = Math.max(selected - 1, 0);
    updateSelection();
  } else if (e.key === "Enter") {
    e.preventDefault();
    activate(flat[selected]);
  }
});

// initial empty view
runQuery();
searchEl.focus();
