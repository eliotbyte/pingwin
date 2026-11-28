// Windows 10 (22H2) — design document as code.
//
// Colours and list/menu/header bitmaps come from the Windows 10 theme
// (aero.msstyles, including its DarkMode_* classes) and icons from
// imageres.dll.mun. The shell itself (Start, Action Center, flyouts) is XAML
// in Windows 10 and not part of the theme, so those screens are drawn flat
// from measurements; numbers marked "~" are estimates to verify in a VM.
// Glyphs use Segoe MDL2 Assets, the icon font of Windows 10 itself.
//
// Windows 10 has a dark mode of its own: "system" mode (taskbar, Start,
// Action Center) and "app" mode (File Explorer, Settings) are separate.

import {wrap, NOTIFICATIONS} from './common.js';

export const BASE = 'win10';
const ICONS = `${BASE}/assets/imageres`;

export const M = {
  taskbar: {height: 40, start: 48, search: 344, taskView: 48, button: 48, tray: 260},  // ~ (40 is the default)
  start: {w: 646, h: 640, rail: 48, list: 272, tile: 100, gap: 4},  // ~
  window: {title: 31, button: 46},  // ~ caption buttons 46x30
  explorer: {ribbon: 24, nav: 34, navPane: 210, header: 25, row: 22, status: 22},  // ~
  toast: {w: 364},  // ~
  actionCenter: {w: 396},  // ~
};

// aero.theme: ColorizationColor=0XC40078D7 -> accent #0078d7
export const ACCENT = '#0078d7', ACCENT_LIGHT = '#76b9ed';

// Two independent modes, like Windows 10: system (taskbar/Start/Action
// Center) and apps (Explorer, Settings, dialogs).
export const sysDark = R => R.dark || R.variant === 'default';
export const appDark = R => R.dark;

const SYS = {
  dark: {bg: 'rgba(31,31,31,0.86)', solid: '#1f1f1f', text: '#ffffff', sub: '#a6a6a6', hover: 'rgba(255,255,255,0.10)', active: 'rgba(255,255,255,0.16)', line: 'rgba(255,255,255,0.12)', field: '#3c3c3c', fieldText: '#c4c4c4'},
  light: {bg: 'rgba(228,228,228,0.86)', solid: '#e4e4e4', text: '#000000', sub: '#5d5d5d', hover: 'rgba(0,0,0,0.07)', active: 'rgba(0,0,0,0.12)', line: 'rgba(0,0,0,0.12)', field: '#ffffff', fieldText: '#5d5d5d'},
};
const APP = {
  // DarkMode::ItemsView FILLCOLOR #202020, ExplorerNavPane #191919,
  // ExplorerStatusBar #333333 / #dedede, header text #dedede (theme)
  dark: {window: '#202020', nav: '#191919', title: '#202020', text: '#ffffff', sub: '#9d9d9d', line: '#3b3b3b', status: '#333333', statusText: '#dedede', header: '#dedede', field: '#2b2b2b', fieldLine: '#5a5a5a', button: '#333333', buttonLine: '#6b6b6b', menuBg: '#2b2b2b', menuText: '#ffffff', ribbon: '#2b2b2b', link: '#4cc2ff'},
  light: {window: '#ffffff', nav: '#ffffff', title: '#ffffff', text: '#000000', sub: '#6d6d6d', line: '#e5e5e5', status: '#ffffff', statusText: '#000000', header: '#4c607a', field: '#ffffff', fieldLine: '#d9d9d9', button: '#e1e1e1', buttonLine: '#adadad', menuBg: '#eeeeee', menuText: '#000000', ribbon: '#f5f6f7', link: '#0066cc'},
};
export const S = R => SYS[sysDark(R) ? 'dark' : 'light'];
export const A = R => APP[appDark(R) ? 'dark' : 'light'];
const dk = (R, light, dark) => (appDark(R) ? dark : light);

const FONT = '12px "Segoe UI", sans-serif';
export function glyph(R, code, x, y, size, color, align = 'center') {
  const c = R.ctx; c.save();
  c.font = `${size}px "Segoe MDL2 Assets"`; c.textAlign = align; c.textBaseline = 'middle'; c.fillStyle = color;
  c.fillText(String.fromCharCode(code), x, y); c.restore();
}
export const icon = (R, id, size, x, y, s2) => R.picture(`${ICONS}/icon_${id}_${size}.png`, x, y, s2 ?? size, s2 ?? size);

// Flat four-pane Windows logo.
function logo(R, cx, cy, size, color) {
  const h = Math.round(size / 2) - 1;
  R.rect(cx - h - 1, cy - h - 1, h, h, color); R.rect(cx + 1, cy - h - 1, h, h, color);
  R.rect(cx - h - 1, cy + 1, h, h, color); R.rect(cx + 1, cy + 1, h, h, color);
}

// Acrylic: blurred backdrop with a tint, Windows 10's "transparency effects".
async function acrylic(R, x, y, w, h, tint) {
  const c = R.ctx, snap = document.createElement('canvas'); snap.width = R.W; snap.height = R.H;
  snap.getContext('2d').drawImage(c.canvas, 0, 0);
  c.save(); c.beginPath(); c.rect(x, y, w, h); c.clip();
  c.filter = 'blur(20px)'; c.drawImage(snap, 0, 0); c.filter = 'none';
  c.fillStyle = tint; c.fillRect(x, y, w, h);
  c.restore();
}

function shadow(R, fn) {
  const c = R.ctx; c.save(); c.shadowColor = 'rgba(0,0,0,0.4)'; c.shadowBlur = 18; c.shadowOffsetY = 4; fn(); c.restore();
}

// ---------- desktop & taskbar ----------
export async function desktop(R) {
  await R.wallpaper(`${BASE}/assets/wallpaper.jpg`);
  await icon(R, 55, 48, 18, 10);
  R.text('Recycle Bin', 42, 70, {align: 'center', color: '#fff', shadow: 'rgba(0,0,0,0.9)', size: 12});
}

