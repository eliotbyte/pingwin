// Windows 11 (24H2) — design document as code.
//
// Colours come from the Windows 11 theme (aero.msstyles with DarkMode_*
// classes), icons from imageres.dll.mun, wallpapers img0 (light) and img19
// (dark) from aero.theme / dark.theme. Taskbar, Start, notification centre,
// quick settings, the new context menu and the File Explorer header are
// WinUI/XAML and not in the theme: drawn from measurements ("~" = verify in a
// VM). Glyphs use Segoe Fluent Icons, text Segoe UI Variable.
//
// Windows 11 itself has light and dark modes (dark.theme sets both system
// and app mode to dark).

import {wrap, NOTIFICATIONS, PLASMA_SCREEN, plasmaScenes} from './common.js';

export const BASE = 'win11';
const ICONS = `${BASE}/assets/imageres`;
export const ACCENT = '#0078d4', ACCENT_TEXT_DARK = '#60cdff', ACCENT_TEXT_LIGHT = '#005fb8';

export const M = {
  taskbar: {height: 48, button: 44, gap: 4},          // ~ centred icons, 24px glyphs
  start: {w: 640, h: 726, radius: 8},                 // ~
  window: {title: 32, button: 46, radius: 8},         // ~ caption buttons 46x32
  explorer: {tabs: 40, nav: 44, command: 48, navPane: 210, header: 30, row: 32, status: 26},  // ~
  toast: {w: 364}, center: {w: 360},                  // ~
};

const LIGHT = {
  mica: '#f3f3f3', layer: '#f9f9f9', card: '#ffffff', text: '#1a1a1a', sub: '#5d5d5d', line: '#e5e5e5',
  hover: 'rgba(0,0,0,0.04)', press: 'rgba(0,0,0,0.06)', field: '#ffffff', fieldLine: '#d6d6d6',
  taskbar: 'rgba(238,238,238,0.85)', flyout: 'rgba(238,238,238,0.92)', content: '#ffffff', status: '#ffffff',
  header: '#4c607a', menuBg: '#f9f9f9', menuLine: '#e5e5e5', menuHot: '#f0f0f0', disabled: '#9f9f9f', accentText: ACCENT_TEXT_LIGHT,
};
const DARK = {
  // DarkMode::ItemsView #191919, ExplorerStatusBar #1c1c1c, menu #2c2c2c (theme)
  mica: '#202020', layer: '#2c2c2c', card: '#2b2b2b', text: '#ffffff', sub: '#a0a0a0', line: '#3a3a3a',
  hover: 'rgba(255,255,255,0.06)', press: 'rgba(255,255,255,0.09)', field: '#2d2d2d', fieldLine: '#454545',
  taskbar: 'rgba(28,28,28,0.85)', flyout: 'rgba(36,36,36,0.92)', content: '#191919', status: '#1c1c1c',
  header: '#dedede', menuBg: '#2c2c2c', menuLine: '#3e3e3e', menuHot: '#383838', disabled: '#797979', accentText: ACCENT_TEXT_DARK,
};
export const P = R => (R.dark ? DARK : LIGHT);

const UI = '"Segoe UI Variable", "Segoe UI", sans-serif';
export function t(R, s, x, y, o = {}) { R.text(s, x, y, {family: UI, size: 14, color: P(R).text, ...o}); }
export function glyph(R, code, x, y, size, color, align = 'center') {
  const c = R.ctx; c.save();
  c.font = `${size}px "Segoe Fluent Icons"`; c.textAlign = align; c.textBaseline = 'middle'; c.fillStyle = color;
  c.fillText(String.fromCharCode(code), x, y); c.restore();
}
export const icon = (R, id, size, x, y, s2) => R.picture(`${ICONS}/icon_${id}_${size}.png`, x, y, s2 ?? size, s2 ?? size);

function rrect(R, x, y, w, h, r, fill, stroke) {
  const c = R.ctx; c.beginPath(); c.roundRect(x, y, w, h, r);
  if (fill) { c.fillStyle = fill; c.fill(); }
  if (stroke) { c.strokeStyle = stroke; c.lineWidth = 1; c.beginPath(); c.roundRect(x + .5, y + .5, w - 1, h - 1, r); c.stroke(); }
}
function shadow(R, fn, blur = 30) { const c = R.ctx; c.save(); c.shadowColor = 'rgba(0,0,0,0.28)'; c.shadowBlur = blur; c.shadowOffsetY = 8; fn(); c.restore(); }

async function acrylic(R, x, y, w, h, r, tint) {
  const c = R.ctx, snap = document.createElement('canvas'); snap.width = R.W; snap.height = R.H;
  snap.getContext('2d').drawImage(c.canvas, 0, 0);
  c.save(); c.beginPath(); c.roundRect(x, y, w, h, r); c.clip();
  c.filter = 'blur(30px) saturate(1.3)'; c.drawImage(snap, 0, 0); c.filter = 'none';
  c.fillStyle = tint; c.fillRect(x, y, w, h); c.restore();
}

// Blue gradient Windows 11 logo.
function logo(R, cx, cy, size) {
  const h = Math.round(size / 2) - 1, c = R.ctx;
  const g = c.createLinearGradient(cx - h, cy - h, cx + h, cy + h); g.addColorStop(0, '#28afea'); g.addColorStop(1, '#0a64ca');
  c.fillStyle = g;
  for (const [dx, dy] of [[-h - 1, -h - 1], [1, -h - 1], [-h - 1, 1], [1, 1]]) c.fillRect(cx + dx, cy + dy, h, h);
}

// ---------- desktop & taskbar ----------
export async function desktop(R) {
  await R.wallpaper(`${BASE}/assets/${R.dark ? 'wallpaper-dark' : 'wallpaper'}.jpg`);
  await icon(R, 55, 48, 18, 10);
  R.text('Recycle Bin', 42, 70, {align: 'center', color: '#fff', shadow: 'rgba(0,0,0,0.9)', size: 12, family: UI});
}

