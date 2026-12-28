// Omni Settings — frontend logic
// Mirrors the Arch-Config "Monochrome Settings" behaviour on the Omni palette:
// live Network / Bluetooth / VPN / Starter pages, honest notes when a backend
// is missing, and kcmshell5 hand-offs for the deeper Plasma-only pages.

const { invoke, convertFileSrc } = window.__TAURI__.core;

// ── Sidebar definition ────────────────────────────────────────────────────────
// Each page: builder function, or kcm module to hand off to System Settings.

const PAGES = [
  {
    group: null, // user card group
    items: [
      { name: "Sign-in & Security", kcm: "kcm_users" },
      { name: "Media & Applications", kcm: "kcm_applications" },
    ],
  },
  {
    group: "Network",
    items: [
      { name: "Network",        build: buildNetwork },
      { name: "VPN",            build: buildVpn },
    ],
  },
  {
    group: "General",
    items: [
      { name: "General",         kcm: "kcm_general" },
      { name: "Accessibility",   kcm: "kcm_access" },
      { name: "Appearance",      kcm: "kcm_lookandfeel" },
      { name: "Desktop & Dock",  kcm: "kcm_lnf" },
      { name: "Displays",        kcm: "kcm_kscreen" },
      { name: "Menu Bar",        kcm: "kcm_panel" },
      { name: "AI",              build: buildAi },
      { name: "Starter",         build: buildStarter },
      { name: "Wallpaper",       kcm: "kcm_wallpaper" },
    ],
  },
  {
    group: "Personal",
    items: [
      { name: "Notifications",   kcm: "kcm_notifications" },
      { name: "Sound",           kcm: "kcm_pulseaudio" },
      { name: "Focus",           kcm: "kcm_notifications" },
      { name: "Screen Time",     kcm: "kcm_activities" },
    ],
  },
  {
    group: "Security",
    items: [
      { name: "Lock Screen",     kcm: "kcm_lockscreen" },
      { name: "Security",        kcm: "kcm_security" },
      { name: "Password",        kcm: "kcm_changepassword" },
      { name: "Users & Groups",  kcm: "kcm_users" },
    ],
  },
  {
    group: "Other",
    items: [
      { name: "Connected Accounts", kcm: "kcm_accounts" },
    ],
  },
];

// ── tiny DOM helpers ──────────────────────────────────────────────────────────

const $ = (sel) => document.querySelector(sel);

function el(tag, cls, text) {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (text !== undefined) e.textContent = text;
  return e;
}

function card(...rows) {
  const c = el("div", "card");
  rows.forEach((r) => c.appendChild(r));
  return c;
}

function row(title, opts = {}) {
  const r = el("div", "row");
  const left = el("div", "grow");
  const t = el("div", "title", title);
  left.appendChild(t);
  if (opts.sub) left.appendChild(el("div", "sub", opts.sub));
  r.appendChild(left);
  if (opts.glyph) {
    r.appendChild(el("span", `glyph ${opts.tone || "dim"}`, opts.glyph));
  }
  if (opts.value) r.appendChild(el("span", "value", opts.value));
  if (opts.switch !== undefined) r.appendChild(makeSwitch(opts.switch, opts.onToggle));
  if (opts.action) {
    const b = el("button", opts.primary ? "primary" : "", opts.action);
    b.disabled = !!opts.disabled;
    if (opts.onClick) b.addEventListener("click", opts.onClick);
    r.appendChild(b);
  }
  return r;
}

function makeSwitch(on, onToggle) {
  const s = el("div", "switch" + (on ? " on" : ""));
  s.addEventListener("click", () => {
    const want = !s.classList.contains("on");
    s.classList.toggle("on", want);
    if (onToggle) onToggle(want, s);
  });
  return s;
}

function sectionTitle(text) {
  return el("div", "section-title", text);
}

function note(text) {
  return el("p", "note", text);
}

// ── modal prompt (replaces Gtk.Dialog) ────────────────────────────────────────

