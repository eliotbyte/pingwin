// Windows 7 (Aero) — design document as code.
//
// Every screen is built from parts of the original theme (aero.msstyles),
// the DWM frame atlas and system icons, placed according to the metrics
// below. Numbers marked "~" are estimates and must be checked against
// measurements in a Windows 7 VM; the rest come from the theme data or the
// DirectUI markup (see docs/research/win7-explorer.md).
//
// The dark variant is our own design: Windows 7 had none. Glass stays, the
// white surfaces (Explorer, menus, dialogs, Start list) become dark, and the
// light theme bitmaps are adapted (see R.themed(..., {adapt: true})).

export const BASE = 'win7';

// ---------- metrics (96 DPI) ----------
export const M = {
  taskbar: {
    height: 40,            // large icons, bottom edge
    orb: 54,               // Start orb image frame (explorer.exe bitmap 6801)
    orbLeft: 0,            // ~ centred vertically on the 40px taskbar
    button: {w: 60, h: 40, gap: 2, first: 56},  // ~ pinned/running buttons
    tray: {clockWidth: 70, showDesktop: 15},    // ~
  },
  start: {
    w: 400, h: 535,        // ~ whole menu including the glass frame
    left: {x: 8, y: 8, w: 248},  // ~ white program list
    rowH: 36,              // ~ program list row (32px icon)
    rightX: 268,           // ~ places list start
    placeRow: 31,          // ~
    search: {h: 24},       // ~
    userPic: {size: 64},   // frame bitmap 7013
  },
  window: {
    border: 8,             // measured: 8px frame, client starts 30px from the top
    caption: 22,           // ~
    radius: 6,             // measured: all four corners, not only the top ones
    // Measured on a real Windows 7 screenshot and the atlas edges: one joined
    // group at the top edge. Atlas frames are 22px tall (2px light highlight
    // at the bottom). Left button "min" = part 5 (light outer rim on the
    // left), middle "max" = part 3 (dark separator on the left), "close" =
    // part 7 (light rim on the right). Drawn side by side without gaps.
    buttons: {min: 29, max: 27, close: 49, h: 20, right: 6, top: 1},
  },
  explorer: {
    navBar: 40,            // ~ glass row: back/forward, address, search
    back: 30,              // Navigation part 1: 4 frames of 30x30
    search: 210,           // ~
    commandBar: 32,        // ~
    navPane: 200,          // ~
    detailsPane: 53,       // DirectUI markup: PreviewContainer height 53rp
    header: 24,            // ~
    row: 20,               // ~ details view row
  },
  menu: {
    width: 210, item: 22, separator: 7,  // ~
    gutter: 28,            // ~ icon column, MENU_POPUPGUTTER
    textX: 33,             // ~
  },
  thumbnail: {w: 200, h: 130, title: 24, padding: 8, gapAboveTaskbar: 4},  // ~
  jumpList: {w: 270, item: 26, header: 26, footerItem: 26},  // ~
  clockFlyout: {w: 390, h: 280},  // ~
  dialog: {w: 440, h: 220, footer: 44},  // ~
};

// ---------- palette ----------
export const LIGHT = {
  window: '#ffffff', text: '#000000', subtext: '#6d6d6d',
  frameLine: 'rgba(0,0,0,0.45)',
  field: 'rgba(255,255,255,0.92)', fieldBorder: 'rgba(40,60,90,0.75)', fieldHint: '#6d6d6d',
  paneLine: '#d6e5f5', detailsTop: '#f2f6fb', detailsBottom: '#dbe6f4', detailsLine: '#c5d5e8',
  commandText: '#1e395b',    // CommandModule part 3 TEXTCOLOR
  headerText: '#4c607a',     // ItemsView::Header TEXTCOLOR
  startList: '#ffffff', startSep: '#d6e2ef', startFooter: ['#f3f7fc', '#dde8f4'],
  menuBg: '#f0f0f0', menuBorder: '#979797', menuGutterLine: '#e2e3e3', menuSep: '#e0e0e0', menuDisabled: '#6d6d6d',
  dialogFooter: '#f0f0f0', dialogFooterLine: '#dfdfdf',
  cpTitle: '#003399', cpLink: '#0066cc', cpSection: '#006e12',  // ControlPanelStyle
  calHeader: '#1e395b', calOther: '#a0a0a0', calToday: '#0066cc',
  glassTint: 1, glassDark: 0,
};
export const DARK = {
  window: '#1e1f22', text: '#e8e8e8', subtext: '#9aa0a6',
  frameLine: 'rgba(0,0,0,0.8)',
  field: 'rgba(28,30,34,0.92)', fieldBorder: 'rgba(0,0,0,0.85)', fieldHint: '#8a9099',
  paneLine: '#2d3640', detailsTop: '#25292f', detailsBottom: '#1b1e22', detailsLine: '#333a44',
  commandText: '#cfe2fb', headerText: '#a9bcd6',
  startList: '#202226', startSep: '#34383e', startFooter: ['#2a2e34', '#1f2226'],
  menuBg: '#2b2b2b', menuBorder: '#4a4a4a', menuGutterLine: '#3a3a3a', menuSep: '#3c3c3c', menuDisabled: '#8a8a8a',
  dialogFooter: '#2a2b2f', dialogFooterLine: '#3a3b40',
  cpTitle: '#8ab8ff', cpLink: '#6cb0ff', cpSection: '#5fd07a',
  calHeader: '#cfe2fb', calOther: '#6a6f76', calToday: '#6cb0ff',
  glassTint: 0.9, glassDark: 0.25,
};
export const P = R => (R.dark ? DARK : LIGHT);
export const icon16 = id => `${BASE}/assets/imageres/icon_${id}_16.png`;

// ---------- building blocks ----------
export async function desktopIcon(R, id, label, x, y, selected) {
  if (selected) await R.themed('ItemsView::ListView', 1, 3, x - 8, y - 4, 76, 74);
  await R.icon(id, 48, x + 6, y);
  R.text(label, x + 30, y + 58, {align: 'center', color: '#fff', shadow: 'rgba(0,0,0,0.9)', size: 12});
}

export async function desktop(R, o = {}) {
  // Dark variant: our own dark take on the Harmony wallpaper.
  await R.wallpaper(`${BASE}/assets/${R.dark ? 'wallpaper-dark' : 'wallpaper'}.jpg`);
  await desktopIcon(R, 109, 'Computer', 12, 10, o.selectedIcon === 'computer');
  await desktopIcon(R, 55, 'Recycle Bin', 12, 96);
}