// Positions of the centred taskbar items: start, search, task view, apps.
export function taskbarLayout(R, apps) {
  const T = M.taskbar, searchW = 200;
  const total = T.button + searchW + T.gap + T.button + apps.length * (T.button + T.gap);
  const x0 = Math.round((R.W - total) / 2);
  const xs = {start: x0, search: x0 + T.button + T.gap, taskView: x0 + T.button + T.gap + searchW + T.gap, apps: []};
  let ax = xs.taskView + T.button + T.gap;
  for (let i = 0; i < apps.length; i++) { xs.apps.push(ax); ax += T.button + T.gap; }
  return xs;
}

export async function taskbar(R, o = {}) {
  const T = M.taskbar, p = P(R), y = R.H - T.height, apps = o.apps || [{icon: 1023}];
  await acrylic(R, 0, y, R.W, T.height, 0, p.taskbar);
  R.line(0, y, R.W, y, p.line);
  const L = taskbarLayout(R, apps), by = y + 4, bh = T.height - 8;
  if (o.start) rrect(R, L.start, by, T.button, bh, 4, o.start === 2 ? p.press : p.hover);
  logo(R, L.start + T.button / 2, y + T.height / 2, 22);
  rrect(R, L.search, by + 4, 200, bh - 8, 16, R.dark ? 'rgba(255,255,255,0.08)' : 'rgba(255,255,255,0.75)', p.fieldLine);
  glyph(R, 0xE721, L.search + 20, y + 24, 14, p.text);
  t(R, 'Search', L.search + 40, y + 24, {color: p.sub});
  glyph(R, 0xE7C4, L.taskView + T.button / 2, y + 24, 20, p.text);
  for (const [i, a] of apps.entries()) {
    const ax = L.apps[i];
    if (a.active || a.hot) rrect(R, ax, by, T.button, bh, 4, a.active ? (R.dark ? 'rgba(255,255,255,0.08)' : 'rgba(255,255,255,0.7)') : p.hover, a.active ? p.line : null);
    if (a.glyph) glyph(R, a.glyph, ax + T.button / 2, y + 24, 22, a.color || p.text);
    else await icon(R, a.icon, 32, ax + 10, y + 12, 24);
    if (a.running || a.active) rrect(R, ax + T.button / 2 - (a.active ? 8 : 3), y + T.height - 5, a.active ? 16 : 6, 3, 1.5, a.active ? ACCENT : p.sub);
  }
  // System tray: chevron, a grouped wifi/volume/battery pill, clock.
  let tx = R.W - 12;
  tx -= 76;
  if (o.clockHot) rrect(R, tx - 4, by, 80, bh, 4, p.hover);
  R.text(o.time || '15:42', tx + 70, y + 16, {align: 'right', color: p.text, size: 12, family: UI});
  R.text(o.date || '28.11.2026', tx + 70, y + 33, {align: 'right', color: p.text, size: 12, family: UI});
  tx -= 92;
  if (o.quickHot) rrect(R, tx, by, 86, bh, 4, p.hover);
  glyph(R, 0xE701, tx + 18, y + 24, 16, p.text); glyph(R, 0xE767, tx + 44, y + 24, 16, p.text); glyph(R, 0xE83F, tx + 70, y + 24, 16, p.text);
  t(R, 'ENG', tx - 26, y + 24, {align: 'center', size: 12, color: p.text});
  glyph(R, 0xE70E, tx - 60, y + 24, 12, p.text);
}

export async function startMenu(R, o = {}) {
  // Start shrinks to the screen height on small displays.
  const S = {...M.start, h: Math.min(M.start.h, R.H - M.taskbar.height - 24)}, p = P(R);
  const x = (R.W - S.w) / 2, y = R.H - M.taskbar.height - S.h - 12;
  shadow(R, () => rrect(R, x, y, S.w, S.h, S.radius, p.layer));
  await acrylic(R, x, y, S.w, S.h, S.radius, p.flyout);
  rrect(R, x, y, S.w, S.h, S.radius, null, p.line);
  rrect(R, x + 32, y + 32, S.w - 64, 36, 18, p.field, p.fieldLine);
  glyph(R, 0xE721, x + 54, y + 50, 14, p.sub);
  t(R, 'Search for apps, settings, and documents', x + 76, y + 50, {color: p.sub});
  t(R, 'Pinned', x + 56, y + 104, {weight: 600});
  rrect(R, x + S.w - 112, y + 92, 72, 26, 4, p.card, p.line);
  t(R, 'All  ›', x + S.w - 76, y + 105, {align: 'center', size: 12});
  const pinned = [['Edge', 0xE774], ['Word', 0xE8A5], ['Excel', 0xE80A], ['Mail', 0xE715], ['Calendar', 0xE787], ['Microsoft Store', 0xE719],
    ['Photos', 0xE91B], ['Settings', 0xE713], ['File Explorer', 1023], ['Calculator', 0xE8EF], ['Konsole', 0xE756], ['Kate', 0xE70F],
    ['Spotify', 0xE8D6], ['Clock', 0xE917], ['Notepad', 0xE70F], ['Paint', 0xE790], ['Camera', 0xE722], ['Weather', 0xE706]];
  const colors = ['#0f78d4', '#185abd', '#107c41', '#0078d4', '#0078d4', '#2b5fa8', '#c239b3', '#5c5c5c', null, '#4c4c4c', '#232323', '#1c71d8', '#1db954', '#5c2e91', '#2f5596', '#e64a19', '#3a3a3a', '#e8a317'];
  const cellW = 96, cellH = 84, gx = x + 32;
  for (const [i, [name, ic]] of pinned.entries()) {
    const cx = gx + (i % 6) * cellW, cy = y + 128 + Math.floor(i / 6) * cellH;
    if (o.hotApp === name) rrect(R, cx + 4, cy, cellW - 8, cellH - 6, 4, p.hover);
    if (ic > 0xE000) { rrect(R, cx + cellW / 2 - 16, cy + 12, 32, 32, 6, colors[i]); glyph(R, ic, cx + cellW / 2, cy + 28, 16, '#fff'); }
    else await icon(R, ic, 32, cx + cellW / 2 - 16, cy + 12);
    t(R, name, cx + cellW / 2, cy + 62, {align: 'center', size: 12, width: cellW - 8});
  }
  t(R, 'Recommended', x + 56, y + 410, {weight: 600});
  rrect(R, x + S.w - 112, y + 398, 72, 26, 4, p.card, p.line);
  t(R, 'More  ›', x + S.w - 76, y + 411, {align: 'center', size: 12});
  const rec = [['report.docx', 'Just now', 2], ['photo.jpg', '15m ago', 70], ['notes.txt', 'Yesterday at 21:10', 102], ['budget.xlsx', 'Yesterday at 18:02', 2],
    ['Konsole', 'Recently added', 15], ['Projects', 'Nov 24', 3]];
  for (const [i, [name, when, ic]] of rec.entries()) {
    const cx = x + 40 + (i % 2) * 280, cy = y + 440 + Math.floor(i / 2) * 58;
    await icon(R, ic, 32, cx + 8, cy + 8);
    t(R, name, cx + 52, cy + 18, {size: 13});
    t(R, when, cx + 52, cy + 36, {size: 12, color: p.sub});
  }
  // Bottom bar with the user and the power button.
  const fy = y + S.h - 64;
  R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(x, fy, S.w, 64, [0, 0, S.radius, S.radius]); R.ctx.clip();
  R.rect(x, fy, S.w, 64, R.dark ? 'rgba(0,0,0,0.2)' : 'rgba(0,0,0,0.03)'); R.ctx.restore();
  R.line(x, fy, x + S.w, fy, p.line);
  rrect(R, x + 52, fy + 16, 32, 32, 16, R.dark ? '#3a3a3a' : '#d9d9d9');
  glyph(R, 0xE77B, x + 68, fy + 32, 16, p.text);
  t(R, 'eliotbyte', x + 96, fy + 32, {size: 13});
  glyph(R, 0xE7E8, x + S.w - 60, fy + 32, 16, p.text);
}

