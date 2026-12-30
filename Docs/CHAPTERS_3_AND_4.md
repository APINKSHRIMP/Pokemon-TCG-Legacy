# Finish chapters 1 to 3, then build chapter 4

Written 29 December 2026 for a fresh Claude. The first part is what Olly asked for that day; everything marked (S) is a suggestion that Olly can change and you may improve.
`DECISIONS_2026-12-26.md` stays the rulebook (its section 9 wins inside it). **Where this file says something newer, this file wins.**

## 1. What Olly asked for (29 December, his order)
1. **Chapters 1 to 3 completely, 100% finished:** from Base Set and the Gym Challenge, through Neo and the VS leaders and the e-Card Championship, to the EX League with all eleven of its sets, plus a mini story for every sub-area, plus the Team Rocket storyline with Magma and Aqua.
2. **Then chapter 4, delta species:** a new story in Holon.
   - The second player goes there **as the winner of the last tournament**, to join the super elite card players who are investigating the delta species.
   - It starts in **Mirage Forest** with the Mirage Forest cards (Legend Maker). Through the forest to **Holon**: Delta Species and Holon Phantoms cards, a complete story chapter with some kind of boss at the end. Then to the **crystal island** for the last two sets
     (Crystal Guardians, Dragon Frontiers) with a whole story and plot line of its own.
   - Some of the scientists are the well-known names from the delta species cards (the Holon researchers on the Trainer cards: look them up through `GameDataManager`, ex11 and ex13).
   - **Alexander plays into the story here.** Ellie and Olly make cameos.
   - **The first player takes no part.** You can swap to that player, but they can go neither to the EX League nor to any chapter 4 place.
3. **More story everywhere, chapters 1 to 4**, "as much story as you can to flesh the world out": mostly mundane. "It's a card game and we're entering tournaments. Just every day life style storylines and hanging out with friends to win the tournaments." Nothing crazy, mythical or legendary.

### How that fits with the decisions of 26 December
- The first player can't be **played** in the EX League. They still stand there as the fourth and last final opponent, silent ("..."), as decided on the 26th.
- "Winner of the last tournament" is the reason for the invitation. That you start with a given deck and none of your own cards also stays (the locker: cards from outside "go wrong" there).
- Legend Maker opens in Mirage Forest, Delta Species and Holon Phantoms in the village, Crystal Guardians and Dragon Frontiers on the crystal island.
- Order in game: ex16 Power Keepers closes chapter 3; ex12, ex11, ex13, ex14, ex15 are chapter 4.

## 2. Where things stand (30 December)
- **Chapters 1 to 2.5:** built and playable from start to finish; Olly's notes of 29 December are done (forest lights, SS Anne, lighthouse, half-hour train, Gym announcer, windmill).
- **Chapter 3:** built. Hub, airfield, camp, desert, space and old city are separate maps, each joined to the hub only, 264 opponents that come out by wins, minibosses and bosses, the Elite Four, the last final, handing over and swapping. Phone picture: `phone_league.py`.
- **Chapter 4:** built. Mirage Forest, Holon (with laboratory, guest house and card shop), Holon Lake, Crystal Island and Crystal Cave are maps of their own in a row, 127 opponents, 24 scenes; each opens when whoever is in charge of the one before is beaten; the end writes the next invitation and runs the credits. Phone picture: `phone_holon.py`.
- **Maps rebuilt on 30 December 2026** to the list below: all eleven outdoor maps and Port Silver, smaller, closer together, thin outlines, straight streets. How: `Chapter_3/REBUILD_BRIEF.md`. Pictures: `Map_Pictures/Day_And_Night`.
- **How long:** at two matches in every part of the day chapter 3 is about 35 days, chapter 4 about 18, with every opponent beaten and every scene seen; the story alone needs far fewer matches.
- **First names** are used once only, over all chapters.
- **Everyday life:** 94 little groups of people with something to say are data, `NPC_and_Opponent_Data/Small_Talk.json` (`Small_Talk.gd` puts them on the map); add more whenever there is time. Only the 10 where somebody has to walk, come in or leave are scenes: `Small_Scenes.json`, played by `Small_Scene.gd`, all in the debug menu.
- **Artists unknown:** the walking sprites of Glacia and Drake. Credit them once they are found.

## 3. The work, in order
Commit after each step; each step must be playable on its own.

