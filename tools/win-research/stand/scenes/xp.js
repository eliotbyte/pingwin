// Windows XP (Luna) — design document as code.
//
// Built from the Luna theme (luna.msstyles, INI-based: three colour schemes),
// shell32.dll icons and explorer.exe bitmaps. Numbers marked "~" are
// estimates; "theme" numbers come from the INI; "preview" numbers were
// measured on Microsoft's own taskbar preview bitmaps in explorer.exe.
//
// The dark variant is our design (Windows XP had none; the closest is the
// unreleased "Royale Noir" style): dark chrome, dark white surfaces.

export const BASE = 'xp';
export const ICONS = `${BASE}/assets/shell32`;

export const M = {
  taskbar: {
    height: 30,                  // preview bitmap 146: 30px
    start: {w: 98},              // preview: ~98px, image frames 99x33 (3 states)
    button: {x: 104, top: 3, h: 24, w: 160, gap: 3},  // preview: top 3, ~24 tall
    tray: {w: 120},              // ~ TNP_BACKGROUND, image 110x28
  },
  start: {
    // theme: DefaultPaneSize of StartPanel and its parts
    w: 380, h: 440,              // theme: StartPanel 380x440
    user: 64,                    // theme: SPP_USERPANE 380x64
    left: 190,                   // theme: SPP_PROGLIST 190x306
    moreProgs: 30,               // theme: SPP_MOREPROGRAMS 190x30
    logoff: 40,                  // theme: SPP_LOGOFF 380x40
    row: 36,                     // ~ MFU row with 32px icon
    placeRow: 26,                // ~ (places list is 190x336)
  },
  window: {
    caption: 29,                 // theme: FRAMECAPTION 66x58, 2 frames
    border: 4,                   // ~ FRAMELEFT image 5px
    buttons: {size: 21, top: 5, close: -25, max: -49, min: -73},  // theme OFFSET
  },
  explorer: {
    menu: 22, toolbar: 36, address: 24,   // ~
    taskPane: 210,                        // ~
  },
  fonts: {
    ui: '11px Tahoma',                    // theme: Tahoma 8pt
    caption: 'bold 13px "Trebuchet MS"',  // theme: Trebuchet MS 10pt bold
    start: 'italic 19px "Franklin Gothic Medium"',  // theme: 14pt italic
    user: '19px "Franklin Gothic Medium"',
  },
};

export const LIGHT = {
  window: '#ffffff', face: '#ece9d8', text: '#000000', subtext: '#808080',
  link: '#215dc6', placesText: '#0a246a', menuSel: '#316ac5', border: '#7f9db9',
  wallpaper: `${BASE}/bliss.jpg`, menuBg: '#ffffff', menuBorder: '#aca899',
};
export const DARK = {
  window: '#1c1d20', face: '#2b2c30', text: '#e6e6e6', subtext: '#9a9a9a',
  link: '#7fb2ff', placesText: '#c9d8f5', menuSel: '#2f5fb3', border: '#3b4250',
  wallpaper: `${BASE}/bliss-dark.jpg`, menuBg: '#25262a', menuBorder: '#4a4a4a',
};
export const P = R => (R.dark ? DARK : LIGHT);
export const ic = (R, id, size, x, y, s2) => R.picture(`${ICONS}/icon_${id}_${size}.png`, x, y, s2 ?? size, s2 ?? size);

export function text(R, t, x, y, o = {}) {
  const c = R.ctx;
  c.save();
  c.font = o.font || M.fonts.ui; c.textBaseline = 'middle'; c.textAlign = o.align || 'left';
  if (o.shadow) { c.fillStyle = o.shadow; c.fillText(t, x + (o.sx ?? 1), y + (o.sy ?? 1)); }
  c.fillStyle = o.color || '#000';
  c.fillText(t, x, y);
  c.restore();
}

