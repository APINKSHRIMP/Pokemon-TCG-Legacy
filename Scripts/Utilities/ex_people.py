"""The people of the EX League and Holon out of one list for each map: sprites, coins, decks, who they are and where they stand.

    python Scripts/Utilities/ex_people.py EX_Hub [MAP ...] [--check] [--art]

Reads Docs/Chapter_3/People/<map>.json and writes, always from scratch, NPC_and_Opponent_Data/Characters/<map>.json, the decks,
the entries in All_NPC_Constant_Data.json (nobody else's are touched) and, where it is missing or with --art, the sprites and coins.
--check only looks for mistakes. Needs Pillow, numpy and the sprite kit on D:.

    {"map", "code": "Hub",                     sprites are Ex<code>_NN, coins "<coin> NN"
     "coin": "EX Hub", "emblems": ["ball"],    kinds from numbered_coins_build.emblem
     "area": "desert", "waves": [0, 4, 8],     whose wins count here (ExLeague.AREA_OF_MAP), and how many bring out wave 1, 2, 3 ...
     "effects": [...],                         match_effects of everybody here (an opponent's own come on top)
     "npcs": [...], "opponents": [...]}

Every person: name, look (a gold_guest_builder line) or sprite, colour, friendly, at (a marker, [x, y] or a list of markers), move,
says, and any key a Characters file knows (requires, times, reactions, lead_in, sitting ...). Nothing here goes by days: opponents are out from
morning to midnight, every day; npcs may keep to some `times` ("M,A").
A look's colours must exist in the kit (the check says so); "dots": "#ffe27a" puts a pattern on the shirt.
Npc: type, shop_id. Opponent: deck (its name), stars, prizes, music, sleeve, effects, wave (1 = there from the start), and one of
  cards  "4 ex1-44, 2 ex1-29 ..."  all 60
  core   "3 ex5-11+, 2 ex5-20, 2 ex2-88"  the Pokemon and whatever makes the deck special; "+" brings the card's own evolution line along,
         and deck_filler.py adds Trainers and Energy up to 60 ("sets" on the plan: the only sets those may come from)
"""
import json
import re
import sys
from pathlib import Path

import deck_filler
from shared_file import alone

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "Scripts/Utilities"), str(ROOT / "Scripts/Utilities/Room_Builder")]
DATA = ROOT / "NPC_and_Opponent_Data"
CONSTANTS = DATA / "All_NPC_Constant_Data.json"
SPRITES = ROOT / "Image_Assets/Character_Sprites"
LISTS = ROOT / "Docs/Chapter_3/People"
OUT = "M,A,E,N"
OURS = {"name", "look", "sprite", "colour", "friendly", "type", "shop_id", "deck", "cards", "stars", "prizes", "music", "coin", "effects", "wave", "core", "extra", "cash", "dots"}
STAFF_ORDER = ("at", "move", "says", "times", "requires")
MUSIC = {1: ["Easy_battle (PMDTD Beach Cave)", "Easy Battle 2 (PMDTD Foggy Forest)", "Laid Back Battle (Pinball Blue Field)"],
         2: ["Fun_battle (Pinball Red Field)", "Jolly_battle (Pinball Hi Score Screen)", "Calm Battle 2 (PMDTD Crystal Cave)", "Medium Battle 6 (PMDTD Cave and Side Path)"],
         3: ["Medium_battle 2 (PMDTD Amp Plains)", "Medium_Battle 3 (PMDX Thunderwave Cave)", "jazzy_battle (PTCG Grass Lightning Club)", "Medium Battle 5 (PMDX Mt Steel)"],
         4: ["Hard Battle 3 (PMDX Mt Blaze Peak)", "Tense Battle 2 (PMDX Buried Relic)", "Hard Battle 4 (PMDX Magma Cavern)"],
         5: ["Important_battle (PTCG2 GRs Challenge Cup)", "Serious Battle (PTCG2 GR Rises to Power)", "Gym Hero Battle 2 (PTCG Grand Master Battle)"]}


def cards_of(text):
    return [{"count": int(n), "id": i} for n, i in (part.split() for part in text.replace("\n", ",").split(",") if part.strip())]


