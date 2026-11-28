// Windows XP style for our Plasma shell — design document as code.
//
// Builds on the vanilla XP components (xp.js). Adds the light/dark switch
// for every colour scheme, our style picker, all kinds of Plasma
// notifications as XP tray balloons, notification history, OSD and apps.

import * as X from './xp.js';
import {wrap, splitPreview, STYLES, NOTIFICATIONS, PLASMA_SCREEN, plasmaScenes} from './common.js';

const {BASE, M, P, ic, text} = X;
const FONT = '11px Tahoma', BOLD = 'bold 11px Tahoma';

// ---------- notifications ----------
const APP_ICON = {Telegram: 279, Discover: 47, Dolphin: 4, Power: 200, Spectacle: 226};

function balloonBox(R, x, y, w, h, stem) {
  // XP balloons are drawn by the system, not the theme: pale yellow
  // (#ffffe1, the "info background" colour) with a black border and a stem.
  const c = R.ctx, bg = R.dark ? '#2a2a2e' : '#ffffe1', line = R.dark ? '#7a7a7a' : '#000000';
  c.save();
  c.shadowColor = 'rgba(0,0,0,0.3)'; c.shadowBlur = 5; c.shadowOffsetX = 2; c.shadowOffsetY = 2;
  c.beginPath(); c.roundRect(x, y, w, h, 7);
  if (stem) { c.moveTo(x + w - 60, y + h); c.lineTo(x + w - 40, y + h + 16); c.lineTo(x + w - 40, y + h); }
  c.fillStyle = bg; c.fill(); c.restore();
  c.strokeStyle = line; c.lineWidth = 1;
  c.beginPath(); c.roundRect(x + .5, y + .5, w - 1, h - 1, 7); c.stroke();
  if (stem) {
    c.fillStyle = bg; c.fillRect(x + w - 59, y + h - 1, 18, 2);
    c.beginPath(); c.moveTo(x + w - 59.5, y + h - .5); c.lineTo(x + w - 39.5, y + h + 15.5); c.lineTo(x + w - 39.5, y + h - .5); c.stroke();
  }
}

async function progressBar(R, x, y, w, h, value) {
  await R.themed('Progress', 1, 0, x, y, w, h);
  // Green chunks: PROGRESSCHUNKSIZE / PROGRESSSPACESIZE from the theme.
  const g = R.T.data.Progress?.[0]?.[0] || {}, chunk = g.PROGRESSCHUNKSIZE || 6, space = g.PROGRESSSPACESIZE || 2;
  const end = x + 3 + Math.round((w - 6) * value / 100);
  for (let cx = x + 3; cx + chunk <= end; cx += chunk + space) await R.themed('Progress', 3, 0, cx, y + 2, chunk, h - 4);
}

