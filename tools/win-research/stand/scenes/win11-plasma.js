// Windows 11 style for our Plasma shell — design document as code.
// Builds on win11.js; adds the style picker as a Settings page.

import * as T from './win11.js';
import {splitPreview, STYLES, PLASMA_SCREEN, plasmaScenes} from './common.js';

const {BASE, P, ACCENT, glyph, t} = T;

async function stylePicker(R, x, y, w, h) {
  const p = P(R);
  const [px, py, pw] = await T.settingsShell(R, x, y, w, h, 'Personalization');
  t(R, 'Personalization  ›  Windows style', px, py + 30, {size: 24, weight: 600});
  const cw = 170, ch = 106;
  for (const [k, s] of STYLES.entries()) {
    const sx = px + k * (cw + 14), sy = py + 66;
    R.ctx.save(); R.ctx.beginPath(); R.ctx.roundRect(sx, sy, cw, ch, 6); R.ctx.clip();
    await splitPreview(R.ctx, sx, sy, cw, ch, s); R.ctx.restore();
    const sel = s.id === 'win11';
    R.ctx.beginPath(); R.ctx.roundRect(sx - (sel ? 3 : 0), sy - (sel ? 3 : 0), cw + (sel ? 6 : 0), ch + (sel ? 6 : 0), sel ? 8 : 6);
    R.ctx.strokeStyle = sel ? ACCENT : p.line; R.ctx.lineWidth = sel ? 2 : 1; R.ctx.stroke();
    t(R, s.name, sx, sy + ch + 18, {size: 13, color: s.soon ? p.sub : p.text});
  }
  // Mode as a Windows 11 settings card with a drop-down.
  const cy = py + 222;
  const card = (yy, g, title, sub) => {
    R.ctx.beginPath(); R.ctx.roundRect(px, yy, pw - 24, 66, 6); R.ctx.fillStyle = p.card; R.ctx.fill(); R.ctx.strokeStyle = p.line; R.ctx.lineWidth = 1; R.ctx.stroke();
    glyph(R, g, px + 28, yy + 33, 18, p.text); t(R, title, px + 60, yy + 24, {size: 14}); t(R, sub, px + 60, yy + 44, {size: 12, color: p.sub});
  };
  card(cy, 0xE790, 'Choose your mode', 'Change the colors that appear in Windows and your apps');
  R.ctx.beginPath(); R.ctx.roundRect(px + pw - 200, cy + 17, 160, 32, 4); R.ctx.fillStyle = p.field; R.ctx.fill(); R.ctx.strokeStyle = p.fieldLine; R.ctx.stroke();
  t(R, R.dark ? 'Dark' : 'Light', px + pw - 188, cy + 33, {size: 13}); glyph(R, 0xE70D, px + pw - 54, cy + 33, 10, p.text);
  card(cy + 74, 0xE793, 'Automatic dark mode', 'Switch to dark after sunset');
  R.ctx.beginPath(); R.ctx.roundRect(px + pw - 84, cy + 74 + 23, 40, 20, 10); R.ctx.strokeStyle = p.sub; R.ctx.lineWidth = 1; R.ctx.stroke();
  R.ctx.beginPath(); R.ctx.arc(px + pw - 74, cy + 74 + 33, 5, 0, Math.PI * 2); R.ctx.fillStyle = p.sub; R.ctx.fill();
  t(R, 'Accent color', px, cy + 178, {size: 14, weight: 600});
  ['#ffb900', '#f7630c', '#e81123', '#ea005e', '#c239b3', '#8764b8', '#0078d4', '#0099bc', '#00b7c3', '#00b294', '#10893e', '#7a7574', '#567c73', '#486860'].forEach((col, k) => {
    const ax = px + k * 44, ay = cy + 196;
    R.ctx.beginPath(); R.ctx.roundRect(ax, ay, 38, 38, 4); R.ctx.fillStyle = col; R.ctx.fill();
    if (col === ACCENT) { R.ctx.strokeStyle = p.text; R.ctx.lineWidth = 2; R.ctx.stroke(); glyph(R, 0xE73E, ax + 28, ay + 10, 9, '#fff'); }
  });
}

const draws = {
  ...T.draws,
  'style-picker': async R => {
    await T.desktop(R);
    await stylePicker(R, 110, 30, 1146, 660);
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
  scenes: plasmaScenes(draws, {...T.notes, 'style-picker': '<b>Выбор стиля</b> как страница «Параметров» Windows 11: превью пополам, режим в карточке с выпадающим списком, цвета акцента Windows 11.', dialog: 'Диалог удаления; в нашей версии он следует тёмной теме.'}),
};
