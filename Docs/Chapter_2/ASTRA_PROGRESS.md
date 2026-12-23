# Astra • Chapter 2 handoff

## Starting point

- Read the four handoff files in order. PLAN §2 takes precedence. Working only on `astra` in `C:\Pokemon TCG Legacy Astra`, starting at `c32ee4f3`.
- Clean baseline on 23 Dec 2026. The content check found 0 errors, 9 warnings and 23 to-do items. Five deck-name case warnings, the travelling Captain and three copy limits in unused TEST pre-date this work.
- All Godot probes run muted with temporary APPDATA. Card reference data comes through GameDataManager. Shared edits go to Claude via Inbox. Use only supplied art for existing characters.
- In progress — FIRST Gym Hero and Town Hall decks, parent and fishing sheets. No prior Astra items were marked complete.

## FIRST handoff

- Fish sheets complete. All 34 missing species have normal and shiny 256×256 walk sheets and 96×96 guide pictures (136 new WebPs). Checked the four directions against both portraits and verified the decoded pixels. Used the named Gen 9 followers for Alola, Inteleon and Gen 9, SageDeoxys for the other Gen 8 sheets and the supplied D: sprites for the rest. Chose Ice Face Eiscue, Curly Tatsugiri and ordinary Stunfisk. The D: numbered 771 sheet depicts a different species.
- Schedule decisions for Sheet1 rows 36–67 — use the existing regional Corsola and Qwilfish, both striped Basculin and a scaled-up Crustle. Normalise spelling to Empoleon, Popplio, Drizzile, Clobbopus and Crabrawler. No spreadsheet edit.
- Claude follow-up — initial import identified MP3 data in Audio/Cries/025_Pikachu.ogg and 025_Pikachu_Female.ogg. Godot rejects those as Ogg Vorbis. Audio is outside Astra ownership. The first two harness matches completed with no gameplay problems.
- Parent sheets complete. 0mum and 0dad use Clerk_F and Gentleman5/Waiter2 with palettes and clothing matched to the battle portraits. All four rows use identical stand frames in columns 1 and 3. Reviewed the walk cycles at native size and 3×, then checked lossless decoding.
- Checked in Godot 4.6.1 after importing. ResourceLoader found all 138 new textures, all 1,088 fish frames are populated, both parent idle pairs match, and content_check reports 0 errors. Next FIRST deliveries are the Heroes and upstairs club.

- Gym Heroes ready for placement — six new lists plus existing Dragon Rage and Incinerator. See Inbox/decks_heroes.json. 192 games (24 each, 6 prizes, both seats CPU, shipped weights). 116 wins. No crashes, rules errors, card errors or unfinished games. Each has at least 21 clean games. Seven games had AI decision advisories. Skipped attack or missed KO seeds are 238008, 252006, 253006, 247008, 253011, 252008 and 246011. All are in existing gameplay code. Keep Sabrina’s deck key Night Shift even if a stronger variant wins the ongoing comparison.
- Reporting convention — winrate is a fraction, from the listed deck’s perspective. The headless probe subclasses the project Autotest_Runner outside the repo to apply the exact match_effects and capture attack usage, without editing game scripts. All new lists checked against the name cap, total, era and evolution lines. Hero benchmark opponents are Hay Maker Lite, Dragotoise, Fancy Footwork, Calm and Fury, Rapid Photosynthesis, Jungle Migraine, Dark Rainstorm, Do The Wave, Neuron Connection, Energy Recoupling, Conversion 4, Trapped then Bait and Switch, Big Fish Small Fish, Weedsprayer, Outstall the Wall, Tentacle Retreat, Lot Of Char, Confusing Petals, Jungle Migraine, Conversion 3, Dark Cuties, Make the Ground Shake, Guaranteed Infliction.
- Club status — 100 candidates covering the 30 entries in Match_Effects.KNOWN_TYPES. Only send the lists that complete the tests. No Stage 2 over two or Stage 1 over three from club additions. Outstanding test runs in temporary AstraCh2-5fc715f1 are club1, club234, sab. Run fresh matches for Two for Flinching with the final roster, and for club5 and club6.
