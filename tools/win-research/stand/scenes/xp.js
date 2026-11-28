// Windows XP (Luna) — design document as code.
//
// Every number here comes from one of three sources, noted next to it:
//   theme    — luna.msstyles (INI + bitmaps, three colour schemes);
//   markup   — the Explorer task pane markup in blue_ss.dll (DirectUI);
//   measured — measured on a real XP screenshot (research/xp/real/*.png):
//              7.png Explorer 724x547, 8.png desktop 1024x768,
//              10.png Start menu 800x600.
// Icons and bitmaps are the ones XP itself draws, found by matching the
// screenshots against everything exported from the XP binaries
// (tools/win-research/match.py), not picked by eye.
//
// The dark variant is our design (Windows XP had none; the closest is the
// unreleased "Royale Noir" style): dark chrome, dark white surfaces.

const RUN = Date.now();  // bypass the browser cache
export const BASE = 'xp';
export const ICONS = `${BASE}/assets/shell32`;
const A = `${BASE}/assets`;

// ---------- fonts ----------
// Text is drawn from glyph atlases pre-rendered from XP's own font files the
// way GDI draws them (tools/win-research/bitmapfont.py): Tahoma 8pt
// monochrome with full TrueType hinting and whole-pixel advances, the
// Trebuchet MS caption and Franklin Gothic smoothed with the same hinting.
// Fonts without an atlas fall back to the browser (registered as "XP …").
const TAHOMA = '"XP Tahoma"', TREBUCHET = '"XP Trebuchet MS"', FRANKLIN = '"XP Franklin Gothic Medium"';
export const FONTS = {
  ui: `11px ${TAHOMA}`,                       // theme: Tahoma 8pt
  bold: `bold 11px ${TAHOMA}`,                // theme: Tahoma 8pt bold
  caption: `bold 13px ${TREBUCHET}`,          // theme: CAPTIONFONT Trebuchet MS 10pt bold
  start: `italic 19px ${FRANKLIN}`,           // theme: Start::Button Franklin Gothic Medium 14pt italic
  user: `19px ${FRANKLIN}`,                   // theme: SPP_USERPANE Franklin Gothic Medium 14pt
};
const ATLAS = {[FONTS.ui]: 'tahoma-11', [FONTS.bold]: 'tahomabd-11', [FONTS.caption]: 'trebucbd-13', [FONTS.start]: 'framdit-19', [FONTS.user]: 'framd-19'};
const atlases = {}, loaded = {};
function loadAtlas(name) {
  return atlases[name] ??= (async () => {
    const [meta, im] = await Promise.all([
      fetch(`fonts/xp/${name}.json?r=${RUN}`).then(r => r.ok ? r.json() : null).catch(() => null),
      new Promise(res => { const i = new Image(); i.onload = () => res(i); i.onerror = () => res(null); i.src = `fonts/xp/${name}.png?r=${RUN}`; }),
    ]);
    if (meta && im) loaded[name] = {...meta, im, tinted: {}};
  })();
}
export async function fontsReady() {
  await Promise.all([...Object.values(ATLAS).map(loadAtlas), ...Object.values(FONTS).map(f => document.fonts.load(f))]);
}

export const M = {
  taskbar: {
    height: 30,                  // measured
    start: {w: 99},              // measured (8.png): green to x=96, image frame 99 wide
    button: {x: 104, top: 1, h: 28, w: 160, gap: 3},  // theme: TASKBANDBUTTON frame 26x28
    tray: {w: 120},
  },
  start: {
    w: 380,                      // theme DEFAULTPANESIZE, measured 380
    user: 64,                    // theme SPP_USERPANE, measured 64
    left: 190,                   // theme SPP_PROGLIST 190, measured divider at x190
    logoff: 41,                  // measured: bar starts with a dark line 41px above the taskbar
    pinnedRow: 40, mfuRow: 40,   // measured: icons 40px apart
    placeRow: 30, placeSep: 8,   // measured: icons 30px apart, 8px separators
  },
  window: {
    caption: 30,                 // measured (theme CAPTIONBARHEIGHT 25 + frame)
    border: 4,                   // measured: 4px left, right and bottom
    // Caption buttons 21x21 (theme image), measured: 6px from the top,
    // close 27px from the right edge, 2px gaps.
    buttons: {size: 21, top: 6, close: -27, max: -50, min: -73},
  },
  explorer: {
    // Rebar bands, measured from the client top (y=30 in the window):
    menu: 22, toolbar: 40, address: 22,  // incl. the 2px etched line under the first two
    taskPane: 207,                       // measured (11.png); 12px padding each side
    folders: 203,                        // measured: Folders pane 5..207
  },
};
// Back-compat for the Plasma set.
M.fonts = FONTS;

export const LIGHT = {
  window: '#ffffff', face: '#ece9d8', text: '#000000', subtext: '#808080',
  link: '#215dc6', placesText: '#0a246a', menuSel: '#316ac5', border: '#7f9db9',
  wallpaper: `${BASE}/bliss.jpg`, menuBg: '#ffffff', menuBorder: '#aca899',
  rebarText: '#7f7c73',          // theme Rebar TEXTCOLOR ("Address")
  edge: '#d8d2bd',               // theme RP_BAND EDGESHADOWCOLOR
  clientEdge: '#e3f2ff',         // measured 1px line inside the frame
};
export const DARK = {
  window: '#1c1d20', face: '#2b2c30', text: '#e6e6e6', subtext: '#9a9a9a',
  link: '#7fb2ff', placesText: '#c9d8f5', menuSel: '#2f5fb3', border: '#3b4250',
  wallpaper: `${BASE}/bliss-dark.jpg`, menuBg: '#25262a', menuBorder: '#4a4a4a',
  rebarText: '#9a9a9a', edge: '#3a3b40', clientEdge: '#3a4a66',
};
export const P = R => (R.dark ? DARK : LIGHT);

// Icon from a binary's export folder: ic(R, id, size, x, y[, drawSize], dir).
// XP draws some 32px icons at 24px (Start menu places, log off buttons).
export const ic = (R, id, size, x, y, s2, dir = 'shell32') =>
  R.picture(`${A}/${dir}/icon_${id}_${size}.png`, x, y, s2 ?? size, s2 ?? size);
// Cell of a horizontal icon strip (e.g. shell32 bitmap 214: 47 icons of 24px).
async function cell(R, src, i, size, x, y) {
  const im = await imgOf(R, src); if (!im) return;
  R.ctx.drawImage(im, i * size, 0, size, size, x, y, size, size);
}
// shell32 214 (normal) / 215 (hot): the 24px Explorer toolbar icons.
const TB = {back: 0, forward: 1, search: 17, up: 28, views: 22, folders: 43};

