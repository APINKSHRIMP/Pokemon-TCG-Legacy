# Map changes asked for on 29 December, second round

**All four jobs are done** (Goldridge, Port Silver and the railway, rooms and both tournaments and the lake, Verdant Forest). Pictures: `Map_Pictures/After_30_December`. Port Silver also has its pictures from ChatGPT's list 3 (sheets 221 to 239, `Port_Silver_new_art_*.png`). The other maps have theirs too (sheets 241 to 276, `New_art_*.png`). Next: Olly's notes on these maps.

Olly looked at every redrawn map. The way of drawing (few things, clean, real tiles, ChatGPT sheets) stays. What follows wins over `Map_Pictures/NOTES.md`, `NEXT_CLAUDE.md` and the story documents where they disagree.

## Every area has its own character
- **Celeste Harbour:** a beautiful, sandy seaside town. Don't change it.
- **Port Silver:** an industrial, built-up port city. Grey, paved, towers.
- **Goldridge:** an old mountainside mining town. Rock and dirt at the bottom, cold with thin snow at the top.
- **EX League (later):** a large, colourful, built-up place made entirely for the card challenge.
- **Port Silver Lake:** open, green, well kept, like castle grounds.
- **Verdant Forest:** slightly magical, dark, glowing mushrooms.

## Rules for every map
- **The edge of every map is closed by something that belongs there** (sea, thick trees, rock face, drop, wall, fence with a locked gate, tower blocks, a road that can't be crossed). Never open ground that just stops. The walls must be solid too.
- Doors that look open can be entered. Everything else is plainly shut: walled, fenced, gated, or no door in sight.
- Seen from high up in front, always. Nothing seen straight from above, nothing flat from the side. Water in a tank only on a back wall, above the player.
- Nobody cut in half by furniture; shopkeepers well behind their counter; nobody can walk behind a bar or counter.
- No words, except where they already are. Few things, each with a reason.

## Job 1: Goldridge
1. **Two outdoor maps instead of three.** The bottom of the mountain and the top, with a very large gap between them that you never see. The cable car links the two. The aquarium level goes: the aquarium moves to the BOTTOM (that's where the water is), its people, booths, Pokemon and things to read go to whichever of the two suits them. `Goldridge_Cliff` disappears everywhere (scene, script, sheets, characters, spawns, phone map, cable car, music, remarks, debug menu). The mine, inn, card shop and most houses are at the bottom, the arena and the lookout at the top.
2. **Ground:** mostly rock and dirt with paved paths. At the bottom a bit of grass, higher up on that map less, at the top none at all.
3. **The top is cold:** dirt and rock with thin snow, a fair cover but never deep. No sea in sight from up there: it's mountain all the way down, with rock faces and drops as the edge.
4. **Trees:** the dark pines, still loose, not a forest, but many more than now. Most at the bottom, fewer higher up, few at the top. Slight differences between them, one family. A little snow on them at the top.
5. **The mine:** no water at all (so no fishing there either). More decoration. The rails must be one joined-up line, without gaps.
6. **The Gold Pan (inn):** the bar moves up against the back wall, closed off at both ends so that nobody can walk behind it.
7. **The aquarium:** the entrance hall is fine. The glass tunnel doesn't work from this view: make it a viewing room, dark, with a giant tank as the back wall and Pokemon only there, above the player. No water below, no arches seen from above. The tunnel scene plays in it.
8. The train still arrives at the bottom, the ferry too.

## Job 2: Port Silver, its station and the railway
1. **Far more paved, far less green, many more flats and office towers.** A dense grey port city. Pink trees and the fountain plaza may stay.
2. **No beach:** the bottom right is a rock pool shore, all of it rock.
3. **Fewer places that look enterable.** Most towers stand behind walls, fences, closed gates.
4. **The small shops:** each its own shape and look, one loose family, spread over a wider area instead of side by side. `30b_city_shops` is closer to it than `30_city_shops`; sheets 228 to 233 if they exist by then.
5. **All edges closed** with roads, tower blocks, gated flats and walls.
6. **The railway is the same line as Celeste Harbour's:** the same white brick viaduct (tiles of `Train bridge wall`, `Train Bridge`, `Rail` in `Celeste_Harbour.tscn`). The train leaves Celeste Harbour to the LEFT and comes into Port Silver from the RIGHT. So the station's line runs in from the right-hand edge, `Station_Train.gd` comes in from the right, and the view during the ride (`Train_View.gd`, `railway.py`) passes the way it does when travelling left; going home is the other way round.
7. **The station inside** looked terrible: stairs at the back wall, barriers in the open that anybody can walk round. Look at Celeste Harbour's own station (`TrainStation.tscn`): barriers directly in front of the way to the platforms, joined up from wall to wall. Make it as good as that, in Port Silver's own look. The late/here/soon board stays.
8. Everybody's spots, doors, scenes, the phone map and things to read move along.

## Job 3: rooms, tournaments, lake
1. **Shops inside:** the old walls and floors were liked, only the side walls looked wrong. Bring the old ones back (last seen in commit `649d41ab`: `rooms_town.py`, `venues.py`, `interior_art.py`, `room_kit.py`) and give them proper side walls like the present rooms have: the doll shop its pink flower wallpaper and floor, the Card Mart its dark walls and floor, and so on for every small shop. The layout of each a little different from the next. This goes for the island huts and Goldridge's shop as well where two rooms look the same.
2. **No surfboards in the player's hotel room.**
3. **Neo tournament hall:** the old layout and the old dark look. The leaders in a circle, each at a table of their own, the commentator in the middle, and Clair at a head table. Around it the present roped square and the stands on the sides. The head table must sit on the middle line of the stands and lower than now.
4. **Kanto Gym Challenge Hall** (`Gym_Challenge_Hall.tscn`, made by hand): the same ring. The commentator in the middle, every leader at a proper playing table instead of the small glass ones. The roped ring and stands stay; only the leaders inside spread out. Red and blue, silver and gold are good colours for the two halls. All scenes in the hall must still work.
5. **Lake:** the trees are too far apart now. The dense wood edge of before was better, only it had too many kinds of tree and crowns lying wrongly over each other. So: dense, two or three kinds, clean rows. Put some decoration back: flowers, reeds, lily pads (away from the fishing lines). It stays open, green and well kept.

## Job 4: Verdant Forest
Made by hand by Olly, so **the layout stays exactly as it is**: windmill, plazas, ponds, paths, people, everything. Only add: mushrooms big and small at the edges of the paths, some that glow, soft lights, fireflies, darker shade under the trees, light fog at night. Think of the glowing mushroom forest in Pokemon Sword and Shield (Glimwood Tangle), but gentle. By day a hint of it, at night properly. Nothing may block a path, a fishing spot, a spawn or a person.

# How to work
- Read `CLAUDE.md` and `NEXT_CLAUDE.md` ("Rules for every map", "Building and checking a map") first.
- Maps come out of `Scripts/Utilities/Room_Builder` (all except Celeste Harbour, Verdant Forest and the Kanto halls, which are scenes made by hand). `python -B build_rooms.py NAME...` builds, `--look FOLDER NAME...` only makes pictures. After building: import.
- ChatGPT's picture sheets: `D:\PKM TCG LEGACY\From ChatGPT` (what is on each: `NEXT_CHATGPT.md`, `NEXT_CHATGPT_2.md`, `NEXT_CHATGPT_3.md`; list 3 is made for these jobs, new sheets keep arriving). `drawn.py` cuts them. Useful now: 06, 28, 29 towers, 55 cliffs, 57 mine, 59 mountain plants, 61 aquarium, 84 mushrooms, 90 ice and snowy pines, 92 trees, 94 fences, 99 rocks, 192 stands. Use what fits, look at each one first.
- **Every Godot run goes through `python Scripts/Utilities/quiet_run.py ...` with `APPDATA` pointing into the scratchpad.** Nothing may appear on Olly's screens and the real saves are never touched. Never `> nul`, nothing written to C:\ itself.
- Helper scripts in `C:\Users\Olly9\AppData\Local\Temp\claude\s\723496150871\scratchpad` (read each before use, first argument N is a slot number, never use the same N twice at once): `shot.sh` picture of a map in the game (`-` as place = the whole map), `gshot.sh` the same with Goldridge's flags, `imp.sh` import, `walk.sh` / `gwalk.sh` can everything be reached, `people.sh` / `gpeople.sh` is anybody covered, `film.sh N ID` plays a cutscene and saves pictures, `look.sh`. Cutscene names are in `Scripts/Utilities/Debug_Cutscenes.gd`.
- Look at your pictures, by day and by night, and be strict: would Olly say "no thought in the layout"? Compare with Celeste Harbour.
- Then check: reachability, people, every scene that plays on a changed map, `py -3 -I Scripts/Utilities/content_check.py`, `--headless res://Scenes/Autotest/Dev_Check.tscn -- --scripts`, `--headless --script Scripts/Utilities/verify_schedule.gd`.
- No prints, no comments about history, delete what you replace, British spelling, "Pokemon" and "Cafe" plain in data. Dialogue that mentions something that's gone must be changed too, in the same dry, friendly tone.
- Commit and push to `main` (`Maps: ...`), only your own files. Never force, never rebase. Leave `C:\Pokemon TCG Legacy Astra` and `D:\PKM TCG LEGACY\From ChatGPT` untouched, never commit `Downloads/PAID_FOR_INTERIORS`.
- Finish with one before-and-after picture per map in `Docs/Map_Pictures/After_30_December`.