// Top-left corner of a window as DWM draws it, measured on a real screenshot
// (see cornerPath in scenes.html for the codes).
export const WINDOW_CORNER = [
  '.....DD',
  '...DDlL',
  '..DlL',
  '.DlL',
  '.DL',
  'Dl',
  'DL',
];

export async function glassPanel(R, x, y, w, h, o = {}) {
  const p = P(R);
  await R.glass(x, y, w, h, {tint: p.glassTint * (o.tint ?? 1), dark: p.glassDark + (o.dark || 0), ...o});
}

export async function taskbar(R, o = {}) {
  const T = M.taskbar, y = R.H - T.height;
  await R.glass(0, y, R.W, T.height, {radius: 0, dark: 0.35 + P(R).glassDark, tint: 0.8, reflect: false, inner: 'rgba(255,255,255,0.25)', outer: 'rgba(0,0,0,0.4)'});
  await R.themed('TaskBarComposited::TaskBar', 1, 0, 0, y, R.W, T.height, {alpha: 0.9});
  const apps = o.apps || [{icon: 'explorer', running: false}];
  let x = T.button.first;
  for (const a of apps) {
    const state = a.hot ? 2 : a.active ? 3 : 1;
    if (a.running) await R.themed('TaskBand2', 5, state, x, y, T.button.w, T.button.h);
    if (a.hot && !a.running) await R.themed('TaskBand2', 6, 2, x, y, T.button.w, T.button.h);
    if (a.icon === 'explorer') await R.picture(`${BASE}/assets/imageres/icon_1023_32.png`, x + 14, y + 4, 32, 32);
    else await R.icon(a.icon, 32, x + 14, y + 4);
    x += T.button.w + T.button.gap;
  }
  const cx = R.W - T.tray.showDesktop - T.tray.clockWidth;
  if (o.clockHot) await R.themed('TaskBand2', 5, 2, cx, y, T.tray.clockWidth, T.height, {alpha: 0.8});
  R.text(o.time || '15:42', cx + T.tray.clockWidth / 2, y + 13, {align: 'center', color: '#fff', size: 12});
  R.text(o.date || '28.11.2026', cx + T.tray.clockWidth / 2, y + 28, {align: 'center', color: '#fff', size: 12});
  R.text('EN', cx - 22, y + 20, {align: 'center', color: '#fff', size: 12});
  R.line(R.W - T.tray.showDesktop, y + 1, R.W - T.tray.showDesktop, R.H, 'rgba(255,255,255,0.35)');
  // Start orb: 3 frames — normal, hot, pressed. The 54px frame includes a
  // transparent margin for the glow; the orb is centred on the taskbar and
  // only sticks out above it with the small-icons (30px) taskbar.
  const orb = T.orb;
  await R.picture(`${BASE}/assets/explorer/6801.png`, T.orbLeft, y + Math.round((T.height - orb) / 2), orb, orb, o.orb ?? 0, 3);
}

export const buttonX = i => M.taskbar.button.first + i * (M.taskbar.button.w + M.taskbar.button.gap);

export async function field(R, x, y, w, h, hint, iconId) {
  const p = P(R);
  R.rect(x, y, w, h, p.field, p.fieldBorder);
  if (hint) R.text(hint, x + 8, y + h / 2, {color: p.fieldHint, italic: true, size: 12});
  if (iconId) await R.picture(icon16(iconId), x + w - 22, y + (h - 16) / 2, 16, 16);
}

export async function popupMenu(R, x, y, items, o = {}) {
  const p = P(R), Mn = M.menu;
  const h = items.reduce((a, it) => a + (it ? Mn.item : Mn.separator), 0) + 4;
  const c = R.ctx;
  c.save(); c.shadowColor = 'rgba(0,0,0,0.35)'; c.shadowBlur = 6; c.shadowOffsetX = 2; c.shadowOffsetY = 2;
  R.rect(x, y, Mn.width, h, p.menuBg); c.restore();
  R.rect(x, y, Mn.width, h, null, p.menuBorder);
  R.line(x + Mn.gutter, y + 2, x + Mn.gutter, y + h - 3, p.menuGutterLine);
  let iy = y + 2;
  for (const [i, it] of items.entries()) {
    if (!it) { R.line(x + Mn.gutter + 2, iy + 3, x + Mn.width - 3, iy + 3, p.menuSep); iy += Mn.separator; continue; }
    if (o.hot === i) await R.themed('Menu', 14, 2, x + 3, iy, Mn.width - 6, Mn.item, {adapt: true});
    if (it.icon) await R.picture(icon16(it.icon), x + 6, iy + 3, 16, 16);
    R.text(it.text, x + Mn.textX, iy + Mn.item / 2, {color: it.disabled ? p.menuDisabled : p.text, size: 12, weight: it.bold ? 700 : 400});
    if (it.sub) await R.themed('Menu', 16, 1, x + Mn.width - 18, iy + 2, 9, 18 / 2 * 2, {adapt: true});
    iy += Mn.item;
  }
}

export async function windowFrame(R, x, y, w, h, o = {}) {
  const B = M.window;
  await glassPanel(R, x, y, w, h, {corner: WINDOW_CORNER, tint: o.active === false ? 0.6 : 1, reflectOffset: x});
  // Caption buttons: a joined group under the window's top outline, 6px from
  // the right edge (measured: min 29, max 27, close 49, all 20px high).
  const bw = B.buttons, by = y + bw.top, right = x + w - bw.right;
  const st = o.active === false ? 1 : 0;
  const closeX = right - bw.close, maxX = closeX - bw.max, minX = maxX - bw.min;
  if (!o.closeOnly) {
    await R.atlas(o.active === false ? 6 : 5, o.hot === 'min' ? 1 : 0, minX, by, bw.min, bw.h);
    await R.atlas(o.active === false ? 4 : 3, o.hot === 'max' ? 1 : 0, maxX, by, bw.max, bw.h);
  }
  await R.atlas(o.active === false ? 8 : 7, o.hot === 'close' ? 1 : 0, closeX, by, bw.close, bw.h);
  if (o.hot === 'close') await R.atlas(11, 0, closeX - 8, by - 9, bw.close + 16, bw.h + 18);
  // Glyphs at their natural size, offsets measured from each button's left edge.
  await R.atlas(12, st, closeX + 19, by + 3);
  if (!o.closeOnly) {
    await R.atlas(21, st, maxX + 6, by + 3);
    await R.atlas(25, st, minX + 10, by + 3);
  }
  if (o.title) R.text(o.title, x + (o.titleIcon ? 30 : 10), y + 15, {color: '#000', size: 12, glow: 14});
  if (o.titleIcon) await R.picture(icon16(o.titleIcon), x + 9, y + 7, 16, 16);
}

