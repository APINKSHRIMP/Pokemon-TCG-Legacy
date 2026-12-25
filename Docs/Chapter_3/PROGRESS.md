# Chapter 3: progress

Story `../STORY.md` section 6, design `DESIGN.md`, maps `MAPS.md`. No map of Emerand exists yet, and Olly hasn't agreed to the design or the map list.

## Built
- **Two players in one save** (`Second_Player.gd`): the second one has a whole save of their own in the slot's `Second_Player` folder; every GameState path follows whoever is active (`save_folder()`). Continue on the title screen goes on with whoever played last.
- **The passport** (`Passport_Scene.tscn`): look, name, birthday, stamp. Not started by the story yet: at the end of 2.5 set `next_scene` in `Passport_Script.gd` to the ferry map and open it after the winners' party.
- **"They give you everything"** (`SecondPlayer.hand_over()`): cards, decks, coins, sleeves, energy styles and packs move across. The first player keeps the coin and sleeve in use.
- **Swapping:** the Swap app on the phone, there once everything has been handed over. Both ways tested.
- Friends don't ring the second player, and the Port Silver and Goldridge scenes with the friends don't start for them.
- **A stranger in the old towns:** `SecondPlayer._open_the_world()` leaves the stories of chapters 1 to 2.5 told, the trains running and the clocks at day 40 / 30 / 20. `Second_Player_Lines.json` holds what the friends, Mum, Dad and the shopkeepers say to them (one set before the handover, one after). They sign up at the Town Hall in Celeste Harbour before anybody plays them, are in the Neo League at rank 1, get a rod at the FISH shop, and the Neo Tournament and the e-Card Championship are over.
- **The first player after the handover** (`is_retired()`): fishing, food, clothes, dolls, Pokemon and travel as before; opponents only chat, and card counters turn them away.
- Debug menu: CHAPTER 3.
- **24 people with decks for days 1 to 4:** `Inbox/people_days_1_to_4.json` (name, first day, five lines, 60 cards each; counts, evolutions and energy checked by script). Not in the game yet: they need places to stand, sprites (`EmeraldGuest_01` on) and coins. 24 matches each against the four Ruby & Sapphire and Sandstorm theme decks (`Autotest_Runner --real --cast=PATH`): no errors, every deck plays, six star ratings corrected. Sigmund's and Barnabus's decks each failed to attack in 2 of 24 matches, Meredith's in 1.

## Next
- Maps, once agreed. Then region "emerand", days, EX rules and league as in `DESIGN.md`.
