# Chapter 2.5: Goldridge and the e-Cards, day by day

**Parts of this are dropped: read `../DECISIONS_2026-12-26.md`, section 7, first.**

Fills in section 5 of `../STORY.md`, which wins wherever the two differ. What is marked (O) there is fixed; everything here is a suggestion Olly can change. `PLAN.md` in this folder is dead: ignore it.
Maps and marker names: `ASTRA_GOLDRIDGE.md`. Rules for decks, people and dialogue: `../Chapter_2/CONTENT_RULES.md`.

**In one line:** an old gold town ran out of gold, until somebody noticed that people will also queue in the rain for shiny cards.
**Tone:** low stakes, warm, dry British humour. Nobody is a villain and nothing is at stake except a tournament. Two sentences are plenty. Never explain a joke.

## Running jokes

1. **Nobody at Silph Co can spell Alexander.** Door sign "ALEXANDRA", badge "ALEX ANDER", programme "Mr A. Lexander", cake "WELL DONE ALAN". He's too polite to say. Giovanni gets it right the first time, and that is half of why he says yes to him.
2. **What the Pokemon had for breakfast.** The strip's least important feature is the one everybody wants. ("Pidgey. Breakfast: a chip. Not its own chip.")
3. **Bill is a Slowpoke.** He got on the wrong train last time, so he sent himself through the Uplink to save the fare. The Uplink only carries Pokemon, so it made him one: "closest match". He says one word every ten seconds.
   The speech has 900 words. People keep patting him and feeding him. He wins a rosette at the inn, and asks to keep it.
4. **Gold fever.** Old miners open packs with helmets and sieves and shout "HOLO!" down the street. The card shop is the old Assay Office. The scales are still on the counter, under a sign: "NO WEIGHING THE PACKS."
5. **Olly brings his rod to the aquarium.** It's taken off him at the door and he gets a ticket for it, like a coat. By day 5 he works there. By day 7 he has keys.
6. **Ellie pans for gold** with complete seriousness, and buys the hat. Three days, nothing. Olly finds a nugget because he dropped his sandwich in the stream, and gives it to her. It's fool's gold. She knows. She wears it anyway.
7. **Team Rocket's stall:** "JENUINE POKEMAN CARDS. CHEEP." CHARZARD, PICKACHU, BLASTOYS, MEWTHREE. The reader on every one: "Breakfast: none. This isn't a Pokemon." They draw the strips on with felt-tip.
8. **Mr Smiht** is on work experience in the card shop. Badge: "TRAINEE. Be nice." He's on chapter 2 of his book, "Giving People The Right Change".
9. **The bikers** followed everyone again. The bikes went up in the cable car, one at a time. It took all day.

## Before it starts, in Port Silver

- After the Neo final, **Morty** gives the player a cracked hand mirror: "You dropped this. Or you're about to."
- The evening after `dinner_silph` Alexander leaves for Goldridge. Next morning or later he rings the player: the launch is tomorrow night, tickets are waiting. "Bakushin are paying. It's first class. There's a biscuit."
- From then on Platform 2 in Port Silver goes to Goldridge (4 hours), and so does the Sea Gallop from the docks. Olly and Ellie come along on the first trip. Goldridge has its own day count, like Port Silver.

## The days

One scene waits in each place until the player walks in, at most one per time of day, exactly like `Silver_Days.gd`.

| Day | Scenes |
|---|---|
| **1** | **Arrival.** A woman from Silph Co holds a sign, "ALEXANDRA'S FRIENDS". "That's us. I think." First ride up in the cable car, everyone at the window, and at the top there's nothing but cloud. "On a clear day you can see Port Silver." Alexander shows the lab, the reader and his door sign. He isn't giving the speech, Bill is. "I just built it." **A free deck:** Echo or Electric Garden, Ellie takes the other one. Olly gets a mug. One room at the inn, for all four of you. |
| **2** | **Breakfast:** a Slowpoke is sitting at your table and nobody knows whose it is. "...Al...ex...an..." Ellie works it out first. **Afternoon, lab:** Alexander practises on you and you choose three of his lines. **Evening, the launch:** the big screen dies, he puts his cards away and just talks. When he was little he used to line his cards up on the windowsill and wonder what they'd been doing all day. "So I built the thing that asks them." The whole hall wants to scan something. Then the first match on the readers: you against Ellie, on stage. **From now on:** E-Points, Expedition packs, the Scan app on your phone. |
| **3** | **The old town has gold fever.** The queue at the Assay Office, the Rocket stall, Mr Smiht. **The aquarium opens:** Olly and his rod. Aquapolis packs, first at the aquarium's shop, from day 4 in town. |
| **4** | **Getting Bill back.** Alexander prints a card with Bill's own strip and you scan it with your phone. He comes back in the middle of his speech: "...and in conclusion, thank you for coming." Four copies of **Bill's Maintenance**: "They named a card after it. They thought I was joking." He goes home in the cable car. The one going up. |
| **5** | **The clouds lift.** For the first time you can see everything: the sea, Port Silver, the bridge. Nobody says anything for a while. Skyridge comes out. **Giovanni and Silver** play their weekly match at the stone table; Giovanni just happened to be passing, by helicopter. He'd like to meet whoever built the reader. "It's Alexander, isn't it?" Even Alexander looks round to see who he means. |
| **6** | **The mine.** Ellie's hat, Olly's sandwich, the nugget. The old miner: the best mirrors in the country were made here, crystal from this wall and gold on the back. "They stopped. People complained their reflections were late." One went to a hotel in Port Silver. They bricked the room up. |
| **7** | **The aquarium after closing.** Olly has the keys. Chips on a bench in the tunnel, lights off, Chinchou and Lanturn everywhere. Then something very big goes past, slowly. Olly, after a while: "That's not on the list." |
| **8** | **The e-Card Championship is announced,** 64 names on the board. You need enough E-Points to be one of them. Dad has entered Mum. Rocket have bought every ticket for the wrong day. Giovanni buys their whole stall to be rid of it. They can't work out the total, so he does it for them. |
| **9 on** | **The Championship,** as in `STORY.md`: random, random, Alexander, random, Olly, Ellie. Between the rounds the board fills in, with a line or two about the others ("Grunt disqualified. Brought his own dice."). Mum and Dad have turned the old banner round and written on the back. |
| **After** | Sunset at the lookout: Giovanni asks Alexander what he'd make if nobody ever told him no. "...Bigger ones." He asks the three of you before he says yes. The contract has his name on it, in gold, spelled right. **The winners' party** is in the hotel in Port Silver. The camera drifts outside, past the flats, where a removal van is being loaded. It drives off. End of chapter 2.5. |