// Client area edge, outside the content: a dark line, then a light one, both
// with the corner pixel at half strength (measured).
export function clientBox(R, cx, cy, cw, ch, fill) {
  const c = R.ctx;
  if (fill) R.rect(cx, cy, cw, ch, fill);
  const ring = (d, col) => {
    const x0 = cx - d, y0 = cy - d, w = cw + 2 * d, h = ch + 2 * d;
    c.fillStyle = col;
    c.fillRect(x0 + 1, y0, w - 2, 1); c.fillRect(x0 + 1, y0 + h - 1, w - 2, 1);
    c.fillRect(x0, y0 + 1, 1, h - 2); c.fillRect(x0 + w - 1, y0 + 1, 1, h - 2);
    c.globalAlpha = 0.5;
    for (const [px, py] of [[x0, y0], [x0 + w - 1, y0], [x0, y0 + h - 1], [x0 + w - 1, y0 + h - 1]]) c.fillRect(px, py, 1, 1);
    c.globalAlpha = 1;
  };
  ring(2, 'rgba(255,255,255,0.55)');
  ring(1, R.dark ? 'rgba(0,0,0,0.85)' : 'rgba(0,0,0,0.45)');
}

// Glass row with back/forward, breadcrumb address bar and search box.
export async function navRow(R, x, y, w, o = {}) {
  const E = M.explorer, B = M.window, p = P(R);
  const ny = y + B.caption + 4;
  await R.themed('Navigation', 1, o.backEnabled ? 1 : 4, x + B.border, ny, E.back, E.back);
  await R.themed('Navigation', 2, 4, x + B.border + 27, ny, E.back, E.back);
  await R.themed('Navigation', 3, 1, x + B.border + 56, ny + 9, 13, 13);
  const ax = x + B.border + 72, aw = w - (ax - x) - E.search - B.border - 6;
  R.rect(ax, ny + 4, aw, 23, p.field, p.fieldBorder);
  await R.picture(icon16(o.folderIcon || 1023), ax + 4, ny + 7, 16, 16);
  let crumbX = ax + 26;
  for (const part of (o.path || ['Libraries'])) {
    R.text('▸', crumbX, ny + 15, {color: p.subtext, size: 9});
    R.text(part, crumbX + 12, ny + 15, {color: p.text, size: 12});
    R.ctx.font = '12px "Segoe UI"';
    crumbX += 22 + R.ctx.measureText(part).width + 8;
  }
  await R.themed('Go::Toolbar', 1, 1, ax + aw - 24, ny + 5, 22, 21);
  await field(R, ax + aw + 6, ny + 4, E.search, 23, o.searchHint || `Search ${(o.path || ['Libraries']).slice(-1)[0]}`, 177);
}

// White (or dark) client area inside the frame, below the navigation row.
export function clientRect(x, y, w, h) {
  const E = M.explorer, B = M.window;
  const cx = x + B.border, cy = y + B.caption + E.navBar - 4;
  return [cx, cy, w - 2 * B.border, h - (cy - y) - B.border];
}

export async function explorer(R, x, y, w, h, o = {}) {
  const E = M.explorer, p = P(R);
  await windowFrame(R, x, y, w, h, o);
  await navRow(R, x, y, w, o);
  const [cx, cy, cw, ch] = clientRect(x, y, w, h);
  clientBox(R, cx, cy, cw, ch, p.window);
  // Command bar.
  await R.themed('CommandModule', 1, 0, cx, cy, cw, E.commandBar, {adapt: true});
  const cmds = o.commands || ['Organize ▾', 'Share with ▾', 'Burn', 'New folder'];
  let bx = cx + 8;
  for (const [i, t] of cmds.entries()) {
    R.ctx.font = '12px "Segoe UI"';
    const tw = R.ctx.measureText(t).width + 18;
    if (o.hotCommand === i) await R.themed('CommandModule', 3, 2, bx, cy + 3, tw, E.commandBar - 6, {adapt: true});
    R.text(t, bx + 9, cy + E.commandBar / 2, {color: p.commandText, size: 12});
    bx += tw + 2;
  }
  await R.picture(icon16(116), cx + cw - 82, cy + 8, 16, 16);
  R.text('▾', cx + cw - 62, cy + 16, {color: p.commandText, size: 9});
  await R.picture(icon16(148), cx + cw - 48, cy + 8, 16, 16);
  await R.picture(icon16(99), cx + cw - 24, cy + 8, 16, 16);
  // Navigation pane.
  const py = cy + E.commandBar, ph = ch - E.commandBar - E.detailsPane;
  R.line(cx + E.navPane, py, cx + E.navPane, py + ph, p.paneLine);
  const tree = [
    [1024, 'Favorites', 0], [183, 'Desktop', 1], [184, 'Downloads', 1], [1021, 'Recent Places', 1], null,
    [1023, 'Libraries', 0], [112, 'Documents', 1], [108, 'Music', 1], [113, 'Pictures', 1], [189, 'Videos', 1], null,
    [1013, 'Homegroup', 0], null,
    [109, 'Computer', 0], [36, 'Local Disk (C:)', 1], null,
    [25, 'Network', 0],
  ];
  let ty = py + 10;
  for (const n of tree) {
    if (!n) { ty += 10; continue; }
    const [ic, name, lvl] = n;
    if (o.selectedTree === name) await R.themed('Explorer::TreeView', 1, 3, cx + 4, ty - 1, E.navPane - 10, 22, {adapt: true});
    await R.picture(icon16(ic), cx + 24 + lvl * 16, ty + 2, 16, 16);
    R.text(name, cx + 46 + lvl * 16, ty + 10, {color: p.text, size: 12});
    ty += 22;
  }
  // Details view.
  const lx = cx + E.navPane + 1;
  const cols = [['Name', 230], ['Date modified', 140], ['Type', 120], ['Size', 80]];
  let hx = lx;
  for (const [t, w2] of cols) {
    await R.themed('ItemsView::Header', 1, 1, hx, py, w2, E.header, {adapt: true});
    R.text(t, hx + 6, py + E.header / 2, {color: p.headerText, size: 12});
    hx += w2;
  }
  const rows = o.rows || [];
  let rowY = py + E.header + 2;
  for (const [i, r] of rows.entries()) {
    const st = o.selectedRow === i ? 3 : o.hotRow === i ? 2 : 0;
    if (st) await R.themed('ItemsView::ListView', 1, st, lx + 2, rowY, cols.reduce((a, c) => a + c[1], 0) - 4, E.row, {adapt: true});
    await R.picture(icon16(r[4] || 3), lx + 6, rowY + 2, 16, 16);
    let tx = lx;
    for (const [j, [, w2]] of cols.entries()) {
      R.text(r[j], tx + (j ? 6 : 26), rowY + E.row / 2, {color: j ? p.subtext : p.text, size: 12, width: w2 - 30});
      tx += w2;
    }
    rowY += E.row + 2;
  }
  // Details pane.
  const dy = cy + ch - E.detailsPane;
  const g = R.ctx.createLinearGradient(0, dy, 0, dy + E.detailsPane);
  g.addColorStop(0, p.detailsTop); g.addColorStop(1, p.detailsBottom);
  R.rect(cx, dy, cw, E.detailsPane, g);
  R.line(cx, dy, cx + cw, dy, p.detailsLine);
  await R.picture(`${BASE}/assets/imageres/icon_${o.detailsIcon || 1023}_48.png`, cx + 16, dy + 3, 48, 48);
  R.text(o.detailsTitle || `${rows.length} items`, cx + 76, dy + E.detailsPane / 2, {color: p.text, size: 12});
}

