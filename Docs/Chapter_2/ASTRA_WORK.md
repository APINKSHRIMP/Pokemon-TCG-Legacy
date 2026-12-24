# Astra: everything you can see

Pokemon TCG Legacy is a private, free, single-player fan game in Godot 4.6.1. "Olly" owns it. Claude works on it at the same time and does everything that isn't a picture (scripts, story scenes, people, decks, card effects, testing).
This file was rewritten on the afternoon of 24 December 2026 after Olly looked at your last round. It replaces everything you were told before. It is all you need.

> **NEW, 24 December, close to midnight: Port Silver is far too small. Olly: "All the building sizing is WHACK, the flats and everything are really really small. Bakushin tower looks about the right size. It's a large city, they're big tower buildings."
> This comes before every other job. The sizes are in section 5, "How big". It replaces every size you were given before.**

## 1. What Olly said about the last round

- **Packs: "terrible compared to mine".** One template in different colours is not what a set looks like. Each pack has to be **the real English booster of that set**, copied as closely as possible, in HD.
- **City: "too varied and wrong sizes".** Every building sheet got emptied onto the map. Homes should all look alike and stand behind walls; only real places get a special building.
- **Rooms:** they have to look human. Chairs face the wrong way.
- **VS cards:** they have to be **the official Japanese cards**, with the Japanese words taken off and English put on in the real card font.
- **Southern Islands:** the font is wrong. It has to look exactly like a real card.

The rule behind all of it: **copy the real thing first.** Don't invent a design when an official one exists, and never use a font that isn't on the real card.

## 2. Nothing on Olly's screen

Olly plays games on the main monitor while you work. Nothing of yours may open there, make a sound or take the keyboard, not even for a second.

- Start Godot only like this, for everything, with a window or without: `python Scripts/Utilities/quiet_run.py <Godot arguments>`. It runs muted on a desktop nobody sees, at low priority, and saves pictures as usual. It adds `--path` itself.
- One Godot at a time. No editor, no image viewer, no browser window. If something can't run hidden, put it on monitor 2 (left edge at x 1133, top at y -1080), never on the main one.

## 3. Before you start

`git fetch`, then merge `origin/main` into `astra`. Olly's own packs are back in the game until yours are better, so keep the versions from `main`. In your folder there is a stray `VS_Effects.gd.uid`: delete it.

## 4. Job 1: the packs, the real ones

**Claude makes the packs, boxes and bonus packs now (24 December, evening).** Leave `Image_Assets/Packs` as `origin/main` has it and don't push your own fronts. The rest of this section is only here for later sets.

**The new way: `D:\PKM TCG LEGACY\Card Maker\Pack kit`. Read `READ ME.txt` there first.** It has every official front straight, clean and in game size (914 x 1452), two finished examples to match, and the tools they were made with. The real front is the
bottom layer, so there is no background to draw any more. You lay the original artwork and the logos exactly on top and take off the line with the number of cards.

The artwork and the logos are in `D:\PKM TCG LEGACY\Card Maker\Original artwork` (`LIST.txt` says what is special). **Everything you need is on this PC. Don't search, download, generate or draw anything, and never type a logo or a set name yourself.**

**Take off:** the "11 additional game cards" (or "11 Tradable Game Cards") line, the "1st Edition" stamp, TM and (R), bar codes and small print. Nobody may see that something was there.