class Library:
    def __init__(self):
        self.cards = {}
        for entry in json.loads((ROOT / "Card_Set_Data/Set_List.json").read_text(encoding="utf-8"))["set_list"]:
            self.cards.update({card["id"]: card for card in json.loads((ROOT / "Card_Set_Data" / (entry["set_id"] + ".json")).read_text(encoding="utf-8"))})

    def faults(self, deck):
        out, names, have = [], {}, set()
        for row in deck:
            card = self.cards.get(row["id"])
            if card is None:
                out.append("no card " + row["id"])
                continue
            have.add(deck_filler.plain(card["name"]))
            if not (card["supertype"] == "Energy" and "Basic" in card.get("subtypes", [])):
                names[deck_filler.plain(card["name"])] = names.get(deck_filler.plain(card["name"]), 0) + row["count"]
            if not re.match(r"(ex\d+|np|pop\d)-", row["id"]) and not (card["supertype"] == "Energy" and "Basic" in card.get("subtypes", [])):
                out.append("%s is no EX card" % row["id"])
        out += ["%d x %s" % (n, name) for name, n in names.items() if n > 4]
        total = sum(row["count"] for row in deck)
        if total != 60:
            out.append("%d cards" % total)
        basics = sum(r["count"] for r in deck if r["id"] in self.cards and self.cards[r["id"]]["supertype"].startswith("Pok") and "Basic" in self.cards[r["id"]].get("subtypes", []))
        fossils = sum(r["count"] for r in deck if "Fossil" in self.cards.get(r["id"], {}).get("name", ""))   # no fossil can start a match
        if basics < 4 or basics + fossils < 7:
            out.append("%d Basic Pokemon" % basics)
        for row in deck:
            before = self.cards.get(row["id"], {}).get("evolvesFrom")
            if before and deck_filler.plain(before) not in have and not any("Fossil" in n for n in have):
                out.append("%s without %s" % (row["id"], before))
        return out