// ---------- text ----------
// o: font, color, align, shadow (+sx, sy), underline (index of the access
// key), baseline ('middle' default: y is the middle of the line;
// 'alphabetic': y is the baseline).
export function text(R, t, x, y, o = {}) {
  const font = o.font || FONTS.ui, A = loaded[ATLAS[font]];
  t = String(t);
  if (!A) return canvasText(R, t, x, y, font, o);
  const w = atlasWidth(A, t);
  const base = o.baseline === 'alphabetic' ? Math.round(y) : Math.round(y + (A.ascent - A.descent) / 2);
  const left = Math.round(o.align === 'center' ? x - w / 2 : o.align === 'right' ? x - w : x);
  const run = (px, py, color) => {
    const img = tinted(A, color);
    let pen = px;
    for (const ch of t) {
      const g = A.glyphs[ch.codePointAt(0)] || A.glyphs[63];
      if (g[2] && g[3]) R.ctx.drawImage(img, g[0], g[1], g[2], g[3], pen + g[4], py + g[5], g[2], g[3]);
      pen += g[6];
    }
  };
  if (o.shadow) run(left + (o.sx ?? 1), base + (o.sy ?? 1), o.shadow);
  run(left, base, o.color || '#000');
  if (o.underline != null) {
    const pre = atlasWidth(A, t.slice(0, o.underline)), cw = atlasWidth(A, t[o.underline]);
    R.ctx.fillStyle = o.color || '#000'; R.ctx.fillRect(left + pre, base + 1, cw, 1);
  }
}

const atlasWidth = (A, t) => [...t].reduce((s, ch) => s + (A.glyphs[ch.codePointAt(0)] || A.glyphs[63])[6], 0);

// The atlas recoloured once per colour (glyph coverage stays in alpha).
function tinted(A, color) {
  if (A.tinted[color]) return A.tinted[color];
  const cv = document.createElement('canvas'); cv.width = A.im.width; cv.height = A.im.height;
  const g = cv.getContext('2d');
  g.drawImage(A.im, 0, 0); g.globalCompositeOperation = 'source-in'; g.fillStyle = color; g.fillRect(0, 0, cv.width, cv.height);
  return A.tinted[color] = cv;
}

function canvasText(R, t, x, y, font, o) {
  const c = R.ctx;
  c.save(); c.font = font; c.textAlign = o.align || 'left'; c.textBaseline = o.baseline === 'alphabetic' ? 'alphabetic' : 'middle';
  if (o.shadow) { c.fillStyle = o.shadow; c.fillText(t, x + (o.sx ?? 1), y + (o.sy ?? 1)); }
  c.fillStyle = o.color || '#000'; c.fillText(t, x, y);
  c.restore();
}

const width = (R, t, font = FONTS.ui) => {
  const A = loaded[ATLAS[font]];
  if (A) return atlasWidth(A, String(t));
  R.ctx.save(); R.ctx.font = font; const w = R.ctx.measureText(t).width; R.ctx.restore(); return w;
};
export const textWidth = width;

const imgCache = {};
export function imgOf(R, src) {
  return imgCache[src] ??= new Promise(res => { const i = new Image(); i.onload = () => res(i); i.onerror = () => res(null); i.src = `${src}?r=${RUN}`; });
}

// Bitmap with a colour key made transparent (as GDI TransparentBlt does).
const keyedCache = {};
function keyed(R, src, [kr, kg, kb]) {
  return keyedCache[src] ??= imgOf(R, src).then(im => {
    if (!im) return null;
    const cv = document.createElement('canvas'); cv.width = im.width; cv.height = im.height;
    const g = cv.getContext('2d'); g.drawImage(im, 0, 0);
    const d = g.getImageData(0, 0, cv.width, cv.height), px = d.data;
    for (let i = 0; i < px.length; i += 4) if (px[i] === kr && px[i + 1] === kg && px[i + 2] === kb) px[i + 3] = 0;
    g.putImageData(d, 0, 0);
    return cv;
  });
}

// Small black drop-down triangle of toolbar buttons (5x3).
function arrow(R, x, y, color = '#000') {
  const c = R.ctx; c.fillStyle = color;
  c.fillRect(x, y, 5, 1); c.fillRect(x + 1, y + 1, 3, 1); c.fillRect(x + 2, y + 2, 1, 1);
}

// ---------- desktop and taskbar ----------
export async function desktop(R) {
  await fontsReady();
  await R.wallpaper(P(R).wallpaper);
  // XP SP2 shows only the Recycle Bin, in the bottom-right corner.
  const x = R.W - 78, y = R.H - M.taskbar.height - 76;
  await ic(R, 32, 48, x + 15, y);
  text(R, 'Recycle Bin', x + 39, y + 58, {align: 'center', color: '#fff', shadow: 'rgba(0,0,0,0.85)'});
}

export async function taskbar(R, o = {}) {
  await fontsReady();
  const T = M.taskbar, y = R.H - T.height;
  await R.themed('TaskBar', 1, 0, 0, y, R.W, T.height, {chrome: true});
  // Start button: 3 frames (normal, hot, pressed); text and flag on top.
  await R.themed('Start::Button', 0, 0, 0, y, T.start.w, T.height, {frame: (o.start ?? 0) + 1, chrome: true});
  await R.picture(`${A}/explorer/143.png`, 10, y + 5, 25, 20);  // measured
  // theme: white text, shadow #454c10 offset 2,2
  text(R, 'start', 36, y + 15, {font: FONTS.start, color: '#fff', shadow: 'rgba(69,76,16,0.75)', sx: 2, sy: 2});
  // Task buttons: TaskBand::Toolbar TP_BUTTON (TASKBANDBUTTON, 6 frames of
  // 26x28 with transparent margins), drawn at its natural 28px height.
  let x = T.button.x;
  for (const t of (o.tasks || [])) {
    const frame = t.active ? 3 : t.hot ? 2 : 1;
    await R.themed('TaskBand::Toolbar', 1, 0, x, y + T.button.top, T.button.w, T.button.h, {frame, chrome: true});
    await ic(R, t.icon, 16, x + 8, y + 7, 16, t.dir);
    text(R, t.title, x + 28, y + 19, {baseline: 'alphabetic', color: '#fff'});
    x += T.button.w + T.button.gap;
  }
  // Notification area (measured on 8.png and 10.png): 11px, 16px icons
  // every 18px, 10px, the clock text, 18px to the screen edge.
  const icons = o.trayIcons || [[10604, 'xpsp2res']];
  const time = o.time || '3:42 PM', clockW = width(R, time);
  const iconsW = icons.length ? icons.length * 18 - 2 + 10 : 0;
  const tw = 11 + iconsW + clockW + 18, tx = R.W - tw;
  await R.themed('TrayNotifyHoriz::TrayNotify', 1, 0, tx, y, tw, T.height, {chrome: true});
  for (const [i, [id, dir]] of icons.entries()) await ic(R, id, 16, tx + 11 + i * 18, y + 7, 16, dir);
  text(R, time, tx + 11 + iconsW, y + 19, {baseline: 'alphabetic', color: '#fff'});
}

