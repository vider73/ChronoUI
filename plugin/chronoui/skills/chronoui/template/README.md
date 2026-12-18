# __NAME__

A ChronoUI window app in C++20: the same source builds on Windows (Direct2D) and on
Linux (SDL2 + Cairo + Pango, through ChronoUI's platform headers).
Started from the template of the chronoui plug-in for Claude Code.

## Needs

- The ChronoUI package, installed once per machine by the plug-in (`chronoui sdk`), or
  anywhere else with `CHRONOUI_PREFIX` pointing at it.
- Windows: Visual Studio 2022 with C++, or GCC from MinGW-w64 + Ninja; CMake 3.25 or newer.
- Linux: `cmake ninja-build g++ pkg-config libsdl2-dev libcairo2-dev libpango1.0-dev libstb-dev fonts-noto-core`.

## Build, test, run

```powershell
cmake --workflow --preset windows-release           # Visual Studio 2022
.\build\windows\bin\Release\__NAME__.exe            # --dark for the dark theme
cmake --workflow --preset windows-gcc               # or GCC
.\build\windows-gcc\bin\__NAME__.exe
```

```bash
cmake --workflow --preset linux-release
./build/linux-release/bin/__NAME__
CHRONOUI_SHOT=shot.png SDL_VIDEODRIVER=offscreen ./build/linux-release/bin/__NAME__   # PNG of the first frame, no screen
```

## Layout

| Path | What |
|---|---|
| `src/core.hpp/.cpp` | the logic, no UI: the part the tests call |
| `src/main.cpp` | the window: widgets in `wWinMain`, positions in `layout()` |
| `tests/` | CTest tests on `check.hpp` |
| `CMakePresets.json` | `windows-release/debug`, `windows-gcc`, `linux-release/debug`, `linux-clang` |

`chronoui_add_app()` (from the ChronoUI package) makes the executable: GUI subsystem
and Common-Controls manifest on Windows, `main()` and the icon fonts on Linux.
Colours come from the theme (`vtheme`, `vctl::`), never literal greys.
ChronoUI itself: https://github.com/vider73/ChronoUI