export async function notification(R, x, y, w, n, o = {}) {
  const p = P(R), c = R.ctx, pad = 10, textW = w - 2 * pad;
  const body = wrap(c, n.body, FONT, textW);
  let h = pad + 20 + body.length * 14 + pad + 4;
  if (n.progress != null) h += 40;
  if (n.actions) h += 36;
  if (n.reply) h += 32;
  if (n.image) h += 86;
  balloonBox(R, x, y, w, h, o.stem);
  await ic(R, APP_ICON[n.app] || 4, 16, x + pad, y + pad);
  const tcol = n.critical ? (R.dark ? '#ff8a8a' : '#c00000') : p.text;
  text(R, n.title, x + pad + 22, y + pad + 8, {font: BOLD, color: tcol});
  if (n.time) text(R, n.time, x + w - pad - 22, y + pad + 8, {color: p.subtext, align: 'right'});
  await R.themed('Tooltip', 5, 0, x + w - pad - 14, y + pad, 14, 14, {frame: o.closeHot ? 2 : 1});
  let cy = y + pad + 24;
  text(R, n.app, x + pad, cy, {color: p.subtext});
  cy += 14;
  for (const line of body) { text(R, line, x + pad, cy, {color: p.text}); cy += 14; }
  if (n.image) { cy += 4; await R.picture(`${BASE}/bliss-thumb.jpg`, x + pad, cy, 130, 76); R.rect(x + pad, cy, 130, 76, null, '#000'); cy += 82; }
  if (n.progress != null) {
    cy += 6;
    await progressBar(R, x + pad, cy, w - 2 * pad, 16, n.progress);
    text(R, n.detail, x + pad, cy + 26, {color: p.subtext});
    cy += 34;
  }
  if (n.actions) {
    cy += 4;
    let bx = x + pad;
    for (const [i, a] of n.actions.entries()) {
      c.font = FONT; const bw = Math.max(75, c.measureText(a).width + 20);
      await R.themed('Button', 1, 0, bx, cy, bw, 23, {frame: i === 0 ? 5 : 1});
      text(R, a, bx + bw / 2, cy + 12, {align: 'center', color: '#000'});
      bx += bw + 6;
    }
    cy += 32;
  }
  if (n.reply) {
    cy += 2;
    R.rect(x + pad, cy, w - 2 * pad - 80, 21, R.dark ? '#1c1d20' : '#ffffff', '#7f9db9');
    text(R, 'Ответить…', x + pad + 4, cy + 11, {color: p.subtext});
    await R.themed('Button', 1, 0, x + w - pad - 75, cy, 75, 21, {frame: 1});
    text(R, 'Send', x + w - pad - 37, cy + 11, {align: 'center', color: '#000'});
  }
  return h;
}

async function notificationStack(R, list, o = {}) {
  const w = 300, x = R.W - w - 16;
  const probe = {...R, ctx: document.createElement('canvas').getContext('2d'), themed: async () => {}, picture: async () => {}, rect() {}, line() {}};
  const hs = [];
  for (const n of list) hs.push(await notification(probe, 0, 0, w, n));
  let bottom = R.H - M.taskbar.height - 20;
  for (let i = list.length - 1; i >= 0; i--) {
    bottom -= hs[i];
    await notification(R, x, bottom, w, list[i], {...o, stem: i === list.length - 1});
    bottom -= 10;
  }
}

async function historyPanel(R) {
  // XP had no notification centre: a task-pane style panel (ExplorerBar).
  const p = P(R), w = 300, h = 420, x = R.W - w - 6, y = R.H - M.taskbar.height - h - 4;
  const eb = R.T.data.ExplorerBar?.[0]?.[0] || {};
  const g = R.ctx.createLinearGradient(0, y, 0, y + h);
  g.addColorStop(0, R.dark ? '#25324a' : (eb.GRADIENTCOLOR1 || '#8caae6'));
  g.addColorStop(1, R.dark ? '#1a2234' : (eb.GRADIENTCOLOR2 || '#6487dc'));
  R.rect(x, y, w, h, g, '#0a246a');
  const groups = [['Telegram', [['Anna', 'Встречаемся в 7 у метро?'], ['Max', 'Скинул файлы в чат']]], ['Discover', [['Доступны обновления', '12 обновлений готовы']]], ['Dolphin', [['Копирование завершено', '3 файла в Documents']]]];
  let gy = y + 12;
  await R.themed('ExplorerBar', 12, 0, x + 12, gy, w - 24, 25);
  text(R, 'Notifications', x + 24, gy + 13, {font: BOLD, color: '#fff'});
  gy += 25;
  R.rect(x + 12, gy, w - 24, 52, R.dark ? '#2a3550' : '#eef3fb');
  await R.themed('Button', 3, 0, x + 22, gy + 10, 13, 13, {frame: 1});
  text(R, 'Do not disturb', x + 42, gy + 16, {color: R.dark ? '#c9d8f5' : '#215dc6'});
  text(R, 'Clear all', x + 42, gy + 36, {color: R.dark ? '#c9d8f5' : '#215dc6'});
  gy += 64;
  for (const [app, items] of groups) {
    await R.themed('ExplorerBar', 8, 0, x + 12, gy, w - 24, 25);
    text(R, app, x + 24, gy + 13, {font: BOLD, color: '#215dc6'});
    gy += 25;
    const bh = items.length * 36 + 8;
    if (R.dark) R.rect(x + 12, gy, w - 24, bh, '#2a3550');
    else await R.themed('ExplorerBar', 5, 0, x + 12, gy, w - 24, bh);
    let iy = gy + 8;
    for (const [t, b] of items) {
      text(R, t, x + 22, iy + 6, {font: BOLD, color: p.placesText});
      text(R, b, x + 22, iy + 21, {color: p.text});
      iy += 36;
    }
    gy += bh + 12;
  }
}