| Files | The official front |
|---|---|
| `base1_a`, `_b`, `_c` | Charizard, Venusaur, Blastoise |
| `base2_a`, `_b`, `_c` | Flareon, Scyther, Wigglytuff, with the Poke Ball and the "Jungle" plate |
| `base3_a`, `_b`, `_c` | Zapdos, Aerodactyl, Lapras, out of torn paper |
| `base5_a`, `_b`, `_c`, **new `_d`** | Jessie and James, Giovanni, Dark Gyarados, and the one with all of them |
| `gym1_a` to `_d` | Brock, Misty, Lt. Surge, Erika |
| `gym2_a` to `_d` | Koga, Sabrina, Blaine, Giovanni |
| `neo1_a`, `_b`, `_c`, **new `_d`** | Lugia, Typhlosion, Feraligatr, Meganium, on the silver ribbon |
| `neo2_a`, `_b`, `_c`, **new `_d`** | Umbreon, Scizor, Xatu, Smeargle, in front of the ruins |
| `neo3_a`, `_b`, `_c`, **new `_d`** | Entei, Suicune, Raikou, Misdreavus, in the blue hall |
| `neo4_a`, `_b`, `_c`, **new `_d`** | Celebi, Togetic, Noctowl, Tyranitar, with the light behind them |
| `vs1_a`, `_b`, `_c` | The Japanese packs: Will, Janine, Clair. Everything the same, with the English lettering from the folder (`Pokemon Card VS logo (English).png`, one half deck line each, `Leaders' Pokemon (English).png`). The line with the number of cards and the price goes |
| `starterdeck1_a` to `_d` | No booster: they are boxes. Copy the official 1999 deck boxes in `Image_Assets/Theme_Decks` (`base1_Brushfire`, `base1_Overgrowth`, `base1_Blackout`, `base1_2-Player Starter Set`) with our names: Fire Shock, Grass Psy, Water Fight, Starter Deck |
| `starterdeck2_a` to `_c` | The same with the official Neo boxes (`neo1_Hotfoot`, `neo1_Cold Fusion`): Typhlosion, Feraligatr, Meganium, and the names they have now |
| `si1_a` to `_c` | Never sold as boosters in English. Copy the real product: the Japanese "Tropical Island" and "Rainbow Island" packs and the English Southern Islands folder. The six pictures the cards are cut from and the Rainbow Island folder are in `Original artwork`, 4096 px wide |
| `bonus1_a` to `_c`, `starter1_a` | Olly's own ideas: your three new Base Set fronts in black and white with "Bonus Pack", and the three starters on one Base Set front with "Starter Pack" |

Format: `.webp`, quality 92, 914 x 1452, transparent outside the pack, with the real crimped ends. The top 11 % is torn off when a pack is opened: logo below that line. Leave `Image_Assets/Theme_Decks` alone.
**Finish Base Set and Neo Genesis first, put them next to the two examples, and go on only when they are just as good.** Then look at some in the shop:
`python Scripts/Utilities/quiet_run.py res://Scenes/Autotest/Dev_Check.tscn -- --window=1920x1080 --map=Card_Mart --day=2 --time=Afternoon --unlock=base2,base3 "--keys=wait1,menu:Pack_Purchase,wait2,shot" --out=FOLDER`

## 5. Job 2: Port Silver, planned like a real city

**Look at Celeste Harbour first (never change it): it already does this right.** Every home there is the same house with a red or a blue roof, each behind the same white wall. If you can't go in, the wooden gate is shut. Only the Town Hall, the station, the hotel
and the shops look different, because they are different.

1. **One set of tiles for homes, and only one.** Tall terraces and blocks of flats with the same bricks, windows, doors, roof and gutters. They differ in small things only: roof in two or
   three shades, curtains, balconies, plants, a satellite dish, washing.
2. **Homes stand behind a wall.** One low wall or railing round the whole row, with hedges, bins and bikes behind it and a closed gate or a locked entrance with a door panel. The player must see at once that people live there and that there is nothing to go into.
3. **Special buildings only for real places.** The bigger and finer the place, the bigger and finer the building.
4. **Everything else goes.** A building nobody can name comes off the map. It becomes part of the building next to it, or open space with a use: a car park, a playground, trees, seats, a market. Fewer buildings is better.
5. **One scale. Measure the door.** A person is 16 x 26 px, so a door is 16 to 20 px wide and 26 to 30 px tall, and one floor is 30 to 34 px. A grand entrance is two of those doors under a taller porch. If a building off a sheet has doors or windows of another size,
   rebuild it from its tiles. **Never stretch a building to make it bigger: add floors and add windows across.**

### How big

**Bakushin's tower is the yardstick: about 195 px wide and 365 px tall, 11 floors, and it fills its block from front to back.** The rest of the city has to look as if it belongs next to it. Now the flats are 205 px tall, the hotel 225, the Town Hall 170 and the card shop 95. That is a village.

