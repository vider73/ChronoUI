---
name: chronoui
description: Build native desktop apps, small tools and desktop widgets in C++ with ChronoUI, on Windows (Win32 + Direct2D, Visual Studio or GCC) and Linux (SDL2 + Cairo), from one .cpp with ~70 WinUI-style widgets, light and dark themes. Start a new app, add or change screens and widgets, build and test it, and look at a screenshot of its window to check the result. Use for "native app", "desktop app", "window app", "desktop widget", "tray tool", "C++ GUI", "ChronoUI", "app nativa", "app de escritorio", "ventana", "herramienta con ventana". Not for web pages, mobile apps or home-screen widgets.
---

# Native apps with ChronoUI

ChronoUI is a C++ widget framework made for a model to drive: headers only, one `VirtualWindow`
per window, widgets are objects with chainable setters (`Text()`, `Set()`), events (`OnClick`,
`OnChange`) and one `SetBounds(rect)` each, and the whole screen is placed by one `layout()`
function. The same source builds on Windows and Linux.

Everything this skill needs is next to this file (its base directory is given when it loads):

| Path | What |
|---|---|
| `scripts/chronoui.ps1` (Windows) / `scripts/chronoui.sh` (Linux) | `doctor`, `sdk`, `new`, `build`, `shot` |
| `reference/API.md` | **the whole API in one file**: the app skeleton, the widget contract, every class |
| `reference/EXAMPLES.md` + `examples/*.cpp` | fourteen complete apps, what each teaches |
| `reference/WIDGETS.md` | every widget: what it is for, which header |
| `reference/CONVENTIONS.md` | the rules and traps (theme, UI thread, repaint, Windows macros) |
| `reference/LINUX.md` | how the Linux port works and its limits |
| `template/` | what `new` copies: CMake project, presets, `src/core.*` + `src/main.cpp`, tests |
| `sdk/` | the ChronoUI tree that `sdk` installs as a CMake package (never edit it) |