function modal({ title, fields = [], confirm = "OK", danger = false }) {
  return new Promise((resolve) => {
    const backdrop = $("#modal-backdrop");
    const box = $("#modal");
    box.innerHTML = "";
    box.appendChild(el("h3", "", title));
    const inputs = [];
    fields.forEach((f) => {
      const input = el("input");
      input.type = f.type || "text";
      input.placeholder = f.placeholder || "";
      box.appendChild(input);
      inputs.push(input);
    });
    const actions = el("div", "", "");
    actions.id = "modal-actions";
    const cancel = el("button", "", "Cancel");
    const ok = el("button", danger ? "" : "primary", confirm);
    actions.appendChild(cancel);
    actions.appendChild(ok);
    box.appendChild(actions);

    backdrop.classList.add("show");
    if (inputs[0]) inputs[0].focus();

    const close = (result) => {
      backdrop.classList.remove("show");
      resolve(result);
    };
    cancel.addEventListener("click", () => close(null));
    ok.addEventListener("click", () =>
      close(fields.length ? inputs.map((i) => i.value) : true)
    );
    backdrop.addEventListener("click", (e) => {
      if (e.target === backdrop) close(null);
    });
    box.addEventListener("keydown", (e) => {
      if (e.key === "Enter") ok.click();
      if (e.key === "Escape") close(null);
    });
  });
}

// ── sidebar + routing ─────────────────────────────────────────────────────────

let currentPage = null;

function buildSidebar() {
  const nav = $("#nav");
  nav.innerHTML = "";
  PAGES.forEach((group) => {
    const g = el("div", "nav-group");
    g.dataset.group = group.group || "";
    group.items.forEach((item) => {
      const n = el("div", "nav-item", item.name);
      n.dataset.name = item.name;
      n.addEventListener("click", () => select(item.name));
      g.appendChild(n);
    });
    nav.appendChild(g);
  });
}

function findPage(name) {
  for (const group of PAGES) {
    for (const item of group.items) {
      if (item.name === name) return item;
    }
  }
  return null;
}

function select(name) {
  const page = findPage(name);
  if (!page) return;
  currentPage = name;
  document.querySelectorAll(".nav-item").forEach((n) => {
    n.classList.toggle("active", n.dataset.name === name);
    n.classList.toggle("hidden", false);
  });
  $("#detail-title").textContent = name;
  $("#detail-sub").textContent = "";
  const body = $("#detail-body");
  body.innerHTML = "";
  if (page.build) {
    page.build(body);
  } else if (page.kcm) {
    // Placeholder page — hand off to the real Plasma module.
    body.appendChild(buildPlaceholder(name, page.kcm));
  }
}

function buildPlaceholder(name, kcm) {
  const wrap = el("div", "placeholder");
  wrap.appendChild(note(`Settings for ${name} live in the system module.`));
  const b = el("button", "primary", `Open ${name} settings`);
  b.addEventListener("click", () => invoke("open_kcm", { module: kcm }));
  wrap.appendChild(b);
  return wrap;
}

// ── Network page ──────────────────────────────────────────────────────────────