| Building | Floors | Size (wide x tall) |
|---|---|---|
| Quayside Flats and the two blocks beside it | 11 to 13 | Three towers, 125 to 150 x 360 to 400 each |
| The Silver Quay hotel | 10 to 11, two lower wings with 6 to 7 | 450 or more x 350 |
| Terraces along the top row | 7 to 9 | 60 to 80 per house, joined, 240 to 300. They rise in front of the trees behind them, that's what makes a skyline |
| Silver Cards, gift shop, greengrocer, food hall, arcade | A shop at street level, 6 to 8 floors of flats or offices above it | 140 to 220 x 220 to 290. No low sheds in the middle of a city |
| Town Hall, Card Museum | 5 to 6 tall floors, a clock tower or a dome on top | 200 or more x 300 |
| Neo Cup arena | One huge hall | 380 or more x 280 |
| Station | One huge hall with an arched glass roof | 320 or more x 230 |
| Theatre, Pier Nine, Club Umbreon | 5 to 7, with a big lit front | 160 to 240 x 220 to 260 |
| Two or three office towers nobody can enter | 12 to 15, plain glass or concrete | 130 to 180 x 380 to 440. Put them where a block still looks empty |
| Warehouses at the docks, Harbour Office | Tall sheds, office with 5 floors | Sheds 160 x 130, office 150 x 200. Real cranes: 250 or more tall |

- **Every door stays exactly where it is.** A building grows upwards and sideways from its door, and covers the empty ground behind it.
- Nobody may end up hidden behind a tall building: people, signs and sleeping Pokemon that stood there move to its front or side (`at` numbers, `Spawns/Port_Silver.json`). `--walk` finds them.
- A tall building throws a shade on the ground beside it. Lower floors are darker, the roof has tanks, vents, aerials and lights. At night about half the windows are lit.
- Take a picture of the whole city when you're done and put your finger over Bakushin's tower. It should not be missed: the skyline has to work without it.

| Block (x, y in the map) | Now | Make it |
|---|---|---|
| x 355-780, y 260-495 | Three different houses | Tall terrace, walled |
| x 882-1438, y 260-495 | Five different houses | Terrace of town houses, walled |
| x 1553-1995, y 260-495 | Pond | Stays the park |
| x 2100-2525, y 260-495 | Greenhouse and beds | Stays, with a fence and a gate |
| x 2627-3197, y 260-495 | Six blue huts | Terrace of town houses, walled |
| x 3314-3735, y 260-495 | Two beach villas | End of the terrace, sea view, walled |
| x 355-780, y 595-990 | Quayside Flats between two other houses | Three matching towers of flats behind one wall. The middle one is Quayside Flats: open gate, door where it is now |
| x 882-1438, y 595-990 | The Silver Quay between a pool and a chapel, on glass bridges | One grand hotel: the pool and a dining wing are part of the same building |
| x 1553-1870, y 595-990 | Silver Cards, a yellow house, a car park | Silver Cards and its car park |
| x 2225-2525, y 595-990 | Town Hall and Card Museum | The two finest old buildings in the city, side by side |
| x 2627-3197, y 595-990 | Neo Cup between two other halls | The arena alone, with ticket booths, flags and queue barriers |
| x 3314-3735, y 595-990 | Bakushin tower | Stays, the tallest building |
| x 355-780, y 1110-1485 | The bikers' yard under the arches | Stays |
| x 882-1438, y 1110-1485 | Station and an orange house | The station, taxis, a bus stop |
| x 1553-1995, y 1110-1485 | Food hall, arcade, stalls, a green shop | The market: food hall, arcade and stalls that belong together |
| x 2100-2525, y 1110-1485 | Gifts, a greengrocer, a white dome | Two shops in one row, and a bandstand or playground instead of the dome |
| x 2627-3197, y 1110-1485 | Club, Pier Nine, a chapel, a blue garage, a court | Pier Nine and Club Umbreon as one evening street, and the court |
| x 3314-3735, y 1110-1485 | Theatre | Theatre with its garden |
| x 355-2300, y 1585-2010 | Docks: five sheds in five styles | One style of warehouse, the Harbour Office, containers in straight rows, cranes standing at the quay |

The signs, streets, tram, square, viaduct, rock pools and all the doors you can use stay where they are. When a home moves, the Pokemon asleep on its roof moves with it.

## 6. Job 3: rooms that people use

Before you call a room done, ask of every single thing: who uses it, from which side, and what do they look at?

**Chairs.** Someone sitting at a table faces the table; someone waiting faces what they are waiting for. A side-on chair has its **back away from the table**. These are wrong now:

- `Train_Interior`: all twelve chairs have their backs to the tables.
- `Neo_Tournament_Hall`: both rows along the side walls face the wall.
- `Port_Silver_Town_Hall`: all sixteen seats have their backs to the counters.
- `Port_Silver_Hotel_Room`: the chair next to the phone table faces the player, not the table.

Then go through every other chair, stool, sofa, bed, screen and till in chapter 2, indoors and outdoors.

**The rooms you already did are much better. What still looks wrong in them:**