// ---------- components ----------
export async function desktop(R) {
  await R.wallpaper(P(R).wallpaper);
  // XP SP2 shows only the Recycle Bin, in the bottom-right corner.
  const x = R.W - 78, y = R.H - M.taskbar.height - 76;
  await ic(R, 32, 48, x + 15, y);
  text(R, 'Recycle Bin', x + 39, y + 58, {align: 'center', color: '#fff', shadow: 'rgba(0,0,0,0.85)'});
}

export async function taskbar(R, o = {}) {
  const T = M.taskbar, y = R.H - T.height;
  await R.themed('TaskBar', 1, 0, 0, y, R.W, T.height, {chrome: true});
  // Start button: 3 frames (normal, hot, pressed); text and flag on top.
  await R.themed('Start::Button', 0, 0, 0, y, T.start.w, T.height, {frame: (o.start ?? 0) + 1, chrome: true});
  await R.picture(`${BASE}/assets/explorer/143.png`, 8, y + 5, 25, 20);
  text(R, 'start', 36, y + 15, {font: M.fonts.start, color: '#fff', shadow: 'rgba(0,0,0,0.6)'});
  // Task buttons: TaskBar::Toolbar TP_BUTTON, 6 frames.
  let x = T.button.x;
  for (const t of (o.tasks || [])) {
    const frame = t.active ? 3 : t.hot ? 2 : 1;
    await R.themed('TaskBar::Toolbar', 1, 0, x, y + T.button.top, T.button.w, T.button.h, {frame, chrome: true});
    await ic(R, t.icon, 16, x + 8, y + T.button.top + 4);
    text(R, t.title, x + 30, y + T.button.top + T.button.h / 2 + 1, {color: '#fff'});
    x += T.button.w + T.button.gap;
  }
  // Notification area.
  const tx = R.W - T.tray.w;
  await R.themed('TrayNotifyHoriz::TrayNotify', 1, 0, tx, y, T.tray.w, T.height, {chrome: true});
  await ic(R, 15, 16, tx + 18, y + 7);
  await ic(R, 18, 16, tx + 38, y + 7);
  text(R, o.time || '3:42 PM', R.W - 30, y + 15, {align: 'center', color: '#fff'});
}