// ---------- Start menu ----------
// Layout measured on 10.png; relative to the menu's top-left corner.
export async function startMenu(R, o = {}) {
  await fontsReady();
  const S = M.start, p = P(R);
  const h = 478, x = 0, y = R.H - M.taskbar.height - h;
  // User pane.
  await R.themed('StartPanel', 1, 0, x, y, S.w, S.user, {chrome: true});
  await R.themed('StartPanel', 10, 0, x + 5, y + 5, 58, 54, {chrome: true});
  await R.picture(`${A}/chess.png`, x + 10, y + 8, 48, 48);
  // theme: white Franklin Gothic Medium 14pt, shadow #09428b offset 2,2.
  text(R, o.user || 'Administrator', x + 66, y + 33, {font: FONTS.user, color: '#fff', shadow: '#09428b', sx: 2, sy: 2});
  const by = y + S.user, bh = h - S.user - S.logoff;
  if (R.dark) { R.rect(x, by, S.left, bh, p.window); R.rect(x + S.left, by, S.w - S.left, bh, '#20283a'); }
  else {
    await R.themed('StartPanel', 4, 0, x, by, S.left, bh);
    await R.themed('StartPanel', 6, 0, x + S.left, by, S.w - S.left, bh);
  }
  // Left column: pinned (name + subtitle) and most-used programs, 32px icons.
  const left = [
    ['Internet', 'Internet Explorer', 32528, 'iexplore'], ['E-mail', 'Outlook Express', 2, 'msimn'], null,
    ['Windows Media Player', null, 'IDR_MAINFRAME', 'wwmplayer'], ['Tour Windows XP', null, 100, 'tourstrt'],
    ['Files and Settings Transfer Wizard', null, 2000, 'migwiz'],
  ];
  let ry = by + 7;
  for (const [i, it] of left.entries()) {
    if (!it) { await R.themed('StartPanel', 5, 0, x + 8, ry + 1, S.left - 16, 2); ry += 8; continue; }
    const [t1, t2, id, dir] = it, hot = o.hotProgram === i;
    if (hot) R.rect(x + 3, ry, S.left - 6, S.pinnedRow - 4, p.menuSel);
    await ic(R, id, 32, x + 10, ry + 3, 32, dir);
    const col = hot ? '#fff' : p.text;
    if (t2) {
      text(R, t1, x + 46, ry + 14, {font: FONTS.bold, color: col});
      text(R, t2, x + 46, ry + 27, {color: hot ? '#fff' : p.subtext});
    } else {
      const lines = wrapLines(R, t1, S.left - 56);
      lines.forEach((l, k) => text(R, l, x + 46, ry + 20 + (k - (lines.length - 1) / 2) * 13, {color: col}));
    }
    ry += S.pinnedRow;
  }
  // "All Programs" at the bottom of the left column.
  const ay = by + bh - 36;
  await R.themed('StartPanel', 5, 0, x + 8, ay, S.left - 16, 2);
  text(R, 'All Programs', x + 46, ay + 21, {font: FONTS.bold, color: p.text, underline: 4});
  await R.themed('StartPanel', 3, o.allProgramsHot ? 2 : 0, x + 128, ay + 8, 19, 19);
  // Places: 24px icons (32px icons scaled), bold first group.
  const places = [['My Documents', 235, true], ['My Recent Documents', 21, true, true], ['My Pictures', 236, true], ['My Music', 237, true], ['My Computer', 16, true], null,
    ['Control Panel', 22], ['Set Program Access and Defaults', 1504, false, false, 'appwiz'], ['Printers and Faxes', 17], null, ['Help and Support', 24], ['Search', 23], ['Run...', 25]];
  let py = by + 6;
  for (const [i, pl] of places.entries()) {
    if (!pl) { await R.themed('StartPanel', 7, 0, x + S.left + 10, py + 3, S.w - S.left - 20, 2); py += S.placeSep; continue; }
    const [t, id, bold, sub, dir] = pl, hot = o.hotPlace === i;
    if (hot) R.rect(x + S.left + 2, py, S.w - S.left - 4, S.placeRow, p.menuSel);
    await ic(R, id, 32, x + S.left + 8, py + 3, 24, dir);
    const col = hot ? '#fff' : p.placesText, font = bold ? FONTS.bold : FONTS.ui;
    const lines = wrapLines(R, t, S.w - S.left - 50, font);
    lines.forEach((l, k) => text(R, l, x + S.left + 36, py + 16 + (k - (lines.length - 1) / 2) * 13, {font, color: col}));
    if (sub) arrowRight(R, x + S.w - 22, py + 12, col);
    py += S.placeRow;
  }
  // Log Off / Turn Off Computer: shell32 icons 45 and 28, drawn at 24px.
  const ly = y + h - S.logoff;
  await R.themed('StartPanel', 8, 0, x, ly, S.w, S.logoff, {chrome: true});
  await ic(R, 45, 32, x + 176, ly + 8, 24);
  text(R, 'Log Off', x + 204, ly + 20, {color: '#fff', underline: 0});
  await ic(R, 28, 32, x + 251, ly + 8, 24);
  text(R, 'Turn Off Computer', x + 279, ly + 20, {color: '#fff', underline: 1});
}

function arrowRight(R, x, y, color) {
  const c = R.ctx; c.fillStyle = color;
  for (let i = 0; i < 4; i++) c.fillRect(x + i, y + i, 1, 7 - 2 * i);
}

function wrapLines(R, t, w, font = FONTS.ui) {
  const words = t.split(' '), out = []; let line = '';
  for (const wd of words) {
    const test = line ? `${line} ${wd}` : wd;
    if (width(R, test, font) > w && line) { out.push(line); line = wd; } else line = test;
  }
  out.push(line);
  return out;
}

