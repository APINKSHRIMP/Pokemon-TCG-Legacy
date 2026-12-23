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

## In progress
- H, second half: Neo+ rule, energy gifts, Shining slot, Bill and Uplink, dolls, games champion, silver League Points, buyer, tournament, VS packs.

## Tools
- `Scripts/Autotest/Dev_Check.gd`: compile every script, or picture / auto-advance any map. Options at the top of the file (`--keys=` presses
  keys and takes pictures).