export async function taskbar(R, o = {}) {
  const T = M.taskbar, s = S(R), y = R.H - T.height;
  await acrylic(R, 0, y, R.W, T.height, s.bg);
  // Start.
  if (o.start) R.rect(0, y, T.start, T.height, o.start === 2 ? s.active : s.hover);
  logo(R, T.start / 2, y + T.height / 2, 16, o.start ? ACCENT_LIGHT : s.text);
  // Search box.
  const sx = T.start;
  R.rect(sx, y, T.search, T.height, s.field);
  glyph(R, 0xE721, sx + 20, y + 20, 15, s.fieldText);
  R.text('Type here to search', sx + 40, y + 20, {color: s.fieldText, size: 13});
  // Task view and apps.
  let x = sx + T.search;
  glyph(R, 0xE7C4, x + T.taskView / 2, y + 20, 16, s.text); x += T.taskView;
  const apps = o.apps || [{icon: 1023}];
  for (const a of apps) {
    if (a.active) R.rect(x, y, T.button, T.height, s.active);
    else if (a.hot) R.rect(x, y, T.button, T.height, s.hover);
    if (a.glyph) glyph(R, a.glyph, x + 24, y + 20, 20, a.color || s.text);
    else await icon(R, a.icon, 32, x + 12, y + 8, 24);
    if (a.running || a.active) R.rect(a.active ? x : x + 6, R.H - 2, a.active ? T.button : T.button - 12, 2, ACCENT_LIGHT);
    x += T.button;
  }
  // Tray.
  let tx = R.W - 6 - 40;
  glyph(R, 0xE91C, tx + 20, y + 20, 16, s.text);           // Action Center
  tx -= 74;
  if (o.clockHot) R.rect(tx, y, 74, T.height, s.hover);
  R.text(o.time || '15:42', tx + 37, y + 13, {align: 'center', color: s.text, size: 12});
  R.text(o.date || '28.11.2026', tx + 37, y + 28, {align: 'center', color: s.text, size: 12});
  tx -= 40; R.text('ENG', tx + 20, y + 20, {align: 'center', color: s.text, size: 12});
  tx -= 28; glyph(R, 0xE767, tx + 14, y + 20, 16, s.text);
  tx -= 28; glyph(R, 0xE701, tx + 14, y + 20, 16, s.text);
  tx -= 28; glyph(R, 0xE70E, tx + 14, y + 20, 12, s.text);
  R.line(R.W - 6, y, R.W - 6, R.H, s.line);
}

export const taskX = i => M.taskbar.start + M.taskbar.search + M.taskbar.taskView + i * M.taskbar.button;

// ---------- Start ----------
export async function startMenu(R, o = {}) {
  const T = M.start, s = S(R), x = 0, y = R.H - M.taskbar.height - T.h;
  shadow(R, () => R.rect(x, y, T.w, T.h, s.solid));
  await acrylic(R, x, y, T.w, T.h, sysDark(R) ? 'rgba(31,31,31,0.9)' : 'rgba(228,228,228,0.92)');
  // Rail.
  glyph(R, 0xE700, x + 24, y + 24, 16, s.text);
  const rail = [[0xE77B, 'eliotbyte'], [0xE8A5, 'Documents'], [0xE91B, 'Pictures'], [0xE713, 'Settings'], [0xE7E8, 'Power']];
  rail.forEach(([g], i) => glyph(R, g, x + 24, y + T.h - 24 - (rail.length - 1 - i) * 48, 16, s.text));
  // App list.
  const lx = x + T.rail + 8;
  let ly = y + 14;
  const section = t => { R.text(t, lx + 4, ly + 10, {color: s.text, size: 12, weight: 600}); ly += 30; };
  const app = async (name, ic, hot) => {
    if (hot) R.rect(lx - 4, ly - 2, T.list, 40, s.hover);
    R.rect(lx, ly + 2, 32, 32, ACCENT);
    if (typeof ic === 'number' && ic > 0xE000) glyph(R, ic, lx + 16, ly + 18, 16, '#fff'); else await icon(R, ic, 32, lx + 4, ly + 6, 24);
    R.text(name, lx + 44, ly + 18, {color: s.text, size: 13});
    ly += 40;
  };
  section('Recently added');
  await app('Konsole', 0xE756);
  section('Most used');
  await app('File Explorer', 1023, o.hotApp === 0); await app('Settings', 0xE713); await app('Kate', 0xE70F); await app('Calculator', 0xE8EF);
  section('A');
  await app('Alarms & Clock', 0xE917); await app('Calendar', 0xE787);
  section('C');
  await app('Camera', 0xE722);
  // Tiles.
  const tx0 = x + T.rail + T.list + 24;
  let ty = y + 14;
  const groups = [['Productivity', [['Mail', 0xE715], ['Calendar', 0xE787], ['Photos', 0xE91B], ['Microsoft Store', 0xE719], ['Movies & TV', 0xE8B2], ['Weather', 0xE706]]],
    ['Explore', [['Microsoft Edge', 0xE774], ['Spotify', 0xE8D6], ['Calculator', 0xE8EF]]]];
  for (const [title, tiles] of groups) {
    R.text(title, tx0, ty + 10, {color: s.text, size: 12, weight: 600}); ty += 26;
    tiles.forEach(([name, g], i) => {
      const cx = tx0 + (i % 3) * (T.tile + T.gap), cy = ty + Math.floor(i / 3) * (T.tile + T.gap);
      R.rect(cx, cy, T.tile, T.tile, o.hotTile === name ? '#1a86d9' : ACCENT);
      if (o.hotTile === name) R.rect(cx, cy, T.tile, T.tile, null, 'rgba(255,255,255,0.6)');
      glyph(R, g, cx + T.tile / 2, cy + T.tile / 2 - 6, 32, '#fff');
      R.text(name, cx + 8, cy + T.tile - 12, {color: '#fff', size: 11, width: T.tile - 12});
    });
    ty += Math.ceil(tiles.length / 3) * (T.tile + T.gap) + 16;
  }
}

