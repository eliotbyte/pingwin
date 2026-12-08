# Notes for AI agents

## Start here

1. What to build is the spec, `docs/experience/spec/README.md` (requirements with ids such as
   `KEY-001`), cut into tasks. We carry over the *experience* of Windows (menus, names, keys,
   feel), not a pixel clone.
2. Queue, cycle of a task, acceptance, report template: `docs/experience/tasks/README.md`.
   Never mark a task `done` yourself.
3. Names of menu items and windows: `docs/experience/tasks/glossary.md`, not KDE's wording.
4. **Read only the notes of the area you touch** (table below). Do not read all of `docs/agents`.

## Notes by area

Search them before debugging: `grep -rn 'word' docs/agents/`.

| You touch | Read in `docs/agents/` |
|---|---|
| a VM that misbehaves, building, scenes and shots | `stand.md` |
| speed numbers, frames of an animation | `measuring.md` |
| Start button, Start menus, their right click menus | `start-menu.md` |
| Start menu settings, layouts, places | `start-menu-settings.md` |
| panel, tray, taskbar search, Task View | `taskbar.md` |
| task button menus, taskbar and notification icon windows | `taskbar-windows.md` |
| desktop menu, desktop icons, wallpaper | `desktop.md` |
| `styles/*.json`, `pingwin-style`, QStyle, colours, dark modes, wizard | `styles.md` |
| icons, cursors, Aurorae window frames | `assets.md` |
| KWin effects | `window-effects.md` |
| shortcuts, KWin scripts, D-Bus from QML | `keyboard.md` |
| Run, shutdown, updates, polkit, Plasma's own noise | `session.md` |
| any new visible text | `translations.md` |

## The stand

```bash
tools/vm/run.sh neon-6.8 --headless                            # in the background
tools/vm/ssh.sh neon-6.8 'bash /mnt/repo/tools/vm/setup-atp.sh ours'
tools/vm/gallery.sh neon-6.8 --scene panel-menu                # all styles; --style 11/default/light for one
tools/vm/sheet.py neon-6.8 --scene panel-menu                  # previous | current | Windows
```

- Main VM: `neon-6.8` (Plasma 6.8). The host cannot configure the project: build in the VM.
- `VM_GL=0` before `run.sh` when QEMU crashes; KWin effects and animations need GL.
- Over ssh `pingwin-style apply` and GUI tools need the session environment: use `scenes.py`.
- Never `apt upgrade` the VM or restart `plasma-kwin_wayland.service`.
- Locked screen: `tools/vm/ssh.sh neon-6.8 'sudo loginctl unlock-sessions'`.

## The taskbar is fixed

Its look is accepted by the owner: no task changes it. `tools/protected-taskbar.txt` lists the
files, `.githooks/pre-commit` refuses them; if a task seems to need one, say so in the report.
Run `tools/vm/panelcheck.py neon-6.8 --shoot` before review. Only the reviewer runs `--update`.

## Every token is paid for

Each step sends the whole conversation again, so a long output costs on every later step.

- Find with `grep -n`, then read only those lines; never a whole large file or log.
- Send builds and scene runs to a file and print `tail -20` (on failure, the lines with errors).
- Shoot only the styles and scenes the task changes while working; the full set once, at the end.
- Stuck after two different attempts: stop and report. Past about 100 steps: commit, write down
  what is left, and finish.

## Repository

- The project is **Pingwin** (T76): ours are `pingwin*` (commands, `pingwinrc`). Older task files say
  `aeroshell*`. Upstream names stay: `io.gitgud.wackyideas.*`, `org.aeroshell.style`, `aeroshell.*` modules.
- `VISION.md`, `docs/experience/` and `research/` are deliberately gitignored; keep them out of
  commits. Nothing taken from Windows goes into git, only measurements and descriptions.
- A new note goes into its file in `docs/agents/`, **not here**: only a trap the next agent would
  fall into, in at most five lines. Fix a wrong note instead of adding another.
