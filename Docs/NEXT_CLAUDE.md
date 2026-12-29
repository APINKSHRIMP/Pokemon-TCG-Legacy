# The next Claude: what to do

## Read first
**`CHAPTERS_3_AND_4.md` is the current job (29 December): what Olly wants next, in which order, and what is newer than the decisions.**

0. `MAP_CHANGES_2026-12-29.md`: Olly's second round of map notes and the four jobs that come from them. It wins over the map notes below.
1. `DECISIONS_2026-12-26.md`, all of it. Section 9 wins over the rest, the file wins over every older story document.
2. `Map_Pictures/NOTES.md`: Olly's notes on every map, word for word, next to the pictures they are about. Local only, not in git.
3. `HANDOVER.md` sections 2, 4 (which number is which map), 8 and 9, plus its picture commands.
4. Only when you reach Holon: `Map_Pictures/HOLON_CANVAS.md` (every word on Olly's canvas). **Do not open the canvas pictures with `read_asset`:** one of them costs over 100,000 tokens.

## Why the maps failed
Olly's complaint is nearly always the same: no thought in the layout. The builders scatter props, and many props were drawn in code although real tiles exist. Patching the old
builders note by note will not fix that. Redesign each map; keep only what Olly praised.

Olly liked: the island's palm and beach layout, Port Silver's pink tree street as an idea, containers, the lake as a place, the late/soon/here board, the compass, cable car, waterfall, old mine, barred windows in the assay office, the aquarium and the
glass tunnel as ideas. Everything Olly called an "idea" needs a new picture, not a repair.

## Rules for every map and room
- **Celeste Harbour is the yardstick**, outside and inside (Hotel, TrainStation, Card_Mart, TownHall, Gym_Challenge_Hall). Look at them first; `Scripts/Utilities/Room_Builder/traced/Celeste_Island.png` shows how the town is laid out. Reuse their tiles, ropes, stands, platforms and icons.
- **Plan before you place:** what the place is for, where people walk, what stands where and why. Every object needs a reason and a neighbour (parasol with sunbeds, vending machine against a wall).
- **Real tiles only.** Sheets: `Image_Assets/Map_Sheets/Image_Sheets`, `Downloads/PAID_FOR_INTERIORS` (never into git), and the Gen 4, Gen 5 and Alola sheets on the Desktop and in Downloads (listed in `town_kit.py`). If something is missing, look for another tile, else leave it out.
- **Few things.** One lamp style per map, well apart and really bright at night. One paving style for paths, one for foundations. One sand texture. Two or three kinds of tree, no crowns on top of each other, shadows that fit.
- **No words** anywhere, inside or out, except where Celeste Harbour has them.
- People stand BEHIND their counter. People and jobs match (no swimmer behind a till).
- Exits: no black hole behind the mat. Paths reach the door. Roads lead somewhere. Bridges line up with paths.
- Cars only in car parks. Boats only at a proper dock you could step off.
- Hotel rooms are hotel rooms: the same simple furniture in each, bed under the window. Olly and Ellie share one bed.
- One building per plot: never put a building on top of another.
- Nothing floating, nothing block-coloured, no furniture in the middle of a floor that belongs against a wall.

## Order of work
1. **Done (29 December):** the two samples (island and hotel lobby, before and after in `Map_Pictures/Sample_1` to `Sample_3`), and everything that isn't a map: chapters 1, 2 and 2.5, Bill, Mewtwo, VS packs, set order, the two players' rules.
2. **Done (29 December):** Olly said yes to the style ("much much better as a general rule") and asked for two things to be watched everywhere: nobody cut in half by furniture, and shopkeepers well behind their desks.
3. **Done (29 December):** all the other maps of chapters 2 and 2.5, inside and out, with their phone maps. Pages of before and after: `Map_Pictures/After_29_December`. Olly's notes on them come first.
4. Always-on Stadiums and boss rules, then the EX League: hub and camp first, then desert, space, city, the Elite Four, the ending and the two players.
5. Holon.

Port Silver needs a real street plan: districts, streets that bend and end somewhere, calmer flats with fewer windows but the same size, a harbour with big cranes and one huge freight ship. Goldridge has to read as a town climbing a mountain.

## ChatGPT
Draws picture sheets and nothing else, in `D:\PKM TCG LEGACY\From ChatGPT`. Sheets 2 to 5, `1a_ship`, `1b_cranes` and 06 to 26 are made and have the right view; `1_harbour` doesn't (only its low stone quay may be used). Sheets 27 to 100 are ordered in `NEXT_CHATGPT.md`, 101 to 220 in `NEXT_CHATGPT_2.md`.
Cut them out of the magenta, shrink to the tile grid and match the colours; use a piece only if it sits well beside the real tiles. Scott, Glacia and Drake come from official or existing sprites, not from ChatGPT.

Leave `C:\Pokemon TCG Legacy Astra` alone: unsaved work, no longer needed, but Olly's to delete.

## Building and checking a map
Everything comes out of `Scripts/Utilities/Room_Builder` (`drawn.py` cuts the ChatGPT sheets, `halls.py` has the halls and stands, `city_kit.py` streets and lit windows, `rocks.py` cliffs, `town_kit.py` trees and water). Look first with `--look FOLDER`, then build, import, and run `Dev_Check` with `--walk` (can everything be reached?), `--people` (is anybody covered?) and the scenes with `--cutscene=ID --film`.
