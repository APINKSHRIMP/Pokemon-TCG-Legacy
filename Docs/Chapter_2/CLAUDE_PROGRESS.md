# Claude: progress

Newest at the bottom of each list. Next session: read `PLAN.md` section 2, `CLAUDE_WORK.md`, then this.

## Done
- **A. Rules** (all): medal tiers, League feats on a loss, Hard Mode clock, opening hands for named battles, leader perks, Pikachu Mum's perk.
- **B. Gym Challenge**: deck lock and $50 change at the desk, any order, busy leaders, trio memory, ex leaders days 5-12 once met,
  Coral and Finn at FISH (scene on day 9+), plaza shut until day 9, hall shut until day 13. Code: `Scripts/Global_Scripts/Tournament.gd`
  (the Neo tournament reuses it: add an entry to `INFO`).
- **C. Phone** (`Scripts/Phone/`): home screen, map, Field Guide, calls, messages, music, camera + wallpaper, three games. Lines in
  `NPC_and_Opponent_Data/Phone_Chat.json`. Later: Mum, Dad, Coral and the care worker as contacts; `Phone_Uplink_App.gd` after Bill.
- **D. Menu**: Cards / Stats / Customise / Phone / Options, sub-pages in `Main_Menu_Script.gd` (`TILES`).

- **E. End of chapter 1** (`Scripts/Cutscenes/Gym_Champion_Cutscene.gd`, stages at the top): hall win scene, Ellie's last match, bed, forced credits
  (`Scripts/Global_Scripts/Chapter_Credits.gd`), pass on the mat, Ellie's call, `TRAVEL_FLAG`. All seven steps are in the debug cutscene menu.
  Ellie 11 plays "Dark Cuties" until Astra's best Eevee deck arrives. Station, dock and the care service move into G with the maps they lead to.

- **F. After the challenge** and **G. Travel** (`Chapter.gd`, `Travel.gd`, `Travel_Crossing.gd`, `Pokemon_Sitter.gd`): closing chapter 1, trains and the Sea
  Gallop, a day count per region, Primrose's care service.
- **H, first half: Port Silver story** (`Silver_Story.gd` lists the stages; scenes in `Scripts/Cutscenes/Silver_*`, `Train_*`, `Burglar_Cutscene.gd`; people in
  `Characters/Story_Cast.json`; `Theft.gd`; `Guest_Bed.gd`). The first train waits until the maps in `SilverStory.NEEDED_MAPS` exist. All of it is in the debug cutscene menu.

- **H, second half** (`Silver_Services.gd`, `Tournament_Desk.gd`, `Tournament.gd` "neo", `Neo_Tournament_Hall.gd`, `Neo_Champion_Cutscene.gd`, `Neo_Rules.gd`, `Dolls.gd`,
  `Pokemon_Storage.gd`): Neo+ rule, Special Energy gifts, Shining slot, Neo League and points shop, Bill's Uplink, dolls, games champion, card buyer, gift shop, food hall,
  restaurant, the tournament (entry from the day the bags are back, leaders from day 10), 10 VS packs and VS packs at $300, `neo_champion` in the debug cutscene menu.
- **Southern Island shops**: 18-card pack hut (opens when si1 is complete), gifts, bait, captain, Alolan evolutions (Raichu added).
- **Phone**: Mum, Dad and Coral, and Port Silver lines for everybody (the `silver` blocks in `Phone_Chat.json`).

- **24 December, the night shift:** the biker gang (20, days 1 onwards at Celeste, then Port Silver); all maps joined up and playable from the first train to the bags coming back; every indoor and outdoor
  place on the island and in Port Silver rebuilt at Celeste's scale (`Scripts/Utilities/Room_Builder/`); 36 Port Silver opponents on days 1 and 2; the 80 club decks with their rules; evolution items to find; Silver and
  Gold theme; the holo pattern follows the artwork; the full check in `Docs/FULL_CHECK.md`.

- **24 December, daytime. I and J:** the VS set (effects in `VS_Effects.gd`, reprints, Technical Machines, search, shiny, medal), the 114 people of days 3 to 7, the eight Neo leaders with their rules in `Characters/Story_Cast.json`, and the
  tournament opened and played through. Decks tuned with the match tester.

- **24 December, evening:**
  - **The train ride** (`Train_Ride_Cutscene.gd`, `Train_View.gd`, `Passing_Scenery.gd`): 17:00 to 21:00 with the view going past, the lit city, the train slowing down, the announcement, everybody fetching their bags, the platform coming to rest at the doors.
    The same view in every train and boat crossing (`Travel_Crossing.gd`).
  - **Friends walking together** (`Party_Cutscene.gd`: `walk_party`, `behind_the_door`, `gather`): nobody stands on or walks through anybody in any of the 110 debug scenes (`--overlaps`).
  - Pikachu's cry was silent (mp3 named ogg); the phone map in the hotel rooms and the Neo hall; Mum and Dad's banner; all 142 VS illustrators read off the real cards; every screen on 21:9 and 4:3.
  - For Astra on D: every official front in game size, the original artwork, every set's logo, and `Card Maker/Pack kit` with two finished fronts.

- **25 December, night: the search for gaps in chapters 1 and 2 (done).** Every slot swept for somebody to play and every friend's line checked against the day.
  Friends in Port Silver have lines per stage, are in one place at a time, and are away while they're in Goldridge. The 23 Wizards promos nobody could get have a giver.
  Port Silver has its own TV programmes (`region` key in `TV_Programmes.json`; none = Celeste Harbour). Gym staff know the champion. Mum and Dad's lines move on after day 5.

## Next
- **Packs:** done by Claude, in main. The versions on Astra's branch don't go into main.
- **VS and Southern Islands cards: done** (all 142 and all 18, foil masks rebuilt, seen in a match). Scripts: `D:\PKM TCG LEGACY\Card Maker\VS and Southern Islands card scripts`.
- **83 new people** from the sprite kit (`Room_Builder/gold_guest_builder.py`): `GoldGuest_01` to `_24` old town, `_25` to `_42` aquarium, `_43` to `_60` ridge and mine, `_61` to `_63` finalists, `_64` to `_83` Town Hall club.
- After each of Astra's pushes: replay the story scenes, the doors and the walk check on the maps it changed.
- After new card pictures for Pokemon VS: rebuild its foil masks (`Scripts/Utilities/card_foil_build.py`) and look at the proof, or the shine lands on the wrong part of the picture.
- Olly's decisions are at the end of `Docs/FULL_CHECK.md`.
- Chapter 2.5 and the mirror are built: `Docs/Chapter_2_5/PROGRESS.md`. Morty hands over the mirror at the end of the Neo final.
- All Port Silver, lake and island maps looked at again after Astra's last push (25 December): building sizes right, the two arcs on the card hut's floor gone.

## Tools
- `Scripts/Autotest/Dev_Check.gd`: compile every script, or picture / auto-advance any map. Options at the top of the file (`--keys=` presses
  keys and takes pictures).
