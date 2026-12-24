# Astra: the maps

Pokemon TCG Legacy is a private, free, single-player fan game in Godot 4.6.1. "Olly" owns it. Claude works on it at the same time.

**From 24 December 2026 you do one thing: make every new map look wonderful.** Claude does everything else (decks, cards, people, dialogue, scripts, story, testing), including what was left on your old
list. This file is all you need: don't spend usage on re-reading the plan, the brief or the old part of `ASTRA_PROGRESS.md`. The files Claude works from are `CONTENT_RULES.md` and `CLAUDE_WORK.md`.

## 1. What Olly wants

- The layouts are fine. The **looks** are your job: polished, realistic, human, lived in. The city and every room should feel like people live and work there.
- **Every shop, cafe, restaurant and hut is its own place.** Nobody should be able to tell that two rooms came out of the same tile set. Different floor, walls, counter, lighting, furniture, room shape and
  mess in each one.
- It still has to look like one game: Pokemon Gen 4/5 pixel art, like Celeste Harbour.

## 2. Where it stands

Every map was rebuilt on the night of 23 December, after you last touched them, and they are a good base now. **Look at them in `main` before you change anything.** Keep: the scale, the doors, the markers, the streets you can walk,
the lights at night, the tram, the viaduct train, the fountain, the signs you can read, the Pokemon asleep on the roofs. Take it from tidy to beautiful.

**Celeste Harbour, Verdant Forest, the Gym Plaza, the Windmill and every room that belongs to them are Olly's own. Never touch them.** They are the standard: look at `Cafe`, `Hotel`, `TownHall` and `Fish_Shop` for how
different two rooms can be.

## 3. The maps, in this order

Finish one, check it, push it, then start the next. If your usage runs out, everything pushed still counts.

| # | Scene | What still looks like a test | Aim for (ideas, beat them if you can) |
|---|---|---|---|
| 1 | `Port_Silver` | A chessboard: 18 equal blocks, one road width, buildings standing alone in the middle of bare grey paving, ruler-straight coast, boats parked at random in the sea, the rock pools a rectangle of ovals | Districts you could name with your eyes shut. Terraces and shop fronts that touch, alleys, back yards, washing lines, bins, bikes, awnings, cafe tables, notice boards, cracks, puddles, kerbs, weeds. Each district its own ground (cobbles, brick, slabs, planks, tarmac). A working dock with rails, ropes, pallets, oil stains and ships tied up at the quay. A ragged shore with a sea wall, steps, seaweed and driftwood. Same streets and doors |
| 2 | `Port_Silver_Card_Mart` (Silver Cards) | A box with three equal counters and four equal shelves | A proper collector's shop: dark wood or slick modern, glass cabinets with spotlights, posters, a play table in use, stacked boxes behind the till |
| 3 | `Port_Silver_Restaurant` (Pier Nine) | Rows of the same table | A seafood place on the quay: open kitchen with steam, tiles, fish on ice, booths along the wall, candles, a view |
| 4 | `Port_Silver_Food_Hall` (Port Market) | Supermarket shelves in white space | A covered market: striped awnings, crates, hanging lamps, wet stone floor, stalls that each sell something else |
| 5 | `Port_Silver_Gift_Shop` (Keepsakes) | Two counters, a rug, shelves | An overstuffed little shop: patterned wallpaper, creaky boards, dolls on every surface, a ladder, a window display |
| 6 | `Port_Silver_Hotel` (The Silver Quay) | Furniture dotted round a beige hall | A seaside grand hotel: panelling, a staircase or gallery, a chandelier, a fireplace corner, a breakfast room that feels like a room |
| 7 | `Port_Silver_Station` | A big pale floor | Brick, iron and glass, a kiosk, pigeons, timetables, worn lines on the floor where people queue |
| 8 | `Port_Silver_Hotel_Corridor`, `_Hotel_Room`, `_Hotel_Room_Olly_Ellie`, `_Hotel_Room_Alexander` | The same bedroom three times | Three rooms that show who sleeps there: unpacked bags, Olly's rods and wet boots, Ellie's Eevee things, Alexander's cables, laptops and mugs |
| 9 | `Port_Silver_Flats` | A chequered hall | A shabby, loved lobby: post boxes, prams, bikes, a laundry with the machines going, a broken lift sign, somebody's plants |
| 10 | `Port_Silver_Town_Hall` (Neo League) | An office with a red rug | Civic pride: stone, columns, portraits, ticket queue, service windows |
| 11 | `Neo_Tournament_Reception`, `Neo_Tournament_Hall` | The gym hall recoloured | A modern arena: dark floor, light strips, big screens, raked stands, sponsor boards |
| 12 | `Train_Interior` | A blue room with tables | A real carriage: curved ceiling, seat rows, panels, lamps, the sea going past |
| 13 | `Southern_Island_Card_Hut`, `_Gift_Hut`, `_Bait_Hut`, `_Lodge` | One hut four times | Driftwood and shells; a surf shack; a working fisherman's shed with nets and tanks; a breezy beach house |
| 14 | `Southern_Island`, `Port_Silver_Lake` | Nearly there | A last coat: more variety on the ground, fewer things placed evenly, small stories (a sandcastle, a forgotten towel, a picnic) |
| 15 | Phone maps of 1 and 14 | Drawn from the old city | Redraw whatever changed (`phone_maps.py`) |