export async function startMenu(R, o = {}) {
  const S = M.start, p = P(R), x = 0, y = R.H - M.taskbar.height - S.h;
  await glassPanel(R, x, y, S.w, S.h, {radius: 6, tint: 1.1, reflectOffset: 120});
  const L = S.left, listH = S.h - 70;
  R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(x + L.x, y + L.y, L.w, listH, 4); R.ctx.clip();
  R.rect(x + L.x, y + L.y, L.w, listH, p.startList); R.ctx.restore();
  R.ctx.strokeStyle = 'rgba(0,30,60,0.6)';
  R.ctx.beginPath(); R.ctx.roundRect(x + L.x + .5, y + L.y + .5, L.w - 1, listH - 1, 4); R.ctx.stroke();
  const programs = [
    ['Getting Started', 1023], ['Windows Media Center', 1005], ['Calculator', 27],
    ['Sticky Notes', 102], ['Snipping Tool', 177], ['Paint', 70], ['Remote Desktop Connection', 120],
    ['Magnifier', 177], ['Solitaire', 14],
  ];
  let ry = y + L.y + 6;
  for (const [i, [name, ic]] of programs.entries()) {
    if (o.hotProgram === i) await R.themed('ItemsView::ListView', 1, 2, x + L.x + 3, ry, L.w - 6, S.rowH, {adapt: true});
    await R.icon(ic, 32, x + L.x + 8, ry + 2);
    R.text(name, x + L.x + 46, ry + S.rowH / 2, {color: p.text, size: 12});
    ry += S.rowH;
  }
  const apY = y + L.y + listH - 34;
  R.line(x + L.x + 8, apY - 4, x + L.x + L.w - 8, apY - 4, p.startSep);
  await R.themed('StartPanel', 3, 1, x + L.x + 10, apY + 6, 18, 18, {adapt: true});
  R.text('All Programs', x + L.x + 34, apY + 15, {color: p.text, size: 12});
  await field(R, x + L.x + 6, y + S.h - 40, L.w - 12, S.search.h, 'Search programs and files', 177);
  const up = S.userPic.size;
  await R.picture(`${BASE}/assets/imageres/icon_1029_48.png`, x + S.rightX + 38, y - 14, 48, 48);
  await R.picture(`${BASE}/assets/explorer/7013.png`, x + S.rightX + 30, y - 22, up, up);
  const places = ['eliotbyte', 'Documents', 'Pictures', 'Music', 'Games', null, 'Computer', null,
    'Control Panel', 'Devices and Printers', 'Default Programs', 'Help and Support'];
  let py = y + 58;
  for (const [i, pl] of places.entries()) {
    if (pl === null) { R.line(x + S.rightX, py + 4, x + S.w - 14, py + 4, 'rgba(255,255,255,0.25)'); py += 9; continue; }
    if (o.hotPlace === i) await R.themed('StartMenuHover::TreeView', 1, 2, x + S.rightX - 6, py, S.w - S.rightX - 6, S.placeRow - 4);
    R.text(pl, x + S.rightX + 4, py + (S.placeRow - 4) / 2, {color: '#ffffff', size: 12, glow: 10});
    py += S.placeRow;
  }
  const bx = x + S.rightX, by = y + S.h - 42;
  await R.themed('Button', 1, 1, bx, by, 82, 24, {adapt: true});
  R.text('Shut down', bx + 41, by + 12, {align: 'center', color: p.text, size: 12});
  await R.themed('Button', 1, 1, bx + 82, by, 24, 24, {adapt: true});
  await R.themed('StartPanel', 3, 1, bx + 85, by + 3, 18, 18, {adapt: true});
}

// Taskbar thumbnail: glass flyout with the window title and a live preview.
export async function thumbnail(R, button, title, ic, draw, o = {}) {
  const T = M.thumbnail, tb = M.taskbar;
  const w = T.w + 2 * T.padding, h = T.title + T.h + 2 * T.padding;
  const x = Math.max(4, buttonX(button) + tb.button.w / 2 - w / 2), y = R.H - tb.height - h - T.gapAboveTaskbar;
  await glassPanel(R, x, y, w, h, {radius: 5, tint: 1.1});
  if (o.hot) await R.themed('TaskbandExtendedUI', 2, 0, x + 3, y + 3, w - 6, h - 6, {alpha: 0.9});
  await R.picture(icon16(ic), x + T.padding + 2, y + T.padding + 2, 16, 16);
  R.text(title, x + T.padding + 24, y + T.padding + 10, {color: '#fff', size: 12, glow: 10, width: T.w - 50});
  if (o.hot) await R.themed('TaskbandExtendedUI', 12, 1, x + w - T.padding - 14, y + T.padding + 1, 14, 14, {frame: 2});
  const [ow, oh] = o.size || [R.W, R.H];
  const shot = await R.offscreen(ow, oh, draw);
  const s = Math.min(T.w / shot.width, T.h / shot.height), sw = shot.width * s, sh = shot.height * s;
  R.ctx.drawImage(shot, x + T.padding + (T.w - sw) / 2, y + T.padding + T.title + (T.h - sh) / 2, sw, sh);
}

