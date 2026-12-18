"""Assemble the generated parts of the chronoui Claude Code plug-in.

    python tools/build_plugin.py [tree]

<tree> is a ChronoUI tree: this checkout by default, or the public tree that
tools/sync_public.py assembles (which calls this on it, so the published
plug-in is made only of published files). The plug-in's own files (SKILL.md,
the scripts, the commands, the template) are written by hand in
plugin/chronoui; this copies next to them, from <tree>:

    skills/chronoui/reference/   docs/API.md, WIDGETS.md, EXAMPLES.md, LINUX.md,
                                 and the public CLAUDE.md as CONVENTIONS.md
    skills/chronoui/examples/    src/examples/*.cpp
    skills/chronoui/sdk/         the ChronoUI tree the scripts install as a CMake
                                 package (headers, cmake/, the Linux entry point and
                                 icon fonts), plus VERSION = plug-in version + content hash
    skills/chronoui/scripts/shoot.ps1

Each of those is wiped first, so nothing stale survives. In this checkout they
are .gitignored; in the public tree they are committed (a marketplace install
copies the plug-in folder as it is in git).
"""
import hashlib, json, os, shutil, sys

def rm_force(fn, path, _exc):
    os.chmod(path, 0o666)
    fn(path)

# What the package install needs (CHRONOUI_BUILD_EXAMPLES=OFF, CHRONOUI_LEGACY=OFF).
# README / CLAUDE / docs: the root CMakeLists lists them in its SolutionItems target.
SDK_FILES = ["CMakeLists.txt", "LICENSE", "README.md", "docs/EXAMPLES.md", "docs/WIDGETS.md",
             "cmake/ChronoUIConfig.cmake.in", "cmake/ChronoUIMinGW.cmake", "cmake/chronoui_app.rc",
             "cmake/chronoui_app.manifest", "cmake/StageAssets.cmake", "src/platform/linux_main.cpp"]
SDK_DIRS = ["include", "assets/fonts"]
# Not at runtime: the full Fluent set (5.5 MB) is what tools/make_icon_font.py builds
# ChronoUIIcons.ttf from; the Linux port loads only that one. It stays in the repository.
SDK_SKIP = ("assets/fonts/fluent/",)
REFERENCE = {"docs/API.md": "API.md", "docs/WIDGETS.md": "WIDGETS.md", "docs/EXAMPLES.md": "EXAMPLES.md",
             "docs/LINUX.md": "LINUX.md"}

def public_claude_md(tree):
    """The public working notes: tools/public/CLAUDE.md in this checkout, CLAUDE.md in the public tree."""
    p = os.path.join(tree, "tools", "public", "CLAUDE.md")
    return p if os.path.isfile(p) else os.path.join(tree, "CLAUDE.md")

def version_stamp(plugin, sdk):
    """<plug-in version>+<hash of the sdk tree>: the scripts reinstall the package exactly when what
    it is made of changed. A content hash, not a git commit: the public tree is assembled before its
    commit exists, and the same content must give the same stamp wherever it is built."""
    v = json.load(open(os.path.join(plugin, ".claude-plugin", "plugin.json"), encoding="utf-8"))["version"]
    h = hashlib.sha256()
    for root, dirs, files in os.walk(sdk):
        dirs.sort()
        for f in sorted(files):
            p = os.path.join(root, f)
            h.update(os.path.relpath(p, sdk).replace("\\", "/").encode() + b"\0")
            h.update(open(p, "rb").read().replace(b"\r\n", b"\n") + b"\0")   # a CRLF checkout, same content
    return f"{v}+{h.hexdigest()[:10]}"

def copy(src, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copy2(src, dst)
    os.chmod(dst, 0o644)   # copies of read-only files would stay read-only and block the next wipe

def build(tree):
    tree = os.path.abspath(tree)
    plugin = os.path.join(tree, "plugin", "chronoui")
    skill = os.path.join(plugin, "skills", "chronoui")
    assert os.path.isfile(os.path.join(skill, "SKILL.md")), f"no plug-in sources in {plugin}"
    for d in ("reference", "examples", "sdk"):
        p = os.path.join(skill, d)
        if os.path.isdir(p): shutil.rmtree(p, onerror=rm_force)
    n = 0
    for rel, name in REFERENCE.items():
        copy(os.path.join(tree, rel), os.path.join(skill, "reference", name)); n += 1
    copy(public_claude_md(tree), os.path.join(skill, "reference", "CONVENTIONS.md")); n += 1
    ex = os.path.join(tree, "src", "examples")
    for f in sorted(os.listdir(ex)):
        if f.endswith(".cpp"):
            copy(os.path.join(ex, f), os.path.join(skill, "examples", f)); n += 1
    sdk = os.path.join(skill, "sdk")
    for rel in SDK_FILES:
        copy(os.path.join(tree, rel), os.path.join(sdk, rel)); n += 1
    copy(public_claude_md(tree), os.path.join(sdk, "CLAUDE.md")); n += 1
    for d in SDK_DIRS:
        for root, _dirs, files in os.walk(os.path.join(tree, d)):
            for f in files:
                if f.endswith((".old", ".bak", ".pyc")): continue
                rel = os.path.relpath(os.path.join(root, f), tree)
                if rel.replace("\\", "/").startswith(SDK_SKIP): continue
                copy(os.path.join(tree, rel), os.path.join(sdk, rel)); n += 1
    stamp = version_stamp(plugin, sdk)
    with open(os.path.join(sdk, "VERSION"), "w", encoding="utf-8", newline="\n") as f:
        f.write(stamp + "\n")
    copy(os.path.join(tree, "tools", "shoot.ps1"), os.path.join(skill, "scripts", "shoot.ps1")); n += 2
    print(f"plug-in assembled: {n} files copied into {plugin} (sdk {stamp})")
    return n

if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
