// WortBar for Windows: a system-tray dictionary for learning German.
// Main process: tray icon, Ctrl+Alt+W shortcut, the lookup panel, the word of the day window,
// settings, networking (with a proper User-Agent, which Wikimedia requires) and updates from GitHub.
'use strict';
const { app, BrowserWindow, Tray, Menu, globalShortcut, ipcMain, nativeImage, nativeTheme, screen, shell,
  clipboard, net, powerMonitor } = require('electron');
const path = require('path');
const fs = require('fs');
const os = require('os');
const crypto = require('crypto');
const { spawn } = require('child_process');

const REPO = 'thompsonbobxc/WortBar';            // Windows releases are tagged win-vX.Y in this repository
const SHORTCUT = 'Control+Alt+W';
const UA = `WortBar/${app.getVersion()} (Windows tray dictionary for German learners)`;
const SNAPSHOT = process.env.WORTBAR_SNAPSHOT;   // testing aid: look something up, save a picture, quit

let tray = null, panel = null, daily = null;
let anchor = { vertical: 'bottom', horizontal: 'right', area: null };

if (!SNAPSHOT && !app.requestSingleInstanceLock()) app.quit();
app.setAppUserModelId('com.thompsonbobxc.wortbar');

// ───────────── Settings (a small JSON file in %APPDATA%\WortBar) ─────────────

const settingsFile = () => path.join(app.getPath('userData'), 'settings.json');
let settings = {};
function loadSettings() {
  try { settings = JSON.parse(fs.readFileSync(settingsFile(), 'utf8')); } catch (e) { settings = {}; }
}
function saveSettings() {
  try {
    fs.mkdirSync(path.dirname(settingsFile()), { recursive: true });
    fs.writeFileSync(settingsFile(), JSON.stringify(settings, null, 1));
  } catch (e) { console.error('Could not save settings', e); }
}

// ───────────── Windows ─────────────

const bg = () => (nativeTheme.shouldUseDarkColors ? '#202020' : '#f3f3f3');

function createPanel() {
  panel = new BrowserWindow({
    width: 440, height: 360, show: false, frame: false, resizable: false, maximizable: false, minimizable: false,
    fullscreenable: false, skipTaskbar: true, alwaysOnTop: true, backgroundColor: bg(), title: 'WortBar',
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, sandbox: true, spellcheck: false },
  });
  panel.setMenu(null);
  panel.loadFile(path.join(__dirname, 'src', 'index.html'));
  panel.on('blur', () => { if (!SNAPSHOT && !panel.webContents.isDevToolsOpened()) panel.hide(); });
  panel.webContents.setWindowOpenHandler(({ url }) => { openExternal(url); return { action: 'deny' }; });
  panel.webContents.on('will-navigate', (e) => e.preventDefault());
}

/** Works out which screen corner to open in: next to the taskbar, where the tray icon is. */
function computeAnchor(point) {
  const display = screen.getDisplayNearestPoint(point || screen.getCursorScreenPoint());
  const b = display.bounds, w = display.workArea;
  const a = { vertical: 'bottom', horizontal: 'right', area: w };
  if (w.y > b.y) a.vertical = 'top';                          // taskbar at the top
  if (w.x > b.x) { a.horizontal = 'left'; }                    // taskbar on the left
  if (point && w.width === b.width && w.height === b.height) { // auto-hidden taskbar: use the tray's side
    a.vertical = point.y < b.y + b.height / 2 ? 'top' : 'bottom';
    a.horizontal = point.x < b.x + b.width / 2 ? 'left' : 'right';
  }
  return a;
}

function placePanel(height) {
  const area = anchor.area || screen.getPrimaryDisplay().workArea;
  const [width, current] = panel.getSize();
  const h = Math.max(160, Math.min(Math.round(height || current), area.height - 24));
  const x = anchor.horizontal === 'right' ? area.x + area.width - width - 12 : area.x + 12;
  const y = anchor.vertical === 'bottom' ? area.y + area.height - h - 12 : area.y + 12;
  panel.setBounds({ x, y, width, height: h });
}

function showPanel(fromTray) {
  if (!panel) return;
  const point = fromTray && tray ? (() => { const r = tray.getBounds(); return { x: r.x + r.width / 2, y: r.y + r.height / 2 }; })() : null;
  anchor = computeAnchor(point);
  placePanel();
  panel.show();
  panel.focus();
  panel.webContents.send('panel:shown');
  checkForUpdateIfDue();
}