// ---------- windows ----------
export async function windowFrame(R, x, y, w, h, o = {}) {
  const p = P(R), W = M.window, active = o.active !== false;
  shadow(R, () => rrect(R, x, y, w, h, W.radius, p.mica), active ? 40 : 20);
  R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(x, y, w, h, W.radius); R.ctx.clip();
  R.rect(x, y, w, h, p.mica);
  if (!o.noTitle) {
    if (o.icon) await icon(R, o.icon, 16, x + 12, y + 8);
    t(R, o.title || '', x + (o.icon ? 38 : 14), y + W.title / 2, {size: 12, color: active ? p.text : p.sub});
  }
  const bx = x + w - 3 * W.button;
  [[0xE921, 'min'], [0xE922, 'max'], [0xE8BB, 'close']].forEach(([g, k], i) => {
    if (o.closeOnly && k !== 'close') return;
    const cx = bx + i * W.button, hot = o.hot === k;
    if (hot) R.rect(cx, y, W.button, W.title, k === 'close' ? '#c42b1c' : p.hover);
    glyph(R, g, cx + W.button / 2, y + W.title / 2, 10, hot && k === 'close' ? '#fff' : (active ? p.text : p.sub));
  });
  R.ctx.restore();
  rrect(R, x, y, w, h, W.radius, null, R.dark ? '#404040' : '#c9c9c9');
  return [x, y + W.title, w, h - W.title];
}

export const docs = [
  ['Documents', '27.11.2026 22:50', 'File folder', '', 3],
  ['Downloads', '15.08.2026 15:18', 'File folder', '', 184],
  ['Projects', '14.08.2026 16:00', 'File folder', '', 3],
  ['report.docx', '28.11.2026 10:12', 'Microsoft Word Document', '24 KB', 2],
  ['notes.txt', '28.11.2026 9:40', 'Text Document', '2 KB', 102],
  ['photo.jpg', '18.04.2026 19:07', 'JPEG image', '1 860 KB', 70],
];

