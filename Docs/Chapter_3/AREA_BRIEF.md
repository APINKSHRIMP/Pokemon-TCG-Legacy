# How to build one area of the EX League or Holon

For a fresh agent that builds ONE area completely. Read this, then your area at the bottom, then `../DECISIONS_2026-12-26.md` (section 9 wins inside it) and sections 3 to 5 of `../CHAPTERS_3_AND_4.md`. The island hub is finished: copy how it is done.

## What "finished" means
1. **The map** (and its rooms), by day and night, better looking than the hub if you can: `Scripts/Utilities/Room_Builder/area_<area>.py` with a `MAPS = {"EX_Desert": desert, ...}` table. `build_rooms.py` finds it by itself.
2. **The people** in `Docs/Chapter_3/People/<MAP>.json`, put into the game with `ex_people.py`.
3. **The story** in the area's cutscene class (exists, empty): `SCENES` and one `run_<id>()` each.
4. **The matches**: normal opponents, miniboss, harder second half, final boss, with their rules.
5. **It moves**: `Scripts/Utilities/Living_Maps/<MAP>.json` (steam, fires, flames, butterflies, awnings, petals, clouds ...; the keys are those of MAPS in `living_maps.py`), and tile animation comes by itself.
6. **Its picture on the phone**: write `Image_Assets/Map_Maps/<MAP>.png` from your builder's shapes the way `gold_mine()` in `phone_maps.py` does (flat colours, dark outlines, simple icons, no shrunk screenshot), about 700 to 1000 px wide, and report the scale (picture px per world px). Do not edit `World_Map.gd` or `world_map.py`: report the line instead.
7. **Tested** with every tool below, no mistakes left, pictures of day and night looked at.

> **Since 30 December evening there is no ring any more:** every EX League area has one way in and out, to the hub (`Docs/MAP_NOTES_2026-12-30.md` wins over this section). Holon stays forest > village > lake > island > cave.

## THE RING (Olly, 2026-12-29: this wins over everything below about maps)
"I want the entire EX Battle League to be HUGE. ALL SEPARATE MAPS CONNECTED." The plaza is one big map of its own in the middle. Every area is its own map with a road to the plaza, just like walking from Celeste Harbour into Verdant Forest, **and it shares an edge with the area on either side of it**, so that all of them together make one giant circle around the plaza:

```
                 EX_Space (north, a bow over the plaza)
   EX_Desert (west)        EX_Hub           EX_Camp (east)
        EX_Airfield (south-west)     EX_City (south-east)
```
Sea lies all round the outside: together it is one round island.

| Map | Exits: to the plaza | to its neighbours | Its shape |
|---|---|---|---|
| `EX_Space` | bottom middle | bottom left end to `EX_Desert`, bottom right end to `EX_Camp` | a bow lying like a rainbow, about 3400 x 2300; the sky and horizon stay at the top; the bottom edge bends up in the middle around the plaza |
| `EX_Desert` | right side, middle | top (towards the right) to `EX_Space`, bottom (towards the right) to `EX_Airfield` | like a "(", about 2700 x 3000; sea along the outer left; the right side bends inwards around the plaza |
| `EX_Camp` | left side, middle | top (towards the left) to `EX_Space`, bottom (towards the left) to `EX_City` | like a ")", about 2700 x 3000; lake and sea along the outer right |
| `EX_City` | top left | top right to `EX_Camp`, left side at the bottom to `EX_Airfield` | the lower right quarter, about 2900 x 2500; sea lower right |
| `EX_Airfield` | top right | top left to `EX_Desert`, right side at the bottom to `EX_City` | the lower left quarter, sea and runway at the bottom |

- Three exits per map, each a real road that visibly goes on, with a `t.door("<MAP>", ...)` right at the edge, wide enough to find. Close to an exit the ground, trees and rocks slowly turn into those of the map on the other side (sand creeping into the grass, the first cherry trees, moon dust on the path), so that crossing over feels like walking on. A big gate stands at the way in from the plaza, a small landmark at the others.
- What isn't a road is closed by something natural: cliffs, thick woods, rocks, sea. The curve towards the plaza too.

