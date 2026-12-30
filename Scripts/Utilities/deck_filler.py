"""Finishes a deck: from its Pokemon and its special cards to 60, with Trainers and Energy that suit them.

    fill(cards, name, "3 ex5-11+, 2 ex5-20, 2 ex2-88", sets) -> [{"count", "id"}]

"+" brings the evolution line along: a Stage 2 with one more Stage 1 and two more Basics, a Stage 1 with one more Basic. Earlier stages
come from the card's own set if it has them, else from the nearest one. The same name always gives the same deck.
"""
import random
import re

FULL, MOST = 60, 4
EX = re.compile(r"(ex\d+|np|pop\d)-")
# Trainers in the order in which a deck wants them: how many, and what for ("evolve", "stage2", "holon", "" = every deck).
WANTED = [("Rare Candy", 3, "stage2"), ("Professor Elm's Training Method", 3, "evolve"), ("Holon Transceiver", 3, "holon"), ("Holon Mentor", 3, "holon"), ("Celio's Network", 3, ""), ("Copycat", 3, ""),
          ("Dual Ball", 3, ""), ("Steven's Advice", 2, ""), ("Holon Researcher", 2, "holon"), ("Holon Adventurer", 2, "holon"), ("TV Reporter", 3, ""), ("Professor Birch", 2, ""), ("Mr. Stone's Project", 1, ""), ("Wally's Training", 2, "evolve"),
          ("Rare Candy", 1, "stage2"), ("Rare Candy", 2, "evolve"), ("Holon Scientist", 2, "holon"), ("Holon Lass", 1, "holon"), ("Castaway", 2, ""), ("Lanette's Net Search", 2, ""), ("Professor Oak's Research", 2, ""), ("Island Hermit", 2, "")]
EXTRAS = ["Switch", "Potion", "Energy Removal 2", "Pokémon Reversal", "Super Scoop Up", "Warp Point", "Great Ball", "Poké Ball", "Energy Switch", "Double Full Heal", "Oran Berry", "Energy Search", "Pow! Hand Extension",
          "Sitrus Berry", "Lum Berry", "Strength Charm", "Buffer Piece", "Energy Restore", "Mary's Request", "VS Seeker", "Holon Farmer", "Mysterious Shard", "Memory Berry", "Old Rod", "Windstorm", "Cessation Crystal", "Energy Recycle System", "Solid Rage"]
BASIC_ENERGY = {"Grass": "ex1-104", "Fighting": "ex1-105", "Water": "ex1-106", "Psychic": "ex1-107", "Fire": "ex1-108", "Lightning": "ex1-109"}
SPECIAL = {"Darkness": "Darkness Energy", "Metal": "Metal Energy"}
MIXED = ("Rainbow Energy", "Multi Energy", "δ Rainbow Energy")


def plain(name):
    """A Delta Species card counts as the Pokemon it is."""
    return name.replace(" \u03b4", "")


def number(card_id):
    found = re.match(r"ex(\d+)-", card_id)
    return int(found[1]) if found else 99


def is_pokemon(card):
    return card["supertype"].startswith("Pok")


