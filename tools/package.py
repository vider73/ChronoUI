"""Pack a Release build into the files a GitHub release offers for download.

    python tools/package.py <build dir> [--out dist] [--appimage] [--expect-version X]

The version comes from `project(ChronoUIProject VERSION ...)` and the example
list from CHRONOUI_VIRTUAL_EXAMPLES, both in CMakeLists.txt, so neither is
written twice. What comes out depends on the system it runs on:

Windows (a Visual Studio build; the exes in <build>/Release):
    ChronoUI-<v>-examples-windows-x64.zip       the fourteen exes and assets/
    ChronoUI-<v>-sdk-windows.zip                `cmake --install`: headers + CMake package
Linux (a single-config build; the executables in <build>/Release):
    ChronoUI-<v>-examples-linux-x86_64.tar.gz   the fourteen executables and assets/
    ChronoUI-<v>-sdk-linux.tar.gz               `cmake --install`: headers, linux_main.cpp, fonts, CMake package
    ChronoUI-Examples-<v>-x86_64.AppImage       --appimage: the examples with their libraries,
                                                one file that runs on its own; needs linuxdeploy
                                                ($LINUXDEPLOY, https://github.com/linuxdeploy/linuxdeploy)

The two SDKs differ only in the exported target: on Linux it carries the port's
include directory and the SDL2 / Cairo / Pango link, on Windows it does not.
"""
import argparse, os, re, shutil, stat, subprocess, sys, tarfile, tempfile, zipfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
REPO = "https://github.com/vider73/ChronoUI"


def cmake_facts():
    text = open(os.path.join(ROOT, "CMakeLists.txt"), encoding="utf-8").read()
    v = re.search(r"project\(ChronoUIProject\s+VERSION\s+([0-9.]+)", text)
    ex = re.search(r"set\(CHRONOUI_VIRTUAL_EXAMPLES\s+([^)]*)\)", text)
    if not v or not ex:
        sys.exit("CMakeLists.txt: no project VERSION or no CHRONOUI_VIRTUAL_EXAMPLES")
    return v.group(1), ex.group(1).split()


def readme(version, windows):
    run = ("Double-click VirtualShowcase.exe (the guided tour) or Catalog.exe (every widget).\n"
           "Catalog.exe 5 dark opens page 5 in the dark theme; Booking.exe dark the same for Booking.\n"
           "Windows 10 or later, x64. Nothing to install: the exes are self-contained.\n") if windows else (
           "./VirtualShowcase (the guided tour) or ./Catalog (every widget); ./Catalog 5 dark opens\n"
           "page 5 in the dark theme. Keep assets/ next to the executables (the icon fonts are there).\n"
           "They need SDL2, Cairo and Pango, present on most desktops; on Debian / Ubuntu:\n"
           "    sudo apt install libsdl2-2.0-0 libcairo2 libpangocairo-1.0-0 fonts-noto-core\n"
           "The AppImage on the release page carries those libraries itself.\n")
    return (f"ChronoUI {version} - the examples\n\n{run}\n"
            "Each example is one .cpp of 200 to 400 lines, made to be handed to a language model as a\n"
            f"template. Source, docs and the SDK: {REPO}\n")


def exes(build, examples, windows):
    rel = os.path.join(build, "Release")
    out = []
    for ex in examples:
        p = os.path.join(rel, ex + (".exe" if windows else ""))
        if not os.path.isfile(p):
            sys.exit(f"missing {p}: build the Release configuration first")
        out.append(p)
    return rel, out


def walk(folder):
    for root, _dirs, files in os.walk(folder):
        for f in sorted(files):
            yield os.path.join(root, f)


def assets(windows):
    """(path, "assets/...") for what the examples read: the source assets/, as the
    chronoui_assets target stages them (Windows skips fonts/, the Linux icon fonts).
    Not <build>/Release/assets, where other targets of a bigger tree drop their own."""
    src = os.path.join(ROOT, "assets")
    for p in walk(src):
        rel = os.path.relpath(p, src).replace("\\", "/")
        if windows and rel.startswith("fonts/"):
            continue
        yield p, "assets/" + rel


def install_sdk(build, prefix):
    subprocess.run(["cmake", "--install", build, "--config", "Release", "--prefix", prefix], check=True,
                   stdout=subprocess.DEVNULL)


def pack_windows(build, out, version, examples):
    _rel, files = exes(build, examples, True)
    top = f"ChronoUI-{version}-examples-windows-x64"
    z = os.path.join(out, top + ".zip")
    with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED) as zf:
        for p in files:
            zf.write(p, f"{top}/{os.path.basename(p)}")
        for p, arc in assets(True):
            zf.write(p, f"{top}/{arc}")
        zf.writestr(f"{top}/README.txt", readme(version, True).replace("\n", "\r\n"))
    yield z
    with tempfile.TemporaryDirectory() as tmp:
        top = f"ChronoUI-{version}-sdk-windows"
        install_sdk(build, os.path.join(tmp, top))
        z = os.path.join(out, top + ".zip")
        with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED) as zf:
            for p in walk(os.path.join(tmp, top)):
                zf.write(p, os.path.relpath(p, tmp).replace("\\", "/"))
    yield z


