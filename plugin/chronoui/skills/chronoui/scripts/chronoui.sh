#!/usr/bin/env bash
# chronoui.sh - the chronoui plug-in's commands on Linux.
#
#   chronoui.sh doctor                            compiler, CMake, Ninja, the libraries, the ChronoUI package
#   chronoui.sh sdk [--force]                     install (or refresh) the ChronoUI package for this machine
#   chronoui.sh new <Name> <Folder>               a new app from the template
#   chronoui.sh build [<Folder>] [--preset p]     configure + build + test; prints the program
#   chronoui.sh shot <program> <png> [--ms 1500]  a PNG of the app's first frames (no screen needed)
#
# Run it with bash (the plug-in's files may not keep the executable bit):
#   bash <this file> <command> ...
# The last line is "CHRONOUI <COMMAND> OK: ..." or "CHRONOUI <COMMAND> FAILED: <why>" (exit 0 / 1).
# The package goes to CHRONOUI_PREFIX if set, else ~/.local/chronoui.
set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SKILL=$(dirname "$HERE")
SDKSRC="$SKILL/sdk"
TEMPLATE="$SKILL/template"
PREFIX="${CHRONOUI_PREFIX:-$HOME/.local/chronoui}"
STAMP="chronoui-plugin.version"
MANIFEST="chronoui-plugin.files"   # what the last install wrote: a refresh removes exactly that
APT="sudo apt install cmake ninja-build g++ pkg-config libsdl2-dev libcairo2-dev libpango1.0-dev libstb-dev fonts-noto-core"

CMD="${1:-}"; [ $# -gt 0 ] && shift
ARGS=(); PRESET=""; FORCE=0; SHOT_MS=1500
while [ $# -gt 0 ]; do
    case "$1" in
        --preset) PRESET="$2"; shift ;;
        --force) FORCE=1 ;;
        --ms) SHOT_MS="$2"; shift ;;
        *) ARGS+=("$1") ;;
    esac
    shift
done

finish() {  # finish <command> <0|1> <text>
    local word=OK; [ "$2" = 0 ] || word=FAILED
    echo "CHRONOUI $(echo "$1" | tr '[:lower:]' '[:upper:]') $word: $3"
    exit "$2"
}

[ "$(uname -s)" = Linux ] || finish "${CMD:-help}" 1 "this is the Linux script; on Windows use chronoui.ps1 (macOS is not supported)"

want_version() { head -n1 "$SDKSRC/VERSION" 2>/dev/null; }
package_state() {  # ok | stale | missing | external
    if [ ! -f "$PREFIX/lib/cmake/ChronoUI/ChronoUIConfig.cmake" ]; then echo missing
    elif [ ! -f "$PREFIX/$STAMP" ]; then echo external
    elif [ "$(head -n1 "$PREFIX/$STAMP")" = "$(want_version)" ]; then echo ok
    else echo stale; fi
}
missing_modules() {
    local m out=""
    for m in sdl2 cairo pangocairo pangoft2 fontconfig; do pkg-config --exists "$m" 2>/dev/null || out="$out $m"; done
    [ -f /usr/include/stb/stb_image.h ] || out="$out stb(libstb-dev)"
    echo "${out# }"
}

