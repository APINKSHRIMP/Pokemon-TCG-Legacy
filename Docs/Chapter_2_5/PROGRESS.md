# Chapter 2.5: how far it is

The plan is in `DESIGN.md`, the fixed story in `../STORY.md`, section 5.

## Done

- **Maps:** all 13 by Astra. The aquarium and its tunnel have swimming Pokemon in them, and the ridge is inside a cloud until day 5.
- **People and decks:** 60 opponents, three finalists, the three friends' decks, 18 people who work there. All decks tested against the starter decks.
- **Packs, theme decks, shops:** 12 official pack fronts, the six official theme decks, card shop, inn, aquarium shop, E-Points shop.
- **Region, train, cable car:** the TV in the inn has Goldridge programmes. Platform 2 in Port Silver opens once Alexander has rung (the day after his news at dinner). Each region keeps its own day and its own deck.
- **Story, days 1 to 8:** arrival, the ridge, the lab and the first deck, the inn, the Slowpoke, the launch, jenuine cards, the aquarium, getting Bill back, the clouds, Giovanni and Silver's table, the mine, the tunnel, the announcement.
- **Scan app:** a different breakfast for all 251 Pokemon in the three sets, and a medal.
- **The Championship:** 64 names, six rounds, the board, Retry or Quit. Then the contract on the ridge and the party in Port Silver.
- **Fishing and wild Pokemon:** the pier and harbour wall (shellfish, seals, Lapras), the lake in the mine (the ancient ones), Pokemon on all four outdoor maps.
- **The mirror:** Morty hands over a cracked hand mirror after the Neo final. At Bedtime there is a fourth door in the hotel corridor.

Every scene is in the debug cutscene menu under GOLDRIDGE, THE e-CARD CHAMPIONSHIP and THE MIRROR.

## Matches (25 December, early morning)
- 24 automatic matches for each of the 63 opponents, against Echo, Electric Garden, Abyss and Mind Machine: no errors. Three decks in the mine were weak for 4 stars: Florian's Murkrow could never pay for their attack and Lucius had too few Basics, so both decks were changed and went from about half to 70 to 75 % wins; Isadora now has 3 stars. Anton has 4, Bartleby, Marisol and Cosmo 3. The cash follows the stars.
- The bot that plays the player's side loses most matches to nearly everybody, so the win rates are only good for comparing opponents with each other.

## Last round (25 December, night)
- Things to read on every Goldridge map (`Reading_Spots.gd`), passing remarks, fishing from the pier, the harbour wall and the mine lake.
- Outdoor maps made from one picture (Port Silver, lake, island, Goldridge) keep the camera on the picture: `camera_stays_on_map()` in the map script. Camera offsets go through `Player.camera_middle()`.
- `--walk` also reports fishing spots nobody can stand in.

## Played through (25 December, late night)
- One save from the evening after the Neo Tournament to the removal van: the call, the train both ways, days 1 to 10, 600 E-Points won in matches, the Championship with a win, a Retry, a Quit and a load in the middle, the mirror lost and won, the party. No dead ends left. You can also take the Sea Gallop from the docks in Port Silver (Ferryman Fergal at both ends, `Travel.gd`): same rules as the train, played through on the first trip and later ones.
- Fixed on the way: the friends' lines keep up with the Championship and nobody is in two places; the arena door says why it's shut; people standing beside a sign can be talked to (`Player.faces_a_person()`).
- **Looks:** every house in the old town is made of the same timber parts (`painted()` in `goldridge_town.py`: four roofs, seven paints, shops and workshops), so doors and windows are one size everywhere. It has painted houses, shop fronts, gardens, stalls, washing and a waterfall (`goldridge_town.py`: `STREETS` and `FRONTS` in `map_goldridge.py` say what stands where). Ridge with real grass and soft clouds below, aquarium terrace with beds and banners, calmer rock everywhere. The other rooms were looked at by day and night and left as they were.
- The spots in `Reading_Spots.gd` belong to things in the pictures: when a map changes, look whether the bench or stall is still there.

## Shown instead of told (25 December, last)
- **The last shot** (`Removal_Van.gd`): Port Silver in the evening, set up far away from the hotel map with its own camera, a van being loaded outside the flats, one box to read, and the drive past the hotel. Then "End of chapter 2.5" as a title (`Cutscene.title_card()`). Van, boxes and door: `Image_Assets/Map_Objects/Removal_Van/`; the van is the delivery van from the city map, turned round and painted white.
- **The tunnel after closing:** lights off, only Chinchou and Lanturn about, then something longer than the screen swims over the tunnel (`Big_Shape.gdshader`): dark behind both windows, a shadow on the floor between them. Its outline comes from Lugia's overworld picture, stretched and softened.
- **The launch:** the arena screen shows the official Expedition logo, flickers and dies (`screen_fails()`), the hall goes dark but for one spot on Alexander (`spotlight()`), and Cubone's answer types itself out on the screen (`show_answer()`). It is still up after the match with Ellie.
- All three filmed from the debug cutscene menu at 16:9 and 21:9. The sounds (van doors, engine, reader) were picked or made without hearing them.
