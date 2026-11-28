// Windows 7 style for our Plasma shell — design document as code.
//
// Builds on the vanilla Windows 7 components (win7.js) and adds what the
// Plasma version needs: a light/dark switch, our style picker, every kind of
// Plasma notification, the notification history, OSDs and KDE apps.

import * as W from './win7.js';
import {wrap, splitPreview, STYLES, NOTIFICATIONS, PLASMA_SCREEN, plasmaScenes} from './common.js';

const {BASE, M, P, icon16} = W;
const FONT = '12px "Segoe UI", sans-serif', BOLD = '600 12px "Segoe UI", sans-serif';

// ---------- notifications ----------
const APP_ICON = {Telegram: 1010, Discover: 78, Dolphin: 3, Power: 84, Spectacle: 70};

// Windows 7 had tray "balloons": a light rounded box with a close button.
// Plasma notifications use the same look, stacked above the tray.
export async function notification(R, x, y, w, n, o = {}) {
  const p = P(R), c = R.ctx, pad = 12;
  const textW = w - 2 * pad - (n.image ? 0 : 40);
  const body = wrap(c, n.body, FONT, textW);
  let h = pad + 18 + 20 + body.length * 16 + pad;
  if (n.progress != null) h += 40;
  if (n.actions) h += 40;
  if (n.reply) h += 40;
  if (n.image) h += 92;
  c.save();
  c.shadowColor = 'rgba(0,0,0,0.35)'; c.shadowBlur = 10; c.shadowOffsetY = 2;
  if (R.dark) { c.fillStyle = '#26292e'; c.beginPath(); c.roundRect(x, y, w, h, 4); c.fill(); }
  else await R.themed('Tooltip', 3, 0, x, y, w, h);
  c.restore();
  if (R.dark) { c.strokeStyle = '#4a4f58'; c.beginPath(); c.roundRect(x + .5, y + .5, w - 1, h - 1, 4); c.stroke(); }
  if (n.critical) { c.fillStyle = '#d13438'; c.fillRect(x + 1, y + 4, 3, h - 8); }
  // Header: app icon and name, time, close button.
  await R.picture(icon16(APP_ICON[n.app] || 3), x + pad, y + pad, 16, 16);
  R.text(n.app, x + pad + 22, y + pad + 8, {color: p.subtext, size: 11});
  if (n.time) R.text(n.time, x + w - pad - 26, y + pad + 8, {color: p.subtext, size: 11, align: 'right'});
  await R.themed('Tooltip', 5, o.closeHot ? 2 : 1, x + w - pad - 17, y + pad - 2, 17, 16);
  let cy = y + pad + 28;
  // Title and body; large icon on the left like the Windows 7 balloons.
  if (!n.image) await R.picture(`${BASE}/assets/imageres/icon_${APP_ICON[n.app] || 3}_32.png`, x + pad, cy, 32, 32);
  const tx = x + pad + (n.image ? 0 : 42);
  R.text(n.title, tx, cy + 8, {color: n.critical ? (R.dark ? '#ff8a8a' : '#c42b1c') : p.text, size: 12, weight: 600});
  cy += 20;
  for (const line of body) { R.text(line, tx, cy + 8, {color: p.text, size: 12}); cy += 16; }
  if (n.image) {
    cy += 6;
    await R.picture(`${BASE}/assets/wp_0.jpg`, x + pad, cy, 140, 80);
    R.rect(x + pad, cy, 140, 80, null, 'rgba(0,0,0,0.35)');
    cy += 86;
  }
  if (n.progress != null) {
    cy += 6;
    const bw = w - 2 * pad - 42;
    await R.themed('Progress', 1, 0, tx, cy, bw, 15, {adapt: true});
    await R.themed('Progress', 5, 1, tx + 1, cy + 1, Math.round((bw - 2) * n.progress / 100), 13);
    R.text(n.detail, tx, cy + 26, {color: p.subtext, size: 11});
    cy += 34;
  }
  if (n.actions) {
    cy += 6;
    let bx = tx;
    for (const [i, a] of n.actions.entries()) {
      c.font = FONT; const bw = c.measureText(a).width + 24;
      await R.themed('Button', 1, i === 0 ? 5 : 1, bx, cy, bw, 23, {adapt: true});
      R.text(a, bx + bw / 2, cy + 12, {align: 'center', color: p.text, size: 12});
      bx += bw + 8;
    }
    cy += 34;
  }
  if (n.reply) {
    cy += 6;
    await W.field(R, tx, cy, w - pad - tx + x - 70, 23, 'Ответить…');
    await R.themed('Button', 1, 1, x + w - pad - 64, cy, 64, 23, {adapt: true});
    R.text('Send', x + w - pad - 32, cy + 12, {align: 'center', color: p.text, size: 12});
    cy += 34;
  }
  return h;
}