async function buildNetwork(body) {
  body.appendChild(note("Reading devices…"));
  let st;
  try {
    st = await invoke("net_status");
  } catch {
    body.innerHTML = "";
    body.appendChild(note("Could not read devices."));
    return;
  }
  body.innerHTML = "";

  // ── status overview ──
  body.appendChild(sectionTitle("Status"));
  const statusRows = [];
  for (const e of st.ethernet) {
    statusRows.push(row(`Ethernet (${e.iface})`, {
      glyph: { ok: "●", mid: "◐" }[e.tone] || "○",
      tone: e.tone,
      value: e.word,
    }));
  }
  if (!st.nm) {
    statusRows.push(row("Wi-Fi", { glyph: "○", tone: "dim", value: "needs NetworkManager" }));
  } else if (!st.wifi_iface) {
    statusRows.push(row("Wi-Fi", { glyph: "○", tone: "dim", value: "No wireless hardware" }));
  } else if (st.wifi_radio === false) {
    statusRows.push(row("Wi-Fi", { glyph: "○", tone: "dim", value: "Off" }));
  } else if (st.active_ssid) {
    statusRows.push(row("Wi-Fi", { glyph: "●", tone: "ok", value: st.active_ssid }));
  } else {
    statusRows.push(row("Wi-Fi", { glyph: "◐", tone: "mid", value: "On — no network" }));
  }
  if (!st.bt_available || !st.bt) {
    statusRows.push(row("Bluetooth", { glyph: "○", tone: "dim", value: "No adapter" }));
  } else {
    statusRows.push(row("Bluetooth", {
      glyph: st.bt.powered ? "●" : "○",
      tone: st.bt.powered ? "ok" : "dim",
      value: st.bt.powered ? "On" : "Off",
    }));
  }
  body.appendChild(card(...statusRows));

  // ── Wi-Fi ──
  body.appendChild(sectionTitle("Wi-Fi"));
  if (!st.nm) {
    body.appendChild(note("Wi-Fi needs NetworkManager. Install it with: sudo apt install network-manager"));
  } else if (!st.wifi_iface) {
    body.appendChild(note("No wireless hardware on this machine."));
  } else {
    const cur = st.active_ssid || "—";
    const wifiRow = row("Connected", { value: cur, switch: st.wifi_radio !== false });
    wifiRow.querySelector(".switch").addEventListener("toggle", () => {});
    // replace default toggle handler: re-set radio then reload
    const sw = wifiRow.querySelector(".switch");
    sw.replaceWith(makeSwitch(st.wifi_radio !== false, async (want, s) => {
      s.style.opacity = "0.5";
      const ok = await invoke("wifi_set_radio", { on: want });
      s.style.opacity = "";
      if (ok) select("Network");
      else s.classList.toggle("on", !want);
    }));
    body.appendChild(card(wifiRow));

    body.appendChild(sectionTitle("Networks"));
    const listCard = card(note("Scanning…"));
    body.appendChild(listCard);

    const [known, scan] = await Promise.all([
      invoke("wifi_known"),
      invoke("wifi_scan"),
    ]);

    listCard.innerHTML = "";
    const knownNames = new Set(known.map((k) => k.name));
    let added = false;

    for (const k of known) {
      added = true;
      const isActive = k.name === st.active_ssid;
      listCard.appendChild(row((isActive ? "● " : "") + k.name, {
        value: "known",
        action: isActive ? "Active" : "Connect",
        disabled: isActive,
        onClick: async (e) => {
          e.target.disabled = true;
          e.target.textContent = "Connecting…";
          const ok = await invoke("wifi_connect_uuid", { uuid: k.uuid });
          if (ok) select("Network");
          else { e.target.disabled = false; e.target.textContent = "Connect"; }
        },
      }));
    }
    for (const n of scan) {
      if (knownNames.has(n.ssid)) continue;
      added = true;
      const lock = ["", "--", "Open"].includes(n.security) ? "" : "  [secured]";
      listCard.appendChild(row(n.ssid, {
        value: `${n.signal}%${lock}`,
        action: "Join",
        onClick: async (e) => {
          let password = null;
          if (lock) {
            const res = await modal({
              title: `Password for “${n.ssid}”`,
              fields: [{ type: "password", placeholder: "Password" }],
              confirm: "Join",
            });
            if (!res || !res[0]) return;
            password = res[0];
          }
          e.target.disabled = true;
          e.target.textContent = "Joining…";
          const ok = await invoke("wifi_connect_ssid", { ssid: n.ssid, password });
          if (ok) select("Network");
          else { e.target.disabled = false; e.target.textContent = "Join"; }
        },
      }));
    }
    if (!added) listCard.appendChild(note("No networks found."));
  }

  // ── Ethernet ──
  body.appendChild(sectionTitle("Ethernet"));
  if (!st.ethernet.length) {
    body.appendChild(card(note("No wired interface found.")));
  } else {
    body.appendChild(card(...st.ethernet.map((e) =>
      row(`${e.iface} · ${e.word}`, { value: e.ip })
    )));
  }

  // ── Bluetooth ──
  await buildBluetoothBlock(body, st);
}

