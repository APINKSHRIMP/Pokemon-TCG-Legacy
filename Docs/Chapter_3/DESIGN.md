# Chapter 3: Emerand and the EX cards

Fills in section 6 of `../STORY.md`, which wins wherever the two differ. What is marked (O) there is fixed; everything here is a suggestion Olly can change.
Maps and marker names: `MAPS.md` in this folder. Rules for decks, people and dialogue: `../Chapter_2/CONTENT_RULES.md`.

**In one line:** you've just moved to the biggest city there is, you don't know a soul, and everybody in it is arguing about cards.
**Tone:** the same as before: low stakes, warm, dry. Magma and Aqua are two fan clubs with matching hoodies, not villains. Two sentences are plenty. Never explain a joke.

## Who you are

- Somebody new (O). A Port Silver local: you lived in the flats, number nine. You watched the Neo Tournament from the back row, and you can't stop telling people.
- You've met nobody from chapters 1 and 2. You know them from posters. Olly's on one of them, by accident, eating.
- You own nothing but a rucksack and a kettle. Your first deck comes on day 1.

## Running jokes

1. **Number nine.** The sign outside the flats said "No ball games. That means you, number nine." That was you. People from Port Silver keep recognising you by it.
2. **The kettle.** It's the only thing the removal van didn't lose. The rest of your boxes turn up all over the city, one at a time, always with something missing and an apology. (Eight boxes to find: furniture for the flat.)
3. **Up a mountain or on a beach.** Magma and Aqua can't agree where the final should be held. Magma's plan has no water. Aqua's plan has no floor. Each club has a petition, and everybody in the city has signed both.
4. **The two leaders are neighbours.** Maxie and Archie share a garden fence. They're polite about the bins.
5. **The thief's shop (O)** is open, sign spelled right. He gives you a pack and checks three times that it's his to give. The receipt is a page long.
6. **EX.** Nobody knows what it stands for. Everybody's sure. ("Extra." "Excellent." "My ex.") Alexander knows, and he's been asked not to say. He had to put something on the form.
7. **"Do you know the champion?"** Everybody claims to have met the player from chapters 1 and 2. All the descriptions are different, and one of them is a Snorlax.
8. **Bakushin's front desk.** The visitors' book from Port Silver has turned up here. It's still empty.

## Before it starts

- The removal van from the end of 2.5 drives past the party. Fade. A desk, a stamp, a **passport** (O): look, name, date of birth. The clerk reads it all back wrong. "Welcome to Emerand. Next!"
- The first player's cards, coins and sleeves stay with the first player. The new one starts from nothing.

## The days

One scene waits in each place until the player walks in, at most one per time of day, as in `Silver_Days.gd` and `Gold_Days.gd`.