// ---------- windows ----------
export async function windowFrame(R, x, y, w, h, o = {}) {
  const a = A(R), W = M.window, active = o.active !== false;
  shadow(R, () => R.rect(x, y, w, h, a.window));
  R.rect(x, y, w, W.title, a.title);
  if (o.icon) await icon(R, o.icon, 16, x + 8, y + 8);
  R.text(o.title || '', x + (o.icon ? 32 : 10), y + W.title / 2, {color: active ? a.text : a.sub, size: 12});
  const bx = x + w - 3 * W.button;
  [[0xE921, 'min'], [0xE922, 'max'], [0xE8BB, 'close']].forEach(([g, k], i) => {
    if (o.closeOnly && k !== 'close') return;
    const cx = bx + i * W.button, hot = o.hot === k;
    if (hot) R.rect(cx, y, W.button, W.title - 1, k === 'close' ? '#e81123' : (appDark(R) ? 'rgba(255,255,255,0.1)' : 'rgba(0,0,0,0.1)'));
    glyph(R, g, cx + W.button / 2, y + W.title / 2, 10, hot && k === 'close' ? '#fff' : (active ? a.text : a.sub));
  });
  R.rect(x, y, w, h, null, active ? (appDark(R) ? '#4d4d4d' : '#9a9a9a') : (appDark(R) ? '#3a3a3a' : '#c8c8c8'));
  return [x + 1, y + W.title, w - 2, h - W.title - 1];
}

const listCls = R => (appDark(R) ? 'DarkMode_ItemsView::ListView' : 'ItemsView::ListView');
const headerCls = R => (appDark(R) ? 'DarkMode_ItemsView::Header' : 'ItemsView::Header');
const treeCls = R => (appDark(R) ? 'DarkMode_Explorer::TreeView' : 'Explorer::TreeView');

export const docs = [
  ['Documents', '27.11.2026 22:50', 'File folder', '', 3],
  ['Downloads', '15.08.2026 15:18', 'File folder', '', 184],
  ['Projects', '14.08.2026 16:00', 'File folder', '', 3],
  ['report.docx', '28.11.2026 10:12', 'Microsoft Word Document', '24 KB', 2],
  ['notes.txt', '28.11.2026 9:40', 'Text Document', '2 KB', 102],
  ['photo.jpg', '18.04.2026 19:07', 'JPEG image', '1 860 KB', 70],
];

export async function explorer(R, x, y, w, h, o = {}) {
  const a = A(R), E = M.explorer;
  const [cx, cy0, cw, ch0] = await windowFrame(R, x, y, w, h, {title: o.title || 'Documents', icon: 1023, ...o});
  let cy = cy0;
  // Ribbon tabs (collapsed ribbon is the default).
  R.rect(cx, cy, cw, E.ribbon, a.ribbon);
  R.rect(cx, cy, 52, E.ribbon, '#1979ca'); R.text('File', cx + 26, cy + 12, {align: 'center', color: '#fff', size: 12});
  let tx = cx + 64;
  for (const t of ['Home', 'Share', 'View']) { R.text(t, tx, cy + 12, {color: a.text, size: 12}); R.ctx.font = FONT; tx += R.ctx.measureText(t).width + 22; }
  glyph(R, 0xE70D, cx + cw - 40, cy + 12, 10, a.text); glyph(R, 0xE897, cx + cw - 16, cy + 12, 14, '#1979ca');
  cy += E.ribbon;
  // Navigation bar.
  R.rect(cx, cy, cw, E.nav, a.window);
  glyph(R, 0xE72B, cx + 16, cy + 17, 14, a.sub); glyph(R, 0xE72A, cx + 42, cy + 17, 14, a.sub);
  glyph(R, 0xE70D, cx + 62, cy + 17, 8, a.sub); glyph(R, 0xE74A, cx + 82, cy + 17, 14, a.text);
  const ax = cx + 100, aw = cw - 100 - 230;
  R.rect(ax, cy + 5, aw, 24, a.field, a.fieldLine);
  await icon(R, o.folderIcon || 112, 16, ax + 6, cy + 9);
  let crumbX = ax + 30;
  for (const part of (o.path || ['This PC', 'Documents'])) {
    glyph(R, 0xE76C, crumbX, cy + 17, 8, a.sub);
    R.text(part, crumbX + 10, cy + 17, {color: a.text, size: 12}); R.ctx.font = FONT; crumbX += 24 + R.ctx.measureText(part).width;
  }
  glyph(R, 0xE72C, ax + aw - 14, cy + 17, 12, a.sub);
  R.rect(ax + aw + 8, cy + 5, 214, 24, a.field, a.fieldLine);
  R.text(`Search ${(o.path || ['Documents']).slice(-1)[0]}`, ax + aw + 16, cy + 17, {color: a.sub, size: 12});
  glyph(R, 0xE721, ax + aw + 206, cy + 17, 12, a.sub);
  cy += E.nav;
  const bodyH = ch0 - (cy - cy0) - E.status;
  // Navigation pane.
  R.rect(cx, cy, E.navPane, bodyH, a.nav);
  const tree = [[0xE734, 1024, 'Quick access', 0], [0, 183, 'Desktop', 1], [0, 184, 'Downloads', 1], [0, 112, 'Documents', 1], [0, 113, 'Pictures', 1],
    null, [0xE753, 1043, 'OneDrive', 0], null, [0, 109, 'This PC', 0], [0, 36, 'Local Disk (C:)', 1], null, [0, 25, 'Network', 0]];
  let ty = cy + 8;
  for (const n of tree) {
    if (!n) { ty += 8; continue; }
    const [, ic, name, lvl] = n;
    if (o.selectedTree === name) await R.themed(treeCls(R), 1, 3, cx + 2, ty, E.navPane - 6, 22);
    glyph(R, 0xE76C, cx + 14 + lvl * 16, ty + 11, 8, a.sub);
    await icon(R, ic, 16, cx + 26 + lvl * 16, ty + 3);
    R.text(name, cx + 48 + lvl * 16, ty + 11, {color: a.text, size: 12});
    ty += 22;
  }
  // Details view.
  const lx = cx + E.navPane, lw = cw - E.navPane;
  R.rect(lx, cy, lw, bodyH, a.window);
  const cols = [['Name', 240], ['Date modified', 140], ['Type', 170], ['Size', 90]];
  let hx = lx + 12;
  for (const [t, w2] of cols) {
    await R.themed(headerCls(R), 1, 1, hx, cy + 2, w2, E.header);
    R.text(t, hx + 6, cy + 2 + E.header / 2, {color: a.header, size: 12});
    hx += w2;
  }
  let ry = cy + E.header + 6;
  for (const [i, r] of (o.rows || docs).entries()) {
    const st = o.selectedRow === i ? 3 : o.hotRow === i ? 2 : 0;
    if (st) await R.themed(listCls(R), 1, st, lx + 12, ry, cols.reduce((s2, c2) => s2 + c2[1], 0), E.row);
    await icon(R, r[4] || 3, 16, lx + 18, ry + 3);
    let cx2 = lx + 12;
    cols.forEach(([, w2], j) => { R.text(r[j], cx2 + (j ? 6 : 28), ry + E.row / 2, {color: j ? a.sub : a.text, size: 12, width: w2 - 30}); cx2 += w2; });
    ry += E.row;
  }
  // Status bar.
  const sy = cy + bodyH;
  R.rect(cx, sy, cw, E.status, a.status);
  const sel = o.selectedRow != null ? `   1 item selected  ${(o.rows || docs)[o.selectedRow][3] || ''}` : '';
  R.text(`${(o.rows || docs).length} items${sel}`, cx + 8, sy + E.status / 2, {color: a.statusText, size: 12});
  glyph(R, 0xE8FD, cx + cw - 36, sy + 11, 12, a.statusText); glyph(R, 0xE8A9, cx + cw - 16, sy + 11, 12, a.sub);
}