// Stack notifications upward from the tray, newest at the bottom.
async function notificationStack(R, list, o = {}) {
  const w = 340, x = R.W - w - 12;
  let bottom = R.H - M.taskbar.height - 12;
  const heights = [];
  // Measure by drawing off-screen first.
  for (const n of list) heights.push(await notification({...R, ctx: document.createElement('canvas').getContext('2d'), themed: async () => {}, picture: async () => {}, text() {}, rect() {}, line() {}}, 0, 0, w, n));
  for (let i = list.length - 1; i >= 0; i--) {
    bottom -= heights[i];
    await notification(R, x, bottom, w, list[i], o);
    bottom -= 10;
  }
}

async function historyFlyout(R) {
  const p = P(R), w = 360, h = 430, x = R.W - w - 8, y = R.H - M.taskbar.height - h - 6;
  await W.glassPanel(R, x, y, w, h, {radius: 5});
  R.rect(x + 6, y + 6, w - 12, h - 12, p.window, 'rgba(0,30,60,0.45)');
  R.text('Notifications', x + 18, y + 26, {color: p.cpTitle, size: 15});
  R.text('Clear all', x + w - 20, y + 26, {color: p.cpLink, size: 12, align: 'right'});
  // "Do not disturb" as a Windows 7 check box.
  await R.themed('Button', 3, 1, x + 18, y + 46, 13, 13, {adapt: true});
  R.text('Do not disturb', x + 38, y + 53, {color: p.text, size: 12});
  R.line(x + 12, y + 70, x + w - 12, y + 70, p.paneLine);
  const groups = [
    ['Telegram', 2, [['Anna', 'Встречаемся в 7 у метро?', 'now'], ['Max', 'Скинул файлы в чат', '12 min']]],
    ['Discover', 1, [['Доступны обновления', 'Готово к установке 12 обновлений.', '2 min']]],
    ['Dolphin', 1, [['Копирование завершено', '3 файла скопированы в Documents', '20 min']]],
  ];
  let gy = y + 84;
  for (const [app, count, items] of groups) {
    await R.picture(icon16(APP_ICON[app] || 3), x + 18, gy - 8, 16, 16);
    R.text(`${app} (${count})`, x + 42, gy, {color: p.cpSection, size: 12, weight: 600});
    gy += 18;
    for (const [t, b, time] of items) {
      R.text(t, x + 42, gy + 8, {color: p.text, size: 12, weight: 600});
      R.text(time, x + w - 22, gy + 8, {color: p.subtext, size: 11, align: 'right'});
      R.text(b, x + 42, gy + 26, {color: p.subtext, size: 12, width: w - 70});
      gy += 46;
    }
    R.line(x + 18, gy - 4, x + w - 18, gy - 4, p.paneLine);
    gy += 14;
  }
}

// Volume OSD: Windows 7 had none, so it borrows the glass flyout look.
async function volumeOsd(R, value) {
  const p = P(R), w = 260, h = 64, x = (R.W - w) / 2, y = R.H - M.taskbar.height - h - 80;
  await W.glassPanel(R, x, y, w, h, {radius: 6});
  R.rect(x + 6, y + 6, w - 12, h - 12, p.window, 'rgba(0,30,60,0.45)');
  await R.icon(1004, 32, x + 16, y + 16);
  await R.themed('Progress', 1, 0, x + 58, y + 25, w - 110, 15, {adapt: true});
  await R.themed('Progress', 5, 1, x + 59, y + 26, Math.round((w - 112) * value / 100), 13);
  R.text(`${value}%`, x + w - 18, y + 32, {color: p.text, size: 12, align: 'right'});
}