| Day | Scenes | Sets on sale |
|---|---|---|
| **1** | **Moving in.** Off the ferry with a kettle. The flat has a bed, a window and a neighbour, **Wally**, who has never won a match and is very good at losing. He gives you his spare deck: Ruby or Sapphire. First match against him, on a cardboard box. | EX Ruby & Sapphire |
| **2** | **Two queues.** Two crowds in red and blue outside the same card shop. Each thinks the other lot are pushing in. You're asked to sign two petitions with the same pen. | |
| **3** | **The sandpit.** A sandstorm blows through the park at the same time every day, because someone left the fan on at the film studio. Pokemon-ex explained by being beaten by one: two Prizes. | EX Sandstorm |
| **4** | **The first box.** Your winter coats, delivered to the zoo. A Snorlax is wearing one, and it suits it. | EX Dragon |
| **5** | **Pick a side. Or don't.** A day with each club: Magma digs a hole for the final, Aqua fills it. You can join either for a hoodie, or neither for a biscuit. It changes who greets you, and nothing else. | EX Team Magma vs Team Aqua |
| **6** | **The museum at night.** The museum of things nobody's sure about. The curator asks you to look at a door that hums. It's the fridge. | EX Hidden Legends |
| **7** | **The thief's shop (O).** One pack, checked three times. He asks after Ellie. "Is she still quick?" | EX FireRed & LeafGreen |
| **8** | **Alexander's window.** From the street you can see a windowsill with cards lined up on it. He waves. He doesn't know you, he just waves at everybody. Giovanni's idea: turn the name into something people like. | EX Team Rocket Returns |
| **9** | **Something fell on the roof.** The whole building goes up to look. It's a satellite dish. Then the lights do something odd for one second, and nobody mentions it again. | EX Deoxys |
| **10** | **The petition is counted.** 40,000 votes each. The mayor suggests somewhere that is both: a beach at the bottom of a mountain. Silence. "...We could have done that in the first place," says Archie. "Put it in the minutes," says Maxie. | EX Emerald |
| **11** | **Friends you haven't met.** Coral and Finn are here on holiday, with a photo of the beach in the wrong country. | EX Unseen Forces |
| **12** | **The hall is being built** and everybody has a job. Yours is holding a rope. It turns out not to be attached to anything. | EX Legend Maker |
| **13** | **The night before.** Wally wins a match. Against you, if you let him play it. The whole stairwell hears about it. | EX Power Keepers |
| **14 on** | **The EX Tournament.** The final bosses fly in (O): Olly, Ellie, Alexander, and last of all the player from chapters 1 and 2, with the name, the look and the deck that won the e-Card final. They say very little. You always chose their lines yourself. | |
| **After** | **They give you everything (O):** cards, coins, sleeves. "You'll look after them better. I've got fishing." Four of you on a bench, then five. From then on you can swap between the two. | |

## Systems to build

- **The passport:** a screen with a photo box (choose a look), a name and a date of birth. Two save profiles in one slot. *(started, see PROGRESS.md)*
- **Swapping characters** (O): from the pause menu, once the EX final is won. The first player keeps fishing, Pokemon and costumes; battles, cards and rank belong to the second.
- **Region "emerand"** in `Travel.gd`, own day count and own deck, in the style of Goldridge.
- **EX Rules** (`Neo_Rules.gd` style): tables take `ex1` to `ex16`. Pokemon-ex give two Prizes, which the match engine already knows.
- **EX League** with its own desk and points shop. The rank for the tournament: about 30 wins.
- **Boxes:** eight pieces of furniture for the flat, one a day from day 4, each in an odd place.
- **Clubs:** a flag for Magma, Aqua or neither. Greetings and one costume, nothing that locks anything.
- **Packs and theme decks:** the official English fronts for the twelve sets and their official theme decks (names below, recipes to be looked up).

| Set | Theme decks |
|---|---|
| EX Ruby & Sapphire | Ruby, Sapphire |
| EX Sandstorm | see the official list |
| EX Dragon | see the official list |
| EX Team Magma vs Team Aqua | Team Magma, Team Aqua |
| the others | see the official list |

## People and decks

- **72 opponents and 5 finalists.** 24 for days 1 to 4 (easy to medium, Ruby & Sapphire to Dragon), 24 for days 5 to 9, 24 for days 10 to 14, then a 4-day rotation. Never two people with the same first name, sprite or coin.
- Existing sprites kept for this chapter: everything that starts `TeamAqua` or `TeamMagma`. All the others need new pictures from the sprite kit (`EmeraldGuest_01` on): office workers, couriers, street musicians, students, builders, gardeners, a very small mayor.
- The first few teach by playing: Pokemon-ex, two Prizes, Poke-Powers.

## For Olly to decide

1. Is **Wally** all right as the neighbour, or should it be somebody of your own?
2. **Emerand** as a harbour city with a mountain behind it, so that both clubs are nearly right?
3. The first player's last lines: silent, as above, or should they talk?
4. Does joining Magma or Aqua matter more than a hoodie and a hello?
