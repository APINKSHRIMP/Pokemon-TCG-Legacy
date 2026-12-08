"""Prepare a project folder for a headless iOS export. Run from the project root.

Used two ways, and only ever on a temporary copy of the settings:
- By .github/workflows/ios_build.yml on the GitHub Mac runner, to build the app shell.
- By .github/ios/make_ipa.py on your PC, which backs up export_presets.cfg and
  project.godot first and restores them as soon as the export finishes.

What it does:
1. Appends .github/ios/ios_preset.cfg to export_presets.cfg as the next free
   preset, with the Windows preset's include/exclude filters copied in.
2. Turns on rendering/textures/vram_compression/import_etc2_astc in project.godot,
   which Godot requires before it will export to a mobile platform. Every texture
   in this project imports as Lossless, so this doesn't change any imported image.
3. With --icon PATH, points config/icon at PATH. The runner checks out no .import
   files, so the icon's uid:// can't resolve there and needs a plain res:// path.
"""
from __future__ import annotations

import argparse
import re
from pathlib import Path


def inject(root: Path, icon: str | None = None) -> None:
    presets_path = root / "export_presets.cfg"
    template_path = root / ".github" / "ios" / "ios_preset.cfg"
    project_path = root / "project.godot"

    presets = presets_path.read_text(encoding="utf-8")
    if 'platform="iOS"' not in presets:
        indices = [int(n) for n in re.findall(r"^\[preset\.(\d+)\]", presets, re.M)]
        next_idx = max(indices) + 1 if indices else 0

        def windows_value(key: str) -> str:
            for block in re.split(r"^(?=\[preset\.\d+\]\s*$)", presets, flags=re.M):
                if 'platform="Windows Desktop"' in block:
                    m = re.search(rf'^{key}="(.*)"\s*$', block, re.M)
                    return m.group(1) if m else ""
            return ""

        template = template_path.read_text(encoding="utf-8")
        template = "\n".join(l for l in template.splitlines() if not l.startswith(";")).strip()
        template = (
            template.replace("__IDX__", str(next_idx))
            .replace("__INCLUDE__", windows_value("include_filter"))
            .replace("__EXCLUDE__", windows_value("exclude_filter"))
        )
        presets_path.write_text(presets.rstrip("\n") + "\n\n" + template + "\n", encoding="utf-8")
        print(f"Added iOS preset as preset.{next_idx}")

    project = project_path.read_text(encoding="utf-8")
    setting = "textures/vram_compression/import_etc2_astc=true"
    if setting not in project:
        if re.search(r"^\[rendering\]\s*$", project, re.M):
            project = re.sub(r"^\[rendering\]\s*$", "[rendering]\n\n" + setting, project, count=1, flags=re.M)
        else:
            project = project.rstrip("\n") + "\n\n[rendering]\n\n" + setting + "\n"
        print("Enabled ETC2/ASTC import in project.godot")
    if icon:
        project = re.sub(r'^config/icon=".*"$', f'config/icon="{icon}"', project, count=1, flags=re.M)
        print(f"Icon set to {icon}")
    project_path.write_text(project, encoding="utf-8")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("root", nargs="?", default=".")
    ap.add_argument("--icon")
    args = ap.parse_args()
    inject(Path(args.root), args.icon)