export async function startMenu(R, o = {}) {
  const S = M.start, p = P(R), x = 0, y = R.H - M.taskbar.height - S.h;
  // User pane (blue) across the top.
  await R.themed('StartPanel', 1, 0, x, y, S.w, S.user, {chrome: true});
  await R.themed('StartPanel', 10, 0, x + 6, y + 6, 54, 54, {chrome: true});
  await ic(R, 220, 48, x + 9, y + 9);
  text(R, 'eliotbyte', x + 70, y + 33, {font: M.fonts.user, color: '#fff', shadow: 'rgba(0,0,0,0.45)'});
  // Program list (white) and places list (light blue).
  const by = y + S.user, bh = S.h - S.user - S.logoff;
  if (R.dark) R.rect(x, by, S.left, bh, p.window);
  else await R.themed('StartPanel', 4, 0, x, by, S.left, bh);
  if (R.dark) R.rect(x + S.left, by, S.w - S.left, bh, '#20283a');
  else await R.themed('StartPanel', 6, 0, x + S.left, by, S.w - S.left, bh);
  R.rect(x, by, 1, bh, '#0f3e99'); R.rect(x + S.w - 1, by, 1, bh, '#0f3e99');
  const pinned = [['Internet', 'Internet Explorer', 512], ['E-mail', 'Outlook Express', 20]];
  let ry = by + 6;
  for (const [i, [t1, t2, icon]] of pinned.entries()) {
    if (o.hotProgram === i) R.rect(x + 3, ry, S.left - 6, S.row, p.menuSel);
    await ic(R, icon, 32, x + 6, ry + 2);
    const col = o.hotProgram === i ? '#fff' : p.text;
    text(R, t1, x + 44, ry + 11, {font: 'bold 11px Tahoma', color: col});
    text(R, t2, x + 44, ry + 25, {color: o.hotProgram === i ? '#fff' : p.subtext});
    ry += S.row + 2;
  }
  await R.themed('StartPanel', 5, 0, x + 8, ry + 2, S.left - 16, 2);
  ry += 8;
  const mfu = [['Windows Media Player', 277], ['MSN', 239], ['Windows Movie Maker', 228], ['Tour Windows XP', 47], ['Paint', 270]];
  for (const [i, [t, icon]] of mfu.entries()) {
    const hot = o.hotProgram === i + pinned.length;
    if (hot) R.rect(x + 3, ry, S.left - 6, S.row, p.menuSel);
    await ic(R, icon, 32, x + 6, ry + 2);
    text(R, t, x + 44, ry + S.row / 2, {color: hot ? '#fff' : p.text});
    ry += S.row;
  }
  // "All Programs" at the bottom of the left column.
  const ay = by + bh - S.moreProgs;
  await R.themed('StartPanel', 5, 0, x + 8, ay - 4, S.left - 16, 2);
  text(R, 'All Programs', x + S.left / 2 - 4, ay + 14, {font: 'bold 11px Tahoma', color: p.text, align: 'center'});
  await R.themed('StartPanel', 3, o.allProgramsHot ? 2 : 0, x + S.left / 2 + 38, ay + 4, 19, 19);
  // Places list.
  const places = [['My Documents', 235, true], ['My Recent Documents', 21, true], ['My Pictures', 226, true], ['My Music', 225, true], ['My Computer', 16, true], null,
    ['Control Panel', 22], ['Set Program Access and Defaults', 47], ['Printers and Faxes', 17], null, ['Help and Support', 24], ['Search', 23], ['Run...', 25]];
  let py = by + 8;
  for (const [i, pl] of places.entries()) {
    if (!pl) { await R.themed('StartPanel', 7, 0, x + S.left + 10, py + 2, S.w - S.left - 20, 2); py += 8; continue; }
    const [t, icon, bold] = pl, hot = o.hotPlace === i;
    if (hot) R.rect(x + S.left + 3, py, S.w - S.left - 6, S.placeRow - 4, p.menuSel);
    await ic(R, icon, 32, x + S.left + 8, py + 1, 24);
    text(R, t, x + S.left + 38, py + 13, {font: bold ? 'bold 11px Tahoma' : M.fonts.ui, color: hot ? '#fff' : p.placesText});
    py += S.placeRow;
  }
  // Log off / Turn off bar.
  const ly = y + S.h - S.logoff;
  await R.themed('StartPanel', 8, 0, x, ly, S.w, S.logoff, {chrome: true});
  await R.picture(`${BASE}/assets/explorer/7010.png`, x + S.w - 230, ly + 8, 24, 24, 0);
  R.ctx.drawImage(await imgOf(R, `${BASE}/assets/explorer/7010.png`), 24, 0, 24, 24, x + S.w - 230, ly + 8, 24, 24);
  text(R, 'Log Off', x + S.w - 200, ly + 20, {color: '#fff'});
  R.ctx.drawImage(await imgOf(R, `${BASE}/assets/explorer/7010.png`), 48, 0, 24, 24, x + S.w - 130, ly + 8, 24, 24);
  text(R, 'Turn Off Computer', x + S.w - 100, ly + 20, {color: '#fff'});
}

const imgCache = {}, RUN = Date.now();  // bypass the browser cache
export function imgOf(R, src) {
  return imgCache[src] ??= new Promise(res => { const i = new Image(); i.onload = () => res(i); i.onerror = () => res(null); i.src = `${src}?r=${RUN}`; });
}