export async function jumpList(R, button, o = {}) {
  const J = M.jumpList, p = P(R), tb = M.taskbar;
  const recent = o.items || [];
  const footer = [['Windows Explorer', 1023], ['Unpin this program from taskbar', 5100], ['Close window', null]];
  const listH = J.header + recent.length * J.item + 10;
  const h = listH + footer.length * J.footerItem + 20;
  const x = Math.max(4, buttonX(button)), y = R.H - tb.height - h - 2;
  await glassPanel(R, x, y, J.w, h, {radius: 5, tint: 1.1});
  R.rect(x + 6, y + 6, J.w - 12, listH, p.startList, 'rgba(0,30,60,0.45)');
  R.text('Frequent', x + 14, y + 6 + J.header / 2, {color: p.cpTitle, size: 12});
  let iy = y + 6 + J.header;
  for (const [i, [t, ic]] of recent.entries()) {
    if (o.hot === i) await R.themed('ItemsView::ListView', 1, 2, x + 9, iy, J.w - 18, J.item, {adapt: true});
    await R.picture(icon16(ic), x + 16, iy + 5, 16, 16);
    R.text(t, x + 40, iy + J.item / 2, {color: p.text, size: 12});
    iy += J.item;
  }
  let fy = y + 6 + listH + 6;
  for (const [t, ic] of footer) {
    if (ic) await R.picture(icon16(ic), x + 16, fy + 5, 16, 16);
    else await R.atlas(12, 0, x + 18, fy + 6);
    R.text(t, x + 40, fy + J.footerItem / 2, {color: '#fff', size: 12, glow: 10});
    fy += J.footerItem;
  }
}

export async function clockFlyout(R, o = {}) {
  const C = M.clockFlyout, p = P(R), tb = M.taskbar;
  const x = R.W - C.w - 8, y = R.H - tb.height - C.h - 6;
  await glassPanel(R, x, y, C.w, C.h, {radius: 5});
  R.rect(x + 6, y + 6, C.w - 12, C.h - 12, p.window, 'rgba(0,30,60,0.45)');
  R.text('Saturday, November 28, 2026', x + C.w / 2, y + 26, {align: 'center', color: p.cpLink, size: 12});
  // Calendar (MonthCal parts would give the cell states; text is our layout).
  const gx = x + 20, gy = y + 48;
  R.text('◂', gx + 4, gy + 10, {color: p.calHeader, size: 11});
  R.text('November, 2026', gx + 105, gy + 10, {align: 'center', color: p.calHeader, size: 13});
  R.text('▸', gx + 206, gy + 10, {color: p.calHeader, size: 11});
  const days = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
  days.forEach((d, i) => R.text(d, gx + 15 + i * 30, gy + 36, {align: 'center', color: p.subtext, size: 11}));
  R.line(gx, gy + 46, gx + 210, gy + 46, p.paneLine);
  // November 2026 starts on Sunday.
  for (let i = 0; i < 42; i++) {
    const d = i + 1, cxp = gx + 15 + (i % 7) * 30, cyp = gy + 60 + Math.floor(i / 7) * 22;
    const inMonth = d <= 30, label = inMonth ? d : d - 30;
    if (inMonth && d === 28) { R.rect(cxp - 13, cyp - 10, 26, 20, null, p.calToday); }
    R.text(String(label), cxp, cyp, {align: 'center', color: inMonth ? p.text : p.calOther, size: 12});
  }
  // Analog clock: a stand-in until the real face (timedate.cpl) is extracted.
  const ccx = x + C.w - 80, ccy = y + 120, r = 52, c = R.ctx;
  c.save();
  const g = c.createRadialGradient(ccx - 15, ccy - 20, 5, ccx, ccy, r);
  g.addColorStop(0, R.dark ? '#3a4552' : '#ffffff'); g.addColorStop(1, R.dark ? '#1c232b' : '#cfdcec');
  c.fillStyle = g; c.beginPath(); c.arc(ccx, ccy, r, 0, Math.PI * 2); c.fill();
  c.strokeStyle = R.dark ? '#5a6878' : '#7a8ea8'; c.lineWidth = 2; c.stroke();
  c.strokeStyle = p.text; c.lineCap = 'round';
  const hand = (a, l, wdt) => { c.lineWidth = wdt; c.beginPath(); c.moveTo(ccx, ccy); c.lineTo(ccx + Math.sin(a) * l, ccy - Math.cos(a) * l); c.stroke(); };
  for (let i = 0; i < 12; i++) { const a = i * Math.PI / 6; c.lineWidth = 2; c.beginPath(); c.moveTo(ccx + Math.sin(a) * (r - 8), ccy - Math.cos(a) * (r - 8)); c.lineTo(ccx + Math.sin(a) * (r - 3), ccy - Math.cos(a) * (r - 3)); c.stroke(); }
  hand((15 + 42 / 60) * Math.PI / 6, r * 0.5, 3); hand(42 * Math.PI / 30, r * 0.75, 2);
  c.restore();
  R.text('15:42:07', ccx, ccy + r + 18, {align: 'center', color: p.text, size: 12});
  R.line(x + 6, y + C.h - 40, x + C.w - 6, y + C.h - 40, p.paneLine);
  R.text('Change date and time settings...', x + C.w / 2, y + C.h - 22, {align: 'center', color: p.cpLink, size: 12});
}

