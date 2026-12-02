// Helpers shared by the Plasma design sets.

// Split text into lines that fit `width` with the given canvas font.
export function wrap(ctx, text, font, width) {
  ctx.save(); ctx.font = font;
  const out = [];
  for (const para of String(text).split('\n')) {
    let line = '';
    for (const word of para.split(' ')) {
      const test = line ? line + ' ' + word : word;
      if (ctx.measureText(test).width > width && line) { out.push(line); line = word; }
      else line = test;
    }
    out.push(line);
  }
  ctx.restore();
  return out;
}

const cache = {}, RUN = Date.now();
export function image(src) {
  return cache[src] ??= new Promise(res => { const i = new Image(); i.onload = () => res(i); i.onerror = () => res(null); i.src = `${src}?r=${RUN}`; });
}

// Cover-fit an image into a rectangle (clipped).
export async function cover(ctx, src, x, y, w, h) {
  const im = await image(src);
  ctx.save(); ctx.beginPath(); ctx.rect(x, y, w, h); ctx.clip();
  if (im) {
    const s = Math.max(w / im.width, h / im.height);
    ctx.drawImage(im, x + (w - im.width * s) / 2, y + (h - im.height * s) / 2, im.width * s, im.height * s);
  } else {
    ctx.fillStyle = '#555'; ctx.fillRect(x, y, w, h);
  }
  ctx.restore();
}

// Theme preview: left half light, right half dark, each with a tiny window
// so the difference between the light and the dark surfaces is visible.
export async function splitPreview(ctx, x, y, w, h, style) {
  const half = Math.round(w / 2);
  if (style.light) await cover(ctx, style.light, x, y, w, h);
  else { const g = ctx.createLinearGradient(x, y, x + w, y + h); g.addColorStop(0, style.colors?.[0] || '#3a7bd5'); g.addColorStop(1, style.colors?.[1] || '#00d2ff'); ctx.fillStyle = g; ctx.fillRect(x, y, w, h); }
  ctx.save(); ctx.beginPath(); ctx.rect(x + half, y, w - half, h); ctx.clip();
  if (style.dark) await cover(ctx, style.dark, x, y, w, h);
  else { ctx.fillStyle = 'rgba(0,0,0,0.55)'; ctx.fillRect(x, y, w, h); }
  ctx.restore();
  // Mini windows: chrome bar in the style colour, light or dark body.
  const win = (wx, dark) => {
    ctx.fillStyle = style.chrome || '#2f6fd6'; ctx.fillRect(wx, y + h * 0.28, w * 0.34, 7);
    ctx.fillStyle = dark ? '#202226' : '#ffffff'; ctx.fillRect(wx, y + h * 0.28 + 7, w * 0.34, h * 0.36);
    ctx.fillStyle = dark ? '#5a5f68' : '#c8ccd2';
    for (let i = 0; i < 3; i++) ctx.fillRect(wx + 5, y + h * 0.28 + 13 + i * 7, w * 0.34 - 10 - i * 8, 3);
  };
  win(x + w * 0.09, false); win(x + half + w * 0.07, true);
  ctx.fillStyle = 'rgba(255,255,255,0.85)'; ctx.fillRect(x + half, y, 1, h);
  if (style.soon) {
    ctx.fillStyle = 'rgba(0,0,0,0.35)'; ctx.fillRect(x, y, w, h);
    ctx.fillStyle = 'rgba(0,0,0,0.6)'; ctx.fillRect(x, y + h - 22, w, 22);
    ctx.fillStyle = '#fff'; ctx.font = '600 12px "Segoe UI", sans-serif'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillText('скоро', x + w / 2, y + h - 11); ctx.textAlign = 'left';
  }
}

// The styles our shell offers, with light and dark wallpapers for previews.
export const STYLES = [
  {id: 'xp', name: 'Windows XP', light: 'xp/bliss-thumb.jpg', dark: 'xp/bliss-dark-thumb.jpg', chrome: '#245edc'},
  {id: 'win7', name: 'Windows 7', light: 'win7/assets/wp_0.jpg', dark: 'win7/assets/wp_dark.jpg', chrome: '#6aa8e8'},
  {id: 'win10', name: 'Windows 10', light: 'win10/assets/thumb_wallpaper.jpg', dark: 'win10/assets/thumb_wallpaper.jpg', chrome: '#0078d7'},
  {id: 'win11', name: 'Windows 11', light: 'win11/assets/thumb_wallpaper.jpg', dark: 'win11/assets/thumb_wallpaper-dark.jpg', chrome: '#0067c0'},
];

// Sample notifications used by every style: one per kind Plasma supports.
export const NOTIFICATIONS = {
  message: {app: 'Telegram', title: 'Anna', body: 'Встречаемся в 7 у метро?', time: 'now', reply: true},
  actions: {app: 'Discover', title: 'Доступны обновления', body: 'Готово к установке 12 обновлений. Нужна перезагрузка.', time: '2 min', actions: ['Перезапустить', 'Позже']},
  progress: {app: 'Dolphin', title: 'Копирование файлов', body: 'report.docx → Documents', time: '', progress: 64, detail: '12 МБ из 18 МБ · 8 с осталось'},
  critical: {app: 'Power', title: 'Низкий заряд батареи', body: 'Осталось 5%. Подключите зарядное устройство.', time: 'now', critical: true},
  image: {app: 'Spectacle', title: 'Снимок экрана сохранён', body: 'Pictures/Screenshots/2026-11-28.png', time: '5 min', image: true},
};

// ---------- Plasma stand ----------
// Every style draws the same screens at the same resolution, so switching the
// system in the stand restyles the very same screen.
export const PLASMA_SCREEN = [1366, 768];
export const PLASMA_SCENES = [
  {id: 'desktop', title: 'Рабочий стол'},
  {id: 'start-hover', title: 'Наведение на «Пуск»'},
  {id: 'start', title: 'Меню «Пуск»'},
  {id: 'desktop-menu', title: 'Меню рабочего стола'},
  {id: 'panel-menu', title: 'Настройки панели задач'},
  {id: 'taskbar-settings', title: 'Окно настроек панели'},
  {id: 'explorer', title: 'Файлы'},
  {id: 'explorer-hover', title: 'Файлы: наведение'},
  {id: 'explorer-menu', title: 'Меню файла'},
  {id: 'two-windows', title: 'Активное и неактивное окно'},
  {id: 'thumbnail', title: 'Миниатюра окна'},
  {id: 'jumplist', title: 'Список переходов'},
  {id: 'clock', title: 'Часы и календарь'},
  {id: 'dialog', title: 'Диалог удаления'},
  {id: 'settings', title: 'Настройки'},
  {id: 'style-picker', title: 'Выбор стиля'},
  {id: 'notifications', title: 'Уведомления'},
  {id: 'notification-image', title: 'Уведомление с картинкой'},
  {id: 'notification-history', title: 'История уведомлений'},
  {id: 'osd', title: 'Индикатор громкости'},
  {id: 'apps', title: 'Приложения'},
];

// Build the scene list of a Plasma set from {id: draw} and {id: notes}.
export function plasmaScenes(draws, notes = {}) {
  return PLASMA_SCENES.map(s => ({
    ...s,
    notes: notes[s.id] || '',
    draw: draws[s.id] || (async R => {
      R.rect(0, 0, R.W, R.H, '#333');
      R.text(`Экран «${s.title}» для этого стиля ещё не нарисован`, R.W / 2, R.H / 2, {align: 'center', color: '#fff', size: 18});
    }),
  }));
}