export async function windowFrame(R, x, y, w, h, o = {}) {
  const W = M.window, frame = o.active === false ? 2 : 1;
  await R.themed('Window', 1, 0, x, y, w, W.caption, {frame, chrome: true});
  await R.themed('Window', 7, 0, x, y + W.caption, W.border, h - W.caption - W.border, {frame, chrome: true});
  await R.themed('Window', 8, 0, x + w - W.border, y + W.caption, W.border, h - W.caption - W.border, {frame, chrome: true});
  await R.themed('Window', 9, 0, x, y + h - W.border, w, W.border, {frame, chrome: true});
  // Caption buttons: 21x21, frames 1-4 active (normal/hot/pressed/disabled), 5-8 inactive.
  const B = W.buttons, base = o.active === false ? 4 : 0;
  const parts = [[15, B.min, 'MINIMIZEGLYPH'], [17, B.max, 'MAXIMIZEGLYPH'], [18, B.close, 'CLOSEGLYPH']];
  for (const [part, off, glyph] of parts) {
    const bx = x + w + off, by = y + B.top;
    const state = (o.hot === part ? 2 : 1) + base;
    await R.themed('Window', part, 0, bx, by, B.size, B.size, {frame: state, chrome: true});
    const scheme = R.themeDir.split('-').pop() === 'olive' ? 'HOMESTEAD' : R.themeDir.endsWith('silver') ? 'METALLIC' : 'BLUE';
    const g = await imgOf(R, `${R.themeDir}/images/${scheme}_${glyph}_BMP.png`);
    if (g) R.ctx.drawImage(g, 0, (g.height / 8) * (state - 1), 13, g.height / 8, bx + 4, by + 4, 13, g.height / 8);
  }
  if (o.icon) await ic(R, o.icon, 16, x + 6, y + 7);
  text(R, o.title || '', x + (o.icon ? 27 : 8), y + 15, {font: M.fonts.caption, color: o.active === false ? '#d8e4f8' : '#fff', shadow: o.active === false ? null : '#0a1883'});
}