// ---------- window ----------
export async function windowFrame(R, x, y, w, h, o = {}) {
  await fontsReady();
  const W = M.window, frame = o.active === false ? 2 : 1, B = W.border;
  await R.themed('Window', 1, 0, x, y, w, W.caption, {frame, chrome: true});
  await R.themed('Window', 7, 0, x, y + W.caption, B, h - W.caption - B, {frame, chrome: true});
  await R.themed('Window', 8, 0, x + w - B, y + W.caption, B, h - W.caption - B, {frame, chrome: true});
  await R.themed('Window', 9, 0, x, y + h - B, w, B, {frame, chrome: true});
  // Caption buttons: 21x21, frames 1-4 active (normal/hot/pressed/disabled), 5-8 inactive.
  const Bt = W.buttons, base = o.active === false ? 4 : 0;
  const parts = o.closeOnly ? [[18, Bt.close, 'CLOSEGLYPH']] : [[15, Bt.min, 'MINIMIZEGLYPH'], [17, Bt.max, 'MAXIMIZEGLYPH'], [18, Bt.close, 'CLOSEGLYPH']];
  const scheme = schemeName(R);
  for (const [part, off, glyph] of parts) {
    const bx = x + w + off, by = y + Bt.top;
    const state = (o.hot === part ? 2 : 1) + base;
    await R.themed('Window', part, 0, bx, by, Bt.size, Bt.size, {frame: state, chrome: true});
    const g = await imgOf(R, `${R.themeDir}/images/${scheme}_${glyph}_BMP.png`);
    if (g) R.ctx.drawImage(g, 0, (g.height / 8) * (state - 1), 13, g.height / 8, bx + 4, by + 4, 13, g.height / 8);
  }
  // measured: 16px icon at 6,8; title from x=27, baseline 22.
  if (o.icon) await ic(R, o.icon, 16, x + 6, y + 8, 16, o.iconDir);
  text(R, o.title || '', x + (o.icon ? 27 : 8), y + 22, {font: FONTS.caption, baseline: 'alphabetic', color: o.active === false ? '#d8e4f8' : '#fff', shadow: o.active === false ? null : '#0a1883'});
}

// Menu bar, toolbar and address bar of an Explorer window, then the status
// bar. Returns the free client rectangle between them.
async function explorerChrome(R, x, y, w, h, o) {
  const p = P(R), E = M.explorer, B = M.window.border;
  const titleIcon = o.titleIcon ?? o.icon;  // default: explorer.exe 101, the open folder
  await windowFrame(R, x, y, w, h, {...o, title: o.title || 'My Documents', icon: titleIcon ?? 101, iconDir: titleIcon ? 'shell32' : 'explorer'});
  const L = x + B, Rr = x + w - B, cw = Rr - L;
  // measured: a light 1px line runs inside the frame around the client area.
  R.rect(L, y + M.window.caption, cw, h - M.window.caption - B, null, p.clientEdge);
  const cx = L + 1, cr = Rr - 1, top = y + M.window.caption + 1;
  // Rebar bands: menu, 1px gap, toolbar, address (measured 31..115).
  const rebarH = E.menu + 1 + E.toolbar + E.address;
  if (R.dark) R.rect(cx, top, cr - cx, rebarH, p.face);
  else await R.themed('Rebar', 0, 0, cx, top, cr - cx, rebarH);
  const etched = (yy, x0 = cx, x1 = cr) => { R.rect(x0, yy, x1 - x0, 1, p.edge); R.rect(x0, yy + 1, x1 - x0, 1, R.dark ? '#46474c' : '#fff'); };
  // Menu band (measured: item text starts at x=14, items 18px apart past
  // their text; underlined access keys) and the Windows flag band (shell32
  // bitmap 240, first frame, on white, measured at 690,30).
  const flagX = x + w - 34;  // measured: flag at 690, band edge at 680 in a 724px window
  // GDI places menu items 16px apart past their advance width (measured: File 14, Edit 46, View 80…).
  let mx = x + 14;
  for (const [m, u] of [['File', 0], ['Edit', 0], ['View', 0], ['Favorites', 1], ['Tools', 0], ['Help', 0]]) {
    // An inactive window greys its menu bar (GRAYTEXT #aca899).
    text(R, m, mx, top + 14, {baseline: 'alphabetic', color: o.active === false ? '#aca899' : p.text, underline: o.active === false ? null : u});
    mx += width(R, m) + 16;
  }
  R.rect(flagX - 10, top, 1, E.menu - 1, p.edge);
  R.rect(flagX - 9, top, cr - flagX + 9, E.menu - 1, R.dark ? p.face : '#fff');
  const flag = await imgOf(R, `${A}/shell32bmp/240.png`);
  if (flag) R.ctx.drawImage(flag, 0, 0, 22, 22, flagX, top - 1, 22, 22);
  etched(top + E.menu - 1, cx, flagX - 10);
  // Standard buttons (measured positions; shell32 214 icons).
  const ty = top + E.menu + 1;
  const tb = `${A}/shell32bmp/214.png`;
  // Back/Forward with no history are disabled: greyed icon and text.
  const off = !!o.noHistory, dis = off ? '#aca899' : p.text;
  if (off) R.ctx.filter = 'grayscale(1) opacity(0.45)';
  await cell(R, tb, TB.back, 24, x + 13, ty + 7);
  await cell(R, tb, TB.forward, 24, x + 91, ty + 7);
  R.ctx.filter = 'none';
  text(R, 'Back', x + 41, ty + 23, {baseline: 'alphabetic', color: dis});
  arrow(R, x + 73, ty + 17, dis);
  arrow(R, x + 124, ty + 17, dis);
  await cell(R, tb, TB.up, 24, x + 138, ty + 7);
  await R.themed('Toolbar', 5, 0, x + 165, ty + 2, 8, 34);
  await cell(R, tb, TB.search, 24, x + 175, ty + 7);
  text(R, 'Search', x + 203, ty + 23, {baseline: 'alphabetic', color: p.text});
  if (o.folders) await R.themed('Toolbar', 1, 0, x + 244, ty, 74, 38, {frame: 5});
  await cell(R, tb, TB.folders, 24, x + 248, ty + 7 + (o.folders ? 1 : 0));
  text(R, 'Folders', x + 276, ty + 23 + (o.folders ? 1 : 0), {baseline: 'alphabetic', color: p.text});
  await R.themed('Toolbar', 5, 0, x + 317, ty + 2, 8, 34);
  await cell(R, tb, TB.views, 24, x + 328, ty + 7);
  arrow(R, x + 356, ty + 17, p.text);
  etched(ty + E.toolbar - 2);
  // Address bar (measured): gray label, combo box 53..662, Go button.
  const ay = ty + E.toolbar;
  text(R, 'Address', x + 11, ay + 15, {baseline: 'alphabetic', color: p.rebarText, underline: 1});
  const fx = x + 53, fw = w - 53 - 62;
  R.rect(fx, ay, fw, 22, p.window, p.border);
  await ic(R, o.addressIcon ?? 235, 16, fx + 3, ay + 3);
  text(R, o.title || 'My Documents', fx + 23, ay + 14, {baseline: 'alphabetic', color: p.text});
  await R.themed('ComboBox', 1, 0, fx + fw - 17, ay + 1, 16, 20, {frame: 1});
  const glyph = await imgOf(R, `${R.themeDir}/images/${schemeName(R)}_COMBOBUTTONGLYPH_BMP.png`);
  if (glyph) R.ctx.drawImage(glyph, 0, 0, 10, 7, fx + fw - 14, ay + 8, 10, 7);
  await R.picture(`${A}/shell32bmp/230.png`, x + w - 56, ay + 1, 20, 20);
  text(R, 'Go', x + w - 32, ay + 15, {baseline: 'alphabetic', color: p.text});
  // Status bar (measured: 23px above the bottom frame).
  const sy = y + h - B - 23;
  if (o.status !== false) {
    if (R.dark) R.rect(cx, sy, cr - cx, 23, p.face);
    else await R.themed('Status', 0, 0, cx, sy, cr - cx, 23);
    const st = o.status || ['', '', ''];
    const div = [x + 484, x + 562];
    for (const dx of div) await R.themed('Status', 1, 0, dx - 2, sy + 4, 3, 15);
    text(R, st[0], x + 6, sy + 15, {baseline: 'alphabetic', color: p.text});
    text(R, st[1], x + 490, sy + 15, {baseline: 'alphabetic', color: p.text});
    if (st[2]) { await ic(R, 16, 16, x + 568, sy + 4); text(R, st[2], x + 588, sy + 15, {baseline: 'alphabetic', color: p.text}); }
    sizeGrip(R, x + w - 8, y + h - 8);
  }
  return [cx, ay + 22, cr - cx, (o.status === false ? y + h - B - 1 : sy) - (ay + 22)];
}

