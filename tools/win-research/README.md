# Инструменты изучения интерфейса Windows

Читают данные интерфейса из файлов Windows и показывают их на локальном
стенде. Код здесь свой; данные Microsoft, которые он извлекает, попадают
только в `research/` (в `.gitignore`) и в репозиторий не коммитятся.

- `peres.py` — чтение ресурсов из PE-файлов (DLL, EXE, MSSTYLES).
- `msstyles.py` — разбор темы `.msstyles`: свойства всех элементов
  (цвета, отступы, шрифты, длительности переходов) и картинки.
- `uifile.py` — разбор разметки DirectUI (UIFILE) с подстановкой цветов,
  шрифтов и фонов из темы, текстов и картинок из библиотек.
- `match.py` — находит, какая из извлечённых картинок нарисована в данном
  месте реального скриншота (перебирает иконки, ячейки полос и кадры).
  Так выбираются иконки и уточняются координаты, а не на глаз.
- `bitmapfont.py` — заранее рендерит шрифт так, как его рисует GDI в XP
  (монохромный Tahoma 8pt с полным TrueType-хинтингом, интерпретатор
  FreeType v35, целые ширины букв), в атлас глифов для стенда.
- `stand/index.html` — стенд: рисует элементы темы во всех состояниях,
  показывает схему раскладки и дерево разметки.
- `stand/vm.html` — экран тестовой ВМ. «Вживую»: кадры раз в секунду от
  `tools/vm/live.sh ИМЯ` (он же отключает в госте гашение экрана и
  автоблокировку). «Сцены»: снимки от `tools/vm/scenes.py ИМЯ`, который
  применяет в ВМ каждый стиль и разыгрывает сцены стенда мышью через QMP;
  снимок стоит рядом со сценой стенда или поверх неё. Всё ложится в
  `research/vm/`. ВМ запускается в размере сцен стенда, 1366×768.
- `stand.sh` — копирует стенд в `research/` и составляет список данных.

Названия кодов свойств и частей берутся из открытых заголовков Wine
(`vssym32.h`, `vsstyle.h`), которые скачиваются в `.vssym32.h.cache` и
`.vsstyle.h.cache`.

## Пример для Windows 7

```sh
W=~/VMs/win7-files/4/Windows    # файлы, извлечённые из install.wim
A=$W/Resources/Themes/Aero
H=tools/win-research/.vssym32.h.cache,tools/win-research/.vsstyle.h.cache
python3 tools/win-research/msstyles.py $A/aero.msstyles $H research/win7/aero $A/en-US/aero.msstyles.mui
python3 tools/win-research/uifile.py research/win7/explorer research/win7/aero/properties.json \
  "$A/Shell/NormalColor/shellstyle.dll:$A/Shell/NormalColor/en-US/shellstyle.dll.mui" \
  "$W/System32/ExplorerFrame.dll:$W/System32/en-US/explorerframe.dll.mui" \
  "$W/System32/shell32.dll:$W/System32/en-US/shell32.dll.mui"
tools/win-research/stand.sh
python3 -m http.server 8765 --bind 127.0.0.1 --directory research
```

## Сцены: два стенда

`stand/scenes.html` рисует целые экраны. Вверху выбирается стенд:

- **ванильный** (`scenes/win7.js`, `scenes/xp.js`) — Windows как она была,
  только оригинальные варианты (Aero; Luna синяя/оливковая/серебристая);
- **Plasma** (`scenes/win7-plasma.js`, `scenes/xp-plasma.js`) — наш дизайн
  для оболочки: светлая и тёмная тема, выбор стиля, уведомления, приложения.

У стенда Plasma у всех систем одинаковый список экранов и одно разрешение
(`PLASMA_SCENES`, `PLASMA_SCREEN` в `scenes/common.js`). При смене системы
остаются текущий экран и светлая/тёмная тема. Новый стиль (Windows 10, 11)
добавляется файлом `scenes/<имя>-plasma.js`, который рисует те же экраны.

Тёмные обои лежат в `research/` (как и всё с символикой Windows), шрифты
Windows подключаются стенду из `~/.local/share/fonts/windows7`.