async function volumeOsd(R, value) {
  const w = 240, h = 54, x = (R.W - w) / 2, y = R.H - M.taskbar.height - h - 70;
  await R.themed('Window', 1, 0, x, y, w, 26, {frame: 1, chrome: true});
  R.rect(x, y + 22, w, h - 22, R.dark ? '#2b2c30' : '#ece9d8', '#0831d9');
  text(R, 'Volume', x + 10, y + 13, {font: 'bold 13px "Trebuchet MS"', color: '#fff', shadow: '#0a1883'});
  await ic(R, 277, 16, x + 10, y + 30);
  await progressBar(R, x + 34, y + 30, w - 90, 16, value);
  text(R, `${value}%`, x + w - 12, y + 38, {align: 'right', color: R.dark ? '#e6e6e6' : '#000'});
}

// ---------- style picker ----------
async function stylePicker(R, x, y, w, h, o = {}) {
  const p = P(R), W = M.window;
  await X.windowFrame(R, x, y, w, h, {title: 'Appearance — System Settings', icon: 22});
  const cx = x + W.border, cy = y + W.caption, cw = w - 2 * W.border, ch = h - W.caption - W.border;
  R.rect(cx, cy, cw, ch, p.face);
  // Group box "Windows style" with split previews.
  const gx = cx + 12, gy = cy + 14, gw = cw - 24;
  R.rect(gx, gy, gw, 200, null, R.dark ? '#4a4a4a' : '#d0d0bf');
  R.rect(gx + 8, gy - 7, 98, 14, p.face);
  text(R, 'Windows style', gx + 12, gy, {color: R.dark ? '#7fb2ff' : '#0046d5'});
  const cwd = 180, chh = 112;
  let px = gx + 16;
  for (const s of STYLES) {
    const sel = s.id === 'xp', hot = s.id === o.hot;
    if (sel || hot) R.rect(px - 5, gy + 16, cwd + 10, chh + 34, sel ? p.menuSel : (R.dark ? '#3a3f4a' : '#c1d2ee'));
    await splitPreview(R.ctx, px, gy + 21, cwd, chh, s);
    R.rect(px, gy + 21, cwd, chh, null, '#000');
    text(R, s.name, px + cwd / 2, gy + 21 + chh + 14, {align: 'center', color: sel ? '#fff' : (s.soon ? p.subtext : p.text)});
    px += cwd + 20;
  }
  // Colour scheme and mode.
  let ry = gy + 230;
  text(R, 'Color scheme:', gx, ry, {color: p.text});
  R.rect(gx + 100, ry - 10, 200, 21, R.dark ? '#1c1d20' : '#fff', '#7f9db9');
  const scheme = {blue: 'Default (blue)', olive: 'Olive Green', silver: 'Silver'}[R.variant.split('-')[0]] || 'Default (blue)';
  text(R, scheme, gx + 104, ry, {color: p.text});
  await R.themed('ComboBox', 1, 0, gx + 283, ry - 9, 17, 19, {frame: 1});
  ry += 34;
  text(R, 'Mode:', gx, ry, {color: p.text});
  const modes = [['Light', !R.dark], ['Dark', R.dark], ['Automatic (dark after sunset)', false]];
  let mx = gx + 100;
  for (const [label, on] of modes) {
    await R.themed('Button', 2, 0, mx, ry - 6, 13, 13, {frame: on ? 5 : 1});
    text(R, label, mx + 18, ry, {color: p.text});
    R.ctx.font = FONT; mx += R.ctx.measureText(label).width + 42;
  }
  // Dialog buttons.
  let bx = cx + cw - 3 * 81 - 12;
  for (const b of ['OK', 'Cancel', 'Apply']) {
    await R.themed('Button', 1, 0, bx, cy + ch - 34, 75, 23, {frame: b === 'OK' ? 5 : 1});
    text(R, b, bx + 37, cy + ch - 22, {align: 'center', color: '#000'});
    bx += 81;
  }
}