// File Explorer 24H2: tabs in the title bar, navigation row, command bar.
export async function explorer(R, x, y, w, h, o = {}) {
  const p = P(R), E = M.explorer, active = o.active !== false;
  await windowFrame(R, x, y, w, h, {...o, noTitle: true});
  R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(x, y, w, h, M.window.radius); R.ctx.clip();
  // Tab.
  const title = (o.path || ['Documents']).slice(-1)[0];
  rrect(R, x + 8, y + 6, 220, E.tabs - 6, [8, 8, 0, 0], p.layer);
  await icon(R, o.folderIcon || 112, 16, x + 20, y + 15);
  t(R, title, x + 44, y + 23, {size: 12, color: active ? p.text : p.sub});
  glyph(R, 0xE8BB, x + 210, y + 23, 9, p.sub);
  glyph(R, 0xE710, x + 248, y + 23, 12, p.text);
  // Navigation row.
  let cy = y + E.tabs;
  R.rect(x, cy, w, E.nav + E.command, p.layer);
  glyph(R, 0xE72B, x + 24, cy + 22, 14, p.text); glyph(R, 0xE72A, x + 56, cy + 22, 14, p.sub);
  glyph(R, 0xE74A, x + 88, cy + 22, 14, p.text); glyph(R, 0xE72C, x + 120, cy + 22, 14, p.text);
  const ax = x + 144, aw = w - 144 - 270;
  rrect(R, ax, cy + 6, aw, 32, 4, p.field, p.fieldLine);
  await icon(R, o.folderIcon || 112, 16, ax + 10, cy + 14);
  let crumb = ax + 34;
  for (const part of ['›', ...(o.path || ['Documents']).flatMap(s2 => [s2, '›'])].slice(0, -1)) {
    t(R, part, crumb, cy + 22, {size: 12, color: part === '›' ? p.sub : p.text});
    R.ctx.font = `12px ${UI}`; crumb += R.ctx.measureText(part).width + 10;
  }
  rrect(R, ax + aw + 10, cy + 6, 250, 32, 4, p.field, p.fieldLine);
  t(R, `Search ${title}`, ax + aw + 22, cy + 22, {size: 12, color: p.sub});
  glyph(R, 0xE721, ax + aw + 240, cy + 22, 12, p.sub, 'right');
  cy += E.nav;
  R.line(x, cy, x + w, cy, p.line);
  // Command bar.
  let bx = x + 14;
  rrect(R, bx, cy + 8, 84, 32, 4, null, null);
  glyph(R, 0xE710, bx + 12, cy + 24, 14, p.text); t(R, 'New', bx + 30, cy + 24, {size: 12}); glyph(R, 0xE70D, bx + 66, cy + 24, 8, p.text);
  bx += 92;
  R.line(bx, cy + 14, bx, cy + 34, p.line); bx += 10;
  for (const g of [0xE8C6, 0xE8C8, 0xE77F, 0xE8AC, 0xE72D, 0xE74D]) { glyph(R, g, bx + 16, cy + 24, 15, p.text); bx += 36; }
  R.line(bx + 4, cy + 14, bx + 4, cy + 34, p.line); bx += 14;
  for (const label of ['Sort', 'View']) {
    if (o.hotCommand === label) rrect(R, bx, cy + 8, 80, 32, 4, p.hover);
    glyph(R, label === 'Sort' ? 0xE8CB : 0xE8A9, bx + 14, cy + 24, 14, p.text); t(R, label, bx + 32, cy + 24, {size: 12}); glyph(R, 0xE70D, bx + 68, cy + 24, 8, p.text);
    bx += 86;
  }
  glyph(R, 0xE712, bx + 16, cy + 24, 14, p.text);
  glyph(R, 0xE8A0, x + w - 80, cy + 24, 14, p.text); t(R, 'Details', x + w - 64, cy + 24, {size: 12});
  cy += E.command;
  // Body.
  const bodyH = y + h - cy - E.status;
  R.rect(x, cy, w, bodyH + E.status, p.content);
  const tree = [[0xE80F, 'Home', 0], [0xE91B, 'Gallery', 0], [1043, 'OneDrive', 0], null, [183, 'Desktop', 0], [184, 'Downloads', 0], [112, 'Documents', 0],
    [113, 'Pictures', 0], [108, 'Music', 0], [189, 'Videos', 0], null, [109, 'This PC', 0], [25, 'Network', 0]];
  let ty = cy + 8;
  for (const n of tree) {
    if (!n) { R.line(x + 14, ty + 6, x + E.navPane - 14, ty + 6, p.line); ty += 12; continue; }
    const [ic, name] = n;
    if (o.selectedTree === name) { rrect(R, x + 6, ty, E.navPane - 12, 30, 4, p.press); rrect(R, x + 6, ty + 8, 3, 14, 1.5, ACCENT); }
    if (ic > 0xE000) glyph(R, ic, x + 30, ty + 15, 15, p.text); else await icon(R, ic, 16, x + 22, ty + 7);
    t(R, name, x + 48, ty + 15, {size: 12});
    ty += 30;
  }
  R.line(x + E.navPane, cy, x + E.navPane, cy + bodyH, p.line);
  const lx = x + E.navPane + 12;
  const cols = [['Name', 250], ['Date modified', 150], ['Type', 180], ['Size', 90]];
  let hx = lx;
  for (const [label, cw2] of cols) { t(R, label, hx + 8, cy + 18, {size: 12, color: p.sub}); R.line(hx + cw2 - 1, cy + 8, hx + cw2 - 1, cy + 28, p.line); hx += cw2; }
  let ry = cy + E.header + 4;
  for (const [i, r] of (o.rows || docs).entries()) {
    const sel = o.selectedRow === i, hot = o.hotRow === i;
    if (sel || hot) rrect(R, lx, ry, cols.reduce((s2, c2) => s2 + c2[1], 0), E.row - 2, 4, sel ? (R.dark ? '#004a77' : '#cce8ff') : p.hover);
    await icon(R, r[4] || 3, 16, lx + 10, ry + 7);
    let cx2 = lx;
    cols.forEach(([, cw2], j) => { t(R, r[j], cx2 + (j ? 8 : 34), ry + 15, {size: 12, color: j ? p.sub : p.text, width: cw2 - 36}); cx2 += cw2; });
    ry += E.row;
  }
  const sy = cy + bodyH;
  R.rect(x, sy, w, E.status, p.status);
  const sel = o.selectedRow != null ? `   1 item selected  ${(o.rows || docs)[o.selectedRow][3] || ''}` : '';
  t(R, `${(o.rows || docs).length} items${sel}`, x + 14, sy + 13, {size: 12});
  glyph(R, 0xE8FD, x + w - 46, sy + 13, 12, p.text); glyph(R, 0xE8A9, x + w - 20, sy + 13, 12, p.sub);
  R.ctx.restore();
}

// New Windows 11 context menu (WinUI): rounded, quick actions on top.
export async function contextMenu(R, x, y, items, o = {}) {
  const p = P(R), item = 32, sep = 9, w = 260, top = o.quick ? 44 : 0;
  const h = top + items.reduce((s2, it) => s2 + (it ? item : sep), 0) + 8;
  shadow(R, () => rrect(R, x, y, w, h, 8, p.menuBg), 24);
  await acrylic(R, x, y, w, h, 8, R.dark ? 'rgba(44,44,44,0.95)' : 'rgba(249,249,249,0.95)');
  rrect(R, x, y, w, h, 8, null, p.menuLine);
  let iy = y + 4;
  if (o.quick) {
    o.quick.forEach((g, k) => glyph(R, g, x + 26 + k * 44, iy + 18, 15, p.text));
    iy += top; R.line(x, iy - 4, x + w, iy - 4, p.menuLine);
  }
  for (const [i, it] of items.entries()) {
    if (!it) { R.line(x, iy + 4, x + w, iy + 4, p.menuLine); iy += sep; continue; }
    if (o.hot === i) rrect(R, x + 4, iy, w - 8, item - 2, 4, p.menuHot);
    if (it.glyph) glyph(R, it.glyph, x + 22, iy + item / 2, 15, it.disabled ? p.disabled : p.text);
    t(R, it.text, x + 44, iy + item / 2, {size: 13, color: it.disabled ? p.disabled : p.text, weight: it.bold ? 600 : 400});
    if (it.key) t(R, it.key, x + w - 16, iy + item / 2, {size: 12, color: p.sub, align: 'right'});
    if (it.sub) glyph(R, 0xE76C, x + w - 18, iy + item / 2, 10, p.text);
    iy += item;
  }
}

// ---------- flyouts ----------
async function flyout(R, x, y, w, h) {
  const p = P(R);
  shadow(R, () => rrect(R, x, y, w, h, 8, p.layer), 24);
  await acrylic(R, x, y, w, h, 8, p.flyout);
  rrect(R, x, y, w, h, 8, null, p.line);
}

