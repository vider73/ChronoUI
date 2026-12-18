# chronoui — a Claude Code plug-in for native desktop apps

Ask Claude for a desktop app ("a countdown timer with presets and a big readout", "a viewer for
this CSV with a detail pane") and it writes it in C++ with [ChronoUI](https://github.com/vider73/ChronoUI),
builds it, runs its tests, takes a screenshot of the window and fixes the layout from what it
sees. Windows (Visual Studio 2022 or GCC) and Linux (gcc, SDL2 + Cairo).

## Install

```
/plugin marketplace add vider73/ChronoUI
/plugin install chronoui@chronoui
```

Then `/chronoui:new Notes` starts an app, or just describe one: the `chronoui` skill picks it up.
`/chronoui:shot` builds the app in the current folder and shows its window.

## What it needs

- **Windows**: Visual Studio 2022 with "Desktop development with C++", or GCC + Ninja + CMake
  (`scoop install mingw-winlibs ninja cmake`, no admin rights; or
  `winget install BrechtSanders.WinLibs.POSIX.UCRT Ninja-build.Ninja Kitware.CMake`).
- **Linux** (Debian / Ubuntu): `sudo apt install cmake ninja-build g++ pkg-config libsdl2-dev libcairo2-dev libpango1.0-dev libstb-dev fonts-noto-core`.

Claude checks with `doctor` and asks before installing anything. The ChronoUI package is
installed once per machine by the plug-in itself, into `%LOCALAPPDATA%\ChronoUI\sdk` (Windows)
or `~/.local/chronoui` (Linux); set `CHRONOUI_PREFIX` to use another place.

## What is inside

| Path | What |
|---|---|
| `skills/chronoui/SKILL.md` | how Claude works: the loop (doctor, new, write, build, shot, look), the rules, the traps |
| `skills/chronoui/scripts/` | `chronoui.ps1` (Windows) and `chronoui.sh` (Linux): `doctor`, `sdk`, `new`, `build`, `shot` |
| `skills/chronoui/reference/` | the API in one file, the widgets, the examples, the conventions, the Linux port |
| `skills/chronoui/examples/` | the fourteen example apps |
| `skills/chronoui/template/` | the project `new` copies: CMake presets for both systems, logic + window + tests |
| `skills/chronoui/sdk/` | the ChronoUI tree the package is installed from |
| `commands/` | `/chronoui:new`, `/chronoui:shot` |

`reference/`, `examples/`, `sdk/` and `scripts/shoot.ps1` are copied from the ChronoUI tree by
`tools/build_plugin.py`; the rest is written here. MIT, like ChronoUI.
