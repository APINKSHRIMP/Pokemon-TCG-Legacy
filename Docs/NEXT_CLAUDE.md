# The next Claude: what to do

## Read first
1. `DECISIONS_2026-12-26.md`, all of it. Section 9 wins over the rest, the file wins over every older story document.
2. `Map_Pictures/NOTES.md`: Olly's notes on every map, word for word, next to the pictures they are about. Local only, not in git.
3. `HANDOVER.md` sections 2, 4 (which number is which map), 8 and 9, plus its picture commands.
4. Only when you reach Holon: `Map_Pictures/HOLON_CANVAS.md` (every word on Olly's canvas). **Do not open the canvas pictures with `read_asset`:** one of them costs over 100,000 tokens.

## Why the maps failed
Olly's complaint is nearly always the same: no thought in the layout. The builders scatter props, and many props are drawn in code (`interior_art.py`, `silver_detail.py`, `goldridge_art.py`) although real tiles exist. Patching the old
builders note by note will not fix that. Redesign each map; keep only what Olly praised.

Olly liked: the island's palm and beach layout, Port Silver's pink tree street as an idea, containers, the lake as a place, the late/soon/here board, the compass, cable car, waterfall, old mine, barred windows in the assay office, the aquarium and the
glass tunnel as ideas. Everything Olly called an "idea" needs a new picture, not a repair.

## Rules for every map and room
- **Celeste Harbour is the yardstick**, outside and inside (Hotel, TrainStation, Card_Mart, TownHall, Gym_Challenge_Hall). Look at them first; `Map_Maps/WorldMap1.png` shows how the town is laid out. Reuse their tiles, ropes, stands, platforms and icons.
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
1. **Two samples:** Southern Island (1) and the hotel lobby (10), redesigned from scratch by these rules. Look at your own pictures next to Celeste Harbour and at each of Olly's notes before you show anything. Put before and after on one page.
2. **While Olly looks at them,** do everything that needs no taste: DECISIONS sections 4 to 7 and 9 (chapters 1, 2 and 2.5, Bill and the Uplink, Mewtwo's Bench, deck ratings, rank 7 costume, VS packs without the Japanese words, `si1_b`/`si1_c` swapped,
   set order, Mr. Debug everywhere). Remove Silph Co. and everything in the "Goes" list, with its code, lines and art. Test it.
   Then stop until Olly has judged the samples.
3. The other maps, in the order of the notes: island huts and lodge, Port Silver, its rooms, the lake, the tournament, Goldridge. A page of pictures per group.
4. Always-on Stadiums and boss rules, then the EX League: hub and camp first, then desert, space, city, the Elite Four, the ending and the two players.
5. Holon.

Port Silver needs a real street plan: districts, streets that bend and end somewhere, calmer flats with fewer windows but the same size, a harbour with big cranes and one huge freight ship. Goldridge has to read as a town climbing a mountain.

## ChatGPT
Draws five sheets and nothing else, saved in `D:\PKM TCG LEGACY\From ChatGPT`: `1_harbour`, `2_goldridge`, `3_aquarium`, `4_arena`, `5_ex_league`. It never touches the project. Cut, shrink to the tile grid and match the colours yourself; use a piece only if it sits well
beside the real tiles. Do not wait for them: start with maps that don't need them. Scott, Glacia and Drake come from official or existing sprites, not from ChatGPT.

Leave `C:\Pokemon TCG Legacy Astra` alone: unsaved work, no longer needed, but Olly's to delete.

## Pictures from ChatGPT (29 December)
Olly keeps `2_goldridge`, `3_aquarium`, `4_arena` and `5_ex_league` (D:\PKM TCG LEGACY\From ChatGPT): the right view. From `1_harbour` only the low stone quay with its steps may be used: the ship and both cranes are drawn flat from the side. New ones are asked for in `NEXT_CHATGPT.md` (`1a_ship`, `1b_cranes`). The right view is `Image_Assets/Map_Objects/ssanne.png`: from above, the top of everything visible.