// Explorer with the Folders pane and Icons view: the layout of 7.png.
export async function explorerFolders(R, x, y, w, h, o = {}) {
  const p = P(R), E = M.explorer;
  const [cx, cy, cw, ch] = await explorerChrome(R, x, y, w, h, {...o, folders: true});
  // Folders pane: header "Folders" with a close glyph, tree below, splitter.
  const fw = E.folders;
  R.rect(cx, cy, fw, ch, p.face);
  R.rect(cx, cy, fw, 22, R.dark ? p.face : '#f1efe2');
  text(R, 'Folders', cx + 5, cy + 16, {baseline: 'alphabetic', color: p.text});
  closeGlyph(R, x + 189, y + 121, p.text);
  R.rect(cx, cy + 22, fw - 6, 1, '#a5a5a5');
  const ty = cy + 23, th = ch - 23;
  R.rect(cx, ty, fw - 6, th, p.window);
  const rows = o.tree || [];
  // Row 17px, icon 16 at row+1; indent 19 per level; text 21px after the icon.
  for (const [i, r] of rows.entries()) {
    const ry = ty + i * 17, ix = cx + 2 + r.level * 19;
    if (r.expander) await R.themed('TreeView', 2, 0, ix - 15, ry + 4, 9, 9, {frame: r.expander === '-' ? 2 : 1});
    await ic(R, r.icon, 16, ix, ry + 1, 16, r.dir);
    const tx = ix + 21, tw = width(R, r.text);
    if (r.selected) { R.rect(tx - 2, ry, tw + 4, 17, p.menuSel); focusRect(R, tx - 2, ry, tw + 4, 17); }
    text(R, r.text, tx, ry + 14, {baseline: 'alphabetic', color: r.selected ? '#fff' : p.text});
  }
  if (o.treeScroll) await hScroll(R, cx, cy + ch - 17, fw - 6, o.treeScroll);
  // Icons view: 32px icons on a 75px grid, labels below (max two lines).
  const vx = cx + fw, vw = cw - fw;
  R.rect(vx, cy, vw, ch, p.window);
  const items = o.items || [];
  const cols = Math.max(1, Math.floor((vw - 10) / 75));
  for (const [i, it] of items.entries()) {
    const gx = vx + 12 + (i % cols) * 75, gy = cy + 5 + Math.floor(i / cols) * 75;
    await ic(R, it.icon, 32, gx + 11, gy, 32, it.dir);
    const lines = labelLines(R, it.name, 70);
    const lw = Math.max(...lines.map(l => width(R, l)));
    if (it.selected) R.rect(Math.round(gx + 27 - lw / 2) - 2, gy + 35, Math.ceil(lw) + 4, lines.length * 13 + 2, R.dark ? '#3b3c40' : p.face);
    lines.forEach((l, k) => text(R, l, gx + 27, gy + 47 + k * 13, {baseline: 'alphabetic', align: 'center', color: p.text}));
  }
}

// Status bar size grip at 96 DPI (measured): six 2x2 dots on a 4px grid in
// a triangle, each with a white highlight right and below; (x, y) is the
// bottom-right dot.
function sizeGrip(R, x, y) {
  const c = R.ctx;
  for (const [i, j] of [[0, 0], [-4, 0], [-8, 0], [0, -4], [-4, -4], [0, -8]]) {
    c.fillStyle = '#fff'; c.fillRect(x + i + 2, y + j + 1, 1, 2); c.fillRect(x + i + 1, y + j + 2, 1, 1);
    c.fillStyle = '#b8b4a3'; c.fillRect(x + i, y + j, 2, 2);
  }
}

// Horizontal scroll bar (theme ScrollBar parts): arrows are frames 9 (left)
// and 13 (right) of SBP_ARROWBTN, thumb and gripper frame 1, 17px tall.
async function hScroll(R, x, y, w, thumb = 0.7) {
  await R.themed('ScrollBar', 4, 0, x + 17, y, w - 34, 17, {frame: 1});
  await R.themed('ScrollBar', 1, 0, x, y, 17, 17, {frame: 9});
  await R.themed('ScrollBar', 1, 0, x + w - 17, y, 17, 17, {frame: 13});
  const tw = Math.round((w - 34) * thumb);
  await R.themed('ScrollBar', 2, 0, x + 17, y, tw, 17, {frame: 1});
  const g = await imgOf(R, `${R.themeDir}/images/${schemeName(R)}_SCROLLTHUMBGRIPPERHORIZONTAL_BMP.png`);
  if (g) { const gh = g.height / 4; R.ctx.drawImage(g, 0, 0, g.width, gh, Math.round(x + 17 + (tw - g.width) / 2), Math.round(y + (17 - gh) / 2), g.width, gh); }
}
// Image prefix of the colour scheme in luna.msstyles.
function schemeName(R) { return R.themeDir.endsWith('olive') ? 'HOMESTEAD' : R.themeDir.endsWith('silver') ? 'METALLIC' : 'BLUE'; }

// The Folders band close button: a plain 8x7 cross (measured).
function closeGlyph(R, x, y, color) {
  const rows = ['##....##', '.##..##.', '..####..', '...##...', '..####..', '.##..##.', '##....##'];
  R.ctx.fillStyle = color;
  rows.forEach((r, j) => [...r].forEach((ch, i) => ch === '#' && R.ctx.fillRect(x + i, y + j, 1, 1)));
}