export async function explorer(R, x, y, w, h, o = {}) {
  const p = P(R), E = M.explorer, W = M.window;
  await windowFrame(R, x, y, w, h, {title: o.title || 'My Documents', icon: o.icon || 235, ...o});
  const cx = x + W.border, cw = w - 2 * W.border;
  let cy = y + W.caption;
  // Menu bar.
  R.rect(cx, cy, cw, E.menu, p.face);
  let mx = cx + 6;
  for (const m of ['File', 'Edit', 'View', 'Favorites', 'Tools', 'Help']) {
    text(R, m, mx, cy + E.menu / 2, {color: p.text});
    R.ctx.font = M.fonts.ui; mx += R.ctx.measureText(m).width + 14;
  }
  R.rect(cx + cw - 38, cy, 38, E.menu * 2 + 14, R.dark ? p.face : '#ffffff');
  await R.picture(`${BASE}/assets/explorer/143.png`, cx + cw - 32, cy + 8, 25, 20);
  cy += E.menu;
  // Standard toolbar.
  if (R.dark) R.rect(cx, cy, cw - 38, E.toolbar, p.face);
  else await R.themed('Rebar', 0, 0, cx, cy, cw - 38, E.toolbar);
  const tools = [['Back', 239, true], ['', 239], null, ['', 46], null, ['Search', 23], ['Folders', 4], null, ['', 133]];
  let tx = cx + 6;
  for (const t of tools) {
    if (!t) { R.line(tx + 2, cy + 6, tx + 2, cy + E.toolbar - 6, '#c5c2b2'); tx += 8; continue; }
    const [label, icon] = t;
    await ic(R, icon, 32, tx + 2, cy + 6, 24);
    if (label) text(R, label, tx + 30, cy + E.toolbar / 2, {color: p.text});
    R.ctx.font = M.fonts.ui;
    tx += 34 + (label ? R.ctx.measureText(label).width + 6 : 0);
  }
  cy += E.toolbar;
  // Address bar.
  R.rect(cx, cy, cw, E.address, p.face);
  text(R, 'Address', cx + 6, cy + E.address / 2, {color: p.subtext});
  R.rect(cx + 56, cy + 2, cw - 120, E.address - 4, p.window, p.border);
  await ic(R, o.icon || 235, 16, cx + 60, cy + 4);
  text(R, o.title || 'My Documents', cx + 80, cy + E.address / 2, {color: p.text});
  text(R, 'Go', cx + cw - 36, cy + E.address / 2, {color: p.text});
  cy += E.address;
  // Task pane on the left: blue gradient with group boxes.
  const ch = y + h - W.border - cy;
  const g = R.ctx.createLinearGradient(0, cy, 0, cy + ch);
  // theme: [ExplorerBar] GradientColor1/2 (differs per colour scheme)
  const eb = R.T.data.ExplorerBar?.[0]?.[0] || {};
  g.addColorStop(0, R.dark ? '#25324a' : (eb.GRADIENTCOLOR1 || '#7ba2e7'));
  g.addColorStop(1, R.dark ? '#1a2234' : (eb.GRADIENTCOLOR2 || '#6375d6'));
  R.rect(cx, cy, E.taskPane, ch, g);
  let gy = cy + 12;
  const groups = [
    ['File and Folder Tasks', true, [['Make a new folder', 46], ['Publish this folder to the Web', 14], ['Share this folder', 147]]],
    ['Other Places', false, [['Desktop', 35], ['Shared Documents', 4], ['My Computer', 16], ['My Network Places', 18]]],
    ['Details', false, []],
  ];
  for (const [title, special, items] of groups) {
    await R.themed('ExplorerBar', special ? 12 : 8, 0, cx + 12, gy, E.taskPane - 24, 25);
    text(R, title, cx + 24, gy + 13, {font: 'bold 11px Tahoma', color: special ? '#fff' : '#215dc6'});
    await R.themed('ExplorerBar', special ? 10 : 6, 0, cx + E.taskPane - 36, gy + 3, 19, 19);
    gy += 25;
    if (items.length) {
      const bh = items.length * 20 + 12;
      if (R.dark) R.rect(cx + 12, gy, E.taskPane - 24, bh, '#2a3550');
      else await R.themed('ExplorerBar', special ? 9 : 5, 0, cx + 12, gy, E.taskPane - 24, bh);
      let iy = gy + 8;
      for (const [t, icon] of items) {
        await ic(R, icon, 16, cx + 22, iy);
        text(R, t, cx + 44, iy + 8, {color: p.link});
        iy += 20;
      }
      gy += bh + 12;
    } else gy += 12;
  }
  // Content: Tiles view.
  const vx = cx + E.taskPane, vw = cw - E.taskPane;
  R.rect(vx, cy, vw, ch, p.window);
  const tiles = o.tiles || [];
  let ix = vx + 16, iy2 = cy + 14;
  for (const [i, [name, type, icon]] of tiles.entries()) {
    if (o.selected === i) { R.rect(ix + 52, iy2 + 10, 120, 30, p.menuSel); }
    await ic(R, icon, 48, ix, iy2);
    text(R, name, ix + 56, iy2 + 18, {color: o.selected === i ? '#fff' : p.text});
    text(R, type, ix + 56, iy2 + 32, {color: o.selected === i ? '#dbe6ff' : p.subtext});
    ix += 230;
    if (ix + 220 > vx + vw) { ix = vx + 16; iy2 += 64; }
  }
}

export async function contextMenu(R, x, y, items, o = {}) {
  const p = P(R), item = 20, sep = 9, w = 190;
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
    if (it.icon) await ic(R, it.icon, 16, x + 3, iy + 2);
    text(R, it.text, x + 22, iy + item / 2, {color: hot ? '#fff' : it.disabled || it.header ? p.subtext : p.text, font: it.bold || it.header ? 'bold 11px Tahoma' : M.fonts.ui});
    if (it.sub) text(R, '▸', x + w - 14, iy + item / 2, {color: hot ? '#fff' : p.text});
    iy += item;
  }
}

// ---------- scenes ----------
export const docs = [['My Music', 'File Folder', 225], ['My Pictures', 'File Folder', 226], ['My Videos', 'File Folder', 4],
  ['report.doc', 'Microsoft Word Document', 1], ['notes.txt', 'Text Document', 152], ['budget.xls', 'Microsoft Excel Worksheet', 151]];