// Context menu: the Windows 10 "immersive" menu (ImmersiveStart::Menu).
export async function contextMenu(R, x, y, items, o = {}) {
  const dark = appDark(R), cls = dark ? 'DarkMode_ImmersiveStart::Menu' : 'ImmersiveStart::Menu';
  const bg = dark ? '#2b2b2b' : '#eeeeee', text = dark ? '#ffffff' : '#000000', dis = '#6d6d6d';
  const item = 24, sep = 9, w = 240;
  const h = items.reduce((s2, it) => s2 + (it ? item : sep), 0) + 8;
  shadow(R, () => R.rect(x, y, w, h, bg));
  R.rect(x, y, w, h, null, dark ? '#a0a0a0' : '#a0a0a0');
  let iy = y + 4;
  for (const [i, it] of items.entries()) {
    if (!it) { R.line(x + 30, iy + 4, x + w - 2, iy + 4, dark ? '#808080' : '#d0d0d0'); iy += sep; continue; }
    if (o.hot === i) await R.themed(cls, 14, 2, x + 2, iy, w - 4, item);
    if (it.icon) await icon(R, it.icon, 16, x + 8, iy + 4);
    R.text(it.text, x + 34, iy + item / 2, {color: it.disabled ? dis : text, size: 12, weight: it.bold ? 600 : 400});
    if (it.sub) glyph(R, 0xE76C, x + w - 14, iy + item / 2, 9, text);
    iy += item;
  }
}

// ---------- flyouts ----------
export async function thumbnail(R, i, title, iconId, draw, size) {
  const s = S(R), w = 220, ih = 130, h = 34 + ih + 10, x = Math.max(4, taskX(i) + 24 - w / 2), y = R.H - M.taskbar.height - h;
  await acrylic(R, x, y, w, h, sysDark(R) ? 'rgba(31,31,31,0.92)' : 'rgba(228,228,228,0.95)');
  R.rect(x, y, w, h, s.hover);
  await icon(R, iconId, 16, x + 10, y + 9);
  R.text(title, x + 34, y + 17, {color: s.text, size: 12});
  R.rect(x + w - 34, y, 34, 34, '#e81123'); glyph(R, 0xE8BB, x + w - 17, y + 17, 10, '#fff');
  const shot = await R.offscreen(size[0], size[1], draw);
  const k = Math.min((w - 20) / size[0], ih / size[1]);
  R.ctx.drawImage(shot, x + (w - size[0] * k) / 2, y + 34 + (ih - size[1] * k) / 2, size[0] * k, size[1] * k);
}

export async function jumpList(R, i, items, o = {}) {
  const s = S(R), w = 256, rowH = 36, foot = [['File Explorer', 1023], ['Unpin from taskbar', 0xE77A], ['Close window', 0xE8BB]];
  const h = 40 + items.length * rowH + 12 + foot.length * rowH + 8, x = Math.max(4, taskX(i) - 20), y = R.H - M.taskbar.height - h;
  shadow(R, () => R.rect(x, y, w, h, s.solid));
  await acrylic(R, x, y, w, h, sysDark(R) ? 'rgba(31,31,31,0.94)' : 'rgba(228,228,228,0.96)');
  R.text('Frequent', x + 14, y + 22, {color: s.text, size: 13, weight: 600});
  let iy = y + 40;
  for (const [k, [t, ic]] of items.entries()) {
    if (o.hot === k) R.rect(x, iy, w, rowH, s.hover);
    await icon(R, ic, 16, x + 14, iy + 10);
    R.text(t, x + 44, iy + rowH / 2, {color: s.text, size: 12});
    iy += rowH;
  }
  R.line(x, iy + 6, x + w, iy + 6, s.line); iy += 12;
  for (const [t, ic] of foot) {
    if (ic > 0xE000) glyph(R, ic, x + 22, iy + rowH / 2, 12, s.text); else await icon(R, ic, 16, x + 14, iy + 10);
    R.text(t, x + 44, iy + rowH / 2, {color: s.text, size: 12});
    iy += rowH;
  }
}

