# Full check of the game (asked for by Olly, 2026-12-23)

Goes over as many sessions as it takes. Fix what is found, write it here, tick it off. **Only when every box is ticked: save, push, shut the PC down.**

Also asked for in the same message, before the check:
- [x] New **Silver and Gold** theme. The Ruby Sapphire theme is renamed **Red and Blue**. Waking up in the Port Silver hotel sets Silver and Gold. Options can switch between them.
- [x] Are the evolution items in, and can they be found in Port Silver?
- [x] Full review of the plan (`Chapter_2/PLAN.md`, `STORY.md`): consistent, on track, no blockers.

**Widened by Olly later the same night:** look at every nook and cranny. Bugs, issues, oversights, fun tweaks, aesthetic changes, as much spit and polish as possible. Everything should look great, the pixel art
should blend in, and it should all fit the lore. Keep going all night over as many usage sessions as it takes. Shut down only when everything that can be done unsupervised is done. Decisions that are his go on the list at the bottom.

## The seven checks (their words, shortened)
- [x] 1. **Functionality.** Works as expected, everything can be pressed and reacts as you would think, basic controls covered, controller and mouse/keyboard supported everywhere.
- [x] 2. **Balance.** Opponents start easy and slowly get hard. Cards bought fast and rewardingly enough. Cash and league/neo points worth the time. Gifts meaningful and logical. Fish fights the right length and difficulty for rarity and rod. No deck far too weak for its day.
- [x] 3. **Fullness.** Every NPC has audio, coin reward, cash reward, and text for win, loss and rematches.
- [x] 4. **Lore logic.** Right music, right style of coin, right deck and trainer type for who they are and what they say.
- [x] 5. **English human writing.** All text, messages and TV sound human and written by Olly.
- [x] 6. **Cheats and exploits.** Nothing done out of order, no unintended cheats, no way into debug mode, no clipping out of bounds.
- [x] 7. **Looks.** Every place looks right and makes sense: paths, layouts, interior size and proportion, shops big and full enough, sensible stock.

## Found and fixed

**1. Functionality**
- Half the shopkeepers in Port Silver stood too far behind their counters to be talked to. Every room was rebuilt and every person in the game is now checked by a tool that walks up to them.
- A pack from a set with no cards in it froze the game: it is skipped now.
- **The Neo Tournament was played from the entry desk to the champion scene**, a loss and a deck change included. Beaten leaders stood there twice, challengers went missing after a match, and a leader could be asked for after the
  tournament was over: all fixed.
- **Pokemon VS cards**: every attack, Technical Machine and Trainer was tried with heads, tails, a full board and an empty one. Cards from the set weren't being kept by the player, couldn't be searched for and were never shiny: they are now,
  and the set has its medal. Double Gust follows the order on the card.
- **The whole story was replayed on the new maps** with a watcher that reports anybody standing on top of somebody else: Mum and Dad, Ellie, Alexander and a whole row of friends were, in eight scenes. People now walk round each other.
- The sailor in Celeste no longer walks into the crates by the SS Anne.
- A deck in use can't be deleted and a deck that isn't 60 cards can't be played, so no story match can be started with a broken deck.
- Locked doors push you back a step instead of letting you stand in them. The pause menu puts the cursor back on the tile you opened.
- Buying evolution items, and what each one works on, in the shops and the bag.
- **A match could freeze for good**: cards that flip until they get tails never stopped under the "every coin is heads" rule. They stop at ten heads now.
- Opponents allowed several Energy a turn didn't attach the ones they drew late in the turn. Pilfer lost the Tool on Aipom. Pokemon returned to a hand or a deck kept effects they should have lost.
- About 19,700 test matches were played overnight. The last 3,300, with all of the fixes in, had no problems.
- Every menu, shop and phone app was walked with the arrow keys and a pad. The bag's items, the bottom row of Medals and the last row of Options couldn't be reached that way: they can now.
- **The opponent could get two turns at the same time**: pressing End turn while the prizes were still being dealt started their turn on top of yours. The button waits for your first turn now, and a turn can only end once. Found by a
  test player who presses everything, everywhere, much too fast: 17 saves, 51 long runs in the world and then hours at the match table, where every card is counted the whole time.