export const fileMenu = [{text: 'Open', bold: true}, {text: 'Edit'}, {text: 'New'}, {text: 'Print'}, null, {text: 'Open With', sub: true}, null,
  {text: 'Send To', sub: true}, null, {text: 'Cut'}, {text: 'Copy'}, null, {text: 'Create Shortcut'}, {text: 'Delete'}, {text: 'Rename'}, null, {text: 'Properties'}];
export const desktopMenu = [{text: 'Arrange Icons By', sub: true}, {text: 'Refresh'}, null, {text: 'Paste', disabled: true}, {text: 'Paste Shortcut', disabled: true},
  {text: 'Undo Delete'}, null, {text: 'New', sub: true}, null, {text: 'Properties'}];

export const schemes = [
  {id: 'blue', label: 'синяя (Luna)', theme: `${BASE}/luna-blue`},
  {id: 'olive', label: 'оливковая', theme: `${BASE}/luna-olive`},
  {id: 'silver', label: 'серебристая', theme: `${BASE}/luna-silver`},
];

export const scenes = [
    {id: 'desktop', title: 'Рабочий стол',
      notes: '<b>Рабочий стол XP.</b> Обои Bliss, только «Корзина» в правом нижнем углу (как в SP2). Панель задач 30 px, кнопка «start» — шрифт Franklin Gothic Medium 14pt курсив (из темы).',
      async draw(R) { await desktop(R); await taskbar(R); }},
    {id: 'start', title: 'Меню «Пуск»',
      notes: '<b>Меню «Пуск» XP.</b> Синяя шапка с пользователем, белый список программ слева, голубые «места» справа, полоса «Log Off / Turn Off Computer» внизу. Все фоны — части темы StartPanel.',
      async draw(R) { await desktop(R); await taskbar(R, {start: 2}); await startMenu(R, {hotPlace: 0}); }},
    {id: 'explorer', title: 'Проводник',
      notes: '<b>Проводник XP.</b> Синий заголовок с кнопками 21×21 (смещения −25/−49/−73 из темы), строка меню, панель инструментов, адрес, слева панель задач с группами, справа вид «Плитка».',
      async draw(R) {
        await desktop(R);
        await explorer(R, 90, 40, 840, 600, {tiles: docs, selected: 3});
        await taskbar(R, {tasks: [{title: 'My Documents', icon: 235, active: true}]});
      }},
    {id: 'explorer-menu', title: 'Меню файла',
      notes: 'Контекстное меню файла в Проводнике XP: плоское белое меню с синей подсветкой (FlatMenus = true в теме).',
      async draw(R) {
        await desktop(R);
        await explorer(R, 90, 40, 840, 600, {tiles: docs, selected: 3});
        await taskbar(R, {tasks: [{title: 'My Documents', icon: 235, active: true}]});
        await contextMenu(R, 460, 180, fileMenu, {hot: 9});
      }},
    {id: 'desktop-menu', title: 'Меню рабочего стола',
      notes: 'Контекстное меню рабочего стола XP.',
      async draw(R) { await desktop(R); await taskbar(R); await contextMenu(R, 420, 260, desktopMenu, {hot: 0}); }},
    {id: 'two-windows', title: 'Активное и неактивное окно',
      notes: 'Неактивное окно: светлый заголовок (второй кадр FRAMECAPTION), текст #d8e4f8 без тени; у активного — наведение на «закрыть».',
      async draw(R) {
        await desktop(R);
        await explorer(R, 40, 30, 700, 480, {title: 'My Computer', icon: 16, tiles: [['Local Disk (C:)', 'Local Disk', 8], ['CD Drive (D:)', 'CD Drive', 11]], active: false});
        await explorer(R, 260, 200, 700, 480, {tiles: docs, hot: 18});
        await taskbar(R, {tasks: [{title: 'My Computer', icon: 16}, {title: 'My Documents', icon: 235, active: true}]});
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