## COMPACT AND PACKED (Olly, 2026-12-30, after seeing the first camp, desert and space maps; wins over the ring table's sizes)
"Everything in the new mini hub levels is great. Keep the general vibe and the amount of points of interest, but condense the maps so there's less dead space and random junk, and all the points of interest are closer together."
- **The areas' first maps (about 2240 x 2000) were the right idea: now about 1700 to 2000 px wide and 1500 to 1800 tall**, with everything that was on them, closer together. Ring shape and three exits stay (a gentle curve is enough). No empty stretches between places, no single props strewn about; every screenful (640 x 360 px) shows something worth walking to and two to five people.
- **Videogamey is fine:** a load of opponents in a small space, in rows, circles, at tables, on steps, along a path like a gauntlet. Leave the paths free.

## WINS, NOT DAYS (Olly, 2026-12-30)
Chapters 1 to 2.5 keep their day system. From chapter 3 on:
- **Opponents don't go by the day or the hour.** Whoever is out stays out from morning to midnight, every day; at midnight everybody goes home. A match still moves the clock on. Other opponents come out because the player has **beaten** enough of the ones there: `"waves": [0, 4, 8, 12, 0, 26, 30, 35]` on the map (area-wide wins that bring out wave 1, 2, 3 ...) and `"wave": 3` on the person (no wave = there from the start). The second half has `"requires": "flag: ex_minis"` as well. The game says "Word gets round! 4 new players have turned up." by itself. Waves of 3 to 6 people, so that something new comes all the time.
- The miniboss comes out after about 10 to 14 wins in the area, the bosses after about 34 to 40.
- **NPCs** may keep to times of day (`"times": "M,A"`), so that there's somebody else with a joke or a small present in the morning, evening and at night. Never by days.
- **Scenes** wait for wins too: `"area_wins": 6` (people beaten in this area) or `"wins": 3` (more people beaten since the scene in `after`). `apart` is gone. The player is in the EX League for about 20 days and wanders freely: never "come back tomorrow".
- **Opponents really count. Every set gets about 24 decks built round it, so about 48 opponents in an area with two sets**, rooms included. Four or five Prize cards in the first half, six in the second, difficulty rising with every wave.
- **Decks with `core`:** you only write the Pokemon and special cards, the tool does the rest: `"core": "3 ex5-11+, 2 ex5-20+, 2 ex5-91"` ("+" brings the evolution line along; Trainers and Energy are filled up to 60 to suit). Every Pokemon of the two sets that can carry a deck should be somebody's star; no two decks the same; at least 8 Basics. Holon: `"sets": ["ex11","ex12","ex13","ex14","ex15"]` on the map. Bosses and minibosses by hand with `cards` if they need it.
- **Short voices:** meet, repeat, first_win, rematch_win and loss of one line each, with a joke or a person in it. Not every opponent needs a story.
- **Who they are:** themed to the place (diggers, grunts, astronauts, kimono fans ...). Up to a third may share a uniform.

