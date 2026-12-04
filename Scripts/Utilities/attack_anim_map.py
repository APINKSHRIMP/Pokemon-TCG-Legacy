"""Build Attack_Animation_Data/attack_anim_map.json: every card attack -> a Gen 9 pack animation.

    py -3 -I Scripts/Utilities/attack_anim_map.py

Per-attack flags the old PMD builder derived from card text (choose / bench / status / sfx_len / element / react /
power) are frozen in attack_flags_legacy.json and merged in. Also writes attack_anim_meta.json (element colours,
hit sounds, Special Condition / heal / power / super-attack animations).
Order: attack name IS a game move (normalised) -> attack_anim_aliases.txt (hand-picked) -> type fallback.
Sound: the Gen 4 clip named after the chosen move (Audio/SFX/Attacks via sfx_manifest.json), else the
attack's own-name clip, else the clip the old PMD recipes gave it (attack_sfx_legacy.json), else a per-type default.
Writes attack_anim_report.txt (attacks grouped by animation + unused move animations).
"""
import glob
import json
import os
import re
import sys

sys.dont_write_bytecode = True
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DATA = os.path.join(ROOT, "Attack_Animation_Data")

TYPE_FALLBACK = {
	"Grass": "RAZORLEAF", "Fire": "EMBER", "Water": "WATERGUN", "Lightning": "THUNDERSHOCK",
	"Psychic": "CONFUSION", "Fighting": "KARATECHOP", "Darkness": "BITE", "Metal": "METALCLAW",
	"Colorless": "TACKLE", "Dragon": "DRAGONBREATH",
}
TYPE_SFX = {
	"Grass": "Razor Leaf", "Fire": "Ember", "Water": "Water Gun", "Lightning": "Thunder Shock",
	"Psychic": "Confusion", "Fighting": "Karate Chop", "Darkness": "Bite", "Metal": "Metal Claw",
	"Colorless": "Tackle", "Dragon": "Dragon Breath",
}
# Moves whose ID doesn't normalise to the Gen 4 clip name.
SFX_RENAME = {"VISEGRIP": "Vice Grip", "SOLARBEAM": "Solar Beam", "SMELLINGSALTS": "Smelling Salt",
	"HIGHJUMPKICK": "Hi Jump Kick", "FEINTATTACK": "Faint Attack", "SELFDESTRUCT": "Selfdestruct",
	"DOUBLESLAP": "Doubleslap", "THUNDERSHOCK": "Thundershock", "THUNDERPUNCH": "Thunderpunch",
	"DYNAMICPUNCH": "Dynamicpunch", "ANCIENTPOWER": "Ancientpower", "DRAGONBREATH": "Dragonbreath",
	"EXTREMESPEED": "Extremespeed", "SMOKESCREEN": "Smokescreen", "SONICBOOM": "Sonicboom",
	"POISONPOWDER": "Poisonpowder", "SOFTBOILED": "Softboiled", "BUBBLEBEAM": "Bubblebeam"}