// ---------- style picker ----------
async function stylePicker(R, x, y, w, h, o = {}) {
  const p = P(R);
  const [ax, ay, aw] = await W.cplPage(R, x, y, w, h, {
    path: ['System Settings', 'Appearance', 'Windows Style'], searchHint: 'Search settings',
    nav: [{text: 'Settings Home', home: true}, null, {text: 'Wallpaper'}, {text: 'Window color'}, {text: 'Sounds'}, {text: 'Cursors'}],
  });
  R.text('Choose a Windows style', ax + 24, ay + 28, {color: p.cpTitle, size: 15});
  R.text('Each style changes the taskbar, Start menu, windows and sounds. Every style has a light and a dark version.', ax + 24, ay + 52, {color: p.text, size: 12, width: aw - 40});
  const cw = 182, ch = 114, gap = 16;
  let cx = ax + 24;
  for (const s of STYLES) {
    const selected = s.id === 'win7', hot = s.id === o.hot;
    if (selected || hot) await R.themed('ItemsView::ListView', 1, selected ? 3 : 2, cx - 6, ay + 80, cw + 12, ch + 40, {adapt: true});
    await splitPreview(R.ctx, cx, ay + 86, cw, ch, s);
    R.rect(cx, ay + 86, cw, ch, null, 'rgba(0,0,0,0.35)');
    R.text(s.name, cx + cw / 2, ay + 86 + ch + 16, {align: 'center', color: s.soon ? p.subtext : p.text, size: 12});
    cx += cw + gap;
    if (cx + cw > ax + aw) break;
  }
  // Light / dark switch.
  const sy = ay + 270;
  R.text('Mode', ax + 24, sy, {color: p.cpTitle, size: 13});
  const modes = [['Light', !R.dark], ['Dark', R.dark], ['Automatic (dark after sunset)', false]];
  let my = sy + 24;
  for (const [label, on] of modes) {
    await R.themed('Button', 2, on ? 5 : 1, ax + 28, my - 6, 13, 13, {adapt: true});
    R.text(label, ax + 48, my, {color: p.text, size: 12});
    my += 24;
  }
  // Window colour presets (Windows 7 colorization names).
  R.text('Window color', ax + 24, my + 16, {color: p.cpTitle, size: 13});
  const colors = [['Sky', '#74b8fc'], ['Twilight', '#3070b0'], ['Sea', '#33a1a6'], ['Leaf', '#5bbf3c'], ['Lime', '#a8d04a'], ['Sun', '#f5c02c'], ['Pumpkin', '#f08a24'], ['Blush', '#e66f8e'], ['Violet', '#9b6ad6'], ['Slate', '#7c8a99'], ['Frost', '#e8eef5'], ['Chocolate', '#6b4b3a']];
  let sx = ax + 28;
  for (const [i, [, col]] of colors.entries()) {
    const g = R.ctx.createLinearGradient(0, my + 30, 0, my + 66);
    g.addColorStop(0, '#ffffff'); g.addColorStop(0.35, col); g.addColorStop(1, col);
    R.rect(sx, my + 30, 36, 36, g, i === 0 ? (R.dark ? '#ffffff' : '#000000') : 'rgba(0,0,0,0.35)');
    sx += 44;
  }
}

// ---------- apps ----------
// Simple app window: glass frame with the title, client right below.
async function appWindow(R, x, y, w, h, o) {
  await W.windowFrame(R, x, y, w, h, {title: o.title, titleIcon: o.icon, ...o});
  const B = M.window, cy = y + 30;
  return [x + B.border, cy, w - 2 * B.border, h - (cy - y) - B.border];
}

async function terminal(R, x, y, w, h, o = {}) {
  const [cx, cy, cw, ch] = await appWindow(R, x, y, w, h, {title: 'C:\\home\\eliotbyte — Konsole', icon: 100, ...o});
  W.clientBox(R, cx, cy, cw, ch, '#000000');
  const lines = ['Microsoft Windows [Version 6.1.7601]', 'Copyright (c) 2009 Microsoft Corporation.  All rights reserved.', '',
    'C:\\home\\eliotbyte> ls', 'aerothemeplasma  Desktop  Documents  Downloads  Music  Pictures  Projects', '',
    'C:\\home\\eliotbyte> git -C Projects/aerothemeplasma status -s', ' M .gitignore', '?? docs/research/', '?? tools/', '', 'C:\\home\\eliotbyte> _'];
  lines.forEach((l, i) => R.text(l, cx + 6, cy + 12 + i * 15, {color: '#c0c0c0', size: 13, mono: true}));
}

async function editor(R, x, y, w, h, o = {}) {
  const p = P(R);
  const [cx, cy, cw, ch] = await appWindow(R, x, y, w, h, {title: 'notes.txt — Kate', icon: 102, ...o});
  R.rect(cx, cy, cw, 22, R.dark ? '#2b2b2b' : '#f0f0f0');
  let mx = cx + 8;
  for (const m of ['File', 'Edit', 'View', 'Selection', 'Go', 'Tools', 'Settings', 'Help']) {
    R.text(m, mx, cy + 11, {color: p.text, size: 12}); R.ctx.font = FONT; mx += R.ctx.measureText(m).width + 16;
  }
  W.clientBox(R, cx, cy, cw, ch, R.dark ? '#2b2b2b' : '#f0f0f0');
  R.rect(cx, cy + 22, cw, ch - 22 - 22, R.dark ? '#1e1f22' : '#ffffff', R.dark ? '#3a3d44' : '#a0a0a0');
  const text = ['Список дел', '', '- разобрать тему XP ✔', '- стенд: ванильный и Plasma', '- уведомления во всех стилях', '- тёмные обои для XP и 7', '- Windows 10 и 11'];
  text.forEach((l, i) => R.text(l, cx + 10, cy + 36 + i * 17, {color: p.text, size: 13, mono: true}));
  R.rect(cx, cy + ch - 22, cw, 22, R.dark ? '#2b2b2b' : '#f0f0f0');
  R.text('Line 3, Column 18    UTF-8    Normal', cx + cw - 10, cy + ch - 11, {color: p.subtext, size: 11, align: 'right'});
}