export async function clock(R) {
  const s = S(R), w = 360, h = 520, x = R.W - w - 6, y = R.H - M.taskbar.height - h;
  shadow(R, () => R.rect(x, y, w, h, s.solid));
  await acrylic(R, x, y, w, h, sysDark(R) ? 'rgba(31,31,31,0.94)' : 'rgba(228,228,228,0.96)');
  R.text('15:42:07', x + 22, y + 44, {color: s.text, size: 44, weight: 300});
  R.text('Saturday, November 28, 2026', x + 24, y + 84, {color: ACCENT_LIGHT, size: 13});
  R.line(x + 14, y + 104, x + w - 14, y + 104, s.line);
  R.text('November 2026', x + 24, y + 128, {color: s.text, size: 13, weight: 600});
  glyph(R, 0xE70E, x + w - 66, y + 128, 12, s.text); glyph(R, 0xE70D, x + w - 32, y + 128, 12, s.text);
  const days = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'], cw = 46;
  days.forEach((d, k) => R.text(d, x + 22 + k * cw + 14, y + 160, {align: 'center', color: s.text, size: 12}));
  // November 2026 starts on Sunday: first row begins with 26 Oct.
  for (let k = 0; k < 42; k++) {
    const day = k - 5, label = day < 1 ? 31 + day - 1 + 1 : day > 30 ? day - 30 : day;
    const cx = x + 22 + (k % 7) * cw + 14, cy = y + 192 + Math.floor(k / 7) * 40;
    const today = day === 28;
    if (today) { R.rect(cx - 19, cy - 17, 38, 34, ACCENT); }
    R.text(String(label), cx, cy, {align: 'center', color: today ? '#fff' : (day >= 1 && day <= 30 ? s.text : s.sub), size: 13});
  }
  R.line(x + 14, y + h - 70, x + w - 14, y + h - 70, s.line);
  R.text('Today', x + 24, y + h - 46, {color: s.text, size: 13, weight: 600});
  R.text('No events', x + 24, y + h - 22, {color: s.sub, size: 12});
}

// Toast notification (Windows 10 style).
export async function toast(R, x, y, n, o = {}) {
  const s = S(R), w = M.toast.w, pad = 14, c = R.ctx;
  const body = wrap(c, n.body, '13px "Segoe UI"', w - 2 * pad - (n.image ? 0 : 60));
  let h = pad + 22 + 22 + body.length * 18 + pad;
  if (n.image) h += 150;
  if (n.progress != null) h += 46;
  if (n.actions) h += 44;
  if (n.reply) h += 44;
  if (!o.probe) {
    shadow(R, () => R.rect(x, y, w, h, s.solid));
    R.rect(x, y, w, h, sysDark(R) ? '#1f1f1f' : '#f2f2f2', s.line);
    if (n.critical) R.rect(x, y, 3, h, '#e81123');
  }
  const appIcon = {Telegram: 1010, Discover: 78, Dolphin: 3, Power: 84, Spectacle: 70}[n.app] || 3;
  await icon(R, appIcon, 16, x + pad, y + pad);
  R.text(n.app, x + pad + 24, y + pad + 8, {color: s.sub, size: 12});
  if (o.hover) { glyph(R, 0xE712, x + w - 44, y + pad + 8, 12, s.sub); glyph(R, 0xE8BB, x + w - 18, y + pad + 8, 10, s.text); }
  let cy = y + pad + 28;
  if (n.image) { await R.picture(`${BASE}/assets/thumb_wallpaper.jpg`, x + pad, cy, w - 2 * pad, 140); cy += 150; }
  else await icon(R, appIcon, 48, x + pad, cy);
  const tx = x + pad + (n.image ? 0 : 60);
  R.text(n.title, tx, cy + 9, {color: s.text, size: 14, weight: 600});
  cy += 22;
  for (const line of body) { R.text(line, tx, cy + 9, {color: s.sub, size: 13}); cy += 18; }
  if (n.progress != null) {
    cy += 10;
    R.text('report.docx', tx, cy + 6, {color: s.sub, size: 12});
    R.rect(tx, cy + 18, w - pad - tx + x, 4, sysDark(R) ? '#4a4a4a' : '#cccccc');
    R.rect(tx, cy + 18, Math.round((w - pad - tx + x) * n.progress / 100), 4, ACCENT_LIGHT);
    R.text(n.detail, tx, cy + 34, {color: s.sub, size: 11});
    cy += 46;
  }
  const btn = sysDark(R) ? 'rgba(255,255,255,0.14)' : 'rgba(0,0,0,0.08)';
  if (n.actions) {
    cy += 8;
    const bw = (w - 2 * pad - 8) / n.actions.length;
    n.actions.forEach((t, k) => { R.rect(x + pad + k * (bw + 8), cy, bw, 32, btn); R.text(t, x + pad + k * (bw + 8) + bw / 2, cy + 16, {align: 'center', color: s.text, size: 13}); });
    cy += 44;
  }
  if (n.reply) {
    cy += 8;
    R.rect(x + pad, cy, w - 2 * pad - 40, 32, sysDark(R) ? '#2b2b2b' : '#ffffff', s.line);
    R.text('Type a reply', x + pad + 10, cy + 16, {color: s.sub, size: 13});
    R.rect(x + w - pad - 32, cy, 32, 32, btn); glyph(R, 0xE724, x + w - pad - 16, cy + 16, 14, s.text);
  }
  return h;
}