- The side walls are still the old rooms' pale strips. Paint them like the back wall, with a clean corner.
- The same carpet with the gold border lies in nine rooms, the same cream counter in five and the same pot plant in nearly all. One each, at most.
- `Port_Silver_Hotel`: loose posts run across the wall and the windows (a balcony rail without a rail), the chandeliers hang in front of the hotel's name, the coffee stand blocks the fireplace, and there is one breakfast table for a whole hotel.
- `Port_Silver_Flats`: the stairs are a red escalator, there are zigzag lines on the floor, and six identical pictures hang over the washing machines.
- `Port_Silver_Food_Hall`: a carpet on a wet market floor. `Port_Silver_Restaurant`: the carpet looks like a runway.

**The train is done, and the view moves.** When you touch the carriage or the strips again, these have to stay:

- The glass is a real hole (fully see-through pixels) between y 24 and y 52. The camera stands still at zoom 4 with the whole carriage above the talking box.
- `Image_Assets/Map_Objects/Train_View/`: `.png`, 1024 x 64, daylight. `Sky`, `Sea`, `Shore`, `Near` repeat without a seam, `City` and `Station` pass once. **New: `Shore_Open_Lights`, `City_Open_Lights` and `Station_Open_Lights`** are the lit windows and
  lamps of those strips on nothing, same size and place. Redraw them with the strip, or the lights hang in the air after dark.
- `Station.png`: on the sign in the middle, the gap between PORT and SILVER stays at x 509. That is where the window post is when the train stands still.
- The same strips, the train, the bridge and the sea pass by in the train and boat crossings (`Travel_Crossing.gd`): `Image_Assets/Map_Objects/Train/` with `Train`, `Bridge`, `Sea_Backdrop`, `Sea_Gallop` and their `_Open_Lights`.
- The bags people take down from the rack are in `Map_Objects/Train_Bags/`, one colour each. The rack in the room has no bags painted on it.

**Rooms you haven't done yet, in this order:**

| Scene | Aim for |
|---|---|
| `Port_Silver_Town_Hall` (Neo League) | Stone, columns, portraits, ticket queue, service windows with the seats facing them |
| `Neo_Tournament_Reception`, `Neo_Tournament_Hall` | A modern arena, not the gym hall in another colour: dark floor, light strips, big screens, raked stands that look at the tables |
| `Southern_Island_Card_Hut`, `_Gift_Hut`, `_Bait_Hut`, `_Lodge` | Four different huts: driftwood and shells; a surf shack; a fisherman's shed with nets and tanks; a breezy beach house |
| `Southern_Island`, `Port_Silver_Lake` | A last coat: fewer things placed evenly, more variety on the ground, small stories |
| Phone maps of the city, the island and the lake | Redrawn from the new maps (`phone_maps.py`) |
| The 90 visitors (`In_Battle_Sprites/SilverGuest_01` to `_90`, `.webp`, 160 x 160) | They stand in two poses and all hold a ball. Give each the thing they do for a living and a pose of their own. Same face, hair, clothes and size |

**Celeste Harbour, Verdant Forest, the Gym Plaza, the Windmill and every room that belongs to them are Olly's own. Never touch them.**

## 7. Job 4: the cards

**Claude makes the VS and Southern Islands cards now (24 December, evening).** Don't touch `Image_Assets/Card_Image_Library/vs1` or `si1`. The rest of this section is only here for later sets.

### The font

Real Wizards cards are set in **Gill Sans and nothing else**. It is on this PC: `C:\Windows\Fonts\GIL_____.TTF` (regular), `GILB____.TTF` (bold), `GILI____.TTF` (italic), `GILBI___.TTF` (bold italic). Yours were in Calibri, Trebuchet and Franklin.
Measured on real cards at 600 x 825. "Width" means the letters are squeezed to that share of their normal width. A gap between two words in a title is 0.4 of the size. Lines of text are 1.14 x the size apart.