# install_package <force 0|1>: the ChronoUI tree the plug-in carries, as a CMake package in $PREFIX.
install_package() {
    local st; st=$(package_state)
    if [ "$st" = ok ] && [ "$1" = 0 ]; then echo "package   ok ($(want_version)) in $PREFIX"; return 0; fi
    if [ "$st" = external ] && [ "$1" = 0 ]; then
        echo "package   $PREFIX holds a ChronoUI package the plug-in did not install: used as it is (--force replaces it)"
        return 0
    fi
    [ -f "$SDKSRC/CMakeLists.txt" ] || { echo "The plug-in has no sdk/ folder ($SDKSRC): it was not assembled."; return 1; }
    local mm; mm=$(missing_modules)
    [ -z "$mm" ] || { echo "Missing libraries: $mm. Ask the user to run:  $APT"; return 1; }
    local b log; b=$(mktemp -d); log="$b.log"
    echo "package   installing ChronoUI $(want_version) into $PREFIX ..."
    if ! cmake -S "$SDKSRC" -B "$b" -G Ninja -DCMAKE_BUILD_TYPE=Release \
            -DCHRONOUI_BUILD_EXAMPLES=OFF -DCHRONOUI_LEGACY=OFF -DCHRONOUI_INSTALL=ON > "$log" 2>&1; then
        tail -n 15 "$log"; rm -rf "$b"; return 1
    fi
    # A refresh removes the files the previous install listed (no stale headers left behind), and
    # only those: CHRONOUI_PREFIX may be a folder shared with other libraries.
    if [ -f "$PREFIX/$MANIFEST" ]; then
        local f
        while IFS= read -r f || [ -n "$f" ]; do   # CMake ends the manifest without a newline
            case "$f" in "$PREFIX"/*) rm -f -- "$f" ;; esac
        done < "$PREFIX/$MANIFEST"
    fi
    if ! cmake --install "$b" --prefix "$PREFIX" >> "$log" 2>&1; then tail -n 15 "$log"; rm -rf "$b"; return 1; fi
    [ -f "$b/install_manifest.txt" ] && cp "$b/install_manifest.txt" "$PREFIX/$MANIFEST"
    want_version > "$PREFIX/$STAMP"
    rm -rf "$b" "$log"
    echo "package   ok ($(want_version)) in $PREFIX"
}

have() { command -v "$1" > /dev/null 2>&1; }

cmd_doctor() {
    local bad=""
    if have cmake; then echo "cmake     $(cmake --version | head -n1 | awk '{print $3}')  $(command -v cmake)"; else echo "cmake     not found"; bad="$bad cmake"; fi
    if have g++; then echo "g++       $(g++ -dumpfullversion)  $(command -v g++)"; else echo "g++       not found"; bad="$bad g++"; fi
    if have clang++; then echo "clang++   $(clang++ --version | head -n1)"; fi
    if have ninja; then echo "ninja     $(ninja --version)"; else echo "ninja     not found"; bad="$bad ninja"; fi
    if have pkg-config; then
        local mm; mm=$(missing_modules)
        if [ -z "$mm" ]; then echo "libraries ok (SDL2, Cairo, Pango, fontconfig, stb)"; else echo "libraries missing: $mm"; bad="$bad $mm"; fi
    else echo "pkg-config not found"; bad="$bad pkg-config"; fi
    if have xvfb-run; then echo "xvfb-run  yes (screenshot fallback)"; fi
    echo "package   $(package_state)  $PREFIX"
    if [ -n "$bad" ]; then
        echo "Missing:$bad. Ask the user before installing; on Debian / Ubuntu:"
        echo "  $APT"
        finish doctor 1 "missing:$bad"
    fi
    finish doctor 0 "toolchain gcc, package $(package_state)"
}

cmd_sdk() {
    install_package "$FORCE" && finish sdk 0 "$PREFIX" || finish sdk 1 "could not install into $PREFIX"
}

cmd_new() {
    local name="${ARGS[0]:-}" folder="${ARGS[1]:-}"
    [[ "$name" =~ ^[A-Za-z][A-Za-z0-9_]{0,63}$ ]] || finish new 1 "bad name '$name': a letter, then letters, digits or _"
    [ -n "$folder" ] || finish new 1 "missing <Folder> (the new project's own folder)"
    mkdir -p "$folder" || finish new 1 "cannot create $folder"
    local dest; dest=$(cd "$folder" && pwd)
    [ -z "$(ls -A "$dest")" ] || finish new 1 "folder not empty: $dest"
    local upper lower n=0 f rel target
    upper=$(echo "$name" | tr '[:lower:]' '[:upper:]'); lower=$(echo "$name" | tr '[:upper:]' '[:lower:]')
    while IFS= read -r -d '' f; do
        rel="${f#"$TEMPLATE"/}"
        rel="${rel//__NAME_UPPER__/$upper}"; rel="${rel//__NAME_LOWER__/$lower}"; rel="${rel//__NAME__/$name}"
        target="$dest/$rel"
        mkdir -p "$(dirname "$target")"
        sed -e "s/__NAME_UPPER__/$upper/g" -e "s/__NAME_LOWER__/$lower/g" -e "s/__NAME__/$name/g" -e 's/\r$//' "$f" > "$target"
        n=$((n + 1))
    done < <(find "$TEMPLATE" -type f -print0)
    echo "Created the ChronoUI app '$name' in $dest ($n files)."
    if have cmake && have ninja && have g++; then install_package 0 || true; else echo "Toolchain incomplete: run 'doctor'."; fi
    echo "Next: write src/main.cpp (the window) and src/core.cpp (the logic), then 'build \"$dest\"'."
    finish new 0 "$dest"
}

cmd_build() {
    local proj="${ARGS[0]:-.}"
    proj=$(cd "$proj" 2>/dev/null && pwd) || finish build 1 "no folder ${ARGS[0]:-.}"
    [ -f "$proj/CMakeLists.txt" ] || finish build 1 "no CMakeLists.txt in $proj"
    [ -f "$proj/CMakePresets.json" ] || finish build 1 "no CMakePresets.json in $proj"
    local name p log warn tests exe
    name=$(sed -n 's/^[[:space:]]*project([[:space:]]*\([A-Za-z0-9_]*\).*/\1/p' "$proj/CMakeLists.txt" | head -n1)
    [ -n "$name" ] || finish build 1 "no project(<name>) in $proj/CMakeLists.txt"
    p="${PRESET:-linux-release}"
    have cmake && have ninja || finish build 1 "CMake or Ninja missing: run 'doctor'"
    if grep -q 'find_package([[:space:]]*ChronoUI' "$proj/CMakeLists.txt"; then
        install_package 0 || finish build 1 "the ChronoUI package could not be installed"
    fi
    mkdir -p "$proj/build"; log="$proj/build/chronoui-$p.log"
    echo "build     $name, preset $p ..."
    if ! (cd "$proj" && cmake --workflow --preset "$p") > "$log" 2>&1; then
        grep -E "error|Error|undefined reference|\*\*\*Failed|FAILED" "$log" | head -n 20 | sed 's/^/  /'
        finish build 1 "see $log"
    fi
    warn=$(grep -E ": warning:|ld: warning" "$log" | sort -u)
    [ -n "$warn" ] && echo "$warn" | head -n 10 | sed 's/^/  /'
    tests=$(grep -E "tests passed|tests failed" "$log" | tail -n1)
    # The program of THIS preset, in the build folder CMake names while configuring.
    local bdir
    bdir=$(sed -n 's/.*Build files have been written to: //p' "$log" | tail -n1)
    [ -n "$bdir" ] || bdir="$proj/build/$p"
    exe=$(find "$bdir" -type f -name "$name" -perm -u+x 2>/dev/null | head -n1)
    [ -n "$exe" ] || exe="(no program found in $bdir)"
    finish build 0 "$exe | $(printf '%s' "$warn" | grep -c . ) warnings | ${tests:-no tests}"
}

