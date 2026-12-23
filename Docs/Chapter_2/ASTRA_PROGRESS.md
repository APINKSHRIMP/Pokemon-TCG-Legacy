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