**A. Make chapters 1 to 2.5 airtight.** Play through on the test tools from a new game to the end of the Championship: every day, every scene (many have never been followed to their end, `DEBUG` cutscene menu, `--film`), every opponent winnable, every card obtainable, no dead ends, every reward given. Write a short list of what is missing, then fix it. Then the small stories (section 4).
Not moving yet: lanterns, clocks, screens, station boards, vending machines, port cranes, buoys (frames are ordered in `LIST_4.md`). The phone's world map hasn't been tried with mouse wheel, dragging or a controller.

**B. EX League, the frame:** travel by plane (first time a scene, afterwards quick), the hub, shops with ex1 and ex2, Scott, always-on Stadiums that can't be replaced, boss bonus rules, miniboss and final boss gates, medals, the Elite Four building. A few hub opponents, playable from start to finish with placeholders in the four areas.

**C. The four areas, one after the other, complete each time** (map, day and night, music, opponents with decks, miniboss, final boss, shop, story): camp with the Rocket storyline first, then desert, space, city.

**D. The end of chapter 3:** all minibosses open Power Keepers, the four Elite Four, then Ellie, Olly, Alexander and the first player; the handover; swapping; credits.

**E. Chapter 4:** forest, village and lake, crystal island, each complete in the same way.

**F. A full run through everything**, then a list of what only Olly can judge.

## 4. Story ideas (S)
Tone: dry British humour, low stakes, everyone likes cards. Nobody evil, nothing to save. Each story is three to five short scenes spread over days, mostly talk on the way to something, never a wall of text; every one ends in a match, a small present or a good joke.

**Everywhere in chapters 1 to 2.5:** neighbours with something going on that moves a little each day. (S) The fish shop's rota nobody can read. Two old men who have been playing the same match for years and need a third person to look up a rule. A child saving up for one pack who finally opens it with you there. Somebody who lent out a card and is too polite to ask for it back. Ellie trying to learn to cook one dish before the Championship. Olly's lucky hat goes through the wash.

**Chapter 3, the hub:** (S) Scott, who arranged everything except enough chairs. A queue that everybody joins without knowing what it's for. A runner who keeps the scoreboard by hand. The friends don't say they'll be in the final; you find out.
- **Camp:** as decided: costume from both sides, harmless rivalry, then Giovanni the businessman makes peace, for a share of the snack stall. Archie and Maxie used to be flatmates (S).
- **Desert:** (S) a digging club that has found three sealed tombs, and a tea urn they're much prouder of. Are the Regis real? Nobody gets a proper answer, and the club is happier that way.
- **Space:** (S) a rocket that has been about to start for eleven days; the reason is always something small. A psychic who foresees everything one minute too late.
- **City:** (S) the kimono sisters each believe their own Eevee evolution is the sensible one. They haven't agreed on a restaurant either.

**Chapter 4** (S, the plot in one line each):
- **Mirage Forest:** the invitation comes with a map that is wrong. You walk through with a small group of other winners who all pretend not to be lost. Miniboss: the one who has been "nearly there" for two days.
- **Holon:** the tower's waves change Pokemon's types, and with that every deck. The researchers can't agree why. You help the way a card player can: play matches with each one's theory as the rule (one bonus rule per scientist), write down what happens. Alexander arrives as Silph's man, for the first time with a job somebody checks. He measures honestly, finds that it's Silph's own old transmitter, and has to say so out loud. That is his story: he does it. The boss is the head researcher, who would rather play for the last word than read the report.
- **Crystal island:** the quiet place where the elite players go when the tower is off. The crystals hum, the types come out new every day, and there is one last informal tournament without prize money, which everyone takes far more seriously than all the others. You find out who the others are when they aren't competing. Ellie and Olly turn up on a day trip. Alexander decides what he does next. The final boss plays the best deck in the game and the best loser in the game. At the end you're asked to write the invitation for the next one.

## 5. Never
Everything in the "Goes" lists and among the vetoes: always-visible displays in the overworld, progress bars for time, multi-pack buying, an owned mark in the holo shop, pack odds, number counters for Bench and Prizes, sample hands, sudden death, "Sixty-One", conspiracies about who pays or who draws the cards, Emerand and all its people, removal van or house move, Silph in Goldridge, a mountain above the clouds. No threats to the world, no villains.