export async function toastStack(R, list, o = {}) {
  const x = R.W - M.toast.w - 16;
  const probe = {...R, ctx: document.createElement('canvas').getContext('2d'), picture: async () => {}, rect() {}, line() {}, text() {}};
  const hs = [];
  for (const n of list) hs.push(await toast(probe, 0, 0, n, {probe: true}));
  let bottom = R.H - M.taskbar.height - 16;
  for (let i = list.length - 1; i >= 0; i--) { bottom -= hs[i]; await toast(R, x, bottom, list[i], o); bottom -= 8; }
}

export async function actionCenter(R) {
  const s = S(R), w = M.actionCenter.w, x = R.W - w, y = 0, h = R.H - M.taskbar.height;
  shadow(R, () => R.rect(x, y, w, h, s.solid));
  await acrylic(R, x, y, w, h, sysDark(R) ? 'rgba(31,31,31,0.92)' : 'rgba(228,228,228,0.95)');
  R.text('Manage notifications', x + w - 16, y + 22, {color: ACCENT_LIGHT, size: 12, align: 'right'});
  const groups = [['Telegram', [['Anna', 'Встречаемся в 7 у метро?'], ['Max', 'Скинул файлы в чат']]], ['Discover', [['Доступны обновления', 'Готово к установке 12 обновлений.']]], ['Dolphin', [['Копирование завершено', '3 файла скопированы в Documents']]]];
  let gy = y + 50;
  for (const [app, items] of groups) {
    R.text(app, x + 16, gy, {color: s.text, size: 13, weight: 600}); gy += 16;
    for (const [t, b] of items) {
      R.rect(x + 8, gy, w - 16, 62, sysDark(R) ? 'rgba(255,255,255,0.06)' : 'rgba(255,255,255,0.6)');
      R.text(t, x + 20, gy + 20, {color: s.text, size: 13, weight: 600});
      R.text(b, x + 20, gy + 42, {color: s.sub, size: 12, width: w - 40});
      gy += 68;
    }
    gy += 12;
  }
  R.text('Clear all notifications', x + w - 16, h - 236, {color: s.text, size: 12, align: 'right'});
  R.text('Collapse', x + 16, h - 236, {color: s.text, size: 12});
  // Quick actions.
  const qa = [['Tablet mode', 0xE70A, 0], ['Network', 0xE701, 1], ['All settings', 0xE713, 0], ['Airplane mode', 0xE709, 0], ['Location', 0xE81D, 1], ['Focus assist', 0xE708, 0], ['Night light', 0xE793, 1], ['Project', 0xE7F4, 0]];
  const tw = (w - 16 - 3 * 2) / 4, th = 58;
  qa.forEach(([t, g, on], k) => {
    const tx = x + 8 + (k % 4) * (tw + 2), ty = h - 210 + Math.floor(k / 4) * (th + 2);
    R.rect(tx, ty, tw, th, on ? ACCENT : (sysDark(R) ? 'rgba(255,255,255,0.12)' : 'rgba(0,0,0,0.08)'));
    glyph(R, g, tx + 14, ty + 18, 14, on ? '#fff' : s.text, 'left');
    R.text(t, tx + 8, ty + 44, {color: on ? '#fff' : s.text, size: 11, width: tw - 12});
  });
  // Brightness slider.
  const by = h - 70;
  glyph(R, 0xE706, x + 24, by + 10, 16, s.text);
  R.rect(x + 50, by + 8, w - 80, 4, sysDark(R) ? '#5a5a5a' : '#b0b0b0'); R.rect(x + 50, by + 8, (w - 80) * 0.6, 4, ACCENT_LIGHT);
  R.rect(x + 50 + (w - 80) * 0.6 - 4, by, 8, 20, ACCENT_LIGHT);
}

export async function volumeOsd(R, value) {
  // Windows 10 shows the volume OSD in the top-left corner.
  const s = S(R), x = 50, y = 60, w = 66, h = 166;
  shadow(R, () => R.rect(x, y, w, h, s.solid));
  R.rect(x, y, w, h, sysDark(R) ? '#1f1f1f' : '#e4e4e4');
  R.rect(x + w / 2 - 2, y + 20, 4, 90, sysDark(R) ? '#5a5a5a' : '#b0b0b0');
  R.rect(x + w / 2 - 2, y + 20 + 90 * (1 - value / 100), 4, 90 * value / 100, ACCENT_LIGHT);
  R.rect(x + w / 2 - 4, y + 16 + 90 * (1 - value / 100), 8, 8, ACCENT_LIGHT);
  R.text(String(value), x + w / 2, y + 128, {align: 'center', color: s.text, size: 14});
  glyph(R, 0xE767, x + w / 2, y + 150, 16, s.text);
}

export async function deleteDialog(R, x, y) {
  const a = A(R), w = 440, h = 200;
  const [cx, cy, cw, ch] = await windowFrame(R, x, y, w, h, {title: 'Delete File', closeOnly: true});
  R.rect(cx, cy, cw, ch, a.window);
  R.text('Are you sure you want to move this file to the Recycle Bin?', cx + 16, cy + 24, {color: a.text, size: 12});
  await icon(R, 2, 48, cx + 20, cy + 46);
  R.text('report.docx', cx + 84, cy + 54, {color: a.text, size: 12});
  R.text('Type: Microsoft Word Document', cx + 84, cy + 72, {color: a.sub, size: 12});
  R.text('Size: 24.0 KB', cx + 84, cy + 88, {color: a.sub, size: 12});
  R.text('Date modified: 28.11.2026 10:12', cx + 84, cy + 104, {color: a.sub, size: 12});
  const fy = cy + ch - 44;
  R.rect(cx, fy, cw, 44, dk(R, '#f0f0f0', '#2b2b2b'));
  [['Yes', true], ['No', false]].forEach(([t, def], k) => {
    const bx = cx + cw - 2 * 84 - 12 + k * 84;
    R.rect(bx, fy + 10, 75, 23, a.button, def ? ACCENT : a.buttonLine);
    if (def) R.rect(bx + 1, fy + 11, 73, 21, null, ACCENT);
    R.text(t, bx + 37, fy + 21, {align: 'center', color: a.text, size: 12});
  });
}

