# Handover, 26 December 2026

**Newer: `NEXT_CLAUDE.md` is the job list, `DECISIONS_2026-12-26.md` the story. Sections 1, 6 and 7 below are out of date; 2, 4, 8 and the picture commands still count.**


For a new Claude window. Read all of it before you do anything. Whatever Olly writes in the new chat wins over this file. `CLAUDE.md` and the memory notes load by themselves; open other documents only when this one sends you there.

Olly is the developer. There is also an Olly in the game (Ellie's boyfriend, the one with the fishing rod); in here that one is always "Olly in the game".

## 1. Your jobs

### Job 1: pictures of every new area (start with this, then stop and wait)
**Done on 26 December:** 73 pictures on `Docs/Map_Pictures/index.html`, waiting for Olly's notes. The train (7) needs `--keys=do:TrainView.open(scene~15.0),...,shot`, or its windows are black.

1. Photograph the 36 places in section 4 with the commands there: one picture of each by day. The seven big outdoor places also get one by night, and enough close-ups to see every corner properly.
2. Look at every picture before Olly does. Black, half loaded, in a cloud, or with a message box or phone across it: take it again.
3. Put them on one local page, `Docs/Map_Pictures/index.html`, in the order and with the numbers of section 4 (8, 8 night, 8a, 8b ...). A picture opens full size on a click. Under each one is a box for Olly's notes that survives closing the page. One button at the top copies all notes with their numbers and names.
4. The folder needs an empty `.gdignore`, or Godot imports the pictures and ships them. Keep it out of git.
5. Don't change or judge any map. Open the page for Olly, say in two or three lines how it works, and wait.

### Job 2: share out the work (starts when Olly sends answers, map notes and story changes)
1. Write each answer and change into the document it belongs to. `STORY.md` first: it wins over the other story documents. Cross the question off in section 6.
2. Ask about whatever is still unclear, all in one go.
3. Make two lists, `Docs/NEXT_CLAUDE.md` and `Docs/NEXT_CHATGPT.md`: jobs in order, the files each one touches, and what finished looks like. Section 7 says who does what. Two jobs that change the same files never run at the same time.
4. Give Olly a prompt to paste into ChatGPT.
5. Then work through Claude's list. Olly doesn't want work done in stages with a stop after each.

## 2. What has happened

**Before 23 December.** Olly built the game with Claude over ten months: the match engine, every card set, 170 opponents' decks, minigames, and about 80 % of chapter 1. Then the motivation ran out, and Olly handed nearly everything over to Claude and ChatGPT ("Astra").

**23 December**
- Plan for chapters 1 and 2, with Olly's answers (`Chapter_2/PLAN.md`, section 2).
- Chapter 1 got its ending: Gym Challenge with locked decks, Ellie's last match, credits, travel pass, a club in the Town Hall.
- The story of the whole game. Olly turned down several of Claude's (a conspiracy about who pays for it all, a mystery about who draws the cards, a sentimental one about one object) and then set the story: light, low stakes, no villains. It is in `STORY.md`; (O) there means Olly decided it, (S) means Claude suggested it.
- Port Silver and Southern Island, with ChatGPT drawing and Claude building. The biker gang.

**24 December**
- Night: every place on the island and in Port Silver redrawn at Celeste Harbour's scale, 80 club decks, Silver and Gold theme, slower holo shine, a full check of the game (`FULL_CHECK.md`).
- Morning: Olly changed the split. ChatGPT does only the visuals, Claude everything else.
- Day: the Pokemon VS set, the eight Neo leaders, 114 more opponents, the Neo Tournament.
- Afternoon: Olly turned down ChatGPT's VS cards, Southern Islands lettering, packs and city. New rule: copy the official art, never invent any. Claude then made the packs and all 160 cards.
- Evening: gym leaders start with their Stadium in play as a 61st card. ChatGPT drew Goldridge. Olly called the city's buildings far too small, so ChatGPT rebuilt them: Bakushin tower is the yardstick.
- Late: Olly approved building chapter 2.5 and preparing chapter 3. ChatGPT ran out of usage at 23:45.

**25 December.** Chapter 2.5 built and played through, the mirror match, gaps in chapters 1 and 2 closed, 23 promos that nobody could get given to somebody, two players in one save, about 1,500 automatic matches for Goldridge.

**In numbers:** 225 commits, 170 decks grown to 550, 36 new places, 160 cards remade in English, three new tournaments (Kahunas, Neo, e-Card Championship).

## 3. Where the game stands

| | |
|---|---|
| Chapter 1, Celeste Harbour | Finished, with an ending |
| Southern Island | Finished: 3 Kahunas, 18 islanders, Kahuna Points |
| Chapter 2, Port Silver | Finished: ten story days, about 180 opponents, Neo League, tournament with eight leaders |
| Chapter 2.5, Goldridge | Finished: eight story days, 63 opponents, E-Points, Championship with 64 players |
| The mirror (secret match against yourself) | Finished |
| Chapter 3, Emerand | Only what needs no maps: passport, second player, handover, swapping, 24 people with decks. Reached from the debug menu only. **No map yet, waits for Olly's yes** |
| Chapter 4, Holon | An idea, nothing built |

Also new everywhere: a phone with apps, a new menu, moving views from trains and boats, care for Pokemon left at home, passing remarks and signs to read.

Details, when a job needs them: `Chapter_2/CLAUDE_PROGRESS.md`, `Chapter_2_5/PROGRESS.md`, `Chapter_3/PROGRESS.md`. Every scene in the game is listed in `Scripts/Utilities/Debug_Cutscenes.gd`; Olly can play each one from the debug menu (DEL).

## 4. The 36 new places

| No. | Map | What it is |
|---|---|---|
| 1 | `Southern_Island` | The island (big, outdoors) |
| 2 | `Southern_Island_Card_Hut` | Packs |
| 3 | `Southern_Island_Gift_Hut` | Gifts and the Kahuna Points shop |
| 4 | `Southern_Island_Bait_Hut` | Bait |
| 5 | `Southern_Island_Lodge` | Where you sleep |
| 6 | `ColdWaterFishing` | Fishing between ice floes |
| 7 | `Train_Interior` | Inside the train |
| 8 | `Port_Silver` | The city (big, outdoors) |
| 9 | `Port_Silver_Station` | Station |
| 10 | `Port_Silver_Hotel` | Mum and Dad's hotel, lobby |
| 11 | `Port_Silver_Hotel_Corridor` | Corridor |
| 12 | `Port_Silver_Hotel_Room` | Your room |
| 13 | `Port_Silver_Hotel_Room_Olly_Ellie` | Olly and Ellie's room |
| 14 | `Port_Silver_Hotel_Room_Alexander` | Alexander's room |
| 15 | `Port_Silver_Mirror_Room` | The secret mirror room |
| 16 | `Port_Silver_Card_Mart` | Card shop |
| 17 | `Port_Silver_Town_Hall` | Town Hall |
| 18 | `Port_Silver_Food_Hall` | Food hall |
| 19 | `Port_Silver_Gift_Shop` | Gift shop |
| 20 | `Port_Silver_Restaurant` | Restaurant |
| 21 | `Port_Silver_Flats` | The flats, ground floor |
| 22 | `Port_Silver_Lake` | The lake (big, outdoors) |
| 23 | `Neo_Tournament_Reception` | Neo Tournament, reception |
| 24 | `Neo_Tournament_Hall` | Neo Tournament, hall |
| 25 | `Goldridge_Harbour` | Harbour and old town (big, outdoors) |
| 26 | `Goldridge_Card_Shop` | Card shop in the old Assay Office |
| 27 | `Goldridge_Inn` | The Gold Pan |
| 28 | `Goldridge_Inn_Room` | Your room there |
| 29 | `Goldridge_Cliff` | Terrace in front of the aquarium (big, outdoors) |
| 30 | `Goldridge_Aquarium` | Aquarium |
| 31 | `Goldridge_Aquarium_Tunnel` | Glass tunnel |
| 32 | `Goldridge_Ridge` | Top of the mountain (big, outdoors) |
| 33 | `Goldridge_Silph_Lobby` | Silph Co, lobby |
| 34 | `Goldridge_Silph_Lab` | Silph Co, Alexander's lab |
| 35 | `Goldridge_Arena` | Arena |
| 36 | `Goldridge_Mine` | The old mine (big) |

ChatGPT also touched eight older maps a little (Celeste Harbour, Verdant Forest, the station, Card Mart, Gym Plaza, deep ocean fishing, Alexander's and Ellie's houses). They aren't part of job 1.

**Tested on 26 December, about 40 seconds for all 36** (Git Bash):

```bash
cd "/c/Pokemon TCG Legacy"; T="$(cygpath -u "$TEMP")/map_tour"; OUT="$T/${TIME:=Afternoon}"; mkdir -p "$OUT" "$T"/{1,2,3}
seen(){ printf "$1_%s," "${@:2}"; }
silver="$(seen silver_day dinner_one docks pools telly silver party breakfast bill_leaves tower thief dinner_last lobby_1 lobby_2 lobby_3 lobby_4 lobby_6 lobby_7 lobby_8)silver_lake_called,pokemon_sitter_number"
gold="$(seen gold_day arrive ridge lab inn breakfast practice launch fever aquarium bill clouds giovanni mine tunnel announce sunset)gold_clouds_lifted"
island=island_ellie_met,island_fished,island_olly_match
shoot(){ APPDATA="$(cygpath -w "$T/$1")" timeout 115 python Scripts/Utilities/quiet_run.py res://Scenes/Autotest/Dev_Check.tscn -- --map=$2 --day=$3 --time=$TIME --set=$4 --flags=$5 --out="$(cygpath -w "$OUT")" 2>&1 | grep -E "SCRIPT ERROR|SAVED"; }
P=Port_Silver; G=Goldridge; I=Southern_Island; S=region:silver,silver_stage:returned
shoot 1 $P,${P}_Lake,${P}_Station,${P}_Hotel,${P}_Hotel_Corridor,${P}_Hotel_Room,${P}_Hotel_Room_Olly_Ellie,${P}_Hotel_Room_Alexander,${P}_Mirror_Room,${P}_Card_Mart,${P}_Flats,${P}_Food_Hall 6 $S $silver &
shoot 2 ${G}_Harbour,${G}_Cliff,${G}_Ridge,${G}_Mine,${G}_Card_Shop,${G}_Inn,${G}_Inn_Room,${G}_Aquarium,${G}_Aquarium_Tunnel,${G}_Silph_Lobby,${G}_Silph_Lab,${G}_Arena 10 region:gold $gold &
(shoot 3 ${P}_Gift_Shop,${P}_Restaurant,${P}_Town_Hall,Neo_Tournament_Reception,Neo_Tournament_Hall 6 $S $silver; shoot 3 $I,${I}_Card_Hut,${I}_Gift_Hut,${I}_Bait_Hut,${I}_Lodge,ColdWaterFishing,Train_Interior 14 region:harbour $island) &
wait; ls "$OUT" | wc -l
```

- **By night:** put `TIME=Night` in front of the first line (`TIME=Night; cd ...`).
- **Close-ups:** add `--at=X,Y --zoom=1.5` (one map and one point per run, at most three runs at once). The window is 3840 x 1080, so that shows 2560 x 720 of the map. Sizes: Port Silver 4096 x 2560, lake 3200 x 2240, Goldridge harbour 3200 x 2400, ridge 2400 x 1600, island 2048 x 1536, cliff 2000 x 1200, mine 1200 x 800.
- The arena and the Neo hall only fill up on the day of an event. That's right.

## 5. The story

- **Chapters 1 and 2, and the whole arc:** `STORY.md`. Built up to the end of section 5.
- **Chapter 2.5, day by day:** `Chapter_2_5/DESIGN.md`. Built.
- **Chapter 3, day by day:** `Chapter_3/DESIGN.md`, maps in `MAPS.md`. Not built.
- `STORY_IDEAS.md` and `Chapter_2_5/PLAN.md` are dead.

Olly has a summary of all of it and will send changes by place and day ("Port Silver, day 6").

## 6. Questions for Olly

**All answered on 26 December: `DECISIONS_2026-12-26.md`, section 4.** The map notes are still to come.

The numbers are the ones Olly answers with.

**Before chapter 3 can be built**
1. Emerand as a harbour city with a mountain behind it and a beach in front, so that Magma (mountain) and Aqua (beach) are both nearly right? Or something else?
2. Ned, the new player's neighbour, has never won a match and gives you your first deck. Keep, or somebody of Olly's own?
3. The last fight is against the first player. Silent, because you always chose their words, or should they talk?
4. Joining Magma or Aqua only changes your hoodie and who says hello. Enough?
5. The second player can't enter the Neo Tournament or the e-Card Championship, because the first player has already won both. Right?

**Balance**
6. Silver on day 4 beats a plain Neo starter deck 77 % of the time. Too hard?
7. In Port Silver the Fire starter wins 55 % of matches, Water 37 %, Grass 33 %. Even them out?
8. Five decks don't fit the stars Olly gave them: Toby's Gigashock (1 star, wins 92 %), Dean And Rosie's Boyfriend and Girlfriend (2, 89 %), Nurse Joyce's Jungle Migraine (3, 88 %), Dexter's Transform (2, 33 %), Alexander's Conversion 2 (2, 28 %). Change the decks, change the stars, or leave them?
9. The Pikachu fans win 85 to 100 % and have four stars, but pay only $55. Raise it?
10. Mewtwo has 40 extra HP. All right?
11. Evolution items cost $250 to $600. All right?
12. League rank rewards, picked by Claude: Charmander coin, Flareon coin, two Cool Trainer costumes, Charizard coin (ranks 2 to 5), Red's costume and the silver Charizard coin (the secret ranks 6 and 7). All right?

**Looks**
13. The VS cards, Southern Islands cards and pack fronts that Claude redid: are they right now? (`Image_Assets/Card_Image_Library/vs1`, `Image_Assets/Card_Image_Library/si1`, `Image_Assets/Packs`)
14. ChatGPT's folder holds unsaved extras for the lake, the island and the lodge, and the start of a view from the cable car. Finish them or drop them?

**Later**
15. Mr. Debug can still be reached in a release build. Take him out now, or just before anybody else plays?
16. Chapter 4, Holon: the only fixed thing is that Alexander and Olly in the game look into the Delta Species. What does the new player do there?

## 7. Who does what

**ChatGPT ("Astra"): maps, rooms and scenery, nothing else.** It works in `C:\Pokemon TCG Legacy Astra` on the branch `astra`, follows `Chapter_2/ASTRA_WORK.md` (sizes, style, what Olly turned down) and writes to `Chapter_2/ASTRA_PROGRESS.md`. Everything it committed is in main. Main is 70 commits further, so it has to merge main before it draws anything. Its folder holds unsaved work (question 14): never edit, clean or reset it.

**Claude: everything else.** Story, dialogue, code, decks, balance, tests, sound, card pictures and packs, and checking and merging what ChatGPT pushes: doors, walk check, story scenes on every map it changed.

Maps are made by `Scripts/Utilities/Room_Builder`; anything changed by hand in the pictures is lost the next time it runs.

## 8. Rules that get forgotten

- Olly only sees the last message of a turn. Results in plain words and British English, no code, no list of steps.
- Every Godot run goes through `quiet_run.py` with `APPDATA` in the temp folder. Nothing may open on Olly's screens or touch the real saves.
- Commit and push to main whenever a piece works. Fetch and merge first. Never force, never rebase.
- Official art first, for cards, packs, logos and people.
- Low stakes and dry humour. Nobody is a villain. Every person has their own name, face and coin. Decks never mix generations.
- No agents unless Olly asks. For a night of work Olly wants one fresh agent on high effort instead of a huge chat on max.
- The paid tile sheets never go into git.
- Claude's weekly usage was about 97 % gone on 25 December and resets on 29 December at 6:00.

## 9. What nobody has checked

- Nobody has played by hand from a new game to the end of 2.5. Tests played it in parts, chapter 2.5 on one save with the matches ended by the debug key.
- The removal van's doors and engine and the ping of the card reader were chosen without hearing them.
- Star ratings compare opponents with each other. They don't say how hard somebody is for a person.
- The second player had one real match and short scenes, not a playthrough.
- Seen once in a test that forced the fishing: fishing messages carried Olly's or Ellie's name. Probably the rock pool scene starting at the same spot; not confirmed.