// ---------- apps ----------
async function appWindow(R, x, y, w, h, o) {
  await X.windowFrame(R, x, y, w, h, o);
  const W = M.window;
  return [x + W.border, y + W.caption, w - 2 * W.border, h - W.caption - W.border];
}

async function terminal(R, x, y, w, h, o = {}) {
  const [cx, cy, cw, ch] = await appWindow(R, x, y, w, h, {title: 'C:\\home\\eliotbyte — Konsole', icon: 3, ...o});
  R.rect(cx, cy, cw, ch, '#000');
  const lines = ['Microsoft Windows XP [Version 5.1.2600]', '(C) Copyright 1985-2001 Microsoft Corp.', '', 'C:\\home\\eliotbyte> dir /w',
    '[aerothemeplasma] [Desktop] [Documents] [Downloads] [Music] [Projects]', '', 'C:\\home\\eliotbyte> _'];
  lines.forEach((l, i) => text(R, l, cx + 6, cy + 12 + i * 15, {font: '13px "Lucida Console", monospace', color: '#c0c0c0'}));
}

async function editor(R, x, y, w, h, o = {}) {
  const p = P(R);
  const [cx, cy, cw, ch] = await appWindow(R, x, y, w, h, {title: 'notes.txt — Kate', icon: 152, ...o});
  R.rect(cx, cy, cw, 20, p.face);
  let mx = cx + 8;
  for (const m of ['File', 'Edit', 'View', 'Tools', 'Settings', 'Help']) { text(R, m, mx, cy + 10, {color: p.text}); R.ctx.font = FONT; mx += R.ctx.measureText(m).width + 14; }
  R.rect(cx, cy + 20, cw, ch - 20, p.window, '#7f9db9');
  ['Список дел', '', '- тёмные обои для XP ✔', '- облачка уведомлений', '- выбор стиля с превью'].forEach((l, i) =>
    text(R, l, cx + 6, cy + 34 + i * 16, {font: '13px "Lucida Console", monospace', color: p.text}));
}

