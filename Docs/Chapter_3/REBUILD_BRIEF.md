# Rebuilding the maps of chapters 3 and 4 (and Port Silver's streets)

For a fresh agent that redoes the map(s) named in its task. The people, decks and story exist and stay; the MAP is what Olly turned down. Read this first, it wins over `AREA_BRIEF.md` (read there: "Hard rules", "The map", "Tools").

## What Olly said (30 December 2026)
- "All the new generated assets look 2x too big ... shrink them and put things closer together." "Huge thick black borders."
- "Holon onwards looks terrible. Good first draft for layout and vibe, needs massive improving."
- Layout and vibe of camp, old city, village and lake: OK. How they look: a mess.
- Desert: "too dense, filled with rubbish and decorations". Space: sizes, "too many random lamps".
- One runway in the whole EX League (the airfield's). The hub has no copies of the other areas in it any more. The airfield has no desert corner.
- Mirage Forest: great, but no ice cap; a plane that lands there needs a long, real runway.
- Crystal Island: "should be a remote, barely touched island full of crystals, way more trees and natural".
- Crystal Cave: "pretty sick". Crystals get a dull glow in their own colour; no crystals and no lamps on or in the black rock.
- Port Silver: straight, right-angled roads in a layout like now; no brick texture with a clear grid in the south; the rock pool an easy shape to fish in, with rocks half the size.
- Yardstick, always: **Celeste Harbour** (and Goldridge, which Olly liked).

## The size of things (measured)
A person is 16 x 26 px. Celeste's houses are 78 to 105 px wide with a door of 18 to 22 x 24 to 28.
- **Everything cut from a ChatGPT sheet becomes about 0.6 times as wide as it is now.** At that size `drawn()` gives one-pixel outlines like the real tiles; at the old size they are two or three pixels thick. Measure by the DOOR: 16 to 20 wide, 22 to 28 tall. A stall is about 44 to 50 wide, a tent 50 to 60, a small house 70 to 90, a big one 100 to 130, the one landmark of a map up to 200. A bench 26 to 30, a lamp 10 to 12 x 32 to 38, a tree 28 to 40, a rock 10 to 24, a fence post no taller than a person's chest.
- Look at every piece at 3x beside a person before you use it. Pink fringes left over from the sheet: clean them or take another piece.
- **The map shrinks along:** about 0.72 times as wide and tall as now (roughly 1300 to 1500 x 1150 to 1400), the places closer together, wide enough streets (48 to 80 px) for the people standing in them.

## What makes Celeste Harbour look good, and these maps not
1. **A plan.** Streets and squares lie straight and square to each other; buildings stand in rows with their feet on one line, along a street, facing it. Things are placed in groups with a reason, on both sides alike where it fits. Curves only for coasts, rivers and woods, and then drawn by hand-looking tile steps, not by a smooth ellipse.
2. **Clear edges.** A path has a kerb or a border tile. Grass meets sand, water meets land in a clean pixel edge with a light line and a darker one. No soft gradients, no blurred stains, no noise blotches on the ground.
3. **Quiet ground.** One calm grass, one calm paving, few colours. The texture never shouts louder than what stands on it. No visible squares repeating.
4. **Few kinds of thing.** One kind of lamp, one kind of bench, one kind of fence per map, a lamp only along a street in even steps (about every 130 to 160 px) or by a door. Not one single prop lying about on its own. If you can't say what it's for, it goes. Half as many props as now is a good start.
5. **Trees in belts.** Real rows, tightly overlapping, one or two kinds, same height, at the edges of the map and between places; a few single ones placed on purpose.
6. **Colours that belong together**: take them from the game's sheets, not neon.
7. Every edge of the map is closed by something natural and goes on behind it. Nothing cut in half, nothing floating, nobody hidden.

## What must keep working
- The map's name, its doors and where they lead, `Spot_*` and scene markers, everything the people, scenes, shops, `Small_Talk.json`, `Small_Scenes.json`, `NPC_and_Opponent_Data/Pokemon/Spawns` and `Living_Maps/<MAP>.json` use. Search the project for the map's name first and make a list. When a position moves, move it there as well. If a scene's place no longer exists, rework the scene so that it takes place somewhere sensible, with as little change as possible.
- People stand where it makes sense: at a table, by a stall, along the way, in a row. Never in a doorway, never in a narrow place, never overlapping (28 px apart at least).
- Scenes: people walk one straight line left or right and one straight line up or down. Leave the room for that. The player never talks.
- The rooms (tents, tombs, shops, lab ...) stay as they are unless your task says otherwise.
- The phone's picture of the map: redo it to fit (`phone_*.py`; run `phone_league.py` / `phone_holon.py` only if you are told to).

## How to work
1. Look: `Docs/Map_Pictures/Tour/01_*.png` to `09_*.png` (Celeste); the present map (`bash $S/look.sh MAP`), Olly's plans in the ChatGPT folder named for your area.
2. Write down the new plan (streets, squares, places, people) before you code. Rewrite the builder; delete what's no longer used.
3. Build, look at it whole and in quarters at full size, and at 3x in places, by day and by night. Be hard on it: put it beside a tour picture of Celeste. Would Olly, who turned down the last ones, keep it? Do at least three rounds of improving.
4. Then in the game: `imp.sh`, `shot.sh` (four places, day and night, with the people), `people.sh`, `walk.sh`, every scene of the map with `films.py`, `check.sh`. All without mistakes.

## Rules for working side by side
- Other agents are rebuilding other maps in this same folder. Touch only your own files. **Never** git commit, add, stash, checkout, reset, restore, rebase or push. No shared code (MapManager, ExLeague, `town_kit.py`, `city_kit.py`, `drawn.py` ...): put a needed change in your report. In shared data (`Small_Talk.json`, `Small_Scenes.json`) change only your map's entries, by exact text replacement at the moment you do it, never by dumping the whole file.
- At most **2** Godot runs at once. Every command under two minutes, long ones in the background, no `sleep` in the foreground, always `</dev/null` for scripts. Stop only what you started, by its id.
- Give your scratch files and run numbers your area's letter first (`LOOK=c_look.png`, run `c1`, folder `c_...`).
- `D:\PKM TCG LEGACY\From ChatGPT` and `C:\Pokemon TCG Legacy Astra`: read only. Nothing written in `C:\`'s root, never `> nul`. Real saves are never touched. In Downloads and on the Desktop open picture files only.
- Code: no prints, no comments about what used to be, nothing dead left behind.

## Report (under 250 words)
What the map looks like now, sizes, what was tested with what result, the paths of a whole day picture and a whole night picture, changes needed in shared code, anything not done. Plain and honest.