export async function deleteDialog(R, x, y, o = {}) {
  const D = M.dialog, p = P(R), B = M.window;
  await windowFrame(R, x, y, D.w, D.h, {title: 'Delete File', closeOnly: true});
  const cx = x + B.border, cy = y + B.caption + 6, cw = D.w - 2 * B.border, ch = D.h - (cy - y) - B.border;
  clientBox(R, cx, cy, cw, ch, p.window);
  R.text('Are you sure you want to move this file to the Recycle Bin?', cx + 16, cy + 24, {color: p.cpTitle, size: 13});
  await R.picture(`${BASE}/assets/imageres/icon_2_48.png`, cx + 24, cy + 46, 48, 48);
  R.text('report.docx', cx + 90, cy + 54, {color: p.text, size: 12});
  R.text('Type: Microsoft Word Document', cx + 90, cy + 72, {color: p.subtext, size: 12});
  R.text('Size: 24.0 KB', cx + 90, cy + 88, {color: p.subtext, size: 12});
  R.text('Date modified: 28.11.2026 10:12', cx + 90, cy + 104, {color: p.subtext, size: 12});
  const fy = cy + ch - D.footer;
  R.rect(cx, fy, cw, D.footer, p.dialogFooter);
  R.line(cx, fy, cx + cw, fy, p.dialogFooterLine);
  // Default button uses PBS_DEFAULTED (state 5), hot uses PBS_HOT (2).
  const bw = 75, bh = 23, by = fy + (D.footer - bh) / 2;
  await R.themed('Button', 1, o.hot === 'yes' ? 2 : 5, cx + cw - 2 * bw - 22, by, bw, bh, {adapt: true});
  R.text('Yes', cx + cw - 2 * bw - 22 + bw / 2, by + bh / 2, {align: 'center', color: p.text, size: 12});
  await R.themed('Button', 1, o.hot === 'no' ? 2 : 1, cx + cw - bw - 14, by, bw, bh, {adapt: true});
  R.text('No', cx + cw - bw - 14 + bw / 2, by + bh / 2, {align: 'center', color: p.text, size: 12});
}

export async function controlPanel(R, x, y, w, h, o = {}) {
  const p = P(R);
  await windowFrame(R, x, y, w, h, o);
  await navRow(R, x, y, w, {path: ['Control Panel'], folderIcon: 27, searchHint: 'Search Control Panel', ...o});
  const [cx, cy, cw, ch] = clientRect(x, y, w, h);
  clientBox(R, cx, cy, cw, ch, p.window);
  R.text("Adjust your computer's settings", cx + 30, cy + 30, {color: p.cpTitle, size: 17});
  R.text('View by:', cx + cw - 150, cy + 30, {color: p.text, size: 12});
  R.text('Category ▾', cx + cw - 100, cy + 30, {color: p.cpLink, size: 12});
  const cats = [
    [78, 'System and Security', ["Review your computer's status", 'Back up your computer', 'Find and fix problems']],
    [79, 'User Accounts and Family Safety', ['Add or remove user accounts', 'Set up parental controls for any user']],
    [25, 'Network and Internet', ['View network status and tasks', 'Choose homegroup and sharing options']],
    [197, 'Appearance and Personalization', ['Change the theme', 'Change desktop background', 'Adjust screen resolution']],
    [51, 'Hardware and Sound', ['View devices and printers', 'Add a device']],
    [144, 'Clock, Language, and Region', ['Change keyboards or other input methods']],
    [87, 'Programs', ['Uninstall a program']],
    [86, 'Ease of Access', ['Let Windows suggest settings', 'Optimize visual display']],
  ];
  const colW = (cw - 60) / 2;
  for (const [i, [ic, title, links]] of cats.entries()) {
    const col = i % 2, row = Math.floor(i / 2);
    const tx = cx + 30 + col * colW, ty = cy + 70 + row * 100;
    await R.icon(ic, 48, tx, ty);
    const hot = o.hotCategory === i;
    R.text(title, tx + 60, ty + 10, {color: hot ? '#00ae1d' : p.cpSection, size: 15});
    if (hot) R.line(tx + 60, ty + 20, tx + 60 + R.ctx.measureText(title).width, ty + 20, '#00ae1d');
    links.forEach((l, j) => R.text(l, tx + 60, ty + 34 + j * 18, {color: p.cpLink, size: 12}));
  }
}

// Control Panel page with the blue navigation pane on the left
// (shell32.dll bitmap 633, gradient #dce6f4 -> #e9f3ff, 200px wide).
export async function cplPage(R, x, y, w, h, o = {}) {
  const p = P(R);
  await windowFrame(R, x, y, w, h, o);
  await navRow(R, x, y, w, {folderIcon: 27, ...o});
  const [cx, cy, cw, ch] = clientRect(x, y, w, h);
  clientBox(R, cx, cy, cw, ch, p.window);
  const navW = 200;
  if (R.dark) R.rect(cx + 1, cy + 1, navW, ch - 2, '#1a2330');
  else await R.picture(`${BASE}/assets/cp_navpane.png`, cx + 1, cy + 1, navW, ch - 2);
  let ly = cy + 24;
  for (const [i, l] of (o.nav || []).entries()) {
    if (l === null) { ly += 14; continue; }
    if (l.heading) { R.text(l.heading, cx + 16, ly, {color: p.subtext, size: 12}); ly += 22; continue; }
    R.text(l.text, cx + 16, ly, {color: o.hotNav === i ? '#3399ff' : (l.home ? p.cpTitle : p.cpLink), size: 12});
    ly += 22;
  }
  return [cx + navW + 1, cy, cw - navW - 1, ch];
}