// ---------- scenes ----------
const extra = [
  {id: 'style-picker', title: 'Выбор стиля',
    notes: '<b>Выбор стиля в духе диалога XP.</b> Превью пополам (светлая / тёмная), выбор цветовой схемы Luna и режим: светлый, тёмный, автоматический.',
    async draw(R) { await X.desktop(R); await stylePicker(R, 80, 60, 860, 470, {hot: 'win7'}); await X.taskbar(R, {tasks: [{title: 'Appearance', icon: 22, active: true}]}); }},
  {id: 'notifications', title: 'Уведомления',
    notes: '<b>Уведомления в виде «облачков» XP</b> (жёлтые, с хвостиком к трею у нижнего). Сверху вниз: копирование с зелёными «кубиками» прогресса из темы, кнопки действий, ответ в уведомлении, критическое.',
    async draw(R) { await X.desktop(R); await X.taskbar(R); await notificationStack(R, [NOTIFICATIONS.progress, NOTIFICATIONS.actions, NOTIFICATIONS.message, NOTIFICATIONS.critical]); }},
  {id: 'notification-image', title: 'Уведомление с картинкой',
    notes: 'Облачко с картинкой и наведением на крестик (кадры BALLOONCLOSE из темы).',
    async draw(R) { await X.desktop(R); await X.taskbar(R); await notificationStack(R, [NOTIFICATIONS.image], {closeHot: true}); }},
  {id: 'notification-history', title: 'История уведомлений',
    notes: 'В XP центра уведомлений не было — история оформлена как панель задач Проводника (группы ExplorerBar).',
    async draw(R) { await X.desktop(R); await X.taskbar(R); await historyPanel(R); }},
  {id: 'osd', title: 'Индикатор громкости',
    notes: 'Индикатор громкости: маленькое окно с заголовком Luna и зелёной полосой прогресса.',
    async draw(R) { await X.desktop(R); await X.taskbar(R); await volumeOsd(R, 72); }},
  {id: 'apps', title: 'Приложения',
    notes: 'Konsole в виде командной строки XP и Kate в виде «Блокнота».',
    async draw(R) {
      await X.desktop(R);
      await terminal(R, 40, 40, 620, 380, {active: false});
      await editor(R, 330, 230, 620, 380);
      await X.taskbar(R, {tasks: [{title: 'Konsole', icon: 3}, {title: 'notes.txt — Kate', icon: 152, active: true}]});
    }},
];

// ---------- screens XP never had, designed in its style ----------
const T = M.taskbar;
const taskX = i => T.button.x + i * (T.button.w + T.button.gap);

// Task preview: small Luna caption with the title, the window below.
async function thumbnail(R, i, title, icon, draw, size) {
  const w = 220, ih = 140, h = 22 + ih + 8, x = Math.max(4, taskX(i)), y = R.H - T.height - h - 4;
  R.ctx.save(); R.ctx.shadowColor = 'rgba(0,0,0,0.35)'; R.ctx.shadowBlur = 5; R.ctx.shadowOffsetX = 2; R.ctx.shadowOffsetY = 2;
  R.rect(x, y, w, h, P(R).face); R.ctx.restore();
  await R.themed('Window', 2, 0, x, y, w, 22, {frame: 1, chrome: true});
  await ic(R, icon, 16, x + 4, y + 3);
  text(R, title, x + 24, y + 11, {font: 'bold 11px Tahoma', color: '#fff', shadow: '#0a1883'});
  await R.themed('Window', 18, 0, x + w - 20, y + 3, 16, 16, {frame: 2, chrome: true});
  R.rect(x, y, w, h, null, '#0831d9');
  const shot = await R.offscreen(size[0], size[1], draw);
  const s = Math.min((w - 12) / size[0], (ih - 4) / size[1]), sw = size[0] * s, sh = size[1] * s;
  R.ctx.drawImage(shot, x + (w - sw) / 2, y + 26 + (ih - 4 - sh) / 2, sw, sh);
}

