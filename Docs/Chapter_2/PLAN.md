# Chapter 1 finish + Chapter 2: plan (2026-12-23)

Status: AGREED. Work goes start to finish without stopping for approval. `BRIEF_ORIGINAL.txt` is Olly's full brief.
**Newer than all of it: `../STORY.md` (Olly, later on 2026-12-23).** It replaces the Southern Islands and Background story paragraphs in section 2 and the Southern Island pack rule.
Where the rest differ, section 2 (Olly's later answers) wins, then the brief, then the rest of this file.
Handover files: `CLAUDE_WORK.md`, `ASTRA_WORK.md`. Progress: `CLAUDE_PROGRESS.md`, `ASTRA_PROGRESS.md`.

Era limit: nothing past Neo (neo1-neo4, si1, the VS set). No e-Card, no EX.

---

## 1. What the game has today (checked against the files)

| Brief item | Real state |
|---|---|
| Content checker | 0 errors, 4 warnings, 6 League rank rewards still empty |
| Issue log | 37 rows "Untested Fix", 2 "Manual Fix" |
| Gym Challenge | 8 leaders, best of 3, forced order Brock to Giovanni, banned list already on all 8. No deck lock, no perks, no ending |
| Ex Gym Leaders | Already gated on meeting the NPC. They only appear in Verdant on days 6-8, so meeting one late can mean never battling them |
| Gym Hero sprites | All 8 exist and are unused |
| Dragon Rage / Incinerator | Both free. The similar deck is "All or nothing" (32 Fire Energy, Blaine's Moltres), used by Punk Girl Ember |
| Town Hall club upstairs | Rope, membership and post-challenge unlock exist. Only the Elders and the Theme Deck Man are inside |
| Beach day 1, forest day 5, market day 3, holo seller day 3 | Done. Needs a check only |
| Gym Plaza | Cast starts day 9, hall opens day 13. Nothing blocks the way in before day 9. Only 2 opponents stand in it |
| League Points | First win by rank, every rematch win by rank, feats on wins only. Missing: feats on a loss |
| Medals | Flawless already starts at 10. 12 one-off match medals unlock the first time you do them. Leader deck medals start at 1 |
| TV | 5 fixed stages, stops at day 5, forest line is a day early |
| Deck era rule | Neo sets are fully coded and playable already. The new work is decks, packs, people and places |
| Neo theme decks | Official recipes and box art exist for neo1, neo2, neo4. None exists for neo3 |
| Southern Islands | 18 cards coded. The dark holo scans are unreadable, as reported |
| VS set | Not in the game. 141 numbered cards + a secret Rocket's Tyranitar. All Kanto and Johto leaders except Giovanni |
| Johto leaders, Bill, police | Overworld and battle sprites exist |
| Mum and Dad | Battle sprites only. Overworld sheets must be made |
| Burglar | A black-suited sprite with no R already exists, overworld and battle, holding a sack |
| Unused people | 379 characters have both sprites and are used by nobody |
| New fish | 34 of 79 needed species are not in the game yet. A ready 4x4 walking sheet exists for all 34 (unused folder on D:, Desktop Gen 8 sheets, or Downloads Gen 9 followers). No new art needed |
| `bicycles.png` in Downloads | Bicycles in many colours plus an empty rack: the source for the daily bike swap |

---

## 2. Olly's decisions (2026-12-23)

**Answers**
1. Astra can open the folder, run Godot and make images.
2. Anyone may commit and push at any time.
3. Missed rewards are gone for good. Nobody is forced onto the train, so finishing up first is the player's job.
4. Port Silver has its own day count, which only moves while the player is on one of its maps. The Harbour/Verdant count pauses meanwhile.
5. Port Silver is a restart with no money and no cards. Neo 1-3 cost $200, Neo 4 costs $250.
6. Town Hall club: at least 48 opponents, 100 if the decks stay varied. Keep overlap as low as today: a Stage 2 Pokemon should
   rarely be in more than 2 decks. Trainers and Energy may repeat.
7. Remake the whole VS set. Winning the Neo Tournament gives 10 free VS packs, then they sell for $300.
8. No ending after Clair. The tournament closes and travel is free. The next era is not designed yet.
9. Winning the Gym Challenge gives $5000, 2 copies of Dark Raichu, and the travel pass (posted next morning).

**Gym win night, in order:** win scene in the hall, forced out, Ellie waits outside the player's home for one last 1v1 with the
best possible Eevee deck (win or lose), bed, credits, next morning, travel pass on the mat, Ellie's call.

**Credits:** forced, fun and short. Olly takes no credit: the text says the idea was his but the real work was done by the artists
and data people, and thanks them alone. Backed by their art. Ends on "Chapter 1 complete, Chapter 2 begins", never "The End".

**Southern Islands:** see `../STORY.md` section 3: the Kahuna Challenge, 18 islanders with one si1 card each as the clear focus, and three Kahunas. No other
Pokemon may outshine the si1 cards except their own evolution family.

**Travel:** Southern Island and Port Silver open together. Southern Island has no warning and a boat home. The station warns that
Port Silver may be a long stay, that errands should be done and the SS Anne crowd will leave, plus a followers line and an
at-home line only when they apply. A short animation shows the train crossing the sea.

**Pokemon care:** if any Pokemon are at home, Olly says a worker will feed them. Hunger and affection freeze until the pass is back.
Then Olly offers to keep it going, and gives the worker's number either way. By phone the player can start or cancel paid care at the
true cheapest daily food cost. While on: hunger falls from 100% to 75% and stops there, affection never changes, followers are
not covered.

**Named battles:** both sides reshuffle at random until the minimum is met. CPU: 2 Basics, 3 Energy, 2 Trainers. Player: 2 Basics
and 2 Energy when the deck has them. The player's help is off in Hard Mode.

**Hard Mode clock:** a loss moves time as much as a win.

**Decks by character:** Ellie eeveelutions, Olly fish, Alexander computers and Porygon. The same weak-to-strong climb happens again
in Port Silver, and all three enter the Neo Tournament.

**Also wanted:** Pikachu Mum gets a genuinely good all-Pikachu deck (Pikachu +20 damage, no weakness or resistance) and gives the
birthday Pikachu; NPC lines that react to time, follower, medals, owned cards and finished sets; the over-4-copies buyer moves to
Port Silver and ignores stolen cards; Gym theme deck seller stands with the Theme Deck Man upstairs in the Town Hall.

**Background story:** see `../STORY.md`. Bakushin is a national conglomerate, not a villain. The thief took the bag by mistake. The upside-down R is still never pointed out.

**Ideas kept:** credits, phone wallpaper, friends keeping score. **Dropped:** lent cards, postcards, free fridge, burglar rematch for now.

---

## 3. Assumptions (used unless Olly says otherwise)

**Continuity**
1. "Port Argent", "Argent Port", "Aurium", "Neo city" all become Port Silver everywhere, including the post-challenge message.
2. The first train ride always arrives at night. Every later ride is +4 hours. No train or boat after 8pm.
3. Pokemon left at home are covered by the care service in section 2.
4. The theft never deletes anything. Cards, decks, cash and pass move into a "stolen" store in the save and are
   merged back on day 5. New cards and cash earned meanwhile are kept. Medal progress and card records never go down.
5. Plaza stays blocked until day 9 (finishing touches), gym opponents start there on day 9, challenge starts day 13.
6. Southern Island opponents use base to gym cards plus si1 and only
   the Neo cards an si1 line needs.
7. Leftovers of a removed character (coins, cards) are not moved anywhere.

**Gym Challenge**
8. Best of 3 stays. Losing never resets progress. Only changing the deck does ($50, back to zero leaders).
9. Between 1 and 3 leaders are busy per visit, but at least one unbeaten leader is ALWAYS free, so nobody gets stuck.
10. Leader perks show on the existing match modifiers box before the player says yes.
11. The locked deck is a copy taken at registration. Editing the deck elsewhere does not change it.
12. Named opponents = Olly, Ellie, Alexander, Elders, Ex leaders, Gym Challenge leaders, Gym Heroes, Neo leaders.

**Neo rules**
13. Basic Energy from any set is always legal. Promos count by era: basep 1-30 is old, the rest is Neo.
14. The day 5 card rule matches the real 2001-02 "Rocket-On" format (Team Rocket onwards), so period decks can be used as sources.
15. Shining cards exist only in Neo Revelation (2) and Neo Destiny (8). Crystal cards are e-Card, so they wait for chapter 2.5.
    Neo Genesis and Discovery keep normal packs.

**Medals**
16. Story medals (Elders, Gym Challenge, sets, the all-rare pack) stay at 1. Every other one-off gets tiers starting at 5.
17. A medal already earned is not taken away when its number goes up.

**Other**
18. "Groups sold together" (van_gogh, Type_, Tapu_, Starter_, onions, oricorio, kzzzap, 24_) are sleeves. Tapu_ is still on D:.
19. The camera app, music app and train/boat travel replace the old "never add photo mode, music picker or fast travel" notes.
20. The sleeve prize from the minigame champion is an exception to "sleeves are never match rewards", because it is not a match.
21. Perks on Town Hall club opponents are an exception to "no match effects on normal opponents".

---

## 4. Gaps in the brief that need designing

- **Gym packs and Rocket packs** move to the Card Mart after chapter 1 closes.
- **Hard Mode has no rematches.** Port Silver days 1-2 only move on first wins, so each slot must hold more new people than it needs.

---

## 5. Order of work

No stopping between stages. Nothing in a later stage may break an earlier one.

### Stage 0: safety and baseline
Issue log's 37 untested fixes, League feats on a loss, medal tiers, wrong dates and lines from the 12-14 audit,
100+ automatic matches, old plan notes updated with the decisions here.

### Stage 1: finish chapter 1 (Claude)
1. Phone shell with apps: Map, Field Guide, Calls, Messages, Music, Camera, Games. Uplink slot hidden until Bill.
2. Main menu split: Cards / Stats / Customisation / Options.
3. Overworld zoom removed, camera app only.
4. Gym Challenge: deck lock, free order, busy leaders, trio memory, perks, opening hands.
5. New FISH staff, Alexander quits, trio enter the challenge.
6. Ex leaders appear as soon as they are met. Plaza blocker. More plaza opponents.
7. Win scene: announcer, crowd, confetti, forced exit. Travel pass on the mat. Ellie's call.
8. Gym Hero opponents (6 new decks + Dragon Rage + Incinerator).
9. Town Hall club cast and perk decks.
10. Houses made different, Card Mart counters, Verdant market, deep ocean dressing, TV, bike racks, theme deck sellers.
11. Cold water fishing and Olly's call.

### Stage 2: Southern Island
Map, 21 opponents, Kahuna Challenge and points, fishing, hut stay, two shops, Alolan spawns and evolutions, si1 card remakes, si1-only pack.

### Stage 3: arrival in Port Silver
Chapter switch (one flag, one clean-up pass), train scene, theft store, police, hotel, starter decks, Ellie's match.
Port Silver days 1-5 with people, shops, restaurant, rock pool.

### Stage 4: Port Silver opens up
Lake, Neo+ rule and icon, Neo Destiny, Bill and Uplink, dolls, games champion, silver League Points, later-day cast.

### Stage 5: Neo Tournament
VS set data, effects and cards. Venue, registration, 8 leaders, Clair last, 10 free VS packs, then it closes.

---

## 6. Who does what

Rule: split by FILES, not by feature. Two workers never have the same file open.

| | Claude (Opus 5.6) | Astra |
|---|---|---|
| Owns | All existing `.gd` scripts, story, cutscenes, dialogue, phone, gym rules, save changes, chapter switch, card effects | New content that arrives as separate files |
| Lane 1 | Stage 1 in full | Card remakes: si1 (18), then VS (142) from one template with real text, not painted text |
| Lane 2 | Hooks each new map needs | Maps: Southern Island, Port Silver, Lake, cold water, tournament venue, interiors |
| Lane 3 | Neo+ rule, perks, League | Neo decks (150+), club decks (48-100), hero decks, each played by the autotester and star rated |
| Lane 4 | VS card effects | Pack art, starter box art, Bakushin tower, Mum and Dad sheets, 34 fish sprites, dolls, sprite cutting |

Shared data files (`All_NPC_Constant_Data.json`, `Medals.json`, `League_Config.json`, shops) belong to Claude. Astra delivers
additions as small separate files in `Docs/Chapter_2/Inbox/`, and Claude merges and runs the content checker.

Each worker has its own copy of the project (git worktree) and merges to `main` often in small commits.

---

## 7. Checks before anything counts as done

- Content checker: 0 errors. Every changed script passes the syntax check. Every map loads.
- Every new deck: legal, 60 cards, right era, at least 10 automatic matches with no errors, a star rating.
- Difficulty: day 1-2 decks must lose to the starter decks more often than they win. Tournament decks must beat mid-tier decks.
- New card effects: one scripted test per card.
- Every new cutscene is on the debug cutscene menu and survives quitting halfway.
- Every coin, sleeve, costume and card up to Neo has a source, and that source never disappears.
