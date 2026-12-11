'use strict';

const { app, BrowserWindow, screen, session } = require('electron');
const { spawn } = require('node:child_process');
const path = require('node:path');
const readline = require('node:readline');

const python = path.join(__dirname, '.venv', 'Scripts', 'python.exe');
const partition = 'quest-video';
app.setPath('userData', path.join(app.getPath('appData'), 'Jarvis WoW Quest Video'));
app.disableHardwareAcceleration();

const isYouTube = (address) => {
  try {
    const url = new URL(address);
    return url.protocol === 'https:' &&
      ['www.youtube.com', 'youtube.com', 'm.youtube.com', 'youtu.be'].includes(url.hostname);
  } catch { return false; }
};

let gameRegion = null;
let pane = null;
let watcher = null;
let hideTimer = null;

function reconcileVisibility() {
  clearTimeout(hideTimer);
  if (gameRegion || !pane || pane.isFocused()) return;
  hideTimer = setTimeout(() => {
    if (pane && !gameRegion && !pane.isFocused()) pane.hide();
  }, 900);
}


function position(region) {
  const start = screen.screenToDipPoint({ x: region.left, y: region.top });
  const end = screen.screenToDipPoint({ x: region.left + region.width, y: region.top + region.height });
  const width = Math.max(300, Math.min(860, end.x - start.x - 36));
  const height = Math.max(220, Math.min(580, end.y - start.y - 48));
  return { x: end.x - width - 18, y: start.y + 24, width, height };
}

function openQuest(message) {
  if (!message.region || !isYouTube(message.url)) return;
  console.info('WoW quest video requested:', message.quest);
  if (!pane) {
    pane = new BrowserWindow({
      ...position(message.region), title: 'QuestTube by Luttinen', show: false,
      alwaysOnTop: true, skipTaskbar: true, autoHideMenuBar: true, backgroundColor: '#171717',
      webPreferences: { partition, sandbox: true, contextIsolation: true, nodeIntegration: false }
    });
    pane.on('page-title-updated', (event) => event.preventDefault());
    pane.on('closed', () => { pane = null; });
    pane.on('blur', reconcileVisibility);
    pane.webContents.setWindowOpenHandler(({ url }) => {
      if (isYouTube(url)) pane.loadURL(url).catch(() => {});
      return { action: 'deny' };
    });
    pane.webContents.on('will-navigate', (event, url) => {
      if (!isYouTube(url)) event.preventDefault();
    });
    pane.webContents.on('will-redirect', (event, url) => {
      if (!isYouTube(url)) event.preventDefault();
    });
  }
  pane.setBounds(position(message.region));
  pane.setTitle('QuestTube by Luttinen ' + message.quest);
  clearTimeout(hideTimer);
  pane.setAlwaysOnTop(true, 'screen-saver');
  pane.show();
  pane.moveTop();
  pane.focus();
  pane.loadURL(message.url).catch((err) => {
    if (pane && err.code !== 'ERR_ABORTED') {
      console.error('WoW quest video failed:', err.code || err.message);
      pane.setTitle('QuestTube – YouTuben lataus epäonnistui');
    }
  });
}

function handle(message) {
  if (message.kind === 'quest') {
    openQuest(message);
  } else if (message.kind === 'foreground') {
    gameRegion = message.region;
    if (pane && gameRegion) {
      pane.setBounds(position(gameRegion));
      if (!pane.isVisible()) pane.showInactive();
    }
    reconcileVisibility();
  }
}

if (!app.requestSingleInstanceLock()) {
  app.quit();
} else {
  app.on('window-all-closed', () => {});
  app.on('before-quit', () => watcher?.kill());
  app.whenReady().then(() => {
    const isolated = session.fromPartition(partition);
    isolated.setPermissionRequestHandler((_contents, _permission, callback) => callback(false));
    isolated.on('will-download', (event) => event.preventDefault());
    isolated.setPermissionCheckHandler(() => false);
    watcher = spawn(python, ['-u', path.join(__dirname, 'watch.py')], {
      windowsHide: true, stdio: ['ignore', 'pipe', 'inherit']
    });
    readline.createInterface({ input: watcher.stdout }).on('line', (line) => {
      try { handle(JSON.parse(line)); } catch (err) { console.error(err); }
    });
    watcher.on('error', (err) => { console.error(err); app.quit(); });
    watcher.on('exit', () => app.quit());
  });
}