async function clock(R) {
  const p = P(R), w = 330, h = 250, x = R.W - w - 6, y = R.H - T.height - h - 4;
  R.ctx.save(); R.ctx.shadowColor = 'rgba(0,0,0,0.35)'; R.ctx.shadowBlur = 5; R.ctx.shadowOffsetX = 2; R.ctx.shadowOffsetY = 2;
  R.rect(x, y, w, h, p.face); R.ctx.restore();
  await R.themed('Window', 2, 0, x, y, w, 22, {frame: 1, chrome: true});
  text(R, 'Date and Time', x + 8, y + 11, {font: 'bold 11px Tahoma', color: '#fff', shadow: '#0a1883'});
  R.rect(x, y, w, h, null, '#0831d9');
  text(R, 'Saturday, November 28, 2026', x + 12, y + 38, {color: p.link});
  const gx = x + 12, gy = y + 54, cw = 28;
  R.rect(gx, gy, cw * 7 + 2, 162, p.window, p.border);
  R.rect(gx + 1, gy + 1, cw * 7, 20, R.dark ? '#2f5fb3' : '#316ac5');
  text(R, 'November 2026', gx + cw * 3.5, gy + 11, {align: 'center', color: '#fff', font: 'bold 11px Tahoma'});
  ['S', 'M', 'T', 'W', 'T', 'F', 'S'].forEach((d, k) => text(R, d, gx + 14 + k * cw, gy + 32, {align: 'center', color: p.subtext}));
  for (let k = 0; k < 35; k++) {
    const d = k + 1, cx = gx + 14 + (k % 7) * cw, cy = gy + 52 + Math.floor(k / 7) * 22;
    if (d === 28) R.rect(cx - 12, cy - 9, 24, 18, R.dark ? '#2f5fb3' : '#316ac5');
    text(R, String(d <= 30 ? d : d - 30), cx, cy, {align: 'center', color: d === 28 ? '#fff' : d <= 30 ? p.text : p.subtext});
  }
  text(R, '3:42:07 PM', x + w - 52, y + 120, {align: 'center', color: p.text, font: 'bold 13px Tahoma'});
  text(R, 'Time zone: Moscow', x + w - 52, y + 140, {align: 'center', color: p.subtext});
}

async function deleteDialog(R, x, y) {
  const p = P(R), w = 420, h = 150, W = M.window;
  await X.windowFrame(R, x, y, w, h, {title: 'Confirm File Delete', icon: 32});
  const cx = x + W.border, cy = y + W.caption, cw = w - 2 * W.border, ch = h - W.caption - W.border;
  R.rect(cx, cy, cw, ch, p.face);
  await ic(R, 32, 32, cx + 14, cy + 14);
  text(R, "Are you sure you want to send 'report.doc' to the Recycle Bin?", cx + 60, cy + 30, {color: p.text});
  const bw = 75, by = cy + ch - 34;
  await R.themed('Button', 1, 0, cx + cw / 2 - bw - 4, by, bw, 23, {frame: 5});
  text(R, 'Yes', cx + cw / 2 - bw / 2 - 4, by + 12, {align: 'center', color: '#000'});
  await R.themed('Button', 1, 0, cx + cw / 2 + 4, by, bw, 23, {frame: 1});
  text(R, 'No', cx + cw / 2 + bw / 2 + 4, by + 12, {align: 'center', color: '#000'});
}

const categories = [['Appearance and Themes', '', 270], ['Network and Internet Connections', '', 18], ['Add or Remove Programs', '', 165],
  ['Sounds, Speech, and Audio Devices', '', 277], ['Performance and Maintenance', '', 22], ['Printers and Other Hardware', '', 17],
  ['User Accounts', '', 220], ['Date, Time, Language, and Regional Options', '', 21], ['Accessibility Options', '', 268], ['Security Center', '', 48]];

