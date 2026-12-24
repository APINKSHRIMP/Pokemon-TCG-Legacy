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

## Next
- Astra's people for days 3 to 7 are in `Inbox/11` to `14`: 114 opponents to place.
- The eight Neo leader decks are Astra's first versions: test, tune and rate them. `vs1.json` holds all 142 cards; Astra is drawing 53 to 142. Then I. VS card effects, one scripted test per card. The Neo Tournament's desk stays shut until
  the set is in `Set_List.json` (`Tournament.is_ready`).
- 20 more club decks are in `Inbox/Done/decks_club_06.json` without people: a fifth rotation day (`authored_through` 12, period 5) once 20 more people are chosen.

## Tools
- `Scripts/Autotest/Dev_Check.gd`: compile every script, or picture / auto-advance any map. Options at the top of the file (`--keys=` presses
  keys and takes pictures).
