# Chapter 3: progress

Story `../STORY.md` section 6, design `DESIGN.md`, maps `MAPS.md`. No map of Emerand exists yet, and Olly hasn't agreed to the design or the map list.

## Built
- **Two players in one save** (`Second_Player.gd`): the second one has a whole save of their own in the slot's `Second_Player` folder; every GameState path follows whoever is active (`save_folder()`). Continue on the title screen goes on with whoever played last.
- **The passport** (`Passport_Scene.tscn`): look, name, birthday, stamp. Not started by the story yet: at the end of 2.5 set `next_scene` in `Passport_Script.gd` to the ferry map and open it after the winners' party.
- **"They give you everything"** (`SecondPlayer.hand_over()`): cards, decks, coins, sleeves, energy styles and packs move across. The first player keeps the coin and sleeve in use.
- **Swapping:** the Swap app on the phone, there once everything has been handed over. Both ways tested.
- Friends don't ring the second player, and the Port Silver and Goldridge scenes with the friends don't start for them.
- Debug menu: CHAPTER 3.
- **24 people with decks for days 1 to 4:** `Inbox/people_days_1_to_4.json` (name, first day, five lines, 60 cards each; counts, evolutions and energy checked by script). Not in the game yet: they need places to stand, sprites (`EmeraldGuest_01` on) and coins. Their stars are estimates, no matches have been played with them.

## Next
- Maps, once agreed. Then region "emerand", days, EX rules and league as in `DESIGN.md`.
- Olly, Ellie, Alexander and the others talk to the second player as if they knew them: they need lines of their own (or to stay away) in Port Silver, Celeste Harbour and Goldridge.
- The second player has to register at the Town Hall in Celeste Harbour, and starts at rank 1 in Port Silver.
- Shops for the first player after the handover: no cards, only fishing, food, costumes and dolls.