// The same window placement for every style keeps screens comparable.
const EX = [180, 50, 980, 600];
const xpDraws = {
  desktop: async R => { await X.desktop(R); await X.taskbar(R); },
  'start-hover': async R => { await X.desktop(R); await X.taskbar(R, {start: 1}); },
  start: async R => { await X.desktop(R); await X.taskbar(R, {start: 2}); await X.startMenu(R, {hotPlace: 0}); },
  'desktop-menu': async R => { await X.desktop(R); await X.taskbar(R); await X.contextMenu(R, 560, 240, X.desktopMenu, {hot: 0}); },
  explorer: async R => { await X.desktop(R); await X.explorer(R, ...EX, {tiles: X.docs, selected: 3}); await X.taskbar(R, {tasks: [{title: 'My Documents', icon: 235, active: true}]}); },
  'explorer-hover': async R => { await X.desktop(R); await X.explorer(R, ...EX, {tiles: X.docs, selected: 1, hot: 18}); await X.taskbar(R, {tasks: [{title: 'My Documents', icon: 235, hot: true}]}); },
  'explorer-menu': async R => { await X.desktop(R); await X.explorer(R, ...EX, {tiles: X.docs, selected: 3}); await X.taskbar(R, {tasks: [{title: 'My Documents', icon: 235, active: true}]}); await X.contextMenu(R, 560, 200, X.fileMenu, {hot: 9}); },
  'two-windows': async R => {
    await X.desktop(R);
    await X.explorer(R, 60, 40, 760, 470, {tiles: X.docs, active: false});
    await X.explorer(R, 420, 170, 880, 520, {title: 'Control Panel', icon: 22, tiles: categories});
    await X.taskbar(R, {tasks: [{title: 'My Documents', icon: 235}, {title: 'Control Panel', icon: 22, active: true}]});
  },
  thumbnail: async R => {
    await X.desktop(R); await X.taskbar(R, {tasks: [{title: 'My Documents', icon: 235, hot: true}]});
    await thumbnail(R, 0, 'My Documents', 235, async S => { await X.explorer(S, 0, 0, 980, 600, {tiles: X.docs}); }, [980, 600]);
  },
  jumplist: async R => {
    await X.desktop(R); await X.taskbar(R, {tasks: [{title: 'My Documents', icon: 235, active: true}]});
    await X.contextMenu(R, taskX(0), R.H - T.height - 262, [{text: 'Frequent', header: true}, {text: 'My Documents', icon: 235}, {text: 'Downloads', icon: 4},
      {text: 'My Pictures', icon: 226}, {text: 'Projects', icon: 4}, null, {text: 'Windows Explorer', icon: 235}, {text: 'Unpin from taskbar', icon: 30}, {text: 'Close window'}], {hot: 2});
  },
  clock: async R => { await X.desktop(R); await X.taskbar(R); await clock(R); },
  dialog: async R => {
    await X.desktop(R); await X.explorer(R, ...EX, {tiles: X.docs, selected: 3, active: false});
    await deleteDialog(R, 470, 300); await X.taskbar(R, {tasks: [{title: 'My Documents', icon: 235, active: true}]});
  },
  settings: async R => { await X.desktop(R); await X.explorer(R, ...EX, {title: 'Control Panel', icon: 22, tiles: categories, selected: 0}); await X.taskbar(R, {tasks: [{title: 'Control Panel', icon: 22, active: true}]}); },
};
for (const sc of extra) xpDraws[sc.id] = sc.draw;
const xpNotes = Object.fromEntries([...X.scenes, ...extra].map(sc => [sc.id, sc.notes]));
Object.assign(xpNotes, {
  'start-hover': 'Кнопка «start» в состоянии наведения (второй кадр картинки из темы).',
  'explorer-hover': 'Наведение на кнопку закрытия окна и на кнопку задачи, выделенная плитка.',
  thumbnail: 'В XP миниатюр не было: превью задачи оформлено маленьким окном с заголовком Luna.',
  jumplist: 'В XP списков переходов не было: оформлено как плоское меню XP с заголовком «Frequent».',
  clock: 'В XP всплывающего календаря не было: маленькая панель с заголовком Luna, календарь в цветах выделения XP.',
  dialog: 'Диалог «Confirm File Delete» поверх неактивного окна (светлый заголовок).',
  settings: 'Панель управления XP в виде категорий (как «Category View»).',
});

const variants = [];
for (const s of X.schemes) {
  const pre = s.id === 'blue' ? '' : `${s.id}-`;
  variants.push({...s, id: `${pre}light`, label: `${s.label}, светлая`});
  variants.push({...s, id: `${pre}dark`, label: `${s.label}, тёмная`, dark: true, chromeFilter: 'brightness(0.62) saturate(0.85)'});
}

// Variant ids end with -light / -dark so the stand keeps the mode when the
// system is switched; plain "light" / "dark" mean the default blue scheme.
export default {
  base: BASE,
  iconDir: X.ICONS,
  screen: PLASMA_SCREEN,
  variants,
  scenes: plasmaScenes(xpDraws, xpNotes),
};