// ---------- scenes ----------
const plasmaApps = [{icon: 'explorer', running: false}, {icon: 100, running: true}, {icon: 102, running: true, active: true}];

const extra = [
  {id: 'style-picker', title: 'Выбор стиля',
    notes: '<b>Выбор стиля.</b> Превью каждого стиля делится пополам: слева светлая версия, справа тёмная. Ниже — переключатель светлой/тёмной/автоматической темы и цвета окон.',
    async draw(R) { await W.desktop(R); await stylePicker(R, 150, 40, 1060, 640, {hot: 'xp'}); await W.taskbar(R, {apps: [{icon: 'explorer'}, {icon: 197, running: true, active: true}]}); }},
  {id: 'notifications', title: 'Уведомления',
    notes: '<b>Уведомления Plasma в стиле «облачков» Windows 7.</b> Сверху вниз: ход выполнения (копирование), с кнопками действий, с ответом прямо в уведомлении, критическое. Новые появляются снизу, над треем.',
    async draw(R) { await W.desktop(R); await W.taskbar(R); await notificationStack(R, [NOTIFICATIONS.progress, NOTIFICATIONS.actions, NOTIFICATIONS.message, NOTIFICATIONS.critical]); }},
  {id: 'notification-image', title: 'Уведомление с картинкой',
    notes: 'Уведомление с картинкой (снимок экрана) и наведение на кнопку закрытия.',
    async draw(R) { await W.desktop(R); await W.taskbar(R); await notificationStack(R, [NOTIFICATIONS.image], {closeHot: true}); }},
  {id: 'notification-history', title: 'История уведомлений',
    notes: '<b>История уведомлений</b> (виджет уведомлений в трее): стеклянная панель как у часов Windows 7, группы по приложениям, «Не беспокоить», «Clear all».',
    async draw(R) { await W.desktop(R); await W.taskbar(R, {clockHot: true}); await historyFlyout(R); }},
  {id: 'osd', title: 'Индикатор громкости',
    notes: 'Всплывающий индикатор громкости (OSD). В Windows 7 такого не было — используем стеклянную панель и полосу прогресса из темы.',
    async draw(R) { await W.desktop(R); await W.taskbar(R); await volumeOsd(R, 72); }},
  {id: 'apps', title: 'Приложения',
    notes: '<b>Приложения KDE в стиле Windows 7.</b> Konsole с профилем «командная строка» и Kate в виде простого редактора; в тёмной теме редактор тёмный, консоль чёрная всегда.',
    async draw(R) {
      await W.desktop(R);
      await terminal(R, 80, 60, 720, 420, {active: false});
      await editor(R, 520, 200, 700, 440);
      await W.taskbar(R, {apps: plasmaApps});
    }},
];

// Map the shared Plasma screens to Windows 7 drawings.
const byId = Object.fromEntries([...W.scenes, ...extra].map(sc => [sc.id, sc]));
const draws = Object.fromEntries(Object.entries(byId).map(([k, v]) => [k, v.draw]));
const notes = Object.fromEntries(Object.entries(byId).map(([k, v]) => [k, v.notes]));
Object.assign(draws, {
  'start-hover': byId['orb-hot'].draw,
  'desktop-menu': byId['context-menu'].draw,
  'settings': byId['control-panel'].draw,
  'two-windows': async R => {
    await W.desktop(R);
    await W.explorer(R, 60, 40, 760, 470, {...W.explorerOpts, active: false});
    await W.controlPanel(R, 420, 170, 880, 520, {hotCategory: 0});
    await W.taskbar(R, {apps: [{icon: 'explorer', running: true}, {icon: 27, running: true, active: true}]});
  },
});
Object.assign(notes, {
  'start-hover': byId['orb-hot'].notes, 'desktop-menu': byId['context-menu'].notes, 'settings': byId['control-panel'].notes,
  'two-windows': 'Неактивное окно (бледнее стекло, серые кнопки заголовка) под активным окном настроек.',
});

export default {
  base: BASE,
  screen: PLASMA_SCREEN,
  colorization: W.colorization,
  variants: [
    {id: 'light', label: 'светлая', theme: `${BASE}/aero`},
    {id: 'dark', label: 'тёмная', theme: `${BASE}/aero`, dark: true},
  ],
  scenes: plasmaScenes(draws, notes),
};