export async function thumbnail(R, i, apps, title, iconId, draw, size) {
  const p = P(R), L = taskbarLayout(R, apps), w = 240, ih = 140, h = 40 + ih + 10;
  const x = L.apps[i] + M.taskbar.button / 2 - w / 2, y = R.H - M.taskbar.height - h - 12;
  await flyout(R, x, y, w, h);
  await icon(R, iconId, 16, x + 12, y + 12);
  t(R, title, x + 36, y + 20, {size: 12});
  rrect(R, x + w - 36, y + 6, 28, 28, 4, '#c42b1c'); glyph(R, 0xE8BB, x + w - 22, y + 20, 10, '#fff');
  const shot = await R.offscreen(size[0], size[1], draw);
  const k = Math.min((w - 20) / size[0], ih / size[1]);
  R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(x + (w - size[0] * k) / 2, y + 40, size[0] * k, size[1] * k, 4); R.ctx.clip();
  R.ctx.drawImage(shot, x + (w - size[0] * k) / 2, y + 40, size[0] * k, size[1] * k); R.ctx.restore();
}

export async function jumpList(R, i, apps, items, o = {}) {
  const p = P(R), L = taskbarLayout(R, apps), w = 270, rowH = 36;
  const foot = [['File Explorer', 1023], ['Unpin from taskbar', 0xE77A], ['Close window', 0xE8BB]];
  const h = 44 + items.length * rowH + 12 + foot.length * rowH + 8;
  const x = L.apps[i] + M.taskbar.button / 2 - w / 2, y = R.H - M.taskbar.height - h - 12;
  await flyout(R, x, y, w, h);
  t(R, 'Recent', x + 16, y + 24, {size: 13, weight: 600});
  let iy = y + 44;
  for (const [k, [name, ic]] of items.entries()) {
    if (o.hot === k) rrect(R, x + 6, iy, w - 12, rowH - 2, 4, p.hover);
    await icon(R, ic, 16, x + 16, iy + 9); t(R, name, x + 44, iy + rowH / 2, {size: 13});
    iy += rowH;
  }
  R.line(x, iy + 6, x + w, iy + 6, p.line); iy += 12;
  for (const [name, ic] of foot) {
    if (ic > 0xE000) glyph(R, ic, x + 24, iy + rowH / 2, 13, p.text); else await icon(R, ic, 16, x + 16, iy + 9);
    t(R, name, x + 44, iy + rowH / 2, {size: 13});
    iy += rowH;
  }
}

// Notification centre + calendar (24H2): two stacked cards on the right.
export async function notificationCenter(R, withNotifications = true) {
  const p = P(R), w = M.center.w, x = R.W - w - 12, calH = 370;
  const calY = R.H - M.taskbar.height - calH - 12;
  if (withNotifications) {
    const nh = 300, ny = calY - nh - 12;
    await flyout(R, x, ny, w, nh);
    t(R, 'Notifications', x + 16, ny + 24, {weight: 600});
    rrect(R, x + w - 86, ny + 12, 70, 24, 4, p.card, p.line); t(R, 'Clear all', x + w - 51, ny + 24, {size: 12, align: 'center'});
    const groups = [['Telegram', 'Anna', 'Встречаемся в 7 у метро?'], ['Discover', 'Доступны обновления', 'Готово к установке 12 обновлений.'], ['Dolphin', 'Копирование завершено', '3 файла скопированы в Documents']];
    let gy = ny + 48;
    for (const [app, title, body] of groups) {
      rrect(R, x + 10, gy, w - 20, 74, 6, R.dark ? 'rgba(255,255,255,0.05)' : '#ffffff', p.line);
      t(R, app, x + 22, gy + 16, {size: 12, color: p.sub});
      t(R, title, x + 22, gy + 38, {size: 13, weight: 600});
      t(R, body, x + 22, gy + 58, {size: 12, color: p.sub, width: w - 50});
      gy += 80;
    }
  }
  await flyout(R, x, calY, w, calH);
  t(R, 'Saturday, November 28', x + 16, calY + 26, {weight: 600});
  glyph(R, 0xE70E, x + w - 28, calY + 26, 10, p.text);
  R.line(x, calY + 48, x + w, calY + 48, p.line);
  t(R, 'November 2026', x + 20, calY + 72, {size: 13, weight: 600});
  glyph(R, 0xE70E, x + w - 64, calY + 72, 11, p.text); glyph(R, 0xE70D, x + w - 32, calY + 72, 11, p.text);
  ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'].forEach((d, k) => t(R, d, x + 34 + k * 46, calY + 104, {align: 'center', size: 12}));
  for (let k = 0; k < 35; k++) {
    const day = k - 5, label = day < 1 ? 31 + day : day > 30 ? day - 30 : day;
    const cx = x + 34 + (k % 7) * 46, cy = calY + 140 + Math.floor(k / 7) * 40;
    if (day === 28) { R.ctx.beginPath(); R.ctx.arc(cx, cy, 16, 0, Math.PI * 2); R.ctx.fillStyle = ACCENT; R.ctx.fill(); }
    t(R, String(label), cx, cy, {align: 'center', size: 13, color: day === 28 ? '#fff' : day >= 1 && day <= 30 ? p.text : p.sub});
  }
  R.line(x, calY + calH - 52, x + w, calY + calH - 52, p.line);
  t(R, '−', x + 24, calY + calH - 26, {size: 16}); t(R, '30 mins', x + 64, calY + calH - 26, {size: 13}); t(R, '+', x + 118, calY + calH - 26, {size: 16});
  rrect(R, x + w - 90, calY + calH - 42, 74, 30, 4, p.card, p.line); glyph(R, 0xE768, x + w - 70, calY + calH - 27, 11, p.text); t(R, 'Focus', x + w - 44, calY + calH - 27, {size: 12, align: 'center'});
}