Run the scripts like this (`<skill>` = this skill's base directory):

- Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File "<skill>/scripts/chronoui.ps1" <command> ...`
- Linux: `bash "<skill>/scripts/chronoui.sh" <command> ...`

Every command ends with one line, `CHRONOUI <COMMAND> OK: ...` or `CHRONOUI <COMMAND> FAILED: <why>`.

## The loop

1. **`doctor`** once per machine. It says which toolchain is there (Visual Studio 2022, GCC +
   Ninja, CMake) and whether the ChronoUI package is installed. If something is missing it prints
   the install command: **show it to the user and ask before installing anything** (on Windows
   `scoop install mingw-winlibs ninja cmake` needs no admin rights; on Linux it is an `apt install`
   that needs sudo, which the user types).
2. **`new <Name> <Folder>`**: `<Name>` is a letter then letters, digits or `_` (it becomes the exe
   name); `<Folder>` is the project's own folder, new or empty. Ask the user where it goes if they
   have not said. It also installs the ChronoUI package the first time.
3. **Write the app.** Read `reference/API.md` first (about 10k tokens, all of it is useful).
   Then pick the example closest to the request and keep its structure:

   | Want | Start from |
   |---|---|
   | a form, settings, controls with a preview | `Controls.cpp`, `Form.cpp`, `Settings.cpp` |
   | a list or table with a detail pane | `Table.cpp`, `Mail.cpp` |
   | a dashboard, gauges, live numbers | `Dashboard.cpp` |
   | drag and drop, cards | `Kanban.cpp` |
   | pictures, a grid of images | `Gallery.cpp`, `Photos.cpp` |
   | animation, a game-like toy | `Bounce.cpp` |
   | an app shell: navigation, tabs, menus, dialogs | `Settings.cpp`, `Mail.cpp`, `Booking.cpp` |
   | see every widget | `Catalog.cpp` (one page per family) |

   Keep the logic in `src/core.cpp` (no UI, with tests in `tests/`) and the window in
   `src/main.cpp`: widgets created in `wWinMain`, every rectangle decided in `layout()`.
4. **`build [<Folder>]`**: configure, build and run the tests; it picks Visual Studio when present,
   else GCC (`-Toolchain gcc` or `-Preset windows-gcc` to choose). It prints the warnings and the
   program path. Fix every warning: the projects build with `/W4` and `-Wall -Wextra`.
5. **`shot <program> <png>`** and **Read the PNG**. Look at it the way a user would: clipped text,
   overlaps, wrong spacing, empty areas, unreadable contrast, both themes (`--dark` on the
   template's command line). Fix `layout()` and shoot again until it looks right.
   On Windows `-StepsJson` drives the window before the shot, e.g.
   `-StepsJson '[{"type":"Ada"},{"keys":"{ENTER}"},{"wait":1},{"shot":"after.png"},{"keys":"{TAB 2}~"}]'`.
   Typed text and keys (`{ENTER}`, `{TAB}`, `{BS}`, `{ESC}`, arrows, `{F5}`, `~` = Enter,
   `{TAB 2}` = twice) are posted to the app's own window: they cannot reach any other program,
   so they are safe while the user works. Prefer them. `{"click":[x,y]}` (client-area pixels),
   drags and Ctrl/Shift/Alt combos (`^a`) move the user's real mouse and keyboard: use them only
   when keys cannot reach the state; they are refused when another window is in front.
6. Tell the user what was built, where the program is, and show the screenshot.

Done means: the build is green with 0 warnings, the tests pass, and you have looked at a screenshot
of the final state.

## Rules that keep apps right

- **One `layout()`** places everything with `SetBounds(vd::Rect(x, y, w, h))`; call it from
  `win.OnResize(...)`, at start, and whenever a container reports through `OnLayout`. There is no
  parent-child tree: containers hand out rects (`ContentRect()`, `PaneRect()`...).
- **Colours come from the theme**, read at draw time: `vctl::Ink()`, `Muted()`, `Surface()`,
  `Border()`, `Outline()`, `Subtle()`, `Track()`, `Blue()`, `Hover(a)`. Never a literal grey or
  white; `vtheme::SetDark(on)` + `win.SetBackground(vtheme::Current().window)` + a repaint
  switches the theme.
- **Repaint** with `InvalidateRect(win.GetHWND(), NULL, FALSE)` after changing something from a
  callback. A custom widget returns `Handled` from `OnMouseMove` only when something visual changed.
- **Flyouts are chrome**: menus, drop-downs, date pickers, dialogs (`VFlyout` family) are added
  with `win.AddChrome<T>()` after the content, get `Attach(&win)` once and `Cover(W, H)` in
  `layout()`. Overlays (`VSnow`, `VBusy`...) are added after what they cover.
- **UI thread only.** A worker thread posts `WM_APP + n`; the window's `OnMessage` hook handles it.
- **Windows macros**: write `(std::min)(a, b)` and `(std::max)(...)`; `windows.h` defines `min` and
  `max`.
- **Assets** (images, data) resolve next to the executable through `AppPaths.hpp`, never relative
  to the working directory.
- A new widget: copy the closest class from its family's header (see `reference/WIDGETS.md`) into
  the app, keep the same shape (`OnDraw`, maybe `OnUpdate(dt)`, chainable setters, `OnChange`).
  Do not edit the installed ChronoUI headers.
- English for UI strings, code and comments unless the user asks otherwise. Sources are UTF-8.

## Things that go wrong

| Symptom | Cause, fix |
|---|---|
| `LNK1104 cannot open ...exe` / `Permission denied` on the exe | the app is still running: close it, build again |
| `ChronoUI package not found` | run `sdk` (or set `CHRONOUI_PREFIX` to an installed package) |
| `'GetDpiForWindow' was not declared` with GCC | the package predates GCC support: `sdk -Force` |
| `.rsrc merge failure: multiple non-default manifests` | a second manifest added by hand: let `chronoui_add_app` do it |
| the shot is blank or old pixels (Windows) | the session is locked or the window is minimised: Direct2D skips the draw |
| a click step is refused | another window was in front of the app (the user is working): reach the state with keys, or tell the user; never work around the guard |
| `unknown step` | a step name is misspelled: `type`, `keys`, `wait`, `click`, `drag`, `release`, `shot`, `close` |
| Linux: `Missing libraries` | the user installs them: `sudo apt install ...` as printed by `doctor` |
| an icon is a box on Linux | the glyph is not in the port's icon font (`reference/LINUX.md`) |

## Never

- Capture the screen or another program's window. `shot` photographs the app's own window
  (PrintWindow on Windows, its own frame buffer on Linux) and nothing else.
- Install compilers, packages or tools without the user's yes.
- Edit `sdk/` or the installed package to make an app work; fix the app.
