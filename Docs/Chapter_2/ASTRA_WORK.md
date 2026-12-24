# Astra: everything you can see

Pokemon TCG Legacy is a private, free, single-player fan game in Godot 4.6.1. "Olly" owns it. Claude works on it at the same time.

**From 24 December 2026 you do all the pictures: cards, packs, boxes and maps.** Claude does everything else (decks, card effects, people, dialogue, scripts, story, testing), including what was left on your old list.
This file is all you need: don't spend usage on re-reading the plan, the brief or the old part of `ASTRA_PROGRESS.md`. The files Claude works from are `CONTENT_RULES.md` and `CLAUDE_WORK.md`.

## 1. What Olly wants

- **Cards:** finish the VS set, then a last look over Southern Islands.
- **Packs and starter decks:** new artwork for every one of them. Same idea as now, made out of what we already have, but much better. The official theme decks stay as they are.
- **Maps:** the layouts are fine. The **looks** are your job: polished, realistic, human, lived in. The city and every room should feel like people live and work there.
  **Every shop, cafe, restaurant and hut is its own place.** Nobody should be able to tell that two rooms came out of the same tile set. Different floor, walls, counter, lighting, furniture, room shape and mess in each one.
- It still has to look like one game: Pokemon Gen 4/5 pixel art for the maps, like Celeste Harbour, and the real Wizards-era cards and packs for the rest.

## 2. Nothing on Olly's screen

Olly plays games on the main monitor while you work. Nothing of yours may open there, make a sound or take the keyboard, not even for a second.

- Start Godot only like this, for everything, with a window or without: `python Scripts/Utilities/quiet_run.py <Godot arguments>`. It runs muted on a desktop nobody sees, at low priority, and saves pictures as usual. It adds `--path` itself.
- One Godot at a time. No editor, no image viewer, no browser window. If something can't run hidden, put it on monitor 2 (left edge at x 1133, top at y -1080), never on the main one.

## 3. First, tidy up the old chat

1. Your folder holds eight leader decks that were never committed: `Curtain Call`, `Dragon's Den`, `Hive Mind`, `Iron Lighthouse`, `Milk Money`, `The Long Winter`, `Violet Skies`, `Waterfall Training`, in `NPC_and_Opponent_Data/Opponent_Deck_Data/`.
   Claude has copied them into `main` and finishes them. Delete those eight files from your folder and throw away any other uncommitted change.
2. `git fetch`, then merge `origin/main` into `astra`.
3. Your card and pack scripts are in `Scripts/Utilities/Card_Maker/` now, and their layer pictures in `D:\PKM TCG LEGACY\Card Maker\layers`. Run them in the project folder with `NODE_PATH` set to `node_modules` in your old temp folder
   (`C:\Users\Olly9\AppData\Local\Temp\AstraCh2-5fc715f1`).

## 4. Job 1: the VS cards, then Southern Islands