export async function toast(R, x, y, n, o = {}) {
  const p = P(R), w = M.toast.w, pad = 16, c = R.ctx;
  const body = wrap(c, n.body, `13px ${UI}`, w - 2 * pad - (n.image ? 0 : 60));
  let h = pad + 22 + 24 + body.length * 18 + pad;
  if (n.image) h += 150; if (n.progress != null) h += 50; if (n.actions) h += 46; if (n.reply) h += 46;
  if (!o.probe) {
    shadow(R, () => rrect(R, x, y, w, h, 8, p.layer), 24);
    rrect(R, x, y, w, h, 8, R.dark ? '#2b2b2b' : '#f9f9f9', p.line);
    if (n.critical) rrect(R, x + 1, y + 10, 3, h - 20, 1.5, '#c42b1c');
  }
  const appIcon = {Telegram: 1010, Discover: 78, Dolphin: 3, Power: 84, Spectacle: 70}[n.app] || 3;
  await icon(R, appIcon, 16, x + pad, y + pad);
  t(R, n.app, x + pad + 24, y + pad + 8, {size: 12, color: p.sub});
  if (o.hover) { glyph(R, 0xE712, x + w - 48, y + pad + 8, 12, p.sub); glyph(R, 0xE8BB, x + w - 20, y + pad + 8, 10, p.text); }
  let cy = y + pad + 30;
  if (n.image) { c.save(); c.beginPath(); c.roundRect(x + pad, cy, w - 2 * pad, 140, 6); c.clip(); await R.picture(`${BASE}/assets/thumb_wallpaper.jpg`, x + pad, cy, w - 2 * pad, 140); c.restore(); cy += 150; }
  else await icon(R, appIcon, 48, x + pad, cy);
  const tx = x + pad + (n.image ? 0 : 60);
  t(R, n.title, tx, cy + 9, {weight: 600});
  cy += 24;
  for (const line of body) { t(R, line, tx, cy + 8, {size: 13, color: p.sub}); cy += 18; }
  if (n.progress != null) {
    cy += 12;
    t(R, 'report.docx', tx, cy + 4, {size: 12, color: p.sub});
    const bw = w - pad - tx + x;
    rrect(R, tx, cy + 18, bw, 4, 2, R.dark ? '#555' : '#d0d0d0'); rrect(R, tx, cy + 18, bw * n.progress / 100, 4, 2, ACCENT);
    t(R, n.detail, tx, cy + 36, {size: 11, color: p.sub});
    cy += 50;
  }
  if (n.actions) {
    cy += 10;
    const bw = (w - 2 * pad - 8) / n.actions.length;
    n.actions.forEach((s2, k) => { rrect(R, x + pad + k * (bw + 8), cy, bw, 32, 4, k === 0 ? ACCENT : p.card, k === 0 ? null : p.line); t(R, s2, x + pad + k * (bw + 8) + bw / 2, cy + 16, {align: 'center', size: 13, color: k === 0 ? '#fff' : p.text}); });
    cy += 46;
  }
  if (n.reply) {
    cy += 10;
    rrect(R, x + pad, cy, w - 2 * pad - 42, 32, 4, p.field, p.fieldLine);
    t(R, 'Type a reply', x + pad + 12, cy + 16, {size: 13, color: p.sub});
    rrect(R, x + w - pad - 34, cy, 34, 32, 4, ACCENT); glyph(R, 0xE724, x + w - pad - 17, cy + 16, 13, '#fff');
  }
  return h;
}

export async function toastStack(R, list, o = {}) {
  const x = R.W - M.toast.w - 16;
  const probe = {...R, ctx: document.createElement('canvas').getContext('2d'), picture: async () => {}, rect() {}, line() {}, text() {}};
  const hs = [];
  for (const n of list) hs.push(await toast(probe, 0, 0, n, {probe: true}));
  let bottom = R.H - M.taskbar.height - 16;
  for (let i = list.length - 1; i >= 0; i--) { bottom -= hs[i]; await toast(R, x, bottom, list[i], o); bottom -= 10; }
}

export async function volumeOsd(R, value) {
  // Windows 11: a pill above the taskbar, centred.
  const p = P(R), w = 196, h = 48, x = (R.W - w) / 2, y = R.H - M.taskbar.height - h - 40;
  await flyout(R, x, y, w, h);
  glyph(R, 0xE767, x + 24, y + 24, 16, p.text);
  rrect(R, x + 48, y + 22, 110, 4, 2, R.dark ? '#5a5a5a' : '#c4c4c4'); rrect(R, x + 48, y + 22, 110 * value / 100, 4, 2, ACCENT);
  R.ctx.beginPath(); R.ctx.arc(x + 48 + 110 * value / 100, y + 24, 8, 0, Math.PI * 2); R.ctx.fillStyle = R.dark ? '#454545' : '#ffffff'; R.ctx.fill();
  R.ctx.beginPath(); R.ctx.arc(x + 48 + 110 * value / 100, y + 24, 5, 0, Math.PI * 2); R.ctx.fillStyle = ACCENT; R.ctx.fill();
  t(R, String(value), x + w - 18, y + 24, {align: 'right', size: 13});
}

export async function deleteDialog(R, x, y) {
  const p = P(R), w = 440, h = 210;
  const [cx, cy, cw, ch] = await windowFrame(R, x, y, w, h, {title: 'Delete File', closeOnly: true});
  R.rect(cx + 1, cy, cw - 2, ch - 56, p.content);
  t(R, 'Are you sure you want to move this file to the Recycle Bin?', cx + 18, cy + 24, {size: 12});
  await icon(R, 2, 48, cx + 20, cy + 46);
  [['report.docx', p.text], ['Type: Microsoft Word Document', p.sub], ['Size: 24.0 KB', p.sub], ['Date modified: 28.11.2026 10:12', p.sub]].forEach(([s2, col], k) =>
    t(R, s2, cx + 84, cy + 54 + k * 17, {size: 12, color: col}));
  [['Yes', true], ['No', false]].forEach(([s2, def], k) => {
    const bx = cx + cw - 2 * 92 - 12 + k * 92, by = cy + ch - 44;
    rrect(R, bx, by, 84, 30, 4, def ? ACCENT : p.card, def ? null : p.line);
    t(R, s2, bx + 42, by + 15, {align: 'center', size: 13, color: def ? '#fff' : p.text});
  });
}

const SETTINGS_NAV = [[0xE7F8, 'System', '#0078d4'], [0xE702, 'Bluetooth & devices', '#0063b1'], [0xE701, 'Network & internet', '#0078d4'], [0xE771, 'Personalization', '#c239b3'],
  [0xE71D, 'Apps', '#5c2e91'], [0xE77B, 'Accounts', '#107c10'], [0xE775, 'Time & language', '#038387'], [0xE7FC, 'Gaming', '#5c5c5c'], [0xE776, 'Accessibility', '#0063b1'],
  [0xE72E, 'Privacy & security', '#4c4a48'], [0xE895, 'Windows Update', '#0078d4']];