function togglePanel(fromTray) {
  if (panel && panel.isVisible()) panel.hide(); else showPanel(fromTray);
}

function showDaily() {
  if (daily && !daily.isDestroyed()) { daily.webContents.reload(); daily.show(); daily.focus(); return; }
  daily = new BrowserWindow({
    width: 460, height: 560, show: false, resizable: false, maximizable: false, minimizable: false, fullscreenable: false,
    title: 'WortBar – Wort des Tages', backgroundColor: bg(), autoHideMenuBar: true, center: true,
    icon: path.join(__dirname, 'build', 'icon.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, sandbox: true, spellcheck: false },
  });
  daily.setMenu(null);
  daily.loadFile(path.join(__dirname, 'src', 'daily.html'));
  daily.once('ready-to-show', () => { daily.center(); daily.show(); });
  daily.webContents.setWindowOpenHandler(({ url }) => { openExternal(url); return { action: 'deny' }; });
  daily.webContents.on('will-navigate', (e) => e.preventDefault());
  settings.dailyShownDate = todayKey(); saveSettings();
}

function todayKey() {
  const d = new Date(), p = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

/** The word of the day pops up the first time the PC is used each day (start, wake, unlock). */
function showDailyIfFirstToday(delayMs = 0) {
  if (settings.dailyShownDate === todayKey()) return;
  setTimeout(() => { if (settings.dailyShownDate !== todayKey()) showDaily(); }, delayMs);
}

function openExternal(url) {
  if (/^https:\/\//i.test(url)) shell.openExternal(url);
}

// ───────────── Tray ─────────────

function trayIcon() {
  const file = path.join(__dirname, 'build', 'tray.png');
  const img = nativeImage.createFromPath(file);
  return img.isEmpty() ? nativeImage.createFromPath(path.join(__dirname, 'build', 'icon.png')).resize({ width: 16 }) : img;
}

function buildTrayMenu() {
  const login = app.getLoginItemSettings().openAtLogin;
  return Menu.buildFromTemplate([
    { label: 'Open WortBar', accelerator: 'Ctrl+Alt+W', click: () => showPanel(true) },
    { label: 'Word of the day', click: () => showDaily() },
    { label: 'Settings…', click: () => { showPanel(true); panel.webContents.send('panel:open', 'settings'); } },
    { type: 'separator' },
    { label: 'Start with Windows', type: 'checkbox', checked: login, click: (item) => setOpenAtLogin(item.checked) },
    { label: update.state === 'available' ? `Update to ${update.version}` : 'Check for updates',
      click: () => (update.state === 'available' ? installUpdate() : checkForUpdate(true).then(() => tray.setContextMenu(buildTrayMenu()))) },
    { type: 'separator' },
    { label: 'Quit WortBar', click: () => app.quit() },
  ]);
}

function createTray() {
  tray = new Tray(trayIcon());
  tray.setToolTip('WortBar – German dictionary (Ctrl+Alt+W)');
  tray.on('click', () => togglePanel(true));
  tray.on('right-click', () => tray.popUpContextMenu(buildTrayMenu()));
  nativeTheme.on('updated', () => tray.setImage(trayIcon()));
}

function setOpenAtLogin(on) {
  if (process.platform !== 'win32') return;
  app.setLoginItemSettings({ openAtLogin: on, args: ['--hidden'] });
}

// ───────────── Networking for the app window ─────────────

ipcMain.handle('http:get', async (_e, url) => {
  if (!/^https:\/\//.test(url)) return { ok: false, status: 0, text: '' };
  try {
    const r = await net.fetch(url, { headers: { 'User-Agent': UA } });
    return { ok: r.ok, status: r.status, text: await r.text() };
  } catch (e) { return { ok: false, status: 0, text: String(e.message || e) }; }
});

ipcMain.handle('http:post', async (_e, url, body, contentType) => {
  if (!/^https:\/\//.test(url)) return { status: 0, url, text: '' };
  try {
    const r = await net.fetch(url, { method: 'POST', body, headers: { 'Content-Type': contentType, 'User-Agent': UA }, redirect: 'follow' });
    return { status: r.status, url: r.url, text: await r.text() };
  } catch (e) { return { status: 0, url, text: '', error: String(e.message || e) }; }
});

// ───────────── Other requests from the windows ─────────────

ipcMain.on('store:get', (e, key) => { e.returnValue = settings[key]; });
ipcMain.on('store:set', (_e, key, value) => { settings[key] = value; saveSettings(); });
ipcMain.on('clipboard:write', (_e, text) => clipboard.writeText(String(text)));
ipcMain.on('open:url', (_e, url) => openExternal(url));
ipcMain.on('panel:hide', () => panel && panel.hide());
ipcMain.on('panel:resize', (_e, height) => { if (panel) placePanel(height); });
// Wider panel for pages with big tables (the adjective endings); back to 440 afterwards.
ipcMain.on('panel:width', (_e, width) => {
  if (!panel) return;
  const area = anchor.area || screen.getPrimaryDisplay().workArea;
  const w = Math.max(440, Math.min(Math.round(width), area.width - 24));
  const [, h] = panel.getSize();
  panel.setSize(w, h);
  placePanel(h);
});
ipcMain.on('daily:show', () => { if (panel) panel.hide(); showDaily(); });
ipcMain.on('daily:resize', (_e, height) => {
  if (!daily || daily.isDestroyed()) return;
  const [w] = daily.getContentSize();
  daily.setContentSize(w, Math.min(Math.round(height), screen.getPrimaryDisplay().workArea.height - 60));
});
ipcMain.on('daily:close', () => daily && !daily.isDestroyed() && daily.close());
ipcMain.on('daily:lookup', (_e, text) => {
  if (daily && !daily.isDestroyed()) daily.close();
  showPanel(false);
  panel.webContents.send('panel:lookup', String(text));
});
ipcMain.on('app:quit', () => app.quit());
ipcMain.on('app:setLogin', (_e, on) => setOpenAtLogin(!!on));
ipcMain.on('app:info', (e) => {
  e.returnValue = { version: app.getVersion(), platform: process.platform, repo: REPO,
    openAtLogin: process.platform === 'win32' && app.getLoginItemSettings().openAtLogin, shortcut: 'Ctrl+Alt+W' };
});
ipcMain.on('update:check', () => checkForUpdate(true));
ipcMain.on('update:install', () => installUpdate());
ipcMain.on('update:get', (e) => { e.returnValue = publicUpdate(); });

// ───────────── Updates from GitHub (releases tagged win-vX.Y with a WortBar-Setup-X.Y.exe) ─────────────

const update = { state: 'idle', version: null, asset: null, message: '', lastCheck: 0 };
const publicUpdate = () => ({ state: update.state, version: update.version, message: update.message });
function setUpdate(state, extra = {}) {
  Object.assign(update, { state, message: '' }, extra);
  for (const w of [panel, daily]) if (w && !w.isDestroyed()) w.webContents.send('update:state', publicUpdate());
}

function checkForUpdateIfDue() {
  if (Date.now() - update.lastCheck > 6 * 3600 * 1000) checkForUpdate(false);
}

async function checkForUpdate(userInitiated) {
  if (update.state === 'downloading') return;
  update.lastCheck = Date.now();
  if (userInitiated) setUpdate('checking');
  try {
    const r = await net.fetch(`https://api.github.com/repos/${REPO}/releases?per_page=30`,
      { headers: { 'User-Agent': UA, Accept: 'application/vnd.github+json' } });
    if (!r.ok) throw new Error('GitHub answered with error ' + r.status + '.');
    const releases = (await r.json()).filter((x) => !x.draft && !x.prerelease && /^win-v/i.test(x.tag_name));
    const versionOf = (x) => x.tag_name.replace(/^win-v/i, '');
    releases.sort((a, b) => (isNewer(versionOf(a), versionOf(b)) ? -1 : 1));
    const latest = releases[0];
    const asset = latest && latest.assets.find((a) => /\.exe$/i.test(a.name));
    if (latest && asset && isNewer(versionOf(latest), app.getVersion())) {
      setUpdate('available', { version: versionOf(latest), asset });
    } else {
      setUpdate(userInitiated ? 'upToDate' : 'idle');
    }
  } catch (e) {
    setUpdate(userInitiated ? 'failed' : 'idle', { message: userInitiated ? String(e.message || e) : '' });
  }
}

function isNewer(a, b) {
  const pa = a.split('.').map((x) => parseInt(x, 10) || 0), pb = b.split('.').map((x) => parseInt(x, 10) || 0);
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) if ((pa[i] || 0) !== (pb[i] || 0)) return (pa[i] || 0) > (pb[i] || 0);
  return false;
}

/** Downloads the installer, checks it against the SHA-256 that GitHub publishes, then runs it silently. */
async function installUpdate() {
  if (update.state !== 'available' || !update.asset) return;
  const { asset, version } = update;
  const expected = (asset.digest || '').startsWith('sha256:') ? asset.digest.slice(7).toLowerCase() : null;
  if (!expected) { setUpdate('failed', { message: 'GitHub gave no checksum for the download, so it was not installed.' }); return; }
  setUpdate('downloading', { version, asset });
  try {
    const r = await net.fetch(asset.browser_download_url, { headers: { 'User-Agent': UA } });
    if (!r.ok) throw new Error('Download failed (' + r.status + ').');
    const buf = Buffer.from(await r.arrayBuffer());
    const actual = crypto.createHash('sha256').update(buf).digest('hex');
    if (actual !== expected) throw new Error('The download did not match its checksum, so it was not installed.');
    if (process.platform !== 'win32') throw new Error('Updates install on Windows only.');
    const file = path.join(os.tmpdir(), `WortBar-Setup-${version}.exe`);
    fs.writeFileSync(file, buf);
    // /S = silent install for the current user; --force-run starts WortBar again afterwards.
    spawn(file, ['/S', '--force-run'], { detached: true, stdio: 'ignore' }).unref();
    setTimeout(() => app.quit(), 300);
  } catch (e) {
    setUpdate('failed', { message: String(e.message || e), version, asset });
  }
}

// ───────────── Start-up ─────────────

app.whenReady().then(() => {
  loadSettings();
  createPanel();

  if (SNAPSHOT) return runSnapshot();

  createTray();
  if (!globalShortcut.register(SHORTCUT, () => togglePanel(false))) console.error('Ctrl+Alt+W is used by another app');

  // First run on Windows: start with Windows, so the word of the day appears each morning.
  if (!settings.firstRunDone) {
    settings.firstRunDone = true; saveSettings();
    setOpenAtLogin(true);
  }

  const startedAtLogin = process.argv.includes('--hidden');
  if (settings.dailyShownDate !== todayKey()) showDailyIfFirstToday(startedAtLogin ? 3000 : 600);
  else if (!startedAtLogin) panel.once('ready-to-show', () => showPanel(true));
  if (!startedAtLogin && settings.dailyShownDate !== todayKey()) { /* the daily window opens instead */ }

  for (const ev of ['resume', 'unlock-screen', 'user-did-become-active']) {
    powerMonitor.on(ev, () => showDailyIfFirstToday(2000));
  }
  setTimeout(() => checkForUpdate(false), 5000);
  setInterval(checkForUpdateIfDue, 3600 * 1000);
});

app.on('second-instance', () => showPanel(true));
app.on('window-all-closed', (e) => e.preventDefault && e.preventDefault());   // keep running in the tray
app.on('will-quit', () => globalShortcut.unregisterAll());

// ───────────── Testing aid ─────────────
// WORTBAR_SNAPSHOT="Haus" WORTBAR_SNAPSHOT_OUT=out.png [WORTBAR_SNAPSHOT_VIEW=tenses|cases|dictionary|settings|daily] electron .

function runSnapshot() {
  const out = process.env.WORTBAR_SNAPSHOT_OUT || path.join(os.tmpdir(), 'wortbar-snapshot.png');
  const view = process.env.WORTBAR_SNAPSHOT_VIEW || 'main';
  const capture = async (win) => {
    await new Promise((r) => setTimeout(r, 400));
    const img = await win.webContents.capturePage();
    fs.writeFileSync(out, img.toPNG());
    console.log('snapshot saved', out, img.getSize());
    app.exit(0);
  };
  setTimeout(() => { console.error('snapshot timed out'); app.exit(1); }, 90000);
  if (view === 'daily') {
    showDaily();
    daily.webContents.once('did-finish-load', () => setTimeout(() => capture(daily), 800));
    return;
  }
  anchor = computeAnchor(null);
  ipcMain.once('snapshot:ready', () => capture(panel));
  panel.once('ready-to-show', () => {
    placePanel(); panel.showInactive();
    panel.webContents.send('snapshot:run', SNAPSHOT, view);
  });
}