// Dotted focus rectangle (every other pixel), as DrawFocusRect leaves it.
function focusRect(R, x, y, w, h) {
  const c = R.ctx; c.fillStyle = '#000';
  for (let i = 0; i < w; i += 2) { c.fillRect(x + i, y, 1, 1); c.fillRect(x + i, y + h - 1, 1, 1); }
  for (let j = 0; j < h; j += 2) { c.fillRect(x, y + j, 1, 1); c.fillRect(x + w - 1, y + j, 1, 1); }
}

// Icon label: up to two lines, the second cut with "...".
function labelLines(R, t, w) {
  // Wrap at spaces only; at most two lines; a line that does not fit (or the
  // second line when text remains) ends with "...".
  const words = t.split(' '), out = [];
  let i = 0;
  while (i < words.length && out.length < 2) {
    let line = words[i++];
    while (i < words.length && width(R, `${line} ${words[i]}`) <= w) line += ` ${words[i++]}`;
    const more = out.length === 1 && i < words.length;
    if (width(R, line) > w || more) {
      let full = more ? `${line} ${words.slice(i).join(' ')}` : line;
      while (full.length > 1 && width(R, full + '...') > w) full = full.slice(0, -1);
      out.push(full.trimEnd() + '...');
      break;
    }
    out.push(line);
  }
  return out;
}

// Explorer with the task pane on the left and Tiles view (default for My
// Documents). Task pane per blue_ss.dll markup.
export async function explorer(R, x, y, w, h, o = {}) {
  const p = P(R), E = M.explorer;
  const [cx, cy, cw, ch] = await explorerChrome(R, x, y, w, h, {...o, status: false});
  // markup: sectionlist gradient rgb(123,162,231) -> rgb(99,117,214), padding 12.
  const g = R.ctx.createLinearGradient(0, cy, 0, cy + ch);
  const TP = TASKPANE[schemeName(R)];
  g.addColorStop(0, R.dark ? '#25324a' : TP.pane[0]);
  g.addColorStop(1, R.dark ? '#1a2234' : TP.pane[1]);
  R.rect(cx, cy, E.taskPane, ch, g);
  const groups = o.groups || MY_DOCS_GROUPS;
  // markup: sectionlist padding 12, 15px between groups (checked on 11.png).
  let gy = cy + 12;
  const gx = cx + 12, gw = E.taskPane - 24;
  for (const grp of groups) {
    await taskGroup(R, gx, gy, gw, grp);
    gy += taskGroupHeight(R, gw, grp) + 15;
  }
  if (o.categories) return categoryTiles(R, cx + E.taskPane, cy, cw - E.taskPane, ch, o.categories);
  // Content: Tiles view.
  const vx = cx + E.taskPane, vw = cw - E.taskPane;
  R.rect(vx, cy, vw, ch, p.window);
  const tiles = o.tiles || [];
  let ix = vx + 16, iy2 = cy + 14;
  for (const [i, [name, type, icon]] of tiles.entries()) {
    if (o.selected === i) R.rect(ix + 52, iy2 + 10, Math.max(width(R, name), width(R, type)) + 6, 30, p.menuSel);
    await ic(R, icon, 48, ix, iy2);
    text(R, name, ix + 55, iy2 + 22, {baseline: 'alphabetic', color: o.selected === i ? '#fff' : p.text});
    text(R, type, ix + 55, iy2 + 35, {baseline: 'alphabetic', color: o.selected === i ? '#dbe6ff' : p.subtext});
    ix += 230;
    if (ix + 220 > vx + vw) { ix = vx + 16; iy2 += 64; }
  }
}

// markup: header 23px (bitmap 112, or 110 for the main group), arrow
// 21x23 right-aligned (100/101 expanded, 102/103 collapsed; 104-107 main),
// title Tahoma 8pt bold rgb(33,93,198) (white on the main group), padding 10;
// task list rgb(214,223,247) with a white border (left, right, bottom),
// padding 12/10, tasks 16px + 4px apart, 16px icon, text 6px after it.
const HEAD = 25;  // measured (11.png): header bitmap 21px stretched to 25
// markup per colour scheme: blue_ss.dll, home_ss.dll (olive), metal_ss.dll (silver).
const TASKPANE = {
  BLUE: {dll: 'blue_ss', pane: ['rgb(123,162,231)', 'rgb(99,117,214)'], head: 'rgb(33,93,198)', list: 'rgb(214,223,247)', mainList: 'rgb(239,243,255)', task: 'rgb(33,93,198)'},
  HOMESTEAD: {dll: 'home_ss', pane: ['rgb(204,217,173)', 'rgb(165,189,132)'], head: 'rgb(86,102,45)', list: 'rgb(246,246,236)', mainList: 'rgb(246,246,236)', task: 'rgb(86,102,45)'},
  METALLIC: {dll: 'metal_ss', pane: ['rgb(196,200,212)', 'rgb(177,179,200)'], head: 'rgb(63,61,61)', list: 'rgb(240,241,245)', mainList: 'rgb(240,241,245)', task: 'rgb(63,61,61)'},
};
// markup NameSpaceItemInfo: name (bold) and type, 5px above the name.
function taskGroupHeight(R, w, grp) {
  if (grp.collapsed) return HEAD;
  // measured: list 8px above the first task, 20px per task, 7px below;
  // details: name and type baselines 21 and 34px down, 44px in all.
  if (grp.info) return HEAD + 18 + grp.info.length * 13;
  return HEAD + (grp.items.length ? 8 + grp.items.length * 20 + 7 : 0);
}
async function taskGroup(R, x, y, w, grp) {
  const p = P(R), main = !!grp.main, TP = TASKPANE[schemeName(R)];
  // markup: rcbmp(112, …, #FF00FF, …) — magenta is transparent.
  const head = await keyed(R, `${A}/${TP.dll}/${main ? 110 : 112}.png`, [255, 0, 255]);
  if (head) {
    const c = R.ctx, hw = head.width, hh = head.height;
    if (R.dark) c.filter = 'brightness(0.35) saturate(1.4)';
    // Stretch the middle, keep 2px at the left, right and top (borderthickness
    // 2,2,2,0): the rounded corners stay as drawn.
    for (const [sy, sh, dy, dh] of [[0, 2, 0, 2], [2, hh - 2, 2, HEAD - 2]]) {
      c.drawImage(head, 0, sy, 2, sh, x, y + dy, 2, dh);
      c.drawImage(head, 2, sy, hw - 4, sh, x + 2, y + dy, w - 4, dh);
      c.drawImage(head, hw - 2, sy, 2, sh, x + w - 2, y + dy, 2, dh);
    }
    c.filter = 'none';
  }
  text(R, grp.title, x + 10, y + HEAD / 2, {font: FONTS.bold, color: main ? '#fff' : (R.dark ? '#9cc0ff' : TP.head)});
  const arrowId = (main ? 104 : 100) + (grp.collapsed ? 2 : 0) + (grp.hot ? 1 : 0);
  await R.picture(`${A}/${TP.dll}/${arrowId}.png`, x + w - 22, y + 1, 21, 23);
  if (grp.collapsed || (!grp.items?.length && !grp.info)) return;
  const ly = y + HEAD, lh = taskGroupHeight(R, w, grp) - HEAD;
  R.rect(x, ly, w, lh, R.dark ? '#2a3550' : (main ? TP.mainList : TP.list));
  R.rect(x, ly, 1, lh, '#fff'); R.rect(x + w - 1, ly, 1, lh, '#fff'); R.rect(x, ly + lh - 1, w, 1, '#fff');
  if (grp.info) {
    grp.info.forEach((t, k) => text(R, t, x + 12, ly + 21 + k * 13, {baseline: 'alphabetic', font: k === 0 ? FONTS.bold : FONTS.ui, color: R.dark ? p.text : '#000'}));
    return;
  }
  let iy = ly + 8;
  for (const [t, icon] of grp.items) {
    await ic(R, icon, 16, x + 12, iy);
    text(R, t, x + 12 + 16 + 6, iy + 8, {color: R.dark ? p.link : TP.task});
    iy += 20;
  }
}