export async function settingsShell(R, x, y, w, h, selected, o = {}) {
  const p = P(R);
  const [cx, cy, cw, ch] = await windowFrame(R, x, y, w, h, {title: 'Settings', ...o});
  R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(x, y, w, h, 8); R.ctx.clip();
  rrect(R, cx + 16, cy + 8, 56, 56, 28, R.dark ? '#3a3a3a' : '#d9d9d9'); glyph(R, 0xE77B, cx + 44, cy + 36, 24, p.text);
  t(R, 'eliotbyte', cx + 84, cy + 28, {weight: 600}); t(R, 'Local Account', cx + 84, cy + 48, {size: 12, color: p.sub});
  rrect(R, cx + 16, cy + 80, 260, 32, 4, p.field, p.fieldLine); t(R, 'Find a setting', cx + 28, cy + 96, {size: 13, color: p.sub});
  glyph(R, 0xE721, cx + 262, cy + 96, 12, p.sub, 'right');
  SETTINGS_NAV.forEach(([g, s2, col], k) => {
    const ny = cy + 128 + k * 38;
    if (s2 === selected) { rrect(R, cx + 10, ny, 270, 34, 4, p.press); rrect(R, cx + 10, ny + 9, 3, 16, 1.5, ACCENT); }
    glyph(R, g, cx + 36, ny + 17, 16, col);
    t(R, s2, cx + 60, ny + 17, {size: 13});
  });
  R.ctx.restore();
  return [cx + 300, cy, cw - 300, ch];
}

export async function settings(R, x, y, w, h, o = {}) {
  const p = P(R);
  const [px, py, pw] = await settingsShell(R, x, y, w, h, 'System', o);
  t(R, 'System', px, py + 30, {size: 28, weight: 600});
  rrect(R, px, py + 60, pw - 24, 110, 6, p.card, p.line);
  await R.picture(`${BASE}/assets/thumb_${R.dark ? 'wallpaper-dark' : 'wallpaper'}.jpg`, px + 16, py + 76, 128, 80);
  t(R, 'HRENOVO', px + 160, py + 96, {weight: 600}); t(R, 'Rename', px + 160, py + 120, {size: 12, color: p.accentText});
  const rows = [[0xE7F4, 'Display', 'Monitors, brightness, night light, display profile'], [0xE767, 'Sound', 'Volume levels, output, input, sound devices'],
    [0xEA8F, 'Notifications', 'Alerts from apps and system, do not disturb'], [0xE7E8, 'Power', 'Sleep, battery usage, battery saver'], [0xEDA2, 'Storage', 'Storage space, drives, configuration rules']];
  rows.forEach(([g, title, sub], k) => {
    const ry = py + 186 + k * 70;
    rrect(R, px, ry, pw - 24, 66, 6, o.hot === k ? (R.dark ? '#323232' : '#f6f6f6') : p.card, p.line);
    glyph(R, g, px + 28, ry + 33, 18, p.text);
    t(R, title, px + 60, ry + 24, {size: 14}); t(R, sub, px + 60, ry + 44, {size: 12, color: p.sub});
    glyph(R, 0xE76C, px + pw - 48, ry + 33, 12, p.text);
  });
}

export async function terminal(R, x, y, w, h, o = {}) {
  const [cx, cy, cw, ch] = await windowFrame(R, x, y, w, h, {title: 'eliotbyte — Konsole', icon: 15, ...o});
  R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(x, y, w, h, 8); R.ctx.clip();
  R.rect(cx, cy, cw, ch, '#0c0c0c');
  ['Microsoft Windows [Version 10.0.26100.1742]', '(c) Microsoft Corporation. All rights reserved.', '', 'C:\\home\\eliotbyte>ls',
    'aerothemeplasma  Desktop  Documents  Downloads  Music  Pictures  Projects', '', 'C:\\home\\eliotbyte>_'].forEach((l, i) =>
    R.text(l, cx + 10, cy + 16 + i * 17, {color: '#cccccc', size: 13, mono: true}));
  R.ctx.restore();
}

export async function editor(R, x, y, w, h, o = {}) {
  const p = P(R);
  const [cx, cy, cw, ch] = await windowFrame(R, x, y, w, h, {title: 'notes.txt — Kate', icon: 102, ...o});
  R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(x, y, w, h, 8); R.ctx.clip();
  let mx = cx + 14;
  for (const m of ['File', 'Edit', 'View']) { t(R, m, mx, cy + 16, {size: 13}); R.ctx.font = `13px ${UI}`; mx += R.ctx.measureText(m).width + 22; }
  R.rect(cx, cy + 34, cw, ch - 34 - 26, p.content);
  ['Список дел', '', '- Windows 11: Mica и скругления ✔', '- центр уведомлений и календарь', '- новое контекстное меню'].forEach((l, i) =>
    R.text(l, cx + 14, cy + 52 + i * 19, {color: p.text, size: 13, mono: true}));
  t(R, 'Ln 3, Col 18   UTF-8', cx + 14, cy + ch - 13, {size: 12, color: p.sub});
  R.ctx.restore();
}

// ---------- screens ----------
const EX = [180, 40, 1000, 600];
const desktopMenu = [{text: 'View', glyph: 0xE8A9, sub: true}, {text: 'Sort by', glyph: 0xE8CB, sub: true}, {text: 'Refresh', glyph: 0xE72C}, null,
  {text: 'New', glyph: 0xE710, sub: true}, null, {text: 'Display settings', glyph: 0xE7F4}, {text: 'Personalize', glyph: 0xE771}, null,
  {text: 'Open in Terminal', glyph: 0xE756}, {text: 'Show more options', glyph: 0xE712}];
const fileMenu = [{text: 'Open', glyph: 0xE8E5, bold: true, key: 'Enter'}, {text: 'Open with', glyph: 0xE7AC, sub: true}, null,
  {text: 'Compress to...', glyph: 0xF012, sub: true}, {text: 'Copy as path', glyph: 0xE8C8, key: 'Ctrl+Shift+C'}, {text: 'Properties', glyph: 0xE946, key: 'Alt+Enter'}, null,
  {text: 'Open in Terminal', glyph: 0xE756}, {text: 'Show more options', glyph: 0xE712}];