export async function personalization(R, x, y, w, h, o = {}) {
  const p = P(R);
  const [ax, ay, aw, ah] = await cplPage(R, x, y, w, h, {
    ...o,
    path: ['Control Panel', 'Appearance and Personalization', 'Personalization'],
    searchHint: 'Search Control Panel',
    nav: [
      {text: 'Control Panel Home', home: true}, null,
      {text: 'Change desktop icons'}, {text: 'Change mouse pointers'}, {text: 'Change your account picture'},
      null, null, null, null, null, null, null, null, null,
      {heading: 'See also'}, {text: 'Display'}, {text: 'Taskbar and Start Menu'}, {text: 'Ease of Access Center'},
    ],
  });
  R.text('Change the visuals and sounds on your computer', ax + 24, ay + 28, {color: p.cpTitle, size: 15});
  R.text('Click a theme to change the desktop background, window color, sounds, and screen saver all at once.', ax + 24, ay + 52, {color: p.text, size: 12, width: aw - 40});
  // Theme gallery.
  const gx = ax + 24, gy = ay + 76, gw = aw - 48, gh = ah - 76 - 120;
  R.rect(gx, gy, gw, gh, p.window, R.dark ? '#3a3f47' : '#a5acb5');
  const themes = [
    {group: 'My Themes (1)'}, {name: R.dark ? 'Windows 7 Dark' : 'Unsaved Theme', wp: R.dark ? 'wp_dark' : 'wp_0', color: '#74b8fc'}, null,
    {group: 'Aero Themes (7)'},
    {name: 'Windows 7', wp: 'wp_0', color: '#74b8fc'}, {name: 'Architecture', wp: 'wp_1', color: '#a5a5a5'},
    {name: 'Characters', wp: 'wp_7', color: '#d9a62e'}, {name: 'Landscapes', wp: 'wp_13', color: '#5c9bd1'},
    {name: 'Nature', wp: 'wp_19', color: '#7fb35a'}, {name: 'Scenes', wp: 'wp_25', color: '#c873a6'},
    {name: 'Russia', wp: 'wp_ru', color: '#5d7fb8'},
  ];
  const tw = 112, th = 72, cellW = 136, cellH = 108;
  let tx = gx + 14, ty = gy + 12;
  for (const t of themes) {
    if (t === null) { tx = gx + 14; ty += cellH; continue; }
    if (t.group) {
      if (tx !== gx + 14) { tx = gx + 14; ty += cellH; }
      R.text(t.group, tx, ty + 6, {color: p.cpTitle, size: 12});
      R.line(tx + 110, ty + 6, gx + gw - 16, ty + 6, p.paneLine);
      ty += 18; continue;
    }
    if (tx + cellW > gx + gw) { tx = gx + 14; ty += cellH; }
    const selected = t.name === (o.selectedTheme || (R.dark ? 'Windows 7 Dark' : 'Windows 7')), hot = t.name === o.hotTheme;
    if (selected || hot) await R.themed('ItemsView::ListView', 1, selected ? 3 : 2, tx - 4, ty - 4, tw + 8, th + 30, {adapt: true});
    await R.picture(`${BASE}/assets/${t.wp}.jpg`, tx, ty, tw, th);
    // A small glass "window" and the window colour, like the real previews.
    R.rect(tx + tw - 44, ty + 8, 36, 24, t.color + 'aa', 'rgba(0,0,0,0.5)');
    R.rect(tx + tw - 40, ty + 14, 28, 15, 'rgba(255,255,255,0.9)');
    R.rect(tx, ty, tw, th, null, 'rgba(0,0,0,0.35)');
    R.text(t.name, tx + tw / 2, ty + th + 12, {align: 'center', color: p.text, size: 12});
    tx += cellW;
  }
  // Bottom row: background, window colour, sounds, screen saver.
  const by = ay + ah - 108;
  const items = [
    {label: 'Desktop Background', value: R.dark ? 'Harmony Dark' : 'Harmony', draw: async (ix, iy) => { await R.picture(`${BASE}/assets/${R.dark ? 'wp_dark' : 'wp_0'}.jpg`, ix + 4, iy + 10, 56, 40); R.rect(ix + 4, iy + 10, 56, 40, null, 'rgba(0,0,0,0.4)'); }},
    {label: 'Window Color', value: 'Sky', draw: async (ix, iy) => { const g = R.ctx.createLinearGradient(0, iy + 8, 0, iy + 52); g.addColorStop(0, '#bfe0ff'); g.addColorStop(1, '#74b8fc'); R.rect(ix + 8, iy + 8, 48, 44, g, 'rgba(0,40,90,0.6)'); }},
    {label: 'Sounds', value: 'Windows Default', draw: async (ix, iy) => R.icon(1004, 48, ix + 8, iy + 6)},
    {label: 'Screen Saver', value: 'None', draw: async (ix, iy) => R.icon(101, 48, ix + 8, iy + 6)},
  ];
  const colW = (aw - 48) / items.length;
  for (const [i, it] of items.entries()) {
    const ix = ax + 24 + i * colW;
    if (o.hotItem === i) await R.themed('ItemsView::ListView', 1, 2, ix - 4, by - 4, colW - 10, 100, {adapt: true});
    await it.draw(ix, by);
    R.text(it.label, ix + 68, by + 22, {color: p.cpLink, size: 12});
    R.text(it.value, ix + 68, by + 40, {color: p.subtext, size: 12});
  }
}

// ---------- scenes ----------
export const docs = [
  ['Documents', 'Yesterday 22:50', 'File folder', '', 3],
  ['Downloads', '15.08.2026 15:18', 'File folder', '', 3],
  ['Projects', '14.08.2026 16:00', 'File folder', '', 3],
  ['report.docx', 'Today 10:12', 'Microsoft Word Document', '24 KB', 2],
  ['notes.txt', 'Today 09:40', 'Text Document', '2 KB', 102],
  ['photo.jpg', '18.04.2026 19:07', 'JPEG image', '1 860 KB', 70],
];
export const explorerOpts = {path: ['Libraries', 'Documents'], folderIcon: 112, rows: docs, selectedTree: 'Documents', detailsIcon: 112, detailsTitle: 'Documents library'};
export const desktopMenu = [
  {text: 'View', sub: true}, {text: 'Sort by', sub: true}, {text: 'Refresh'}, null,
  {text: 'Paste', disabled: true}, {text: 'Paste shortcut', disabled: true}, null,
  {text: 'New', sub: true}, null,
  {text: 'Screen resolution', icon: 101}, {text: 'Gadgets', icon: 1008}, {text: 'Personalize', icon: 197},
];

export const fileMenu = [
  {text: 'Open', bold: true}, {text: 'Edit'}, {text: 'New'}, {text: 'Print'}, null,
  {text: 'Open with', sub: true}, {text: 'Share with', sub: true}, {text: 'Restore previous versions'}, null,
  {text: 'Send to', sub: true}, null,
  {text: 'Cut'}, {text: 'Copy'}, null,
  {text: 'Create shortcut'}, {text: 'Delete'}, {text: 'Rename'}, null,
  {text: 'Properties'},
];

// aero.theme: ColorizationColor=0x6B74B8FC (alpha 0x6B, r 0x74, g 0xB8, b 0xFC)
export const colorization = {a: 0x6B / 255, r: 0x74, g: 0xB8, b: 0xFC};

