# Decks, cards and people: the rules

Written for the first half of chapter 2 and still true. Claude makes all of these now; Astra only makes maps (`ASTRA_WORK.md`).

## 1. Decks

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

**Neo leader decks** (group 9 above) are looked up by these names: Falkner `Violet Skies`, Bugsy `Hive Mind`, Whitney `Milk Money`, Morty `Curtain Call`,
Chuck `Waterfall Training`, Jasmine `Iron Lighthouse`, Pryce `The Long Winter`, Clair `Dragon's Den`. They follow the Neo+ rules. Each leader has a rule that only
helps their own named Pokemon (Falkner's retreat for free, Jasmine's take 10 less, and so on; see `Characters/Story_Cast.json`), so their VS Pokemon must matter.

**The VS set** needs `Card_Set_Data/vs1.json` plus an entry in `Set_List.json`, and every card in it needs a `rarity`, or its packs hold 6 random cards. si1 has none on purpose.

---

## 2. Cards

**Southern Islands (18):** the dark holo backgrounds make the text unreadable. Rebuild all 18 as clean non-holo cards from one template.
`hybrid_neo_gym_pokemon_tcg_photoshop_template_by_icycatelf...psd` in Downloads is a good base. Take the illustration from the best scan you
can find. **Set all text as real type, never with an image generator.** Words and numbers come from `Card_Set_Data/si1.json`.

**VS (141 + the secret Rocket's Tyranitar):** the same way, in English, set id `vs1`. Card data goes in `Card_Set_Data/vs1.json` in exactly the
format of `neo1.json`. Translate from two independent sources and note any card where they disagree. Do the eight Johto leaders first so
Claude can start on their effects.

**Files:** `Image_Assets/Card_Image_Library/<set>/Large/<set>-<number>.webp`, 600x825, quality 90. Check every finished card at full size and
at 25%: no clipped text, right symbols, right numbers.

---

## 3. Sprites and other art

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

---

## 4. People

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

**Taken already**

**The story's own people are done** (`Characters/Story_Cast.json`): the family, the friends, the police sergeant, the thief, every shopkeeper and desk in the scenes
above, Bill, all eight leaders and the announcer. Leave them out of your map files, and don't reuse these sprites: `KahunaNanu`,
`KahunaHapu`, `KahunaOlivia`, `Silver`, anything starting `TeamAqua` or `TeamMagma`, `0mum`, `0dad`, `Policeman3`, `Policeman4`,
`Owner`, `Courier`, `Burglar`, `DepotAgent`, `OfficeWorker_M5`, `Skier_F`, `Sailor3`, `PokemonBreeder_F4`, `Beauty6`, `Beauty7`, `PunkGirl2`, `Bill`, `StreetBoy`,
`TrialGuide_M`, `Lana`, `Burglar_Guest`, `Veteran_M4`, `ParasolLady`, `ParasolLady2`, `Youngster7`, `RisingStar_F`, `Gentleman9`, `Swimmer_M4`, `Fisher_M6`, and the Johto `Gym_Leader_*`. Their first names are taken too:
Bertram, Cornelius, Silas, Jaxon, Augusto, Romy, Odette, Zeke, Kailani, Nalu, Makoa, Marlow, Nanu, Hapu, Olivia, Silver, Keoni, Leilani, Trevor.

**Coins already promised:** everything in `cosmetic_shop_inventory.json`, the leaders' (`Lugia Silver`, `Celebi Green`, `Blissey Pink`, `Umbreon Black`, `Lucario Gold`,
`Steelix Silver`, `Suicune Silver`, `Dragonite Gold 2`), and `Pikachu Silver 2`, `Crobat Pink`, `Azumarill Blue`, `Croconaw Silver`, `Manaphy Blue`, `Zzzz Lillie Purple`. Don't give them to opponents.

**The Cool Guy Biker Gang**
- Taken sprites: `Biker`, `Roughneck`, `StreetThug`, `Rebel`, `PunkGuy2`, `TeamSkull_M`, `TeamSkull_F`, `TeamGalactic_M`, `TeamGalactic_F`, `TeamPlasma_M`, `TeamPlasma_F`, `TeamPlasma_M2`,
  `TeamPlasma_F2`, `TeamRocket_M2`, `Cyclist_M`, `RollerSkater_F`, `NinjaBoy2`, `Smasher`, `Striker`, `BlackBelt5`.
- Taken names: Kev, Paul, Wayne, Jinx, Spike, Dazza, Shaz, Orson, Stella, Gavin, Maude, Rodney, Trish, Leroy, Nigel, Kelly, Shane, Bernadette, Lee, Clint.
- Taken coins: every `Darkrai`, `Zoroark`, `Yveltal`, `Tyranitar`, `Team Plasma`, `Hydreigon`, `Absol`, `Sableye`, `Dusclops`, `Giratina`, `Roaringmoon` and `Zz Charizard Black` coin still unused, and
  `Zzzz Acerola Purple`, `Leafeon Green`, `Zz Necrozma Gold`, `Zzzz Lillie Purple`, `Croconaw Silver`. There aren't enough unused coins for everybody: when they run out, leave the coin off.

**Already used in the Town Hall, don't use again:** the ~80 people in `Characters/TownHall_Upstairs.json` (sprites, names and coins), plus the sprites
`StaffMember`, `TeamRocket_M3` and `OfficeWorker_F2`. Bikes are done: `Image_Assets/Map_Objects/Bikes/Bikes.png`.

---

## 5. Goldridge (chapter 2.5), when Olly says so

**Decks:** 60 opponents. e-Card sets only, plus basic Energy: 24 easy to medium Expedition ones for the old town, 18 medium to hard with Aquapolis for the aquarium, 18 hard with Skyridge for the ridge. Six more, 5 stars,
for the championship: three strangers, then `Alexander e-Card Final` (Porygon and machines), `Olly e-Card Final` (fish), `Ellie e-Card Final` (Eevee's evolutions, the best deck of the era). All the variety, testing and
rating rules in section 1 still apply.

**Packs:** `ecard1_a` to `ecard3_c`, three designs each.
