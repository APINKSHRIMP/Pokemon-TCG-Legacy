"""Import the Gen 9 Move Animation Project (Pokémon Essentials) into the game.

    py -3 -I Scripts/Utilities/attack_anim_import.py "<pack>/extracted"

Reads <pack>/Data/PkmnAnimations.rxdata and writes:
  Attack_Animation_Data/Pack_Anims/<Prefix>_<NAME>.json   one per animation
  Attack_Animation_Data/pack_anim_index.json              name -> {file, graphic, frames, ...}
  Attack_Animation_Data/pack_anim_catalogue.txt           human-readable list
and copies every graphic an animation uses into Image_Assets/Attack_Anims/.

Animation format (kept close to Essentials so the runtime can play it faithfully):
  fps 20 (one Essentials animation frame = 0.05 s)
  frames: list of frames; each frame = {"u": battler cell, "t": battler cell, "c": [particle cells]}
  cell = [focus, x, y, zoom_x, zoom_y, angle, mirror, blend, pattern, opacity, priority,
          color(r,g,b,a) or null, tone(r,g,b,gray) or null]
  focus: 0 screen, 1 target, 2 user, 3 user+target. Editor focus points: user (128,224), target (384,96)
  in a 512x384 screen. pattern -1/-2 = the user/target battler; >=0 = 192x192 cell index of "graphic".
  timing: [{"f": frame, "type": 0 SE|1 set bg|2 move bg|3 set fg|4 move fg, "name", "dur", "x", "y",
            "op", "col", "flash": scope 0 none|1 target|2 user|3 screen, "fcol", "fdur"}]
"""
import json

import os
import re
import shutil
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rb_marshal  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "Attack_Animation_Data", "Pack_Anims")
IMG_DIR = os.path.join(ROOT, "Image_Assets", "Attack_Anims")


def color_of(c):
	if c is None or not hasattr(c, "floats"):
		return None
	return [round(v) for v in c.floats()]


def cell_of(c, battler=False):
	if c is None:
		return None
	g = lambda i, d=0: (c[i] if i < len(c) and c[i] is not None else d)
	if not g(6, 1) and not battler:
		return None  # invisible particle
	op = g(8, 255) if g(6, 1) else 0   # a hidden battler (Fly, Dig...) = opacity 0
	col = [g(12), g(13), g(14), g(15)]
	tone = [g(16), g(17), g(18), g(19)]
	return [g(26, 0), g(0), g(1), g(2, 100), g(11, 100), g(3), g(4), g(5), g(7), op, g(25, 1),
		col if col[3] else None, tone if any(tone) else None]


def _changed(c, home):
	"""A battler cell that differs from standing still at its focus point."""
	if c is None:
		return False
	return abs(c[1] - home[0]) > 2 or abs(c[2] - home[1]) > 2 or c[9] < 250 or c[11] is not None 		or c[12] is not None or abs(c[3] - 100) > 2 or abs(c[4] - 100) > 2 or abs(c[5]) > 2


def impact_of(frames):
	"""(impact frame, self_only): the first frame the target reacts (its battler cell moves / flashes), else
	the first effect ON the target (focus 1, or a user+target cell near the target), else 60% in."""
	for i, f in enumerate(frames):
		if _changed(f["t"], (384, 96)):
			return i, False
	for i, f in enumerate(frames):
		for c in f["c"]:
			if c[0] == 1 or (c[0] == 3 and abs(c[1] - 384) < 70 and abs(c[2] - 96) < 70):
				return i, False
	return int(len(frames) * 0.6), True


def safe(name):
	return re.sub(r"[^A-Za-z0-9_]+", "_", name).strip("_")