// Tiles grouped by category, as My Computer shows them (layout from 11.png):
// bold heading with a fading underline, 48px icons, two columns.
async function categoryTiles(R, x, y, w, h, cats) {
  // measured (11.png, scaled back): heading baseline 13px below the group
  // top, 1px underline at 17, 48px icons from 34 on a 216x56 grid, label
  // 68px from the left, next group 8px below the last row.
  const p = P(R), c = R.ctx;
  R.rect(x, y, w, h, p.window);
  let gy = y;
  for (const cat of cats) {
    text(R, cat.title, x + 13, gy + 13, {baseline: 'alphabetic', font: FONTS.bold, color: R.dark ? p.text : '#000'});
    const g = c.createLinearGradient(x, 0, x + w * 0.6, 0);
    g.addColorStop(0, R.dark ? '#5a7bd0' : 'rgb(112,140,215)'); g.addColorStop(1, R.dark ? 'rgba(90,123,208,0)' : 'rgba(112,140,215,0)');
    R.rect(x, gy + 17, w * 0.6, 1, g);
    for (const [i, [name, icon]] of cat.items.entries()) {
      const tx = x + 16 + (i % 2) * 216, ty = gy + 34 + Math.floor(i / 2) * 56;
      await ic(R, icon, 48, tx, ty);
      text(R, name, tx + 52, ty + 27, {baseline: 'alphabetic', color: p.text});
    }
    gy += 34 + Math.ceil(cat.items.length / 2) * 56 + 8;
  }
}

// Task pane groups. My Computer is checked against 11.png; the My Documents
// task icons (new folder 319, publish 257, share 172) are chosen from
// shell32 by meaning — no screenshot to check them yet.
export const MY_DOCS_GROUPS = [
  {title: 'File and Folder Tasks', items: [['Make a new folder', 319], ['Publish this folder to the Web', 257], ['Share this folder', 172]]},
  {title: 'Other Places', items: [['Desktop', 35], ['Shared Documents', 4], ['My Computer', 16], ['My Network Places', 18]]},
  {title: 'Details', collapsed: true},
];
export const MY_COMPUTER_GROUPS = [
  {title: 'System Tasks', items: [['View system information', 1007], ['Add or remove programs', 271], ['Change a setting', 22]]},
  {title: 'Other Places', items: [['My Network Places', 18], ['My Documents', 235], ['Shared Documents', 4], ['Control Panel', 22]]},
  {title: 'Details', info: ['My Computer', 'System Folder']},
];
const MY_COMPUTER = [
  {title: 'Files Stored on This Computer', items: [['Shared Documents', 4], ["Administrator's Documents", 4]]},
  {title: 'Hard Disk Drives', items: [['Local Disk (C:)', 8]]},
  {title: 'Devices with Removable Storage', items: [['3½ Floppy (A:)', 7], ['CD Drive (D:)', 11]]},
];

export async function contextMenu(R, x, y, items, o = {}) {
  await fontsReady();
  const p = P(R), item = 17, sep = 9, w = 190;
  const h = items.reduce((a, it) => a + (it ? item : sep), 0) + 6;
  const c = R.ctx;
  c.save(); c.shadowColor = 'rgba(0,0,0,0.35)'; c.shadowBlur = 4; c.shadowOffsetX = 3; c.shadowOffsetY = 3;
  R.rect(x, y, w, h, p.menuBg); c.restore();
  R.rect(x, y, w, h, null, p.menuBorder);
  let iy = y + 3;
  for (const [i, it] of items.entries()) {
    if (!it) { R.line(x + 2, iy + 4, x + w - 3, iy + 4, p.menuBorder); iy += sep; continue; }
    const hot = o.hot === i;
    if (hot) R.rect(x + 2, iy, w - 4, item, p.menuSel);
    if (it.icon) await ic(R, it.icon, 16, x + 3, iy + 1);
    text(R, it.text, x + 22, iy + 13, {baseline: 'alphabetic', color: hot ? '#fff' : it.disabled || it.header ? p.subtext : p.text, font: it.bold || it.header ? FONTS.bold : FONTS.ui});
    if (it.sub) arrowRight(R, x + w - 12, iy + 5, hot ? '#fff' : p.text);
    iy += item;
  }
}

// ---------- scenes ----------
export const docs = [['My Music', 'File Folder', 237], ['My Pictures', 'File Folder', 236], ['My Videos', 'File Folder', 238],
  ['report.doc', 'Microsoft Word Document', 1], ['notes.txt', 'Text Document', 152], ['budget.xls', 'Microsoft Excel Worksheet', 1]];
export const fileMenu = [{text: 'Open', bold: true}, {text: 'Edit'}, {text: 'New'}, {text: 'Print'}, null, {text: 'Open With', sub: true}, null,
  {text: 'Send To', sub: true}, null, {text: 'Cut'}, {text: 'Copy'}, null, {text: 'Create Shortcut'}, {text: 'Delete'}, {text: 'Rename'}, null, {text: 'Properties'}];
export const desktopMenu = [{text: 'Arrange Icons By', sub: true}, {text: 'Refresh'}, null, {text: 'Paste', disabled: true}, {text: 'Paste Shortcut', disabled: true},
  {text: 'Undo Delete'}, null, {text: 'New', sub: true}, null, {text: 'Properties'}];