After that, go round again and fix whatever you like least. Goldridge waits until Olly says so.

**What makes a place feel real:** uneven spacing, things in use rather than on show, wear where people walk, one odd detail per room, light with a reason (a lamp, a window, a screen), shadows under everything, corners that
aren't all pot plants. A few small things that move: a clock, a fish tank, steam, a flag, a fan. Movement is smooth and subtle.

## 4. What must stay

**Scene names, and the doors between them.** Doors sit under `Door Areas` with `metadata/target_scene` and `metadata/spawn_side`. A door may move a little with its building.

**Marker2D nodes** at the scene root (cutscenes, travel and shops use them by name). Move them with the furniture, never rename or remove one:

- `Port_Silver`: `Station_Front`, `Hotel_Front`, `Rock_Pool_Olly`, `Rock_Pool_Ellie`, `Rock_Pool_Player`, `Docks_Alexander`, `Docks_Bill`, `Lake_Entrance`, `Burglar_Start`, `Burglar_Escape`, `Tower_Front`,
  `Silver_Meet`, `Gang_1` to `Gang_10` (the bikers' yard under the arches), `Gang_Street_1` to `Gang_Street_4`.
- `Port_Silver_Station`: `Train_Arrival`, `Station_Staff`, `Police_Officer`. `Port_Silver_Card_Mart`: `Deck_Seller`, `Pack_Seller`, `Card_Buyer`, `Ellie`.
- `Port_Silver_Hotel`: `Reception_Desk`, `Guest_Book`, `Lift`, `Guest_1` to `Guest_4`, `Mr_Smiht`, `Mum`, `Dad`, `Breakfast_Player`, `_Ellie`, `_Olly`, `_Alexander` (one table). Corridor: `Lift`. Player's room: `Bed`.
  Olly and Ellie's room: `Olly`, `Ellie`, `Visitor`.
- `Port_Silver_Restaurant`: `Server`, `Games_Champion`, `Table_Player`, `_Ellie`, `_Olly`, `_Alexander` (one table). `Port_Silver_Food_Hall`: `Food_Seller`. `Port_Silver_Gift_Shop`: `Gift_Seller`, `Doll_Seller`.
- `Port_Silver_Town_Hall`: `Registrar`, `Points_Shop`. `Port_Silver_Lake`: `Gang_1` to `Gang_4`.
- `Neo_Tournament_Reception`: `Desk`. `Neo_Tournament_Hall`: the eight leaders by name, `Announcer`, and `Seats` with its 30 seats.
- `Train_Interior`: `Player_Bag`, `Luggage_Rack`, `Thief_Enter`, `Thief_Exit`, `Seat_Player`, `_Ellie`, `_Olly`, `_Alexander`.
- `Southern_Island`: `Boat_Arrival`, `Boat_Captain`, `Kiosk`, `Points_Shop`, `Kahuna_Nanu`, `Kahuna_Hapu`, `Kahuna_Olivia`, `Fishing_Player`, `_Olly`, `_Ellie`. Huts: `Card_Seller`, `Gift_Seller`, `Bait_Seller`, `Bed`, `Pokemon_Bed`.

**Room to move.** Story scenes walk several people around these spots, so keep the floor open for about 100 px beside and below `Train_Arrival`, `Station_Front`, `Hotel_Front`, `Docks_Alexander`, `Docks_Bill` (and 180 px to its right),
`Rock_Pool_Olly`, `Silver_Meet`, `Tower_Front`, `Mum`, `Dad`, `Reception_Desk` and both tables for four, and a clear run from `Burglar_Start` to `Burglar_Escape`.

**People stand at fixed places too** (`"at": [x, y]` in `NPC_and_Opponent_Data/Characters/<map>.json`). About 150 people use the city: Claude is adding 114 of them today, all on spots that are in use now. Keep those spots walkable. When one is
really in your way, change only that person's `at` numbers, by hand, and nothing else in the file. The Pokemon asleep on the roofs have their spots in `NPC_and_Opponent_Data/Pokemon/Spawns/Port_Silver.json`: move them when
a roof moves. The train on the viaduct and the lake's fountain are placed in the two map scripts
(`Port_Silver.gd`, `Port_Silver_Lake.gd`).

**Fishing areas, readable signs and lights** keep their node structure (`FishingAreas`, `Interactables`, `LIGHTS`).

## 5. How the maps are made

- They come out of `Scripts/Utilities/Room_Builder/` (Python): rooms from `room_kit.py` and `rooms_*.py`, the outdoor maps from `town_kit.py` and `map_*.py`. **That folder is yours now**: change it, extend it, or build a map another way if it looks better.
  A map that no longer comes from a script loses its script, so nobody builds over your work.
  `python -B Scripts/Utilities/Room_Builder/build_rooms.py --look FOLDER NAME` draws one without touching the game; without `--look` it writes the scene, tile sheet, collision, doors, lights, markers and signs. Then import:
  `C:\Godot\Godot_v4.6.1-stable_win64_console.exe --headless --path . --import`.
- **Yours to edit:** the scenes and small map scripts of the maps above, `Image_Assets/Map_Sheets`, `Map_Objects` and `Map_Maps`, their own blocks in `Map_Data/Interactables_Data.json`, the `TOWN_KIT` list in `World_Tile_FX.gd` (it comes from
  `town_kit.fx_lines()` when trees, water or grass change) and the door pins of these maps in `World_Map.gd` (printed by `phone_maps.py`). **Everything else is Claude's.** Need something there? One line under "For Claude" in `ASTRA_PROGRESS.md`.
- **Art to draw from. Mix them, and draw your own where a place deserves it:** the LimeZu interiors in `C:\Users\Olly9\Downloads\PAID_FOR_INTERIORS` (26 themes; ready-made rooms to learn from in `6_Home_Designs`; animated things in
  `3_Animated_objects`), the other sheets in `C:\Users\Olly9\Downloads`, `D:\PKM TCG LEGACY\Unused Assets`, and `GEN3.5.png`, `GEN4.png`, `GEN4CUSTOM.png`, `GEN5BASIC.png`, `GEN5BUILDINGS.png` on the Desktop. Only open image files there, the rest is
  private. **LimeZu is paid for: finished rooms may be committed, its own sheets never.** Recolour freely, so the same chair isn't in two rooms.

**Scale, in game pixels (measured in Celeste Harbour).** One pixel of art is one pixel of the game. Art for a 32 x 32 grid is halved exactly, nearest neighbour, never by an in-between amount.

| Thing | Size | Thing | Size |
|---|---|---|---|
| Single bed | 32 x 55 | Stool | 12 x 14 |
| Table for two to four | 31 x 35 | Pot plant | 17 x 23 |
| Window | 30 x 20 | Door mat | 25 x 14 |
| Hotel lobby, whole room | 256 x 208 | House, from outside | about 70 x 80 |
| Palm tree | about 36 wide | Street lamp | about 44 tall |

- **A counter's solid part ends no lower than 30 px below its keeper's marker**, or the player can't reach them. One free tile in front.
- A readable sign's area stays 40 px away from anywhere somebody stands.
- The player walks in front of and behind tall things correctly. No seams, nothing walkable that leads nowhere, no way off the map.
- Draw everything in daylight: the game tints it for the time of day. Lamps, windows and screens get lights for the night. Small furniture in a huge room looks empty: make the room smaller.
- No picture over 4096 px. No text in pictures that a player should be able to read, except shop signs.

## 6. Check each map, then push it

1. Look at it by day and by night (this never opens on Olly's screen; `APPDATA` must point into your temp folder first, or it refuses):
   `<godot> --path . --position 10000,10000 --audio-driver Dummy res://Scenes/Autotest/Dev_Check.tscn -- --map=NAME --day=2 --time=Afternoon --set=region:silver,silver_stage:returned --out=FOLDER` (then `--time=Night`; `--at=x,y --zoom=3` for a close-up).
2. The same with `--headless` and `--walk`: no `CAN'T TALK`, `CAN'T READ` or `UNREACHABLE` line, and no way off the map in the picture it saves.
3. `py -3 -I Scripts/Utilities/content_check.py`: 0 errors.
4. Commit, `git fetch`, merge `origin/main`, then `git push origin astra:main`. If it is refused, merge again and retry. Never force push, never rebase.

Claude replays the whole story and every door after each push, so you needn't.

## 7. Working on half a week's usage

- One map at a time, start to finish, pushed before the next one.
- No decks, no matches, no card or people work, no long reports. In `ASTRA_PROGRESS.md` start a new part called "Maps", with one line for each finished map and a "For Claude" list.
- You work in `C:\Pokemon TCG Legacy Astra` on branch `astra`. Never edit `C:\Pokemon TCG Legacy`: Claude and Olly use it live.
- Don't stop to ask. Pick what looks best and carry on.
