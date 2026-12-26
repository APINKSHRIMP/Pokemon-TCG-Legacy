# Emerand: the maps to make (chapter 3)

**Dead since 26 December: chapter 3 is now the Pokemon EX League, see `../DECISIONS_2026-12-26.md`.**

For whoever draws them. Sizes, layers, doors, signs, how to test and how to push are in `../Chapter_2/ASTRA_WORK.md`, sections 5 ("How big"), 6 and 8. **Olly hasn't agreed to this list yet.**

## What kind of place it is

The biggest city there is, between a mountain and a beach. Green everywhere: trams on grass, gardens on roofs, trees through the middle of buildings. It must not look like Port Silver, Goldridge or Celeste Harbour in other colours.

| Part | What it is | Colours and things |
|---|---|---|
| **The centre** | Wide avenues, towers of 10 to 16 floors with gardens on every other one, the square with the big screen | White and pale stone, emerald glass, copper, big trees |
| **The old quarter** | Where your flat is. Narrow streets, washing lines, small shops | Warm plaster, green shutters, tiled roofs |
| **The beach side** | Promenade, piers, Aqua's clubhouse in an old boathouse | Blue and white, sand |
| **The mountain side** | Steps, a funicular, Magma's clubhouse in an old fire station | Red brick, black rock, steam from the springs |

- A floor is 30 to 34 px, a door 16 to 20 x 26 to 30 px, a person 16 x 26. No picture over 4096 px.
- Every house in one style per part, joined, with a closed step or a low wall in front.

## The maps

| # | Scene | About | Doors | Markers |
|---|---|---|---|---|
| 1 | `Emerand_Old_Quarter` | 3200 x 2400. Your street, the thief's shop, the ferry steps, the tram | `Emerand_Flat_Stairs`, `Emerand_Thief_Shop`, `Emerand_Centre`, `Emerand_Beach` | `Ferry_Arrival`, `Tram_Stop`, `Neighbour`, `Spot_1` to `_20` |
| 2 | `Emerand_Flat` | 240 x 192. One room with a bed, a window over the roofs and space for eight pieces of furniture | `Emerand_Flat_Stairs` | `Bed`, `Kettle`, `Box_1` to `Box_8` |
| 3 | `Emerand_Flat_Stairs` | 192 x 256. Post boxes, a bike, Ned's door | `Emerand_Flat`, `Emerand_Old_Quarter` | `Ned`, `Post_Box` |
| 4 | `Emerand_Thief_Shop` | 288 x 208. Everything has a receipt pinned to it | `Emerand_Old_Quarter` | `Thief`, `Counter` |
| 5 | `Emerand_Centre` | 4096 x 2560. The square, the card shop with room for two queues, Bakushin's second tower with Alexander's window on the second floor, the museum, the town hall | `Emerand_Card_Shop`, `Emerand_Museum`, `Emerand_Town_Hall`, `Emerand_Old_Quarter`, `Emerand_Mountain`, `Emerand_Beach` | `Queue_Red_1` to `_5`, `Queue_Blue_1` to `_5`, `Under_The_Window`, `Tram_Stop`, `Spot_1` to `_24` |
| 6 | `Emerand_Card_Shop` | 416 x 288 | `Emerand_Centre` | `Seller_1` to `_4` |
| 7 | `Emerand_Museum` | 480 x 320. Glass cases with question marks on the labels | `Emerand_Centre` | `Curator`, `Humming_Door` |
| 8 | `Emerand_Town_Hall` | 480 x 320. League desk, points shop, the ballot box | `Emerand_Centre` | `League_Desk`, `Points_Shop`, `Mayor` |
| 9 | `Emerand_Park` | 2400 x 1600. The sandpit with the film studio's fan, a pond, a bandstand | `Emerand_Centre` | `Fan`, `Zoo_Gate`, `Spot_1` to `_12` |
| 10 | `Emerand_Beach` | 3200 x 1600. Promenade, piers, Aqua's boathouse. Fishing water | `Emerand_Aqua_Club`, `Emerand_Old_Quarter`, `Emerand_Centre` | `Archie`, `Spot_1` to `_12` |
| 11 | `Emerand_Aqua_Club` | 352 x 256. A boathouse. The floor is wet | `Emerand_Beach` | `Archie`, `Grunt_1` to `_4` |
| 12 | `Emerand_Mountain` | 2400 x 2000. Steps, funicular, hot springs, Magma's fire station | `Emerand_Magma_Club`, `Emerand_Centre` | `Maxie`, `Spot_1` to `_12` |
| 13 | `Emerand_Magma_Club` | 352 x 256. A fire station. The pole is still used | `Emerand_Mountain` | `Maxie`, `Grunt_1` to `_4` |
| 14 | `Emerand_Final_Beach` | 1600 x 1200. The beach at the bottom of the mountain, with the hall half built and later finished | `Emerand_Arena`, `Emerand_Beach` | `Rope`, `Bench_1` to `_5` |
| 15 | `Emerand_Arena` | 800 x 560. Sand on one side, rock on the other, one table in the middle, a big screen | `Emerand_Final_Beach` | as in `Goldridge_Arena` |
