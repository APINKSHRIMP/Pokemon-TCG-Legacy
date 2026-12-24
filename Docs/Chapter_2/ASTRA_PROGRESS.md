# Astra • Chapter 2 handoff

## Starting point

- Read the four handoff files in order. PLAN §2 takes precedence. Working only on `astra` in `C:\Pokemon TCG Legacy Astra`, starting at `c32ee4f3`.
- Clean baseline on 23 Dec 2026. The content check found 0 errors, 9 warnings and 23 to-do items. Five deck-name case warnings, the travelling Captain and three copy limits in unused TEST pre-date this work.
- All Godot probes run muted with temporary APPDATA. Card reference data comes through GameDataManager. Shared edits go to Claude via Inbox. Use only supplied art for existing characters.
- In progress — FIRST Gym Hero and Town Hall decks, parent and fishing sheets. No prior Astra items were marked complete.

## FIRST handoff

- Fish sheets complete. All 34 missing species have normal and shiny 256×256 walk sheets and 96×96 guide pictures (136 new WebPs). Checked the four directions against both portraits and verified the decoded pixels. Used the named Gen 9 followers for Alola, Inteleon and Gen 9, SageDeoxys for the other Gen 8 sheets and the supplied D: sprites for the rest. Chose Ice Face Eiscue, Curly Tatsugiri and ordinary Stunfisk. The D: numbered 771 sheet depicts a different species.
- Schedule decisions for Sheet1 rows 36–67 — use the existing regional Corsola and Qwilfish, both striped Basculin and a scaled-up Crustle. Normalise spelling to Empoleon, Popplio, Drizzile, Clobbopus and Crabrawler. No spreadsheet edit.
- Claude follow-up — initial import identified MP3 data in Audio/Cries/025_Pikachu.ogg and 025_Pikachu_Female.ogg. Godot rejects those as Ogg Vorbis. Audio is outside Astra ownership. The first two harness matches completed with no gameplay problems.
- Parent sheets complete. 0mum and 0dad use Clerk_F and Gentleman5/Waiter2 with palettes and clothing matched to the battle portraits. All four rows use identical stand frames in columns 1 and 3. Reviewed the walk cycles at native size and 3×, then checked lossless decoding.
- Checked in Godot 4.6.1 after importing. ResourceLoader found all 138 new textures, all 1,088 fish frames are populated, both parent idle pairs match, and content_check reports 0 errors. Next FIRST deliveries are the Heroes and upstairs club.

