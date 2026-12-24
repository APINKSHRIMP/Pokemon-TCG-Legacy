# Goldridge: the maps to make (chapter 2.5)

For Astra. Sizes, layers, doors, signs, how to test and how to push are in `../Chapter_2/ASTRA_WORK.md`, sections 5 ("How big"), 6 and 8. All of it counts here from the first tile.
**Port Silver's building sizes come first. Then this list, from the top down.** Push after every map.

## What kind of place it is

An old gold-rush town stacked up a mountainside above the sea. The gold ran out long ago. Now people queue in the rain for shiny cards instead. Three levels, joined by a cable car you can see from everywhere:

| Level | What it is | Colours and things |
|---|---|---|
| **The harbour and old town** | Streets on four or five terraces, one above the other, with stairs, retaining walls and bridges between them. A pier, a small station where the line comes out of a tunnel, the old mine at the top | Dark timber, brick, copper-green and slate roofs, gold lettering, iron balconies, cobbles, ochre rock with white quartz. Mine rails and carts now used as flower beds and benches |
| **The aquarium in the cliff** | A wide ledge halfway up, with a huge Victorian aquarium built into the rock | White iron, big glass domes, turquoise water, a waterfall beside it, wet stone, ferns |
| **The ridge above the clouds** | The top. A sea of cloud on every side. Silph Co's brand new building and the arena | Pale stone, short grass, patches of snow, trees bent by the wind, strong light. The two modern buildings: glass and white with one teal line |

- **Steep.** You should see how high up you are on every map: rock faces, stairs, roofs of the street below, the sea or the clouds far down.
- **Houses in one style**, joined, 4 to 6 floors, behind a low wall or up a few closed steps. A building that isn't a home has a name and looks like what it is.
- **It must not look like Port Silver or Celeste Harbour in other colours.** Own houses, own lamps, own ground, own trees.
- No picture over 4096 px. Doors 16 to 20 x 26 to 30 px, a floor 30 to 34 px, a person 16 x 26.

## The maps

Scene name = file name in `Scenes/Map_Scenes/`. Every map already has its small script in `Scripts/Map_Scripts/`. "Doors" are the scenes a door leads to (`Door Areas`, `metadata/target_scene`). Markers are `Marker2D` nodes at the scene root.
**`Spot_1`, `Spot_2` ... are places where somebody will stand and play cards:** spread them out, somewhere a person would really stop, with 40 px of free floor in front, and never in a doorway. Claude puts the people there by name, so the numbers must all exist.