async function buildBluetoothBlock(body, st) {
  body.appendChild(sectionTitle("Bluetooth"));
  if (!st.bt_available || !st.bt) {
    body.appendChild(note("Bluetooth needs BlueZ. Install it with: sudo apt install bluez"));
    return;
  }
  const btRow = row(`Power — ${st.bt.name}`, { switch: st.bt.powered });
  const sw = btRow.querySelector(".switch");
  sw.replaceWith(makeSwitch(st.bt.powered, async (want, s) => {
    s.style.opacity = "0.5";
    const ok = await invoke("bt_set_power", { on: want });
    s.style.opacity = "";
    if (ok) select("Network");
    else s.classList.toggle("on", !want);
  }));
  body.appendChild(card(btRow));
  if (!st.bt.powered) return;

  const devCard = card(note("Reading devices…"));
  body.appendChild(devCard);

  const scanRow = row("", {
    action: "Scan for nearby devices",
    onClick: async (e) => {
      e.target.disabled = true;
      e.target.textContent = "Scanning ~9s…";
      await invoke("bt_scan", { seconds: 9 });
      select("Network");
    },
  });

  const devs = await invoke("bt_devices");
  devCard.innerHTML = "";
  if (!devs.paired.length) devCard.appendChild(note("No paired devices."));
  for (const d of devs.paired) {
    const connected = devs.states[d.mac] || false;
    devCard.appendChild(row(d.name || d.mac, {
      glyph: connected ? "●" : "○",
      tone: connected ? "ok" : "dim",
      value: connected ? "connected" : "paired",
      action: connected ? "Disconnect" : "Connect",
      onClick: async (e) => {
        e.target.disabled = true;
        const ok = connected
          ? await invoke("bt_disconnect", { mac: d.mac })
          : await invoke("bt_connect", { mac: d.mac });
        if (ok) select("Network");
        else { e.target.disabled = false; }
      },
    }));
  }
  for (const d of devs.nearby) {
    devCard.appendChild(row(d.name || d.mac, {
      value: d.mac,
      action: "Connect",
      onClick: async (e) => {
        e.target.disabled = true;
        const ok = await invoke("bt_connect", { mac: d.mac });
        if (ok) select("Network");
        else e.target.disabled = false;
      },
    }));
  }
  body.appendChild(scanRow);
}

// ── VPN page ──────────────────────────────────────────────────────────────────

async function buildVpn(body) {
  body.appendChild(sectionTitle("Providers"));
  const listCard = card(note("Reading VPN profiles…"));
  body.appendChild(listCard);

  const [profiles, mv] = await Promise.all([
    invoke("vpn_list"),
    invoke("mullvad_status"),
  ]);
  listCard.innerHTML = "";

  if (mv) listCard.appendChild(row("Mullvad app", { value: mv }));

  if (!profiles.length) {
    listCard.appendChild(note("No VPN provider configured yet — add one below."));
  }
  for (const p of profiles) {
    const r = row((p.active ? "● " : "") + p.name, {
      value: p.kind,
      action: p.active ? "Disconnect" : "Connect",
      primary: !p.active,
      onClick: async (e) => {
        e.target.disabled = true;
        const ok = p.active
          ? await invoke("vpn_disconnect", { uuid: p.uuid })
          : await invoke("vpn_connect", { uuid: p.uuid });
        if (ok) select("VPN");
        else e.target.disabled = false;
      },
    });
    if (!p.active) {
      const rm = el("button", "", "Remove");
      rm.addEventListener("click", async () => {
        const res = await modal({
          title: `Remove VPN provider “${p.name}”?`,
          confirm: "Delete",
          danger: true,
        });
        if (!res) return;
        await invoke("vpn_delete", { uuid: p.uuid });
        select("VPN");
      });
      r.appendChild(rm);
    }
    listCard.appendChild(r);
  }

  const add = el("button", "primary", "Add provider (WireGuard .conf / OpenVPN .ovpn)");
  add.addEventListener("click", async () => {
    const res = await modal({
      title: "Import VPN profile",
      fields: [{ placeholder: "/home/you/vpn.conf" }],
      confirm: "Import",
    });
    if (!res || !res[0]) return;
    await invoke("vpn_import", { path: res[0] });
    select("VPN");
  });
  body.appendChild(add);
}