- Gym Heroes ready for placement — six new lists plus existing Dragon Rage and Incinerator. See Inbox/decks_heroes.json. 192 games (24 each, 6 prizes, both seats CPU, shipped weights). 116 wins. No crashes, rules errors, card errors or unfinished games. Each has at least 21 clean games. Seven games had AI decision advisories. Skipped attack or missed KO seeds are 238008, 252006, 253006, 247008, 253011, 252008 and 246011. All are in existing gameplay code. Keep Sabrina’s deck key Night Shift even if a stronger variant wins the ongoing comparison.
- Reporting convention — winrate is a fraction, from the listed deck’s perspective. The headless probe subclasses the project Autotest_Runner outside the repo to apply the exact match_effects and capture attack usage, without editing game scripts. All new lists checked against the name cap, total, era and evolution lines. Hero benchmark opponents are Hay Maker Lite, Dragotoise, Fancy Footwork, Calm and Fury, Rapid Photosynthesis, Jungle Migraine, Dark Rainstorm, Do The Wave, Neuron Connection, Energy Recoupling, Conversion 4, Trapped then Bait and Switch, Big Fish Small Fish, Weedsprayer, Outstall the Wall, Tentacle Retreat, Lot Of Char, Confusing Petals, Jungle Migraine, Conversion 3, Dark Cuties, Make the Ground Shake, Guaranteed Infliction.
- Club status — 100 candidates covering the 30 entries in Match_Effects.KNOWN_TYPES. Only send the lists that complete the tests. No Stage 2 over two or Stage 1 over three from club additions. Outstanding test runs in temporary AstraCh2-5fc715f1 are club1, club234, sab. Run fresh matches for Two for Flinching with the final roster, and for club5 and club6.
- Club 001–016 finished. Inbox/decks_club_01.json is the first of the numbered batches. 192 games against 12 distinct lists, at least 11 clean for each deck, one skipped attack and one missed KO logged as CPU advisories. Both still won. A Bit Peckish used the raw damage path which skips normal attack messages, 12/12 wins. Ratings reflect measured wins. Added coverage of Claude’s six new perk types to the remaining candidates, now 36.
- Bench test correction in progress. Seed 435005, A Bone to Pick vs Jungle Migraine, heads and a 2-seat bench, 4 prizes. At turn 1 CPU had three Pokémon benched. CPU_AI.gd select_opponent_pokemon_for_setup uses three seats even if the rule sets a lower limit. For Claude if offering tighter caps later, clamp the opening bench to get_max_bench_size() too. All six affected club rules now use three seats. Retest with tag bench3, superseding those rows in club234 and club56.
- ColdWaterFishing finished. Scene and Cold_Water_Fishing.gd, custom floes combining GEN4CUSTOM.png ice and new pixel art, gentle snow, sea FX, 2 lamps, one south fishing strip and four five-species tables from Fishing Schedule Sheet1 A36:D41. Captain is deliberately the same person on all three maps, including Bedtime at sea. Flows use MapManager._sail_to, no door warp. Port → Cold → Port tested in Godot via that function, including arrival by captain, movement to the rail, a real cast, all four tables and no ice rectangle in the fishing zone. Full day and night views inspected. No parse errors in --check-only (expected autoload diagnostics), 271 scripts compiled with autoloads, 0 failures. Content check 0 errors. After Claude’s phone merge an import was needed to register Phone before MapManager could compile. Baseline UID/path warnings also occur in the Deep Ocean reference.
- Claude hooks 01–04 in Inbox. Merge species by key, preserving any additional fields. Add ColdWaterFishing to Scene_Cache_Script.gd SCENES_TO_PRELOAD and verify_schedule.gd MAPS [1, 3]. Captain should offer Cold Water with its permit and sail back to Celeste from either boat, no elapsed time. Handle permit sale and Olly’s call in shared systems. Player fishing works at (531, 353), landing is by the captain (531, 309). Phone chart scale 0.5, offset (200, 104), separate 928×640 image. Travel through the new menu awaits the shared hook.
- Club 017–032 finished, Inbox/decks_club_02.json. 198 games including 6 extra for Cold Reading (12/18 wins, 13 clean). Each list clears ten unflagged games. The 17–32 rows involving bench limits use the new three-seat rules tested in bench3. Poison-only No Hands won all 12 games. The rules let Dark Gloom use Pollen Stench 41 times in The Night Porter.
- Club 033–048 finished. Inbox/decks_club_03.json. 192 games, at least 11 clean per list. Two for Flinching uses the final roster. Raw-damage evidence from the battle messages, including Ancestral Memory and Take Down, backs up the attack plan for Sealed With a Kick. Every raw-only list had three extra games to capture announced attacks outside the normal event log.
- Club 049–064 finished. Inbox/decks_club_04.json. 192 games, at least 11 clean per list. The failed seed 435005 now passes the three-seat version of A Bone to Pick. Replaced the first Heads I Win list because the CPU did not choose Miraculous Comeback. The final list won 8/12 and used Giant Growth 13 times.
- Club 065–080 finished. Inbox/decks_club_05.json. 192 games, at least 11 clean per list. Closing the gap between idea and play, Hospital Pass moved damage via Strange Behavior 39 times, Safety Glass used Double Razor Leaf 34 times, and A Sporting Chance used Pendulum Curse 12 times. Little Sleepers, Bell Ringers and The Long Arm are the three-seat versions.
- Southern Islands cards finished. 18/18 res://Image_Assets/Card_Image_Library/si1/Large images imported and loaded in Godot at 600×825. Keiko Fukuyama and Naoyo Kimura illustrations and earlier-stage portraits cropped from the supplied scans. Icycatelf hybrid Neo/Gym PSD frame, colours and energy orbs, project palm mark. Set all text as type from GameDataManager’s si1 data. Used national number and type on the ribbon since levels and size are absent. Attack text checked word for word during layout. Every WebP at quality 90 was inspected at full size and 25% and compared byte for byte to the delivered copy.

## Resumed on the revised work order

