/* Omni OS — New Tab Page */

'use strict';

// ── Clock ──────────────────────────────────────────────────────────────────

const clockEl = document.getElementById('clock');
const dateEl  = document.getElementById('date');

const DAY_NAMES   = ['Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday'];
const MONTH_NAMES = ['January','February','March','April','May','June',
                     'July','August','September','October','November','December'];

function updateClock() {
  const now = new Date();
  let h = now.getHours(), m = now.getMinutes();
  const ampm = h >= 12 ? 'PM' : 'AM';
  h = h % 12 || 12;
  clockEl.textContent = `${h}:${String(m).padStart(2, '0')} ${ampm}`;
  dateEl.textContent  = `${DAY_NAMES[now.getDay()]}, ${MONTH_NAMES[now.getMonth()]} ${now.getDate()}`;
}

updateClock();
setInterval(updateClock, 1000);

// ── Background canvas — subtle animated gradient ───────────────────────────

const canvas = document.getElementById('bgCanvas');
const ctx    = canvas.getContext('2d');

let W, H, tick = 0;

function resizeCanvas() {
  W = canvas.width  = window.innerWidth;
  H = canvas.height = window.innerHeight;
}

function drawBg() {
  tick += 0.003;

  ctx.clearRect(0, 0, W, H);
  ctx.fillStyle = '#0d0d0f';
  ctx.fillRect(0, 0, W, H);

  // Two slow-moving radial glows
  const glows = [
    { x: W * (0.3 + Math.sin(tick)       * 0.15), y: H * (0.35 + Math.cos(tick * 0.7) * 0.12), r: W * 0.38, color: 'rgba(91,141,238,0.055)' },
    { x: W * (0.7 + Math.cos(tick * 0.8) * 0.14), y: H * (0.60 + Math.sin(tick * 0.9) * 0.10), r: W * 0.32, color: 'rgba(168,113,255,0.04)'  },
  ];

  glows.forEach(g => {
    const grad = ctx.createRadialGradient(g.x, g.y, 0, g.x, g.y, g.r);
    grad.addColorStop(0,   g.color);
    grad.addColorStop(1,   'transparent');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, W, H);
  });

  requestAnimationFrame(drawBg);
}

resizeCanvas();
window.addEventListener('resize', resizeCanvas);
drawBg();

// ── Search ─────────────────────────────────────────────────────────────────

const searchForm  = document.getElementById('searchForm');
const searchInput = document.getElementById('searchInput');
const searchHint  = document.getElementById('searchHint');

// Show Enter hint when typing
searchInput.addEventListener('input', () => {
  searchHint.textContent = searchInput.value.trim() ? '↵ Search' : '';
});

searchForm.addEventListener('submit', e => {
  e.preventDefault();
  const q = searchInput.value.trim();
  if (!q) return;

  // If it looks like a URL, navigate directly; otherwise search
  const isUrl = /^(https?:\/\/|localhost|\w+\.\w{2,}(\/|$))/.test(q);
  const url   = isUrl
    ? (q.startsWith('http') ? q : `https://${q}`)
    : `https://www.google.com/search?q=${encodeURIComponent(q)}`;

  window.location.href = url;
});

// ── Shortcuts ──────────────────────────────────────────────────────────────

const grid         = document.getElementById('shortcutsGrid');
const addBtn       = document.getElementById('addShortcutBtn');
const overlay      = document.getElementById('modalOverlay');
const modalName    = document.getElementById('modalName');
const modalUrl     = document.getElementById('modalUrl');
const modalCancel  = document.getElementById('modalCancel');
const modalSave    = document.getElementById('modalSave');

const DEFAULT_SHORTCUTS = [
  { title: 'YouTube',  url: 'https://youtube.com'  },
  { title: 'GitHub',   url: 'https://github.com'   },
  { title: 'Gmail',    url: 'https://mail.google.com' },
  { title: 'Maps',     url: 'https://maps.google.com' },
  { title: 'Figma',    url: 'https://figma.com'    },
  { title: 'Notion',   url: 'https://notion.so'    },
];

let shortcuts = [];

