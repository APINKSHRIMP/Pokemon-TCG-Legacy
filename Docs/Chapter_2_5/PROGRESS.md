# Chapter 2.5: how far it is

The plan is in `DESIGN.md`, the fixed story in `../STORY.md`, section 5.

## Done

- **Maps:** all 13 by Astra. The aquarium and its tunnel have swimming Pokemon in them, and the ridge is inside a cloud until day 5.
- **People and decks:** 60 opponents, three finalists, the three friends' decks, 18 people who work there. All decks tested against the starter decks.
- **Packs, theme decks, shops:** 12 official pack fronts, the six official theme decks, card shop, inn, aquarium shop, E-Points shop.
- **Region, train, cable car:** Platform 2 in Port Silver opens once Alexander has rung (the day after his news at dinner). Each region keeps its own day and its own deck.
- **Story, days 1 to 8:** arrival, the ridge, the lab and the first deck, the inn, the Slowpoke, the launch, jenuine cards, the aquarium, getting Bill back, the clouds, Giovanni and Silver's table, the mine, the tunnel, the announcement.
- **Scan app:** a different breakfast for all 251 Pokemon in the three sets, and a medal.
- **The Championship:** 64 names, six rounds, the board, Retry or Quit. Then the contract on the ridge and the party in Port Silver.
- **Fishing and wild Pokemon:** the pier and harbour wall (shellfish, seals, Lapras), the lake in the mine (the ancient ones), Pokemon on all four outdoor maps.
- **The mirror:** Morty hands over a cracked hand mirror after the Neo final. At Bedtime there is a fourth door in the hotel corridor.

Every scene is in the debug cutscene menu under GOLDRIDGE, THE e-CARD CHAMPIONSHIP and THE MIRROR.

## Next

- Every opponent and flavour line read once more in the game.
- Passing remarks, TV programmes.

## Last round (25 December, night)
- Things to read on every Goldridge map (`Reading_Spots.gd`), passing remarks, fishing from the pier, the harbour wall and the mine lake.
- Outdoor maps made from one picture (Port Silver, lake, island, Goldridge) keep the camera on the picture: `camera_stays_on_map()` in the map script. Camera offsets go through `Player.camera_middle()`.
- `--walk` also reports fishing spots nobody can stand in.