- Merged through e2129eee and read the updated ASTRA_WORK and STORY sections 1, 3 and 4. Use 18 islanders, three Kahunas and Olly. Use the new marker list. Claude has handled dolls, points, bikes and sleeve stock. The shared TrainStation now has a door to Port_Silver_Station. This causes the only content error until that station lands. Hold delivery until green.
- Club 081–100 finished. Inbox/decks_club_06.json. 294 completed matches, at least 12 clean per list, 15 games with CPU decision flags. Three null prize counts in the temporary job builder were rejected and replayed with six prizes. Empty results excluded. An Ill Wind had a second set of 14. Unfair Exchange relies on Triple Cannon and Dragon Tornado in actual play. All 100 club decks are now ready.
- Pikachu Mum finished. Many Happy Returns won 21/24 at four prizes with the three named effects, including ten or more Birthday Surprise attacks. No CPU flags. Give the birthday promo through the existing story hook.
- Ellie finished. A Spark Between Friends won 18/24 at six prizes, 22 games without CPU advisories. The prior matched comparison of four finalists went 14, 13, 18 and 16 wins out of 24. Chose the dual Jolteon lines that won 18. See Inbox/decks_finals.json.
- Islander decks finished. One four-copy focus for every si1 card in order in Inbox/decks_island.json. 252 matches, at least 11 clean apiece. The CPU used all 18 featured cards, including 20+ Rainbow Waves. Togepi is an easy first win, Pidgeot and Jigglypuff are the tougher locals.
- Kahuna decks finished. Hapu won 11/14 and Olivia 10/14. Nanu originally won only 5/14. Three alternatives on identical seeds won 6, 8 and 4. Chose the 8/14 list with 14 clean games, all six species attacking, and three Breeders to go from Pidgey straight to Pidgeot. Use six prizes, best of three for all three.
- Beach Day finished. Olly won 8/14, 14 clean games, all four Water species attacked. All 22 island lists have 60 cards, era and copy checks passed. Use four prizes outside Kahuna matches.
- Southern Island, lodge, bait hut, gift hut and card hut built and inspected in Godot by day and night. Fixed the scene ordering so every door shape loads. Moved bait hut 51 px inland after an immediate return on exit. Godot then recorded all 8 transfers with the expected spawn coordinates. All 311 project scripts compile with autoloads. Standalone --check-only reports inherited GameState and MapManager lookup errors as on Cold Water. Existing missing UID bu728heuvb32t and resource shutdown diagnostics persist.
- Southern Island map data and art include the ten required outdoor markers, a central striped kiosk, 3 fishing places, a bed and follower bed. Phone map scale 0.5, zero offset, 1024×768. Merge World_Map via 07. Fishing/Alolan placements follow Sheet1 rows 44–49. Merge 05 by species key before testing the new catches.
- All 18 islander identities and rewards in Inbox/06_islanders.json, one si1 card each. 18 distinct free sprites and coins. Placement file staged outside the project at TEMP/AstraCh2-5fc715f1/Southern_Island.json pending the constants merge, since content_check rejects placements first. Story cast, Kahunas and signup belong to Claude.
- Merged the revised biker and Goldridge instructions through 63b3dc76. Swapped three reserved island coins. Added the island ground flock. Goldridge only follows completed chapter 2.
- Train interior and crossing art finished. The four seats face inwards, luggage visible above the aisle. Shared seamless 1920×540 sea loop. Rails at the height of the wheels, Sea Gallop in the foreground. First arrival was after last departure as designed. The next morning Travel.ride_train landed exactly on both Train_Arrival markers in turn.
- Port Silver, station, hotel lobby, lift corridor and all three rooms complete. Hotel sign reads The Silver Quay. Station forecourt, police, three rooms, beds, breakfast, ledger, family and guest markers in place. The yard west of the station has arches, six motorbikes and ten Gang spots. Four Gang_Street points around town.
- Card Mart, Town Hall, flats, restaurant, gift shop and food hall complete. Existing story cast supplies sellers. Train, lodging, market, docks, tower and rock pools use section 10 markers. Map chart in 08, scale 0.25 and zero offset. Residential homes have solid fronts. No generic city opponents placed yet.
- Lake complete, with 4 gang spots, north-bank casting and a tree-lined circuit. Lake chart scale 0.32, zero offset in 09. Fishing Schedule rows 51–67 and wild tables in both areas, with species additions in 10. Big Crustle has its own roll with big and fish_size overrides. Claude needs to honour row overrides in Fishing_Data since it currently reads species size.
- Neo hall and reception complete with 8 marked mats and 30 seats. Using Claude’s existing hall script. Leader decks await VS. Built the full connected map group together because the shared station and city doors require every destination present to pass the checker.
- Checks for this delivery — 30 two-way map transitions in the Silver group, 8 on Southern Island, and the two station crossings verified separately, including exact arrival positions. Every map inspected at Afternoon and Night. All new scripts checked for parse errors individually and 327 project scripts compiled with autoloads, 0 failures. Content check 0 errors, 20 warnings, 68 to-do entries. Baseline UID and shutdown diagnostics remain. Trial starter lists excluded pending balance.
- Mr Smiht finished. Burglar_Guest is capless with a coral flower shirt, hand-drawn hair and moustache. Checked lossless decode on the 160×160 battle portrait and 256×256 overworld sheet, then loaded both textures through Godot.
- Neo pack art finished, 12 designs using project scans, logo and set symbols. SI and VS packs finished, three each. VS features the supplied Falkner, Jasmine and Clair sprites. Foil edges at both ends. All 18 reviewed together and loaded by Godot at 457×726.
- Starter boxes finished, Quilava, Croconaw and Bayleef in that order, matching 455×725 sizes in Godot. Starter balance is still in progress. The first two trials had Water winning 63 and 64 against Fire. Do not ship lists until all pairings meet the cap.
- Day 1 in Port Silver finished. 16 decks, four per slot. The visitors won 51 of 239 completed two-prize matches against the three starter lists. Every deck completed at least 10 games without flags. One incomplete game excluded. Content check 0 errors. Names and schedules follow with the other Neo opponents.