def tar_info_exec(ti):
    if ti.isfile() and ti.mode & stat.S_IXUSR:
        ti.mode = 0o755
    elif ti.isfile():
        ti.mode = 0o644
    ti.uid = ti.gid = 0; ti.uname = ti.gname = ""
    return ti


def pack_linux(build, out, version, examples, appimage):
    _rel, files = exes(build, examples, False)
    with tempfile.TemporaryDirectory() as tmp:
        top = f"ChronoUI-{version}-examples-linux-x86_64"
        stage = os.path.join(tmp, top)
        os.makedirs(stage)
        for p in files:
            shutil.copy2(p, stage)
            if shutil.which("strip"):
                subprocess.run(["strip", os.path.join(stage, os.path.basename(p))], check=True)
        for p, arc in assets(False):
            os.makedirs(os.path.dirname(os.path.join(stage, arc)), exist_ok=True)
            shutil.copy2(p, os.path.join(stage, arc))
        with open(os.path.join(stage, "README.txt"), "w", encoding="utf-8") as f:
            f.write(readme(version, False))
        t = os.path.join(out, top + ".tar.gz")
        with tarfile.open(t, "w:gz") as tf:
            tf.add(stage, top, filter=tar_info_exec)
        yield t

        sdk_top = f"ChronoUI-{version}-sdk-linux"
        install_sdk(build, os.path.join(tmp, sdk_top))
        t = os.path.join(out, sdk_top + ".tar.gz")
        with tarfile.open(t, "w:gz") as tf:
            tf.add(os.path.join(tmp, sdk_top), sdk_top, filter=tar_info_exec)
        yield t

        if appimage:
            yield make_appimage(tmp, stage, out, version, examples)


def make_appimage(tmp, stage, out, version, examples):
    tool = os.environ.get("LINUXDEPLOY", "linuxdeploy-x86_64.AppImage")
    tool = shutil.which(tool) or (os.path.abspath(tool) if os.path.isfile(tool) else None)
    if not tool:
        sys.exit("--appimage needs linuxdeploy: set LINUXDEPLOY to its AppImage")
    appdir = os.path.join(tmp, "AppDir")
    bindir = os.path.join(appdir, "usr", "bin")
    os.makedirs(bindir)
    for ex in examples:                    # the stripped copies, and assets/ beside them as on disk
        shutil.copy2(os.path.join(stage, ex), bindir)
    shutil.copytree(os.path.join(stage, "assets"), os.path.join(bindir, "assets"))
    here = os.path.join(ROOT, "tools", "appimage")
    apprun = os.path.join(tmp, "AppRun")
    shutil.copy(os.path.join(here, "AppRun"), apprun)
    os.chmod(apprun, 0o755)
    name = f"ChronoUI-Examples-{version}-x86_64.AppImage"
    env = dict(os.environ, APPIMAGE_EXTRACT_AND_RUN="1", LDAI_OUTPUT=name, ARCH="x86_64")
    cmd = [tool, "--appdir", appdir]
    for ex in examples:
        cmd += ["--executable", os.path.join(bindir, ex)]
    cmd += ["--desktop-file", os.path.join(here, "chronoui-examples.desktop"),
            "--icon-file", os.path.join(here, "chronoui.png"),
            "--custom-apprun", apprun, "--output", "appimage"]
    subprocess.run(cmd, check=True, cwd=out, env=env)
    path = os.path.join(out, name)
    if not os.path.isfile(path):
        sys.exit(f"linuxdeploy finished but {path} is not there")
    return path


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("build")
    ap.add_argument("--out", default="dist")
    ap.add_argument("--appimage", action="store_true")
    ap.add_argument("--expect-version", help="fail unless CMakeLists.txt says this version (a release tag)")
    a = ap.parse_args()
    version, examples = cmake_facts()
    if a.expect_version and a.expect_version != version:
        sys.exit(f"the tag says {a.expect_version}, CMakeLists.txt says {version}")
    build, out = os.path.abspath(a.build), os.path.abspath(a.out)
    os.makedirs(out, exist_ok=True)
    made = pack_windows(build, out, version, examples) if sys.platform == "win32" \
        else pack_linux(build, out, version, examples, a.appimage)
    for p in made:
        print(f"{os.path.getsize(p) / 1e6:8.1f} MB  {os.path.basename(p)}")
    print(f"in {out}")


if __name__ == "__main__":
    main()