| Words | Style | Expedition layout (use it for VS) | Neo layout (use it for Southern Islands) |
|---|---|---|---|
| Name | Bold | 40.5 px, width 90 %, from x 80, baseline 71 | 40.5 px, width 87 %, spacing 1.3 px, from x 55, baseline 80 |
| HP number, then "HP" | Regular, then bold | 38 px, and 34 px at width 78 %, up to x 518, baseline 73 | 30 px at width 110 %, and 28 px at width 81 %, up to x 504, baseline 77 |
| "Basic Pokemon" | Bold italic | 15.5 px, up to x 577, baseline 99.5 | 15 px, up to x 540, baseline 91 |
| Line under the picture | Bold italic | 13 px, to fit | 18.5 px, width 98 %, centred on x 300, baseline 461 |
| Attack name | Bold | 34 px, width 84 %, spacing 0.8 px, from x 173 | 31 to 34 px, width 86 %, spacing 0.7 px; centred on x 290 when it has no text |
| Attack text, on the same line | Regular, brackets in italic | 27 px, or 19 px when it is long, width 97 % | 23.5 px, or smaller when it is long, width 98 %, from x 119 |
| Damage | Regular | 46.5 px, width 106 %, up to x 556 | 47.5 px, up to x 545 |
| weakness, resistance, retreat cost | Bold | 18 px, width 94 %, baseline 718 | 18 px, width 93 %, baseline 695.5 |
| Pokedex text | Bold italic | None | 16.5 px, width 97 %, from x 65, baselines 754 and 772.5 |
| Illus. and number | Bold | Leave the printed ones | 13.3 and 16 px, width 88 %, baseline 796.5 |
| Copyright line | Regular | Leave the printed one | 12.4 px, width 94 %, baseline 798 |
| Trainer: name, then text | Bold | 40 px, width 86 %, spacing 1.5 px, up to x 520, baseline 114; text 30 px, width 88 %, from x 107 | None |

**Prove it before you draw a card:** type the words of `neo1-37` and of `ecard1-76` with your settings and lay them over the real cards. Every letter has to land on its printed twin. If one doesn't, your settings are wrong, not the card.

### Pokemon VS, 142 cards