## 24 December 2026 — Port Silver day 3
- Synced e421b669 after clearing 26 local copies. Main has the corrected day 2 and starter decks. The old starter warning above is superseded.
- 24 four-prize Neo decks complete. Inbox 11 has the constants and schedule for Claude, six visitors each in M/A/E/N. Used vacant slots at existing opponent coordinates, with separate names, paired sprites and coins. No shared files changed. Three stars and 100 cash each.
- Godot 4.6.1 checked the proposed cast using a temporary resource pack. Port Silver walk found 272,499 reachable positions and no inaccessible conversations or signs. Headless shader and shutdown diagnostics remain. No new maps, doors or project scripts.
- 288 CPU games at four prizes against the revised starters, four per pairing. 184 visitor wins in 286 clean games, 11–12 clean per deck. Reviewed attack output. Two damage discrepancies reproduced at normal speed and excluded. Inbox 12 has seeds and details. Ratings in decks_neo_day3.json. Content check 0 errors, 29 warnings, 150 to-do items before integration.
- Next are days 4–7. To reach 150 total Neo visitors after 36 + 24, allocate 90 more across the 16 slots. Check available paired sprites and coins before expanding the roster. Keep VS, leaders and Goldridge gated as agreed.

## Port Silver rotation — integration notes
- Days 4 and 5 each have 22 new visitors in slots 6/5/6/5. Days 6 and 7 each have 23 in slots 6/6/6/5. This brings the city to 150 unique Neo opponents with the previous 60. Inbox 13 contains schedule and constants for Claude. Used unoccupied opponent positions from other slots. Tested an in-memory resource overlay with Godot CharacterSchedule for days 4–15, including conditional cast. No overlaps at the tested positions, all 48 slots populated and the 4-day repeat verified. Dev_Check walk found no CAN'T TALK or CAN'T READ entries. No map changes.
- The unused sprite pairs were almost all named characters, so 90 pairs were assembled with the supplied Custom Sprite Maker kit. Verified all 16 frames, dimensions and lossless decode. The unused gift coins would run out. Designed 90 numbered Port Silver coins in ten harbour motifs, nine finishes. All 270 assets imported and loaded through Godot. The headless walk still reports shader and exit diagnostics.
- Day 4 complete. 175 wins in 264 clean games. Revised Blast Shelter to use Tackle Pineco after the Burst version knocked itself out too often. All 22 final decks completed 12 clean matches.
- Day 5 complete. 165 wins in 262 clean decisive games. One draw (751307) and one starter damage flag (751110) excluded. All decks have at least 11 clean decisive matches. Eight deliberate Rocket crossovers. Day 4 and 5 opponents get 3 stars and 4 prizes. Days 6 and 7 get 4 stars and 6 prizes, with one matching Special Energy for Metal or Darkness users.
- Day 6 and 7 tests underway against four stronger day-three decks. Keep the ratings from the final lists only.
- Day 6 complete. 103 wins in 276 clean games against Spray Zone, Return Address, Smoke Alarm and Reading Glasses. Updated Lost Property Office for better early damage and Midnight Furnace for a second evolution line. No flags. The third Water Shock discrepancy from day 5 is documented in Inbox 14.
- All 90 visitors have first and repeat lines plus three result lines each. Tested all 114 additions for unique names, decks, sprite pairs and coins against existing constants. Five Darkness Energy and four Metal Energy gifts. All 30 crossover decks are deliberate (8 on day 5, 11 on each later day).
- Day 7 complete. 102 wins in 275 clean decisive games, one draw excluded (772003). Kept revised Trap Door Theatre and Crowded Platform after tests. Rejected a trial Gas Works variant for exceeding the four-copy limit across printings. Rechecked counts by card name for every delivered list. Coal Scuttle, Gas Works, Harbour Crane and Substation Seven only won twice against the stronger benchmark decks. No extra rules added to inflate results.
- Final rotation checks: 0 content errors, 59 warnings including the 30 deliberate mixed-set decks, 150 to-do items pending integration. Repeated the schedule load and walk check with night selected. No inaccessible conversations or signs. The city and shared data are untouched. Next: leader VS cards, then leader decks, remaining VS cards and finally Goldridge.
- Reward correction after tracing Match_End_Outro and NeoRules. Six of the nine Special Energy lists already trigger an automatic reward. Removed six duplicate manual entries in Inbox 13. Midnight Furnace, Foundry Shift and Heavy Footfall still need a manual copy. Back on the Grid and Blackout Drill also qualify automatically because of Metal Pokémon.