class Deck:
    def __init__(self, cards, name, sets):
        self.cards, self.sets = cards, sets
        self.dice = random.Random(name)
        self.count = {}

    def named(self, name, near=None, any_set=False):
        found = [i for i, c in self.cards.items() if plain(c["name"]) == plain(name) and EX.match(i) and (any_set or not self.sets or i.split("-")[0] in self.sets)]
        return min(found, key=lambda i: (near is not None and i.split("-")[0] != near.split("-")[0], abs(number(i) - number(near)) if near else 0, i)) if found else None

    def total(self):
        return sum(self.count.values())

    def of_name(self, name):
        return sum(n for i, n in self.count.items() if plain(self.cards[i]["name"]) == plain(name))

    def add(self, card_id, many):
        many = min(many, FULL - self.total(), MOST - self.of_name(self.cards[card_id]["name"]))
        if many > 0:
            self.count[card_id] = self.count.get(card_id, 0) + many

    def line(self, card_id, many):
        before = self.cards[card_id].get("evolvesFrom")
        self.add(card_id, many)
        if not before:
            return
        lower = self.named(before, card_id) or self.named(before, card_id, True)
        if lower is None:
            raise SystemExit("%s: nobody to evolve from" % card_id)
        self.line(lower, many + 1 - self.of_name(before))

    def pokemon(self):
        return [(self.cards[i], n) for i, n in self.count.items() if is_pokemon(self.cards[i])]

    def energy(self):
        """How many, and of which types: by what the attacks cost, the evolved ones counting most."""
        need, dearest = {}, []
        for card, n in self.pokemon():
            weight = n * (1 if "Basic" in card["subtypes"] and not card["name"].endswith("ex") else 2)
            for attack in card.get("attacks", []):
                dearest.append(attack.get("convertedEnergyCost", 0))
                for kind in attack.get("cost", []):
                    if kind != "Colorless" and kind != "Free":
                        need[kind] = need.get(kind, 0) + weight
        have = sum(n for i, n in self.count.items() if self.cards[i]["supertype"] == "Energy")
        many = (15 if sum(dearest) / max(len(dearest), 1) < 1.9 else 17) - have
        kinds = {k: v for k, v in sorted(need.items(), key=lambda kv: -kv[1])[:3] if v >= sum(need.values()) * 0.12} or {next(iter(BASIC_ENERGY)): 1}
        for kind in SPECIAL:
            if kind in kinds and self.named(SPECIAL[kind]):
                before = self.total()
                self.add(self.named(SPECIAL[kind]), MOST)
                many -= self.total() - before
        plain = {k: v for k, v in kinds.items() if k in BASIC_ENERGY}
        if len(kinds) > 1:
            for name in MIXED:
                if self.named(name) and (len(plain) < len(kinds) or len(kinds) > 2):
                    before = self.total()
                    self.add(self.named(name), MOST)
                    many -= self.total() - before
                    break
        if not plain:
            plain = {self.dice.choice(["Fighting", "Psychic"]): 1}
        left = max(many, 0)
        for k, (kind, weight) in enumerate(plain.items()):
            share = left if k == len(plain) - 1 else max(3, round(many * weight / sum(plain.values())))
            share = min(share, left)
            self.count[BASIC_ENERGY[kind]] = self.count.get(BASIC_ENERGY[kind], 0) + share
            left -= share


def fill(cards, name, core, sets=None):
    deck = Deck(cards, name, sets)
    for many, card_id in (part.split() for part in core.replace("\n", ",").split(",") if part.strip()):
        if card_id.rstrip("+") not in cards:
            raise SystemExit("%s: no card %s" % (name, card_id))
        if card_id.endswith("+"):
            deck.line(card_id[:-1], int(many))
        elif card_id in BASIC_ENERGY.values():
            deck.count[card_id] = int(many)
        else:
            deck.add(card_id, int(many))
    deck.energy()
    stages = {s for card, _ in deck.pokemon() for s in card["subtypes"]}
    traits = {""} | ({"evolve"} if stages & {"Stage 1", "Stage 2"} else set()) | ({"stage2"} if "Stage 2" in stages else set())
    traits |= {"holon"} if sets else set()
    room = FULL - deck.total()
    helpers = round(room * 0.68)
    for wanted, many, trait in WANTED:
        card_id = deck.named(wanted) if trait in traits else None
        if card_id and helpers > 0:
            before = deck.total()
            deck.add(card_id, min(many, helpers))
            helpers -= deck.total() - before
    extras = [i for i in map(deck.named, EXTRAS) if i and (sets or "Holon" not in cards[i]["name"])]
    while deck.total() < FULL:
        deck.add(deck.dice.choice(extras), 2)
    return [{"count": n, "id": i} for i, n in deck.count.items() if n]
