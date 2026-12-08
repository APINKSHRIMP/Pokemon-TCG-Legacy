"""Make the installable iPhone app: the GitHub-built shell + this PC's game data.

    py -3 .github\\ios\\make_ipa.py                     (re-use the saved shell)
    py -3 .github\\ios\\make_ipa.py <downloaded shell>  (first time / new shell)

<downloaded shell> is the PokemonTCGLegacy-shell.zip artifact from the "iOS shell
build" GitHub workflow, or the PokemonTCGLegacy_shell.ipa inside it.

Steps:
1. Saves the shell to OUT_DIR so later runs don't need it again.
2. Exports the game data (.pck) for iOS with your local Godot, using your
   project's own import cache. export_presets.cfg and project.godot get the
   iOS preset for the export only and are restored straight afterwards.
3. Swaps that .pck into the shell, giving OUT_DIR/PokemonTCGLegacy.ipa.
   Install it with Sideloadly (Docs/iOS_Sideload_Guide.md).
"""
from __future__ import annotations

import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

GODOT = Path(r"C:\Godot\Godot_v4.6.1-stable_win64_console.exe")
OUT_DIR = Path(r"C:\PKM TCG LEGACY\iOS Builds")
APP = "PokemonTCGLegacy"

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True  # keep __pycache__ out of .github/ios
sys.path.insert(0, str(Path(__file__).resolve().parent))
from inject_preset import inject  # noqa: E402


def save_shell(src: Path, dest: Path) -> None:
    if src.suffix.lower() == ".zip":
        with zipfile.ZipFile(src) as z:
            names = [n for n in z.namelist() if n.lower().endswith(".ipa")]
            if not names:
                sys.exit(f"No .ipa inside {src}")
            with z.open(names[0]) as s, open(dest, "wb") as o:
                shutil.copyfileobj(s, o)
    else:
        shutil.copyfile(src, dest)
    print(f"Saved shell to {dest}")


def export_pck(pck: Path) -> None:
    backups = {}
    for name in ("export_presets.cfg", "project.godot"):
        backups[name] = (ROOT / name).read_bytes()
    try:
        inject(ROOT)
        print("Exporting game data with Godot (a few minutes)...")
        result = subprocess.run(
            [str(GODOT), "--headless", "--path", str(ROOT), "--export-pack", "iOS", str(pck)],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
        )
    finally:
        for name, data in backups.items():
            (ROOT / name).write_bytes(data)
        print("Restored export_presets.cfg and project.godot")
    errors = [l for l in result.stdout.splitlines() + result.stderr.splitlines() if "ERROR" in l]
    for line in errors[:20]:
        print("  " + line)
    if result.returncode != 0 or not pck.exists():
        print(result.stdout[-3000:])
        sys.exit("Godot export failed (see above)")
    print(f"Game data: {pck.stat().st_size / 1e9:.2f} GB")


def build_ipa(shell: Path, pck: Path, out: Path) -> None:
    tmp_out = out.with_suffix(".ipa.tmp")
    with zipfile.ZipFile(shell) as src, zipfile.ZipFile(tmp_out, "w", allowZip64=True) as dst:
        apps = sorted({n.split("/")[1] for n in src.namelist() if n.startswith("Payload/") and n.count("/") >= 2 and n.split("/")[1].endswith(".app")})
        if len(apps) != 1:
            sys.exit(f"Expected one .app in the shell, found {apps}")
        pck_entry = f"Payload/{apps[0]}/{APP}.pck"
        if pck_entry not in src.namelist():
            others = [n for n in src.namelist() if n.endswith(".pck")]
            print(f"WARNING: shell has no {pck_entry} (found {others}); adding it anyway")
        for info in src.infolist():
            if info.filename == pck_entry:
                continue  # the shell's empty placeholder data
            dst.writestr(info, src.read(info.filename))
        # Already-compressed images/audio: store, don't deflate 3-4 GB again.
        dst.write(pck, pck_entry, compress_type=zipfile.ZIP_STORED)
    tmp_out.replace(out)
    print(f"Built {out} ({out.stat().st_size / 1e9:.2f} GB)")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    shell = OUT_DIR / f"{APP}_shell.ipa"
    if len(sys.argv) > 1:
        save_shell(Path(sys.argv[1]), shell)
    if not shell.exists():
        sys.exit(f"No shell yet. Run the GitHub 'iOS shell build' workflow, download the "
                 f"artifact, then: py -3 .github\\ios\\make_ipa.py <the downloaded .zip>")
    if not GODOT.exists():
        sys.exit(f"Godot not found at {GODOT}")

    with tempfile.TemporaryDirectory() as tmp:
        pck = Path(tmp) / f"{APP}.pck"
        export_pck(pck)
        build_ipa(shell, pck, OUT_DIR / f"{APP}.ipa")
    print("Done. Drag that .ipa into Sideloadly.")


if __name__ == "__main__":
    main()