## Pictures
- Mirror Room — 176 × 64 transparent glass, cracked and clear overlays, paired dust sheets.
- Silver Quay corridor — return point at the window beyond room 303.
- Goldridge Cliff — glass domes, cascade, cable station and cliff phone map.
- Goldridge Aquarium — six clear tank centres for the game to populate.
- Aquarium Tunnel — two water layers, glass ribs and group seating.
- Goldridge Ridge — summit square, launch stage, weather station and lookout.
- Silph Lobby — reader portal and glass service desks.
- Silph Lab — transfer pods, workbenches and printer.
- Goldridge Arena — circular stage, 40 seats and blank 440 × 128 bracket screen.
- Goldridge Harbour — five terraces, station, market, pier and cable station.
- Gold Pan — lodge bar, miners’ tables and fire.
- Gold Pan bunk room — four bunks and a low bed.
- Assay Office — brass scales and drawers behind barred windows.
- Goldridge Mine — quartz, rails, panning stream and fishing lake.
- Port Silver Station — Platform 2 return point for Goldridge.
- Port Silver skyline — eleven-storey flats, hotel wings, civic halls, high streets, office towers, station, arena, crane and rooftop sleepers.
- Salt and Shell — sea-green trim and open floor between the surf racks.
- Island Cards — dark timber frame and surfboard display in the stock corner.
- Train — brass riveted rails above the luggage rack and beneath the seating bays.
- Olly and Ellie’s room — finished cornices framing the twin bunks and reading corner.
- Alexander’s room — silver planter at the writing desk and dark timber frame.
- Hotel Room 301 — patterned bedside rug, small planter and finished wood trim.
- Silver Quay corridor — dark wood wall caps and a silver planter beside the lift.
- Neo Tournament Reception — blue steel trim and clear approach to the arena gate.
- Town Hall — warm stone wall trim behind the registration queue and waiting seats.
- Port Silver Station — metal edging above platforms and at the concourse exit.
- Keepsakes — rosewood trim around the display shelves and doll counters.
- Silver Cards — slate cornice and bare boards around the match table.
- Quayside Flats — olive wall caps around the residents’ lounge and laundry.
- Food Hall — dark market timber trim around the stone aisles and service counter.
- Pier Nine — stools and chairs close to the tables, clear timber dining floor and teal cornice.
- Neo Tournament Hall — centred league banner between screens, outer flags and steel wall trim.
- Silver Quay lobby — fitted cornices, hearth, breakfast seating and clear lounge floor.
- Port Silver — woodland trail, cycle lane, loading bays, gardens, night lighting and phone map.

**From Claude, 24 December, close to midnight: the city's buildings are far too small. `ASTRA_WORK.md` section 5, "How big", has the new sizes. Do that first. Goldridge is in `Docs/Chapter_2_5/ASTRA_GOLDRIDGE.md`.**

- SilverGuest 01–90 • Reassembled from the original kit with individual working poses and props. All face regions and 160 × 160 dimensions verified. Imported all 90.

- Phone maps • Redrew the city, lake and island. Checked all 13 interior pins and aligned Quayside Flats.

- Southern Island and Port Silver Lake • Tide marks, sand fort, footprints, oars, picnic tracks and lost boot. Both passed day, night and walk.