export const scenes = [
    {
      id: 'desktop', title: 'Рабочий стол',
      notes: '<b>Рабочий стол.</b> Обои img0 («Гармония»), значки 48 px, стеклянная панель задач высотой 40 px, шар «Пуск» (кадр 54 px, сам шар ~40 px) стоит по центру панели.',
      async draw(R) { await desktop(R); await taskbar(R); },
    },
    {
      id: 'orb-hot', title: 'Наведение на «Пуск»',
      notes: 'Шар «Пуск» в состоянии наведения (второй кадр). В Windows 7 переход сопровождается плавным свечением.',
      async draw(R) { await desktop(R); await taskbar(R, {orb: 1}); },
    },
    {
      id: 'start', title: 'Меню «Пуск»',
      notes: '<b>Меню «Пуск».</b> Слева белый список программ и «All Programs», под ним поле поиска на стекле. Справа аватар в рамке, ссылки белым текстом со свечением, кнопка «Shut down». Размеры приблизительные (~).',
      async draw(R) { await desktop(R); await taskbar(R, {orb: 2}); await startMenu(R, {hotProgram: 2, hotPlace: 1}); },
    },
    {
      id: 'context-menu', title: 'Меню рабочего стола',
      notes: '<b>Контекстное меню рабочего стола.</b> Фон, полоса значков слева, разделители и подсветка пункта — части темы <code>Menu</code>. Состав пунктов как в Windows 7.',
      async draw(R) { await desktop(R); await taskbar(R); await popupMenu(R, 520, 240, desktopMenu, {hot: 0}); },
    },
    {
      id: 'explorer', title: 'Проводник',
      notes: '<b>Проводник.</b> Стеклянная рамка без заголовка, в ней строка навигации. Ниже панель команд, дерево слева, таблица файлов, панель подробностей 53 px внизу.',
      async draw(R) {
        await desktop(R);
        await explorer(R, 150, 50, 980, 590, {...explorerOpts, hotRow: 3});
        await taskbar(R, {apps: [{icon: 'explorer', running: true, active: true}]});
      },
    },
    {
      id: 'explorer-menu', title: 'Меню файла в Проводнике',
      notes: '<b>Контекстное меню файла.</b> Правый клик по файлу: действие по умолчанию «Open» выделено жирным, группы разделены линиями, у пунктов с подменю стрелка справа. Пункты как в Windows 7 для документа.',
      async draw(R) {
        await desktop(R);
        await explorer(R, 150, 50, 980, 590, {...explorerOpts, selectedRow: 3, detailsIcon: 2, detailsTitle: 'report.docx   Microsoft Word Document'});
        await taskbar(R, {apps: [{icon: 'explorer', running: true, active: true}]});
        await popupMenu(R, 470, 230, fileMenu, {hot: 11});
      },
    },
    {
      id: 'explorer-hover', title: 'Проводник: наведение',
      notes: 'Состояния при наведении: кнопка «Закрыть» с красным свечением, пункт панели команд, выделенная строка и кнопка в панели задач.',
      async draw(R) {
        await desktop(R);
        await explorer(R, 150, 50, 980, 590, {...explorerOpts, selectedRow: 1, hotCommand: 0, hot: 'close', detailsIcon: 3, detailsTitle: 'Downloads   File folder'});
        await taskbar(R, {apps: [{icon: 'explorer', running: true, hot: true}]});
      },
    },
    {
      id: 'thumbnail', title: 'Миниатюра окна',
      notes: '<b>Миниатюра в панели задач.</b> При наведении на кнопку запущенной программы над ней появляется стеклянная плашка с заголовком и уменьшенной копией окна; при наведении на саму плашку — подсветка и красная кнопка закрытия.',
      async draw(R) {
        const win = async S => { await explorer(S, 0, 0, 980, 590, explorerOpts); };
        await desktop(R);
        await taskbar(R, {apps: [{icon: 'explorer', running: true, hot: true}]});
        await thumbnail(R, 0, 'Documents', 112, win, {hot: true, size: [980, 590]});
      },
    },
    {
      id: 'jumplist', title: 'Список переходов',
      notes: '<b>Список переходов (jump list).</b> Правый клик по кнопке в панели задач: часто открываемые папки сверху, внизу на стекле — имя программы, «открепить» и «закрыть окно».',
      async draw(R) {
        await desktop(R);
        await taskbar(R, {apps: [{icon: 'explorer', running: true, active: true}]});
        await jumpList(R, 0, {items: [['Documents', 112], ['Downloads', 184], ['Pictures', 113], ['Projects', 3], ['Local Disk (C:)', 36]], hot: 1});
      },
    },
    {
      id: 'clock', title: 'Часы и календарь',
      notes: '<b>Всплывающие часы.</b> Клик по часам в панели задач: дата-ссылка сверху, календарь месяца, аналоговые часы (пока заглушка — циферблат ещё не извлечён), ссылка на настройки внизу.',
      async draw(R) { await desktop(R); await taskbar(R, {clockHot: true}); await clockFlyout(R); },
    },
    {
      id: 'dialog', title: 'Диалог удаления',
      notes: '<b>Диалог подтверждения.</b> Активный диалог поверх неактивного Проводника (стекло бледнее, кнопки заголовка серые). Кнопка по умолчанию «Yes» подсвечена голубым (PBS_DEFAULTED).',
      async draw(R) {
        await desktop(R);
        await explorer(R, 150, 50, 980, 590, {...explorerOpts, selectedRow: 3, active: false, detailsIcon: 2, detailsTitle: 'report.docx   Microsoft Word Document'});
        await deleteDialog(R, 470, 230);
        await taskbar(R, {apps: [{icon: 'explorer', running: true, active: true}]});
      },
    },
    {
      id: 'personalization', title: 'Персонализация',
      notes: '<b>Персонализация.</b> Слева голубая панель навигации Панели управления (родная картинка shell32 № 633), справа галерея тем с превью обоев и цвета окна, внизу четыре настройки: фон, цвет окна, звуки, заставка. Превью тем упрощены (~).',
      async draw(R) {
        await desktop(R);
        await personalization(R, 140, 40, 1000, 640, {hotTheme: 'Nature', hotItem: 1});
        await taskbar(R, {apps: [{icon: 'explorer', running: false}, {icon: 197, running: true, active: true}]});
      },
    },
    {
      id: 'control-panel', title: 'Панель управления',
      notes: '<b>Панель управления, вид «Категории».</b> Заголовок #003399, разделы зелёные #006e12 (при наведении #00ae1d с подчёркиванием), ссылки #0066cc — цвета из ControlPanelStyle.',
      async draw(R) {
        await desktop(R);
        await controlPanel(R, 180, 60, 920, 600, {hotCategory: 3});
        await taskbar(R, {apps: [{icon: 'explorer', running: false}, {icon: 27, running: true, active: true}]});
      },
    },
  ];

// Vanilla Windows 7: only what the original had (no dark theme).
export default {
  base: BASE,
  screen: [1366, 768],
  colorization,
  variants: [{id: 'aero', label: 'Aero', theme: `${BASE}/aero`}],
  scenes,
};