# Element colours (hit flash / lingering tint) and the battle hit sounds -- carried over from the old PMD recipes.
ELEMENTS = {"normal": {"glow": "#ffffff", "flash": [3.0, 3.0, 3.0]}, "fire": {"glow": "#ffa050", "flash": [3.0, 1.9, 1.1], "linger": "#ff9060", "linger_mode": "fade", "linger_time": 0.9}, "water": {"glow": "#70b8ff", "flash": [1.7, 2.3, 3.0], "linger": "#90c8ff", "linger_mode": "fade", "linger_time": 0.6}, "electric": {"glow": "#fff070", "flash": [3.0, 3.0, 1.5], "linger": "#fff080", "linger_mode": "flicker", "linger_time": 0.8}, "grass": {"glow": "#90f070", "flash": [1.9, 3.0, 1.6], "linger": "#b0f0a0", "linger_mode": "fade", "linger_time": 0.5}, "ice": {"glow": "#b0f4ff", "flash": [2.2, 3.0, 3.0], "linger": "#a0e8ff", "linger_mode": "fade", "linger_time": 1.3}, "fighting": {"glow": "#ffb080", "flash": [3.0, 2.4, 2.0]}, "psychic": {"glow": "#ff90e0", "flash": [3.0, 1.9, 2.9], "linger": "#f4b0ff", "linger_mode": "pulse", "linger_time": 0.8}, "poison": {"glow": "#c080ff", "flash": [2.5, 1.5, 3.0], "linger": "#c890ff", "linger_mode": "pulse", "linger_time": 1.0}, "dark": {"glow": "#9070b0", "flash": [1.8, 1.5, 2.2], "linger": "#6a6a80", "linger_mode": "fade", "linger_time": 0.9}, "ghost": {"glow": "#a890ff", "flash": [2.0, 1.7, 3.0], "linger": "#9a8cd0", "linger_mode": "fade", "linger_time": 0.9}, "metal": {"glow": "#d8e0f8", "flash": [2.7, 2.9, 3.0], "linger": "#d0d8f0", "linger_mode": "fade", "linger_time": 0.4}, "dragon": {"glow": "#9090ff", "flash": [2.1, 2.1, 3.0], "linger": "#b0b0ff", "linger_mode": "fade", "linger_time": 0.6}, "flying": {"glow": "#e8f4ff", "flash": [3.0, 3.0, 3.0]}, "ground": {"glow": "#e0b070", "flash": [3.0, 2.5, 1.7], "linger": "#e0c090", "linger_mode": "fade", "linger_time": 0.5}, "rock": {"glow": "#d0b890", "flash": [2.8, 2.5, 2.0]}, "bug": {"glow": "#c0e850", "flash": [2.5, 3.0, 1.5]}, "fairy": {"glow": "#ffc0e8", "flash": [3.0, 2.3, 2.8], "linger": "#ffd0ec", "linger_mode": "fade", "linger_time": 0.6}, "heal": {"glow": "#90ffb0", "flash": [2.0, 3.0, 2.2]}, "sound": {"glow": "#ffe0b0", "flash": [3.0, 2.8, 2.4]}}
SOUNDS = {"hit": "Hit Normal Damage", "hit_weak": "Hit Super Effective", "hit_resist": "Hit Weak Not Very Effective", "bench": "Hit Normal Damage", "stat_up": "Stat Rise Up", "stat_down": "Stat Fall Down"}
# Special Conditions, heals and Pokemon Powers play these pack animations on the card.
STATUS_ANIMS = {"Poisoned": "Common:Poison", "Toxic": "Common:Toxic", "Burned": "Common:Burn",
	"Paralyzed": "Common:Paralysis", "Asleep": "Common:Sleep", "Confused": "Common:Confusion"}
STATUS_SFX = {"Poisoned": "Status Poisoned", "Toxic": "Status Poisoned", "Burned": "Status Burned",
	"Paralyzed": "Status Paralyzed", "Asleep": "Status Sleep", "Confused": "Status Confused"}
STATUS_ELEMENT = {"Poisoned": "poison", "Toxic": "poison", "Burned": "fire", "Paralyzed": "electric",
	"Asleep": "normal", "Confused": "psychic"}
SPECIAL_ANIMS = {"heal": "Common:HealthUp", "power": "Move:FOCUSENERGY", "power_sfx": "Focus Energy",
	"mega_windup": "Move:FOCUSENERGY", "mega_blast": "Move:EXPLOSION", "bench_default": "Move:POUND"}
# Moves that read as ice whatever the card's type.
ICE_MOVES = {"BLIZZARD", "ICEBEAM", "POWDERSNOW", "SHEERCOLD", "FREEZEDRY", "FROSTBREATH", "ICYWIND", "GLACIATE",
	"GLACIALLANCE", "ICICLECRASH", "ICICLESPEAR", "ICEHAMMER", "ICESHARD", "ICEFANG", "ICEPUNCH", "AURORABEAM",
	"AURORAVEIL", "FREEZINGGLARE", "FREEZESHOCK", "ICEBURN", "HAIL", "MIST", "AVALANCHE", "ICEBALL", "TRIPLEAXEL",
	"SUBZEROSLAMMER", "SNOWSCAPE", "CHILLYRECEPTION", "MOUNTAINGALE", "ICESPINNER"}
TYPE_ELEMENT = {"Grass": "grass", "Fire": "fire", "Water": "water", "Lightning": "electric", "Psychic": "psychic",
	"Fighting": "fighting", "Darkness": "dark", "Metal": "metal", "Colorless": "normal", "Dragon": "dragon"}


def norm(s):
	return re.sub(r"[^A-Z0-9]", "", s.upper().replace("É", "E"))