function loadShortcuts() {
  if (typeof chrome !== 'undefined' && chrome.storage) {
    chrome.storage.local.get(['shortcuts'], result => {
      if (result.shortcuts && result.shortcuts.length) {
        shortcuts = result.shortcuts;
      } else {
        // First run: seed from topSites
        seedFromTopSites();
        return;
      }
      renderShortcuts();
    });
  } else {
    // Dev fallback
    shortcuts = DEFAULT_SHORTCUTS;
    renderShortcuts();
  }
}

function seedFromTopSites() {
  if (typeof chrome !== 'undefined' && chrome.topSites) {
    chrome.topSites.get(sites => {
      shortcuts = sites.slice(0, 8).map(s => ({ title: s.title, url: s.url }));
      if (!shortcuts.length) shortcuts = DEFAULT_SHORTCUTS;
      saveAndRender();
    });
  } else {
    shortcuts = DEFAULT_SHORTCUTS;
    renderShortcuts();
  }
}

function saveAndRender() {
  if (typeof chrome !== 'undefined' && chrome.storage) {
    chrome.storage.local.set({ shortcuts });
  }
  renderShortcuts();
}

function getFavicon(url) {
  try {
    const origin = new URL(url).origin;
    return `https://www.google.com/s2/favicons?domain=${origin}&sz=64`;
  } catch {
    return null;
  }
}

function getInitial(title) {
  return (title || '?').charAt(0).toUpperCase();
}

function getAccentColor(title) {
  const colors = ['#5b8dee','#ff7ab2','#30d158','#ffd60a','#ff453a','#dabaff','#5dd8ff','#ffa14f'];
  let hash = 0;
  for (const c of title) hash = (hash * 31 + c.charCodeAt(0)) & 0xffffffff;
  return colors[Math.abs(hash) % colors.length];
}

function createShortcutEl(item, index) {
  const a = document.createElement('a');
  a.className   = 'shortcut';
  a.href        = item.url;
  a.title       = item.title;
  a.target      = '_self';

  const iconWrap = document.createElement('div');
  iconWrap.className = 'shortcut-icon';

  // Try favicon; fall back to colored initial
  const img = document.createElement('img');
  img.src = getFavicon(item.url) || '';
  img.alt = '';
  img.onerror = () => {
    img.style.display = 'none';
    const letter = document.createElement('span');
    letter.className   = 'shortcut-letter';
    letter.textContent = getInitial(item.title);
    letter.style.color = getAccentColor(item.title);
    iconWrap.appendChild(letter);
  };

  // Remove button
  const removeBtn = document.createElement('button');
  removeBtn.className   = 'shortcut-remove';
  removeBtn.textContent = '×';
  removeBtn.title       = 'Remove';
  removeBtn.addEventListener('click', e => {
    e.preventDefault();
    e.stopPropagation();
    shortcuts.splice(index, 1);
    saveAndRender();
  });

  iconWrap.appendChild(img);
  iconWrap.appendChild(removeBtn);

  const label = document.createElement('span');
  label.className   = 'shortcut-label';
  label.textContent = item.title;

  a.appendChild(iconWrap);
  a.appendChild(label);
  return a;
}

function renderShortcuts() {
  grid.innerHTML = '';
  shortcuts.forEach((item, i) => {
    grid.appendChild(createShortcutEl(item, i));
  });
}

// ── Add shortcut modal ─────────────────────────────────────────────────────

addBtn.addEventListener('click', () => {
  modalName.value = '';
  modalUrl.value  = '';
  overlay.classList.add('visible');
  modalName.focus();
});

modalCancel.addEventListener('click', closeModal);
overlay.addEventListener('click', e => { if (e.target === overlay) closeModal(); });

document.addEventListener('keydown', e => {
  if (e.key === 'Escape') closeModal();
});

function closeModal() {
  overlay.classList.remove('visible');
}

modalSave.addEventListener('click', addShortcut);
document.addEventListener('keydown', e => {
  if (e.key === 'Enter' && overlay.classList.contains('visible')) addShortcut();
});

function addShortcut() {
  let title = modalName.value.trim();
  let url   = modalUrl.value.trim();
  if (!url) return;
  if (!url.startsWith('http')) url = `https://${url}`;
  if (!title) {
    try { title = new URL(url).hostname.replace(/^www\./, ''); } catch { title = url; }
  }
  shortcuts.push({ title, url });
  saveAndRender();
  closeModal();
}

// ── Init ───────────────────────────────────────────────────────────────────

loadShortcuts();