- Two Trainers played in the second after a draw were worked out on top of each other. Nothing else can be started now while one of your Trainers or Powers is being worked out.
- End turn could stay grey for a whole turn if you were looking at a pile when the turn began: it follows the match every moment now.
- The label in the middle of the board said "Your turn 1" during the coin toss and when the opponent began: it is blank until somebody's first turn, then says whose it is.
- Holding Shift on a line of the deck's contents list broke the card preview, and a stray "Name:" showed in the deck viewer.
- Card search and its effects list: normal capitals, section names beside their effects, and nothing hidden behind Done.
- Three dock signs in Celeste and the juice bar's sign could not be read, and the hurried barista could not be talked to.
- Quitting and coming back on the fishing boat works, and so does every story door in Port Silver at the stage it should be shut.

**2. Balance**
- **The match tester was ignoring every opponent's match rules.** Fixed. Everybody with a rule (the club, the Gym Challenge, the Pikachu fans, Mewtwo) was tested again, 48 matches each, and their stars and cash corrected.
- 25 weak decks brought up to their day. Lt. Surge was the only easy Gym Challenge leader: he now wins about as often as the others. Mewtwo used to lose three matches in four: his Pokemon have 40 more HP.
- The three Neo starter decks beat each other 48 to 56% of the time.
- **The eight Neo leaders**: decks reworked and played 24 times each against six decks a player could have on day 10. They win 54 to 92% of matches, Falkner and Bugsy gentle, Clair the hardest. Each has a rule of their own (Pryce's cold hurts
  your Active when it doesn't attack).
- All 114 visitors for Port Silver's days 3 to 7 are in, and the eight weakest decks were rebuilt.
- Money: no way to buy something and sell it for more. Fish fights get longer and harder with rarity in every place, old and new.

**3. Fullness**
- Every opponent has a sleeve, a coin of their own, cash, music and all five lines (Hiker Ben had none for winning on two days). The islanders have their own music. Kahuna and Neo champion medals.

**4. Lore logic**
- Eight people shared a first name with somebody else and eight shared a face: all changed. Famous characters' faces are only used for themselves.

**5. Writing**
- Every line in the game was read: dialogue, phone, messages, signs, medals, tutorials. British spelling, no repeated lines, and Pokemon, Cafe and Poke Ball always get their accents on screen.

**6. Cheats and exploits**
- Map edges closed, the viaduct can't be walked behind, every story door was tried at the wrong time. Mr. Debug still works in release builds, see below.

**7. Looks**
- All nineteen indoor places on the island and in Port Silver, the city and the lake were redrawn at Celeste's scale. New: a tram, a train that comes in over the viaduct, a fountain in the lake, Pokemon asleep on the
  roofs (Ellie mentions them on the phone), lit windows at night, thirty signs to read, and new phone maps for all three outdoor places.
- Holo cards: the shine is slower, comes round more often and follows the picture.
- Southern Island was painted again: jungle, hill, thatched huts, lanterns, waves on the beach, signs, new phone map. Celeste's station has benches and plants.
- The map in the bag was a scribble and the Elders' medal a white square: both drawn. Every item in the bag says what it is for. The trainer card goes silver with the Silver and Gold theme.
- The phone's music list uses the songs' real names under the game they come from.
- Shops: the cursor no longer runs across a price, four packs in a row fit on the screen, the mystery holo cards have gaps between them. The board's "Opponent's bench" label can be read over attached Energy.

## Needs Olly
- **Silver on day 4** beats a plain Neo starter deck 77% of the time. By then you'd have three days of new cards, but have a go and say if he's too much.
- **The Fire starter** does better against Port Silver than Water or Grass (55%, 37% and 33% of matches won).
- **Stars you gave yourself that test very differently:** Toby's Gigashock (1 star) wins 92%, Nurse Joyce's Jungle Migraine (3) 88%, Dean And Rosie's Boyfriend and Girlfriend (2) 89%. Alexander's Conversion 2 (2) wins 28% and Dexter's
  Transform (2) 33%.
- **The Pikachu fans** win 85 to 100% with their rules on. They're four stars now, but still only pay $55.
- **Mewtwo's 40 HP** (`Characters/Windmill.json`) and evolution items at $250 to $600: happy with both?
- **League rank rewards**: I picked them.
- **Mr. Debug** can be reached in a release build. Fine while you test, but he has to go before anybody else plays it.