def main():
	idx = json.load(open(os.path.join(DATA, "pack_anim_index.json"), encoding="utf-8"))
	moves = {k[5:] for k in idx if k.startswith("Move:")}
	extras = {k for k in idx if not k.startswith(("Move:", "OppMove:", "Common:"))}
	sfx = json.load(open(os.path.join(DATA, "sfx_manifest.json"), encoding="utf-8"))
	sfx_by_norm = {norm(k): k for k in sfx if not k.endswith(" 1hit")}
	flags = json.load(open(os.path.join(DATA, "attack_flags_legacy.json"), encoding="utf-8"))
	legacy_path = os.path.join(DATA, "attack_sfx_legacy.json")
	legacy = json.load(open(legacy_path, encoding="utf-8")) if os.path.exists(legacy_path) else {}
	aliases = {}
	for ln in open(os.path.join(DATA, "attack_anim_aliases.txt"), encoding="utf-8"):
		ln = ln.strip()
		if ln and not ln.startswith("#") and "=" in ln:
			a, m = ln.rsplit("=", 1)
			aliases[a.strip()] = m.strip()
	bad = {a: m for a, m in aliases.items() if m not in moves}
	if bad:
		sys.exit("Unknown move ids in aliases: %s" % bad)
	attacks = {}
	for f in sorted(glob.glob(os.path.join(ROOT, "Card_Set_Data", "*.json"))):
		d = json.load(open(f, encoding="utf-8"))
		cards = d if isinstance(d, list) else d.get("cards", d.get("data", []))
		for c in cards:
			for a in c.get("attacks") or []:
				r = attacks.setdefault(a["name"], {"types": {}, "dmg": False, "cost": 0})
				for t in c.get("types") or []:
					r["types"][t] = r["types"].get(t, 0) + 1
				if (a.get("damage") or "").strip():
					r["dmg"] = True
				r["cost"] = max(r["cost"], len(a.get("cost") or []))
	out = {}
	how_count = {}
	for name, r in sorted(attacks.items()):
		typ = max(r["types"], key=r["types"].get) if r["types"] else "Colorless"
		if norm(name) in moves:
			mv, how = norm(name), "move"
		elif name in aliases:
			mv, how = aliases[name], "alias"
		else:
			mv, how = TYPE_FALLBACK.get(typ, "TACKLE"), "fallback"
		how_count[how] = how_count.get(how, 0) + 1
		ent = {"anim": "Move:" + mv, "move": mv, "how": how, "type": typ, "dmg": r["dmg"], "cost": r["cost"]}
		ent.update(flags.get(name, {}))   # choose / bench / status / sfx_len / element / react / power...
		if mv in ICE_MOVES:
			ent["element"] = "ice"
		ent.setdefault("element", TYPE_ELEMENT.get(typ, "normal"))
		hits = sorted(k for k in extras if norm(k).startswith(mv) and re.search(r"hit \d+$", k, re.I)
			and not k.lower().startswith("opp"))
		if hits:
			ent["hits"] = hits
		clip = sfx_by_norm.get(norm(SFX_RENAME.get(mv, mv))) or sfx_by_norm.get(norm(name))
		if not clip and legacy.get(name) in sfx:
			clip = legacy[name]
		clip = clip or TYPE_SFX.get(typ, "Tackle")
		ent["sfx"] = clip
		out[name] = ent
	with open(os.path.join(DATA, "attack_anim_map.json"), "w", encoding="utf-8") as fh:
		json.dump(out, fh, indent=1, ensure_ascii=False, sort_keys=True)
	meta = {"elements": ELEMENTS, "sounds": SOUNDS, "status": STATUS_ANIMS, "status_sfx": STATUS_SFX,
		"status_element": STATUS_ELEMENT, "special": SPECIAL_ANIMS}
	with open(os.path.join(DATA, "attack_anim_meta.json"), "w", encoding="utf-8") as fh:
		json.dump(meta, fh, indent=1, ensure_ascii=False)
	# report
	groups = {}
	for a, e in out.items():
		groups.setdefault(e["move"], []).append(a)
	used = set(groups)
	lines = ["%d attacks -> %d different animations  (%s)" % (len(out), len(used), ", ".join("%s=%d" % kv for kv in sorted(how_count.items()))), ""]
	for mv in sorted(groups, key=lambda m: (-len(groups[m]), m)):
		lines.append("[%s] %d: %s" % (mv, len(groups[mv]), ", ".join(sorted(groups[mv]))))
	lines += ["", "Move animations not used by any attack (%d):" % len(moves - used), " ".join(sorted(moves - used))]
	open(os.path.join(DATA, "attack_anim_report.txt"), "w", encoding="utf-8").write("\n".join(lines))
	print(lines[0])


if __name__ == "__main__":
	main()