export async function settings(R, x, y, w, h, o = {}) {
  const a = A(R);
  const [cx, cy, cw, ch] = await windowFrame(R, x, y, w, h, {title: 'Settings', ...o});
  R.rect(cx, cy, cw, ch, dk(R, '#ffffff', '#000000'));
  R.text('Windows Settings', cx + cw / 2, cy + 50, {align: 'center', color: a.text, size: 28, weight: 300});
  R.rect(cx + cw / 2 - 180, cy + 86, 360, 32, a.field, a.fieldLine);
  R.text('Find a setting', cx + cw / 2 - 168, cy + 102, {color: a.sub, size: 13});
  glyph(R, 0xE721, cx + cw / 2 + 162, cy + 102, 13, a.sub);
  const items = [[0xE7F8, 'System', 'Display, sound, notifications, power'], [0xE772, 'Devices', 'Bluetooth, printers, mouse'], [0xE8EA, 'Phone', 'Link your Android, iPhone'],
    [0xE774, 'Network & Internet', 'Wi-Fi, airplane mode, VPN'], [0xE771, 'Personalization', 'Background, lock screen, colors'], [0xE71D, 'Apps', 'Uninstall, defaults, optional features'],
    [0xE77B, 'Accounts', 'Your accounts, email, sync, work, family'], [0xE775, 'Time & Language', 'Speech, region, date'], [0xE7FC, 'Gaming', 'Xbox Game Bar, captures, Game Mode'],
    [0xE776, 'Ease of Access', 'Narrator, magnifier, high contrast'], [0xE721, 'Search', 'Find my files, permissions'], [0xE72E, 'Privacy', 'Location, camera, microphone'], [0xE895, 'Update & Security', 'Windows Update, recovery, backup']];
  const colW = 240, cols = Math.min(4, Math.floor((cw - 60) / colW)), x0 = cx + (cw - cols * colW) / 2;
  items.forEach(([g, t, sub], k) => {
    const ix = x0 + (k % cols) * colW, iy = cy + 150 + Math.floor(k / cols) * 84;
    if (o.hot === k) R.rect(ix - 6, iy - 8, colW - 12, 72, null, dk(R, '#cccccc', '#555555'));
    glyph(R, g, ix + 20, iy + 18, 28, ACCENT);
    R.text(t, ix + 52, iy + 10, {color: a.text, size: 14});
    wrap(R.ctx, sub, '12px "Segoe UI"', colW - 70).forEach((l, j) => R.text(l, ix + 52, iy + 30 + j * 16, {color: a.sub, size: 12}));
  });
}

export async function terminal(R, x, y, w, h, o = {}) {
  const [cx, cy, cw, ch] = await windowFrame(R, x, y, w, h, {title: 'C:\\home\\eliotbyte — Konsole', icon: 15, ...o});
  R.rect(cx, cy, cw, ch, '#0c0c0c');
  ['Microsoft Windows [Version 10.0.19045.6456]', '(c) Microsoft Corporation. All rights reserved.', '', 'C:\\home\\eliotbyte>ls',
    'aerothemeplasma  Desktop  Documents  Downloads  Music  Pictures  Projects', '', 'C:\\home\\eliotbyte>_'].forEach((l, i) =>
    R.text(l, cx + 8, cy + 14 + i * 16, {color: '#cccccc', size: 13, mono: true}));
}

export async function editor(R, x, y, w, h, o = {}) {
  const a = A(R);
  const [cx, cy, cw, ch] = await windowFrame(R, x, y, w, h, {title: 'notes.txt — Kate', icon: 102, ...o});
  R.rect(cx, cy, cw, 20, a.window);
  let mx = cx + 8;
  for (const m of ['File', 'Edit', 'Format', 'View', 'Help']) { R.text(m, mx, cy + 10, {color: a.text, size: 12}); R.ctx.font = FONT; mx += R.ctx.measureText(m).width + 16; }
  R.rect(cx, cy + 20, cw, ch - 20, a.window);
  R.line(cx, cy + 20, cx + cw, cy + 20, a.line);
  ['Список дел', '', '- Windows 10: светлая и тёмная ✔', '- Action Center и тосты', '- плитки в «Пуске»'].forEach((l, i) =>
    R.text(l, cx + 8, cy + 36 + i * 18, {color: a.text, size: 13, mono: true}));
}

// ---------- screens ----------
const EX = [180, 50, 980, 600];
const desktopMenu = [{text: 'View', sub: true}, {text: 'Sort by', sub: true}, {text: 'Refresh'}, null, {text: 'Paste', disabled: true}, {text: 'Paste shortcut', disabled: true},
  null, {text: 'New', sub: true}, null, {text: 'Display settings', icon: 101}, {text: 'Personalize', icon: 197}];
const fileMenu = [{text: 'Open', bold: true}, {text: 'Edit'}, {text: 'New'}, {text: 'Print'}, null, {text: 'Share'}, {text: 'Open with', sub: true}, {text: 'Give access to', sub: true},
  {text: 'Restore previous versions'}, null, {text: 'Send to', sub: true}, null, {text: 'Cut'}, {text: 'Copy'}, null, {text: 'Create shortcut'}, {text: 'Delete'}, {text: 'Rename'}, null, {text: 'Properties'}];
const exOpts = {path: ['This PC', 'Documents'], selectedTree: 'Documents'};
const runningEx = [{icon: 1023, running: true, active: true}];

