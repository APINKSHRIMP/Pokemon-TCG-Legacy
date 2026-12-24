# Astra: your half of Chapter 1 completion and Chapter 2

You are building new content for Pokemon TCG Legacy, a private, free, single-player fan game in Godot 4.6.1 (GDScript). Another AI,
Claude, is working on the same game at the same time. You make things that arrive as **new files**. Claude changes the existing code
and joins your work into the game.

**Changed on 2026-12-23, after your last session: Southern Island (now 22 decks, a kiosk and three Kahunas), the new Port Silver markers in section 10, and what
Bakushin is.** Your finished work all still counts. The agreed story is `Docs/STORY.md`; you only need its sections 1, 3 and 4. Chapter 2.5 is section 11 here, last of all. Chapter 3 is not your job yet.

Read `Docs/Chapter_2/PLAN.md` first (section 2 is the owner's final word, except where `Docs/STORY.md` is newer), then `Docs/Chapter_2/BRIEF_ORIGINAL.txt` for the detail of
each map, deck group and shop. "Olly" is the game's owner and also a character in it.

**Work through everything here without stopping to ask or to wait for a playtest.** Choose something sensible, write it down in
`Docs/Chapter_2/ASTRA_PROGRESS.md`, and carry on. Update that file after every finished item, so a new session can pick up from it.

---

## 0. START HERE (24 December 2026)

**1. Get in step with `main`, in this order.**
- Your 20 day-two decks and the three Neo starter decks are **already in `main`**: I took them from your folder, put right one with five Mareep in it and evened the starters out (48 to 56% against each other).
  **Delete your own uncommitted copies of those 23 decks first** (the starters are in two folders), or git refuses the merge. Commit anything else you have half done.
- `git fetch`, then merge `origin/main` into `astra`. Take the `main` side of any clash in a Port Silver, island, lake or train file.

**2. The scale is fixed. Please leave these maps alone.** Every indoor place on Southern Island and in Port Silver, the train, the tournament rooms, the city, the lake and the phone's pictures of all three outdoor maps have been
rebuilt at Celeste Harbour's scale. They are now **made by scripts** in `Scripts/Utilities/Room_Builder/`, so anything changed by hand in those scenes is lost the next time one is built. If something there needs changing, change the script.

**3. What is left for you, in order.**
1. **Port Silver, day 3 and the four-day rotation** (section 8): at least 6 new opponents in each time slot on day 3, then 4 to 6 a slot on days 4 to 7. Days 1 and 2 (36 opponents, 43 townsfolk) are placed. People go in by marker name or
   by position in `Characters/Port_Silver.json`, `Port_Silver_Lake.json` and the shops' files, only where nobody stands yet.
2. **The eight Neo leader decks** (section 10). The Neo Tournament's desk stays shut until all eight exist **and** the VS set does, because its prize is ten VS packs.
3. **The VS set** (section 6). The eight leaders' Pokemon first.
4. Goldridge (section 11), last.

**4. The rules for anything new, Goldridge included.** Measure it against Celeste Harbour before you place it, in game pixels, width x height:

| Thing | Size |
|---|---|
| Single bed | 32 x 55 |
| Stool | 12 x 14 |
| Table for two to four | 31 x 35 |
| Pot plant | 17 x 23 |
| Window | 30 x 20 |
| Door mat | 25 x 14 |
| Hotel lobby, whole room | 256 x 208 |
| House, from outside | about 70 x 80 |
| Palm tree | about 36 wide |
| Street lamp | about 44 tall |
| Bench | about 28 wide |

- One pixel of art is one pixel of the game, everywhere. Art drawn for a 32 x 32 grid is halved exactly (nearest neighbour), never scaled by an in-between amount.
- Small furniture in a huge room looks empty: make the room smaller too.
- **A counter's solid part must end no lower than 30 px below its keeper's position**, or the player cannot reach far enough to talk to them. Half the shops had this.
- A sign you can read answers before a person does: keep its area 40 px away from anywhere somebody stands.
- Build rooms with `room_kit.py` and towns with `town_kit.py` if you can: collision, drawing order, lights at night, doors and markers come out right by themselves. `build_rooms.py --look FOLDER` draws them without touching the game.

---

## 1. Where you work

- Your copy of the project is `C:\Pokemon TCG Legacy Astra`, on git branch `astra`. **Never edit `C:\Pokemon TCG Legacy`**: Claude and
  Olly use it live.
- Commit often. To deliver: `git fetch`, merge `origin/main` into `astra`, run the checks in section 9, then push `astra` to `main`
  (`git push origin astra:main`). If the push is refused, merge again and retry. Never force push. Don't use rebase.
- Godot is `C:\Godot\Godot_v4.6.1-stable_win64_console.exe`. New images must be imported before the game can see them:
  `<godot> --headless --editor --path . --quit-after 600`.
- Anything you run in a window goes on the second monitor, muted. Real saves live in
  `%APPDATA%\Godot\app_userdata\Pokemon_TCG_Legacy`: point `APPDATA` at a temporary folder before running the game yourself.
- Source art to use before making anything new: `D:\PKM TCG LEGACY\Unused Assets`, `C:\Users\Olly9\Downloads`, and the tile sheets on
  `C:\Users\Olly9\Desktop` (`GEN3.5.png`, `GEN4.png`, `GEN4CUSTOM.png`, `GEN5BASIC.png`, `GEN5BUILDINGS.png`). Only read image files
  there. Everything else in those folders is personal.

## 2. Files you own, and files you never touch

**Yours:** new files in `Scenes/Map_Scenes/`, `Scripts/Map_Scripts/` (one small script per new map), `Image_Assets/`,
`NPC_and_Opponent_Data/Opponent_Deck_Data/`, `NPC_and_Opponent_Data/Characters/` (new maps only), `NPC_and_Opponent_Data/Pokemon/Spawns/`
(new maps only), `Card_Set_Data/vs1.json`, `Card_Image_Library/si1` and `vs1`, and `Docs/Chapter_2/Inbox/`.

**Never edit:** any existing `.gd` file, any existing map scene, `All_NPC_Constant_Data.json`, `Medals.json`, `League_Config.json`,
`Set_List.json`, `pack_prices.json`, shop files, `Phone_Calls.json`, `project.godot`.

When your work needs an entry in one of those, write it as `Docs/Chapter_2/Inbox/<number>_<what>.json` with a top line `"_for"` naming
the target file, in exactly that file's own format. Claude merges it and moves it to `Inbox/Done/`.

## 3. Order

Do these in order inside each lane, but swap lanes whenever one is blocked. Items marked **FIRST** hold Claude up.

| # | Item | Lane |
|---|---|---|
| 1 | *Done.* Gym Hero decks and Town Hall club decks (section 4) | Decks |
| 2 | *Done.* Mum and Dad overworld sheets, 34 fish sheets (section 7) | Sprites |
| 3 | *Done.* Cold water fishing map | Maps |
| 4 | *Done.* Southern Islands card remakes (section 6) | Cards |
| 5 | *Done.* Southern Island map, interiors, 22 decks, 18 islanders | Maps, decks |
| 6 | *Done.* Port Silver starter decks, Neo pack art, starter box art | Decks, art |
| 7 | *Done.* Port Silver map, station, hotel, restaurant, shops, card mart, train interior | Maps |
| 8 | **Next.** Neo decks for Port Silver and people: day 3 and the rotation | Decks, people |
| 9 | *Done.* Port Silver Lake | Maps |
| 10 | VS set: data and cards | Cards |
| 11 | Leader decks (the hall is done) | Maps, decks |
| 12 | Goldridge, chapter 2.5 (section 11). Only after everything above is delivered | Maps, decks |

---

## 4. Decks

**Format:** `Opponent_Deck_Data/<Deck Name>.json`, a list of `{"count": 4, "id": "neo1-23"}`. Exactly 60 cards, at most 4 of any name
except basic Energy. Card ids come from `Card_Set_Data/<set>.json`. Read what a card does before you put it in: every deck must be a
plan, not a pile.

**Variety is the point.** Look at the ~150 existing decks first. A Stage 2 Pokemon should appear in at most 2 decks across the game,
a Stage 1 in about 3. Trainers and Energy may repeat freely. Build around odd attacks, Powers and card pairs nobody has used.
Fun names, in the style of the existing ones.

**Groups to make**

1. **Gym Heroes (6):** Brock, Lt. Surge, Erika, Koga, Sabrina, Giovanni. Each is built around at least one of that leader's own Pokemon,
   then the best of anything from base to gym. Very hard, 5 stars. Misty has "Dragon Rage" and Blaine has "Incinerator" already.
2. **Town Hall club (at least 48, up to 100):** base to gym cards. Each deck is designed together with a rule from the header of
   `Scripts/Main_Match_Gameplay_Scripts/Match_Effects.gd` that makes it special (extra Energy each turn, raw damage only, no damage but
   effects count, doubled poison, all heads, bench of 3, bigger opening hand). The 31 rule types can be combined. If a great idea needs a
   rule that does not exist, put it in the Inbox as a request. Give each deck its rule and a difficulty.
3. **Pikachu Mum (1):** many different Pikachu cards, genuinely good. Her rule is Pikachu +20 damage and no weakness or resistance.
4. **Ellie's final Eevee deck (1):** the strongest base to gym eeveelution deck you can build and prove.
5. **Southern Island (22):** base to gym cards plus si1, and only the Neo cards an si1 line needs. The si1 cards are clearly the stars. Other Pokemon only support
   them, unless they are in the same family.
   - **18 islanders:** one deck for each si1 card, with 4 copies of it. Easy to medium, 2 to 4 stars, 4 prizes.
   - **3 Kahunas:** hard, 5 stars, 6 prizes, best of 3. Each uses all six of their cards, and no others from si1:
     Nanu `Low Tide` (Tentacruel, Marill, Lapras, Wartortle, Slowking, Pidgeot), Hapu `Overgrown` (Ivysaur, Ledyba, Butterfree, Exeggutor, Vileplume, Mew),
     Olivia `Over the Hills` (Onix, Primeape, Raticate, Jigglypuff, Lickitung, Togepi). Six lines is a lot for 60 cards: 1 or 2 copies of the weaker ones is fine.
   - **Olly (1):** `Beach Day`, the four Water ones: Tentacruel, Marill, Lapras, Wartortle. 3 to 4 stars.
6. **Port Silver starters (3):** Fire+Fighting, Water+Lightning, Grass+Psychic (change the pairs if the cards say so, but every type is
   used once). Neo cards only, Stage 1 at most: Cyndaquil/Quilava, Totodile/Croconaw, Chikorita/Bayleef. Same number of Pokemon, Energy and
   Trainers in each, nearly the same Trainers. No deck should win more than 55% against either of the others over 100 matches.
7. **Neo opponents (at least 150):** 80% use only neo1-neo4. 20% may add Rocket and Gym cards and are for day 5 onwards.
   - Days 1-2: weak, mostly Basics and a few Stage 1s, played for 2 to 4 prizes. Two thirds should lose to the starter decks.
   - Days 3-5: solid Stage 1 decks, a few Stage 2, 4 prizes.
   - Day 6 onwards and the Lake: 6 prizes, hard, real plans. Use real decks from the 2001-02 Modified ("Rocket-On") season as models.
   - Include decks led by Darkness and Metal Pokemon.
8. **Friends in Port Silver:** Ellie eeveelutions, Olly fish, Alexander Porygon and computers. Four decks each, weak to tournament level.
9. **Neo leaders (8):** Falkner, Bugsy, Whitney, Morty, Chuck, Jasmine, Pryce, and Clair hardest. 1 to 3 of their own VS Pokemon each, the
   rest strong Neo cards.

**Never use** in decks for the Challenge, Heroes or Neo: Lass, Energy Removal, Super Energy Removal, Rocket's Sneak Attack, Imposter Oak's
Revenge, The Rocket's Trap, No Removal Gym, Chaos Gym, Here Comes Team Rocket!, Rocket's Secret Experiment-style locks.
Neo decks use nothing older than Team Rocket, except basic Energy.

**Testing:** the game plays itself. Read the options at the top of `Scripts/Autotest/Autotest_Runner.gd`.
`<godot> --headless --fixed-fps 60 --path . res://Scenes/Autotest/Autotest_Runner.tscn -- --matches=100`, about 3 seconds a match.
`--real "--opponent=NAME"` plays an opponent that is already in the game, with their own match rules switched on (until 24 December it left the rules out, so older win rates of anyone with a rule
are wrong). Every deck needs at least 10 CPU against CPU matches with no errors. Replace a deck that never does its plan. Report the win rate and a
1-5 star rating for each in `Inbox/decks_<group>.json`: `{"deck","stars","for","prizes","match_effects","idea","winrate"}`.

## 5. Maps

Study how `Gym_Plaza`, `Verdant_Forest`, `DeepOceanFishing`, `Cafe` and `Hotel` are built (scene, script, doors, NPC and opponent
containers, tile layers, lights) and copy that structure. Rules:

- Script extends `BaseMapScene` and only says what is different, like `Scripts/Map_Scripts/Gym_Plaza.gd`.
- Doors sit under `Door Areas` with `metadata/target_scene` and `metadata/spawn_side`. One door each way between two maps.
- Tiles are 16 px. Art must match the existing Gen 4/5 look in outline, light direction and colour. The player draws in front of or behind
  tall things correctly. Nothing walkable leads nowhere. No visible seams.
- The time of day tints maps by itself: draw everything in daylight.
- Leave room for people. Port Silver needs 60+ standing spots, wide roads and benches.

**The maps**

- **Cold water:** like deep water, with ice floes and gentle snow. Nothing blocks the line south of the boat.
- **Southern Island:** a quarter to half of Celeste Harbour. Sand, palms, wooden huts. South-facing sea fishing. A dock with the Bakushin
  boat. A kiosk in the middle where the Kahuna Challenge is signed up for, three spots of their own for the Kahunas (the shore, the jungle, a rocky rise) and room for 18
  islanders. The fishing spot needs three places side by side. Interiors: card hut, gift hut, and a small lodge with one bed for the player and one Pokemon bed. Use the fisherman's hut in
  Downloads as a bait shop.
- **Port Silver:** the size of Celeste Harbour, paved and built up, little grass. A big train station, freight docks with a crane, containers and
  ships, the plaza circle from Downloads, a large hotel, a restaurant with two tables outside, card mart, food hall, gift and doll shop, town
  hall, houses and flats (flats have a lobby), and the Bakushin tower. Little beach: rocks, small pools, and one big pool to fish in.
- **Hotel:** lobby with desk and lift, sofas for guests, a guest book on the desk and a breakfast table for four, one corridor, three rooms: player, Olly and Ellie, Alexander.
- **Train interior:** cabin seats for four around tables, luggage rack in view behind them, an aisle for the thief.
- **Train at sea:** a wide, looping bridge-and-sea backdrop the train can cross in either direction.
- **Port Silver Lake:** huge inland lake in a forest that looks nothing like Verdant. Different trees, grass and light.
- **Neo tournament hall and reception:** same function as the gym hall, its own look. 8 mats.
- **A phone map picture** of each outdoor map in the style of `Image_Assets/Map_Maps/WorldMap1.png`, with its scale and offset.

**Bakushin tower:** from `_pixel_rocket_tower...png` in Downloads. The R turned upside down and restyled like the b in the Bakushin logo, in
Bakushin colours. That it is an upside-down R is a quiet story clue. Never point it out in any text.

## 6. Cards

**Southern Islands (18):** the dark holo backgrounds make the text unreadable. Rebuild all 18 as clean non-holo cards from one template.
`hybrid_neo_gym_pokemon_tcg_photoshop_template_by_icycatelf...psd` in Downloads is a good base. Take the illustration from the best scan you
can find. **Set all text as real type, never with an image generator.** Words and numbers come from `Card_Set_Data/si1.json`.

**VS (141 + the secret Rocket's Tyranitar):** the same way, in English, set id `vs1`. Card data goes in `Card_Set_Data/vs1.json` in exactly the
format of `neo1.json`. Translate from two independent sources and note any card where they disagree. Do the eight Johto leaders first so
Claude can start on their effects.

**Files:** `Image_Assets/Card_Image_Library/<set>/Large/<set>-<number>.webp`, 600x825, quality 90. Check every finished card at full size and
at 25%: no clipped text, right symbols, right numbers.

## 7. Sprites and other art

- **People:** 256x256, 4 columns of steps by 4 rows (down, left, right, up), WebP lossless in `Character_Sprites/Overworld_Sprites`.
- **Mum and Dad:** `In_Battle_Sprites/0mum.webp` (long grey hair, red and brown dress) and `0dad.webp` (white hair, grey suit, red tie) need
  matching overworld sheets called `0mum.webp` and `0dad.webp`. Start by recolouring or joining existing people, such as `Teacher` and
  `Gentleman5`.
- **Fish:** 34 species have finished sheets waiting. Names must follow the existing pattern (`690_Skrelp.webp`, `690_Skrelp_Shiny.webp`) at
  256x256, plus the Field Guide picture (96x96) made the same way as the others. Regional forms get `_Hisuian`, `_Galarian`, `_Alolan`.
  Missing: Tirtouga Carracosta Pyukumuku Dracovish Mareanie Toxapex Piplup Prinplup Empoleon Eiscue Arctovish Popplio Brionne
  Primarina Sobble Drizzile Inteleon Chewtle Drednaw Dondozo Tatsugiri Anorith Armaldo Lileep Cradily Wimpod Golisopod Klawf Stunfisk
  Clobbopus Grapploct Crabrawler Crabominable Pincurchin. Check the full schedule in `Spreadsheets/Fishing Schedule.xlsx` for others.
- **Bicycles:** cut `bicycles.png` into single bikes and the empty rack in `Image_Assets/Map_Objects/Bikes/`.
- **Packs:** `Image_Assets/Packs/neo1_a.png` and so on, 3 designs per Neo set, plus `si1_a.png` and `vs1_a.png` to `_c`. 457x726, the same crimped
  foil look as `gym1_a.png`. Starter boxes `starterdeck2_a/b/c.png`, matching `starterdeck1_a.png` (455x725).
- **Sleeves:** pick from `Unused Assets/Images/Sleeves`. Gen 2 for Port Silver, tropical and Alolan for Southern Island. List them with prices in
  the Inbox. These sleeve groups are always sold or given together by one person: van_gogh, Type_, Tapu_, Starter_, onions, oricorio,
  pikachu_kzzzap, 24_.

## 8. People

Follow `NPC_and_Opponent_Data/Characters/README.md`. One file per new map. Constant data (sprite, deck, cash, coin) goes to the Inbox.

- 379 characters have both sprites and are used by nobody. Use those. No two people share a sprite, first name or gift coin.
- Never use a sprite of a famous character for an ordinary person.
- Cash is about 15 + 5 x day + 10 x stars + 10 x prizes. No sleeves as match rewards.
- Port Silver days are its own count, starting at 1. New people per time slot: at least 4 on day 1, 5 on day 2, 6 on day 3. After that, a
  4-day rotation with 4 to 6 per slot. Hard Mode has no rematches, so never fewer.
- Beating a Darkness or Metal deck gives one Special Energy of that type.
- Southern Island: beating each islander gives 1 copy of their si1 card. The Kahunas, their rewards, Olly and Ellie are mine.
- Fishing tables, wild Pokemon and flocks for each map follow the spreadsheet. Alolan forms live only on Southern Island.
- Dialogue: short, funny, natural British English. Two sentences is plenty. People have lives outside of cards. Nobody explains rules the game
  already shows. Never say "good morning" directly: write `Good [TIME]`. Bakushin is a huge national company
  that owns a bit of everything (trains, boats, shops, building work), not a villain. Team Rocket are harmless, badly organised and can't spell.

## 9. Checks before each delivery

1. `py -3 -I Scripts/Utilities/content_check.py` shows 0 errors.
2. Every new script passes `<godot> --headless --path . --check-only --script <file>`.
3. Every new map loads, every door works both ways, and you have looked at a screenshot of all of it in day and night.
4. `<godot> --headless --path . res://Scenes/Autotest/Dev_Check.tscn -- --map=NAME --walk --out=FOLDER` walks every new map: nobody listed as `CAN'T TALK`, and the picture it saves shows no way out of the map.
5. Decks have been played as in section 4.
6. No debug prints, no leftovers, no comments about what the code used to do.

## 10. Names Claude's code already looks for (use exactly these)

**Scenes** in `Scenes/Map_Scenes/`, with a script and a Characters file of the same name:
`Southern_Island`, `Southern_Island_Card_Hut`, `Southern_Island_Gift_Hut`, `Southern_Island_Bait_Hut`, `Southern_Island_Lodge`,
`Port_Silver`, `Port_Silver_Station`, `Port_Silver_Hotel` (lobby), `Port_Silver_Hotel_Corridor`, `Port_Silver_Hotel_Room` (player),
`Port_Silver_Hotel_Room_Olly_Ellie`, `Port_Silver_Hotel_Room_Alexander`, `Port_Silver_Restaurant`, `Port_Silver_Card_Mart`,
`Port_Silver_Food_Hall`, `Port_Silver_Gift_Shop`, `Port_Silver_Town_Hall`, `Port_Silver_Flats`, `Port_Silver_Lake`, `Train_Interior`,
`Neo_Tournament_Reception`, `Neo_Tournament_Hall`.

**Marker2D nodes** at the scene root, so cutscenes and travel know where to put people:
- `Southern_Island`: `Boat_Arrival` (the player steps off here), `Boat_Captain`, `Kiosk` (behind its counter), `Kahuna_Nanu`, `Kahuna_Hapu`, `Kahuna_Olivia`, `Points_Shop`
  (next to the kiosk), `Fishing_Player`, `Fishing_Olly`, `Fishing_Ellie`.
- `Port_Silver_Station`: `Train_Arrival`, `Station_Staff`, `Police_Officer`.
- `Port_Silver`: `Hotel_Front`, `Station_Front`, `Rock_Pool_Olly`, `Docks_Alexander`, `Lake_Entrance`, `Burglar_Start`, `Burglar_Escape`,
  `Rock_Pool_Ellie`, `Rock_Pool_Player` (beside Olly), `Docks_Bill` (beside Alexander), `Tower_Front`, `Silver_Meet` (a busy corner near the card mart).
- `Port_Silver_Hotel`: `Mum`, `Dad`, `Reception_Desk`, `Lift`, `Guest_Book`, `Guest_1` to `Guest_4` (sofas and by the window), `Mr_Smiht`, `Breakfast_Player`, `Breakfast_Ellie`,
  `Breakfast_Olly`, `Breakfast_Alexander` (one table). `Port_Silver_Hotel_Room_Olly_Ellie`: `Olly`, `Ellie`, `Visitor`. `Port_Silver_Hotel_Corridor`: `Lift`. `Port_Silver_Hotel_Room`: `Bed` (the middle of the bed).
- `Southern_Island_Lodge`: `Bed`, `Pokemon_Bed` (where the follower curls up).
- `Port_Silver_Card_Mart`: `Deck_Seller`, `Pack_Seller`, `Card_Buyer`, `Ellie`.
- `Port_Silver_Town_Hall`: `Registrar` (Neo League desk), `Points_Shop`.
- `Port_Silver_Restaurant`: `Server` (behind the counter), `Games_Champion` (at a table, with room to stand below), `Table_Player`,
  `Table_Ellie`, `Table_Olly`, `Table_Alexander` (one table for four).
- `Port_Silver_Gift_Shop`: `Gift_Seller`, `Doll_Seller`. `Port_Silver_Food_Hall`: `Food_Seller`.
- `Southern_Island_Card_Hut`: `Card_Seller`. `Southern_Island_Gift_Hut`: `Gift_Seller`. `Southern_Island_Bait_Hut`: `Bait_Seller`.
- `Neo_Tournament_Reception`: `Desk`. Its script is yours, a plain `BaseMapScene`.
- `Neo_Tournament_Hall`: use my script `Scripts/Map_Scripts/Neo_Tournament_Hall.gd`. One marker per leader where they sit: `Falkner`, `Bugsy`, `Whitney`,
  `Morty`, `Chuck`, `Jasmine`, `Pryce`, `Clair` (Clair's table is the grand one), plus `Announcer`. A Node2D called `Seats` holds one Marker2D per crowd seat,
  named `Left_1`, `Left_2`, `Top_1`, `Right_1` and so on by the side of the hall they are on. The crowd fills itself.

Every seller stands behind a counter or table with one free tile in front, facing down.

**Neo leader decks** (section 4, group 9) are looked up by these names: Falkner `Violet Skies`, Bugsy `Hive Mind`, Whitney `Milk Money`, Morty `Curtain Call`,
Chuck `Waterfall Training`, Jasmine `Iron Lighthouse`, Pryce `The Long Winter`, Clair `Dragon's Den`. They follow the Neo+ rules. Each leader has a rule that only
helps their own named Pokemon (Falkner's retreat for free, Jasmine's take 10 less, and so on; see `Characters/Story_Cast.json`), so their VS Pokemon must matter.

**The VS set** needs `Card_Set_Data/vs1.json` plus an entry in `Set_List.json`, and every card in it needs a `rarity`, or its packs hold 6 random cards. si1 has none on purpose.
- `Train_Interior`: `Seat_Player`, `Seat_Ellie`, `Seat_Olly`, `Seat_Alexander`, `Luggage_Rack`, `Thief_Enter`, `Thief_Exit`.

**The train crossing the sea** is a picture, not a map: `Image_Assets/Map_Objects/Train/Sea_Backdrop.webp` (at least 1920x540, joins up left to
right) and `Image_Assets/Map_Objects/Train/Train.webp` (side view, facing right, see-through background). The Sea Gallop needs the same: `Image_Assets/Map_Objects/Train/Sea_Gallop.webp`.

**Starter decks:** `Neo Fire Fighting Deck.json`, `Neo Water Shock Deck.json`, `Neo Grass Psy Deck.json`, one copy of each in
`Player_Data/Starter_Decks/` and one in `NPC_and_Opponent_Data/Opponent_Deck_Data/` (Ellie plays them). Box art, in that order:
`Image_Assets/Packs/starterdeck2_a.png`, `_b`, `_c`. Neo packs: `neo1_a` to `neo4_c`.

**The story's own people are done** (`Characters/Story_Cast.json`): the family, the friends, the police sergeant, the thief, every shopkeeper and desk in the scenes
above, Bill, all eight leaders and the announcer. Leave them out of your map files, and don't reuse these sprites: `KahunaNanu`,
`KahunaHapu`, `KahunaOlivia`, `Silver`, anything starting `TeamAqua` or `TeamMagma`, `0mum`, `0dad`, `Policeman3`, `Policeman4`,
`Owner`, `Courier`, `Burglar`, `DepotAgent`, `OfficeWorker_M5`, `Skier_F`, `Sailor3`, `PokemonBreeder_F4`, `Beauty6`, `Beauty7`, `PunkGirl2`, `Bill`, `StreetBoy`,
`TrialGuide_M`, `Lana`, `Burglar_Guest`, `Veteran_M4`, `ParasolLady`, `ParasolLady2`, `Youngster7`, `RisingStar_F`, `Gentleman9`, `Swimmer_M4`, `Fisher_M6`, and the Johto `Gym_Leader_*`. Their first names are taken too:
Bertram, Cornelius, Silas, Jaxon, Augusto, Romy, Odette, Zeke, Kailani, Nalu, Makoa, Marlow, Nanu, Hapu, Olivia, Silver, Keoni, Leilani, Trevor.

**Coins already promised:** everything in `cosmetic_shop_inventory.json`, the leaders' (`Lugia Silver`, `Celebi Green`, `Blissey Pink`, `Umbreon Black`, `Lucario Gold`,
`Steelix Silver`, `Suicune Silver`, `Dragonite Gold 2`), and `Pikachu Silver 2`, `Crobat Pink`, `Azumarill Blue`, `Croconaw Silver`, `Manaphy Blue`, `Zzzz Lillie Purple`. Don't give them to opponents.

**The Cool Guy Biker Gang (mine, people and decks).** Twenty of them follow the player to Port Silver. Please give them somewhere to be:
- `Port_Silver`: a scruffy car park or yard under the railway arches, with parked motorbikes, and `Gang_1` to `Gang_10` spread round it. Also `Gang_Street_1` to `Gang_Street_4` about the city.
- `Port_Silver_Lake`: `Gang_1` to `Gang_4` near the entrance.
- Taken sprites: `Biker`, `Roughneck`, `StreetThug`, `Rebel`, `PunkGuy2`, `TeamSkull_M`, `TeamSkull_F`, `TeamGalactic_M`, `TeamGalactic_F`, `TeamPlasma_M`, `TeamPlasma_F`, `TeamPlasma_M2`,
  `TeamPlasma_F2`, `TeamRocket_M2`, `Cyclist_M`, `RollerSkater_F`, `NinjaBoy2`, `Smasher`, `Striker`, `BlackBelt5`.
- Taken names: Kev, Paul, Wayne, Jinx, Spike, Dazza, Shaz, Orson, Stella, Gavin, Maude, Rodney, Trish, Leroy, Nigel, Kelly, Shane, Bernadette, Lee, Clint.
- Taken coins: every `Darkrai`, `Zoroark`, `Yveltal`, `Tyranitar`, `Team Plasma`, `Hydreigon`, `Absol`, `Sableye`, `Dusclops`, `Giratina`, `Roaringmoon` and `Zz Charizard Black` coin still unused, and
  `Zzzz Acerola Purple`, `Leafeon Green`, `Zz Necrozma Gold`, `Zzzz Lillie Purple`, `Croconaw Silver`. There aren't enough unused coins for everybody: when they run out, leave the coin off.

**One new sprite pair (done, thank you, and in use):** `Burglar_Guest.webp`, overworld (256x256 sheet) and battle: the `Burglar` with no cap, a loud holiday shirt and a very fake moustache. Recolour or join
existing people. He is "Mr Smiht", a hotel guest, and it should be just possible to recognise him.

**Done, so not needed from you:** dolls, the silver points icon, sleeves for sale in both places, a normal-coloured Alolan Raichu.

**Already used in the Town Hall, don't use again:** the ~80 people in `Characters/TownHall_Upstairs.json` (sprites, names and coins), plus the sprites
`StaffMember`, `TeamRocket_M3` and `OfficeWorker_F2`. Bikes are done: `Image_Assets/Map_Objects/Bikes/Bikes.png`.

## 11. Goldridge (chapter 2.5, the e-Card era). Do this last

Read `Docs/STORY.md` section 5. The player reaches it by train or by Sea Gallop once the Neo Tournament is won. Cards: `ecard1` Expedition, `ecard2` Aquapolis, `ecard3` Skyridge.

**The city:** an old gold-mining city stacked up a mountainside above the sea, in three levels joined by a cable car. Same rules as section 5. Nothing like Port Silver: stone steps, terraces, copper roofs,
mine carts, lanterns, waterfalls, mountain flowers.

| Scene | What it is |
|---|---|
| `Goldridge` | The harbour and old town: Sea Gallop dock, station, market, hotel, homes, a shut gold mine, the lower cable car stop |
| `Goldridge_Station`, `Goldridge_Hotel`, `Goldridge_Hotel_Room`, `Goldridge_Card_Mart`, `Goldridge_Food_Hall`, `Goldridge_Gift_Shop`, `Goldridge_Town_Hall` | As in Port Silver, own look |
| `Goldridge_Aquarium` | Built into the cliff: glass tunnels, big tanks, a quiet pool to fish in |
| `Goldridge_Ridge` | Above the clouds: snow patches, viewpoints, wild flowers, the upper cable car stop, the Silph Co building |
| `Goldridge_Silph_Lobby` | The launch: a stage, a podium, a crowd, demo tables |
| `Goldridge_Championship_Hall` | 64-player bracket: one grand table in the middle, 8 ordinary ones, a giant blank screen on the back wall (at least 320x160, I draw the bracket on it) |

**Markers,** same names and meaning as Port Silver: `Boat_Arrival`, `Boat_Captain`, `Train_Arrival`, `Station_Staff`, `Reception_Desk`, `Lift`, `Bed`, `Deck_Seller`, `Pack_Seller`, `Card_Buyer`, `Registrar`,
`Points_Shop`, `Food_Seller`, `Gift_Seller`. Also `Cable_Car` on both levels; `Podium`, `Alexander`, `Bill`, `Giovanni`, `Crowd_1` to `Crowd_12` in the Silph lobby; `Table_Player`, `Table_Rival`, `Host` and a
`Seats` node (as in the Neo hall) in the championship hall.

**Decks:** 60 opponents. e-Card sets only, plus basic Energy: 24 easy to medium Expedition ones for the old town, 18 medium to hard with Aquapolis for the aquarium, 18 hard with Skyridge for the ridge. Six more, 5 stars,
for the championship: three strangers, then `Alexander e-Card Final` (Porygon and machines), `Olly e-Card Final` (fish), `Ellie e-Card Final` (Eevee's evolutions, the best deck of the era). All the variety, testing and
rating rules in section 4 still apply.

**Packs:** `ecard1_a` to `ecard3_c`, three designs each.