## Hard rules
- **Never git commit, push, stash, checkout, reset or rebase.** Leave your files; the main chat checks and commits. Other agents work in this folder at the same time: touch only your own files.
- Your files: `area_<area>.py`, your People lists, your cutscene class, your map scripts in `Scripts/Map_Scripts` (exist already, music set), your Living_Maps rules, `Image_Assets/...` with your prefix, new small scripts only if you must. **Not** shared code (MapManager, ExLeague, ExDays, Match_Effects, CPU_AI ...). If you need a change there, or find a bug in it, make the area work without it if you can and put the exact change in your report.
- `D:\PKM TCG LEGACY\From ChatGPT`: read only. `C:\Pokemon TCG Legacy Astra`: read only. Nothing in `C:\` root. Never touch real saves. Never `> nul`. Nothing about Olly goes to any website; you need no website.
- On the Desktop and in Downloads open only image files, and only if you really need one. Bought sheets from Downloads never go into the project; finished rooms may.
- Godot runs only through `python Scripts/Utilities/quiet_run.py` with `APPDATA` inside the scratchpad (the helper scripts do that). Stop only programs you started yourself.
- Code: no prints, no history comments, no dead code, constants instead of magic numbers, comments only where something isn't obvious.
- Words the player reads: dry British everyday humour, short lines (one thought each, never a wall of text), British spelling, "Pokémon" in .gd files and "Pokemon" in .json files, no em dashes, `[!]`/`[?]` only at the start or end of a line. No signs with lettering painted on a map. Nobody evil, nothing to save, no threats to the world, nothing mythical that is really true. No real place names, no in-jokes about the making of the game. Use they/them for the player.
- Not in the story: anything in section 5 ("Never") of `CHAPTERS_3_AND_4.md`.
- Names: every first name once in the whole game (`ex_people.py` checks). No title twice in a map. No sleeve as a reward.

## The map
- **Shape, size and exits: see THE RING above** (EX League), and for Holon each place is its own map with its own look.
- Yardstick: Celeste Harbour, and the finished hub (`Docs/Map_Pictures/EX/EX_Hub_Day.png`). Read `area_hub.py` first, then `map_southern_island.py` or `map_goldridge.py`; the helpers there (paint, blob, cover, lit, lantern, bunting, art/drawn/ch, woods, night_glow, City.build/thing/read/door/marker/plant ...) do nearly everything. Rooms: `rooms_ex.py`, `rooms_goldridge.py`, `halls.py`, `room_kit.py`.
- ChatGPT's sheets for your area are named below. `drawn("67_name", n, width)` cuts thing number n out of a sheet and scales it to that width; look at the sheets first (`sheet.py`, `contact.py` in the scratchpad) and use them for nearly everything. The plan pictures show the idea of the area, not the exact layout.
- EX areas are large, colourful and playful ("this is the desert", "this is space"), each its own shape and colours, never the same layout as the hub. Sizes: THE RING.
- Every edge ends in something natural (sea, cliffs, thick trees, dunes, rock), you can't walk behind it and never see the end of the drawing. The way back to the hub is a door (`t.door("EX_Hub", ...)`) at the edge, with the gate or a path that visibly goes on.
- People are 16 x 26 px. A door is 16 to 20 wide and 26 to 30 tall, a floor 30 to 34. Everything to the same scale. Few things, well placed, in groups; no carpet of single props. No floating things: whatever stands has its foot on the ground and something under it. Nothing cut in half.
- Nobody stands hidden behind something, keepers stand at their counter where the player can reach them, no narrow place is blocked by a person.
- At night it must be readable: lamps, lit windows, fires (`lit()`, `lantern()`, `night_glow`, `t.light`).
- 3 to 8 things to read (`t.read(name, text, x, y)`), each a small joke.
- Markers: `Spot_1` ... for people, one for each scene (`mark`), and for the bosses.
- Only ONE Mr.Debug, on your outdoor map (copy the row from EX_Hub.json; put him in a corner).

## The people and their decks
- About 48 opponents for two sets (WINS, NOT DAYS), 8 to 12 others. Read the top of `ex_people.py`, and `People/EX_Hub.json` for the shape. Use the looks of the kit (see the hub's), official sprites where the area section names them (`"sprite": "TeamAqua_M"`; both a battle and an overworld picture must exist under that name in `Image_Assets/Character_Sprites`).
- Opponents of the first half: 2 to 3 stars, 4 or 5 Prize cards. Miniboss: 3 stars, 4 Prizes, short and easy, with a small rule. Second half (`"requires": "flag: ex_minis"`, or the Holon flag named below): 4 stars, 6 Prizes, some with a rule. Final boss: 5 stars, 6 Prizes, as strong as the sets allow, with a bonus rule such as `ignore_resistance` with `pokemon_type`, or `weakness_multiplier`; final bosses may be a leader, a pair, a trio.
- First half people stay when the second half opens.
- **Decks:** 60 cards, at most 4 of a name (basic Energy excepted), Pokemon only from the area's two sets unless the deck really needs another EX set, Trainers and Energy from any EX set (`ex1` to `ex16`, `np`, `pop1` to `pop5`). A plan in every deck: 2 or 3 evolution lines, 10 or more Basics, 16 to 22 Trainers with draw and search (Professor-type Supporters, Poké Ball types, Rare Candy with Stage 2s), 15 to 19 Energy. Each deck its own idea and its own funny name. Read the card texts through the set files (python, read only), don't guess ids. The official theme decks in `NPC_and_Opponent_Data/Theme_Decks` are a good start for weak ones.
- The Stadium of a place that is always on: `{"type": "starting_stadium", "card_id": "...", "locked": true}` in the map's `"effects"`. The other rules: header of `Match_Effects.gd`.
- Every opponent has meet, repeat, first_win, rematch_win and loss lines in their own voice, and something of their own going on. `reactions` make people talk about what has happened (see the hub's).
- Bosses' names are fixed in `ExLeague.AREAS` (the flags, medals, packs and notices hang on them): use exactly those.
- Test strength: `python Scripts/Autotest/...` as described in the memory note `C:/Users/Olly9/.claude/projects/C--Pokemon-TCG-Legacy/memory/project_autotest_harness.md`. At least: every deck starts and finishes a CPU match without an error, the final boss beats the first-half decks clearly more often than not. Run a handful of matches in parallel, each run about a minute; not hundreds.

## The story
- Read `Scripts/Global_Scripts/Ex_Days.gd` (top), `Ex_Cutscene.gd`, `Party_Cutscene.gd`, `Ex_Hub_Cutscene.gd` (the model), `Cutscene.gd`.
- 5 to 8 short scenes spread over the wins, most on the way to something, with people walking about and doing things rather than standing and talking. A clear beginning, a turn, and an ending with a small present, a match or a good joke. Give each scene `"title"` (for the debug menu), `map`, `mark` or `from`, `after`, `times`, `wins` or `area_wins` where something should pass, `flag` where a win must come first. The `after` of your first scene is `"hotel"` (Holon: see below). Scenes that need the second half take `"flag": "ex_minis"`; one closes the story after the final boss (`"flag": "ex_boss_<area>"`).
- Nobody acts who isn't in the People lists of that map; anyone who only comes for the story can have `"requires": "scene: <id>"`.
- Presents: cards of the area's sets, a coin (picture must exist), a theme deck. `give_cards`, `give_deck`.

## Tools (all in `S=/c/Users/Olly9/AppData/Local/Temp/claude/s/527394178417/scratchpad`, define S in every command)
Start commands with `cd "/c/Pokemon TCG Legacy"`. Give every parallel run its own number N, starting with your area's letter (c1, d1, s1 ...). At most 8 Godot runs at once per agent. Every command under two minutes, long ones in the background; no `sleep` in the foreground.
- `python -B Scripts/Utilities/ex_people.py MAP` (first, the builder needs the Characters file), `(cd Scripts/Utilities/Room_Builder; python -B build_rooms.py MAP)`, `--look FOLDER MAP` for a picture without saving. `bash $S/look.sh MAP [x0 y0 x1 y1]` makes `$S/look.png`; the others use it too, so put `LOOK=<letter>_look.png` in front for your own file. The same goes for every other scratch script that writes look.png: copy it to your own name first.
- `bash $S/imp.sh` imports (waits its turn), `bash $S/check.sh` compiles every script and checks the content.
- `bash $S/shot.sh N MAP DAY TIME X,Y|- ZOOM OUTDIR region:ex FLAGS` (12 Morning/Afternoon/Evening/Night), `bash $S/people.sh N MAPS DAY TIME OUT SET FLAGS` (who is covered), `bash $S/walk.sh N DAY REGION FLAGS MAPS` (nobody and nothing unreachable, no way off the map), `python $S/films.py OUTDIR WORKERS ex_<scene> ...` (plays scenes to their end, prints errors and overlaps; the picture is `film_ex_<scene>.png`), `bash $S/keys.sh N ex_<scene>|map=MAP "wait2,go:Some_Name,talk:1,shot" TAG` (keys and pictures, into `$S/k`).
- Flags for a normal visit: `ex_league_registered,ex_day_arrive,ex_day_hotel`; second half: also `ex_minis,ex_first_mini,ex_mini_camp,ex_mini_desert,ex_mini_space,ex_mini_city`.
- Look at your pictures yourself, at full size in parts, and be hard on them: would Olly, who has rejected most generated maps, keep it? Fix and look again.

## The report
Under 400 words: what is there (map, rooms, opponents, story in one line each), what you tested with what result, the phone picture's scale and icon list, changes needed in shared code (exact), anything not done. Name the day and night picture files.

---

## Camp: `EX_Camp`, `EX_Camp_Aqua_Tent`, `EX_Camp_Magma_Tent` (letter c, class `Ex_Camp_Cutscene.gd`, file `area_camp.py`)
Sets ex4 Team Magma vs Team Aqua, ex7 Team Rocket Returns. Sheets 20, 72, 73, 74, 75, 133; plans 147, 159; night sheets 105, 106. A holiday camp in the woods by a lake: a red half (Magma) on dry red ground and a blue half (Aqua) by the water, a snack stall exactly on the line between them.
- **Two playful clubs** arguing over whose Pokemon are better. At the start a grunt of each hands you their costume **and** a deck (official theme decks Team Aqua, Team Magma). Wearing Aqua's costume you battle Magma's grunts with a deck with Aqua's cards in it, and the other way round; swap whenever you like. Do it with what exists: `requires`/`reactions` with the type `wearing_costume`, and `restrictions` (`Deck_Validation_Helper.gd`: `required_card_names`, `allowed_pokemon_name_prefixes` ...). The grunt of your own side says something friendly instead of battling. Whoever comes in ordinary clothes is asked which side they're on.
- **Miniboss:** `Team Aqua Leader Archie` and `Team Magma Leader Maxie`. One is enough; both is allowed (double rewards: give each their own full reward). A small rule helps cards with "Team Aqua's"/"Team Magma's" in the name a little and never cripples the player.
- **Story:** Archie and Maxie used to share a flat. The argument is really about a saucepan, a bath and whose turn it was. Afterwards Giovanni the businessman (he is retired and likes it) turns up, makes peace for a share of the snack stall, and everybody shares the camp.
- **Second half:** Team Rocket's grunts (Archer, Ariana, Petrel, Proton and grunts are friendly business partners who are very keen on a leaflet), decks with Rocket Returns' dark cards. **Final boss:** the trio `Businessman Giovanni`, `Rocket Partner Archie`, `Rocket Partner Maxie`, one after another.
- Sprites: TeamAquaArchie/Matt/Shelly/_F/_M, TeamMagmaMaxie/Courtney/Tabitha/_F/_M, Giovanni ones, TeamRocketArcher/Ariana/Petrel/Proton/_F/_M/_M2/_M3. The costumes the player gets must exist in `Image_Assets/Character_Sprites/In_Battle_Sprites`; look there for Aqua and Magma ones first.
- At night: campfires, lanterns, one tent with the light on in which somebody is loudly not asleep.

## Desert: `EX_Desert`, `EX_Tomb_Rock`, `EX_Tomb_Ice`, `EX_Tomb_Steel` (letter d, class `Ex_Desert_Cutscene.gd`, file `area_desert.py`)
Sets ex3 Dragon, ex5 Hidden Legends. Sheets 19, 67, 68, 69, 70, 71, 217, night 104; plans 146, 158; view 170. Dunes, an oasis, a ruined tower in the middle, three sealed tombs evenly round it, a digging club's camp.
- A **high pressure** half and a **low pressure** half: opponents there have High Pressure System or Low Pressure System (ex3) as a locked Stadium; at the tombs Ancient Tomb, Desert Ruins or Island Cave (look up which set has which).
- **Miniboss:** `Dig Leader Cassandra`. **Final boss:** the trio `Tomb Keeper Obadiah` (rock), `Tomb Keeper Isidora` (ice), `Tomb Keeper Ferdinand` (steel), one in each tomb. The tombs are open only once `ex_minis` is up: their doors stay shut before (a thing to read says why; report it if the door needs a line in `ExLeague.blocked_text`).
- **Story:** a digging club has found three sealed tombs, and a tea urn they are much prouder of. Are the Regis real? Nobody gets a proper answer, and the club is happier that way. Things go missing (a biscuit tin moves by itself; there is always a dull explanation). The keepers of the tombs are three siblings who inherited the keys and mostly use the tombs to keep things cool.
- The wind machine of the hub's Bettina is here. Somebody rents out shade.

## Space: `EX_Space`, `EX_Space_Centre` (letter s, class `Ex_Space_Cutscene.gd`, file `area_space.py`)
Sets ex8 Deoxys, ex9 Emerald. Sheets 21, 76, 77, 78, 79, 131, 135, night 105, 106, 107; view 169; plans 148, 160. A space centre on a white coast of craters and stardust under a sky that is nearly night by day, with a real-looking rocket on its pad, an observatory, dishes, a moon garden, a mission control room indoors.
- **Miniboss:** `Mission Controller Octavia`. **Final boss:** the pair `Psychic Twin Tate` and `Psychic Twin Liza` (sprites Gym_Leader_Tate/Liza): each their own match.
- Space Center (ex8) as the locked Stadium of the area where it fits, but not for everybody.
- **Story:** the rocket has been about to start for eleven days. The reason is always something small (a sandwich in the navigation, somebody has the ladder, the countdown was in the wrong language). A psychic foresees everything, one minute too late. Tate and Liza finish each other's sentences and it isn't telepathy, they rehearse. In the end the rocket does start, and comes down again four minutes later exactly where it stood, and everybody is delighted: it was meant to. A meteorite that is a scone. Deoxys is a costume.
- People: nerds, engineers, psychics, somebody in a home-made alien suit.

## Old city: `EX_City`, `EX_City_Theatre`, `EX_City_Restaurant` (letter k, class `Ex_City_Cutscene.gd`, file `area_city.py`)
Sets ex6 FireRed & LeafGreen, ex10 Unseen Forces. Sheets 22, 80, 80b, 81, 82, 83, night 106, 107; view 176; plans 149, 161. An old wooden city: cherry trees, canals and red bridges, a pagoda, a theatre, lanterns, tea houses, a bamboo grove.
- **Miniboss:** the five kimono sisters `Kimono Sister Umeko`, `Sayo`, `Kikyo`, `Azami`, `Hagi`, three of the five are enough. Eevee evolution decks from ex10 (Espeon, Umbreon, Flareon, Vaporeon, Jolteon). Overworld kimono pictures: `NPC164/166/167/171/172` and the sprite `KimonoGirl`; the kit makes battle sprites, or recolour `KimonoGirl`.
- **Final boss:** the pair `City Leader Misty` and `City Leader Sabrina` (existing sprites; on holiday, they just like playing).
- **Story:** each sister believes her own Eevee evolution is the sensible one. They haven't agreed on a restaurant for eleven years either, so they've eaten at the same bad noodle stall every Friday. The player finds out they all like the same place. The performance at the theatre in the evening. Eevee itself hasn't decided and is not going to.

## Holon: five maps, five moods (Olly, 2026-12-29 and 30)
"Mirage Forest, Holon, Holon Lake, Crystal Island, Crystal Cave all need to be their own maps with unique vibes." You walk from one into the next like from Celeste Harbour into Verdant Forest, and WINS, NOT DAYS and COMPACT AND PACKED count here too:

`Holon_Mirage_Forest` -> `Holon_Village` -> `Holon_Lake` -> (ferry) `Holon_Crystal_Island` -> `Holon_Crystal_Cave`

| Map | Mood | Set | Opponents | In charge (the last one, opens the way on) |
|---|---|---|---|---|
| Mirage Forest | dim green and gold, mist between giant trees and stumps, glowing mushrooms, you never see far | ex12 | 24 | `Nearly There Algernon` (flag `ex_mini_forest`) |
| Holon | bright, wrong colours: a research village in pink grass and blue wheat with the transmitter tower humming over it | ex11 | 26 with its rooms | `Holon Head Researcher` (`ex_boss_village`) |
| Holon Lake | wide, silent and silver: mirror water, reeds, jetties, stilt huts, floating platforms, fog in the morning | ex13 | 24 | `Lake Warden Ondine` (`ex_boss_lake`) |
| Crystal Island | warm turquoise and violet: beaches, palms, crystals growing out of the sand, a wreck, a tournament under paper lanterns | ex15 | 24 | `Dragon Keeper Thessaly` (`ex_boss_island`) |
| Crystal Cave | dark and glowing: underground lakes, bridges, chambers in different crystal colours, light falling through a hole | ex14 | 24 | `Crystal Champion` (`ex_boss_cave`, `holon_champion`) |

- Each map about 1700 to 2100 px across, none of them laid out like another, none like an EX League map. The person in charge comes out after about 14 to 18 wins on that map; 4 or 5 waves of 3 to 6 people before, one or two waves after them for the keen. Wins are counted per map (`village` with its rooms).
- Difficulty goes on from the EX League's second half: forest 3 to 4 stars and 5 Prizes, village and lake 4 stars, island 4 to 5, cave 5 stars; from the village on 6 Prizes. Everyone in charge 5 stars except Algernon.
- `"region": Travel.HOLON` on every scene. Decks: `"sets"` on the map as in the table (other Holon sets may be used where a deck needs it; cards from ex11 to ex15 only, plus basic Energy). ex11 has the Holon researcher Supporters: use them.
- The ways on are shut by `ExLeague.HOLON_WAY` (texts there), nothing for you to do except the doors (`t.door`) and, on lake and island, the ferry: `Ferryman Wystan`, an NPC of the type `pilot` on a jetty on both maps, with a marker `Boat_Arrival` next to him. `Pilot Bessie` (type `pilot`) stands by the blue plane in the forest.
- Flags for a normal visit: `ex_league_registered,ex_day_arrive,ex_day_hotel,ex_champion,holon_invited` plus the flags of the maps before yours. Region argument `region:holon`.
- Phone picture: a `phone_<area>.py` with one function for each map, like `phone_camp.py` (same `Sheet`, HALF scale). They are joined into one picture afterwards.
- The Metal Energy symbol is Holon's sign. Your map's words: `Docs/Map_Pictures/HOLON_CANVAS.md`.

## Mirage Forest: `Holon_Mirage_Forest` (letter f, class `Holon_Forest_Cutscene.gd`, file `area_forest.py`)
Set ex12 Legend Maker. Region `holon`, sheets 24, 25, 26, 84, 108, 150, 162, 172; plans in `../Map_Pictures/HOLON_CANVAS.md`. The plane of Pilot Bessie puts you down in a clearing (marker `Plane_Arrival`); at the far end the way goes on to `Holon_Village`, open once `ex_mini_forest` is up. A big misty forest with giant stumps, stones with moss, glowing mushrooms, paths that seem to go round in circles (but the map itself is honest and easy to walk).
- Its first scene is the arrival (`"after"` nothing, on the way in, `"region": Travel.HOLON`): the player's own cards go into a locker (cards from outside go wrong here), and they get a Legend Maker theme deck (Groundbreaker or Shadowquake). The League's rule for Holon (`ExLeague.FORMAT_HOLON`) already stops other cards.
- **Miniboss:** `Nearly There Algernon`, who has been nearly there for two days. No final boss.
- A pack seller at a folding table (`shop_id` `mirage_mart`), a tent with a bed only if it is easy.
- **Story:** the invitation came with a map that is wrong. A small group of other winners walks through and all pretend not to be lost.

## Holon: `Holon_Village`, `Holon_Lake`, `Holon_Lab`, `Holon_Guest_House`, `Holon_Card_Shop` (letter h, class `Holon_Village_Cutscene.gd`, file `area_village.py`)
Sets ex11 Delta Species (village), ex13 Holon Phantoms (lake). Sheets 85 to 91, 120, 134, 151, 163, 173, 175, 216; `HOLON_CANVAS.md`. A research village with a big transmitter tower, everything a little the wrong colour; the lake is the next map, with the boat to the crystal island at its far jetty.
- `Holon_Guest_House` has a bed (markers `Bed`, see `Guest_Bed.gd`), the shop has packs (`holon_mart`) and theme decks (`holon_theme_decks`).
- **In charge of the village:** `Holon Head Researcher`; after that the gate to the lake opens. **Of the lake:** `Lake Warden Ondine`, who measures the water level every morning (it's always the same) and lends out the ferry's oars; after that the ferry goes. The lake has its own small story about people who came for the quiet and won't stop telling you how quiet it is. Researchers are the names on the ex11/ex13 Supporter cards.
- **Story:** the tower's waves change Pokemon's types, and with that every deck. The researchers can't agree why. The player helps the way a card player can: matches with each one's theory as the rule (one bonus rule per scientist), and a report. **Alexander** comes as Silph's man, for the first time with a job somebody checks. He measures honestly, finds that it is Silph's own old transmitter, and has to say so out loud. He does. The head researcher would rather play for the last word than read the report.

## Crystal island and cave: `Holon_Crystal_Island`, `Holon_Crystal_Cave` (letter i, class `Holon_Island_Cutscene.gd`, file `area_crystal.py`)
Sets ex15 Dragon Frontiers (island), ex14 Crystal Guardians (cave). Sheets 90, 91, 120, 134, 152, 164, 218. Quiet beaches with humming crystals, turquoise and violet. Ferry from the lake (marker `Boat_Arrival`), a pack seller (`crystal_mart`). The island's `Dragon Keeper Thessaly` keeps no dragons, only the sort on cards, and a rope across the cave with a knot they're proud of. The cave has the final rounds, and somebody on duty with a torch. The last scene is after the Crystal Champion (`"flag": "holon_champion"`), ends with `await ChapterCredits.play(map, 4)` the way `Ex_Elite_Cutscene.gd` does it for chapter 3, and you can play on afterwards.
- One last informal tournament without prize money, which everyone takes far more seriously than all the others. You find out who the others are when they aren't competing. Ellie and Olly come on a day trip. Alexander decides what he does next. **Final boss:** `Crystal Champion`, the best deck in the game and the best loser in the game. At the end the player is asked to write the next invitation.
