// Windows 10 style for our Plasma shell — design document as code.
//
// Builds on win10.js. Windows 10 already had light and dark modes; for the
// Plasma shell the two modes switch everything at once (system and apps),
// and dialogs follow the dark mode too.

import * as T from './win10.js';
import {splitPreview, STYLES, PLASMA_SCREEN, plasmaScenes} from './common.js';

const {BASE, A, ACCENT, glyph} = T;

// Style picker as a Settings page: Personalization > Windows style.
async function stylePicker(R, x, y, w, h) {
  const a = A(R);
  const [cx, cy, cw, ch] = await T.windowFrame(R, x, y, w, h, {title: 'Settings'});
  const dark = R.dark;
  R.rect(cx, cy, cw, ch, dark ? '#000000' : '#ffffff');
  // Left navigation of the Settings app.
  R.rect(cx, cy, 260, ch, dark ? '#1f1f1f' : '#f2f2f2');
  glyph(R, 0xE80F, cx + 24, cy + 30, 14, a.text, 'left'); R.text('Home', cx + 52, cy + 30, {color: a.text, size: 13});
  R.text('Personalization', cx + 20, cy + 70, {color: a.text, size: 13, weight: 600});
  const nav = [[0xEB9F, 'Background'], [0xE790, 'Colors'], [0xEE3F, 'Lock screen'], [0xE771, 'Windows style'], [0xE8D2, 'Fonts'], [0xECA5, 'Start'], [0xE90E, 'Taskbar']];
  nav.forEach(([g, t], k) => {
    const ny = cy + 102 + k * 40;
    if (t === 'Windows style') { R.rect(cx, ny - 16, 260, 36, dark ? '#333' : '#e0e0e0'); R.rect(cx, ny - 10, 4, 24, ACCENT); }
    glyph(R, g, cx + 24, ny + 2, 14, a.text, 'left'); R.text(t, cx + 52, ny + 2, {color: a.text, size: 13});
  });
  const px = cx + 300;
  R.text('Windows style', px, cy + 44, {color: a.text, size: 28, weight: 300});
  R.text('Each style changes the taskbar, Start, windows and sounds. Every style has a light and a dark version.', px, cy + 84, {color: a.text, size: 13, width: cw - 340});
  const cardW = 176, cardH = 110;
  for (const [k, s] of STYLES.entries()) {
    const sx = px + k * (cardW + 16), sy = cy + 110;
    await splitPreview(R.ctx, sx, sy, cardW, cardH, s);
    R.rect(sx, sy, cardW, cardH, null, s.id === 'win10' ? ACCENT : (dark ? '#444' : '#ccc'));
    if (s.id === 'win10') R.rect(sx - 2, sy - 2, cardW + 4, cardH + 4, null, ACCENT);
    R.text(s.name, sx, sy + cardH + 18, {color: s.soon ? a.sub : a.text, size: 13});
  }
  R.text('Choose your mode', px, cy + 290, {color: a.text, size: 15, weight: 600});
  [['Light', !dark], ['Dark', dark], ['Automatic (dark after sunset)', false]].forEach(([t, on], k) => {
    const ry = cy + 322 + k * 30;
    R.ctx.beginPath(); R.ctx.arc(px + 10, ry, 9, 0, Math.PI * 2); R.ctx.strokeStyle = on ? ACCENT : a.sub; R.ctx.lineWidth = 2; R.ctx.stroke();
    if (on) { R.ctx.beginPath(); R.ctx.arc(px + 10, ry, 4, 0, Math.PI * 2); R.ctx.fillStyle = a.text; R.ctx.fill(); }
    R.text(t, px + 28, ry, {color: a.text, size: 13});
  });
  R.text('Accent color', px, cy + 430, {color: a.text, size: 15, weight: 600});
  const accents = ['#ffb900', '#e74856', '#0078d7', '#0099bc', '#7a7574', '#767676', '#ff8c00', '#e81123', '#0063b1', '#2d7d9a', '#5d5a58', '#4c4a48', '#f7630c', '#ea005e', '#8e8cd8', '#00b7c3', '#68768a', '#69797e', '#ca5010', '#c30052', '#6b69d6', '#038387', '#515c6b', '#4a5459', '#00cc6a', '#107c10', '#744da9', '#00b294'];
  accents.forEach((col, k) => {
    const ax = px + (k % 14) * 46, ay = cy + 452 + Math.floor(k / 14) * 46;
    R.rect(ax, ay, 40, 40, col);
    if (col === ACCENT) { R.rect(ax, ay, 40, 40, null, a.text); glyph(R, 0xE73E, ax + 30, ay + 10, 10, '#fff'); }
  });
}

const draws = {
  ...T.draws,
  'style-picker': async R => {
    await T.desktop(R);
    await stylePicker(R, 120, 30, 1130, 660);
    await T.taskbar(R, {apps: [{icon: 1023}, {glyph: 0xE713, running: true, active: true}]});
  },
};

export default {
  base: BASE,
  iconDir: `${BASE}/assets/imageres`,
  screen: PLASMA_SCREEN,
  variants: [
    {id: 'light', label: 'светлая', theme: `${BASE}/aero`},
    {id: 'dark', label: 'тёмная', theme: `${BASE}/aero`, dark: true},
  ],
  scenes: plasmaScenes(draws, {...T.notes, 'style-picker': '<b>Выбор стиля</b> как страница «Параметров» Windows 10: превью пополам, выбор режима и цвета акцента (палитра Windows 10).', dialog: 'Диалог удаления. В нашей версии он следует тёмной теме (в оригинале оставался светлым).'}),
};