## 6. How to work
- Maps: `MAP_CHANGES_2026-12-29.md`, rules and "How to work". Each area its own character; every edge closed by something natural; people never hidden, keepers at their till; water, fire and flags move (`Living_Maps`); afterwards `world_map.py` again.
- Decks: only official cards of the right sets, 60 cards, no mixed eras; strong enough by simulation; `restrictions` and `match_effects` for the bosses.
- Everything the player can reach must be saved, survive a reload and work for both players (`SecondPlayer`).
- One fresh agent per large, separate piece, two or three at once at most, each with its own files and its own test slots; check their result yourself, with pictures.
- Show Olly pictures of each finished area, before and after where there is one, and one short film per chapter. The final message is all Olly reads.
- Keep this file up to date: mark what is done, with the commit.

## Olly's wishes of 2026-12-29, evening (they win over everything above)
Night work: go on for as long as possible, don't stop to ask.
1. **EX League huge, all separate maps connected**, each joined to the hub only (no ring since 30 December, see `MAP_NOTES_2026-12-30.md`); Mirage Forest, Holon, Holon Lake, Crystal Island, Crystal Cave each its own map with its own mood.
2. **The plane is the red one with Latias on the tail** (`Image_Assets/Map_Objects/Plane`, made by `Room_Builder/planes.py`), door shut to fly; the wing seen out of the window is red too.
3. Verdant Forest: the giant mushrooms go; the others smaller, off the paths, behind trees; duller, more saturated glows in each mushroom's colour. The old windmill is a ruin, it must not turn.
4. Celeste Harbour: a scene of the SS Anne slowly pulling in; a better lighthouse light. The train to Port Silver takes 30 minutes, not 4 hours.
5. Gym Challenge: the commentator announces the new challenger on the first visit; after every win a round of applause and a line or two about how it went and who's next.
6. Many more small scenes and polish wherever they build the world: quick, easy to skip, calm, about friends and playing the game, never a crazy story.

## Olly, 2026-12-30 (wins over everything above)
- The first camp, desert and space maps are "great": keep feel and number of places, but **condense them**: less dead space and junk, places closer together.
- **The complex day system ends with chapter 2.5.** From chapter 3 a match still moves the clock on, but which OPPONENTS are out never changes with time; everybody goes home at midnight. **Beating people brings out new ones** (1 to 5, then more). NPCs may still differ by time of day, never by day. The player may be here for about 20 days.
- Each set needs a couple of dozen decks. Chapter 3's eleven sets should take about as long as chapters 2 and 2.5, so opponents must really count. Many opponents in a small space is fine ("videogamey").
- How it's built: `waves` in the People lists, `area_wins`, `core` decks: see AREA_BRIEF.md, WINS, NOT DAYS.

## Olly, 2026-12-30, after seeing chapters 3 and 4 (wins over everything above)
**Rules**
1. **The player never speaks.** No answer, no line, no input. A plain system line may add a fact or a joke once the talking is over: "(It's one...)".
2. **A cutscene only exists if** (A) movement or animation is needed, or (B) somebody has to come in or go away, or (C) it is a long talk between several people. Two people standing and talking is not a cutscene: they are ordinary people with flavour text.
3. **Everybody walks in as few turns as possible:** one straight line across and one straight line up or down; more turns only where something is in the way.
4. Longer is better, and more opponents, as long as every one is different.

**Backstory:** the player has lived in Celeste Harbour all their life. They grew up with the neighbours: Ellie (childhood friend, now long-time partner), her little brother Alexander, and Olly.
**Bakushin** runs or owns "almost everything". Silph and Bakushin are sister companies and work closely together.
**No Energy as presents** (the player has endless Energy). **The fish shop has no customers until it has fish.** **Ellie isn't stupid:** her silly questions about fishing are to wind Olly up.

**Maps**
- EX League: the hub loses its small copies of the four areas; one runway only. Everything made for the EX and Holon maps is about twice too big with outlines twice too thick: half size, closer together, less junk, fewer lamps.
- Mirage Forest: good, but no ice; a believable runway for the plane. Holon and its lake: layout fine, looks bad. Crystal Island: remote and barely touched, trees and crystals, hardly anything built. Crystal Cave: good; crystals glow softly in their own colour, none on the black rock, no lamps there.
- Port Silver: straight roads and right angles like Celeste Harbour, no brick with a visible grid, an easier rock pool with rocks half as thick.