// The tree and items of 7.png. Files of programs XP does not ship (Office,
// FileZilla, Remote Desktop files) get the "unknown type" icon XP would show.
const TREE = [
  {text: 'Desktop', icon: 35, level: 0},
  {text: 'My Documents', icon: 235, level: 1, expander: '-', selected: true},
  {text: 'Bluetooth Exchange Folder', icon: 4, level: 2},
  {text: 'Kickoff', icon: 4, level: 2},
  {text: 'My Data Sources', icon: 4, level: 2},
  {text: 'My Music', icon: 237, level: 2},
  {text: 'My Pictures', icon: 236, level: 2},
  {text: 'My Videos', icon: 238, level: 2},
  {text: 'Sperry Software', icon: 4, level: 2},
  {text: 'SQL Server Management Studio', icon: 4, level: 2, expander: '+'},
  {text: 'temp', icon: 4, level: 2, expander: '+'},
  {text: 'Visual Studio 2005', icon: 4, level: 2, expander: '+'},
  {text: 'My Computer', icon: 16, level: 1, expander: '+'},
  {text: 'My Network Places', icon: 18, level: 1, expander: '+'},
  {text: 'Recycle Bin', icon: 32, level: 1},
];
const ITEMS = [
  ['Bluetooth Exchange Folder', 4], ['Kickoff', 4], ['My Data Sources', 4], ['My Music', 237], ['My Pictures', 236], ['My Videos', 238],
  ['Sperry Software', 4], ['SQL Server Management Studio', 4], ['temp', 4], ['Visual Studio 2005', 4], ['accts.xlsx', 1], ['AutoCorrect Backup Document.wbk', 1, true],
  ['AutoCorrect.dot', 1, true], ['contacts.xls', 1, true], ['Default.rdp', 1, true], ['FileZilla_3.3.1_win32-setup.exe', 1, true], ['Lease_Document.doc', 1, true], ['LotusInstall.log', 152, true],
  ['Map_Drive.bat', 153, true], ['Safe2.txt', 152, true], ['Safe.txt', 152], ['sap.txt', 152], ['Vacation 2009.xls', 1],
].map(([name, icon, selected]) => ({name, icon, selected}));

export const schemes = [
  {id: 'blue', label: 'синяя (Luna)', theme: `${BASE}/luna-blue`},
  {id: 'olive', label: 'оливковая', theme: `${BASE}/luna-olive`},
  {id: 'silver', label: 'серебристая', theme: `${BASE}/luna-silver`},
];

const TRAY = [[10604, 'xpsp2res'], [100, 'tourstrt'], [10603, 'xpsp2res']];
const myDocsTask = [{title: 'My Documents', icon: 101, dir: 'explorer', active: true}];

export const scenes = [
    {id: 'desktop', title: 'Рабочий стол',
      notes: '<b>Рабочий стол XP</b> (сверено с 8.png). Обои Bliss, только «Корзина» в правом нижнем углу (SP2). Панель задач 30 px, кнопка «start» — Franklin Gothic Medium 14pt курсив с тенью #454c10 (из темы).',
      async draw(R) { await desktop(R); await taskbar(R, {time: '4:39 PM'}); }},
    {id: 'start', title: 'Меню «Пуск»',
      notes: '<b>Меню «Пуск» XP</b> (сверено с 10.png). Иконки мест — 32 px из shell32, уменьшенные до 24 px; «Log Off» и «Turn Off Computer» — shell32 45 и 28. Высота пункта 30 px, разделители 8 px. IE и Media Player — иконки версий из образа XP (IE6, WMP 9); на 10.png стоят более поздние IE7 и WMP 11.',
      async draw(R) { await desktop(R); await taskbar(R, {start: 2, trayIcons: TRAY, time: '7:16 PM'}); await startMenu(R, {hotPlace: 0}); }},
    {id: 'explorer', title: 'Проводник',
      notes: '<b>Проводник XP</b> с панелью «Folders» и видом «Icons» — повторяет 7.png (окно 724×547). Иконки панели — shell32 bitmap 214 (24 px), флажок — shell32 bitmap 240, «Go» — shell32 bitmap 230. Под строкой меню и панелью инструментов — вдавленная линия #d8d2bd + белая.',
      async draw(R) {
        await desktop(R);
        await explorerFolders(R, 150, 60, 724, 547, {tree: TREE, treeScroll: 0.8, items: ITEMS, status: ['9 objects selected', '6.53 MB', 'My Computer']});
        await taskbar(R, {tasks: myDocsTask});
      }},
    {id: 'explorer-tasks', title: 'Мой компьютер',
      notes: '<b>«Мой компьютер» с панелью задач</b> — повторяет 11.png (уменьшенный скриншот, сверены раскладка и иконки). Панель — по разметке blue_ss.dll / home_ss.dll / metal_ss.dll (у каждой схемы свои цвета и картинки): отступы 12 и 15, заголовок группы 25 px (картинка 112, пурпурный цвет прозрачный), стрелки 100 (развёрнуто) и 102 (свёрнуто). Иконки задач: 1007, 271, 22; мест: 18, 235, 4, 22.',
      async draw(R) {
        await desktop(R);
        await explorer(R, 120, 40, 794, 594, {title: 'My Computer', icon: 16, addressIcon: 16, groups: MY_COMPUTER_GROUPS, categories: MY_COMPUTER, active: false, noHistory: true});
        await taskbar(R, {tasks: [{title: 'My Computer', icon: 16}]});
      }},
    {id: 'explorer-menu', title: 'Меню файла',
      notes: 'Контекстное меню файла в Проводнике XP: плоское белое меню с синей подсветкой (FlatMenus = true в теме).',
      async draw(R) {
        await desktop(R);
        await explorer(R, 90, 40, 840, 600, {tiles: docs, selected: 3});
        await taskbar(R, {tasks: myDocsTask});
        await contextMenu(R, 460, 180, fileMenu, {hot: 9});
      }},
    {id: 'desktop-menu', title: 'Меню рабочего стола',
      notes: 'Контекстное меню рабочего стола XP.',
      async draw(R) { await desktop(R); await taskbar(R); await contextMenu(R, 420, 260, desktopMenu, {hot: 0}); }},
    {id: 'two-windows', title: 'Активное и неактивное окно',
      notes: 'Неактивное окно: светлый заголовок (второй кадр FRAMECAPTION), текст #d8e4f8 без тени; у активного — наведение на «закрыть».',
      async draw(R) {
        await desktop(R);
        await explorer(R, 40, 30, 700, 480, {title: 'My Computer', titleIcon: 16, addressIcon: 16, tiles: [['Local Disk (C:)', 'Local Disk', 8], ['CD Drive (D:)', 'CD Drive', 11]], active: false});
        await explorer(R, 260, 200, 700, 480, {tiles: docs, hot: 18});
        await taskbar(R, {tasks: [{title: 'My Computer', icon: 16}, {...myDocsTask[0]}]});
      }},
  ];

// Vanilla Windows XP: the three original colour schemes, no dark theme.
export default {
  base: BASE,
  iconDir: ICONS,
  screen: [1024, 768],
  variants: schemes,
  scenes,
};