// ── AI page (hand-off to the Omni Assistant) ──────────────────────────────────

function buildAi(body) {
  body.appendChild(sectionTitle("Omni Assistant"));
  body.appendChild(card(
    row("Assistant", { sub: "AI that can see your screen, run commands and manage files." }),
    row("Provider", { value: "Ollama (local) · Claude · OpenAI" }),
    row("Hotkey", { value: "Meta+." }),
  ));
  body.appendChild(note(
    "Configure providers, permissions and privacy in the Assistant's own settings — press Meta+. and click the gear icon."
  ));
  const b = el("button", "primary", "Open Omni Assistant");
  b.addEventListener("click", () => invoke("open_path", { target: "omni-assistant" }));
  body.appendChild(b);
}

// ── Starter page (login items) ────────────────────────────────────────────────

async function buildStarter(body) {
  body.appendChild(note("Apps here launch at login. Changes take effect next login."));
  const listCard = card();
  body.appendChild(listCard);

  const render = async () => {
    const items = await invoke("startup_list");
    listCard.innerHTML = "";
    if (!items.length) listCard.appendChild(note("No startup apps yet — add one below."));
    for (const it of items) {
      listCard.appendChild(row(it.name, {
        sub: it.exec,
        switch: it.enabled,
        onToggle: (want) => invoke("startup_toggle", { file: it.file, enabled: want }),
        action: "Remove",
        onClick: async (e) => {
          const res = await modal({
            title: `Stop launching “${it.name}” at login?`,
            confirm: "Delete",
            danger: true,
          });
          if (!res) return;
          await invoke("startup_remove", { file: it.file });
          render();
        },
      }));
    }
  };
  await render();

  const add = el("button", "primary", "Add startup app");
  add.addEventListener("click", async () => {
    const res = await modal({
      title: "Add startup app",
      fields: [
        { placeholder: "Name (e.g. Spotify)" },
        { placeholder: "Command (e.g. spotify)" },
      ],
      confirm: "Add",
    });
    if (!res || !res[0] || !res[1]) return;
    await invoke("startup_add", { name: res[0], exec: res[1] });
    render();
  });
  body.appendChild(add);
}

// ── boot ──────────────────────────────────────────────────────────────────────

async function init() {
  buildSidebar();

  // user card
  try {
    const u = await invoke("get_user_info");
    $("#user-name").textContent = u.name;
    $("#user-host").textContent = u.host;
    if (u.avatar) {
      const img = new Image();
      img.onload = () => {
        $("#user-avatar").style.backgroundImage = `url(${convertFileSrc(u.avatar)})`;
        $("#user-avatar").textContent = "";
      };
      img.src = convertFileSrc(u.avatar);
    } else {
      $("#user-avatar").textContent = (u.name[0] || "?").toUpperCase();
    }
  } catch {
    $("#user-avatar").textContent = "?";
  }

  // search filter
  $("#search").addEventListener("input", (e) => {
    const q = e.target.value.trim().toLowerCase();
    document.querySelectorAll(".nav-group").forEach((g) => {
      let any = false;
      g.querySelectorAll(".nav-item").forEach((n) => {
        const show = !q || n.dataset.name.toLowerCase().includes(q);
        n.classList.toggle("hidden", !show);
        any = any || show;
      });
      g.style.display = any ? "" : "none";
    });
  });

  select("Network");
}

init();