| # | Scene | About | Doors | Markers |
|---|---|---|---|---|
| 1 | `Goldridge_Harbour` | 3200 x 2400. From the bottom: sea and pier with the Sea Gallop, harbour square with a fish market, the station platform on a ledge at the left (the train comes out of the tunnel), Nugget Street with the inn and the card shop, the upper street, and at the top the mine and the cable car station with its cables going up out of the picture | `Goldridge_Inn`, `Goldridge_Card_Shop`, `Goldridge_Mine`, `Port_Silver_Station` (the platform gate) | `Train_Arrival`, `Boat_Arrival`, `Boat_Captain`, `Welcome`, `Cable_Arrival`, `Cable_Operator`, `Rocket_Stall` (a shabby table in an alley near the card shop), `Rocket_1`, `Rocket_2`, `Shop_Queue_1` to `_4`, `View_Player`, `View_Olly`, `View_Ellie`, `View_Alexander` (a terrace with a railing, looking at the sea), `Fishing_Olly`, `Spot_1` to `Spot_24` |
| 2 | `Goldridge_Ridge` | 2400 x 1600. Silph Co's building (14 floors, 260 x 460), the arena (420 x 300), the launch square between them with banners and a stage, a lookout with telescopes, a weather hut, a path to the old standing stones | `Goldridge_Silph_Lobby`, `Goldridge_Arena` | `Cable_Arrival`, `Cable_Operator`, `Lookout_Player`, `Lookout_Olly`, `Lookout_Ellie`, `Lookout_Alexander`, `Giovanni`, `Silver`, `Card_Table` (a stone picnic table between those two), `Spot_1` to `Spot_18` |
| 3 | `Goldridge_Inn` | "The Gold Pan", 400 x 300. A miners' lodge: bar, long tables, a big fire, antlers, old pans and lamps on the walls, stairs up | `Goldridge_Harbour`, `Goldridge_Inn_Room` | `Innkeeper`, `Food_Seller`, `Table_Player`, `Table_Olly`, `Table_Ellie`, `Table_Alexander` (one table), `Bill` (a chair at that table), `By_The_Fire`, `Spot_1` to `Spot_5` |
| 4 | `Goldridge_Inn_Room` | 256 x 208. One bunk room for four: two bunk beds and a small one, a stove, a washing line, rods in the corner, a window onto the harbour | `Goldridge_Inn` | `Bed` (the player's, a low one), `Olly`, `Ellie`, `Alexander`, `Bill`, `Pokemon_Bed` |
| 5 | `Goldridge_Silph_Lobby` | 480 x 320. Glass, white, plants, a reader as big as a door, a wall made of one giant card strip | `Goldridge_Ridge`, `Goldridge_Silph_Lab` | `Reception_Desk`, `Registrar`, `Points_Shop`, `Player_Stop`, `Spot_1` to `Spot_4` |
| 6 | `Goldridge_Silph_Lab` | 352 x 256. Alexander's workshop: a card printer, benches full of parts, whiteboards, two glass pods for sending things, a tidy desk nobody uses and a messy one | `Goldridge_Silph_Lobby` | `Alexander`, `Bill`, `Pod_1`, `Pod_2`, `Player_Stop`, `Olly`, `Ellie`, `Giovanni` |
| 7 | `Goldridge_Arena` | 640 x 480. One card table on a round stage in the middle, stands on three sides. **The back wall is one big dark screen, 440 x 128 px, flat and empty:** the game draws the 64 names on it | `Goldridge_Ridge` | `Announcer`, `President`, `Table_Left`, `Table_Right`, `Stage_Alexander`, `Stage_Bill`, `Board` (centre of the screen), `Waiting_Player`, `Waiting_Olly`, `Waiting_Ellie`, `Waiting_Alexander`, `Mum`, `Dad`, `Giovanni`, `Silver`, and `Seats` with 40 seats like the ones in `Neo_Tournament_Hall` |
| 8 | `Goldridge_Card_Shop` | "The Assay Office", 320 x 224. Where they used to weigh the gold: brass scales on the counter, a safe, hundreds of small drawers, barred windows, card packs where the gold was | `Goldridge_Harbour` | `Pack_Seller`, `Deck_Seller`, `Card_Buyer`, `Trainee`, `Spot_1` to `Spot_3` |
| 9 | `Goldridge_Cliff` | 2000 x 1200. The ledge with the aquarium (560 x 420, domes and iron), a waterfall, rock pools behind railings, an ice cream van | `Goldridge_Aquarium` | `Cable_Arrival`, `Cable_Operator`, `Ticket_Seller`, `Ice_Cream`, `Spot_1` to `Spot_9` |
| 10 | `Goldridge_Aquarium` | 640 x 480. Dark blue, lit by the water. **Six tanks of 96 x 64 px or more with plain water, no fish painted in:** the game puts swimming Pokemon in them | `Goldridge_Cliff`, `Goldridge_Aquarium_Tunnel` | `Rod_Desk`, `Gift_Seller`, `Keeper`, `Olly`, `Ellie`, `Tank_1` to `Tank_6` (centres), `Spot_1` to `Spot_9` |
| 11 | `Goldridge_Aquarium_Tunnel` | 800 x 240. A glass tunnel through the deepest tank, water above and below, benches. Water plain, see above | `Goldridge_Aquarium` | `Tank_1`, `Tank_2` (above and below the path), `Bench_Player`, `Bench_Olly`, `Bench_Ellie`, `Bench_Alexander`, `Spot_1` to `Spot_4` |
| 12 | `Goldridge_Mine` | 1200 x 800. Timbered tunnels, rails, carts, lamps, veins of crystal, a stream where people pan for gold, an underground lake at the far end | `Goldridge_Harbour` | `Old_Miner`, `Pan_Player`, `Pan_Olly`, `Pan_Ellie`, `Crystal_Wall`, `Lake_Shore`, `Spot_1` to `Spot_9` |
| 13 | `Port_Silver_Mirror_Room` | 224 x 192. A forgotten hotel room behind a bricked-up door: dust sheets, boxes, old wallpaper, one lamp. **The whole back wall is one old mirror in a carved gold frame.** Leave the glass see-through, 176 x 64 px, and symmetrical furniture left and right of the middle: the game draws the reflection behind it | `Port_Silver_Hotel_Corridor` | `Mirror` (middle of the glass), `Centre` (in front of it) |

Fishing water: the pier and the harbour wall in 1, the underground lake in 12.

## Pictures without a map

- `Image_Assets/Map_Objects/Cable_Car/`: `Cabin.png` (about 128 x 112, windows see-through, room for five people standing), `Mountain.png` (1024 x 3072: the whole mountain from the harbour at the bottom to the ridge at the top, as seen from the side, with the cable and its pylons),
  `Clouds.png` (1024 x 256, repeats without a seam, on nothing), and `Mountain_Open_Lights.png`, the lit windows only.
- `Image_Assets/Map_Objects/Mirror/`: `Cracks.png`, the same size as the glass, white lines on nothing. `Glass.png`, the unbroken shine for later.
- Phone maps of 1, 2, 9 and 12.

## Working together

- Claude writes the story, the people and the decks for these maps while you draw them. If he needs a map before you get to it, he makes a plain one with the same doors and markers. **Yours always replaces his.**
- Something here doesn't work when you build it? Change it, and write what you changed under "For Claude" in `../Chapter_2/ASTRA_PROGRESS.md`.