**The mirror** (any Bedtime in the hotel corridor, once you have Morty's mirror) is in `STORY.md`. The miner on day 6 and one line from Dad ("There are three rooms on that floor. I've counted.") are the hints.

## Systems to build

- **Region "gold"** in `Travel.gd`: own day count, train from Platform 2 (the spare platform door already exists), Sea Gallop from the docks, sleeping in the bunk room. `Gold_Story.gd` and `Gold_Days.gd` in the style of the two Silver ones, scenes in `Scripts/Cutscenes/Gold_*`, people in `Story_Cast.json`. Every scene and every variation goes into the debug cutscene menu.
- **Cable car:** talk to the operator and choose a level, any time of day. A short crossing in the style of `Travel_Crossing.gd`, up or down the mountain picture.
- **e-Cards only:** every table in Goldridge has a reader, and it only takes cards with a strip: `ecard1` to `ecard3` plus basic Energy. Its own current deck, so nobody has to rebuild a deck when they travel (see how Port Silver does it with `Neo_Rules.gd`).
- **E-Points** = another League (the functions take an id), with its own desk and points shop in the lobby. The rank needed for the Championship should take about 25 to 30 wins.
- **Scan app** (`Scripts/Phone/`): choose an e-Card Pokemon you own, a light runs along its strip, and it tells you what it had for breakfast. One short line for every Pokemon in the three sets, all different, all in character, none longer than about 60 letters. The app counts how many you've found. Medal for all of them.
- **Packs:** `ecard1` from day 2, `ecard2` from day 3, `ecard3` from day 5, with the official English fronts like all the others. Crystal cards in the secret slot, reverse holos if the set has them in the game. Prices so that a day of wins buys a few packs, not the set. The six official theme decks (Echo, Electric Garden, Rock Garden, Abyss, Eeveelution, Mind Machine) at the deck seller.
- **The Championship** (`Tournament.gd` has the desk, the locked deck and the fee): a bracket of 64 with real names from chapters 1, 2 and 2.5, played round by round on the arena's big screen. Saves before you go in. After a loss: Retry or Quit, as in `STORY.md`.
- **The mirror match:** the player's own deck, coin, costume and name. The reflection moves the wrong way (`STORY.md`).
- **Shops:** cards, theme decks and a card buyer in the Assay Office; dolls, coins and sleeves at the aquarium; food at the inn; points shop in the lobby. Everything new needs a price that fits what chapter 2 charges.
- **Also:** fishing tables (harbour pier; the underground lake has the ancient ones), wild and roof-sleeping Pokemon, Pokemon in the aquarium's tanks, phone lines for every friend, Mum, Dad and Bill (`Phone_Chat.json`, a `gold` block), TV programmes, passing remarks, signs, music from the `UNUSED` files in `Audio/BGM` (Fallarbor, Fortree, Dive, Sealed Chamber, Cave of Being, Route 216, RS Sootopolis fit well), credits for new music.

## People and decks

- **60 opponents and 6 finalists,** as `CONTENT_RULES.md` section 5 says: 24 in the old town (days 1 to 3, easy to medium, Expedition), 18 at the aquarium (days 3 to 5, with Aquapolis), 18 on the ridge and in the mine (days 5 to 8, with Skyridge), then a 4-day rotation. They stand on the `Spot_n` markers (`"at": ["Spot_4"]`, the way `Story_Cast.json` does it).
- The first few explain what's new by using it, not by lecturing: one Supporter a turn, Poke-Powers and Poke-Bodies, Technical Machines, reverse holos.
- All existing sprites are in use. `Scripts/Utilities/Room_Builder/guest_builder.py` builds new pairs (that's where `SilverGuest_01` to `_90` came from): make `GoldGuest_01` on, dressed for the place. Miners, pan sellers, divers, aquarium staff, climbers, engineers, journalists, old couples.
- Old friends turn up: the bikers, a few Celeste faces with their first e-Card deck, the trio in the inn, Coral and Finn for the aquarium.