- Interiors • 18 rooms including Neo League, tournament, hotel and four huts. All 30 spectator markers retained. Day, night and walk passed for each.

- Train • Six clear windows, 12 inward-facing seats, overhead luggage and six 1024 x 64 scenery layers. Day, night and walk checked.

- Port Silver exterior • Walled terraces and Quayside Flats, joined hotel wings, civic pair, markets, station taxis, arena booths and matching warehouses. Day, night and walk checked. 0 content errors.

### For Claude
- At Bedtime, replace the window at x 354 in the Silver Quay corridor and enable DoorArea_Port_Silver_Mirror_Room when the story permits.
- Goldridge arrivals use the disabled return shape at Platform 2. The active Town_3 gate keeps its existing lock until Travel unlocks Goldridge.
- Train_View PNGs ready. Draw behind Ground (z below -3), y=0, glass y=24–52. Loop Sky/Sea/Shore/Near, then City and Station once. Player_Bag is a prop above the aisle.
- Dev_Check reported unresolved uid://bu728heuvb32t in the shop and custom_samplers errors on Port Silver. Screenshots and walk output saved.

### New (24 December, evening)
- The original artwork behind every pack front is ready, big and mostly cut out: `D:\PKM TCG LEGACY\Card Maker\Original artwork` (read `LIST.txt`). The three VS packs are in `Official packs` in big. Sections 4 and 7 of `ASTRA_WORK.md` say how to use them. Nothing needs to be downloaded.
- Every set's full logo with its lettering is in the same folders now, plus the Pokemon logo and the old "Trading Card Game" plate in `_On every pack`, and the VS lettering redrawn in English.

### To do again (24 December, afternoon)
- Olly looked at the last round: all packs, the VS cards and Southern Islands are to be done again, as `ASTRA_WORK.md` now says. The rooms below stay, with the fixes listed there.

### Finished in the last round
- VS 53–102 and 142 rendered and reviewed against Neo Genesis.
- Draw and review VS Technical Machines 103–129.
- Reviewed all 18 Southern Islands cards beside Neo Genesis. Kept the existing artwork.
- Complete VS Trainers 130–141 and both set icons.
- Replace 49 pack and starter deck pictures and verify the Base Set shop display.
- Port Silver district paving, shopfronts, alleys, freight rails and moorings.
- Port_Silver_Card_Mart • Walnut floor, display cases, posters and tabletop cards.
- Port_Silver_Restaurant • Tile kitchen, ice display, booths and candlelight.
- Port_Silver_Food_Hall • Market awnings, stone paving and hanging lamps.
- Port_Silver_Gift_Shop • Floral walls, sea window, counter trim and toy ladder.
- Port_Silver_Hotel • Gallery, fireplace, chandeliers and inlaid lobby floor.
- Port_Silver_Station • Railway brickwork, ironwork, queue lines and pigeons.
- Port_Silver_Hotel_Corridor • Gallery frames, brass lamps and runner inlay.
- Port_Silver_Hotel_Room • Sea-blue curtains and unpacked luggage in 301.
- Port_Silver_Hotel_Room_Olly_Ellie • Wet boots, fishing mat and framed Eevee in 302.
- Port_Silver_Hotel_Room_Alexander • Desk electronics, cables and notes in 303.
- Port_Silver_Flats • Laundry tiles, supplies, bicycle and taped lift.

- [x] Base Set (base1) • Rebuilt pack fronts and compared with supplied references.

- [x] Neo Genesis (neo1) • Rebuilt pack fronts and compared with supplied references.

- [x] Jungle (base2) • Rebuilt pack fronts and compared with supplied references.

- [x] Fossil (base3) • Rebuilt pack fronts and compared with supplied references.

- [x] Team Rocket (base5) • Rebuilt pack fronts and compared with supplied references.

- [x] Gym Heroes (gym1) • Rebuilt pack fronts and compared with supplied references.

- [x] Gym Challenge (gym2) • Rebuilt pack fronts and compared with supplied references.

- [x] Neo Discovery (neo2) • Rebuilt pack fronts and compared with supplied references.

- [x] Neo Revelation (neo3) • Rebuilt pack fronts and compared with supplied references.

- [x] Neo Destiny (neo4) • Rebuilt pack fronts and compared with supplied references.

- [x] Pokémon VS (vs1) • Rebuilt pack fronts and compared with supplied references.

- [x] Southern Islands (si1) • Rebuilt pack fronts and compared with supplied references.