export const draws = {
  desktop: async R => { await desktop(R); await taskbar(R); },
  'start-hover': async R => { await desktop(R); await taskbar(R, {start: 1}); },
  start: async R => { await desktop(R); await taskbar(R, {start: 2}); await startMenu(R, {hotApp: 0, hotTile: 'Photos'}); },
  'desktop-menu': async R => { await desktop(R); await taskbar(R); await contextMenu(R, 560, 220, desktopMenu, {hot: 0}); },
  explorer: async R => { await desktop(R); await explorer(R, ...EX, {...exOpts, hotRow: 3}); await taskbar(R, {apps: runningEx}); },
  'explorer-hover': async R => { await desktop(R); await explorer(R, ...EX, {...exOpts, selectedRow: 1, hot: 'close'}); await taskbar(R, {apps: [{icon: 1023, running: true, hot: true}]}); },
  'explorer-menu': async R => { await desktop(R); await explorer(R, ...EX, {...exOpts, selectedRow: 3}); await taskbar(R, {apps: runningEx}); await contextMenu(R, 560, 180, fileMenu, {hot: 12}); },
  'two-windows': async R => {
    await desktop(R);
    await explorer(R, 60, 40, 760, 470, {...exOpts, active: false});
    await settings(R, 420, 170, 880, 520, {hot: 4});
    await taskbar(R, {apps: [{icon: 1023, running: true}, {glyph: 0xE713, running: true, active: true}]});
  },
  thumbnail: async R => { await desktop(R); await taskbar(R, {apps: [{icon: 1023, running: true, hot: true}]}); await thumbnail(R, 0, 'Documents', 1023, async X => { await explorer(X, 0, 0, 980, 600, exOpts); }, [980, 600]); },
  jumplist: async R => { await desktop(R); await taskbar(R, {apps: runningEx}); await jumpList(R, 0, [['Documents', 112], ['Downloads', 184], ['Pictures', 113], ['Projects', 3], ['Local Disk (C:)', 36]], {hot: 1}); },
  clock: async R => { await desktop(R); await taskbar(R, {clockHot: true}); await clock(R); },
  dialog: async R => { await desktop(R); await explorer(R, ...EX, {...exOpts, selectedRow: 3, active: false}); await deleteDialog(R, 470, 260); await taskbar(R, {apps: runningEx}); },
  settings: async R => { await desktop(R); await settings(R, ...EX, {hot: 4}); await taskbar(R, {apps: [{icon: 1023}, {glyph: 0xE713, running: true, active: true}]}); },
  notifications: async R => { await desktop(R); await taskbar(R); await toastStack(R, [NOTIFICATIONS.progress, NOTIFICATIONS.actions, NOTIFICATIONS.message]); },
  'notification-image': async R => { await desktop(R); await taskbar(R); await toastStack(R, [NOTIFICATIONS.image], {hover: true}); },
  'notification-history': async R => { await desktop(R); await taskbar(R); await actionCenter(R); },
  osd: async R => { await desktop(R); await taskbar(R); await volumeOsd(R, 72); },
  apps: async R => {
    await desktop(R);
    await terminal(R, 80, 60, 720, 420, {active: false});
    await editor(R, 520, 200, 700, 440);
    await taskbar(R, {apps: [{icon: 1023}, {icon: 15, running: true}, {icon: 102, running: true, active: true}]});
  },
};

export const notes = {
  desktop: '<b>Рабочий стол Windows 10.</b> Обои img0, панель задач 40 px с полупрозрачностью (acrylic), поле поиска 344 px, «Представление задач», закреплённый Проводник, трей и Центр уведомлений справа.',
  start: '<b>«Пуск».</b> Слева узкая колонка значков (пользователь, Документы, Изображения, Параметры, Выключение), список приложений, справа живые плитки 100×100 в цвете акцента #0078d7.',
  explorer: '<b>Проводник.</b> Свёрнутая лента (File/Home/Share/View), строка адреса, панель навигации, таблица, строка состояния. Выделение, заголовки колонок, дерево — картинки темы; в тёмном режиме — её классы DarkMode_*.',
  'explorer-menu': 'Контекстное меню «immersive» (ImmersiveStart::Menu): фон #eeeeee, в тёмном режиме #2b2b2b — цвета из темы.',
  notifications: '<b>Уведомления-«тосты»</b> Windows 10 справа снизу: ход выполнения, кнопки действий, ответ в уведомлении.',
  'notification-history': '<b>Центр уведомлений:</b> панель справа во всю высоту с группами уведомлений, быстрыми действиями и яркостью.',
  osd: 'Индикатор громкости Windows 10 — в левом верхнем углу экрана, вертикальный.',
  settings: 'Приложение «Параметры»: главная страница с категориями и значками Segoe MDL2.',
  dialog: 'Классический диалог удаления. В оригинальной Windows 10 такие диалоги светлые даже в тёмном режиме.',
};

// ---------- vanilla set ----------
import {PLASMA_SCREEN, plasmaScenes} from './common.js';

// Vanilla Windows 10: its own three combinations of system/app modes.
// Classic dialogs stayed light even in dark mode, so the vanilla dialog
// screen draws the dialog in light colours.
const vanillaDraws = {
  ...draws,
  dialog: async R => {
    await desktop(R); await explorer(R, ...EX, {...exOpts, selectedRow: 3, active: false});
    const dark = R.dark; R.dark = false;
    try { await deleteDialog(R, 470, 260); } finally { R.dark = dark; }
    await taskbar(R, {apps: runningEx});
  },
};
delete vanillaDraws['style-picker'];

export default {
  base: BASE,
  iconDir: ICONS,
  screen: PLASMA_SCREEN,
  variants: [
    {id: 'default', label: 'как по умолчанию (тёмная панель, светлые окна)', theme: `${BASE}/aero`},
    {id: 'light', label: 'светлая', theme: `${BASE}/aero`},
    {id: 'dark', label: 'тёмная', theme: `${BASE}/aero`, dark: true},
  ],
  scenes: plasmaScenes(vanillaDraws, notes).filter(s => s.id !== 'style-picker'),
};