const quick = [0xE8C6, 0xE8C8, 0xE8AC, 0xE72D, 0xE74D];
const exOpts = {path: ['Documents'], selectedTree: 'Documents'};
const appsEx = [{icon: 1023, running: true, active: true}];

export const draws = {
  desktop: async R => { await desktop(R); await taskbar(R); },
  'start-hover': async R => { await desktop(R); await taskbar(R, {start: 1}); },
  start: async R => { await desktop(R); await taskbar(R, {start: 2}); await startMenu(R, {hotApp: 'Photos'}); },
  'desktop-menu': async R => { await desktop(R); await taskbar(R); await contextMenu(R, 560, 200, desktopMenu, {hot: 0}); },
  explorer: async R => { await desktop(R); await explorer(R, ...EX, {...exOpts, hotRow: 3}); await taskbar(R, {apps: appsEx}); },
  'explorer-hover': async R => { await desktop(R); await explorer(R, ...EX, {...exOpts, selectedRow: 1, hot: 'close', hotCommand: 'View'}); await taskbar(R, {apps: [{icon: 1023, running: true, hot: true}]}); },
  'explorer-menu': async R => { await desktop(R); await explorer(R, ...EX, {...exOpts, selectedRow: 3}); await taskbar(R, {apps: appsEx}); await contextMenu(R, 560, 220, fileMenu, {hot: 4, quick}); },
  'two-windows': async R => {
    await desktop(R);
    await explorer(R, 60, 30, 760, 470, {...exOpts, active: false});
    await settings(R, 400, 150, 900, 540, {hot: 1});
    await taskbar(R, {apps: [{icon: 1023, running: true}, {glyph: 0xE713, running: true, active: true}]});
  },
  thumbnail: async R => {
    const apps = [{icon: 1023, running: true, hot: true}];
    await desktop(R); await taskbar(R, {apps});
    await thumbnail(R, 0, apps, 'Documents', 1023, async X => { await explorer(X, 0, 0, 1000, 600, exOpts); }, [1000, 600]);
  },
  jumplist: async R => { await desktop(R); await taskbar(R, {apps: appsEx}); await jumpList(R, 0, appsEx, [['Documents', 112], ['Downloads', 184], ['Pictures', 113], ['Projects', 3], ['Local Disk (C:)', 36]], {hot: 1}); },
  clock: async R => { await desktop(R); await taskbar(R, {clockHot: true}); await notificationCenter(R, false); },
  dialog: async R => { await desktop(R); await explorer(R, ...EX, {...exOpts, selectedRow: 3, active: false}); await deleteDialog(R, 470, 250); await taskbar(R, {apps: appsEx}); },
  settings: async R => { await desktop(R); await settings(R, ...EX, {hot: 0}); await taskbar(R, {apps: [{icon: 1023}, {glyph: 0xE713, running: true, active: true}]}); },
  notifications: async R => { await desktop(R); await taskbar(R); await toastStack(R, [NOTIFICATIONS.progress, NOTIFICATIONS.actions, NOTIFICATIONS.message]); },
  'notification-image': async R => { await desktop(R); await taskbar(R); await toastStack(R, [NOTIFICATIONS.image], {hover: true}); },
  'notification-history': async R => { await desktop(R); await taskbar(R, {clockHot: true}); await notificationCenter(R, true); },
  osd: async R => { await desktop(R); await taskbar(R); await volumeOsd(R, 72); },
  apps: async R => {
    await desktop(R);
    await terminal(R, 80, 50, 720, 420, {active: false});
    await editor(R, 520, 190, 700, 440);
    await taskbar(R, {apps: [{icon: 1023}, {icon: 15, running: true}, {icon: 102, running: true, active: true}]});
  },
};

export const notes = {
  desktop: '<b>Рабочий стол Windows 11.</b> Обои img0 (в тёмном режиме img19 — их задаёт dark.theme), панель задач 48 px со значками по центру, поле поиска, значки трея сгруппированы.',
  start: '<b>«Пуск» по центру:</b> поиск, «Закреплённые» сеткой 6×3, «Рекомендуемые», внизу пользователь и выключение. Скруглённые углы 8 px, акрил.',
  explorer: '<b>Проводник 24H2:</b> вкладки в заголовке, строка навигации, панель команд со значками, панель навигации с «Главная»/«Галерея», таблица, строка состояния.',
  'explorer-menu': '<b>Новое контекстное меню Windows 11:</b> сверху быстрые действия (вырезать, копировать, переименовать, поделиться, удалить), сочетания клавиш справа, «Show more options». Цвета фона и подсветки — из темы (#f9f9f9 / #2c2c2c).',
  notifications: 'Тосты уведомлений со скруглением, главная кнопка действия — в цвете акцента.',
  'notification-history': '<b>Центр уведомлений 24H2:</b> карточка уведомлений над карточкой календаря с таймером фокусировки.',
  clock: 'Календарь (нижняя карточка центра уведомлений).',
  osd: 'Индикатор громкости Windows 11 — «пилюля» по центру над панелью задач.',
  settings: '«Параметры»: слева пользователь, поиск и разделы с цветными значками, справа карточки.',
  dialog: 'Классический диалог удаления в рамке Windows 11. В оригинале в тёмном режиме такие диалоги остаются светлыми.',
};

// ---------- vanilla set ----------
const vanillaDraws = {
  ...draws,
  dialog: async R => {
    await desktop(R); await explorer(R, ...EX, {...exOpts, selectedRow: 3, active: false});
    const dark = R.dark; R.dark = false;
    try { await deleteDialog(R, 470, 250); } finally { R.dark = dark; }
    await taskbar(R, {apps: appsEx});
  },
};

export default {
  base: BASE,
  iconDir: ICONS,
  screen: PLASMA_SCREEN,
  variants: [
    {id: 'light', label: 'светлая (aero.theme)', theme: `${BASE}/aero`},
    {id: 'dark', label: 'тёмная (dark.theme)', theme: `${BASE}/aero`, dark: true},
  ],
  scenes: plasmaScenes(vanillaDraws, notes).filter(s => s.id !== 'style-picker'),
};