- **The official Japanese cards are in `D:\PKM TCG LEGACY\Card Maker\VS scans (official, Japanese)`, `1.jpg` to `142.jpg`** (593 x 834, clean, no watermark, from https://www.tcgcollector.com/sets/11283/pokemon-vs; 143 to 151 are the Energy cards). The pokecardex.com ones have a watermark, the pokellector.com
  ones are smaller.
- **Keep everything that is printed:** frame, picture, the leader's portrait, symbols, the VS sign, "(c) Pokemon", "Illus." and the number. Only the Japanese words and the "HP60" come off.
- **You don't need to paint or generate a background.** The print behind the words is the same on every card of a type. Lay all scans of one type exactly over each other and take the middle value of each pixel: the words vanish and the real background stays. Tried on the 18 Colorless
  cards, and it works. Take the pixels under the words from there. Only the little labels that every card has ("weakness" and so on) need a small fill.
- **Expedition is this same frame in English**, printed by Wizards a year later. `ecard1-76` shows how a Pokemon is set, `ecard1-139` a Trainer. Copy where the words go: attack name and text in one block, the Energy beside its middle, the damage on the right.
- **The words:** `text` and `rules` in `Card_Set_Data/vs1.json`, which is how Wizards wrote. Not `printed` and `printed_rules`. The line under the picture is the kind of Pokemon, length and weight, the way `neo1` writes it: feet and inches, pounds.
- 600 x 825, `.webp`, quality 90, in `Image_Assets/Card_Image_Library/vs1/Large/`.

### Southern Islands, 18 cards

- **The official English scans are in `D:\PKM TCG LEGACY\Card Maker\Southern Islands scans (official, English)`.** Twelve of them are perfect: 2, 3, 5, 6, 8, 9, 10, 12, 13, 15, 16, 18. **Put those back as they are.**
- Six are reverse holos nobody can read: 1 Mew, 4 Togepi, 7 Ledyba, 11 Marill, 14 Slowking, 17 Vileplume. Rebuild them to match the twelve: the picture out of the big clean paintings in `D:\PKM TCG LEGACY\Card Maker\Original artwork\si1 Southern Islands` (each card is a cut-out of one of them), frame line and symbols from their own scan, a clean background of that type out of real `neo1` cards (same trick as above), and all the words of
  the real card in the real font, including the line with length and weight, the level and the Pokedex number.
- Lay the 18 out together. If you can pick out the six, they aren't finished.

## 8. Maps: what must stay, and how they are made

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
- `Train_Interior`: `Luggage_Rack` and the seven bags on it (`Bag_Alexander`, `Bag_Passenger_4`, `Bag_Ellie`, `Bag_Passenger_Asleep`, `Bag_Player`, `Bag_Passenger_2`, `Bag_Olly`), `Thief_Enter`, `Thief_Exit`, `Door_Left`, `Door_Right`,
  `Seat_Player`, `_Ellie`, `_Olly`, `_Alexander`, `Passenger_1` to `_4`, `Passenger_Asleep`.
- `Southern_Island`: `Boat_Arrival`, `Boat_Captain`, `Kiosk`, `Points_Shop`, `Kahuna_Nanu`, `Kahuna_Hapu`, `Kahuna_Olivia`, `Fishing_Player`, `_Olly`, `_Ellie`. Huts: `Card_Seller`, `Gift_Seller`, `Bait_Seller`, `Bed`, `Pokemon_Bed`.

**Room to move.** Story scenes walk several people around these spots, so keep the floor open for about 100 px beside and below `Train_Arrival`, `Station_Front`, `Hotel_Front`, `Docks_Alexander`, `Docks_Bill` (and 180 px to its right),
`Rock_Pool_Olly`, `Silver_Meet`, `Tower_Front`, `Mum`, `Dad`, `Reception_Desk` and both tables for four, and a clear run from `Burglar_Start` to `Burglar_Escape`.

**People stand at fixed places too** (`"at": [x, y]` in `NPC_and_Opponent_Data/Characters/<map>.json`). About 150 people use the city. Keep those spots walkable. When one is
really in your way, change only that person's `at` numbers, by hand, and nothing else in the file. The Pokemon asleep on the roofs have their spots in `NPC_and_Opponent_Data/Pokemon/Spawns/Port_Silver.json`: move them when
a roof moves. The train on the viaduct and the lake's fountain are placed in the two map scripts
(`Port_Silver.gd`, `Port_Silver_Lake.gd`).

**Fishing areas, readable signs and lights** keep their node structure (`FishingAreas`, `Interactables`, `LIGHTS`).

### How they are made

- They come out of `Scripts/Utilities/Room_Builder/` (Python): rooms from `room_kit.py` and `rooms_*.py`, the outdoor maps from `town_kit.py` and `map_*.py`. **That folder is yours now**: change it, extend it, or build a map another way if it looks better.
  A map that no longer comes from a script loses its script, so nobody builds over your work.
  `python -B Scripts/Utilities/Room_Builder/build_rooms.py --look FOLDER NAME` draws one without touching the game; without `--look` it writes the scene, tile sheet, collision, doors, lights, markers and signs. Then import:
  `python Scripts/Utilities/quiet_run.py --headless --import`.
- **Yours to edit:** the scenes and small map scripts of the maps above, the packs and cards, `Image_Assets/Map_Sheets`, `Map_Objects` and `Map_Maps`, their own blocks in `Map_Data/Interactables_Data.json`, the `TOWN_KIT` list in `World_Tile_FX.gd` (it comes from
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

### Check it, then push it

`APPDATA` must point into your temp folder before you start the game, or `Dev_Check` refuses (that keeps Olly's save safe).

1. New or changed pictures: `python Scripts/Utilities/quiet_run.py --headless --import` first.
2. A map, by day and by night: `python Scripts/Utilities/quiet_run.py res://Scenes/Autotest/Dev_Check.tscn -- --map=NAME --day=2 --time=Afternoon --set=region:silver,silver_stage:returned --out=FOLDER`
   (then `--time=Night`; `--at=x,y --zoom=3` for a close-up).
3. The same map with `--headless` before the scene and `--walk` at the end: no `CAN'T TALK`, `CAN'T READ` or `UNREACHABLE` line, and no way off the map in the picture it saves.
4. `py -3 -I Scripts/Utilities/content_check.py`: 0 errors.
5. Commit, `git fetch`, merge `origin/main`, then `git push origin astra:main`. If it is refused, merge again and retry. Never force push, never rebase.

Claude replays the whole story and every door after each push, so you needn't.

## 9. How to work

- **Packs, then the city, then the rooms, then the cards.** Finish one batch or one map, push it, start the next. If your usage runs out, everything pushed still counts.
- **Compare before you push.** Every picture goes next to the real thing, or next to Celeste Harbour for the maps. If it looks like a template or a test, it isn't done.
- No decks, matches, effects or people work, and no long reports. One line for each finished batch in `ASTRA_PROGRESS.md` under "Pictures", and a "For Claude" list for anything you need.
- You work in `C:\Pokemon TCG Legacy Astra` on branch `astra`. Never edit `C:\Pokemon TCG Legacy`: Claude and Olly use it live.
- Don't stop to ask. When you have to choose, choose what is closest to the real thing.