def dress(look, dots=None):
    """(battle sprite, walking sheet), and what the kit hasn't got."""
    import gold_guest_builder as kit
    from PIL import Image
    faults, pictures = [], []
    parts = kit.layers(look, False)
    for words, path in zip(look.split("|")[1:3], (parts[2], parts[1])):
        kind, colour = kit.split(words)
        if colour and colour not in path.stem.lower():
            faults.append("no %s (only %s)" % (words, ", ".join(sorted(q.stem.split()[-1] for q in path.parent.glob("*.png")))))
        if colour == "beige" and look[0] == "f" and kind in ("formal", "classy", "evening"):
            faults.append("%s looks like skin" % words)
    if look.split("|")[1].startswith("beach") or look.split("|")[2].startswith("beach"):
        faults.append("too little on")
    if faults:
        return None, faults
    for walking, picture in ((False, kit.battle(look)), (True, kit.walk(look))):
        if dots:
            shirt = Image.open(kit.layers(look, walking)[2]).convert("RGBA")
            colour = tuple(int(dots[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
            step = 5 if not walking else 4
            for y in range(shirt.height):
                for x in range(shirt.width):
                    c = shirt.getpixel((x, y))
                    if c[3] and max(c[:3]) > 90 and (x + y * 2) % step == 0 and y % 2 == 0 and picture.getpixel((x, y)) == c:
                        picture.putpixel((x, y), colour)
        pictures.append(picture)
    return pictures, []


def put_in(text, section, name, entry):
    """The constants with one entry new or replaced, and every other byte as it was."""
    body = json.dumps(entry, ensure_ascii=False, indent=2).replace("\n", "\n    ")
    start = text.index('\n  "%s": {' % section)
    end = text.find("\n  }", start)
    old = re.compile(r'\n    %s: \{.*?\n    \}' % re.escape(json.dumps(name, ensure_ascii=False)), re.S)
    found = old.search(text, start, end)
    new = "\n    %s: %s" % (json.dumps(name, ensure_ascii=False), body)
    if found:
        return text[:found.start()] + new + text[found.end():]
    return text[:end] + "," + new + text[end:]


def come_out(row, wave, plan):
    """Later waves wait until enough people of the area have been beaten."""
    wins = plan.get("waves", [0])[wave - 1]
    if not wins:
        return
    wait = {"type": "area_wins", "area": plan["area"], "min": wins}
    also = row.get("requires")
    if isinstance(also, str):
        kind, what = also.split(": ")
        also = {"flag": {"type": "flag_set", "flag": what}, "beaten": {"type": "opponent_defeated", "target": what}, "scene": {"type": "scene", "scene": what}}[kind]
    row["requires"] = {"type": "all", "conditions": [also, wait]} if also else wait

COLOURS = set(re.findall(r'^\t"([a-z_]+)":\s+\{ "base"', (ROOT / "Scripts/Global_Scripts/Message_Box_Theme.gd").read_text(encoding="utf-8"), re.M)) - {"match"}


def build(name, check, art):
    plan = json.loads((LISTS / (name + ".json")).read_text(encoding="utf-8"))
    library, faults = Library(), []
    entries, known = [], json.loads(CONSTANTS.read_text(encoding="utf-8"))
    others = {}
    for path in LISTS.glob("*.json"):
        if path.stem != name:
            other = json.loads(path.read_text(encoding="utf-8"))
            others.update({p["name"]: path.stem for p in other.get("npcs", []) + other.get("opponents", [])})
    people = plan.get("npcs", []) + plan.get("opponents", [])
    names = [p["name"] for p in people]
    faults += ["%s twice" % n for n in set(names) if names.count(n) > 1]
    firsts = {n.split()[-1]: n for n in list(known["npcs"]) + list(known["opponents"]) if n not in names and n not in others}
    code, looks, sleeves = plan["code"], 0, 0
    out = {"map": name, "calendar": {"opens": 1, "authored_through": 1, "loop": {"from": 1, "period": 1}}, "npcs": {}, "opponents": {}}
    all_sleeves = sorted(q.stem for q in (ROOT / "Image_Assets/Sleeves").glob("*.webp"))
    number = 0
    for kind in ("npcs", "opponents"):
        for p in plan.get(kind, []):
            who = p["name"]
            if who.split()[-1] in firsts and "sprite" not in p and not p.get("again"):
                faults.append("%s: the name is %s's" % (who, firsts[who.split()[-1]]))
            if "look" in p:
                looks += 1
                p["sprite"] = "Ex%s_%02d" % (code, looks)
                if check or art or not (SPRITES / "In_Battle_Sprites" / (p["sprite"] + ".webp")).exists():
                    pictures, wrong = dress(p["look"], p.get("dots"))
                    faults += ["%s: %s" % (who, f) for f in wrong]
                    if not check and pictures:
                        for picture, folder in zip(pictures, ("In_Battle_Sprites", "Overworld_Sprites")):
                            picture.save(SPRITES / folder / (p["sprite"] + ".webp"), lossless=True)
            if p.get("colour", "grey") not in COLOURS:
                faults.append("%s: no message box is %s" % (who, p["colour"]))
            if who != "MR.DEBUG":
                entry = {"sprite": p["sprite"], "message_colour": p.get("colour", "grey"), "friendly_name": p.get("friendly", who.split()[-1])}
                if kind == "npcs":
                    if "type" in p:
                        entry["npc_type"] = p["type"]
                    if "shop_id" in p:
                        entry["shop_id"] = p["shop_id"]
                else:
                    number += 1
                    stars, prizes = p["stars"], p.get("prizes", 4)
                    coin = p.get("coin", "%s %02d" % (plan["coin"], number))
                    music = p.get("music") or MUSIC[stars][number % len(MUSIC[stars])]
                    entry = {"sprite": p["sprite"], "deck": p["deck"], "prize_cards": prizes, "coin_reward": coin, "stars": stars,
                             "cash_reward": str(p.get("cash", 100 + 25 * stars + 10 * prizes)), "message_colour": p.get("colour", "grey"), "music": music}
                    if "friendly" in p:
                        entry["friendly_name"] = p["friendly"]
                    deck = cards_of(p["cards"]) if "cards" in p else deck_filler.fill(library.cards, p["deck"], p["core"], plan.get("sets"))
                    faults += ["%s: %s" % (who, f) for f in library.faults(deck)]
                    owner = next((n for n, o in known["opponents"].items() if o.get("deck") == p["deck"] and n not in names), None)
                    if owner:
                        faults.append("%s: the deck %s is %s's" % (who, p["deck"], owner))
                    if not (ROOT / "Audio/BGM" / (music + ".ogg")).exists():
                        faults.append("%s: no music %s" % (who, music))
                    if not check:
                        (DATA / "Opponent_Deck_Data" / (p["deck"] + ".json")).write_text(json.dumps(deck, indent="\t"), encoding="utf-8", newline="\n")
                        picture = ROOT / "Image_Assets/Coins" / (coin + ".webp")
                        if "coin" not in p and (art or not picture.exists()):
                            import numbered_coins_build as mint
                            mint.coin(plan["coin"], number, plan["emblems"][number % len(plan["emblems"])], mint.METALS[(number * 3 + number // 10) % len(mint.METALS)])
                entry.update(p.get("extra", {}))
                entries.append((kind, who, entry))
            row = {k: p[k] for k in STAFF_ORDER if k in p}
            row.setdefault("move", "idle_down")
            if kind == "opponents":
                if isinstance(row["at"], str):
                    row["at"] = [row["at"]]
                row.setdefault("times", OUT)
                come_out(row, p.get("wave", 1), plan)
                sleeves += 1
                row["sleeve"] = p.get("sleeve", all_sleeves[(sleeves * 7 + sum(map(ord, code))) % len(all_sleeves)])
                effects = plan.get("effects", []) + p.get("effects", [])
                if effects:
                    row["match_effects"] = effects
                for word in ("meet", "repeat", "first_win", "rematch_win", "loss"):
                    if not p["says"].get(word):
                        faults.append("%s says nothing for %s" % (who, word))
            row.update({k: v for k, v in p.items() if k not in row and k not in OURS and k != "again"})
            out[kind][who] = row
    for f in faults:
        print("  !", f)
    print("%s: %d npcs, %d opponents, %d mistakes" % (name, len(plan.get("npcs", [])), len(plan.get("opponents", [])), len(faults)))
    if not check:
        with alone(CONSTANTS):   # another area's people may have gone in meanwhile
            text = CONSTANTS.read_text(encoding="utf-8")
            for kind, who, entry in entries:
                text = put_in(text, kind, who, entry)
            json.loads(text)
            CONSTANTS.write_text(text, encoding="utf-8", newline="\n")
        (DATA / "Characters" / (name + ".json")).write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    for map_name in [a for a in sys.argv[1:] if not a.startswith("--")]:
        build(map_name, "--check" in sys.argv, "--art" in sys.argv)