- 142 cards (141 and the secret Rocket's Tyranitar). **All the data is in `Card_Set_Data/vs1.json`, 1 to 142.** Claude is writing the effects from it: draw what it says and don't change it. A mistake in it goes under "For Claude".
- **1 to 52 are drawn. Do 53 to 102 and 142 next:** `cardsvs.cjs FROM TO`, with the source pictures in `vsrc.json`. Then **103 to 129, the Technical Machines, and 130 to 141, the Trainers.** They need a Trainer layout in the same frame: title bar,
  picture, rule text, and for a Technical Machine its attack with the Energy cost. 32 of them have no source picture yet: pick art from our own library that suits the card.
- Pictures go in `Image_Assets/Card_Image_Library/vs1/Large/vs1-N.webp`, 600 x 825, quality 90. All words are real type, sharp, spelled as in the data. No drawn foil: the game adds it.
- Draw the set's symbol too: `icon_vs1.png` and `color_icon_vs1.png` in `Image_Assets/Icons/Set_Icons`, the same sizes as `icon_si1.png` and `color_icon_si1.png`.
- **Look at eight side by side with real `neo1` cards before you run the rest.** They should pass as printed cards at arm's length.
- Then the 18 `si1` cards: put them next to `neo1` too and fix whatever looks cheaper. Nothing to redo if nothing does.
- Push after 102, after 129 and at the end: Claude is waiting for them to open the Neo Tournament.
- If a card is ever drawn again: `printed` and `printed_rules` in `vs1.json` are the words on the picture, `text` and `rules` the longer wording the game works with.

## 5. Job 2: packs and starter decks

**All 49 pictures in `Image_Assets/Packs`, replaced under the same names.** `.webp`, quality 92, 914 x 1452, transparent outside the pack. The old ones, full size, are in `D:\PKM TCG LEGACY\Backups\Pack art before 24 December 2026`: cut the Pokemon
logo, the set logos and anything else you need out of those.

| Files | On them now, and it stays | What's wrong with it |
|---|---|---|
| `base1_a` to `_c` | Charizard, Venusaur, Blastoise on deep blue | Cut-outs on a flat colour, blurry beams |
| `base2_a` to `_c` | Flareon, Scyther, Wigglytuff, Jungle green | Pale and empty, no jungle in it |
| `base3_a` to `_c` | Zapdos, Aerodactyl, Lapras breaking out of stone | The hole is a flat black star |
| `base5_a` to `_c` | Jessie and James, Giovanni, a Rocket on black | A picture strip on an empty pack |
| `bonus1_a` to `_c` | The three starters in black and white: the bonus pack | Hard, jagged cut-outs |
| `gym1_a` to `_d`, `gym2_a` to `_d` | One gym leader each, stadium and rays | Smudged edges, the stadium cuts through them |
| `neo1` to `neo4`, `si1`, `vs1`, `_a` to `_c` | One Pokemon each (a Johto leader on VS) | One template in six colours. The VS ones are pixel sprites on a plain oval |
| `starter1_a` | The three starters on black: the starter pack | Three cut-outs in a pile |
| `starterdeck1_a` to `_d` | Fire Shock, Grass Psy, Water Fight, and the plain Starter Deck | A flat lilac square |
| `starterdeck2_a` to `_c` | Typhlosion, Feraligatr, Meganium: the Neo starter decks | The booster template again |

- **Same Pokemon, same person, same set colours and logo, a far better picture.** A real booster: crimped ends, soft creases in the foil, a sheen that follows the light, a painted background out of that set's own card art, the Pokemon lit by it and
  breaking out of its frame, a shadow under the logo. Every set gets its own composition, and its three designs belong together.
- **Starter decks are boxes, not foil:** the front of a card box with its lid, a label with the deck's name and types, "60-card deck", the starter filling the front.
- Use what we have: the card pictures in `Image_Assets/Card_Image_Library` (600 x 825), the trainers in `Image_Assets/Character_Sprites`, the old packs, `D:\PKM TCG LEGACY`. Small art never gets blown up into mush or pixels.
- **The top 11 % of a pack is torn off when it is opened.** Keep the logo below that line. Leave `Image_Assets/Theme_Decks` alone.
- Look at all 49 on one sheet, then at a few in the shop:
  `python Scripts/Utilities/quiet_run.py res://Scenes/Autotest/Dev_Check.tscn -- --window=1920x1080 --map=Card_Mart --day=2 --time=Afternoon --unlock=base2,base3 "--keys=wait1,menu:Pack_Purchase,wait2,shot" --out=FOLDER`

## 6. Job 3: the maps

Every map was rebuilt on the night of 23 December, after you last touched them, and they are a good base now. **Look at them in `main` before you change anything.** Keep: the scale, the doors, the markers, the streets you can walk,
the lights at night, the tram, the viaduct train, the fountain, the signs you can read, the Pokemon asleep on the roofs. Take it from tidy to beautiful.

**Celeste Harbour, Verdant Forest, the Gym Plaza, the Windmill and every room that belongs to them are Olly's own. Never touch them.** They are the standard: look at `Cafe`, `Hotel`, `TownHall` and `Fish_Shop` for how
different two rooms can be.

### In this order

Finish one, check it, push it, then start the next.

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

**Last of all, the 90 visitors** (`In_Battle_Sprites/SilverGuest_01` to `_90`, `.webp`, 160 x 160): they stand in only two poses and all hold a ball. Give them the thing they do for a living and a pose of their own (a tray, a rope, a
camera, a pram, folded arms, a fishing rod over the shoulder), going by their names and lines in `Characters/Port_Silver.json`. Same face, hair, clothes and size, so they still match their walking and talking pictures.

**What makes a place feel real:** uneven spacing, things in use rather than on show, wear where people walk, one odd detail per room, light with a reason (a lamp, a window, a screen), shadows under everything, corners that
aren't all pot plants. A few small things that move: a clock, a fish tank, steam, a flag, a fan. Movement is smooth and subtle.

### What must stay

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

### How they are made

- They come out of `Scripts/Utilities/Room_Builder/` (Python): rooms from `room_kit.py` and `rooms_*.py`, the outdoor maps from `town_kit.py` and `map_*.py`. **That folder is yours now**: change it, extend it, or build a map another way if it looks better.
  A map that no longer comes from a script loses its script, so nobody builds over your work.
  `python -B Scripts/Utilities/Room_Builder/build_rooms.py --look FOLDER NAME` draws one without touching the game; without `--look` it writes the scene, tile sheet, collision, doors, lights, markers and signs. Then import:
  `python Scripts/Utilities/quiet_run.py --headless --import`.
- **Yours to edit:** the scenes and small map scripts of the maps above, the pictures of jobs 1 and 2, `Image_Assets/Map_Sheets`, `Map_Objects` and `Map_Maps`, their own blocks in `Map_Data/Interactables_Data.json`, the `TOWN_KIT` list in `World_Tile_FX.gd` (it comes from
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

## 7. Check it, then push it

`APPDATA` must point into your temp folder before you start the game, or `Dev_Check` refuses (that keeps Olly's save safe).

1. New or changed pictures: `python Scripts/Utilities/quiet_run.py --headless --import` first.
2. A map, by day and by night: `python Scripts/Utilities/quiet_run.py res://Scenes/Autotest/Dev_Check.tscn -- --map=NAME --day=2 --time=Afternoon --set=region:silver,silver_stage:returned --out=FOLDER`
   (then `--time=Night`; `--at=x,y --zoom=3` for a close-up).
3. The same map with `--headless` before the scene and `--walk` at the end: no `CAN'T TALK`, `CAN'T READ` or `UNREACHABLE` line, and no way off the map in the picture it saves.
4. `py -3 -I Scripts/Utilities/content_check.py`: 0 errors.
5. Commit, `git fetch`, merge `origin/main`, then `git push origin astra:main`. If it is refused, merge again and retry. Never force push, never rebase.

Claude replays the whole story and every door after each push, so you needn't.

## 8. Working on half a week's usage

- Cards, then packs, then maps. Inside each job, finish one batch or one map and push it before the next. If your usage runs out, everything pushed still counts.
- No decks, no matches, no effects or people work, no long reports. In `ASTRA_PROGRESS.md` start a new part called "Pictures", with one line for each finished batch or map and a "For Claude" list.
- You work in `C:\Pokemon TCG Legacy Astra` on branch `astra`. Never edit `C:\Pokemon TCG Legacy`: Claude and Olly use it live.
- Don't stop to ask. Pick what looks best and carry on.