cmd_shot() {
    local exe="${ARGS[0]:-}" png="${ARGS[1]:-}"
    [ -x "$exe" ] || finish shot 1 "no program at '$exe'"
    [ -n "$png" ] || finish shot 1 "missing <png>"
    case "$png" in /*) ;; *) png="$PWD/$png" ;; esac
    rm -f "$png"
    # The app writes its own pixels and quits: CHRONOUI_SHOT (ChronoUI's Linux port). SDL's offscreen
    # driver first, so no display is needed; Xvfb when that driver is not there.
    (cd "$(dirname "$exe")" && CHRONOUI_SHOT="$png" CHRONOUI_SHOT_MS="$SHOT_MS" SDL_VIDEODRIVER=offscreen \
        timeout 30 "$exe" > /dev/null 2>&1)
    if [ ! -s "$png" ] && have xvfb-run; then
        (cd "$(dirname "$exe")" && CHRONOUI_SHOT="$png" CHRONOUI_SHOT_MS="$SHOT_MS" \
            timeout 30 xvfb-run -a -s "-screen 0 1280x800x24" "$exe" > /dev/null 2>&1)
    fi
    [ -s "$png" ] || finish shot 1 "no picture (SDL offscreen and Xvfb both failed)"
    finish shot 0 "$png"
}

case "$CMD" in
    doctor) cmd_doctor ;;
    sdk) cmd_sdk ;;
    new) cmd_new ;;
    build) cmd_build ;;
    shot) cmd_shot ;;
    *) echo "Usage: chronoui.sh doctor | sdk [--force] | new <Name> <Folder> | build [<Folder>] [--preset p] | shot <program> <png>"
       [ -z "$CMD" ] && exit 0 || exit 1 ;;
esac