def main(pack):
	data = rb_marshal.load_file(os.path.join(pack, "Data", "PkmnAnimations.rxdata"))
	anims = [a for a in data.attrs["@array"] if a is not None and a.attrs and a.get("name")]
	gdir = os.path.join(pack, "Graphics", "Animations")
	graphics = {f.lower(): f for f in os.listdir(gdir)}
	os.makedirs(OUT_DIR, exist_ok=True)
	os.makedirs(IMG_DIR, exist_ok=True)
	for f in os.listdir(OUT_DIR):
		os.remove(os.path.join(OUT_DIR, f))
	index = {}
	used = set()
	missing = set()
	section = ""
	for a in anims:
		name = a.get("name")
		if name.startswith("~"):
			section = name.strip("~ ").strip()
			continue
		frames = []
		for fr in a.get("array") or []:
			fr = list(fr or [])
			u = cell_of(fr[0], True) if len(fr) > 0 else None
			t = cell_of(fr[1], True) if len(fr) > 1 else None
			cs = [x for x in (cell_of(c) for c in fr[2:]) if x is not None]
			frames.append({"u": u, "t": t, "c": cs})
		while frames and not frames[-1]["c"] and frames[-1]["u"] == (frames[-2]["u"] if len(frames) > 1 else None) \
				and frames[-1]["t"] == (frames[-2]["t"] if len(frames) > 1 else None) and len(frames) > 1:
			frames.pop()
		timing = []
		for t in a.get("timing") or []:
			g = t.get
			ent = {"f": g("frame") or 0, "type": g("timingType") or 0}
			if g("name"):
				ent["name"] = g("name")
			for k, src in (("dur", "duration"), ("x", "bgX"), ("y", "bgY"), ("op", "opacity"), ("vol", "volume"), ("pitch", "pitch")):
				if g(src) is not None:
					ent[k] = g(src)
			if g("colorAlpha"):
				ent["col"] = [g("colorRed") or 0, g("colorGreen") or 0, g("colorBlue") or 0, g("colorAlpha")]
			if g("flashScope"):
				ent["flash"] = g("flashScope")
				ent["fcol"] = color_of(g("flashColor"))
				ent["fdur"] = g("flashDuration") or 5
			timing.append(ent)
		gfx = a.get("graphic") or ""
		sheets = []
		if gfx:
			sheets.append(gfx if gfx.lower().endswith(".png") else gfx + ".png")
		for t in timing:
			if t["type"] in (1, 3) and t.get("name"):
				n = t["name"]
				sheets.append(n if n.lower().endswith(".png") else n + ".png")
		real = []
		for s in sheets:
			hit = graphics.get(s.lower())
			if hit:
				real.append(hit)
				used.add(hit)
			else:
				missing.add(s)
		graphic = real[0] if gfx and real else ""
		for t in timing:
			if t["type"] in (1, 3) and t.get("name"):
				n = t["name"] if t["name"].lower().endswith(".png") else t["name"] + ".png"
				t["name"] = graphics.get(n.lower(), n)
		fname = safe(name) + ".json"
		if fname in {v["file"] for v in index.values()}:
			fname = safe(name) + "_%d.json" % len(index)
		ncells = max((len(f["c"]) for f in frames), default=0)
		impact, self_only = impact_of(frames)
		rec = {"name": name, "graphic": graphic, "hue": a.get("hue") or 0, "position": a.get("position") or 0,
			"fps": 20, "impact": impact, "self": self_only, "frames": frames, "timing": timing}
		with open(os.path.join(OUT_DIR, fname), "w", encoding="utf-8") as fh:
			json.dump(rec, fh, separators=(",", ":"))
		bgs = sorted({t["name"] for t in timing if t["type"] in (1, 3) and t.get("name")})
		index[name] = {"file": fname, "graphic": graphic, "frames": len(frames), "max_cells": ncells,
			"position": rec["position"], "impact": impact, "self": self_only, "section": section, "bg": bgs, "se": [t["name"] for t in timing if t["type"] == 0 and t.get("name")][:3]}
	for f in os.listdir(IMG_DIR):
		if f.lower().endswith(".png") and f not in used:
			os.remove(os.path.join(IMG_DIR, f))
	for f in used:
		dst = os.path.join(IMG_DIR, f)
		if not os.path.exists(dst):
			shutil.copy2(os.path.join(gdir, f), dst)
	with open(os.path.join(ROOT, "Attack_Animation_Data", "pack_anim_index.json"), "w", encoding="utf-8") as fh:
		json.dump(index, fh, indent=0, ensure_ascii=False, sort_keys=True)
	# catalogue
	groups = {}
	for n in index:
		key = index[n]["section"] if n.startswith(("Move:", "OppMove:")) else (n.split(":")[0] if ":" in n else "Extra (multi-hit / charging / variants)")
		if n.startswith("OppMove:"):
			key = "Opp versions"
		groups.setdefault(key, []).append(n)
	lines = ["Gen 9 Move Animation Project — %d animations, %d sheets used, %d missing sheets" % (len(index), len(used), len(missing)), ""]
	for p in sorted(groups):
		lines.append("== %s (%d)" % (p, len(groups[p])))
		for n in sorted(groups[p]):
			r = index[n]
			lines.append("  %-40s %3d fr  %-34s %s" % (n.split(":", 1)[1] if ":" in n else n, r["frames"], r["graphic"], (" bg:" + ",".join(r["bg"])) if r["bg"] else ""))
		lines.append("")
	if missing:
		lines.append("MISSING SHEETS: " + ", ".join(sorted(missing)))
	with open(os.path.join(ROOT, "Attack_Animation_Data", "pack_anim_catalogue.txt"), "w", encoding="utf-8") as fh:
		fh.write("\n".join(lines))
	print("anims", len(index), "sheets", len(used), "missing", sorted(missing)[:20])


if __name__ == "__main__":
	main(sys.argv[1])
