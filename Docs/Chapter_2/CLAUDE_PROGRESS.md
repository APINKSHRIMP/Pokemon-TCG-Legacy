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

## Waiting for Astra
Maps (the first train and boat stay shut until they exist, so nothing breaks), the three Neo starter decks, Neo, club and leader decks, pack and starter box art, `vs1.json`.
- When `vs1.json` lands: I. VS card effects, one scripted test per card.
- When their decks land: swap Ellie 11 from "Dark Cuties", Pikachu Mum's deck and prizes, extra club decks into a fifth rotation day.
- `content_check` shows one error until `Port_Silver_Station.tscn` lands: the harbour station's door to it.

Played through on grey stand-in rooms, not the real maps: every Port Silver scene and shop. A real match against a Neo leader has not been played, because their decks don't exist yet.

## Tools
- `Scripts/Autotest/Dev_Check.gd`: compile every script, or picture / auto-advance any map. Options at the top of the file (`--keys=` presses
  keys and takes pictures).
