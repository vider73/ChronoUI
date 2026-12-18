<div align="center">

# ChronoUI

### The UI framework a language model can drive, on Windows and Linux: headers only, no dependencies, good-looking by default.

[![Windows](https://img.shields.io/badge/Windows-10%2B-0078D4?logo=windows&logoColor=white)](#building)
[![Linux](https://img.shields.io/badge/Linux-SDL2%20%C2%B7%20Cairo%20%C2%B7%20Pango-FCC624?logo=linux&logoColor=black)](#linux)
[![C++17](https://img.shields.io/badge/C%2B%2B-17-00599C?logo=cplusplus&logoColor=white)](#building)
[![Direct2D](https://img.shields.io/badge/render-Direct2D%20%2B%20DirectWrite-8A2BE2)](#how-a-screen-is-built)
[![Dependencies](https://img.shields.io/badge/dependencies-none%20on%20Windows-success)](#building)
[![build](https://github.com/vider73/ChronoUI/actions/workflows/build.yml/badge.svg)](https://github.com/vider73/ChronoUI/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/vider73/ChronoUI?label=download)](https://github.com/vider73/ChronoUI/releases/latest)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**Tell your assistant what the app should do, hand it one example as a template, and get a native program back: one `.cpp`, nothing to install and nothing to ship next to the exe. It builds against the Windows SDK alone, and the same `.cpp` builds natively on Linux.**
About seventy widgets in the WinUI 3 vocabulary, light and dark, GPU-accelerated, cold start under a second. No vcpkg, no package manager, no runtime, no bundled browser, no XAML, no DLL.

![VirtualShowcase — the guided tour of the framework](docs/screenshots/virtual-showcase.png)

<sub>`VirtualShowcase`, the example you get in 60 seconds: a painted title bar, a pinned sidebar, streaming text, an animated custom widget, tooltips, drag & drop. One window, one render target, ~400 lines.</sub>

</div>

---

## Why this exists

Ask a model for a Windows desktop app today and you get Electron (150 MB and half a gigabyte of RAM to draw a text box), or a fight with WinUI and XAML, or MFC with its 1992 ergonomics. None of those is something a model does well from a prompt, and none of them looks good without a designer.

ChronoUI is the other option: **plain C++17 on Direct2D + DirectWrite**. A window is one HWND and one render target. A widget is a C++ object with a paint method; a screen is one function that places widgets in rectangles. The framework is fourteen headers you can read in an afternoon, it has **zero external dependencies**, and everything in it builds against the Windows SDK alone.

It was written with models, on purpose, and it is shaped so that a model can pick it up: see [Made for a model to drive](#made-for-a-model-to-drive) and [Credits](#credits).

**Honest scope:** Windows first, Linux too. The framework speaks Win32 and Direct2D; on Linux the same headers build against a compatibility layer that implements the slice of Win32, Direct2D and DirectWrite they use on SDL2, Cairo and Pango ([docs/LINUX.md](docs/LINUX.md)). All fourteen examples run there, at 96 DPI for now. macOS is not supported.

---

## Try it without building

Every release has the fourteen examples ready to run, and the SDK, for both systems: **[Releases → latest](https://github.com/vider73/ChronoUI/releases/latest)**.

| | Windows 10+ (x64) | Linux (x86_64) |
|---|---|---|
| **The examples** | `ChronoUI-<v>-examples-windows-x64.zip`: unzip and run `VirtualShowcase.exe` (the tour) or `Catalog.exe` (every widget). Self-contained exes, no runtime to install. | `ChronoUI-Examples-<v>-x86_64.AppImage`: `chmod +x` it and run it, it carries its libraries. `./ChronoUI-Examples-….AppImage Catalog 5 dark` runs one example with its arguments, `--list` names them. Or the `.tar.gz`, if SDL2, Cairo and Pango are installed. |
| **The SDK** | `ChronoUI-<v>-sdk-windows.zip` | `ChronoUI-<v>-sdk-linux.tar.gz` |

The SDK is the headers and a CMake package; unpack it anywhere and point `CMAKE_PREFIX_PATH` at it ([Using ChronoUI from your own project](#using-chronoui-from-your-own-project)). If the AppImage complains about FUSE, run it with `--appimage-extract-and-run` first.

---

## 60 seconds

```bash
git clone https://github.com/vider73/ChronoUI.git
cd ChronoUI
cmake -S . -B build -A x64
cmake --build build --config Release --target VirtualShowcase
build\Release\VirtualShowcase.exe
```

That is the whole prerequisite list: Visual Studio 2022 with the Desktop C++ workload, and CMake. Nothing to install first, nothing to configure. On Linux it is five packages and the same two CMake lines: [Building → Linux](#linux).

---

## Made for a model to drive

What makes a UI framework usable from a prompt is not magic, it is a handful of properties that most frameworks do not have and this one was built around:

- **An app is one file.** Every example is a single `.cpp` of 200 to 400 lines that includes headers and nothing else. The whole program fits in a context window, so the model reads all of it and writes all of it. No project wizard, no XAML, no resource files, no designer.
- **Every widget has the same shape.** Chainable setters, one `OnChange`, `SetBounds` for where it goes. Once a model has seen `VSlider` it can use `VCalendarView`. There are about seventy of them, named after the WinUI 3 controls they correspond to, so a model that knows Windows already knows the vocabulary.
- **Layout is a function.** No constraint solver, no XAML tree: `layout()` puts rectangles where they go, and containers that move (a split view opening, an expander unfolding) call it back. A model can reason about it because it is arithmetic.
- **A widget is two methods.** `OnDraw` and, if it moves, `OnUpdate(dt)`. `VDraw.hpp` gives the paint code a vocabulary (`vd::Fill`, `vd::Text`, `vd::Arc`, gradients, easing) so a new widget is a description of the picture, not Direct2D plumbing.
- **It looks right without a designer.** Light and dark themes, WinUI-style spacing and motion, focus rings, tooltips, keyboard on everything. The [Catalog](#the-examples) shows each widget in its resting state, so a model can check its work against a picture.
- **The docs are written for the model too.** [docs/API.md](docs/API.md) is the whole API in one file, generated from the headers: the app skeleton, the widget contract, every class and every public method. `CLAUDE.md` holds the conventions and the traps; [docs/EXAMPLES.md](docs/EXAMPLES.md) ends every example with prompts that have been tried; `tools/shoot.ps1` takes screenshots of an exe so an assistant can look at what it built; `llms.txt` at the root points a crawler at all of it.

The recipe, then: pick the example closest to what you want, paste it, and say what should change.

> *"Here is `Mail.cpp` from ChronoUI. Turn it into a support-ticket desk: tickets instead of mails, a priority badge on each row, a status selector bar above the list, and a Resolve button that asks for confirmation. Keep the layout function; only change what must change."*

That prompt, against a current model, comes back as a working program. Fourteen such starting points are below.

---

## The examples

Fourteen small programs, one `.cpp` each, header-only: they link nothing of ours, not even a DLL. Every one teaches a few mechanisms and stays short enough to hand to a model as a template. **[docs/EXAMPLES.md](docs/EXAMPLES.md)** walks through each with the code that matters and prompts that have been tried.

| | |
|---|---|
| ![Dashboard](docs/screenshots/dashboard.gif) **Dashboard** — animated KPI cards, a morphing area chart, ring gauges on this machine's real CPU and memory, staggered bars. | ![Kanban](docs/screenshots/kanban.gif) **Kanban** — drag a card and the others slide to make room; mouse capture, eased motion, a tilted ghost; each column scrolls. |
| ![Form](docs/screenshots/form.png) **Form** — a real data-entry form: validation with inline errors, Tab order, a toast, a list of what was saved. | ![Table](docs/screenshots/table.png) **Table** — a sortable, filterable grid with a detail panel and buttons that edit the data. |
| ![Controls](docs/screenshots/controls.png) **Controls** — toggle, sliders, checkboxes, segmented picker, progress and a text field driving a live preview. | ![Gallery](docs/screenshots/gallery.gif) **Gallery** — six procedural artworks, four of them alive, with an animated lightbox and keyboard navigation. |
| ![Settings](docs/screenshots/settings.gif) **Settings** — an app shell in the WinUI 3 vocabulary: navigation, tabs, expanders, info bar, menu, date picker, list, tree. | ![Bounce](docs/screenshots/bounce.gif) **Bounce** — a physics toy: gravity, collisions, throw a ball with the mouse. `OnUpdate(dt)` as a simulation step. |
| ![Mail](docs/screenshots/mail.gif) **Mail** — three panes: folders with a badge, a searchable list with avatars, a command bar with overflow, a modal dialog before Delete. | ![Photos](docs/screenshots/photos.gif) **Photos** — a menu bar, a grid of painted pictures, search suggestions, a colour picker that tints, a split button, a teaching tip. |
| ![VirtualShowcase](docs/screenshots/virtual-showcase.png) **VirtualShowcase** — the guided tour: custom chrome, streaming bubbles, tooltips, file drop, scroll-aware chrome. | ![Catalog](docs/screenshots/catalog.png) **Catalog** — the reference sheet: every widget in its resting state, one page per family. |
| ![Booking](docs/screenshots/booking.png) **Booking** — a hotel stay: split view, calendar, number box, repeat buttons, flip view with pips, selector bar, pivot, rich text, a zoomable map in a scroll viewer. | ![Booking, dark](docs/screenshots/booking-dark.png) **The same, dark** — every widget reads `VTheme` at draw time; `vtheme::SetDark(true)` and a repaint restyle the window. |
| ![Catalog, instruments](docs/screenshots/catalog-instruments.png) **Instruments** — gauges with zones and a gliding needle, a clock, an ECG trace, an LED equalizer, a scrolling plot: the Catalog's dashboard page. | ![Catalog, effects](docs/screenshots/catalog-effects.png) **Effects** — eyes that follow the mouse, snow and a lightning storm over a card, a ticker, a busy veil. |

---

## How a screen is built

`VirtualWindow` owns a single window and a single render target. Widgets are C++ objects with bounds and a paint method. Hit-testing, hover, capture, focus, keyboard routing, tooltips, smooth scrolling, a painted title bar with drag/resize, file drop and an animation heartbeat are all handled for you.

```cpp
ChronoControllerImpl::Instance();

VirtualWindow win;
win.Create(hInstance, L"Hello", 480, 280);

auto* counter = win.Add<VLabel>();
counter->Text(L"Clicks: 0").FontSize(14.0f);
counter->SetBounds(D2D1::RectF(24, 80, 456, 130));

auto* btn = win.Add<VButton>();
btn->Text(L"Click me");
btn->SetBounds(D2D1::RectF(180, 180, 300, 220));
btn->OnClick([&] { counter->Text(L"Clicked!"); InvalidateRect(win.GetHWND(), NULL, FALSE); });

return win.RunMessageLoop();
```

Writing your own widget is two methods — `OnDraw(renderTarget)` and, if it moves, `OnUpdate(dt)` returning `true` while it wants another frame. `VDraw.hpp` supplies the vocabulary inside `OnDraw` (`vd::Fill`, `vd::Text`, `vd::Arc`, `vd::Gradient`, easing, colours), so paint code reads like a description of the picture. This is the model behind every example above and every app below.

The widgets come in families, one header each: the form controls in `VControls.hpp` (toggle, check, radio, segmented picker, slider, stepper, progress, colour picker); the app shell in `VNavigation.hpp` (`VNavView`, `VTabView`, `VExpander`, `VInfoBar`, `VMenu`, `VDatePicker`, `VTimePicker`, `VTeachingTip`, `VSelectorBar`, `VPivot`, `VCalendarView`, all on the light-dismiss `VFlyout`); `VListView`, `VTreeView`, `VGridView`, `VFlipView`, `VPipsPager` and `VAnnotatedScrollBar` in `VCollections.hpp`; `VDropDown`, `VCommandBar`, `VMenuBar`, the split and toggle buttons, `VBreadcrumb`, `VSuggestions`, the modal `VDialog`, `VLink` and `VCommandBarFlyout` in `VActions.hpp`; `VProgressRing`, `VRating`, `VBadge` and `VPersonPicture` in `VIndicators.hpp`; `VNumberBox`, `VPasswordBox` and `VRichText` in `VText.hpp`; `VImage`, `VShape`, `VIcon` and `VAnimatedIcon` in `VMedia.hpp`; `VScrollViewer`, `VSplitView` and `VTwoPaneView` in `VLayout.hpp`; gauges, a clock, an ECG, an equalizer and a plot in `VInstruments.hpp`; eyes, snow, a storm, a ticker and a busy veil in `VEffects.hpp`; and the chat set in `VirtualChat.hpp` (bubbles with streamed text and inline images, code blocks, a real text editor). Tab and Shift+Tab move focus between any of them. Widget by widget: **[docs/WIDGETS.md](docs/WIDGETS.md)**.

---

## Built with it

| App | What it is | Where it lives |
|---|---|---|
| **JLToys** | A tray of 13 desktop minitools: magnifier, annotating snipper, colour picker, crosshair HUD, calibrated ruler, notes with alarms, clipboard memory with OCR, world clock, timer, screen text grab, odometer, currency calculator, recents. | published at **[vider73/jltoys](https://github.com/vider73/jltoys)** |
| **ClaudeMM** | An organiser for Claude Code sessions: searchable list plus a pan/zoom mind map, tags, notes, drag & drop. | published at **[vider73/claudemm](https://github.com/vider73/claudemm)** |
| **ChronoChat** | An agentic chat client. Local models via Ollama or cloud via Gemini, ~120 tools, and a live spreadsheet the agent grows step by step with undo and a review-before-execute checkpoint. | a private repository |

<div align="center">
<img src="docs/screenshots/claudemm.png" alt="ClaudeMM mind map" width="88%">
<br><sub>ClaudeMM — a mind map of Claude Code sessions, drawn by a single ChronoUI virtual widget.</sub>
</div>

These are the proof the framework carries real applications: dense scrolling panels, mind maps, always-on overlays, DPI-aware tool windows on multiple monitors. None of them uses a UI toolkit beyond ChronoUI.

---

## Building

**Prerequisites:** Visual Studio 2022 (Desktop C++) and CMake ≥ 3.21. That is all.

```bash
cmake -S . -B build -A x64
cmake --build build --config Release           # everything
cmake --build build --config Release --target VirtualShowcase   # just the tour
```

Output lands in `build/Release/`: the fourteen examples, each a standalone exe with nothing beside it.

### Using ChronoUI from your own project

There is nothing to build. Add the folder and link the interface target, which is the include path and nothing more:

```cmake
set(CHRONOUI_BUILD_EXAMPLES OFF)
add_subdirectory(path/to/ChronoUI chronoui)
target_link_libraries(MyApp PRIVATE ChronoUI::Virtual)
```

Or copy `include/` next to your sources. The Windows SDK libraries come in through `#pragma comment(lib)` in the headers.

Or install it once as a CMake package and find it from anywhere (the headers, the Linux entry point and icon fonts, and `chronoui_add_app()`). The SDK on the [release page](https://github.com/vider73/ChronoUI/releases/latest) is this install, already made:

```
cmake -S path/to/ChronoUI -B build-install -DCHRONOUI_BUILD_EXAMPLES=OFF -DCHRONOUI_LEGACY=OFF
cmake --install build-install --prefix <dir>
```

```cmake
find_package(ChronoUI 2.1 CONFIG REQUIRED)  # CMAKE_PREFIX_PATH=<dir>
chronoui_add_app(MyApp main.cpp)            # Windows: GUI exe + manifest; Linux: main() + fonts
```

### Linux

![Booking on Windows and on Linux](docs/screenshots/windows-linux.png)

The same headers build natively on Linux. `include/platform/linux/` answers `<windows.h>`, `<d2d1.h>` and `<dwrite.h>` with the Win32 / Direct2D / DirectWrite subset ChronoUI uses, on **SDL2**, **Cairo** and **Pango**. Those are the only dependencies, and only there:

```bash
sudo apt install cmake ninja-build g++ libsdl2-dev libcairo2-dev libpango1.0-dev libstb-dev fonts-noto-core
cmake -S . -B build-linux -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build-linux
build-linux/Release/Catalog
```

Icons come from Microsoft's MIT-licensed **Fluent UI System Icons**. The complete set ships in `assets/fonts/fluent/`, and `assets/fonts/ChronoUIIcons.ttf` places the 72 icons the widgets use at their Segoe MDL2 code points, so the `L"\xE80F"` glyphs work unchanged. How the port works and its limits: [docs/LINUX.md](docs/LINUX.md).

---

## Working with a model

**Give it the API.** Paste [docs/API.md](docs/API.md) into the context, or point the model at it: it is the whole framework in about 1,300 lines, and it is regenerated from the headers (`python tools/api_md.py`) so it never lies.

**A new screen.** Pick the example closest to what you want from [docs/EXAMPLES.md](docs/EXAMPLES.md), paste it, and describe the difference. Each example's section ends with prompts that have been tried. Keep the model on the example's `layout()` function: that is where every rectangle is decided, and it is the part a model gets right when it is arithmetic and wrong when it is a tree.

**A new widget.** Paste the closest one from `include/` (a `VSlider` for anything with a knob, `VListView` for anything with rows, `VGauge` for anything with a needle) and ask for yours: two methods, `OnDraw` and maybe `OnUpdate`, the same chainable setters, `OnChange` for the event, colours from `vctl::` so it works in both themes. Add it to the Catalog page it belongs to and shoot it with `tools/shoot.ps1` to see it.

**Let it see.** `tools/shoot.ps1 -Exe build\Release\MyApp.exe -Out shot.png` launches the exe, waits for the window and saves it as a PNG; the Catalog takes a page number and `dark` on the command line so every page can be shot without a click. A model that can read the picture fixes its own layout.

**Or let Claude Code do all of it.** This repository is also a [Claude Code](https://claude.com/claude-code) plug-in marketplace:

```
/plugin marketplace add vider73/ChronoUI
/plugin install chronoui@chronoui
```

Then describe an app, or start one with `/chronoui:new Notes`. The plug-in installs ChronoUI once per machine, starts the project from a template (Windows and Linux presets, logic and tests apart from the window), builds it with Visual Studio or GCC, and looks at a screenshot of the window to fix the layout. Details in [plugin/chronoui/README.md](plugin/chronoui/README.md).

---

## Contributing

Pull requests are welcome, including ones written mostly by a model — that is how the project got here. Good places to start:

- **An example.** One `.cpp` that shows a kind of app the fourteen do not: a chat client, an installer, a music player, a log viewer.
- **A new widget.** One class in the header of its family, a cell in the Catalog, a row in `docs/WIDGETS.md`.
- **A second theme.** `VTheme` has light and dark; a high-contrast or a tinted one is a struct away.
- **Tests for the parsers.** They are textual and easy to fuzz.

See [CONTRIBUTING.md](CONTRIBUTING.md) for the conventions and the traps worth knowing.

---

## Repository map

```
include/            the whole framework, fourteen headers:
                    ChronoController (the D2D / DWrite / WIC factories)
                    VirtualWidget (the host, the theme) · VDraw · VControls
                    VNavigation · VCollections · VActions · VIndicators
                    VText · VMedia · VLayout · VInstruments · VEffects
                    VirtualChat · ChatImage · AppPaths
src/examples/       the fourteen examples (docs/EXAMPLES.md), one .cpp each
tools/shoot.ps1     the screenshot driver behind every image in this README
tools/api_md.py     regenerates docs/API.md from the headers
tools/make_icon_font.py  builds assets/fonts/ChronoUIIcons.ttf (Linux icons)
tools/package.py    packs a Release build into the release downloads (zip, AppImage, tar.gz, SDK)
include/platform/linux/  the Linux port: Win32 / D2D / DWrite / WIC on SDL2, Cairo, Pango
assets/fonts/       ChronoUI Icons + the full Fluent UI System Icons (MIT)
docs/               API.md, EXAMPLES.md, WIDGETS.md and screenshots/
llms.txt            the map of the above, for a crawler or a context window
```

`tools/shoot.ps1` launches an executable, waits for its window, optionally drives it with keystrokes and clicks, and saves the PNG — every screenshot here is generated, not hand-cropped.

---

## Credits

**Architect:** Jose Luis Rey Mejías — [@vider73](https://github.com/vider73). Decades of MSVC C++ and a long grudge against the state of native Windows UI.

**Written with models, on purpose.** The first generation, a DLL per widget with a CSS engine behind it, came out of pair-programming sessions with **Gemini**; it did its job and stepped aside. The virtual-widget model, the seventy widgets, the fourteen examples, the apps and most of what you are reading were built with **Claude Code**, one session per round, against the WinUI 3 controls list. The codebase is shaped so that a model can pick it up and extend it — small self-contained files, one shape for every widget, conventions written down in `CLAUDE.md`. That is the whole thesis, and the repo is the evidence.

**Icons on Linux:** [Fluent UI System Icons](https://github.com/microsoft/fluentui-system-icons) by Microsoft, MIT ([assets/fonts/fluent/LICENSE](assets/fonts/fluent/LICENSE)).

**License:** [MIT](LICENSE).

<div align="center">
<sub>If you build something with it, open an issue and show it off.</sub>
</div>
