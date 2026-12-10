extends Node

# ============================================================
# MAP MANAGER - Autoload singleton
# ============================================================

var opponent_scene   = preload("res://Scenes/Objects/Opponent_Object_Scene.tscn")
var npc_scene        = preload("res://Scenes/Objects/NPC_Object_Scene.tscn")
var shopkeeper_scene = preload("res://Scenes/Objects/Shopkeeper_Object_Scene.tscn")

const CONSTANT_DATA_PATH := "res://NPC_and_Opponent_Data/All_NPC_Constant_Data.json"
const SHOP_CONFIG_PATH   := "res://NPC_and_Opponent_Data/Shop_Config/shops.json"

# TWEAKABLE — body-text size for the "big announcement" messagebox style (story notices such as
# Olly's deck hand-over, and since ISSUE #108 every "You received the X" gift/purchase notice). Normal dialogue is 28.
# This is a CEILING: set_body_text() shrinks past it if the text wouldn't otherwise fit the panel.
const LARGE_MESSAGE_FONT_SIZE := 40

var _shop_configs: Dictionary = {}
var _shop_configs_loaded: bool = false

var _player: CharacterBody2D
var _opponents_container: Node2D
var _ui_layer: CanvasLayer
var _map_scene_path: String
var _map_data: String

var _npc_constants: Dictionary = {}
var _opponent_constants: Dictionary = {}
var _constant_data_loaded: bool = false

var current_opponent: Node = null
var current_npc: Node = null
## The overworld Pokémon (skittish / static template) currently saying its name.
var current_pokemon: Node = null
## YOUR POKÉMON talking: {"name", "portrait"} for the name pill, kept for the follow-up lines
## after a menu choice (the node may already be gone - dismissed, gone home). See _pokemon_say().
var pokemon_speaker: Dictionary = {}
## ISSUE #514: the next box(es) are the PLAYER talking (their name + portrait on the pill) - the juice
## "delicious" line, the bed lines. Cleared when the box closes and on the next OK in a chain.
var player_speaking: bool = false
## The docked action list on the message box (MessageActionMenu), while one is up.
## (or the EvolutionChooser's cards: same nav / accept / cancel / close.)
var _action_menu: Control = null
## The rename keyboard is up: the box is hidden but still owns the presses.
var _renaming: bool = false

# ------------------------------------------------------------
# CUTSCENES (Scripts/Global_Scripts/Cutscene.gd)
# ------------------------------------------------------------
# cutscene_active is the master "the player is not driving" switch. It keeps the
# main menu shut (Base_Map_Scene._input) and, crucially, stops _hide_message()
# handing movement back at the end of every line -- a cutscene's dialogue is
# punctuated by messages closing, and the player must stay put through all of it.
var cutscene_active: bool = false

# Who is speaking during a cutscene, as {name, sprite, colour}. A cutscene's
# speaker has no node in the world to read those off, so the box is told directly.
# Empty at all other times, and _apply_actor_chips() then behaves exactly as before.
var cutscene_speaker: Dictionary = {}

# opponent_name -> Callable(opponent_node). Talking to a listed opponent calls it
# instead of opening their challenge box (the café breakfast cutscene). Registered
# by the map script after its own _ready(); initialise() clears it every map load.
var opponent_interact_overrides: Dictionary = {}
# npc_name -> Callable(npc_node), the same for NPCs (the Town Hall queue on morning 3,
# TownHallTrioCutscene.register). Cleared in initialise() too.
var npc_interact_overrides: Dictionary = {}

# True while the deck-validation popup is open. Blocks the regular
# opponent/NPC interact handlers so the player can't re-trigger a
# battle dialog by pressing space while the overlay is up.
var _validation_popup_active: bool = false
var _validation_popup_node: Control = null

var message_panel: DynamicMessageBox
var message_label: RichTextLabel
var yes_button: Button
var no_button: Button
var ok_button: Button

# Callback fired when the player presses Yes on a generic interactable
# confirm dialog (e.g. the bed). Empty Callable when none is active.
var _pending_confirm_yes: Callable = Callable()

# One-shot callback fired on the next OK press, before the default
# dismiss logic. Used by scene interactables to chain message sequences.
var _pending_ok_action: Callable = Callable()

# SPEECH EMOTES -- "[!]" / "[?]" at the very start or end of a line of dialogue. A
# leading tag pops over the speaker BEFORE the box shows the line; a trailing one is
# held here and pops AFTER the player clears it, before anything else happens. The box
# is never up while one plays, and presses are swallowed (wants_message_input).
var _after_emote: String = ""
var _after_emote_node: Node2D = null
var _emote_busy: bool = false

# ============================================================
# GIFT DISPLAY STATE
# ============================================================

# When non-empty, the next OK press triggers the gift card/coin reveal
# instead of dismissing the message panel. Keys: text, image_paths, kind.
var _pending_gift_display: Dictionary = {}

# When non-empty, the next OK press launches PackOpeningManager for gifted packs.
var _pending_pack_opening: Array = []
# The No half of show_cutscene_choice(); every other Yes/No has no No action.
var _pending_confirm_no: Callable = Callable()
const HARD_MODE_NO_REMATCH_TEXT := "No rematches on Hard Mode"
const MATCH_INTRO_SCENE := "res://Scenes/Main_Match_Gameplay_Scenes/Match_Start_Intro_Scene.tscn"

# ── Juice vendor state ─────────────────────────────────────────────
# When non-empty, the next OK press shows the "delicious..." result message and
# (if reward_coin is set) queues the gift display for the OK after that.
# Keys: {text, reward_coin}
var _pending_juice_result: Dictionary = {}
var _juice_celebrate_next := false   # ISSUE #516: the rare blue coin's reveal gets confetti + applause

# ISSUE #122 / ISSUE #129: the loose "Cash: $N" Label that used to float under the message
# box (and sit permanently in the marts) is gone. The player's cash is now a chip on the
# right-hand end of the message box's own chip row, shown only while talking to a vendor.
# See _apply_actor_chips() and _npc_is_vendor().

# Per-tier roll chances (%) and pity thresholds — the tier each cup falls into
# is determined by which coins the player has already won.
const JUICE_COST: int             = 50
const JUICE_COST_DISCOUNT: int    = 25                # after all 3 coins won
const JUICE_COIN_SILVER: String   = "Munchlax Silver"
const JUICE_COIN_GOLD: String     = "Munchlax Gold"
const JUICE_COIN_BLUE: String     = "Zz Munchlax Blue"
const JUICE_SILVER_CHANCE: int    = 40                # cups while silver is the active tier
const JUICE_SILVER_PITY: int      = 3
const JUICE_GOLD_CHANCE: int      = 30                # cups while gold is the active tier
const JUICE_GOLD_PITY: int        = 3
# ISSUE #516: the rare coin is 20% harder (25% -> 20% a cup) and the guarantee comes twice as late (5 -> 10 cups).
const JUICE_BLUE_CHANCE: int      = 20                # cups while blue is the active tier
const JUICE_BLUE_PITY: int        = 10
const JUICE_BROKE_MSG: String     = "Sorry, you don't have enough cash!"
const JUICE_NORMAL_MSG: String    = "Mmmmm, that juice was delicious."
const JUICE_COIN_MSG: String      = "Mmmmm, that juice was delicious...... Hey, there was a coin in the bottom of the cup!"

# ── Coin flipper state ─────────────────────────────────────────────
# The Gym Plaza coin flipper: $50 buys five coins flipped at once, and five
# heads wins the Gold Pokeball coin. One prize per save — once won, the NPC
# only ever repeats COINFLIP_DONE_MSG.
var _coinflip_dim: ColorRect = null       # full-screen dim behind the coin row
var _coinflip_container: Control = null   # holds the coin rects, sparkles and confetti
var _coinflip_rects: Array = []           # the five TextureRects, left to right
# True from the moment the coins start flipping until the result message is on
# screen. wants_message_input() reports it so keys and clicks are swallowed for
# the whole sequence rather than falling through to the map underneath.
var _coinflip_animating: bool = false
# From the first paid go until the player walks away: the coins stay up and the flipper's
# music plays across every retry. See _coinflip_end_session().
var _coinflip_session_active: bool = false

# Container holding the displayed card/coin TextureRects during gift reveal
var _gift_display_container: Control = null

# Full-screen dim overlay shown behind the gift display
var _gift_dim_overlay: ColorRect = null

# ISSUE #34: click-to-skip state for the gift reveal animation.
var _gift_reveal_active: bool = false            # true while the coin/card/costume reveal plays
var _gift_reveal_skip: bool = false              # set when the player clicks to skip
var _gift_reveal_tweens: Array = []              # running reveal tweens (killed on skip)
var _gift_reveal_finals: Array = []              # [{rect, texture, modulate}] final states to snap to

# ── Card / set name lookup caches (populated lazily) ─────────────
var _set_name_cache: Dictionary = {}
# Stores full card dicts (name, rarity, supertype, types, etc.) keyed by uid
var _card_data_cache: Dictionary = {}
var _loaded_card_sets: Dictionary = {}

# ISSUE #57: overworld actor position tracker. Every NPC/opponent's live position is captured when
# the map unloads (battle, sub-menu, door), keyed by "<source_json_path>::<actor_name>". On the next
# spawn from that same day file we restore the captured position instead of the data-file default, so
# actors don't visibly teleport back to their spawn when the map reloads. Keying on the source json
# path means a different time-of-day (a different day file) naturally falls back to fresh positions.
var _actor_positions: Dictionary = {}

# ISSUE #57 (retest): captured facing direction ("up"/"down"/"left"/"right") per actor, keyed the
# same way as _actor_positions. Restored on the next spawn so an NPC/opponent that turned to face the
# player before a battle/menu resumes facing that way instead of snapping back to its pattern default.
var _actor_facings: Dictionary = {}
# Patrol progress and wander anchor, captured alongside the position. Without this
# a restored actor resets to the start of its patrol leg and walks away from where
# it was left. Keyed the same way as _actor_positions.
var _actor_movement: Dictionary = {}
# Debug-only placement editor, built on demand by the F key. Never constructed in
# a release build -- see DebugMode.is_enabled().
var _placement_tool: PlacementTool = null
# Debug-only DEL menu (Debug_Menu.gd), same gate as the placement tool. Mr.Debug
# (npc_type "debug_menu") opens it too, and can switch debug mode on to do so.
var _debug_menu: DebugMenu = null
const MR_DEBUG_ASK := "Open the debug menu?"

## The running fishing sequence, or null. See start_fishing().
var _fishing: FishingMinigame = null

# Preloaded back textures used during the gift reveal animation
const _CARDBACK_PATH := "res://Image_Assets/Sleeves/1_Default_English.png"
const _COINBACK_PATH := "res://Image_Assets/Coins/Back Basic.png"
var _cardback_texture: Texture2D = null
var _coinback_texture: Texture2D = null

# Total animation durations (kept as constants so the OK button can be
# re-shown after the animation completes).
# Flip: 5 flips, each shrink+expand of equal duration.
# Total = 2 * (0.1 + 0.2 + 0.4 + 0.8 + 1.6) = 6.2s
const GIFT_FLIP_TOTAL_DURATION := 1.5
# Costume: 0.5s blacked out, then 1.0s fade in
const GIFT_COSTUME_TOTAL_DURATION := 1.5
# "card_fly" gifts (Olly's energy cards): each card flies up from below and fades in,
# left to right, CARD_FLY_STAGGER apart, settling with UIKit.fly_in's little fall-back.
# ISSUE #444: twice as fast (1.4 / 0.4 / 0.12 before).
# 2026-11-12 (user): twice as fast again (0.7 / 0.2 before).
const CARD_FLY_TIME := 0.35
const CARD_FLY_STAGGER := 0.1
const CARD_FLY_FROM_Y := 260.0
# Behind each flying card a trail of CARD_FLY_TRAIL copies follows it in, CARD_FLY_TRAIL_GAP
# apart, each doing the same up-and-settle and landing in a pile under the front card.
# CARD_FLY_TRAIL_STEP is how far each copy in the pile sits from the one above it (0 = hidden).
# 2026-11-12 (user): half as many cards fly in (20 before), twice as fast (0.06 before).
const CARD_FLY_TRAIL := 10
const CARD_FLY_TRAIL_GAP := 0.03
const CARD_FLY_TRAIL_STEP := Vector2(1.2, -0.6)
# ISSUE #444: each trail copy rises straight up, pops CARD_FLY_POP_PX above its pile spot
# (just peeking over the card in front) and drops back in -- a neat stack stepping right,
# no more random left/right loops.
const CARD_FLY_POP_PX := 8.0
# ISSUE #444: the energy stack rests lower than other card gifts (GIFT_DISPLAY_CENTER_Y_CARD).
const GIFT_DISPLAY_CENTER_Y_CARD_FLY := 540.0

# Set IDs that are promo sets — these use "<set_name> <card_name>"
# instead of the usual "<set_name> set <card_name>"
const PROMO_SET_IDS := ["basep", "np"]

# Card display dimensions — Pokémon card aspect ~0.717 (W:H).
# Single card target ~600px tall; multi-card sizes scale down progressively.
const GIFT_CARD_SIZES := {
	1: Vector2(430, 600),
	2: Vector2(380, 530),
	3: Vector2(320, 446),
	4: Vector2(280, 390),
	5: Vector2(260, 362),
	6: Vector2(250, 348),
}

const GIFT_COIN_SIZE := Vector2(250, 250)

# Costume display size — 50% larger than the standard size
const GIFT_COSTUME_SIZE := Vector2(432, 594)
## TWEAKABLE: the box a key item (rod, permit) is fitted into on its reveal. Item art is
## tiny pixel art (24 px rods), so it is drawn with nearest filtering at a whole multiple.
const GIFT_ITEM_SIZE := Vector2(288, 288)

const GIFT_ITEM_SEPARATION := 20.0

# Vertical centre point on screen for the displayed gift items
const GIFT_DISPLAY_CENTER_Y_CARD    := 460.0
const GIFT_DISPLAY_CENTER_Y_COIN    := 570.0
const GIFT_DISPLAY_CENTER_Y_COSTUME := 570.0
## A gifted pack or boxed deck (Olly's starter deck + starter pack) is centred in the space ABOVE
## the big message box, equal gaps above and below - see _gift_pack_center_y(). This is only the
## fallback for when there is no message box to measure.
const GIFT_DISPLAY_CENTER_Y_PACK    := 410.0

# ============================================================
# COIN FLIPPER — TWEAKABLES
# ============================================================

const COINFLIP_COST: int          = 50
const COINFLIP_COIN_COUNT: int    = 5
# The coin being flipped IS the prize, so the same art does both jobs.
const COINFLIP_PRIZE_COIN: String = "Zzz Pokeball Gold"
const COINFLIP_HEADS_PATH: String = "res://Image_Assets/Coins/" + COINFLIP_PRIZE_COIN + ".png"
# Progress key, not has_coin() — the All_Coins cheat hands out every coin in the
# folder, and that must not silently retire the game.
const COINFLIP_WON_FLAG: String   = "coinflip_prize_won"
# Pity, same idea as the juice bar's per-tier counters: paid goes are counted and
# the COINFLIP_PITY'th one is a guaranteed five heads. 1-in-32 per go otherwise,
# so ~46% of players would still be paying at go 20 without it.
const COINFLIP_ATTEMPTS_KEY: String = "coinflip_attempts"
const COINFLIP_PITY: int            = 20

const COINFLIP_BROKE_MSG: String  = "Sorry, you don't have enough cash!"
const COINFLIP_START_MSG: String  = "Flipping coins, good luck!"
const COINFLIP_WIN_MSG: String    = "Wow!! Congrats, you got all 5 heads!"
const COINFLIP_PRIZE_MSG: String  = "Here's your prize!"
const COINFLIP_DONE_MSG: String   = "Sorry, only one coin per person, you've already proven your luck!"
const COINFLIP_RETRY_ASK: String  = " Would you like to try again?"
# TWEAKABLE: the crossfades into the flipper's music and back to the map's.
const COINFLIP_MUSIC_FADE_OUT := 0.5
const COINFLIP_MUSIC_FADE_IN  := 0.5
# TWEAKABLE: the sea fading away as a match starts. The music itself stops dead there already.
const MATCH_START_AMBIENCE_FADE := 0.4
# Ocean_Ambience.GROUP. Spelled out: an autoload must not depend on a map class at compile time.
const MAP_AMBIENCE_GROUP := "map_ambience"

# ------------------------------------------------------------
# TOWN HALL REGISTRATION (npc_type "registrar")
# ------------------------------------------------------------
# The Town Hall Receptionist charges a one-off $50 to register with the TCG Championships.
# Registering grants the TCG Tracker App -- the phone map (WorldMap). Owning the bag item
# TRACKER_ITEM is the ONE record that the player has registered: M / pad Back does nothing
# without it (_can_open_world_map). Her lines live here rather than in TownHall.json's
# `says` because they are a multi-box conversation with a Yes/No at the end; the json's
# meet/repeat strings are the originals these were split from.
const TRACKER_ITEM: String     = "Map"          # Image_Assets/Assorted_Extras/Map.png, the bag's art
const TRACKER_LABEL: String    = "TCG Tracker Map"
## TWEAKABLE: the one-off registration fee.
const REGISTRATION_FEE: int    = 50
## The opponent whose first battle day is the start of the Card Elder Challenge.
const CARD_ELDER_NAME: String  = "Card Elder Hamish"
const CARD_ELDER_MAP: String   = "TownHall"
## Used only if the schedule scan below finds no battle day at all.
## 2026-11-12: the challenge moved back 2 days (TownHall.json, every Elder day +2).
const CARD_ELDER_FALLBACK_START: int = 6
## 2026-11-12 (user): registration opens on the morning of day 3 (Olly's "the day after
## tomorrow"). Before that the receptionist is closed: REGISTRAR_CLOSED, then the line for
## how long is left. She is not marked as met, so day 3 still gets her full greeting.
const REGISTRATION_OPEN_DAY: int = 3
const REGISTRAR_CLOSED := "Ho ho ho slow down there eager beaver, we're closed today so if you're looking for something you'll have to come back!"
const REGISTRAR_CLOSED_TOMORROW := "You look like you're here to register in the Pokemon TCG championships? Well registration for that doesn't open until tomorrow anyway so come back first thing in the morning."
const REGISTRAR_CLOSED_LATER := "You look like you're here to register in the Pokemon TCG championships? Well registration for that doesn't open until the day after tomorrow anyway so come back then."

## First meeting: these boxes in order, the last one a Yes/No.
const REGISTRAR_MEET := [
	"Good [TIME]! I think I know what you're here for, I've been so busy running non stop registrations and you look like you know how to play!",
	"That is what you're here for right? It's only a one off registration fee of $50 and all proceeds go right back into making the town better!",
	"By registering you will also gain access to the TCG Tracker App, making it easier for you to find like minded opponents to play against.",
	"Be warned though, without registering you won't be able to enter the Gym Hero Challenge! To be granted access you'll also need to defeat all 3 of our Card Elders and earn the Medal of Elders.",
]
## Day ELDER_CHALLENGE_LAST_DAY + 1 on, all three Elders beaten: the challenge is over (the
## Elders leave the hall -- TownHall.json) and she says so instead of REGISTRAR_DONE.
const ELDER_CHALLENGE_LAST_DAY := 12   # 2026-11-12: was 10, the challenge moved back 2 days
const REGISTRAR_ELDERS_ENDED := [
	"The Card Elder Challenge has now ended! If you missed out then you'll have to wait for the next round.",
	"Sadly anyone who didn't win in time won't be able to take part in the Gym Hero Challenge. Not you though, congratulations on earning the Medal of Elders!",
]
const REGISTRAR_ASK    := "Are you looking to officially register with the Pokemon TCG Championships?"
## Met before, not registered yet: a single Yes/No.
const REGISTRAR_REPEAT := "Are you here to register with the Pokemon TCG Championships? Registration is a one off payment of $50."
const REGISTRAR_THANKS := "Thank you so much, your registration is complete and you are now officially registered into the system."
const REGISTRAR_ELDER_DAYS     := "The Card Elder Challenge doesn't start for another %d days."
const REGISTRAR_ELDER_TOMORROW := "The Card Elder Challenge doesn't start until tomorrow."
const REGISTRAR_ELDER_UNDERWAY := "The Card Elder Challenge is already underway, simply speak with any of the Card Elders to begin the challenge!"
const REGISTRAR_LEAGUE := "Now you're officially registered, every official league match will reward you with League Points that you can redeem at participating shops."
const REGISTRAR_LOGIN  := "You'll be automatically logged into your TCG Tracker App, just open the app up with [M]/[Back] and you'll be able to see all the other registrants around your area. Do come back if you need anything else!"
const REGISTRAR_RECEIVED := "You received the TCG Tracker App"
## Already registered: these boxes, no question.
const REGISTRAR_DONE := [
	"Press [M]/[Back] to open the TCG Tracker App wherever you are to look for other players in the area. Each player can be seen with a different coloured dot.",
	"A dark red dot is someone you've not met at all, a lighter red dot shows someone you haven't beaten yet and a pale red dot shows someone you have already beaten.",
]
const REGISTRAR_BROKE_MSG := "Sorry, you don't have enough cash!"

# TCG CLUB MEMBERSHIP -- the receptionist's second sale, offered once the Gym Challenge is
# complete (GameState.GYM_CHALLENGE_COMPLETE_FLAG) to a player who already holds the
# tracker. Paying raises GameState.TOWN_HALL_CLUB_FLAG; Town_Hall.gd opens the stairs.
## TWEAKABLE: the one-off club fee.
const CLUB_FEE: int = 50
## Not a member yet: these boxes in order, the last one a Yes/No.
const CLUB_PITCH := [
	"Welcome back, the TCG proved so popular for the harbour we've turned one of our upstairs rooms into a dedicated TCG club!",
	"For permanent access it's a registration fee of $50... again all proceeds go straight back into maintaining the town hall for the public.",
]
const CLUB_ASK := "Would you like to register? It's a one time fee giving you permanent access to the club upstairs?"
const CLUB_THANKS := "Thanks for registering! Make your way up whenever you want."
## Already a member.
const CLUB_MEMBER_REPEAT := "Thanks again for registering! The club is upstairs, make your way up whenever you want."

# GYM CHALLENGE ENTRY (npc_type "gym_registrar", Gym Receptionist 1) -- the fee is only
# taken from a player holding the Medal of Elders (all three Card Elders beaten). Paying
# raises GameState.GYM_CHALLENGE_ENTRY_FLAG; Gym_Challenge_Reception.gd opens the hall door.
## TWEAKABLE: the entry fee.
const GYM_ENTRY_FEE: int = 100
const GYM_ENTRY_NO_MEDAL := [
	"Welcome! Are you here to enter the Gym Hero Challenge? Before I can take your entrance fee I'll need to see your Medal of Elders.",
	"Only trainers who have defeated all 3 Card Elders at the Celeste Harbour Town Hall may enter. Come back once you've earned it!",
]
const GYM_ENTRY_PITCH := [
	"Welcome! Are you here to enter the Gym Hero Challenge? May I see your Medal of Elders please?",
	"Wonderful, that's all in order! The entrance fee is $100, paid in full up front. Winning will grant you a large cash prize, free travel on any Bakushin transport service and a unique coin!",
]
const GYM_ENTRY_ASK := "Would you like to enter the Gym Hero Challenge for $100?"
const GYM_ENTRY_THANKS := "Thank you, you're all registered! Security will let you through to the hall whenever you're ready. Good luck!!"
const GYM_ENTRY_DONE := "You're registered for the Gym Hero Challenge. You only pay once, so come and go through to the hall as often as you like. Good luck!!"

# TWEAKABLE — the coin row's geometry. It is boxed in on both sides: at the top of
# its arc a coin must still be on screen (ROW_CENTER_Y - ARC_HEIGHT - COIN_SIZE.y/2
# >= 0, currently 90px to spare) and at rest it must sit clear of the message box's
# chip row, which starts around y=790 (currently 140px to spare). Raising ARC_HEIGHT
# means shrinking COIN_SIZE, or the coins clip off the top of the screen.
const COINFLIP_COIN_SIZE    := Vector2(160, 160)
const COINFLIP_SEPARATION   := 45.0
const COINFLIP_ROW_CENTER_Y := 570.0   # same height the gift reveal shows a coin at
const COINFLIP_ARC_HEIGHT   := 400.0   # identical to the in-match flip
const COINFLIP_DIM_ALPHA    := 0.6     # same dim as the main menu overlay

# TWEAKABLE — flight time of ONE coin, and the gap between coins launching.
# DURATION and SPINS are the in-match flip exactly (12 rotations over 0.96s, i.e.
# 0.04s per half-turn), so a coin here behaves like a coin in a battle.
# FLIP_DURATION must stay LONGER than (COIN_COUNT - 1) * STAGGER = 0.8s, or the
# first coin lands before the last one is even airborne — having all five in the
# air together is the point of the staggered launch. 0.96 vs 0.8 is not much
# headroom, so raising STAGGER means raising FLIP_DURATION with it.
const COINFLIP_FLIP_DURATION := 0.96
const COINFLIP_STAGGER       := 0.2
const COINFLIP_SPINS         := 12
const COINFLIP_HOLD          := 1.0    # all five heads held before the celebration
const COINFLIP_HOLD_LOSS     := 0.4    # a loss gets to the point faster
const COINFLIP_FADE          := 0.5    # fade back to the overworld

# TWEAKABLE — the two confetti cannons fired on a five-head win. One explosive
# burst per side, angled inward and up; gravity does the rest and drags them off
# the bottom of the screen.
const COINFLIP_CONFETTI_AMOUNT: int  = 140     # pixels per cannon
const COINFLIP_CONFETTI_LAUNCH       := 1.5    # rise time before the win message
const COINFLIP_CONFETTI_LIFETIME     := 4.0    # long enough to clear the screen
const COINFLIP_CONFETTI_GRAVITY      := 500.0
# Tuned against GRAVITY so the slowest pixel peaks around 1.0s and the fastest
# around 1.5s, and the spray straddles the middle of the screen rather than
# stopping short of it or blasting straight out the far side.
const COINFLIP_CONFETTI_SPEED_MIN    := 800.0
const COINFLIP_CONFETTI_SPEED_MAX    := 1250.0
const COINFLIP_CONFETTI_SPREAD       := 30.0   # degrees either side of the aim
# Aim, before normalising: mostly across the screen with a strong upward lift, so
# the burst arcs over the coin row rather than skimming under it.
const COINFLIP_CONFETTI_AIM_Y        := -0.75
const COINFLIP_CONFETTI_MUZZLE_Y     := 0.72   # fraction of screen height
const COINFLIP_CONFETTI_PIXEL_MIN    := 5.0
const COINFLIP_CONFETTI_PIXEL_MAX    := 11.0
# Each pixel keeps ONE of these for its whole life — see _confetti_colour_ramp().
const COINFLIP_CONFETTI_COLOURS := [
	Color(1.00, 0.25, 0.25),
	Color(1.00, 0.60, 0.10),
	Color(1.00, 0.90, 0.20),
	Color(0.30, 0.85, 0.35),
	Color(0.25, 0.60, 1.00),
	Color(0.70, 0.35, 1.00),
	Color(1.00, 0.45, 0.80),
	Color(1.00, 1.00, 1.00),
]
# Gold, matching the prize coin — the same value get_coin_sparkle_colour() uses.
const COINFLIP_SPARKLE_COLOUR := Color(1.0, 0.85, 0.2)

# ============================================================
# INITIALISE
# ============================================================

func initialise(
	player: CharacterBody2D,
	opponents_container: Node2D,
	ui_layer: CanvasLayer,
	map_data: String,
	placements: Array,
	map_scene_path: String,
	npc_placements: Array = []
):
	_player = player
	_opponents_container = opponents_container
	_ui_layer = ui_layer
	var previous_scene_path := _map_scene_path   # (the house: from outside = a fresh layout)
	_map_scene_path = map_scene_path
	_map_data = map_data

	# A fresh map load owns no cutscene. Anything that wants control back (a
	# cutscene resuming after a forced battle) re-takes it from the map's _ready(),
	# which runs after this — so a cutscene interrupted by a quit or a door can
	# never leave the player permanently frozen.
	cutscene_active = false
	cutscene_speaker = {}
	opponent_interact_overrides = {}
	npc_interact_overrides = {}
	# The old scene's fishing sequence died with it.
	_fishing = null
	# A fresh map is never paused: the flag belongs to a menu overlay over the OLD
	# map, and a scene change out of that menu never runs _close_menu_overlay().
	overworld_paused = false
	# Back on a map: a menu / shop screenshot from before belongs to the old visit.
	MenuBackdrop.clear()

	_build_message_box()
	if not GameState.returning_from_battle:
		GameState.last_battled_opponent_entry = {}
	# The evaluator lets rule selection see progress, so a character can have one
	# rule for "not beaten yet" and another for "already beaten" covering the same
	# day and time -- the Pikachu Fans move across the forest once you beat them.
	var cast: Dictionary = CharacterSchedule.cast_for(
		map_data, GameState.get_date(), GameState.get_time(), evaluate_condition)
	# A map can rework its cast before anything spawns (the Town Hall puts Card Elders in
	# matches with challengers and keeps spectators off the player): adjust_cast(cast) on
	# the map root, handed back changed.
	var cast_owner: Node = player.get_parent()
	if cast_owner != null and cast_owner.has_method("adjust_cast"):
		cast = cast_owner.adjust_cast(cast)
	_load_and_spawn_opponents(cast.get("opponents", []))
	_load_and_spawn_npcs(cast.get("npcs", []))

	# Overworld Pokémon. Attached here rather than in BaseMapScene._ready() because
	# not every map load goes through that (Celeste Harbour's taxi intro calls
	# initialise() itself). Every map with a character file gets a spawner even with
	# no spawn file yet, so the placement tool can create the first spawn point there.
	# Parented to the map root (the player's parent), never the NPC container.
	var map_root: Node = _player.get_parent()
	if map_data != "" and map_root != null \
			and map_root.get_node_or_null("OVERWORLD_POKEMON") == null:
		OverworldPokemonSpawner.attach(map_root, map_data, _player)
	# EVOLUTION ITEMS lying on this map that have not been picked up (Evo_Item_Pickups.json).
	if map_data != "" and map_root != null:
		EvoItemPickup.spawn_for_map(map_root, map_data)
	# FOLLOWING POKÉMON: the befriended Pokémon walks behind the player on every map.
	if map_root != null and GameState.get_follower() != "":
		PokemonFollower.spawn_for(map_root, _player)
	# POKÉMON AT HOME: the ones living in the house that aren't following you -- wandering
	# downstairs by day, asleep on their beds upstairs at night, always in a water tank.
	if map_root != null and PokemonHome.in_house(_map_scene_path):
		# Walked in with you: your follower knows the way home from now on.
		PokemonHome.note_in_house(GameState.get_follower())
		# In from outside (or a save loaded here, or a new day): everyone gets a random floor
		# and spot; up / down the stairs keeps where they were.
		PokemonHome.note_house_entry(previous_scene_path)
		PokemonHome.refresh_house(map_root)

	_player.interact_pressed.connect(_on_player_interact)
	_player.npc_interact_pressed.connect(_on_player_npc_interact)
	_player.pokemon_interact_pressed.connect(_on_player_pokemon_interact)

	if GameState.returning_from_battle:
		_face_battled_opponent()   # ISSUE #378
		# OLD (ISSUE #381): Bedtime only, a quick fade to black and back with the opponent gone.
		# The clock reached Bedtime: the opponent says it's late and leaves on the next click.
		if not GameState.test_match_mode:
			_dismiss_late_opponent()   # runs on; not awaited
		_handle_battle_return()


## When a match takes the clock to Bedtime and the opponent just fought is not in that slot
## (respawned only because they were just fought, so flagged "leaving_late"), they speak once -- in
## their own colours and name pill -- and are gone on the click that closes it. Any other slot change
## says nothing: the line only exists to explain them vanishing. What happens depends on the map:
##   Outdoors: their line (random "it's late" + "I have to go", or SERIES_GOODBYES), then a fade.
##   The Gym Challenge Hall: the same, but the player is walked out to the Reception with them.
##   Other interiors: nobody leaves (CharacterSchedule.BEDTIME_KEEPS_NIGHT_CAST), so only a
##   SERIES_GOODBYES line (the Card Elders) is said, and they stay where they are.
## Waits for the return-from-match overlay to clear first. TWEAKABLE: the delay and both line lists.
const LATE_DISMISS_DELAY := 0.3
const LATE_LINES_A := [
	"Is that really the time!", "Oh no I didn't see the time!", "Wow, it's late!",
	"We've played so late...", "I can't believe how late it is!",
	"Oops, didn't mean to stay out this late...", "I really lost track of time...",
]
const LATE_LINES_B := [
	"I've got places to be!", "I gotta head home!", "I really have to go!",
	"I should have been back ages ago.", "Gotta go!", "I need to head off.",
	"Sorry, gotta go!", "I best be going.",
]

## TWEAKABLE: what each Card Elder and Gym Hero says when a best of 3 takes the clock to Bedtime,
## in place of the random lines above.
##   win    they lost.
##   loss   they won.
##   last   Elders only: they lost and this was the third Elder beaten.
const SERIES_GOODBYES := {
	"Card Elder Hamish": {
		"win": "Congratulations on your win! Goodness, look how late it is. I know you have what it takes to finish the challenge tomorrow.",
		"last": "Hoh Hoh, that's all three of us beaten, and it's taken half the night! Get some rest, you've more than earned it.",
		"loss": "Hoh Hoh, what a battle, but look how late it is! Get some rest and come back for another go tomorrow.",
	},
	"Card Elder Rayne": {
		"win": "Well done, your battle was incredible and it's taken us all night. Good luck, I know you'll finish the challenge tomorrow!",
		"last": "You've weathered all three of us, and it's taken us all night! Off you go and rest, the Gym Hero Challenge can wait for morning.",
		"loss": "The rain will always stop, and tonight it's stopped very late indeed! Get some sleep and try again tomorrow.",
	},
	"Card Elder Waverly": {
		"win": "Well well, it's been a jolly good battle, but look at the hour! Sleep well. I've no doubt you'll finish the challenge tomorrow.",
		"last": "Well well, that's all three of us, and at this hour too! Sleep well, you'll need it for the Gym Hero Challenge.",
		"loss": "Well well, a jolly good battle, but it's far too late for another! Sleep on it and come back tomorrow.",
	},
	"Gym Challenge Brock": {
		"win": "You cracked my defence, but look how late it is! Get a good night's rest before you take on Misty.",
		"loss": "My defence held, but that went on far too long. Go and get some rest, and come back harder tomorrow.",
	},
	"Gym Challenge Misty": {
		"win": "Hey, we're the last ones here! That was such a good match. Good luck with Lt. Surge tomorrow!",
		"loss": "Yay, I won, but we're the last ones here! Go dry off and get some sleep, then come back for another splash tomorrow.",
	},
	"Gym Challenge Lt. Surge": {
		"win": "Lights out, soldier! That's enough for one night. Get some shut-eye before you take on Erika.",
		"loss": "Ha! I'd zap you again, kid, but it's past lights out. Get some shut-eye and report back tomorrow!",
	},
	"Gym Challenge Erika": {
		"win": "It was lovely battling you, but look at how late it is! Rest well tonight, and I wish you good fortune against Koga.",
		"loss": "Oh my, even my flowers have closed for the night. Do rest well, and please come back to see me tomorrow.",
	},
	"Gym Challenge Koga": {
		"win": "Fwahaha! Night has fallen, and even a ninja must rest. Sleep well, for Sabrina will see you when you return.",
		"loss": "Fwahaha! Night has long since fallen, and my poison has done its work. Rest now, and return tomorrow if you dare.",
	},
	"Gym Challenge Sabrina": {
		"win": "...I saw how late this would run, but not how it would end. Rest tonight. Blaine will give you everything he has when you return.",
		"loss": "...As I foresaw, it is very late, and you will return tomorrow. Go and rest your mind until then.",
	},
	"Gym Challenge Blaine": {
		"win": "Hah! We've burned the midnight oil! Rest up tonight, because Giovanni is all that's left and you'll need that fire.",
		"loss": "Hah! We've burned the midnight oil and you're all ashes! Go and cool off, then come back for more tomorrow.",
	},
	"Gym Challenge Giovanni": {
		"win": "...It is far later than I intended, and you are the champion now. Leave me. You have earned your rest.",
		"loss": "It is late, and you are not yet ready. Rest, if you can. I will be waiting tomorrow.",
	},
}

## When the Gym Challenge Hall empties at Bedtime the player is taken out with the Gym Hero.
const GYM_HALL_MAP := "Gym_Challenge_Hall"
const GYM_RECEPTION_SCENE := "res://Scenes/Map_Scenes/Gym_Challenge_Reception.tscn"
const GYM_HALL_EXIT_SPAWN := Vector2(220, 72)   # TWEAKABLE: just below Gym Security 1 (220, 40)
const GYM_HALL_EXIT_FADE := 0.5                 # TWEAKABLE: the fade out, same as a door

## True when the match just played started before Bedtime and ended in it.
func _clock_moved_to_bedtime() -> bool:
	var started_in: String = str(GameState.last_battled_opponent_entry.get("time_at_start", ""))
	return GameState.get_time() == "Bedtime" and started_in != "" and started_in != "Bedtime"


## This opponent's own SERIES_GOODBYES line after a best of 3, or "" when there isn't one. The
## upstairs club Elders play single matches, so they have none.
func _series_goodbye_line(opp: Node) -> String:
	if str(GameState.last_battled_opponent_entry.get("match_format", "")) != "best_of_3":
		return ""
	var lines: Dictionary = SERIES_GOODBYES.get(opp.opponent_name, {})
	var key := "loss"
	if GameState.last_match_won:
		key = "win"
		if opp.opponent_name in GameState.CARD_ELDERS \
				and GameState.card_elders_beaten() == GameState.CARD_ELDERS.size():
			key = "last"
	return str(lines.get(key, ""))


## Under black, out of the empty Hall and into the Reception below the guard, facing him.
func _leave_gym_hall() -> void:
	GameState.returning_from_battle = false
	GameState.save_player_direction("up")
	GameState.spawn_position = GYM_HALL_EXIT_SPAWN
	GameState.use_spawn_position = true
	GameState.entering_from = GYM_HALL_MAP
	var tween := get_tree().current_scene.create_tween()
	tween.tween_property(get_tree().current_scene, "modulate", Color.BLACK, GYM_HALL_EXIT_FADE)
	tween.tween_callback(func():
		cutscene_active = false
		SceneCache.change_scene(GYM_RECEPTION_SCENE)
	)


func _dismiss_late_opponent() -> void:
	if not _clock_moved_to_bedtime():
		return
	var opp: Node = null
	var fought: String = str(GameState.last_battled_opponent_entry.get("name", ""))
	for child in _opponents_container.get_children():
		if child.is_in_group("opponents") and child.opponent_name == fought:
			opp = child
			break
	if opp == null:
		return
	var map_root: Node = _player.get_parent()
	var outdoors: bool = map_root.has_method("uses_time_of_day") and map_root.uses_time_of_day()
	var in_gym_hall: bool = _map_data == GYM_HALL_MAP
	var leaves: bool = opp.has_meta("leaving_late") and (outdoors or in_gym_hall)
	var line := _series_goodbye_line(opp)
	if line == "":
		if not leaves:
			return
		line = str(LATE_LINES_A.pick_random()) + " " + str(LATE_LINES_B.pick_random())
	cutscene_active = true
	if _player != null and is_instance_valid(_player):
		_player.lock_movement()
	while MatchTransition.is_returning():
		await get_tree().process_frame
	await get_tree().create_timer(LATE_DISMISS_DELAY).timeout
	# Anything already on screen (an after-battle line) is read first.
	while message_panel != null and is_instance_valid(message_panel) and message_panel.visible:
		await get_tree().process_frame
	if not is_instance_valid(opp):
		cutscene_active = false
		return
	current_opponent = opp
	await _show_message_with_ok(line)
	while message_panel != null and is_instance_valid(message_panel) and message_panel.visible:
		await get_tree().process_frame
	if not leaves:
		cutscene_active = false
		if _player != null and is_instance_valid(_player):
			_player.unlock_movement()
			_player.can_move = true
		return
	if _player != null and is_instance_valid(_player):
		_player.lock_movement()   # closing the box hands movement back
	if in_gym_hall:
		_leave_gym_hall()
		return
	# They leave under a quick fade to black and back (the same beat Bedtime used).
	var layer := CanvasLayer.new()
	layer.layer = 90
	var sheet := ColorRect.new()
	sheet.color = Color(0, 0, 0, 0)
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(sheet)
	get_tree().current_scene.add_child(layer)
	var tw := sheet.create_tween()
	tw.tween_property(sheet, "color:a", 1.0, BEDTIME_DISMISS_FADE)
	await tw.finished
	if is_instance_valid(opp):
		opp.queue_free()
	await get_tree().create_timer(BEDTIME_DISMISS_HOLD).timeout
	if is_instance_valid(sheet):
		var tw2 := sheet.create_tween()
		tw2.tween_property(sheet, "color:a", 0.0, BEDTIME_DISMISS_FADE)
		await tw2.finished
	if is_instance_valid(layer):
		layer.queue_free()
	cutscene_active = false
	if _player != null and is_instance_valid(_player):
		_player.unlock_movement()
		_player.can_move = true


## ISSUE #381: the quick fade to black and back an opponent leaves under. TWEAKABLE.
const BEDTIME_DISMISS_FADE := 0.35   # each way
const BEDTIME_DISMISS_HOLD := 0.25   # fully black


## ISSUE #378: back from a battle, the opponent just fought is still looking at the player (and the
## player at them), whichever way its node was respawned -- the re-made "last battled" node and any
## pattern default both came back facing down.
func _face_battled_opponent() -> void:
	if _opponents_container == null or _player == null or not is_instance_valid(_player):
		return
	for child in _opponents_container.get_children():
		if not child.is_in_group("opponents") or child.opponent_name != GameState.current_opponent_name:
			continue
		if "lock_facing" in child and child.lock_facing:
			return
		var diff: Vector2 = _player.global_position - child.global_position
		var d: String = (("right" if diff.x > 0 else "left") if absf(diff.x) > absf(diff.y)
			else ("down" if diff.y > 0 else "up"))
		if child.animated_sprite.sprite_frames != null and child.animated_sprite.sprite_frames.has_animation("idle_" + d):
			child.current_facing = d
			child.animated_sprite.play("idle_" + d)
		return

# ============================================================
# CONSTANT DATA
# ============================================================

func _load_constant_data() -> void:
	if _constant_data_loaded:
		return
	_constant_data_loaded = true
	var file = FileAccess.open(CONSTANT_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("MapManager: Cannot open constant data: " + CONSTANT_DATA_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if data is Dictionary:
		_npc_constants = data.get("npcs", {})
		_opponent_constants = data.get("opponents", {})

func _get_shop_config(shop_id: String) -> Dictionary:
	if not _shop_configs_loaded:
		_shop_configs_loaded = true
		var file = FileAccess.open(SHOP_CONFIG_PATH, FileAccess.READ)
		if file != null:
			var parsed = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary:
				_shop_configs = parsed
	return _shop_configs.get(shop_id, {})

# ============================================================
# CARD BUYER (Gym Plaza)
# ============================================================
# The bulk-sell screen, opened by answering Yes to the Card Buyer's pitch. He is an NPC
# rather than a world-object shop, so he does not go through shops.json — but the return
# trip is the same "menu_return" deal the coin and holo shops use: remember the map, the
# spot and the facing, and the screen's cancel button walks straight back to them.
# The map path is taken from _map_scene_path rather than hard-coded, so moving him to
# another map later needs no change here.

const BULK_SELL_SCENE: String = "res://Scenes/Main_Menu_Scenes/Bulk_Sell_Shop.tscn"
const PACK_PURCHASE_SCENE: String = "res://Scenes/Main_Menu_Scenes/Pack_Purchase.tscn"
const WEIGHTED_SHOP_ID: String = "weighted_mart"
const COSMETIC_SHOP_SCENE: String = "res://Scenes/Main_Menu_Scenes/Cosmetic_Shop.tscn"

## Every shop / service screen opens with the match zoom: the map is screenshotted, zoomed in on
## the player and blurred, and the screen is swapped in under that picture (its own ground is the
## same picture - MenuBackdrop). Its Cancel un-zooms back (MenuTransition.return_to_scene).
func _zoom_to_menu_scene(path: String) -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("lock_movement"):
		_player.lock_movement()   # held keys must not walk the player during the zoom
	MenuTransition.zoom_into_scene(_player, path)

func _open_bulk_sell_shop() -> void:
	_hide_message()
	GameState.save_menu_return_state(
		_map_scene_path,
		_player.position,
		_player.get_current_direction()
	)
	_zoom_to_menu_scene(BULK_SELL_SCENE)


# THEME DECK BATTLE (Theme Deck Man, Town Hall upstairs): the picker screen remembers the map
# spot like the card buyer's screen; its matches come back to the picker (GameState
# THEME_BATTLE_SCENE) and its Cancel walks back here.
func _open_theme_deck_battle() -> void:
	_hide_message()
	GameState.save_menu_return_state(
		_map_scene_path,
		_player.position,
		_player.get_current_direction()
	)
	_zoom_to_menu_scene(GameState.THEME_BATTLE_SCENE)


# The Weighed Pack Seller reuses the ordinary pack shop screen; the shop id is what puts it into
# weighted mode (discounted prices, no rare slot) — see Pack_Purchase_Script.WEIGHTED_SHOP_ID.
func _open_weighted_pack_shop() -> void:
	_hide_message()
	GameState.current_shop_id = WEIGHTED_SHOP_ID
	GameState.save_menu_return_state(
		_map_scene_path,
		_player.position,
		_player.get_current_direction()
	)
	_zoom_to_menu_scene(PACK_PURCHASE_SCENE)


# A cosmetic seller's whole offer is his own screen. His shop_id picks the stock block in
# cosmetic_shop_inventory.json, and that block's "kind" decides whether he deals in sleeves
# or costumes — so another seller of either sort runs this same screen with different
# wares: no code here changes, only the JSON and the NPC's shop_id.
func _open_cosmetic_shop(npc: Node) -> void:
	_hide_message()
	GameState.current_shop_id = npc.shop_id
	GameState.save_menu_return_state(
		_map_scene_path,
		_player.position,
		_player.get_current_direction()
	)
	_zoom_to_menu_scene(COSMETIC_SHOP_SCENE)

# ============================================================
# OPPONENT SPAWNING
# ============================================================

# ISSUE #57: assign a freshly-spawned actor its position — the captured live position from a previous
# visit to this same day file if one exists, otherwise the data-file default — and tag it with the
# key so capture_actor_positions() can find it again when the map unloads.
func _actor_key(actor_name: String) -> String:
	# Scoped to map + day + time-of-day: an actor resumes where it stood when you
	# come back from a battle or a sub-menu, but a new day rebuilds the world from
	# its authored positions rather than resurrecting yesterday's wandering.
	return "%s|%d|%s|%s" % [_map_data, GameState.get_date(), GameState.get_time(), actor_name]


func _assign_actor_position(actor: Node2D, actor_name: String, default_pos: Vector2) -> void:
	# Placement tool preview: authored positions, and no pos_key -- these actors belong to
	# a day / time that is not the real one, so they must never be snapshotted into it.
	if _debug_authored_spawn:
		actor.position = default_pos
		return
	var key := _actor_key(actor_name)
	actor.position = _actor_positions.get(key, default_pos)
	actor.set_meta("pos_key", key)
	# ISSUE #474 / #483: the snapshot is keyed by the time slot, and a match can move the clock on
	# (the outro advances it). Coming back from a battle every actor still on the map then found no
	# snapshot under the NEW slot and snapped back to its authored spawn. Fall back to the snapshot
	# taken under the slot the battle started in.
	var snap_key := key
	if not _actor_positions.has(key) and GameState.returning_from_battle:
		var lbe: Dictionary = GameState.last_battled_opponent_entry
		var t0 := str(lbe.get("time_at_start", ""))
		if t0 != "":
			var k0 := "%s|%d|%s|%s" % [_map_data, int(lbe.get("date_at_start", GameState.get_date())), t0, actor_name]
			if _actor_positions.has(k0):
				snap_key = k0
				actor.position = _actor_positions[k0]
	# ISSUE #474: the opponent just fought stands exactly where the player spoke to them.
	var battled: bool = GameState.returning_from_battle and not GameState.test_match_mode 		and actor_name != "" and actor_name == GameState.current_opponent_name
	if battled:
		var lbe2: Dictionary = GameState.last_battled_opponent_entry
		if lbe2.get("position") is Vector2:
			actor.position = lbe2["position"]
		actor.set_meta("battle_hold", true)
	# ISSUE #57 (retest): stash the captured facing as a meta the actor applies at the END of its own
	# _ready() (after _init_movement sets a pattern default), so the restored direction wins.
	if _actor_facings.has(snap_key):
		actor.set_meta("restore_facing", _actor_facings[snap_key])
	# Restoring the position alone was not enough: a patrolling actor came back
	# believing it stood at the start of its leg and walked the full distance again
	# from wherever it had stopped, creeping across the map after every battle.
	if _actor_movement.has(snap_key):
		actor.set_meta("restore_movement", _actor_movement[snap_key])
	# Coming out of a battle the actor should still be looking at the player, even
	# when its pattern normally pins a direction.
	if GameState.returning_from_battle:
		actor.set_meta("face_player_on_spawn", true)

# ISSUE #57: snapshot every tagged actor's current position. Called from BaseMapScene._exit_tree(),
# which fires for every overworld unload (battle start, sub-menu, door transition).
func capture_actor_positions() -> void:
	if _opponents_container == null or not is_instance_valid(_opponents_container):
		return
	for child in _opponents_container.get_children():
		if child.has_meta("pos_key"):
			_actor_positions[child.get_meta("pos_key")] = child.position
			# ISSUE #57 (retest): capture the facing at the same instant as the position so the actor
			# resumes exactly as it was at the moment the map unloaded (e.g. still facing the player).
			if "current_facing" in child:
				_actor_facings[child.get_meta("pos_key")] = child.current_facing
			# Capture how far through its patrol leg / which way it was heading too,
			# otherwise the restored position is undone by a reset movement state.
			if child.has_method("capture_movement_state"):
				_actor_movement[child.get_meta("pos_key")] = child.capture_movement_state()

# ============================================================
# OVERWORLD PAUSE -- the main menu overlay
# ============================================================
## True while the main menu is open over a still-loaded map. The menu overlay leaves the
## map in the tree, so without this everything under it carried on: NPCs kept walking
## their patrols, Pokemon kept moving and crying, and the sea kept washing. Pausing these
## branches rather than the whole SceneTree keeps the menu itself (and its tweens) alive.
##
## Set by BaseMapScene when the overlay opens and closes, and cleared by initialise() in
## case the menu led to a scene change instead.
var overworld_paused: bool = false

## Freezes/unfreezes every overworld branch: NPCs and opponents, overworld Pokemon (which
## stops their cries with them, since the cry timer lives in their _process) and a running
## fishing cast. SoundManagerScript.play_cry() also refuses outright while paused, so a
## cry from anywhere else cannot slip through, and any cry already sounding is cut.
func set_overworld_paused(paused: bool) -> void:
	overworld_paused = paused
	var mode: Node.ProcessMode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	if _opponents_container != null and is_instance_valid(_opponents_container):
		_opponents_container.process_mode = mode
	var map_root: Node = null
	if _player != null and is_instance_valid(_player):
		map_root = _player.get_parent()
	if map_root != null:
		for branch_name in ["OVERWORLD_POKEMON", "FISHING"]:
			var branch: Node = map_root.get_node_or_null(NodePath(branch_name))
			if branch != null and is_instance_valid(branch):
				branch.process_mode = mode
		# The sea ambience is NOT frozen with the rest -- the zone keeps processing so it
		# can fade the water out under the menu and back in on the way out.
		var zone: FishingZone = FishingZone.find_in(map_root)
		if zone != null and is_instance_valid(zone):
			zone.set_ambience_paused(paused)
	if paused:
		SoundManagerScript.stop_cry()

# ISSUE #56: hard-stop every overworld actor (opponents + NPCs live in the opponents container) plus
# the player so nothing keeps wandering during the fade-out between accepting a battle and the intro.
func _freeze_overworld_actors() -> void:
	if _opponents_container != null and is_instance_valid(_opponents_container):
		for child in _opponents_container.get_children():
			if child.has_method("freeze"):
				child.freeze()
	if _player != null and is_instance_valid(_player):
		_player.lock_movement()

func _load_and_spawn_opponents(entries: Array):
	_load_constant_data()
	for entry in entries:
		var consts: Dictionary = _opponent_constants.get(entry.get("name", ""), {})
		for key in consts:
			if not entry.has(key):
				entry[key] = consts[key]
		if not _evaluate_condition(entry.get("condition", {})):
			continue
		# `placeholder` marks an entry that deliberately has no position -- one
		# that is only ever fought from a cutscene (a forced battle). Their dialogue and
		# schedule are kept in the data, but there is nothing to spawn here.
		if entry.get("placeholder", false):
			continue
		if not entry.has("position"):
			push_error("MapManager: Opponent missing position: " + entry.get("name", "unknown"))
			continue
		var opp = opponent_scene.instantiate()
		_configure_opponent_node(opp, entry)
		_assign_actor_position(opp, entry.get("name", ""), Vector2(entry["position"]["x"], entry["position"]["y"]))
		if entry.has("_source"):
			opp.set_meta("source", entry["_source"])
		_opponents_container.add_child(opp)

	# ISSUE #86 FIX: the T-key TEST match has no opponent in the world at all — its entry is synthesized
	# by GameState.build_test_opponent_data(), which deliberately carries only the handful of fields the
	# match itself needs. Re-spawning it here crashed on the very first missing key ("meet_text"), and
	# would have gone on to fail on position/sprite too. Skip the respawn entirely for a TEST match.
	if GameState.returning_from_battle and GameState.test_match_mode:
		pass
	elif GameState.returning_from_battle and not GameState.last_battled_opponent_entry.is_empty():
		var lbe = GameState.last_battled_opponent_entry
		var already_spawned = false
		for child in _opponents_container.get_children():
			if child.is_in_group("opponents") and child.opponent_name == lbe.get("name", ""):
				already_spawned = true
				break
		if not already_spawned and lbe.has("position"):
			var opp = opponent_scene.instantiate()
			_configure_opponent_node(opp, lbe)
			# Unlike the spawn path above, this position is already a Vector2 — it was
			# captured off the live node when the battle started, not read from JSON.
			_assign_actor_position(opp, lbe.get("name", ""), lbe["position"])
			_opponents_container.add_child(opp)
			# They are only here because they were just fought - they are not in this
			# time slot's cast. If the clock reached Bedtime during the match, they say so
			# and leave once the player is back (_dismiss_late_opponent).
			if _clock_moved_to_bedtime():
				opp.set_meta("leaving_late", true)


## Copy one opponent entry's fields onto a freshly instantiated node.
##
## ISSUE #86 FIX: defaults on every optional field — one missing dialogue key in a
## day file used to abort the whole map load with "Invalid access to key".
##
## Position, the `source` meta and add_child() are the caller's job: the three call
## sites disagree on all three (a JSON entry carries {x, y}, the returning-from-battle
## entry carries a Vector2, and only the scheduled spawn has provenance to stamp).
func _configure_opponent_node(opp: Node, entry: Dictionary) -> void:
	opp.opponent_name    = entry.get("name", "")
	opp.sprite           = entry.get("sprite", "")
	opp.music            = entry.get("music", "")
	opp.deck             = entry.get("deck", "")
	opp.prize_cards      = entry.get("prize_cards", 6)
	opp.meet_text        = entry.get("meet_text", "")
	opp.repeat_text      = entry.get("repeat_text", "")
	opp.first_win_text   = entry.get("first_win_text", "")
	opp.rematch_win_text = entry.get("rematch_win_text", "")
	opp.loss_text        = entry.get("loss_text", "")
	opp.coin_reward      = entry.get("coin_reward", "")
	opp.cash_reward      = entry.get("cash_reward", 0)
	opp.message_colour   = entry.get("message_colour", "")
	opp.movement_pattern = entry.get("pattern", "idle_random")
	opp.interact_facing  = entry.get("interact_facing", "")
	opp.fishing          = bool(entry.get("fishing", false))
	opp.patrol_speed     = entry.get("patrol_speed", 60.0)
	opp.route_steps      = (entry.get("route_steps", []) as Array).duplicate(true)
	opp.route_mode       = str(entry.get("route_mode", "loop"))
	opp.wander_radius    = entry.get("wander_radius", 200.0)
	opp.wander_box       = WorldObjectBase.box_half_extents(entry.get("wander_box"))
	opp.restrictions     = entry.get("restrictions", {})
	opp.match_effects    = entry.get("match_effects", [])
	opp.match_format     = entry.get("match_format", "")
	opp.sleeve           = entry.get("sleeve", "")

# ============================================================
# NPC SPAWNING
# ============================================================

func _load_and_spawn_npcs(entries: Array):
	_load_constant_data()
	for entry in entries:
		var consts: Dictionary = _npc_constants.get(entry.get("name", ""), {})
		for key in consts:
			if not entry.has(key):
				entry[key] = consts[key]
		if not _evaluate_condition(entry.get("condition", {})):
			continue
		# IF -> THEN: an NPC a rule despawned stays gone (the placement tool still shows them).
		if GameState.is_npc_gone(str(entry.get("name", ""))) and not _debug_show_gone:
			continue
		if entry.get("placeholder", false):
			continue
		if not entry.has("position"):
			push_error("MapManager: NPC missing position: " + entry.get("name", "unknown"))
			continue

		# Use shopkeeper scene when npc_type == "shop", NPC scene for everything else
		var is_shop = entry.get("npc_type", "") == "shop"
		var npc = shopkeeper_scene.instantiate() if is_shop else npc_scene.instantiate()

		print("Attempting to load NPC: ", entry.get("name", "UNKNOWN"))
		_configure_npc_node(npc, entry, is_shop)
		_assign_actor_position(npc, entry["name"], Vector2(entry["position"]["x"], entry["position"]["y"]))
		if entry.has("_source"):
			npc.set_meta("source", entry["_source"])
		_opponents_container.add_child(npc)
		print("Spawned NPC: ", npc.npc_name, " at ", npc.position)
		# ISSUE #97: local position is meaningless on its own — the container's own offset is what
		# went wrong, so print the global position that actually lands on screen.


## Copy one NPC entry's fields onto a freshly instantiated node. Position, the
## `source` meta and add_child() are the caller's job, as with opponents.
##
## ISSUE #139: the Day-1 pair by the sea had each other's sprites in
## All_NPC_Constant_Data.json -- the man (who gifts $250) wore Youngcouple2_2, the dress
## sprite, and the woman wore Youngcouple2, the trousers one. Fixed in the data, not here:
##   Local Man -> Youngcouple2   /   Local Woman -> Youngcouple2_2
func _configure_npc_node(npc: Node, entry: Dictionary, is_shop: bool) -> void:
	npc.npc_name         = entry.get("name", "")
	# Message-box display name. Falls back to the tracking key so a data entry that
	# has not been given one still shows something rather than an empty header.
	npc.friendly_name    = entry.get("friendly_name", entry.get("name", ""))
	# Message box colour theme. Empty is fine — the box falls back to the default.
	npc.message_colour   = entry.get("message_colour", "")
	npc.sprite           = entry.get("sprite", "")
	npc.npc_type         = entry.get("npc_type", "text_only")
	npc.meet_text        = entry.get("meet_text", "")
	npc.repeat_text      = entry.get("repeat_text", "")
	npc.gift_type        = entry.get("gift_type", "")
	npc.gift_value       = entry.get("gift_value", "")
	npc.movement_pattern = entry.get("pattern", "idle_down")
	npc.patrol_speed     = entry.get("patrol_speed", 60.0)
	npc.route_steps      = (entry.get("route_steps", []) as Array).duplicate(true)
	npc.route_mode       = str(entry.get("route_mode", "loop"))
	npc.wander_radius    = entry.get("wander_radius", 200.0)
	npc.wander_box       = WorldObjectBase.box_half_extents(entry.get("wander_box"))
	npc.interact_facing  = entry.get("interact_facing", "")
	npc.fishing          = bool(entry.get("fishing", false))

	# Both node types carry a shop_id: the shopkeeper uses it to look up shops.json, and a
	# service NPC whose stock is data-driven (the sleeve seller) uses it to look up its own
	# inventory file. Defaults to the slugified tracking name either way.
	npc.shop_id = entry.get("shop_id", npc.npc_name.to_lower().replace(" ", "_"))

	# IF -> THEN rules + trades live only on NPC_Object_Script, not the
	# shopkeeper script — assign them to non-shop NPCs only.
	if not is_shop:
		npc.reactions = (entry.get("reactions", []) as Array).duplicate(true) if entry.get("reactions") is Array else []
		npc.trade = (entry.get("trade", {}) as Dictionary).duplicate(true) if entry.get("trade") is Dictionary else {}

## Placement-tool preview in progress: spawn at authored spots, skip the position cache
## and the returning-from-battle respawn.
var _debug_authored_spawn: bool = false
## Placement-tool respawn: show NPCs a rule despawned, so they can still be edited.
var _debug_show_gone: bool = false

## Debug tooling (PlacementTool's day / time preview, and its refresh after a save):
## throw away every scheduled character on the map -- anything carrying a `source` meta;
## generated crowds and cutscene actors are left alone -- and spawn the cast of `day` /
## `time_of_day` instead, from the files on disk, everyone on their authored spot. For
## the REAL day and time the slot's remembered positions are forgotten first (they were
## snapshotted before the edits), so the actors are tracked again exactly as on a fresh
## map load.
func debug_respawn_cast(day: int, time_of_day: String) -> void:
	if _opponents_container == null or not is_instance_valid(_opponents_container):
		return
	for child in _opponents_container.get_children():
		if child.has_meta("source"):
			_opponents_container.remove_child(child)
			child.queue_free()
	var cast: Dictionary = CharacterSchedule.cast_for(_map_data, day, time_of_day, evaluate_condition)
	var cast_owner: Node = _player.get_parent() if _player != null else null
	if cast_owner != null and cast_owner.has_method("adjust_cast"):
		cast = cast_owner.adjust_cast(cast)
	var real := day == GameState.get_date() and time_of_day == GameState.get_time()
	if real:
		var prefix := "%s|%d|%s|" % [_map_data, day, time_of_day]
		for cache in [_actor_positions, _actor_facings, _actor_movement]:
			for key in (cache as Dictionary).keys():
				if str(key).begins_with(prefix):
					cache.erase(key)
	_debug_authored_spawn = not real
	# The tool may just have written All_NPC_Constant_Data.json (a new character's sprite
	# lives there), so read it again rather than spawn from the copy cached at boot.
	_constant_data_loaded = false
	var was_returning: bool = GameState.returning_from_battle
	GameState.returning_from_battle = false
	_debug_show_gone = true
	_load_and_spawn_opponents(cast.get("opponents", []))
	_load_and_spawn_npcs(cast.get("npcs", []))
	_debug_show_gone = false
	GameState.returning_from_battle = was_returning
	_debug_authored_spawn = false


## Instantiate a single NPC entry dict into the current opponents container.
## Skips condition evaluation — intended for programmatically built entries
## such as dynamically generated audience members.
func spawn_npc_entry(entry: Dictionary) -> void:
	if not entry.has("position"):
		return
	var npc = npc_scene.instantiate()
	_configure_npc_node(npc, entry, false)
	npc.position = Vector2(entry["position"]["x"], entry["position"]["y"])
	_opponents_container.add_child(npc)


## Spawn one entry built by the in-game character editor and hand the node back, so
## the placement tool can select and grab a character that does not exist in any
## file yet. Skips condition evaluation and the position cache: a draft has no
## history to restore, and the caller places it by hand.
##
## Debug tooling. PlacementTool is the only caller and is gated behind
## DebugMode.is_enabled().
func spawn_editor_actor(entry: Dictionary, section: String, at: Vector2) -> Node2D:
	if _opponents_container == null or not is_instance_valid(_opponents_container):
		return null
	var actor: Node2D
	if section == "opponents":
		actor = opponent_scene.instantiate()
		_configure_opponent_node(actor, entry)
	else:
		actor = npc_scene.instantiate()
		_configure_npc_node(actor, entry, false)
	actor.position = at
	if entry.has("_source"):
		actor.set_meta("source", entry["_source"])
	_opponents_container.add_child(actor)
	return actor

# ============================================================
# CONDITION EVALUATION
# ============================================================

## Public wrapper so CharacterSchedule can be handed this as a Callable without
## reaching into a private method.
func evaluate_condition(condition: Dictionary) -> bool:
	return _evaluate_condition(condition)


func _evaluate_condition(condition: Dictionary) -> bool:
	if condition.is_empty():
		return true
	# IF -> THEN (2026-12-04): any condition can carry "not": true.
	if bool(condition.get("not", false)):
		var plain: Dictionary = condition.duplicate()
		plain.erase("not")
		return not _evaluate_condition(plain)
	var ctype = condition.get("type", "")
	if ctype in NpcConditions.EXTRA_TYPES:
		return NpcConditions.evaluate_extra(condition)
	if GameState.returning_from_battle:
		var just_beaten = GameState.current_opponent_name
		if ctype == "opponent_not_defeated" and condition.get("target", "") == just_beaten:
			return true
		if ctype == "opponent_defeated" and condition.get("target", "") == just_beaten:
			return false
	match ctype:
		"opponent_defeated":
			return GameState.has_beaten_opponent(condition.get("target", ""))
		"opponent_not_defeated":
			return not GameState.has_beaten_opponent(condition.get("target", ""))
		"all_opponents_defeated":
			for t in condition.get("targets", []):
				if not GameState.has_beaten_opponent(t):
					return false
			return true
		"not_all_opponents_defeated":
			for t in condition.get("targets", []):
				if not GameState.has_beaten_opponent(t):
					return true
			return false
		"any_opponent_defeated":
			for t in condition.get("targets", []):
				if GameState.has_beaten_opponent(t):
					return true
			return false
		"all":
			# Compound AND — every sub-condition must pass. Sub-conditions live
			# in "conditions" and are evaluated recursively (so they honour the
			# returning_from_battle special-case individually).
			for sub in condition.get("conditions", []):
				if not _evaluate_condition(sub):
					return false
			return true
		"any":
			# Compound OR — at least one sub-condition must pass.
			for sub in condition.get("conditions", []):
				if _evaluate_condition(sub):
					return true
			return false
		"npc_met":
			return GameState.has_met_npc(condition.get("target", ""))
		"npc_not_met":
			return not GameState.has_met_npc(condition.get("target", ""))
		"flag_set":
			return GameState.has_flag(condition.get("flag", ""))
		"flag_not_set":
			return not GameState.has_flag(condition.get("flag", ""))
	push_warning("MapManager: Unknown condition type: " + condition.get("type", ""))
	return true

# ============================================================
# MESSAGE BOX
# ============================================================

func _build_message_box():
	if message_panel != null and is_instance_valid(message_panel):
		message_panel.queue_free()

	var box     = MessageBoxHelper.build(138.0, -1, true)
	message_panel = box["root"]
	message_label = box["label"]
	yes_button    = box["yes_btn"]
	no_button     = box["no_btn"]
	ok_button     = box["ok_btn"]

	yes_button.pressed.connect(_on_yes_pressed)
	no_button.pressed.connect(_on_no_pressed)
	ok_button.pressed.connect(_on_ok_pressed)

	_ui_layer.add_child(message_panel)

# ------------------------------------------------------------
# INFO CHIPS
# ------------------------------------------------------------
# The little coloured boxes that sit on top of the message box. Built fresh
# for whoever the player is currently talking to, and cleared when nobody is
# (signs, the bed, the TV — those get a plain box).
#
# ADDING A NEW CHIP: append another dictionary to the array below. The box
# auto-sizes it, colours it from the next notch of the theme ramp and butts it
# up against the chip on its left — no layout work needed here. Icons live in
# Image_Assets/Icons/Message_Icons/. Two examples ready to drop in:
#
#   if current_opponent.match_format == "best_of_3":
#       chips.append({ "text": "x3", "icon_path": MSG_ICON_DIR + "trophy.png" })
#   if not current_opponent.match_effects.is_empty():
#       chips.append({ "text": str(current_opponent.match_effects.size()),
#                      "icon_path": MSG_ICON_DIR + "conditions.png" })
const MSG_ICON_DIR := "res://Image_Assets/Icons/Message_Icons/"
# ISSUE #122: reuses the outro's reward icon rather than adding a near-identical asset.
const CASH_CHIP_ICON := "res://Image_Assets/Icons/Reward_Icons/pokedollar_icon.png"
const FISH_COIN_CHIP_ICON := "res://Image_Assets/Icons/Reward_Icons/FishCoin.png"
## Shop ids whose keepers also show the player's Fish Coins. Keep in step with the
## "fish_coins": true blocks in cosmetic_shop_inventory.json.
const FISH_COIN_SHOP_IDS := ["fish_shop"]

# The Fishing Captain on the Celeste Harbour dock (npc_type "fishing_captain"). With the
# Deep Ocean Fishing Permit he offers the trip; without it he says his `says.meet` line.
# Yes sails the player out exactly as walking through a door would, so they arrive at
# Deep Ocean's harbour door and walking back lands them on the dock beside him.
const FISHING_CAPTAIN_ASK := "Are ye looking to be going out t' fish int' deepest o' waters?"
const DEEP_OCEAN_PERMIT := "Deep_Ocean_Fishing_Permit"
const DEEP_OCEAN_SCENE := "res://Scenes/Map_Scenes/DeepOceanFishing.tscn"
# The same captain also stands on the Deep Ocean boat (DeepOceanFishing.json); out there
# he offers the trip BACK, no permit check, and Yes lands the player on the Celeste dock.
const FISHING_CAPTAIN_RETURN_ASK := "Ready t' be sailin' back t' Celeste Harbour, are ye?"
const CELESTE_HARBOUR_SCENE := "res://Scenes/Map_Scenes/Celeste_Harbour.tscn"
## ISSUE #567: the Deep Ocean has no walk-in door any more - sailing with the captain is the only way, and the player
## lands just under the captain on the far side (BaseMapScene._sail_arrival reads and clears this).
var sail_arrival_pending := false

# ISSUE #122: the NPCs that trade in cash -- the three marts and the coin/holo shops all run
# through the "shop" state machine, the juice bar through its own path. Only these show the
# cash chip; everyone else gets a plain name chip as before.
func _npc_is_vendor(npc: Node) -> bool:
	if npc == null:
		return false
	var t: String = npc.npc_type if "npc_type" in npc else ""
	if t == "registrar":
		# the cash chip only while there is a fee to pay
		return not GameState.has_item(TRACKER_ITEM) or _club_membership_on_offer()
	if t == "gym_registrar":
		return GameState.has_item(GameState.MEDAL_OF_ELDERS_ITEM) \
				and not GameState.has_flag(GameState.GYM_CHALLENGE_ENTRY_FLAG)
	return t == "shop" or t == "juice_vendor" or t == "coin_flipper" or t == "card_buyer" \
			or t == "weighted_pack_seller" or t == "sleeve_seller" or t == "costume_seller"


# ISSUE #122: rebuilds the right-hand cash chip from the live balance. Called whenever the
# box is (re)shown and after any purchase, so the figure on screen is never stale.
func _apply_cash_chip() -> void:
	if message_panel == null:
		return
	if current_npc != null and _npc_is_vendor(current_npc):
		var chips: Array = []
		# The Fish Shop trades in Fish Coins too: their pill goes LEFT of the cash one.
		var shop_id: String = current_npc.shop_id if "shop_id" in current_npc else ""
		if shop_id in FISH_COIN_SHOP_IDS:
			chips.append({ "text": str(GameState.get_fish_coins()),
					"icon_path": FISH_COIN_CHIP_ICON, "inline_icon": true })
		chips.append({ "text": "$" + str(GameState.get_cash()), "icon_path": CASH_CHIP_ICON })
		message_panel.set_right_chips(chips)
	else:
		message_panel.set_right_chips([])


# The head-to-head chip. Reuses the two battle bubbles that already float over an
# opponent's head on the map, so the pill says the same thing the player has just
# read walking up to them -- new_battle until they have been beaten once, old_battle
# after. The ICON follows has_beaten_opponent(); the TEXT follows the record, and
# those are deliberately different questions: losing to someone twice without ever
# beating them leaves the "new" bubble up but shows 0W-2L.
#
# THREE STATES, and the text names whichever one the player needs to act on:
#
#   never fought      -> RECORD_NEW_TEXT       ("a record of nothing" is noise)
#   fought, never won -> RECORD_UNBEATEN_TEXT  (the FIRST-WIN REWARD is still unclaimed)
#   beaten at least   -> the head-to-head score
#     once
#
# The middle state is why the score is not shown unconditionally: reading 0W-2L off
# a pill and inferring "so the reward is still there" is work, and a first win is the
# one thing about an opponent worth walking across town for. Once they have been
# beaten there is no reward left to announce, so the slot is free for the score.
const RECORD_NEW_TEXT      := "New"
const RECORD_UNBEATEN_TEXT := "Unbeaten"

# The pill icons are a SEPARATE SET from the two head bubbles, even though they say
# the same thing -- *_pill.png is drawn to sit in a small dark well next to text,
# the bubble is drawn to float over a sprite. Changing the pill must not change the
# bubble, so Opponent_Object._get_bubble_texture() keeps its own pair.
const RECORD_ICON_NEW  := MSG_ICON_DIR + "new_battle_pill.png"
const RECORD_ICON_OLD  := MSG_ICON_DIR + "old_battle_pill.png"

# The two rule-warning pills. Both are presence-only: the pill says a rule exists,
# the pre-match validation screen and the match itself say what it is.
const RESTRICTIONS_ICON := MSG_ICON_DIR + "restricted_card_pill.png"
const RESTRICTIONS_TEXT := "Restrictions"
const MODIFIERS_ICON    := MSG_ICON_DIR + "modifier_card_pill.png"
const MODIFIERS_TEXT    := "Modifiers"

func _record_chip(opponent_name: String) -> Dictionary:
	var beaten: bool = GameState.has_beaten_opponent(opponent_name)
	var icon: String = RECORD_ICON_OLD if beaten else RECORD_ICON_NEW
	var record: Array = GameState.get_opponent_record(opponent_name)
	var wins: int = int(record[0])
	var losses: int = int(record[1])

	# The switch is has_beaten_opponent(), NOT wins > 0. opponents_beaten is the same
	# set the first-win reward itself is paid from, so keying the pill off it means the
	# pill and the reward can never disagree; the record is a display tally kept
	# alongside it and is the wrong thing to ask about entitlement.
	if not beaten:
		return { "text": RECORD_NEW_TEXT if wins + losses == 0 else RECORD_UNBEATEN_TEXT,
				"icon_path": icon }
	return { "text": "%dW-%dL" % [wins, losses], "icon_path": icon }


func _apply_actor_chips() -> void:
	if message_panel == null:
		return

	# A cutscene speaker outranks everyone: the character talking is usually a
	# CutsceneActor with no entry in the world's cast at all, and even when they do
	# have one, a story beat is not the place for deck/prize/record pills.
	if not cutscene_speaker.is_empty():
		message_panel.set_system_variant(false)
		message_panel.apply_theme(str(cutscene_speaker.get("colour", "")))
		message_panel.set_right_chips([])
		message_panel.set_name_pill(
			str(cutscene_speaker.get("name", "")), str(cutscene_speaker.get("sprite", "")))
		message_panel.set_voice(str(cutscene_speaker.get("sprite", "")))
		message_panel.set_chips([])
		return

	# ISSUE #514: the player's own thoughts ("Mmmmm, that juice was delicious", the bed).
	if player_speaking:
		var me := player_speaker()
		message_panel.set_system_variant(false)
		message_panel.apply_theme(str(me.get("colour", "")))
		message_panel.set_right_chips([])
		message_panel.set_name_pill(str(me.get("name", "")), str(me.get("sprite", "")))
		message_panel.set_voice(str(me.get("sprite", "")))
		message_panel.set_chips([])
		return

	# An overworld Pokémon: its name (your own one's nickname) and its little overworld
	# portrait on the pill, nothing else; the pill and edge in its own colour (the most
	# common colour in its sprite sheet - OverworldPokemonData.box_theme). No voice -- the speech blips are keyed by trainer
	# sprite and a Pokémon has none. pokemon_speaker outranks the node: it is kept for the
	# lines after a menu choice, when the node may already have gone.
	if not pokemon_speaker.is_empty() or (current_pokemon != null and is_instance_valid(current_pokemon)):
		var poke_name: String = str(pokemon_speaker.get("name", "")) if not pokemon_speaker.is_empty() \
				else str(current_pokemon.display_name)
		var portrait: String = str(pokemon_speaker.get("portrait", "")) if not pokemon_speaker.is_empty() \
				else OverworldPokemonData.sheet_path(str(current_pokemon.species), bool(current_pokemon.shiny))
		message_panel.set_system_variant(false)
		message_panel.apply_theme(OverworldPokemonData.box_theme(portrait))
		message_panel.set_right_chips([])
		message_panel.set_name_pill(poke_name, portrait)
		message_panel.set_voice("")
		message_panel.set_chips([])
		return

	# Recolour first, THEN build the chips — the chip ramp is derived from the
	# theme, so setting them the other way round would leave the previous
	# speaker's colours on the row. The box is shared by everyone the player
	# talks to, so this runs on every show, not just when the box is built.

	if current_opponent != null:
		message_panel.set_system_variant(false)
		message_panel.apply_theme(current_opponent.message_colour)
		message_panel.set_right_chips([])   # ISSUE #122: opponents never show cash
		message_panel.set_name_pill(current_opponent.opponent_name, current_opponent.sprite)
		# The pre-match line is the opponent talking, so it gets their blip. The match
		# itself does not: every in-match box is the system variant, which is silent.
		message_panel.set_voice(current_opponent.sprite)
		var opponent_chips: Array = [
			{ "text": String(current_opponent.deck),
			  "icon_path": MSG_ICON_DIR + "deck.png" },
			{ "text": str(current_opponent.prize_cards),
			  "icon_path": MSG_ICON_DIR + "prizes.png" },
			_record_chip(current_opponent.opponent_name),
		]
		# Deck restrictions and match-wide rule modifiers are both OPTIONAL blocks on
		# the opponent JSON, defaulted to an empty dict/array by the loader, so an
		# ordinary opponent adds no pills and the row stays the length it was.
		if not current_opponent.restrictions.is_empty():
			opponent_chips.append({ "text": RESTRICTIONS_TEXT, "icon_path": RESTRICTIONS_ICON })
		if not current_opponent.match_effects.is_empty():
			opponent_chips.append({ "text": MODIFIERS_TEXT, "icon_path": MODIFIERS_ICON })
		message_panel.set_chips(opponent_chips)
		return

	# NPCs get their name and nothing else — no deck, no prizes. friendly_name
	# is the display name; npc_name is the unique tracking key and is never
	# shown (it encodes the days/times that NPC appears).
	if current_npc != null:
		var shown: String = current_npc.friendly_name if "friendly_name" in current_npc else ""
		if shown == "":
			shown = current_npc.npc_name
		# Guarded like friendly_name above — current_npc is typed Node, so a
		# future actor script without the field must not hard-crash dialogue.
		message_panel.set_system_variant(false)
		message_panel.apply_theme(current_npc.message_colour if "message_colour" in current_npc else "")
		message_panel.set_name_pill(shown, current_npc.sprite)
		# Shopkeepers are NPCs, so this covers them too — the only overworld boxes left
		# silent are the ones below, where nobody is speaking.
		message_panel.set_voice(current_npc.sprite)
		message_panel.set_chips([])
		_apply_cash_chip()   # ISSUE #122 -- vendors only, no-op for everyone else
		return

	# Nobody is speaking (a sign, the TV, the bed). That is the GAME talking, so it
	# gets the SYSTEM box -- the same gradient-bordered, centred box every in-match
	# message uses -- rather than a grey character box with an empty pill row.
	message_panel.clear_chips()
	message_panel.show_as_plain()


func _show_message_with_choices(text: String):
	text = await _emote_prelude(text)
	_apply_actor_chips()
	# set_mode() BEFORE set_body_text(): it can move the panel (a Yes/No box sits higher to
	# leave room for the buttons), and the text is centred against wherever the panel ends up.
	message_panel.set_mode("choices")
	message_panel.set_body_text(text)
	message_panel.visible = true
	_player.can_move = false

# font_size is a CEILING, not a fixed size — the box shrinks past it if the
# text would not otherwise fit the panel.
# ISSUE #128: "OK" boxes no longer draw an OK button -- a click anywhere, Space, Enter or
# Escape all dismiss them -- and the panel drops into the space the button row used to take.
func _show_message_with_ok(text: String, font_size: int = 28):
	_hide_modifiers_box()
	text = await _emote_prelude(text)
	_apply_actor_chips()
	message_panel.set_mode("ok")
	message_panel.set_body_text(text, font_size)
	message_panel.visible = true
	_player.can_move = false

# ------------------------------------------------------------
# MODIFIERS BOX
# ------------------------------------------------------------
# What a match's match_effects will do, on screen while the player decides on the Yes/No.
# Both scripts are load()ed, not preloaded, to keep them out of this autoload's compile.
const MATCH_EFFECTS_SCRIPT := "res://Scripts/Main_Match_Gameplay_Scripts/Match_Effects.gd"
const MODIFIERS_BOX_SCRIPT := "res://Scripts/Global_Scripts/Match_Modifiers_Box.gd"
var _modifiers_box: Control = null

func _show_modifiers_box() -> void:
	_hide_modifiers_box()
	if current_opponent == null or not message_panel.visible or not message_panel.is_choice_mode():
		return
	var lines: Array = load(MATCH_EFFECTS_SCRIPT).describe_entries(current_opponent.match_effects)
	if lines.is_empty():
		return
	_modifiers_box = load(MODIFIERS_BOX_SCRIPT).new()
	_modifiers_box.setup(message_panel, lines)
	message_panel.add_child(_modifiers_box)

func _hide_modifiers_box() -> void:
	if _modifiers_box != null and is_instance_valid(_modifiers_box):
		_modifiers_box.queue_free()
	_modifiers_box = null
	if _stars_row != null and is_instance_valid(_stars_row):
		_stars_row.queue_free()
	_stars_row = null
	if _hearts_row != null and is_instance_valid(_hearts_row):
		_hearts_row.queue_free()
	_hearts_row = null


## The opponent's difficulty stars on their Yes/No challenge (Difficulty_Stars.gd). Nothing
## is shown for an opponent with no rating yet. Built after _show_modifiers_box(), which
## clears both.
const DIFFICULTY_STARS_SCRIPT := "res://Scripts/Global_Scripts/Difficulty_Stars.gd"
## YOUR Pokémon's affection hearts (Affection_Hearts.gd), on the box after its line is up.
const AFFECTION_HEARTS_SCRIPT := "res://Scripts/Global_Scripts/Affection_Hearts.gd"
var _hearts_row: Control = null

## Shows `species_key`'s (an ID) affection on the box. `from_points` >= 0 slides the fill up
## from there (a pet, a meal). Call it right AFTER the line is put up (which clears it).
func show_affection_hearts(species_key: String, from_points: int = -1) -> void:
	if _hearts_row != null and is_instance_valid(_hearts_row):
		_hearts_row.queue_free()
	_hearts_row = null
	if message_panel == null or GameState.get_pokemon_flags(species_key).is_empty():
		return
	_hearts_row = load(AFFECTION_HEARTS_SCRIPT).new()
	_hearts_row.setup(message_panel, PokemonAffection.points(species_key), from_points)
	message_panel.add_child(_hearts_row)

const OpponentRatings := preload("res://Scripts/Global_Scripts/Opponent_Ratings.gd")
var _stars_row: Control = null

func _show_difficulty_stars() -> void:
	if current_opponent == null or not message_panel.visible or not message_panel.is_choice_mode():
		return
	_load_constant_data()
	var name: String = current_opponent.opponent_name
	var stars: int = OpponentRatings.stars_for(name, _opponent_constants.get(name, {}))
	if stars <= 0:
		return
	_stars_row = load(DIFFICULTY_STARS_SCRIPT).new()
	_stars_row.setup(message_panel, stars)
	message_panel.add_child(_stars_row)

# ------------------------------------------------------------
# SPEECH EMOTES
# ------------------------------------------------------------

## Splits "[!]Hello" / "Bye.[?]" into {text, before, after}; before/after are "!", "?"
## or "". Tags are only recognised at the very start or very end of the line.
static func split_emote_tags(raw: String) -> Dictionary:
	var text := raw.strip_edges()
	var before := ""
	var after := ""
	for kind in ["!", "?"]:
		var tag: String = "[" + kind + "]"
		if text.begins_with(tag):
			before = kind
			text = text.substr(tag.length()).strip_edges()
		if text.ends_with(tag):
			after = kind
			text = text.substr(0, text.length() - tag.length()).strip_edges()
	return {"text": text, "before": before, "after": after}


## Whoever is speaking right now, for an emote to sit on: a cutscene speaker's "node",
## else the NPC or opponent being talked to.
func _emote_target() -> Node2D:
	var node = cutscene_speaker.get("node", null)
	if node is Node2D and is_instance_valid(node):
		return node
	if current_npc != null and is_instance_valid(current_npc):
		return current_npc as Node2D
	if current_opponent != null and is_instance_valid(current_opponent):
		return current_opponent as Node2D
	return null


## Strips a line's tags, plays a leading one (box down while it does) and remembers a
## trailing one for _flush_after_emote(). Returns the bare line.
func _emote_prelude(text: String) -> String:
	if text.find("[") < 0:
		return text
	var parts := split_emote_tags(text)
	var target := _emote_target()
	if String(parts["after"]) != "":
		_after_emote = String(parts["after"])
		_after_emote_node = target
	if String(parts["before"]) != "" and target != null:
		message_panel.visible = false
		_player.can_move = false
		_emote_busy = true
		await SpeechEmote.play(target, String(parts["before"]))
		_emote_busy = false
	return String(parts["text"])


## Plays the held trailing emote, if any, with the box down. Every handler that clears
## a box awaits this first.
func _flush_after_emote() -> void:
	if _after_emote == "":
		return
	var kind := _after_emote
	var node := _after_emote_node
	_after_emote = ""
	_after_emote_node = null
	if node == null or not is_instance_valid(node):
		return
	message_panel.visible = false
	_emote_busy = true
	await SpeechEmote.play(node, kind)
	_emote_busy = false


# ISSUE #29 FIX: shows an OK dialog styled like the match's LARGE message — large size, centred
# horizontally AND vertically. Nothing needs restoring afterwards: set_body_text() re-derives the
# size on every show, and the box's font is the kenney one this used to swap in by hand.
func _show_large_message_with_ok(text: String) -> void:
	_apply_actor_chips()
	# The box already uses this font — only the size sets a large message apart
	# now. Horizontal centring via bbcode (RichTextLabel has no
	# horizontal_alignment); vertical centring is the box's default.
	message_panel.set_mode("ok")
	message_panel.set_body_text("[center]" + text + "[/center]", LARGE_MESSAGE_FONT_SIZE)
	message_panel.visible = true
	_player.can_move = false


func _hide_message():
	_hide_modifiers_box()
	_close_action_menu()
	pokemon_speaker = {}
	player_speaking = false
	message_panel.visible = false
	message_panel.clear_chips()
	_clear_gift_display()
	_clear_coinflip_display()
	if not _trade_session.is_empty():
		_cancel_trade()
	yes_button.modulate.a = 1.0
	if _coinflip_session_active:   # e.g. OK on "not enough cash" part-way through a session
		_coinflip_end_session()
	_pending_confirm_yes = Callable()
	_pending_confirm_no = Callable()
	# A cutscene closes and reopens this box between every line. Handing movement
	# back each time would let the player walk off mid-conversation.
	_player.can_move = not cutscene_active
	if current_opponent != null:
		current_opponent.resume_movement()
	if current_npc != null:
		current_npc.resume_movement()
	if current_pokemon != null and is_instance_valid(current_pokemon):
		current_pokemon.resume_movement()
	current_opponent = null
	current_npc = null
	current_pokemon = null

# ------------------------------------------------------------
# INTERACTABLES — public hooks for scene interactables (signs,
# the bed, the TV). Lets them reuse the shared messagebox
# without going through the opponent/NPC interaction paths.
# ------------------------------------------------------------

# Shows a simple OK dialog. Ignored if a dialog is already open.
func show_interactable_message(text: String, font_size: int = 24) -> void:
	if message_panel == null or message_panel.visible:
		return
	_show_message_with_ok(text, font_size)


## ISSUE #514: the speaker block for the player (trainer name + worn sprite).
func player_speaker() -> Dictionary:
	var nm := GameState.get_player_name()
	return {"name": nm if nm != "" else "You", "sprite": NpcConditions.worn_sprite(), "colour": ""}


## ISSUE #514: an OK box spoken by the player rather than by the game.
func show_player_thought(text: String, font_size: int = 24) -> void:
	if message_panel == null or message_panel.visible:
		return
	player_speaking = true
	_show_message_with_ok(text, font_size)

# Shows an OK dialog then fires on_ok when the player dismisses it.
# If the panel is already visible (called from within a chain), just
# swaps the text in place — does NOT guard on message_panel.visible.
func show_message_then(text: String, on_ok: Callable) -> void:
	_pending_ok_action = on_ok
	_show_message_with_ok(text)


# ------------------------------------------------------------
# CUTSCENE DIALOGUE
# ------------------------------------------------------------
# Same box, same click-to-advance, but the speaker is handed in rather than read
# off an actor in the world. Cutscene.say() awaits on_ok, so a conversation is
# written as a straight list of lines.
#
# Deliberately does NOT guard on message_panel.visible the way
# show_interactable_message() does: consecutive lines swap the text in place, so
# the box stays up for the whole conversation.

func show_cutscene_message(text: String, speaker: Dictionary, on_ok: Callable) -> void:
	cutscene_speaker = speaker
	_pending_ok_action = on_ok
	_show_message_with_ok(text)


## A Yes/No question in a cutscene, spoken by `speaker`. Exactly one of the two
## callbacks runs, after the box has closed. Cutscene.ask() wraps it.
func show_cutscene_choice(text: String, speaker: Dictionary, on_yes: Callable, on_no: Callable) -> void:
	cutscene_speaker = speaker
	_pending_ok_action = Callable()
	_show_message_with_choices(text)
	# Set AFTER the box is up: showing it does not clear them, but be explicit about order.
	_pending_confirm_yes = on_yes
	_pending_confirm_no = on_no


## Take the cutscene box down. The player stays locked while cutscene_active is
## set -- see the note in _hide_message().
func end_cutscene_message() -> void:
	cutscene_speaker = {}
	_pending_ok_action = Callable()
	_hide_message()


# ------------------------------------------------------------
# FORCED BATTLES
# ------------------------------------------------------------
# A battle that starts from a cutscene rather than from the player walking up to
# somebody. The opponent has no node in the world at all -- their entry in the
# character file is marked `placeholder`, so nothing spawns and nothing can be
# challenged -- so everything the match needs is taken from the data entry.
#
# `entry` is a character-file opponent entry with constants merged in; get one
# with CharacterSchedule.find_opponent(map, name, date, time).
#
# Mirrors the opponent branch of _on_yes_pressed(). The one deliberate difference
# is that deck RESTRICTIONS are not enforced: a story battle the player cannot
# walk away from must not be able to reject them and strand the cutscene.

## `overrides` are laid over the opponent's data for this one fight, everywhere the match
## reads it (GameState.forced_opponent_overrides): "deck", "prize_cards", "cash_reward",
## "coin_reward", "retry_on_loss", "tutorial" ...
func start_forced_battle(entry: Dictionary, overrides: Dictionary = {}) -> void:
	if entry.is_empty():
		push_error("MapManager: start_forced_battle called with an empty entry")
		return
	entry = entry.duplicate()
	entry.merge(overrides, true)
	GameState.forced_opponent_overrides = overrides.duplicate()

	GameState.test_match_mode = false
	GameState.current_opponent_name = str(entry.get("name", ""))
	GameState.current_opponent_deck = str(entry.get("deck", ""))
	# The match, its intro and its outro look the opponent up by map + name. A story match
	# against an opponent who lives on another map (the Town Hall's Ellie 4 / Alexander 4, from
	# Celeste Harbour / the Fish Shop) names that map, so it plays exactly like their own match:
	# music, sleeve, prizes, rewards, lines.
	GameState.current_opponent_map  = str(overrides.get("opponent_map", _map_data))
	GameState.player_position       = _player.position
	GameState.save_player_direction(_player.get_current_direction())   # ISSUE #378
	GameState.returning_from_battle = false
	GameState.return_map_scene_path = _map_scene_path
	# No "position" key: _load_and_spawn_opponents() checks for one before
	# re-spawning the opponent you just fought, and a cutscene opponent must not
	# be left standing in the world afterwards.
	GameState.last_battled_opponent_entry = {
		"name":             str(entry.get("name", "")),
		"sprite":           str(entry.get("sprite", "")),
		"music":            str(entry.get("music", "")),
		"deck":             str(entry.get("deck", "")),
		"prize_cards":      int(entry.get("prize_cards", 6)),
		"meet_text":        str(entry.get("meet_text", "")),
		"repeat_text":      str(entry.get("repeat_text", "")),
		"first_win_text":   str(entry.get("first_win_text", "")),
		"rematch_win_text": str(entry.get("rematch_win_text", "")),
		"loss_text":        str(entry.get("loss_text", "")),
		"coin_reward":      str(entry.get("coin_reward", "")),
		"cash_reward":      entry.get("cash_reward", 0),
		"restrictions":     entry.get("restrictions", {}),
		"match_effects":    entry.get("match_effects", []),
		"match_format":     str(entry.get("match_format", "")),
		"sleeve":           str(entry.get("sleeve", "")),
		# A scripted fight the story cannot continue past a loss. The outro reads this
		# and restarts the match instead of returning to the overworld -- see
		# Match_End_Outro_Script._wants_retry_on_loss().
		"retry_on_loss":    bool(entry.get("retry_on_loss", false)),
		# The match's tutorial mode ("newby" / "rules"); see Tutorial_Director.gd.
		"tutorial":         str(entry.get("tutorial", "")),
		# Item 11 (2026-11-05): the time slot the fight began in. If the clock moves on
		# during the match and this opponent is not in the new slot, they say goodbye
		# and leave when the player is back (_dismiss_late_opponent).
		"time_at_start":    GameState.get_time(),
	}

	var match_format: String = str(entry.get("match_format", ""))
	if match_format != "":
		GameState.start_match_series(str(entry.get("name", "")), match_format)
	else:
		GameState.clear_match_series()

	end_cutscene_message()
	SoundManagerScript.stop_bgm()
	get_tree().call_group(MAP_AMBIENCE_GROUP, "silence", MATCH_START_AMBIENCE_FADE)
	_freeze_overworld_actors()

	# The overworld breaks into pixels and dissolves away (PixelDissolve).
	# OLD: the overworld broke into pixels, then the separate intro scene loaded.
	# await PixelDissolve.out_to_scene(MATCH_INTRO_SCENE)
	# One unbroken flow instead: zoom-blur, VS, decks, shuffle, deal (Match_Transition.gd).
	await MatchTransition.start_from_overworld(_player)


# Shows a Yes/No dialog. on_yes is called (after the dialog closes)
# only if the player chooses Yes. Ignored if a dialog is already open.
func show_interactable_confirm(text: String, on_yes: Callable) -> void:
	if message_panel == null or message_panel.visible:
		return
	_pending_confirm_yes = on_yes
	_show_message_with_choices(text)

# ------------------------------------------------------------
# KEYBOARD / PAD HANDLING FOR THE MESSAGE BOX
# ------------------------------------------------------------
# Accept (Space / Enter / pad A) and cancel (Escape / pad B) both advance a
# plain OK message. On a Yes/No question accept answers YES and cancel answers
# NO — the same rule everywhere in the game, so the keys stay predictable and
# map cleanly onto a controller later. Keys are classified by UIInput
# (Scripts/Global_Scripts/UI_Input.gd), never by keycode tests out here.
#
# Callers ask wants_message_input() first: while a dialog, the deck-validation
# popup or a gift reveal owns the screen the press belongs to that, not to the
# world underneath it.

## HARD INPUT LOCK: while any reason holds it, the player cannot walk, talk, click-to-walk,
## zoom, open the pause menu, the phone map or the debug menu (Player.can_move reads false,
## BaseMapScene refuses the menu). A message box already up still takes its presses, so a
## line can be read and closed. Holders: BaseMapScene's medal watch ("medal", from the moment
## a medal is earned until its screen has gone) and PokemonEvolution ("evolution").
## Survives a map change on purpose (a medal earned in one map is shown in the next).
## FAILSAFE: a lock nobody has renewed for HARD_LOCK_MAX_MS is dropped with a warning, so a bug
## in a holder can never softlock the game (the lock even shuts the DEL menu). The holders renew
## it while they wait (the medal watch every poll, the evolution every frame it waits).
const HARD_LOCK_MAX_MS := 120000
var _hard_locks: Dictionary = {}   # reason -> Time.get_ticks_msec() when last (re)asserted

func hard_lock(reason: String) -> void:
	_hard_locks[reason] = Time.get_ticks_msec()

func hard_unlock(reason: String) -> void:
	_hard_locks.erase(reason)

func is_hard_locked() -> bool:
	if _hard_locks.is_empty():
		return false
	var now := Time.get_ticks_msec()
	for reason in _hard_locks.keys():
		if now - int(_hard_locks[reason]) > HARD_LOCK_MAX_MS:
			push_warning("MapManager: hard input lock '%s' held %ds without renewal - released (failsafe)"
					% [reason, HARD_LOCK_MAX_MS / 1000])
			_hard_locks.erase(reason)
	return not _hard_locks.is_empty()


func wants_message_input() -> bool:
	return _emote_busy or _gift_reveal_active \
		or _validation_popup_active \
		or _renaming \
		or _coinflip_animating \
		or (message_panel != null and message_panel.visible)

func handle_message_accept() -> void:
	if _emote_busy:
		return
	if _skip_gift_reveal_if_playing():
		return
	if _validation_popup_active:
		_close_validation_popup()
		return
	if not message_panel.visible:
		return
	# Still typing: the first press finishes the line rather than dismissing a message the player
	# has not finished reading. The second press does what it always did.
	if message_panel.advance_consumed():
		return
	if action_menu_open():
		_action_menu.accept()
		return
	# ISSUE #128: there is no OK button to test any more -- the box itself reports which kind
	# it is. ok_armed is false while a gift reveal is still animating.
	if message_panel.is_ok_mode():
		if message_panel.ok_armed:
			_on_ok_pressed()
	elif message_panel.is_choice_mode():
		# ISSUE #460: A answers whichever button is highlighted (Yes unless the player moved to No).
		if message_panel.choice_cursor == 1:
			_on_no_pressed()
		else:
			_on_yes_pressed()

## A click / tap on the map while a box is up (the player's mouse path). The same as accept,
## except with the action list up: a click OFF its rows must not choose the highlighted one
## (a click on a row is the row's own) - it only finishes the typewriter.
func handle_message_click() -> void:
	if action_menu_open() and message_panel != null and message_panel.visible and not _emote_busy:
		message_panel.advance_consumed()
		return
	handle_message_accept()


func action_menu_open() -> bool:
	return _action_menu != null and is_instance_valid(_action_menu)


func _close_action_menu() -> void:
	if action_menu_open():
		_action_menu.close()
	_action_menu = null


## ISSUE #460: Left / Right on a Yes/No question move the highlight between the two buttons.
## Returns true when the press was used.
func handle_message_nav(dir: Vector2i) -> bool:
	# The docked action list: Up / Down move its highlight; Left / Right do nothing.
	if action_menu_open() and message_panel != null and message_panel.visible:
		if _emote_busy:
			return true
		_action_menu.nav(dir)   # the list: Up / Down; the evolution cards: Left / Right too
		return true
	if dir.x == 0 or message_panel == null or not message_panel.visible or not message_panel.is_choice_mode():
		return false
	if _emote_busy or _gift_reveal_active or _validation_popup_active:
		return false
	var want: int = 1 if dir.x > 0 else 0
	if message_panel.choice_cursor != want:
		message_panel.set_choice_cursor(want)
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	return true

func handle_message_cancel() -> void:
	if _emote_busy:
		return
	if _skip_gift_reveal_if_playing():
		return
	if _validation_popup_active:
		_close_validation_popup()
		return
	if not message_panel.visible:
		return
	if message_panel.advance_consumed():
		return
	if action_menu_open():
		_action_menu.cancel()
		return
	# A plain OK box has nothing to say no to, so cancel just dismisses it.
	if message_panel.is_ok_mode():
		if message_panel.ok_armed:
			_on_ok_pressed()
	elif message_panel.is_choice_mode():
		_on_no_pressed()

# While the card/coin/costume reveal animates, the OK button is deliberately
# hidden — so a keypress has nothing to press. Mirror the click behaviour and
# let it fast-forward the animation instead of being swallowed.
func _skip_gift_reveal_if_playing() -> bool:
	if _gift_reveal_active:
		_gift_reveal_skip = true
		return true
	return false

func _close_validation_popup() -> void:
	if _validation_popup_node != null and is_instance_valid(_validation_popup_node):
		DeckValidationPopup.dismiss(_validation_popup_node)

# ============================================================
# INTERACTION — OPPONENTS
# ============================================================

# ISSUE #58: turn the player toward whoever they just interacted with. Normally the direction is
# derived from the geometry, but an actor can pin it with an `interact_facing` field in its data
# entry. The three shopkeepers need that: a counter stops the player short of the shopkeeper and off
# to one side, so the dominant-axis rule would have them talking sideways along the counter rather
# than across it. Only actors that declare the field are affected — everyone else still turns to
# face the actor they are talking to.
func _face_player_toward_actor(actor: Node) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var forced: String = actor.interact_facing if "interact_facing" in actor else ""
	if forced != "":
		_player.set_direction(forced)
	else:
		_player.face_toward(actor.global_position)

func _on_player_interact(opponent: Node):
	if message_panel.visible or _validation_popup_active:
		return
	CafeBreakfastCutscene.note_npc_talk()
	RegistrationReminders.note_npc_talk()
	# A story opponent whose talk is a cutscene (the café breakfast): the map's script
	# registered a handler by name, and it takes over instead of the Yes/No challenge.
	var override: Callable = opponent_interact_overrides.get(opponent.opponent_name, Callable())
	if override.is_valid():
		if cutscene_active:
			return
		opponent.pause_and_face(_player.global_position)
		_face_player_toward_actor(opponent)
		override.call(opponent)
		return
	current_opponent = opponent
	opponent.pause_and_face(_player.global_position)
	# ISSUE #58: the player also turns to face the opponent, not just the opponent facing the player.
	_face_player_toward_actor(opponent)
	# Keep bubble visible during messagebox; refresh in case state changed
	opponent.refresh_bubble()
	# Hard Mode: no rematches. A beaten opponent says what they said when they lost
	# again, and a small notice takes the Yes/No's place. Someone the player lost to
	# can still be challenged until they are beaten.
	if GameState.is_hard_mode() and GameState.has_beaten_opponent(opponent.opponent_name):
		await _show_message_with_ok(opponent.rematch_win_text)
		message_panel.set_button_notice(HARD_MODE_NO_REMATCH_TEXT)
		return
	await _show_message_with_choices(opponent.get_greeting_text())
	_show_modifiers_box()
	_show_difficulty_stars()

func _on_yes_pressed():
	await _flush_after_emote()
	# A card trade on screen: YES swaps (and does nothing while cards are missing).
	if not _trade_session.is_empty():
		_confirm_trade()
		return
	# Generic interactable confirm (bed, etc.) — runs before opponent/NPC logic
	if _pending_confirm_yes.is_valid():
		var cb: Callable = _pending_confirm_yes
		_pending_confirm_yes = Callable()
		_hide_message()
		cb.call()
		return

	if current_npc != null and current_npc.npc_type == "fishing_captain":
		_sail_to(CELESTE_HARBOUR_SCENE if _map_scene_path == DEEP_OCEAN_SCENE else DEEP_OCEAN_SCENE)
		return

	# Juice vendor — handle purchase inline, bypass the shop/battle paths below
	if current_npc != null and current_npc.npc_type == "juice_vendor":
		_handle_juice_purchase()
		return

	# Coin flipper — take the entry fee and set the five coins up on screen
	if current_npc != null and current_npc.npc_type == "coin_flipper":
		_handle_coinflip_entry()
		return

	# Town Hall Receptionist — take the fee and register (grants the TCG Tracker App)
	if current_npc != null and current_npc.npc_type == "registrar":
		_handle_registration()
		return

	# Gym Challenge Reception — take the entry fee (the medal was checked before the ask)
	if current_npc != null and current_npc.npc_type == "gym_registrar":
		_handle_gym_entry()
		return

	# Card buyer — his whole offer is a full screen, so hand over to it
	if current_npc != null and current_npc.npc_type == "card_buyer":
		_open_bulk_sell_shop()
		return

	# Mr.Debug — switch debug mode on (even in a release build, see DebugMode.enter())
	# and open the DEL menu, for devices with no DEL key.
	if current_npc != null and current_npc.npc_type == "debug_menu":
		_hide_message()
		if DebugMode.enter():
			_open_debug_menu()
		return

	# Theme Deck Man — his no-stakes theme deck matches run from their own picker screen
	if current_npc != null and current_npc.npc_type == "theme_deck_battler":
		_open_theme_deck_battle()
		return

	# Weighed pack seller — same, but his screen is the pack shop in weighted mode
	if current_npc != null and current_npc.npc_type == "weighted_pack_seller":
		_open_weighted_pack_shop()
		return

	# Sleeve seller / costume salesman — same shape again, onto the cosmetic shop with
	# their own block of stock loaded
	if current_npc != null and (current_npc.npc_type == "sleeve_seller" \
			or current_npc.npc_type == "costume_seller"):
		_open_cosmetic_shop(current_npc)
		return

	# Shop NPC — open the appropriate menu scene from shop config
	if current_npc != null and current_npc.npc_type == "shop":
		GameState.current_shop_id = current_npc.shop_id
		var shop_cfg := _get_shop_config(current_npc.shop_id)
		if shop_cfg.is_empty():
			push_error("MapManager: No shop config for shop_id: " + current_npc.shop_id)
			return
		_hide_message()
		if shop_cfg.get("return_mode", "spawn_position") == "menu_return":
			GameState.save_menu_return_state(
				shop_cfg.get("return_scene", _map_scene_path),
				_player.position,
				_player.get_current_direction()
			)
		else:
			GameState.save_player_direction(_player.get_current_direction())
			GameState.spawn_position = _player.position
			GameState.use_spawn_position = true
		_zoom_to_menu_scene(shop_cfg["menu_scene"])
		return

	# Opponent battle
	if current_opponent != null:
		# A normal battle is never a TEST match — clear any leftover debug flag.
		GameState.test_match_mode = false
		# Deck-restriction gate. If the opponent declares restrictions and the
		# player's current deck fails validation, surface the appropriate popup
		# / message and abort the battle. The check is deliberately placed
		# BEFORE any GameState writes so a failed validation leaves no
		# half-applied transition state behind.
		if DeckValidationHelper.opponent_has_restrictions(current_opponent.restrictions):
			var deck_path := _current_player_deck_path()
			var v_result := DeckValidationHelper.validate(deck_path, current_opponent.restrictions)
			if not v_result["passed"]:
				_handle_deck_validation_failure(v_result)
				return

		GameState.current_opponent_name      = current_opponent.opponent_name
		GameState.current_opponent_deck      = current_opponent.deck
		GameState.forced_opponent_overrides  = {}
		GameState.current_opponent_map = _map_data
		GameState.player_position            = _player.position
		# ISSUE #378: the battle return spawns the player facing GameState's saved direction, and
		# nothing saved it here -- so they came back facing whatever the last door left ("down").
		GameState.save_player_direction(_player.get_current_direction())
		GameState.returning_from_battle      = false
		GameState.return_map_scene_path      = _map_scene_path
		GameState.last_battled_opponent_entry = {
			"name":           current_opponent.opponent_name,
			"sprite":         current_opponent.sprite,
			"music":          current_opponent.music,
			"deck":           current_opponent.deck,
			"prize_cards":    current_opponent.prize_cards,
			"meet_text":      current_opponent.meet_text,
			"repeat_text":    current_opponent.repeat_text,
			"first_win_text":    current_opponent.first_win_text,
			"rematch_win_text":  current_opponent.rematch_win_text,
			"loss_text":      current_opponent.loss_text,
			"coin_reward":    current_opponent.coin_reward,
			"cash_reward":    current_opponent.cash_reward,
			"position":       current_opponent.position,
			"pattern":        current_opponent.movement_pattern,
			"patrol_speed":   current_opponent.patrol_speed,
			"route_steps":    current_opponent.route_steps,
			"route_mode":     current_opponent.route_mode,
			"wander_radius":  current_opponent.wander_radius,
			"wander_box":     [current_opponent.wander_box.x * 2.0, current_opponent.wander_box.y * 2.0],
			"restrictions":   current_opponent.restrictions,
			"match_effects":  current_opponent.match_effects,
			"match_format":   current_opponent.match_format,
			"sleeve":         current_opponent.sleeve,
			"time_at_start":  GameState.get_time(),   # see _dismiss_late_opponent
			"date_at_start":  GameState.get_date(),   # ISSUE #483: the snapshot key's date
		}

		# Best-of-N opponents: kick off a fresh series. Single-match opponents
		# clear any stale series state so the outro flows normally.
		if current_opponent.match_format != "":
			GameState.start_match_series(current_opponent.opponent_name, current_opponent.match_format)
		else:
			GameState.clear_match_series()

		_hide_message()
		SoundManagerScript.stop_bgm()
		get_tree().call_group(MAP_AMBIENCE_GROUP, "silence", MATCH_START_AMBIENCE_FADE)

		# ISSUE #56: freeze the overworld the instant the battle is accepted, so NPCs/opponents can't
		# keep wandering (and drift away from the player) during the 0.5s fade before the intro loads.
		_freeze_overworld_actors()

		# The overworld breaks into pixels and dissolves away (PixelDissolve).
		# OLD: the overworld broke into pixels, then the separate intro scene loaded.
		# await PixelDissolve.out_to_scene(MATCH_INTRO_SCENE)
		# One unbroken flow instead: zoom-blur, VS, decks, shuffle, deal (Match_Transition.gd).
		await MatchTransition.start_from_overworld(_player)

func _on_no_pressed():
	await _flush_after_emote()
	# A cutscene's Yes/No question (show_cutscene_choice) wants to hear the No too.
	if _pending_confirm_no.is_valid():
		var no_cb: Callable = _pending_confirm_no
		_pending_confirm_no = Callable()
		_hide_message()
		no_cb.call()
		return
	# No to "try again?" on the coin flipper: the coins fade away and the map's music comes back.
	if _coinflip_session_active:
		await _coinflip_walk_away()
		return
	if not _trade_session.is_empty():
		_cancel_trade()
	if current_opponent != null:
		current_opponent.refresh_bubble()
	if current_npc != null:
		current_npc.refresh_bubble()
	_hide_message()

func _on_ok_pressed():
	await _flush_after_emote()
	player_speaking = false   # ISSUE #514: a player line lasts one box
	# Juice result chain: greeting → "delicious..." message → optional coin reveal
	if not _pending_juice_result.is_empty():
		var jr = _pending_juice_result
		_pending_juice_result = {}
		# If a coin was won, queue the gift reveal to fire on the NEXT OK press
		if jr["reward_coin"] != "":
			_prepare_gift_display("coin", jr["reward_coin"])
			_juice_celebrate_next = str(jr["reward_coin"]) == JUICE_COIN_BLUE
		# ISSUE #514: the player says how good the juice was, not the juice lady.
		player_speaking = true
		_show_message_with_ok(jr["text"])
		return

	# If a gift display is queued, show the card/coin reveal instead of dismissing
	if not _pending_gift_display.is_empty():
		var d = _pending_gift_display
		_pending_gift_display = {}
		_show_gift_display(d["text"], d["image_paths"], d["kind"])
		if _juice_celebrate_next:
			_juice_celebrate_next = false
			_juice_blue_celebrate()
		return

	# If pack opening is queued, launch it (player stays movement-locked)
	if not _pending_pack_opening.is_empty():
		var arts := _pending_pack_opening.duplicate()
		_pending_pack_opening.clear()
		message_panel.visible = false
		PackOpeningManager.all_packs_opened.connect(_on_pack_opening_finished, CONNECT_ONE_SHOT)
		# ISSUE #361: a single revealed pack glides into the opening's start rect and becomes the
		# pack that opens (no fade-in, no flash); the reveal goes once the opening is drawn over it.
		var shown := _single_gift_pack_rect()
		if shown != null:
			await _glide_rect_to_pack_rect(shown)
			PackOpeningManager.open_packs(arts, 0.0)
			await get_tree().process_frame
			_clear_gift_display()
		else:
			PackOpeningManager.open_packs(arts)
		return

	# One-shot callback for a multi-step message (e.g. the note through the door)
	if _pending_ok_action.is_valid():
		var cb := _pending_ok_action
		_pending_ok_action = Callable()
		cb.call()
		return

	if current_npc != null:
		current_npc.refresh_bubble()
	_hide_message()


func _on_pack_opening_finished() -> void:
	if _player != null:
		_player.can_move = true
	if current_npc != null:
		current_npc.resume_movement()
		current_npc = null

# ============================================================
# INTERACTION — NPCs
# ============================================================

## TWEAKABLE: added under a Pokémon's line the first time you ever talk to one of its species.
const FIELD_GUIDE_NEW_NOTE := "(Added to your Field Guide!)"

## Space on an overworld Pokémon (skittish / static templates). For now it just says
## its own name; OverworldPokemon.cry_text() is the one place that line comes from.
func _on_player_pokemon_interact(pokemon: Node) -> void:
	if message_panel.visible or _validation_popup_active:
		return
	if not is_instance_valid(pokemon) or not pokemon.is_interactable():
		return
	current_pokemon = pokemon
	pokemon.pause_and_face(_player.global_position)
	_face_player_toward_actor(pokemon)
	# FIELD GUIDE: talking to a Pokémon - wild, following or at home - counts as meeting it.
	var guide_new := GameState.record_pokemon_met(str(pokemon.species))
	var guide_note := "\n" + FIELD_GUIDE_NEW_NOTE if guide_new else ""
	SoundManagerScript.play_cry(str(pokemon.species), SoundManagerScript.INTERACT_CRY_PITCH, true)
	# FOLLOWING POKÉMON: your own follower asks to be sent home; a wild one that likes a
	# food in the bag can be offered some (FollowingPokemon has the rules).
	if pokemon is PokemonFollower or pokemon is PokemonHomeWanderer:
		_open_pokemon_menu(pokemon)
		return
	# BUG NET (2026-11-29): wild Pokémon are caught with the net (net_caught), not offered
	# food here. The player no longer picks them as a Space target; this is the fallback.
	_show_message_with_ok(pokemon.cry_text() + guide_note)


# ============================================================
# BUG NET -- a wild Pokémon caught in the net (Bug_Net.gd)
# ============================================================
# The swing hands over a FROZEN, hidden Pokémon whose copy wriggles in the net, the
# player facing down holding it up. Here: "You caught a X!", then, only if a food it likes
# is in the bag, "It smells your F!" and FollowingPokemon.net_follow_roll:
#   refuse -> it wriggles free and runs off (the food is kept)
#   ran    -> it eats the food, then runs off anyway
#   follow -> it eats the food and becomes your follower (old one warned / sent home)
# With no food it just wriggles free. Every ending puts the net away.

## TWEAKABLE: the sound under "You caught a X!" (the fishing catch jingle).
const NET_CATCH_JINGLE := "res://Audio/SFX/FishCaughtJingle.ogg"

func net_caught(pokemon: OverworldPokemon, net: BugNet) -> void:
	if not is_instance_valid(pokemon):
		_net_done(pokemon, net)
		_player.can_move = true
		return
	var species_key := pokemon.species
	var species_name := pokemon.display_name
	var guide_new := GameState.record_pokemon_met(species_key)
	if ResourceLoader.exists(NET_CATCH_JINGLE):
		SoundManagerScript.play_sfx_from_path(NET_CATCH_JINGLE)
	var text := "You caught %s %s!" % [_a_or_an(species_name), species_name]
	if guide_new:
		text += "\n" + FIELD_GUIDE_NEW_NOTE
	var food := FollowingPokemon.liked_food_in_bag(species_key)
	if food == "":
		show_message_then(text + "\nIt wriggled free and ran off!", func(): _net_finish(pokemon, net))
		return
	show_message_then(text + "\nIt smells your %s!" % food, func(): _net_food_roll(pokemon, net, food))


func _net_food_roll(pokemon: OverworldPokemon, net: BugNet, food: String) -> void:
	if not is_instance_valid(pokemon):
		_net_finish(pokemon, net)
		return
	var species_name := pokemon.display_name
	match FollowingPokemon.net_follow_roll(pokemon.species, food):
		"refuse":
			show_message_then("%s sniffed at your %s... but it isn't interested.\nIt wriggled free and ran off!"
					% [species_name, food], func(): _net_finish(pokemon, net))
		"ran":
			show_message_then("%s gobbled up the %s...\nthen wriggled free and ran off!"
					% [species_name, food], func(): _net_finish(pokemon, net))
		_:
			var line := "%s gobbled up the %s! It wants to come with you!" % [species_name, food]
			# BEDS (user 2026-11-26): a follower that can't go home would leave for good - ask first.
			var warning := PokemonHome.new_partner_warning()
			if warning == "":
				_net_keep(pokemon, net, line)
				return
			show_cutscene_choice("%s\n%s Take %s with you?" % [line, warning, species_name], {},
					func(): _net_keep(pokemon, net, "%s is now following you!" % species_name),
					func(): show_message_then("%s watched you go, then wandered off." % species_name,
							func(): _net_finish(pokemon, net)))


## The caught Pokémon becomes your follower, stepping out of the net.
func _net_keep(pokemon: OverworldPokemon, net: BugNet, line: String) -> void:
	if not is_instance_valid(pokemon):
		_net_finish(pokemon, net)
		return
	var species_key := pokemon.species
	var was_shiny := pokemon.shiny
	var at: Vector2 = net.catch_global_position() if is_instance_valid(net) else pokemon.global_position
	_net_done(pokemon, net)
	SoundManagerScript.play_cry(species_key, SoundManagerScript.BEFRIEND_CRY_PITCH, true)
	var old := FollowingPokemon.befriend(species_key, at, was_shiny)
	if old != "":
		line += "\n" + PokemonHome.old_follower_note(old)
	show_message_then(line, _hide_message)


## The last box of a catch is OK'd: net away, box down (the player can move again).
func _net_finish(pokemon: Node, net: BugNet) -> void:
	_net_done(pokemon, net)
	_hide_message()


## The net goes down and the wild one leaves the map (it ran off / joined you as a new node).
func _net_done(pokemon: Node, net: BugNet) -> void:
	if is_instance_valid(net):
		net.put_away()
	if is_instance_valid(pokemon):
		pokemon.process_mode = Node.PROCESS_MODE_INHERIT
		if pokemon.has_method("despawn"):
			pokemon.despawn()


func _a_or_an(word: String) -> String:
	return "an" if word.length() > 0 and word.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a"


## FOLLOWING POKÉMON: Yes to "Offer it some?". The box is already down.
func _offer_food_to_pokemon(pokemon: Node, food: String) -> void:
	if not is_instance_valid(pokemon):
		return
	var species_key := str(pokemon.species)
	var species_name := str(pokemon.display_name)
	if not FollowingPokemon.try_befriend(food):
		var lost := " (The %s is gone.)" % food if FollowingPokemon.CONSUME_ON_FAIL else ""
		show_interactable_message("%s sniffed the %s... but it isn't interested.%s" % [species_name, food, lost])
		return
	var line := "%s gobbled up the %s! %s wants to come with you!" % [species_name, food, species_name]
	# BEDS (user 2026-11-26): a follower that can't go home would leave for good - ask first.
	var warning := PokemonHome.new_partner_warning()
	if warning != "":
		_set_pokemon_frozen(pokemon, true)
		SoundManagerScript.play_cry(species_key, SoundManagerScript.INTERACT_CRY_PITCH, true)
		show_cutscene_choice("%s\n%s Take %s with you?" % [line, warning, species_name], {},
				func(): _take_new_partner(pokemon, line),
				func():
					_set_pokemon_frozen(pokemon, false)
					show_interactable_message("%s watched you go, then wandered off." % species_name))
		return
	_take_new_partner(pokemon, line)


## A wild Pokémon becomes your follower; `line` is what the box says (the old follower's
## fate is added).
func _take_new_partner(pokemon: Node, line: String) -> void:
	if not is_instance_valid(pokemon):
		_hide_message()
		return
	_set_pokemon_frozen(pokemon, false)
	var species_key := str(pokemon.species)
	var at: Vector2 = (pokemon as Node2D).global_position
	SoundManagerScript.play_cry(species_key, SoundManagerScript.BEFRIEND_CRY_PITCH, true)
	var was_shiny := bool(pokemon.get("shiny"))
	if pokemon.has_method("despawn"):
		pokemon.despawn()
	var old := FollowingPokemon.befriend(species_key, at, was_shiny)
	if old != "":
		line += "\n" + PokemonHome.old_follower_note(old)
	show_interactable_message(line)


## DEBUG SUPER FOOD: Space/click/A while standing on any Pokémon. It holds still (all its
## processing paused) while you answer; No lets it carry on exactly where it was.
func offer_super_food(pokemon: OverworldPokemon) -> void:
	if message_panel.visible or _validation_popup_active or cutscene_active:
		return
	if not FollowingPokemon.capturable(pokemon):
		return
	_set_pokemon_frozen(pokemon, true)
	current_pokemon = pokemon
	_face_player_toward_actor(pokemon)
	SoundManagerScript.play_cry(pokemon.species, SoundManagerScript.INTERACT_CRY_PITCH, true)
	var warning := PokemonHome.new_partner_warning()   # BEDS: the old follower would leave
	show_cutscene_choice("%s!\nUse your %s to make it your partner?%s" % [pokemon.display_name,
			FollowingPokemon.SUPER_FOOD, ("\n" + warning) if warning != "" else ""],
			{}, func(): _capture_with_super_food(pokemon),
			func(): _set_pokemon_frozen(pokemon, false))


func _set_pokemon_frozen(pokemon: Node, frozen: bool) -> void:
	if is_instance_valid(pokemon):
		pokemon.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT


func _capture_with_super_food(pokemon: OverworldPokemon) -> void:
	if not is_instance_valid(pokemon):
		return
	var species_key := pokemon.species
	var species_name := pokemon.display_name
	var at := pokemon.global_position
	FollowingPokemon.try_befriend(FollowingPokemon.SUPER_FOOD)
	GameState.record_pokemon_met(species_key)
	SoundManagerScript.play_cry(species_key, SoundManagerScript.BEFRIEND_CRY_PITCH, true)
	# despawn() takes everything it carries with it (glow, shadow, bubble) and tells the
	# spawner the spot is free; the follower is a brand-new node.
	pokemon.process_mode = Node.PROCESS_MODE_INHERIT
	var was_shiny := pokemon.shiny
	pokemon.despawn()
	var old := FollowingPokemon.befriend(species_key, at, was_shiny)
	var line := "%s gobbled up the %s! %s is now following you!" % [species_name, FollowingPokemon.SUPER_FOOD, species_name]
	if old != "":
		line += "\n" + PokemonHome.old_follower_note(old)
	show_interactable_message(line)


# ============================================================
# YOUR POKÉMON - the action menu
# ============================================================
# Space / A / a click on your follower, or on one living in the house, opens the box with
# its name (nickname) and overworld portrait on the pill, and a short list docked to the
# box's top-right corner (MessageActionMenu). What is on the list depends on where it is:
#
#   following you, out and about   PET  FEED  RENAME  SEND HOME  SAY GOODBYE  CANCEL
#   following you, in the house    PET  FEED  RENAME  STAY HOME  SAY GOODBYE  CANCEL
#   living at home (inactive)      FOLLOW ME  PET  FEED  RENAME  SAY GOODBYE  CANCEL
#
#   SEND HOME / STAY HOME  it stops following and lives in the house (a bed only matters at bedtime)
#   FOLLOW ME              it swaps places with your follower, who goes home
#   SAY GOODBYE            asks first; Yes = back to the wild, nickname and flags with it
#   No to the Say Goodbye question, or Escape on the rename keyboard, comes back to the list.

## TWEAKABLE: the labels (the theme upper-cases them, like every button).
const POKEMON_MENU_LABELS := {
	"follow": "Follow me", "pet": "Pet", "feed": "Feed", "rename": "Rename",
	"send_home": "Send home", "stay": "Stay home", "dismiss": "Say goodbye", "cancel": "Cancel",
	"evolve": "Evolve",
}
## TWEAKABLE: the cry pitch when you pet or feed it (1.0 = its normal cry; higher = happier).
const PET_CRY_PITCH := 1.15
## TWEAKABLE: the double hop when it is petted or fed - height (its own pixels) and time per half-hop.
const PET_HOP_PX := 4.0
const PET_HOP_TIME := 0.09
## TWEAKABLE: the cry when a level 0-1 Pokémon refuses a pet (lower = grumpier).
const PET_SNAP_CRY_PITCH := 0.85
## The pet's chance and lines are in PokemonAffection (PET CHANCE / PET_LINES).


func _pokemon_menu_items(pokemon: Node) -> Array:
	var ids: Array
	if pokemon is PokemonHomeWanderer:
		ids = ["follow", "pet", "feed", "rename", "dismiss", "cancel"]
	elif PokemonHome.in_house(_map_scene_path):
		ids = ["pet", "feed", "rename", "stay", "dismiss", "cancel"]
	else:
		ids = ["pet", "feed", "rename", "send_home", "dismiss", "cancel"]
	var items: Array = []
	for id in ids:
		var item := {"id": id, "label": POKEMON_MENU_LABELS[id]}
		# BEDS (user 2026-11-26): SEND HOME is greyed out until it has been to your house
		# (choosing it still explains why).
		if id == "send_home" and not PokemonHome.has_visited_home(PokemonHome.id_of(pokemon)):
			item["disabled"] = true
		# BELLY (2026-12-01): FEED is greyed out until its belly is down to 75% (choosing it
		# still says it isn't hungry).
		if id == "feed" and not PokemonCare.can_eat(PokemonHome.id_of(pokemon)):
			item["disabled"] = true
		items.append(item)
	# EVOLUTION (2026-12-01): a hidden last row, only while an evolution is possible right now
	# (PokemonEvolution.ready_targets: the CSV rules). Rainbow letters in a little wave.
	if not PokemonEvolution.is_busy() and not PokemonEvolution.ready_targets(PokemonHome.id_of(pokemon)).is_empty():
		items.append({"id": "evolve", "label": POKEMON_MENU_LABELS["evolve"], "rainbow": true})
	return items


## Opens (or re-opens: after a No, or a cancelled rename) the action list for `pokemon`,
## with the `start_id` row highlighted.
func _open_pokemon_menu(pokemon: Node, start_id: String = "") -> void:
	if not is_instance_valid(pokemon):
		_hide_message()
		return
	current_pokemon = pokemon
	pokemon.pause_and_face(_player.global_position)
	pokemon_speaker = {}
	_pending_ok_action = Callable()
	_pending_confirm_yes = Callable()
	_pending_confirm_no = Callable()
	var items := _pokemon_menu_items(pokemon)
	var start := 0
	for i in items.size():
		if str(items[i]["id"]) == start_id:
			start = i
	# AFFECTION: a fresh talk (not a return to the list) gets its level's reaction and line -
	# or, asleep, it wakes up (with its level's wake-up line); or a level up waiting to be told.
	var text: String = pokemon.cry_text()
	var my_id := PokemonHome.id_of(pokemon)
	if start_id == "":
		PokemonAffection.credit_hours()
		var lvl := PokemonAffection.level(my_id)
		var poke_name := str(pokemon.display_name)
		if _is_asleep(pokemon):
			(pokemon as PokemonHomeWanderer).wake_up()
			pokemon.pause_and_face(_player.global_position)
			text = PokemonAffection.wake_line(lvl, poke_name)
		else:
			# CARE (PokemonCare): hunger, needing sleep, being ignored, getting sleepy - in that
			# order - beat the level-up line (the watch shows that once the box closes) and the
			# level's own talk line.
			PokemonCare.credit_hunger()
			text = PokemonCare.care_line(my_id, poke_name, pokemon is PokemonFollower)
			if text == "":
				text = PokemonCare.take_level_up_line(my_id)
			if text == "":
				text = PokemonAffection.talk_line(my_id, poke_name)
		PokemonCare.note_talked_to(my_id)
		PokemonAffection.react(pokemon as OverworldPokemon, lvl, _player.global_position)
	_show_message_with_menu(text, items, start,
			func(id: String) -> void: _on_pokemon_menu_choice(pokemon, id))
	show_affection_hearts(my_id)


## The box with a docked action list. `on_choose(id)` runs with the list gone and the box
## still up, so the next line swaps in place. CANCEL / Escape / B close the box.
func _show_message_with_menu(text: String, items: Array, start: int, on_choose: Callable) -> void:
	_hide_modifiers_box()
	_close_action_menu()
	text = await _emote_prelude(text)
	_apply_actor_chips()
	message_panel.set_mode("menu")          # neither OK nor Yes/No: the list answers
	message_panel.show_advance_caret(false)
	message_panel.set_body_text(text)
	message_panel.visible = true
	_player.can_move = false
	var menu := MessageActionMenu.open(message_panel, items, start)
	_action_menu = menu
	menu.chosen.connect(func(id: String) -> void:
		_action_menu = null
		if id == "cancel":
			_hide_message()
			return
		on_choose.call(id))
	menu.cancelled.connect(func() -> void:
		_action_menu = null
		_hide_message())


func _on_pokemon_menu_choice(pokemon: Node, id: String) -> void:
	if not is_instance_valid(pokemon):
		_hide_message()
		return
	match id:
		"pet":       _pet_pokemon(pokemon)
		"feed":      _feed_pokemon(pokemon)
		"rename":    _rename_pokemon(pokemon)
		"send_home": _send_follower_to_house(pokemon)
		"stay":      _leave_follower_home(pokemon)
		"follow":    _take_home_pokemon_out(pokemon)
		"dismiss":   _confirm_dismiss_pokemon(pokemon)
		"evolve":    offer_evolution(PokemonHome.id_of(pokemon), [], pokemon)
		_:           _hide_message()


## A line about your Pokémon with ITS name and portrait on the pill, swapped into the box in
## place (or opening it). The name is handed in because the line can come after it has gone.
## `portrait`: a sheet path taken earlier, for a Pokemon whose flags (shiny) are already gone.
func _pokemon_say(species_key: String, poke_name: String, text: String, on_ok: Callable = Callable(),
		portrait: String = "") -> void:
	pokemon_speaker = {"name": poke_name,
			"portrait": portrait if portrait != "" else PokemonHome.portrait_path(species_key)}
	_pending_ok_action = on_ok
	_show_message_with_ok(text)


func _is_asleep(pokemon: Node) -> bool:
	return pokemon is PokemonHomeWanderer and (pokemon as PokemonHomeWanderer).asleep


## Two quick hops - happy.
func _happy_hop(pokemon: Node) -> void:
	if not (pokemon is OverworldPokemon) or (pokemon as OverworldPokemon).sprite == null or UITheme.motion_reduced():
		return
	PokemonAffection.hop(pokemon as OverworldPokemon, 2, PET_HOP_PX, PET_HOP_TIME)


func _pet_pokemon(pokemon: Node) -> void:
	var species_key := PokemonHome.id_of(pokemon)   # its ID ("..#2")
	var poke_name := str(pokemon.display_name)
	if _is_asleep(pokemon):
		# Not a try: no chance rolled, no timer restarted, no affection.
		_pokemon_say(species_key, poke_name, "You give %s a gentle pat. It's fast asleep..." % poke_name)
		return
	PokemonAffection.credit_hours()   # its level right now, hours following included
	var before := PokemonAffection.points(species_key)
	var result := PokemonAffection.try_pet(species_key)
	var lvl := int(result["level"])
	var band := PokemonAffection.pet_band(lvl)
	var poke := pokemon as OverworldPokemon
	var species := PokemonHome.species_of(species_key)
	if bool(result["ok"]):
		# 0-1 puts up with it, 2-3 doesn't mind, 4-5 a hop, 6-7 a double hop and hearts.
		SoundManagerScript.play_cry(species, PET_CRY_PITCH if band >= 2 else 1.0, true)
		if poke != null and poke.sprite != null:
			if band == 3:
				PokemonAffection._hearts(poke, PokemonAffection.HEARTS[6])
			if band >= 2 and not UITheme.motion_reduced():
				PokemonAffection.hop(poke, 1 if band == 2 else 2, PET_HOP_PX, PET_HOP_TIME)
	else:
		# 0-1 snaps and turns away, 2-3 turns away for a moment, 4-5 just isn't in the mood.
		if band == 0:
			SoundManagerScript.play_cry(species, PET_SNAP_CRY_PITCH, true)
		if band <= 1 and poke != null and is_instance_valid(_player):
			PokemonAffection.react(poke, band, _player.global_position)
	_pokemon_say(species_key, poke_name, PokemonAffection.pet_line(lvl, bool(result["ok"]), poke_name))
	show_affection_hearts(species_key, before)


## TWEAKABLE FEED lines (%s = its name; the food is the second %s where there is one).
const FEED_ASK_LINE := "What will you give %s to eat?"
const FEED_NOT_HUNGRY_LINE := "%s isn't hungry right now."
const FEED_NOTHING_LINE := "You don't have anything %s likes to eat.\nIt likes: %s"
const FEED_MORE_LINE := "%s gobbled up the %s! It could eat some more."
const FEED_FULL_LINE := "%s gobbled up the %s! It's completely full now."
const FEED_RAN_OUT_LINE := "%s gobbled up the %s! It could still eat more, but you've nothing else it likes."


## FEED (BELLY, 2026-12-01): only once its belly is down to PokemonCare.EAT_AT (75%). The list
## shows ONLY the foods in your bag it eats (its Food rule, bait or seed) with how many you
## have; each pick eats one, and the list stays up until it's full, you run out, or you
## cancel. `line` = the box text (mid-meal: what it just ate), `start_food` = the row to
## highlight.
func _feed_pokemon(pokemon: Node, line: String = "", start_food: String = "") -> void:
	var species_key := PokemonHome.id_of(pokemon)   # its ID ("..#2")
	var poke_name := str(pokemon.display_name)
	var mid_meal := line != ""
	if not mid_meal and _is_asleep(pokemon):
		_pokemon_say(species_key, poke_name, "%s is fast asleep. Best let it rest." % poke_name)
		return
	var species := PokemonHome.species_of(species_key)
	PokemonCare.credit_hunger()
	if not mid_meal and not PokemonCare.can_eat(species_key):
		_pokemon_say(species_key, poke_name, FEED_NOT_HUNGRY_LINE % poke_name)
		show_affection_hearts(species_key)
		return
	var foods := FollowingPokemon.meals_in_bag(species)
	if foods.is_empty():
		_pokemon_say(species_key, poke_name, FEED_NOTHING_LINE % [poke_name, _likes_text(species)])
		show_affection_hearts(species_key)
		return
	var items: Array = []
	var start := 0
	for food in foods:
		if str(food) == start_food:
			start = items.size()
		items.append({"id": "food:" + str(food), "label": "%s x%d" % [food, GameState.food_count(str(food))]})
	items.append({"id": "cancel", "label": POKEMON_MENU_LABELS["cancel"]})
	pokemon_speaker = {"name": poke_name, "portrait": PokemonHome.portrait_path(species_key)}
	_show_message_with_menu(line if mid_meal else FEED_ASK_LINE % poke_name, items, start,
			func(id: String) -> void: _feed_with(pokemon, id.trim_prefix("food:")))
	show_affection_hearts(species_key)


## What it eats, for "It likes: ..." - the Food rule, then its bait / seed.
func _likes_text(species: String) -> String:
	var parts: Array = []
	for part in [PokemonPrefs.food_of(species), PokemonPrefs.bait_of(species), PokemonPrefs.seed_of(species)]:
		if str(part) != "":
			parts.append(str(part))
	return " / ".join(PackedStringArray(parts))


## It eats one `food` from the bag (PokemonCare.feed: belly + affection for its Quality).
func _feed_with(pokemon: Node, food: String) -> void:
	if not is_instance_valid(pokemon):
		_hide_message()
		return
	var species_key := PokemonHome.id_of(pokemon)
	var poke_name := str(pokemon.display_name)
	if not GameState.use_food(food):
		_feed_pokemon(pokemon, FEED_ASK_LINE % poke_name)
		return
	GameState.bump_pokemon_flag(species_key, "meals")
	var before := PokemonAffection.points(species_key)
	var result := PokemonCare.feed(species_key, food)
	if pokemon is OverworldPokemon:
		(pokemon as OverworldPokemon).set_unhappy(PokemonCare.is_unhappy(species_key))
	SoundManagerScript.play_cry(PokemonHome.species_of(species_key), PET_CRY_PITCH, true)
	_happy_hop(pokemon)
	if bool(result["full"]):
		_pokemon_say(species_key, poke_name, FEED_FULL_LINE % [poke_name, food])
	elif FollowingPokemon.meals_in_bag(PokemonHome.species_of(species_key)).is_empty():
		_pokemon_say(species_key, poke_name, FEED_RAN_OUT_LINE % [poke_name, food])
	else:
		_feed_pokemon(pokemon, FEED_MORE_LINE % [poke_name, food], food)
	show_affection_hearts(species_key, before)


## The on-screen keyboard, the same one the trainer name uses. The box steps aside while it
## is up. Done with nothing typed (or its species name) takes the nickname away again.
func _rename_pokemon(pokemon: Node) -> void:
	var species_key := PokemonHome.id_of(pokemon)   # its ID ("..#2")
	var old_name := str(pokemon.display_name)
	var species_name := OverworldPokemonData.display_name(PokemonHome.species_of(species_key))
	# The keyboard writes into a LineEdit; this one is never seen (the keyboard has its own preview).
	var field := LineEdit.new()
	field.max_length = PokemonHome.NICKNAME_MAX
	field.text = old_name
	field.placeholder_text = species_name
	field.modulate.a = 0.0
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.focus_mode = Control.FOCUS_NONE
	field.position = Vector2(-4000, -4000)
	_ui_layer.add_child(field)
	message_panel.visible = false
	_renaming = true
	var kb := OnScreenKeyboard.open(field, {"title": "Rename %s" % old_name, "submit": false, "replace": true})
	var submitted := false
	if kb != null:
		submitted = await kb.finished
	var typed := field.text
	field.queue_free()
	# One frame, so the Enter / Escape that closed the keyboard is not also read by the box.
	await get_tree().process_frame
	_renaming = false
	if not is_instance_valid(pokemon):
		_hide_message()
		return
	if not submitted:
		_open_pokemon_menu(pokemon, "rename")
		return
	var nick := PokemonHome.clean_nickname(typed)
	GameState.set_pokemon_nickname(species_key, "" if nick == species_name else nick)
	var new_name := PokemonHome.name_of(species_key)
	pokemon.display_name = new_name
	if new_name == old_name:
		_open_pokemon_menu(pokemon, "rename")
		return
	SoundManagerScript.play_cry(PokemonHome.species_of(species_key), PET_CRY_PITCH, true)
	_happy_hop(pokemon)
	var line := ("%s is called %s again." % [old_name, new_name]) if new_name == species_name \
			else ("%s will now be known as %s!" % [old_name, new_name])
	_pokemon_say(species_key, new_name, line)


## SEND HOME (out and about): it stops following and heads back to the house.
func _send_follower_to_house(follower: Node) -> void:
	var species_key := PokemonHome.id_of(follower)   # its ID ("..#2")
	var poke_name := str(follower.display_name)
	# BEDS: only if it knows the way and a bed is free.
	var why := PokemonHome.cant_go_home_line(PokemonHome.cant_go_home_reason(), poke_name)
	if why != "":
		_pokemon_say(species_key, poke_name, why)
		return
	PokemonHome.leave_at_home()
	(follower as OverworldPokemon).despawn()
	_pokemon_say(species_key, poke_name, "%s headed back to your house. It'll be waiting for you there!" % poke_name)


## STAY HOME (in the house): off your heels and living in the house (pottering about, or on
## its bed / in its tank -- PokemonHome.refresh_house decides).
func _leave_follower_home(follower: Node) -> void:
	var species_key := PokemonHome.id_of(follower)   # its ID ("..#2")
	var poke_name := str(follower.display_name)
	# BEDS (user 2026-11-26): no free bed, no staying.
	PokemonHome.note_in_house(species_key)
	var why := PokemonHome.cant_go_home_line(PokemonHome.cant_go_home_reason(), poke_name)
	if why != "":
		_pokemon_say(species_key, poke_name, why)
		return
	PokemonHome.leave_at_home()
	(follower as OverworldPokemon).despawn()
	PokemonHome.refresh_house(_player.get_parent())
	var bed := PokemonHome.bed_of(species_key)
	var line := "%s settled in at home." % poke_name
	if PokemonHome.sleeps_on_player_bed(species_key):
		line = "%s settled in at home. It'll curl up at the foot of your bed tonight." % poke_name
	elif bed >= 0 and PokemonHome.is_water_bed(str(PokemonHome.slots()[bed])):
		line = "%s is swimming happily in the %s upstairs." % [poke_name, str(PokemonHome.slots()[bed])]
	elif PokemonCare.is_sleep_time(species_key):
		line = "%s gratefully trotted off to bed for a sleep." % poke_name   # SLEEP: its bedtime
	_pokemon_say(species_key, poke_name, line)


## FOLLOW ME (a Pokémon living at home): it swaps places with your follower.
func _take_home_pokemon_out(pokemon: Node) -> void:
	var species_key := PokemonHome.id_of(pokemon)   # its ID ("..#2")
	var poke_name := str(pokemon.display_name)
	# BEDS: your follower takes its place at home - if there's a bed left for it once this one
	# moves out. If not, ask first: it would go back to the wild.
	var warning := PokemonHome.new_partner_warning(species_key)
	if warning != "":
		pokemon_speaker = {}
		_pending_ok_action = Callable()
		_show_message_with_choices("Take %s with you?\n%s" % [poke_name, warning])
		_pending_confirm_yes = func() -> void: _swap_in_home_pokemon(pokemon, species_key, poke_name)
		_pending_confirm_no = func() -> void: _open_pokemon_menu(pokemon, "follow")
		return
	_swap_in_home_pokemon(pokemon, species_key, poke_name)


func _swap_in_home_pokemon(pokemon: Node, species_key: String, poke_name: String) -> void:
	if not is_instance_valid(pokemon):
		_hide_message()
		return
	var at: Vector2 = (pokemon as Node2D).global_position
	(pokemon as OverworldPokemon).despawn()
	var old := FollowingPokemon.take_out(species_key, at)
	var line := "%s is coming with you!" % poke_name
	if old != "":
		line += "\n" + PokemonHome.old_follower_note(old)
	_pokemon_say(species_key, poke_name, line)


# ============================================================
# EVOLVE (2026-12-01) -- the EVOLVE row, and the bag's USE
# ============================================================
# One evolution possible: straight to the question. Several (a split line with the items for
# more than one branch): the EvolutionChooser's glass cards over the map first, only the
# possible ones, then the question for the one picked:
#   "Use Water Stone and allow Spike to evolve into Vaporeon?"   (an item is used up)
#   "Allow Spike to evolve into Umbreon?"                          (no item)
# Yes: the item goes and the evolution plays (PokemonEvolution.start_now). No, Escape or B on
# the cards: the box closes, back to the map as normal.

## TWEAKABLE: the lines.
## GROUP EVOLUTION confirm: the one you spoke to, the others, what they become.
const EVO_GROUP_LINE := "Allow %s to join together with %s and evolve into %s?"
const EVO_CHOOSE_LINE := "How do you want to try and evolve %s?"
const EVO_ALLOW_LINE := "Allow %s to evolve into %s?"
const EVO_USE_LINE := "Use %s and allow %s to evolve into %s?"


## `id` is your Pokémon; `options` PokemonEvolution.ready_targets() entries (empty = work them
## out now); `pokemon` its node on the map if there is one (it stops and faces you).
func offer_evolution(id: String, options: Array = [], pokemon: Node = null) -> void:
	if message_panel == null or id == "" or PokemonEvolution.is_busy():
		return
	if options.is_empty():
		options = PokemonEvolution.ready_targets(id)
	if options.is_empty():
		_hide_message()
		return
	if pokemon == null:
		pokemon = PokemonEvolution._node_for(get_tree(), id)
	if pokemon != null and is_instance_valid(pokemon) and _player != null:
		current_pokemon = pokemon
		pokemon.pause_and_face(_player.global_position)
	_pending_ok_action = Callable()
	_pending_confirm_yes = Callable()
	_pending_confirm_no = Callable()
	if options.size() == 1:
		_confirm_evolution(id, options[0])
		return
	pokemon_speaker = {"name": PokemonHome.name_of(id), "portrait": PokemonHome.portrait_path(id)}
	_hide_modifiers_box()
	_close_action_menu()
	_apply_actor_chips()
	message_panel.set_mode("menu")          # the cards answer, like the action list
	message_panel.show_advance_caret(false)
	message_panel.set_body_text(EVO_CHOOSE_LINE % PokemonHome.name_of(id))
	message_panel.visible = true
	_player.can_move = false
	var views: Array = []
	for opt in options:
		views.append(_evo_option_view(opt))
	var chooser := EvolutionChooser.open(message_panel, views, id)
	_action_menu = chooser
	chooser.chosen.connect(func(index: String) -> void:
		_action_menu = null
		_confirm_evolution(id, options[int(index)]))
	chooser.cancelled.connect(func() -> void:
		_action_menu = null
		_hide_message())


## A card's label for one option: the item ("Use Water Stone" + its icon), else what the rule
## asks for (a heart + "Affection", "Battle wins", the time of day).
func _evo_option_view(opt: Dictionary) -> Dictionary:
	var view := opt.duplicate()
	var item := str(opt.get("item", ""))
	if item != "":
		view["label"] = "Use " + EvoItems.label(item)
		view["kind"] = "item"
		return view
	var rule := PokemonEvolution.rule_for(str(opt.get("into", "")))
	if int(rule["group"]) > 1:
		view["label"] = "Together"
		view["kind"] = ""
	elif str(rule["with"]) != "":
		view["label"] = "With " + str(rule["with"])
		view["kind"] = ""
	elif int(rule["fish"]) > 0:
		view["label"] = "Fish caught"
		view["kind"] = ""
	elif int(rule["affection"]) > 0:
		view["label"] = "Affection"
		view["kind"] = "heart"
	elif int(rule["wins"]) > 0:
		view["label"] = "Battle wins"
		view["kind"] = ""
	elif not (rule["times"] as Array).is_empty():
		view["label"] = str(rule["times"][0]) if (rule["times"] as Array).size() == 1 				else " / ".join(PackedStringArray(rule["times"]))
		view["kind"] = ""
	else:
		view["label"] = "Evolve"
		view["kind"] = ""
	return view


func _confirm_evolution(id: String, opt: Dictionary) -> void:
	var into := str(opt.get("into", ""))
	var item := str(opt.get("item", ""))
	var nick := PokemonHome.name_of(id)
	var into_name := OverworldPokemonData.display_name(into)
	pokemon_speaker = {"name": nick, "portrait": PokemonHome.portrait_path(id)}
	var ask := EVO_USE_LINE % [EvoItems.label(item), nick, into_name] if item != "" 			else EVO_ALLOW_LINE % [nick, into_name]
	# GROUP EVOLUTION: say who it merges with.
	var group_n := int(PokemonEvolution.rule_for(into)["group"])
	if group_n > 1:
		var partners := PokemonEvolution.group_partners(id, group_n)
		var named: Array = partners.filter(func(o: Variant) -> bool: return GameState.get_pokemon_nickname(str(o)) != "")
		var others := " and ".join(PackedStringArray(partners.map(func(o: Variant) -> String: return PokemonHome.name_of(str(o))))) 				if not named.is_empty() else ("the other " + OverworldPokemonData.display_name(id) if partners.size() == 1 				else "the other %d %s" % [partners.size(), OverworldPokemonData.display_name(id)])
		ask = EVO_GROUP_LINE % [nick, others, into_name]
	_show_message_with_choices(ask)
	_pending_confirm_yes = func() -> void:
		var map_root: Node = _player.get_parent() if _player != null else null
		PokemonEvolution.start_now(map_root, id, into, item)
	_pending_confirm_no = func() -> void: pass   # the box has closed: back to the map


## SAY GOODBYE asks first. No comes back to the list.
func _confirm_dismiss_pokemon(pokemon: Node) -> void:
	var species_key := PokemonHome.id_of(pokemon)   # its ID ("..#2")
	var poke_name := str(pokemon.display_name)
	pokemon_speaker = {}
	_pending_ok_action = Callable()
	_show_message_with_choices("Say goodbye to %s?\nIt will go back to the wild." % poke_name)
	_pending_confirm_yes = func() -> void: _dismiss_pokemon(pokemon, species_key, poke_name)
	_pending_confirm_no = func() -> void: _open_pokemon_menu(pokemon, "dismiss")


func _dismiss_pokemon(pokemon: Node, species_key: String, poke_name: String) -> void:
	var was_home := species_key in PokemonHome.home_pokemon()
	# Said BEFORE release(): the portrait reads its flags (shiny), which release() clears.
	_pokemon_say(species_key, poke_name, "%s went back to the wild. Bye for now!" % poke_name)
	PokemonHome.release(species_key)
	if is_instance_valid(pokemon):
		(pokemon as OverworldPokemon).despawn()
	# A bed it held may now go to someone else.
	if was_home and PokemonHome.in_house(_map_scene_path):
		PokemonHome.refresh_house(_player.get_parent())


## THE BED (Player_House_Upstairs, at night). Beds only matter now: every Pokémon with no
## bed in your room -- your follower too -- is named, and going to sleep anyway means they
## leave while you sleep. Everyone with a bed goes to it (the bedroom's _do_sleep).
func confirm_sleep(do_sleep: Callable) -> void:
	if message_panel == null or message_panel.visible:
		return
	var prompt := GameState.sleep_prompt_text()
	var homeless := PokemonHome.homeless_at_bedtime()
	player_speaking = true   # ISSUE #514: "Should I go to sleep now?" is the player's own question
	if homeless.is_empty():
		show_interactable_confirm(prompt, do_sleep)
		return
	var names := PokemonHome.names_text(homeless)
	var has := "has" if homeless.size() == 1 else "have"
	var they := "it" if homeless.size() == 1 else "they"
	show_interactable_confirm(("%s %s no bed in my room, so %s'll leave while I sleep.
%s")
			% [names, has, they, prompt], func():
		var follower_left := GameState.get_follower() in homeless
		for species_key in homeless:
			PokemonHome.release(str(species_key))
		if follower_left and _player != null:
			for node in get_tree().get_nodes_in_group(PokemonFollower.GROUP):
				(node as OverworldPokemon).despawn()
		do_sleep.call())

func _on_player_npc_interact(npc: Node):
	if message_panel.visible or _validation_popup_active:
		return
	CafeBreakfastCutscene.note_npc_talk()
	RegistrationReminders.note_npc_talk()
	# An NPC whose talk is a cutscene (Ellie / Alexander queuing at the Town Hall on morning 3):
	# the map's script registered a handler by name, and it takes over.
	var npc_override: Callable = npc_interact_overrides.get(str(npc.npc_name), Callable())
	if npc_override.is_valid():
		if cutscene_active:
			return
		npc.pause_and_face(_player.global_position)
		_face_player_toward_actor(npc)
		npc_override.call(npc)
		return
	current_npc = npc

	npc.pause_and_face(_player.global_position)
	# ISSUE #58: the player also turns to face the NPC being talked to.
	_face_player_toward_actor(npc)

	# Olly / Alexander at the Fish Shop: their own milestone conversation, which ends in
	# the usual Yes/No into the shop (FishShopDialogue).
	if npc.npc_type == "shop" and FishShopDialogue.is_keeper(npc.npc_name):
		npc.refresh_bubble()
		_run_npc_steps(FishShopDialogue.build(npc.npc_name), 0)
		return

	# Shop NPC: delegate entirely to its own state machine
	if npc.npc_type == "shop" and npc.has_method("on_interact"):
		npc.refresh_bubble()
		var handled = npc.on_interact()
		if handled:
			return
		# on_interact() returned false → open pack purchase
		_show_message_with_choices(npc.meet_text)
		return

	# Fishing Captain: the Deep Ocean trip, permit holders only.
	if npc.npc_type == "fishing_captain":
		npc.mark_as_met()
		npc.refresh_bubble()
		if _map_scene_path == DEEP_OCEAN_SCENE:
			_show_message_with_choices(FISHING_CAPTAIN_RETURN_ASK)
		elif GameState.has_item(DEEP_OCEAN_PERMIT):
			_show_message_with_choices(FISHING_CAPTAIN_ASK)
		else:
			_show_message_with_ok(npc.meet_text)
		return

	# Juice vendor: tiered coin lottery, $50/cup ($25 after all 3 coins won)
	if npc.npc_type == "juice_vendor":
		npc.refresh_bubble()
		_show_message_with_choices(_juice_greeting_text())   # ISSUE #122: cash chip comes with it
		return

	# Coin flipper: $50 for five simultaneous flips, five heads wins the prize coin.
	# Once the prize is won the game is over for good and the Yes/No offer is
	# replaced by a flat refusal — read has_been_met() BEFORE marking, or the
	# first-ever greeting would already count as a repeat.
	if npc.npc_type == "coin_flipper":
		var seen_before: bool = npc.has_been_met() and npc.repeat_text != ""
		npc.mark_as_met()
		npc.refresh_bubble()
		if _coinflip_already_won():
			_show_message_with_ok(COINFLIP_DONE_MSG)
		else:
			_show_message_with_choices(npc.repeat_text if seen_before else npc.meet_text)
		return

	# Town Hall Receptionist: the $50 registration that grants the TCG Tracker App. Read
	# has_been_met() BEFORE marking, as the coin flipper does.
	if npc.npc_type == "registrar":
		# Before registration opens: closed, and not marked as met (day 3 gets the full greeting).
		if GameState.get_date() < REGISTRATION_OPEN_DAY:
			var closed_steps: Array = [{"text": REGISTRAR_CLOSED}]
			var days_left: int = REGISTRATION_OPEN_DAY - GameState.get_date()
			closed_steps.append({"text": REGISTRAR_CLOSED_TOMORROW if days_left == 1 else REGISTRAR_CLOSED_LATER})
			_run_npc_steps(closed_steps, 0)
			return
		# Morning 3, before the queue scene with Ellie and Alexander: back of the line, please.
		if TownHallTrioCutscene.is_pending():
			_run_npc_steps([{"text": TownHallTrioCutscene.DESK_QUEUE_LINE}], 0)
			return
		# A rank-up reward waiting (League.pending_rank_rewards): hand it over before anything else.
		if GameState.has_item(TRACKER_ITEM):
			var pending_rewards: Array = League.pending_rank_rewards()
			if not pending_rewards.is_empty():
				npc.mark_as_met()
				_claim_league_rank_rewards(pending_rewards)
				return
			GameState.league_set_rank_claimed(GameState.league_rank())   # ranks with no reward set count as claimed
		var registrar_seen: bool = npc.has_been_met()
		npc.mark_as_met()
		npc.refresh_bubble()
		var steps: Array = []
		if _club_membership_on_offer():
			for line in CLUB_PITCH:
				steps.append({"text": line})
			steps.append({"text": CLUB_ASK, "ask": true})
		elif GameState.has_item(TRACKER_ITEM) and GameState.has_flag(GameState.TOWN_HALL_CLUB_FLAG):
			steps.append({"text": CLUB_MEMBER_REPEAT})
		elif GameState.has_item(TRACKER_ITEM) and GameState.get_date() > ELDER_CHALLENGE_LAST_DAY \
				and GameState.card_elders_beaten() == GameState.CARD_ELDERS.size():
			for line in REGISTRAR_ELDERS_ENDED:
				steps.append({"text": line})
		elif GameState.has_item(TRACKER_ITEM):
			for line in REGISTRAR_DONE:
				steps.append({"text": line})
		elif registrar_seen:
			steps.append({"text": REGISTRAR_REPEAT, "ask": true})
		else:
			for line in REGISTRAR_MEET:
				steps.append({"text": line})
			steps.append({"text": REGISTRAR_ASK, "ask": true})
		_run_npc_steps(steps, 0)
		return

	# Gym Challenge Reception: the $100 entry fee, taken only on sight of the Medal of Elders.
	if npc.npc_type == "gym_registrar":
		npc.mark_as_met()
		npc.refresh_bubble()
		var gym_steps: Array = []
		if GameState.has_flag(GameState.GYM_CHALLENGE_ENTRY_FLAG):
			gym_steps.append({"text": GYM_ENTRY_DONE})
		elif not GameState.has_item(GameState.MEDAL_OF_ELDERS_ITEM):
			for line in GYM_ENTRY_NO_MEDAL:
				gym_steps.append({"text": line})
		else:
			for line in GYM_ENTRY_PITCH:
				gym_steps.append({"text": line})
			gym_steps.append({"text": GYM_ENTRY_ASK, "ask": true})
		_run_npc_steps(gym_steps, 0)
		return

	# Card buyer: buys every copy of a card beyond the fourth, priced by rarity. The pitch
	# is a plain Yes/No; everything else happens on his own screen (Bulk_Sell_Shop).
	if npc.npc_type == "card_buyer":
		var buyer_seen: bool = npc.has_been_met() and npc.repeat_text != ""
		npc.mark_as_met()
		npc.refresh_bubble()
		_show_message_with_choices(npc.repeat_text if buyer_seen else npc.meet_text)
		return

	# Mr.Debug (Celeste Harbour): his line, then a Yes/No into the DEL debug menu. When
	# DebugMode won't let a release build in (RELEASE_ENTRY_ALLOWED off) he only says his line.
	if npc.npc_type == "debug_menu":
		npc.mark_as_met()
		npc.refresh_bubble()
		var debug_steps: Array = [{"text": npc.meet_text}]
		if DebugMode.can_enter():
			debug_steps.append({"text": MR_DEBUG_ASK, "ask": true})
		_run_npc_steps(debug_steps, 0)
		return

	# Theme Deck Man (Town Hall upstairs): a Yes/No, then the theme deck battle picker.
	if npc.npc_type == "theme_deck_battler":
		var tdm_seen: bool = npc.has_been_met() and npc.repeat_text != ""
		npc.mark_as_met()
		npc.refresh_bubble()
		_show_message_with_choices(npc.repeat_text if tdm_seen else npc.meet_text)
		return

	# Weighed pack seller: discounted packs with the rare slot swapped for an uncommon. Same
	# shape as the card buyer — a Yes/No pitch, then his own screen.
	if npc.npc_type == "weighted_pack_seller":
		var seller_seen: bool = npc.has_been_met() and npc.repeat_text != ""
		npc.mark_as_met()
		npc.refresh_bubble()
		_show_message_with_choices(npc.repeat_text if seller_seen else npc.meet_text)
		return

	# Sleeve seller / costume salesman: cosmetics, one of each. Same Yes/No-then-own-screen
	# shape as the card buyer. Their stock is finite and never restocks, so there is
	# deliberately NO sold-out branch — once the player owns the lot the shop still opens,
	# with every cell stamped OWNED. Swapping the pitch for a "new stock coming in" line
	# would be a promise nothing ever keeps, and hides a shop that still reads fine.
	if npc.npc_type == "sleeve_seller" or npc.npc_type == "costume_seller":
		var cosmetic_seen: bool = npc.has_been_met() and npc.repeat_text != ""
		npc.mark_as_met()
		npc.refresh_bubble()
		_show_message_with_choices(npc.repeat_text if cosmetic_seen else npc.meet_text)
		return

	# IF -> THEN rules (2026-12-04): checked NOW, on every talk, never at map load -- the player
	# may have put on a costume, earned a medal or picked up a follower since. The first rule
	# whose IF passes (or a "once" rule that has already fired) replaces everything below.
	if not npc.reactions.is_empty() and _handle_npc_reactions(npc):
		return

	# A plain card trade: the meet line + trade screen every time until it is done, then
	# the repeat line (the text-only path below) from then on.
	if npc.has_open_trade():
		npc.mark_as_met()
		_open_trade(npc, npc.trade, "default", npc.meet_text, npc.repeat_text, false)
		return

	# Gift NPC: detected by gift_type field being non-empty
	if npc.is_gift_npc():
		if npc.has_gift_been_given():
			npc.refresh_bubble()
			_show_message_with_ok(npc.repeat_text if npc.repeat_text != "" else npc.meet_text)
		else:
			_give_gift(npc)
			npc.mark_as_met()
			npc.refresh_bubble()   # flips to old_talk now that gift is given
			_prepare_gift_display(npc.gift_type, npc.gift_value)
			_show_message_with_ok(npc.meet_text)
		return

	# Text-only NPC — mark as met BEFORE showing text so icon flips immediately
	var use_repeat = npc.has_been_met() and npc.repeat_text != ""
	npc.mark_as_met()
	npc.refresh_bubble()
	if use_repeat:
		_show_message_with_ok(npc.repeat_text)
	else:
		_show_message_with_ok(npc.meet_text)

# The captain's "Yes": the same hand-off BaseMapScene._on_door_entered() makes, so the
# map sailed to spawns the player beside its door back to this map (Deep Ocean's deck
# going out, the Celeste dock coming back).
func _sail_to(scene_path: String) -> void:
	_hide_message()
	if _player == null or not is_instance_valid(_player):
		return
	GameState.save_player_direction(_player.get_current_direction())
	_player.lock_movement()
	GameState.entering_from = ""          # ISSUE #567: no door - the arrival is beside the captain
	sail_arrival_pending = true
	var tween := get_tree().current_scene.create_tween()
	tween.tween_property(get_tree().current_scene, "modulate", Color.BLACK, 0.5)
	tween.tween_callback(func(): SceneCache.change_scene(scene_path))


# ============================================================
# MULTI-BOX NPC CONVERSATIONS
# ============================================================
# A run of boxes from the NPC being talked to (current_npc), built as data -- see
# FishShopDialogue.build() for the step format. Each step's OK runs the next; a step
# with a reveal plays its item notice between its own box and the next; a final step
# with `ask` is a Yes/No that _on_yes_pressed() treats like any other for this NPC.

func _run_npc_steps(steps: Array, i: int) -> void:
	if i >= steps.size():
		_on_ok_pressed()
		return
	_clear_gift_display()
	var step: Dictionary = steps[i]
	var last := i == steps.size() - 1
	if last and bool(step.get("ask", false)):
		_show_message_with_choices(str(step["text"]))
		return
	if step.has("reveal_id"):
		var reveal_id := str(step["reveal_id"])
		var reveal_text := str(step["reveal_text"])
		var reveal_image := str(step.get("reveal_image", ""))
		_pending_ok_action = func():
			GameState.mark_fish_shop_revealed(reveal_id)
			show_item_reveal(reveal_text, reveal_image, _end_or_next_step.bind(steps, i + 1))
	else:
		_pending_ok_action = _end_or_next_step.bind(steps, i + 1)
	_show_message_with_ok(str(step["text"]))


func _end_or_next_step(steps: Array, next: int) -> void:
	if next >= steps.size():
		_clear_gift_display()
		if current_npc != null:
			current_npc.refresh_bubble()
		_hide_message()
		return
	_run_npc_steps(steps, next)


## A key item fading up on the gift overlay with `text` under it -- the costume reveal,
## for rods and permits. `image_path` "" shows the text alone. `on_ok` runs when the
## player clears it (the overlay is still up; the next box or _hide_message clears it).
## Cards flipped up on the gift overlay with the big "You received..." notice, exactly as a
## card gift looks -- but nothing is granted here; the caller gives (or does not give) the
## cards itself. Olly's starter deck and his "load of energy cards" both use it.
## `fly` true: the cards fly up and fade in one after another (no flip).
func show_card_reveal(text: String, card_ids: Array, on_ok: Callable, fly: bool = false) -> void:
	_pending_ok_action = on_ok
	var paths: Array = []
	for cid in card_ids:
		paths.append(_get_card_image_path(String(cid)))
	_show_gift_display(text, paths, "card_fly" if fly else "card")


## A pack or a boxed deck fading up on the gift overlay (no flip), with the big notice.
## Nothing is granted here. Olly's deck and bonus pack gifts use it.
func show_pack_reveal(text: String, image_path: String, on_ok: Callable) -> void:
	_pending_ok_action = on_ok
	var paths: Array = []
	if image_path != "" and ResourceLoader.exists(image_path):
		paths.append(image_path)
	else:
		push_warning("MapManager: gift image not found (imported?): " + image_path)
	_show_gift_display(text, paths, "pack")


## EVOLUTION ITEMS (2026-12-01): bank `count` of an item AND show it on the gift overlay,
## spinning as a thin 3D cut-out like a costume. The one call for anything that hands one
## over -- a pickup on the ground, a cutscene, a reward. `text` "" = "You received a Fire Stone".
func give_evo_item(item_id: String, count: int = 1, text: String = "", on_ok: Callable = Callable()) -> void:
	var id := EvoItems.normalise(item_id)
	if id == "":
		push_warning("MapManager.give_evo_item: unknown item '%s'" % item_id)
		if on_ok.is_valid():
			on_ok.call()
		return
	GameState.add_evo_item(id, count)
	_pending_ok_action = on_ok
	if text == "":
		text = "You received %s!" % EvoItems.phrase(id, count)
	_show_gift_display(text, [EvoItems.art_path(id)], "evo_item")


## FOOD (2026-12-01): `count` of the bag food `food_name` ("Sardine Bait", "Apple (Red)") goes
## in the bag with the same spinning reveal as an evolution item.
func give_food(food_name: String, count: int = 1, text: String = "", on_ok: Callable = Callable()) -> void:
	if not (food_name in PokemonPrefs.food_names()):
		push_warning("MapManager.give_food: unknown food '%s'" % food_name)
		if on_ok.is_valid():
			on_ok.call()
		return
	GameState.add_food(food_name, count)
	_pending_ok_action = on_ok
	if text == "":
		text = "You received %s!" % food_phrase(food_name, count)
	_show_gift_display(text, [FollowingPokemon.food_art_path(food_name)], "evo_item")


## "3 Sardine Bait" / "an Apple (Red)".
static func food_phrase(food_name: String, count: int) -> String:
	if count > 1:
		return "%d %s" % [count, food_name]
	return ("an " if food_name.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + food_name


## A food gift's value: "Sardine Bait", "Sardine Bait x3" or "Leech Bait x2, Apple (Red)" ->
## [{"name", "count"}]. Unknown foods are dropped with a warning.
static func parse_food_list(value: String) -> Array:
	var out: Array = []
	var known: Array = PokemonPrefs.food_names()
	for raw in value.split(","):
		var part := raw.strip_edges()
		if part == "":
			continue
		var count := 1
		var m := RegEx.create_from_string("^(.*?)\\s+[xX](\\d+)$").search(part)
		if m != null:
			part = m.get_string(1).strip_edges()
			count = maxi(1, int(m.get_string(2)))
		var found := ""
		for f in known:
			if str(f).to_lower() == part.to_lower():
				found = str(f)
		if found == "":
			push_warning("MapManager: unknown food '%s' in a gift" % part)
			continue
		out.append({"name": found, "count": count})
	return out


func show_item_reveal(text: String, image_path: String, on_ok: Callable) -> void:
	_pending_ok_action = on_ok
	var paths: Array = []
	if image_path != "" and ResourceLoader.exists(image_path):
		paths.append(image_path)
	_show_gift_display(text, paths, "item")


# ============================================================
# IF -> THEN NPC RULES (2026-12-04)
# ============================================================
# Format: NpcConditions (top of Npc_Conditions.gd). Replaced the costume-gated NPC code.

## Every condition of a rule's IF, "@self" meaning this NPC. Empty = always true.
func _rule_conditions_pass(npc: Node, rule: Dictionary) -> bool:
	var conds = NpcConditions.with_self(rule.get("if", []), npc.npc_name)
	if not conds is Array:
		return true
	for c in conds:
		if c is Dictionary and not _evaluate_condition(c):
			return false
	return true

## Runs the first rule that applies; false when none does (the NPC's default behaviour runs).
func _handle_npc_reactions(npc: Node) -> bool:
	for i in npc.reactions.size():
		var rule = npc.reactions[i]
		if not rule is Dictionary:
			continue
		var rule_id := str(rule.get("id", "r%d" % i))
		var fired := GameState.has_reaction_fired(npc.npc_name, rule_id)
		var every_time := bool(rule.get("every_time", false))
		# Checked before mark_as_met(), so "has talked to THIS NPC" is false on the very first talk.
		var passes := _rule_conditions_pass(npc, rule)
		if not passes and not (fired and not every_time):
			continue
		print("NPC RULE: ", npc.npc_name, " -> ", rule_id, " (first time: ", not fired, ")")
		npc.mark_as_met()
		GameState.mark_reaction_fired(npc.npc_name, rule_id)
		var first_text := str(rule.get("first", ""))
		var after_text := str(rule.get("after", ""))
		if first_text == "":
			first_text = npc.meet_text
		if after_text == "":
			after_text = first_text
		var despawn := bool(rule.get("despawn", false))

		# A gated trade: the rule's first line + trade screen until done, its after line from then on.
		var trade = rule.get("trade", {})
		if trade is Dictionary and not trade.is_empty():
			if not GameState.has_traded(npc.npc_name, rule_id):
				_open_trade(npc, trade, rule_id, first_text, after_text, despawn)
				return true
			_say_then_maybe_despawn(npc, after_text, false)
			return true

		var text := after_text if fired else first_text
		var gift_type := str(rule.get("gift_type", ""))
		if not fired and gift_type != "" and gift_type != "none":
			# The rule's gift, once (it is tied to the rule firing, not the NPC's own gift).
			_grant_gift(gift_type, str(rule.get("gift_value", "")), npc.npc_name)
			_prepare_gift_display(gift_type, str(rule.get("gift_value", "")))
		npc.refresh_bubble()
		_say_then_maybe_despawn(npc, text, despawn)
		return true
	return false

## An OK box; with `despawn` the NPC fades away once it (and any gift reveal) is cleared, for good.
func _say_then_maybe_despawn(npc: Node, text: String, despawn: bool) -> void:
	if despawn:
		GameState.mark_npc_gone(npc.npc_name)
		var who: Node = npc
		_pending_ok_action = func():
			_hide_message()
			_fade_out_npc(who)
	_show_message_with_ok(text)

## TWEAKABLE: how long a despawned NPC takes to fade away.
const NPC_DESPAWN_FADE := 0.6
func _fade_out_npc(npc: Node) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	var tw := npc.create_tween()
	tw.tween_property(npc, "modulate:a", 0.0, 0.0 if GameState.is_motion_reduced() else NPC_DESPAWN_FADE)
	tw.tween_callback(npc.queue_free)

# ============================================================
# CARD TRADES (2026-12-04)
# ============================================================
# The trade screen (TradeScreen) opens behind the NPC's Yes/No box. YES (only while the player owns
# every card asked for) swaps the cards, plays the swap, fades out and says `after_text`. NO closes it.
# A trade is {"give": {card_id: n}, "receive": {card_id: n}} -- "give" is what the PLAYER hands over.

var _trade_session: Dictionary = {}
var _trade_screen: TradeScreen = null

func _open_trade(npc: Node, trade: Dictionary, key: String, before_text: String, after_text: String, despawn: bool) -> void:
	var give := _trade_rows(trade.get("give", {}))
	var receive := _trade_rows(trade.get("receive", {}))
	if give.is_empty() or receive.is_empty():
		push_warning("MapManager: trade on %s has nothing to give or receive" % npc.npc_name)
		_show_message_with_ok(before_text)
		return
	var affordable := true
	var short_names: Array = []
	for row in give:
		if int(row["owned"]) < int(row["count"]):
			affordable = false
			short_names.append(str(row["name"]))
	var ask: String = before_text if before_text != "" else TRADE_DEFAULT_ASK
	if not affordable:
		ask += "\n" + TRADE_SHORT_TEXT % ", ".join(short_names)
	var session := {"npc": npc, "trade": trade, "key": key, "after": after_text,
			"despawn": despawn, "affordable": affordable}
	_trade_session = session
	_clear_trade_screen()
	_trade_screen = TradeScreen.new()
	_trade_screen.setup(give, receive)
	_ui_layer.add_child(_trade_screen)
	# Under the message box, which was added to the same layer first.
	_ui_layer.move_child(_trade_screen, message_panel.get_index())
	_trade_screen.open()
	npc.refresh_bubble()
	await _show_message_with_choices(ask)
	# Not enough cards: YES is dimmed and does nothing (the screen shows Needed / Owned). Dimmed
	# rather than disabled - the disabled style is an empty outline with no word on it. Only if
	# this trade is still open: a NO during the box's opening must not leave the next box dimmed.
	if _trade_session == session:
		yes_button.modulate.a = 1.0 if affordable else TRADE_YES_DIM

## TWEAKABLE: what a trader says when their line is left empty.
const TRADE_DEFAULT_ASK := "Want to trade?"
## TWEAKABLE: added under the trader's line when the player can't afford it (%s = the short cards).
const TRADE_SHORT_TEXT := "(You don't have enough %s to trade yet.)"
const TRADE_YES_DIM := 0.35
const TRADE_DEFAULT_THANKS := "Thanks for the trade!"

## {card_id: n} -> [{id, count, name, owned, texture}] for the screen.
func _trade_rows(counts: Variant) -> Array:
	var out: Array = []
	if not counts is Dictionary:
		return out
	for cid in counts:
		var id := str(cid)
		out.append({"id": id, "count": maxi(1, int(counts[cid])), "name": card_friendly_name(id),
				"owned": GameState.owned_card_count(id),
				"texture": _load_card_image_with_fallback(_get_card_image_path(id))})
	return out

## "Jungle Victreebel" -- the set's name then the card's, no id (what the player sees).
func card_friendly_name(card_uid: String) -> String:
	var split := card_uid.split("-")
	if split.size() != 2:
		return card_uid
	_ensure_card_set_loaded(split[0])
	var data = _card_data_cache.get(card_uid, null)
	var card_name: String = str(data.get("name", card_uid)) if data is Dictionary else card_uid
	var set_name := _get_set_name(split[0])
	return (set_name + " " + card_name) if set_name != "" else card_name

func _confirm_trade() -> void:
	var s := _trade_session
	# Not enough cards, or YES already pressed (Space twice must never trade twice).
	if not bool(s.get("affordable", false)) or bool(s.get("confirmed", false)):
		return
	s["confirmed"] = true
	var npc: Node = s["npc"]
	var trade: Dictionary = s["trade"]
	var give: Dictionary = trade.get("give", {})
	var receive: Dictionary = trade.get("receive", {})
	GameState.trade_cards(give, receive)
	GameState.mark_traded(npc.npc_name, str(s["key"]))
	print("TRADE: ", npc.npc_name, " [", s["key"], "] gave ", give, " got ", receive)
	# (The gift sound plays from the screen, as the first card lands.)
	message_panel.visible = false
	yes_button.modulate.a = 1.0
	if _trade_screen != null and is_instance_valid(_trade_screen):
		await _trade_screen.play_swap()
		await _trade_screen.close()
	_trade_screen = null
	_trade_session = {}
	if npc != null and is_instance_valid(npc):
		npc.refresh_bubble()
	var after := str(s["after"])
	_say_then_maybe_despawn(npc, after if after != "" else TRADE_DEFAULT_THANKS, bool(s["despawn"]))

func _cancel_trade() -> void:
	# The swap is already paid for and playing: let it finish (it clears the session itself).
	if bool(_trade_session.get("confirmed", false)):
		return
	_trade_session = {}
	yes_button.modulate.a = 1.0
	if _trade_screen != null and is_instance_valid(_trade_screen):
		var screen := _trade_screen
		_trade_screen = null
		screen.close()

func _clear_trade_screen() -> void:
	if _trade_screen != null and is_instance_valid(_trade_screen):
		_trade_screen.queue_free()
	_trade_screen = null

# ============================================================
# GIFT GIVING
# ============================================================

## LEAGUE: the Town Hall receptionist hands over the reward for each rank the player has reached since they last
## looked (League_Config.json rank_rewards), one gift after another.
func _claim_league_rank_rewards(pending: Array) -> void:
	var item: Dictionary = pending[0]
	var kind := String(item["kind"])
	var id := String(item["id"])
	match kind:
		"coin": GameState.add_coin_to_collection(id)
		"costume": GameState.add_costume_to_collection(id)
		"sleeve": GameState.add_sleeve_to_collection(id)
		"evo_item": GameState.add_evo_item(id)
	var rest: Array = pending.slice(1)
	GameState.league_set_rank_claimed(int(item["rank"]) if not rest.is_empty() else GameState.league_rank())
	_prepare_gift_display(kind, id)
	var text := "Congratulations, you've reached League Rank %d! Here's something for all your hard work." % int(item["rank"])
	if rest.is_empty():
		_show_message_with_ok(text)
	else:
		show_message_then(text, func() -> void: _claim_league_rank_rewards(rest))


func _give_gift(npc: Node):
	_grant_gift(npc.gift_type, npc.gift_value, npc.npc_name)
	GameState.mark_gift_received(npc.npc_name)


## Hands one gift over (no tracking -- the caller records it). `who` is only for the error text.
func _grant_gift(gift_type: String, gift_value: String, who: String) -> void:
	match gift_type:
		"card":
			GameState.give_cards(gift_value)
		"coin":
			GameState.add_coin_to_collection(gift_value)
		"cash":
			GameState.add_cash(int(gift_value))
		"energy_style":
			if not GameState.progress.has("energy_styles"):
				GameState.progress["energy_styles"] = []
			if not (gift_value in GameState.progress["energy_styles"]):
				GameState.progress["energy_styles"].append(gift_value)
			GameState.save_progress()
		"costume":
			GameState.add_costume_to_collection(gift_value)
		"sleeve":
			GameState.add_sleeve_to_collection(gift_value)
		"evo_item":
			# "fire-stone", "fire-stone x2" or "fire-stone, moon-stone" (EvoItems.parse_list)
			for e in EvoItems.parse_list(gift_value):
				GameState.add_evo_item(e["id"], int(e["count"]))
		"food":
			# "Sardine Bait", "Sardine Bait x3" or "Leech Bait x2, Apple (Red)" (parse_food_list)
			for e in parse_food_list(gift_value):
				GameState.add_food(str(e["name"]), int(e["count"]))
		"available_pack":
			if not GameState.progress.has("packs_unlocked"):
				GameState.progress["packs_unlocked"] = []
			if not (gift_value in GameState.progress["packs_unlocked"]):
				GameState.progress["packs_unlocked"].append(gift_value)
			GameState.save_progress()
		"pack":
			var pack_arts: Array = []
			for raw in gift_value.split(","):
				var art: String = raw.strip_edges()
				if art != "":
					pack_arts.append(art)
			queue_pack_gift(pack_arts)
		"pack_of_cards":
			push_warning("MapManager: pack_of_cards gift not yet implemented for: " + gift_value)
		_:
			push_error("MapManager: Unknown gift_type '" + gift_type + "' on NPC: " + who)


# Queues a pack opening sequence to trigger on the next OK press.
# Called by Shopkeeper_Script for Day-2 free packs.
func queue_pack_gift(pack_arts: Array) -> void:
	_pending_pack_opening = pack_arts.duplicate()

# ============================================================
# GIFT DISPLAY (image(s) + name shown after gift dialogue)
# ============================================================

# Builds the pending gift display data based on the gift type.
# Only "card" and "coin" trigger a visual reveal; other types are silent.
func _prepare_gift_display(gift_type: String, gift_value: String) -> void:
	_pending_gift_display = {}

	match gift_type:
		"coin":
			# Coins are always single-value
			_pending_gift_display = {
				"text": "You received the " + _format_coin_name(gift_value),
				"image_paths": ["res://Image_Assets/Coins/" + gift_value + ".png"],
				"kind": "coin",
			}
		"costume":
			# Costumes are always single-value
			_pending_gift_display = {
				"text": "You received the " + _format_costume_name(gift_value) + " costume",
				# EXPORT 2026-11-24: resolve the file's real case (the PCK is case-sensitive).
				"image_paths": [GameState.costume_path(gift_value)],
				"kind": "costume",
			}
		"sleeve":
			# Sleeves are always single-value. The grid-sized copy in small/ is what
			# is shown — the full-size originals are ~440 MB of texture and this is a
			# 432x594 reveal either way. The originals are a mix of .jpg and .png so
			# the small copy (always .jpg) is also the simpler path to resolve.
			_pending_gift_display = {
				"text": "You received the " + _format_sleeve_name(gift_value) + " card sleeve",
				"image_paths": ["res://Image_Assets/Sleeves/small/" + gift_value + ".jpg"],
				"kind": "sleeve",
			}
		"evo_item":
			# Granted already (_give_gift / the League rewards); this is only the reveal.
			var rows := EvoItems.parse_list(gift_value)
			if rows.is_empty():
				return
			var names: Array = []
			var art: Array = []
			for e in rows:
				names.append(EvoItems.phrase(e["id"], int(e["count"])))
				art.append(EvoItems.art_path(e["id"]))
			_pending_gift_display = {
				"text": "You received " + ", ".join(names) + "!",
				"image_paths": art,
				"kind": "evo_item",
			}
		"food":
			# Granted already (_give_gift); this is only the reveal (pixel art, like an evo item).
			var foods := parse_food_list(gift_value)
			if foods.is_empty():
				return
			var food_names: Array = []
			var food_art: Array = []
			for e in foods:
				food_names.append(food_phrase(str(e["name"]), int(e["count"])))
				food_art.append(FollowingPokemon.food_art_path(str(e["name"])))
			_pending_gift_display = {
				"text": "You received " + ", ".join(food_names) + "!",
				"image_paths": food_art,
				"kind": "evo_item",
			}
		"card":
			# gift_value may be "base1-1" or "base1-1, base2-5, base3-1, base1-3"
			var card_ids: Array = []
			for raw_id in gift_value.split(","):
				var cid: String = raw_id.strip_edges()
				if cid != "":
					card_ids.append(cid)
			if card_ids.is_empty():
				return

			var name_parts: Array = []
			var paths: Array = []
			for cid in card_ids:
				name_parts.append(_get_card_display_name(cid) + " (" + cid + ")")
				paths.append(_get_card_image_path(cid))

			_pending_gift_display = {
				"text": "You received " + ", ".join(name_parts),
				"image_paths": paths,
				"kind": "card",
			}

# Spawns the gift display (cards/coin laid out horizontally on screen) and
# shows the message panel with the formatted text. Press OK to dismiss both.
#
# Uses the same texture-fit pattern as Card_Image_Loader_Script.load_card_image
# and Pack_Purchase_Script._open_pack_animation:
#   1. Load texture, read its natural dimensions
#   2. Compute aspect-fit size against a target box
#   3. Apply EXPAND_IGNORE_SIZE + size/custom_minimum_size all set to the
#      computed values so the rect renders at exactly the size we want
## Where a gifted pack / deck box is centred: halfway between the top of the screen and the top
## of the "You received..." box, so the gap above the art equals the gap below it whatever its
## height. The box grows with its text, so its top is MEASURED (the same large style the notice
## uses) rather than assumed.
func _gift_pack_center_y(text: String) -> float:
	if message_panel == null:
		return GIFT_DISPLAY_CENTER_Y_PACK
	var box_h: float = message_panel.measure_panel_height("[center]" + text + "[/center]", LARGE_MESSAGE_FONT_SIZE)
	var box_top: float = UIKit.screen_h() - DynamicMessageBox.PANEL_BOTTOM_INSET - box_h
	return box_top * 0.5


func _show_gift_display(text: String, image_paths: Array, kind: String) -> void:
	_clear_gift_display()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)

	# Full-screen black 80%-alpha dim overlay sits behind everything gift-related
	_gift_dim_overlay = ColorRect.new()
	_gift_dim_overlay.color = Color(0, 0, 0, 0.8)
	_gift_dim_overlay.anchor_right  = 1.0
	_gift_dim_overlay.anchor_bottom = 1.0
	_gift_dim_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_gift_dim_overlay)

	# Container parented to the UI layer so it sits above the world.
	# Anchors stretch full screen so child positions are screen-pixel accurate.
	_gift_display_container = Control.new()
	_gift_display_container.anchor_right  = 1.0
	_gift_display_container.anchor_bottom = 1.0
	_gift_display_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_gift_display_container)

	# Pick target box (size budget per item) and Y centre based on kind
	var target_box: Vector2
	var center_y: float
	if kind == "coin":
		target_box = GIFT_COIN_SIZE
		center_y = GIFT_DISPLAY_CENTER_Y_COIN
	elif kind == "item" or kind == "evo_item":
		target_box = GIFT_ITEM_SIZE
		center_y = GIFT_DISPLAY_CENTER_Y_COSTUME
	elif kind == "costume" or kind == "sleeve" or kind == "pack":
		# "pack": a booster or a boxed deck (Olly's gifts) -- card-shaped art, so the card box.
		# A sleeve is a card back, so it shares the costume box: 432x594 is a 0.727
		# aspect and a card is 0.72, so the aspect-fit below barely has to move it.
		target_box = GIFT_COSTUME_SIZE
		center_y = _gift_pack_center_y(text) if kind == "pack" else GIFT_DISPLAY_CENTER_Y_COSTUME
	else:   # "card" and "card_fly"
		var n_clamp: int = clamp(image_paths.size(), 1, GIFT_CARD_SIZES.size())
		target_box = GIFT_CARD_SIZES.get(n_clamp, GIFT_CARD_SIZES[GIFT_CARD_SIZES.size()])
		center_y = GIFT_DISPLAY_CENTER_Y_CARD_FLY if kind == "card_fly" else GIFT_DISPLAY_CENTER_Y_CARD

	# ── PASS 1: Load each texture and compute the actual rendered size ──
	# (mirrors Pack_Purchase_Script lines 526-532)
	var entries: Array = []
	for path in image_paths:
		var tex: Texture2D = _load_card_image_with_fallback(path)
		if tex == null:
			push_warning("MapManager: gift image not found: " + path)
			continue

		var actual_size: Vector2
		if kind == "coin":
			# Coins: force every coin to the same fixed box. STRETCH_SCALE
			# fills the box, so even sources with different aspect ratios
			# render at exactly the same on-screen size.
			actual_size = target_box
		else:
			# Cards/costumes: aspect-fit inside the target box so the rect's
			# width and height match the texture's true proportions.
			# This is the same pattern as Card_Image_Loader lines 60-67.
			var orig_w := float(tex.get_width())
			var orig_h := float(tex.get_height())
			if orig_w <= 0.0 or orig_h <= 0.0:
				actual_size = target_box
			else:
				var scale_x := target_box.x / orig_w
				var scale_y := target_box.y / orig_h
				var scale_factor: float = min(scale_x, scale_y)
				# Key items are pixel art: a whole-number scale keeps every pixel the
				# same size (a 200px permit stays 1x, a 24px rod goes 12x).
				if (kind == "item" or kind == "evo_item") and scale_factor >= 1.0:
					scale_factor = floorf(scale_factor)
				actual_size = Vector2(orig_w * scale_factor, orig_h * scale_factor)

		# Derive the card UID from the path so we can look up rarity/types
		# later for the holo sparkle effect (cards only — empty for others).
		var card_uid: String = ""
		if kind == "card" or kind == "card_fly":
			card_uid = String(path).get_file().trim_suffix(".png")

		entries.append({"texture": tex, "size": actual_size, "card_uid": card_uid})

	if entries.is_empty():
		# ISSUE #108: gift notices use the big centred style (_show_large_message_with_ok).
		_show_large_message_with_ok(text)
		return

	# ── PASS 2: Compute total layout width and start_x for centring ──
	# Centre the entire group horizontally on the actual viewport midpoint.
	var total_width: float = 0.0
	for e in entries:
		total_width += e["size"].x
	total_width += (entries.size() - 1) * GIFT_ITEM_SEPARATION

	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var viewport_center_x: float = viewport_size.x / 2.0
	var start_x: float = viewport_center_x - total_width / 2.0

	# ── PASS 3: Spawn the rects ──
	# All kinds use STRETCH_SCALE — the rect is already aspect-fit so SCALE
	# fills it without distortion. For coins it forces a uniform render size.
	var stretch_mode_id: int = TextureRect.STRETCH_SCALE

	# Make sure back textures are loaded if we'll need them for the flip
	if kind == "card" or kind == "coin":
		_ensure_back_textures_loaded()

	var spawned_rects: Array = []  # rect, card_uid pairs for animation pass
	var cursor_x: float = start_x
	for e in entries:
		var sz: Vector2 = e["size"] as Vector2
		var top_y: float = center_y - sz.y / 2.0

		var rect = TextureRect.new()
		rect.texture             = e["texture"]
		rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode        = stretch_mode_id
		rect.custom_minimum_size = sz
		rect.size                = sz
		rect.position            = Vector2(cursor_x, top_y)
		rect.pivot_offset        = sz / 2.0
		rect.mouse_filter        = Control.MOUSE_FILTER_IGNORE
		if kind == "item" or kind == "evo_item":
			rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_gift_display_container.add_child(rect)
		spawned_rects.append({"rect": rect, "card_uid": e["card_uid"]})

		cursor_x += sz.x + GIFT_ITEM_SEPARATION

	# Ensure the message panel renders above the gift container and overlay
	if message_panel.get_parent() == _ui_layer:
		_ui_layer.move_child(message_panel, _ui_layer.get_child_count() - 1)

	# Show the message panel, but NOT dismissable yet — the reveal animation must finish first.
	# ISSUE #108: "You received the X" uses the large centred announcement style
	# (_show_large_message_with_ok) instead of ordinary 28pt dialogue.
	# ISSUE #120 FIX ACTIVE: the gift notice is the GAME talking, not the NPC who handed it
	# over, so it drops the speaker's name chip and colour and shows the plain grey box.
	_show_large_message_with_ok(text)
	message_panel.show_as_plain()
	message_panel.ok_armed = false

	# ── PASS 4: Kick off reveal animations (parallel) ──
	# ISSUE #34: allow a click to skip the reveal. Reset skip state and let the dim overlay catch clicks.
	_gift_reveal_active = true
	_gift_reveal_skip = false
	_gift_reveal_tweens.clear()
	_gift_reveal_finals.clear()
	if _gift_dim_overlay != null and is_instance_valid(_gift_dim_overlay):
		_gift_dim_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		if not _gift_dim_overlay.gui_input.is_connected(_on_gift_reveal_input):
			_gift_dim_overlay.gui_input.connect(_on_gift_reveal_input)

	for sr in spawned_rects:
		var rect_ref: TextureRect = sr["rect"]
		var uid: String = sr["card_uid"]
		match kind:
			"coin":
				_play_coin_flip_3d(rect_ref, _coinback_texture, rect_ref.texture)
			"card":
				_play_card_flip_with_holo(rect_ref, _cardback_texture, rect_ref.texture, uid)
			"costume", "evo_item":
				# EVOLUTION ITEMS spin as a thin cut-out exactly like a costume.
				_play_costume_fadein(rect_ref, true)
			"sleeve", "item", "pack":
				_play_costume_fadein(rect_ref)
			"card_fly":
				var i: int = spawned_rects.find(sr)
				var rest: Vector2 = rect_ref.position
				var column_delay: float = CARD_FLY_STAGGER * i
				# The trail: copies under the front card, the last to arrive at the bottom of the pile.
				for k in range(1, CARD_FLY_TRAIL + 1):
					var copy := rect_ref.duplicate() as TextureRect
					_gift_display_container.add_child(copy)
					_gift_display_container.move_child(copy, 0)
					var pile: Vector2 = rest + CARD_FLY_TRAIL_STEP * k
					_gift_reveal_finals.append({"rect": copy, "texture": copy.texture,
							"modulate": Color(1, 1, 1, 1), "position": pile})
					_gift_reveal_tweens.append(_fly_in_stacked(copy, pile + Vector2(0.0, CARD_FLY_FROM_Y),
							pile, GameState.item_time(CARD_FLY_TIME),
							GameState.item_time(column_delay + CARD_FLY_TRAIL_GAP * k)))
				_gift_reveal_finals.append({"rect": rect_ref, "texture": rect_ref.texture,
						"modulate": Color(1, 1, 1, 1), "position": rest})
				_gift_reveal_tweens.append(UIKit.fly_in(rect_ref, rest + Vector2(0.0, CARD_FLY_FROM_Y),
						rest, GameState.item_time(CARD_FLY_TIME), GameState.item_time(column_delay)))

	# Wait for the longest animation to complete (scaled by item animation speed) OR a skip click.
	var total_duration: float = 0.0
	if kind == "costume" or kind == "sleeve" or kind == "item" or kind == "pack" or kind == "evo_item":
		total_duration = GIFT_COSTUME_TOTAL_DURATION
	elif kind == "card" or kind == "coin":
		total_duration = GIFT_FLIP_TOTAL_DURATION
	elif kind == "card_fly":
		total_duration = CARD_FLY_TIME + CARD_FLY_STAGGER * maxi(0, spawned_rects.size() - 1) \
				+ CARD_FLY_TRAIL_GAP * CARD_FLY_TRAIL
	total_duration = GameState.item_time(total_duration)  # ISSUE #35
	if total_duration > 0.0:
		var elapsed: float = 0.0
		while elapsed < total_duration and not _gift_reveal_skip:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
	if _gift_reveal_skip:
		_finalize_gift_reveal()
	_gift_reveal_active = false
	# The dim only catches clicks to SKIP the reveal. Left on STOP afterwards it swallowed every
	# click, so a click never reached the player's _unhandled_input that dismisses the box --
	# only Space/Enter (a different route) could, and Olly's deck gift looked frozen.
	if _gift_dim_overlay != null and is_instance_valid(_gift_dim_overlay):
		_gift_dim_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# After awaiting, the player may have already dismissed (e.g. via cleanup).
	# Only re-arm the dismiss if the message is still on screen.
	if message_panel.visible:
		message_panel.ok_armed = true

# ISSUE #34: a click anywhere on the dim overlay during the reveal skips the animation.
func _on_gift_reveal_input(event: InputEvent) -> void:
	if not _gift_reveal_active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_gift_reveal_skip = true

# Kills any running reveal tweens and snaps every rect to its finished state.
func _finalize_gift_reveal() -> void:
	for t in _gift_reveal_tweens:
		if t != null and t.is_valid():
			t.kill()
	_gift_reveal_tweens.clear()
	for f in _gift_reveal_finals:
		var rect = f["rect"]
		if rect != null and is_instance_valid(rect):
			# 3D COINS: a skipped coin flip drops its spinning overlay and shows the flat face.
			if f.get("spin3d", false):
				Spin3D.clear(rect)
			# 3D CARDS: a skipped card flip lands face up and keeps its slow turn.
			if f.get("spin3d_card", false) and Spin3D.on(rect) != null:
				Spin3D.on(rect).settle_spinning(GIFT_CARD_SPIN_SPEED)
			if f["texture"] != null:
				rect.texture = f["texture"]
			rect.scale = Vector2(1.0, 1.0)
			rect.modulate = f["modulate"]
			if f.has("position"):
				rect.position = f["position"]
	_gift_reveal_finals.clear()

# Removes the gift display container and dim overlay if they exist.
## ISSUE #361: the one pack TextureRect on the gift reveal, or null (several items, or none).
func _single_gift_pack_rect() -> TextureRect:
	if _gift_display_container == null or not is_instance_valid(_gift_display_container):
		return null
	var rects: Array = _gift_display_container.find_children("*", "TextureRect", true, false)
	return rects[0] if rects.size() == 1 else null

## ISSUE #361: the Card Mart's handoff (Pack_Purchase_Script): position AND size into the rect
## PackOpeningManager opens from. TWEAKABLE: GIFT_PACK_HANDOFF_TIME.
const GIFT_PACK_HANDOFF_TIME := 0.35
func _glide_rect_to_pack_rect(rect: TextureRect) -> void:
	var target: Rect2 = PackOpeningManager.get_pack_target_rect(rect.texture)
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	var t: float = PackOpeningManager.open_time(GIFT_PACK_HANDOFF_TIME)
	var tw := rect.create_tween().set_parallel(true)
	tw.tween_property(rect, "global_position", target.position, t).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(rect, "size", target.size, t).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	await tw.finished

func _clear_gift_display() -> void:
	# ISSUE #34: tear down any in-flight reveal-skip state.
	_gift_reveal_active = false
	_gift_reveal_skip = false
	_gift_reveal_tweens.clear()
	_gift_reveal_finals.clear()
	if _gift_display_container != null and is_instance_valid(_gift_display_container):
		_gift_display_container.queue_free()
	_gift_display_container = null
	if _gift_dim_overlay != null and is_instance_valid(_gift_dim_overlay):
		_gift_dim_overlay.queue_free()
	_gift_dim_overlay = null

# ============================================================
# REVEAL ANIMATIONS
# ============================================================

# Spins a rect on its vertical (Y) axis by tweening scale.x to 0 and back,
# swapping the texture at each squash midpoint. Used for coins and cards.
# Mirrors the pattern from Main_Match_Core_Gameplay_Script.flip_coin (line 2175)
# but with progressively-longer durations and only one squash axis.
#
# Sequence:
func _play_flip_animation(rect: TextureRect, back_tex: Texture2D, target_tex: Texture2D) -> void:
	if rect == null or not is_instance_valid(rect):
		return
	if back_tex == null or target_tex == null:
		return

	# Start with back face, full width
	rect.texture = back_tex
	rect.pivot_offset = rect.size / 2.0
	rect.scale = Vector2(1.0, 1.0)

	# ISSUE #34: register the final state so a skip can snap straight to the revealed face.
	_gift_reveal_finals.append({"rect": rect, "texture": target_tex, "modulate": Color(1, 1, 1, 1)})

	var shrink_durations := [0.01, 0.02, 0.04, 0.06, 0.08, 0.1, 0.11, 0.12, 0.2]
	# After each shrink, swap to the alternating texture
	var swaps := [target_tex, back_tex, target_tex, back_tex, target_tex, back_tex, target_tex, back_tex, target_tex]

	# ISSUE #35: scale each flip step by the overworld animation-speed multiplier.
	var tween := create_tween()
	_gift_reveal_tweens.append(tween)   # ISSUE #34: killable on skip
	for i in shrink_durations.size():
		var d: float = GameState.item_time(shrink_durations[i])
		tween.tween_property(rect, "scale:x", 0.0, d)
		tween.tween_callback(rect.set.bind("texture", swaps[i]))
		tween.tween_property(rect, "scale:x", 1.0, d)

	await tween.finished

# 3D COINS (user, 2026-11-30): the gifted coin flips as a solid coin - a Spin3D overlay
# turning about its vertical axis from the back to the front, fast then easing to a stop
# (the same ~9 half-turns and total time as the old squash flip). Then the overlay goes
# and the plain rect shows the face, identical at rest.
const GIFT_COSTUME_SPIN_SPEED := 0.8   # rad/s, a gifted costume's slow turn. TWEAKABLE.

func _play_coin_flip_3d(rect: TextureRect, back_tex: Texture2D, target_tex: Texture2D) -> void:
	if rect == null or not is_instance_valid(rect) or back_tex == null or target_tex == null:
		return
	rect.texture = target_tex
	rect.scale = Vector2.ONE
	_gift_reveal_finals.append({"rect": rect, "texture": target_tex, "modulate": Color(1, 1, 1, 1), "spin3d_card": true})
	var spin := Spin3D.overlay_on(rect, target_tex, back_tex)
	spin.angle = PI   # starts showing the back
	var tween := create_tween()
	_gift_reveal_tweens.append(tween)   # ISSUE #34: killable on skip
	spin.turn_to(tween, 9, true, GameState.item_time(1.48)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await tween.finished
	# Lands face up and keeps turning, sloooowly, while it is shown (user, 2026-11-30).
	if is_instance_valid(spin):
		spin.spin_speed = GIFT_CARD_SPIN_SPEED

# Card-specific wrapper: runs the flip, then if the card is a Rare Holo,
# starts the holo sparkle particle effect (same one Pack_Purchase uses).
## 3D CARDS (user, 2026-11-30): a gifted card flips as a thin solid card (Spin3D "card" edge:
## a hairline in its frame's colour) - back first, the same ~9 half-turns easing out - and
## then KEEPS turning, super slowly, for as long as it is on screen. A skip lands it face up
## still drifting round (_finalize_gift_reveal -> settle_spinning).
const GIFT_CARD_SPIN_SPEED := 0.3   # rad/s, the landed card's slow turn (~21s a turn). TWEAKABLE.

func _play_card_flip_3d(rect: TextureRect, back_tex: Texture2D, card_tex: Texture2D) -> void:
	if rect == null or not is_instance_valid(rect) or back_tex == null or card_tex == null:
		return
	rect.texture = card_tex
	rect.scale = Vector2.ONE
	_gift_reveal_finals.append({"rect": rect, "texture": card_tex, "modulate": Color(1, 1, 1, 1), "spin3d_card": true})
	var spin := Spin3D.overlay_on(rect, card_tex, back_tex, "card")
	spin.angle = PI
	var tween := create_tween()
	_gift_reveal_tweens.append(tween)   # ISSUE #34: killable on skip
	spin.turn_to(tween, 9, true, GameState.item_time(1.48)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await tween.finished
	if is_instance_valid(spin):
		spin.spin_speed = GIFT_CARD_SPIN_SPEED

func _play_card_flip_with_holo(rect: TextureRect, back_tex: Texture2D, card_tex: Texture2D, card_uid: String) -> void:
	await _play_card_flip_3d(rect, back_tex, card_tex)
	if rect == null or not is_instance_valid(rect):
		return
	# Check rarity post-flip
	var card_data: Dictionary = _get_card_data(card_uid)
	if card_data.get("rarity", "") == "Rare Holo":
		_start_gift_holo_sparkle(rect, card_data)

# Fades a costume in: starts fully blacked-out for 0.5s, then over 1s
# tweens modulate back to white.
## ISSUE #444: a trail energy's flight: straight up past `to` by CARD_FLY_POP_PX (so it
## peeks over the card in front), then settles back down onto `to`. Fades in on the way
## up. Returns the move tween.
func _fly_in_stacked(node: Control, from: Vector2, to: Vector2, duration: float,
		delay: float) -> Tween:
	node.position = from
	node.modulate.a = 0.0
	var move := node.create_tween()
	if delay > 0.0:
		move.tween_interval(delay)
	move.tween_property(node, "position", to + Vector2(0.0, -CARD_FLY_POP_PX), duration * 0.75) 		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	move.tween_property(node, "position", to, duration * 0.25) 		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var fade := node.create_tween()
	if delay > 0.0:
		fade.tween_interval(delay)
	fade.tween_property(node, "modulate:a", 1.0, duration * 0.6)
	return move


func _play_costume_fadein(rect: TextureRect, spin_3d: bool = false) -> void:
	if rect == null or not is_instance_valid(rect):
		return
	# ISSUE #34: register final state for skip.
	_gift_reveal_finals.append({"rect": rect, "texture": rect.texture, "modulate": Color(1, 1, 1, 1)})
	# 3D COSTUMES (user, 2026-11-30): a gifted costume spins slowly on the spot as a thin cut-out
	# (mirrored back, darkened edge) the whole time it is shown, fading up from black as before.
	# Lives on the rect, so it goes when the gift display is freed.
	if spin_3d:
		var spin := Spin3D.overlay_on(rect, rect.texture, null, "darken")
		spin.spin_speed = GIFT_COSTUME_SPIN_SPEED
	rect.modulate = Color(0, 0, 0, 1)  # fully black, opaque
	await get_tree().create_timer(GameState.item_time(0.5)).timeout
	if rect == null or not is_instance_valid(rect):
		return
	var tween := create_tween()
	_gift_reveal_tweens.append(tween)   # ISSUE #34: killable on skip
	tween.tween_property(rect, "modulate", Color(1, 1, 1, 1), GameState.item_time(1.0))

# Spawns a continuous sparkle particle system over a card rect. Adapted from
# Pack_Purchase_Script._start_holo_sparkle (line 731). Parented to the gift
# container so it's freed automatically when the gift display is dismissed.
func _start_gift_holo_sparkle(card_rect: TextureRect, card_data: Dictionary) -> CPUParticles2D:
	if _gift_display_container == null or not is_instance_valid(_gift_display_container):
		return null

	var particles := CPUParticles2D.new()
	_gift_display_container.add_child(particles)

	var card_size: Vector2 = card_rect.size
	particles.global_position       = card_rect.global_position + card_size / 2.0
	particles.z_index               = 5
	particles.amount                = 150
	particles.lifetime              = 1.5
	particles.one_shot              = false
	particles.explosiveness         = 0.4
	particles.emitting              = true
	particles.emission_shape        = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = card_size / 2.0
	particles.direction             = Vector2(0, 0)
	particles.initial_velocity_min  = 0.0
	particles.initial_velocity_max  = 0.0
	particles.gravity               = Vector2(0, 0)
	particles.scale_amount_min      = 3.0
	particles.scale_amount_max      = 8.0

	var sparkle_colour: Color = _get_holo_sparkle_colour(card_data)
	var bright: Color = sparkle_colour.lightened(1)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(bright.r, bright.g, bright.b, 0.0))
	gradient.add_point(0.3, sparkle_colour)
	gradient.add_point(0.5, bright)
	gradient.set_color(3, Color(sparkle_colour.r, sparkle_colour.g, sparkle_colour.b, 0.0))
	particles.color_ramp = gradient

	return particles

# Returns the sparkle colour for a holo card based on its primary type.
# Trainers / Energy with no type fall back to silver.
func _get_holo_sparkle_colour(card_data: Dictionary) -> Color:
	var supertype: String = card_data.get("supertype", "")
	if supertype == "Pokémon" or supertype == "Pokemon":
		var types = card_data.get("types", [])
		if types is Array and types.size() > 0:
			return _get_type_colour(types[0])
	return Color(0.85, 0.85, 0.9)

# Maps a Pokemon type string to a representative colour for sparkle effects.
func _get_type_colour(type_name: String) -> Color:
	match type_name.to_lower():
		"fire":      return Color(1.0, 0.2, 0.1)
		"water":     return Color(0.2, 0.5, 1.0)
		"grass":     return Color(0.2, 0.8, 0.3)
		"lightning": return Color(1.0, 0.9, 0.1)
		"darkness":  return Color(0.15, 0.1, 0.2)
		"psychic":   return Color(0.55, 0.1, 1.0)
		"metal":     return Color(0.6, 0.6, 0.65)
		"fighting":  return Color(0.5, 0.3, 0.2)
		"dragon":    return Color(0.9, 0.7, 0.2)
		"fairy":     return Color(1.0, 0.4, 0.7)
		_:           return Color(1.0, 1.0, 1.0)

# Loads a card image, falling back from /Large/ to /Small/ if the large
# version is missing (failsafe — large images should always exist).
func _load_card_image_with_fallback(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var tex = load(path)
		if tex != null:
			return tex
	if "/Large/" in path:
		var fallback: String = path.replace("/Large/", "/Small/")
		if ResourceLoader.exists(fallback):
			return load(fallback)
	return null

# ============================================================
# COIN NAME FORMATTING
# Reorders colour to front and appends "Coin", number goes last.
#   "Arcanine Red"         -> "Red Arcanine Coin"
#   "Pikachu Silver 2"     -> "Silver Pikachu Coin 2"
#   "Team Plasma Silver 2" -> "Silver Team Plasma Coin 2"
# ============================================================

func _format_coin_name(raw: String) -> String:
	var base    := raw.trim_suffix(".png")
	var is_rare := false
	for prefix in ["Zzzz ", "Zzz ", "Zz "]:
		if base.begins_with(prefix):
			base = base.trim_prefix(prefix)
			is_rare = true
			break
	var words   := base.split(" ")
	var colours := ["red", "blue", "gold", "silver", "green", "black", "purple",
					"pink", "brown", "yellow", "orange", "white"]
	var colour     := ""
	var number     := ""
	var name_parts : Array = []
	var i := words.size() - 1
	if i >= 0 and words[i].is_valid_int():
		number = words[i]
		i -= 1
	if i >= 0 and words[i].to_lower() in colours:
		colour = words[i]
		i -= 1
	for j in range(i + 1):
		name_parts.append(words[j])
	var pieces : Array = []
	if is_rare:
		pieces.append("Rare")
	if colour != "":
		pieces.append(colour)
	pieces.append_array(name_parts)
	pieces.append("Coin")
	if number != "":
		pieces.append(number)
	return " ".join(pieces)

# ============================================================
# COSTUME NAME FORMATTING
# Underscore-separated filename → title-cased space-separated string.
#   "red_pikachu_outfit"  -> "Red Pikachu Outfit"
#   "trainer_red"         -> "Trainer Red"
# ============================================================

func _format_costume_name(raw: String) -> String:
	var name_str: String = raw.replace(".png", "")
	var parts = name_str.split("_")
	var result_parts: Array = []
	for p in parts:
		if p.length() > 0:
			result_parts.append(p.substr(0, 1).to_upper() + p.substr(1))
	return " ".join(result_parts)


## Sleeve basename -> readable name. Same underscore-to-space shape as costumes,
## but sleeves keep their own capitalisation ("Apex_Charizard", "1_Default_English")
## rather than being title-cased, so the name reads as it does in the sleeve menu.
func _format_sleeve_name(raw: String) -> String:
	return raw.get_basename().replace("_", " ").strip_edges()

# ============================================================
# CARD NAME / IMAGE LOOKUP
# Uses the same data sources as the deck builder:
#   set names: res://Player_Data/Player_Owned_Cards/Set_ID_Names_Dictionary.json
#   card data: res://Card_Set_Data/<set_id>.json
# ============================================================

func _get_card_image_path(card_uid: String) -> String:
	var split = card_uid.split("-")
	if split.size() != 2:
		return ""
	var set_code: String = split[0]
	return "res://Image_Assets/Card_Image_Library/" + set_code + "/Large/" + AssetLookup.card_image_name(card_uid) + ".png"

func _get_card_display_name(card_uid: String) -> String:
	var split = card_uid.split("-")
	if split.size() != 2:
		return card_uid
	var set_id: String = split[0]

	_ensure_card_set_loaded(set_id)

	var card_data = _card_data_cache.get(card_uid, null)
	var card_name: String = card_uid
	if card_data is Dictionary:
		card_name = card_data.get("name", card_uid)
	var set_name: String = _get_set_name(set_id)

	if set_name == "":
		return card_name

	# Promo sets use just "<set_name> <card_name>"; everything else uses
	# "<set_name> set <card_name>"
	if set_id in PROMO_SET_IDS:
		return set_name + " " + card_name
	return set_name + " set " + card_name

func _get_set_name(set_id: String) -> String:
	if _set_name_cache.is_empty():
		_load_set_dictionary()
	return _set_name_cache.get(set_id, "")

func _load_set_dictionary() -> void:
	var path := "res://Player_Data/Player_Owned_Cards/Set_ID_Names_Dictionary.json"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("MapManager: cannot open " + path)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if data is Dictionary and data.has("set_list"):
		for entry in data["set_list"]:
			_set_name_cache[entry.get("set_id", "")] = entry.get("set_name", "")

func _ensure_card_set_loaded(set_id: String) -> void:
	if _loaded_card_sets.has(set_id):
		return
	_loaded_card_sets[set_id] = true

	var path := "res://Card_Set_Data/" + set_id + ".json"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("MapManager: cannot open " + path)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if data is Array:
		for card in data:
			var cid: String = card.get("id", "")
			if cid != "":
				_card_data_cache[cid] = card

func _ensure_back_textures_loaded() -> void:
	if _cardback_texture == null:
		_cardback_texture = load(_CARDBACK_PATH)
	if _coinback_texture == null:
		_coinback_texture = load(_COINBACK_PATH)

# Returns the full cached card data dict (name, rarity, supertype, types, etc.)
# or an empty Dictionary if the card isn't found.
func _get_card_data(card_uid: String) -> Dictionary:
	var split = card_uid.split("-")
	if split.size() != 2:
		return {}
	_ensure_card_set_loaded(split[0])
	var data = _card_data_cache.get(card_uid, null)
	if data is Dictionary:
		return data
	return {}

# ============================================================
# POST-BATTLE
# ============================================================

func _handle_battle_return():
	# The outro scene clears battle_result before returning to signal that it
	# already showed the win/loss dialogue — skip it here to avoid a duplicate.
	if GameState.battle_result == "":
		GameState.returning_from_battle = false
		return

	var fought_name = GameState.current_opponent_name
	var fought_opponent = null

	for opp in _opponents_container.get_children():
		if opp.is_in_group("opponents") and opp.opponent_name == fought_name:
			fought_opponent = opp
			break

	if fought_opponent == null:
		GameState.returning_from_battle = false
		return

	current_opponent = fought_opponent
	_show_message_with_ok(fought_opponent.get_result_text(GameState.battle_result == "win"))
	GameState.returning_from_battle = false
	GameState.battle_result = ""

# ============================================================
# JUICE VENDOR
# Tiered coin lottery sold by the Juicebar Woman.
#   tier 1 (no silver yet) — Munchlax Silver,  40% per cup, pity at 3
#   tier 2 (silver only)   — Munchlax Gold,    30% per cup, pity at 3
#   tier 3 (silver+gold)   — Zz Munchlax Blue, 20% per cup, pity at 10 (ISSUE #516)
#   tier 4 (all 3 won)     — no rewards, juice is half price
# ============================================================

func _juice_current_tier() -> String:
	if not GameState.has_coin(JUICE_COIN_SILVER):
		return "silver"
	if not GameState.has_coin(JUICE_COIN_GOLD):
		return "gold"
	if not GameState.has_coin(JUICE_COIN_BLUE):
		return "blue"
	return "done"

func _juice_current_cost() -> int:
	return JUICE_COST_DISCOUNT if _juice_current_tier() == "done" else JUICE_COST

# Greeting text depends on which coins the player has already won.
func _juice_greeting_text() -> String:
	match _juice_current_tier():
		"silver":
			return "Welcome! Would you like a cup of juice? Just $" + str(JUICE_COST) + "!"
		# ISSUE #515: every greeting says what a cup costs.
		"gold":
			return "You won a Silver Munchlax coin? Well done! Would you like a chance at another coin with another cup? Just $" + str(JUICE_COST) + "!"
		"blue":
			return "Wow you won both the silver and gold munchlax huh? You've only the Rare coin to find now! Would you like another cup? Just $" + str(JUICE_COST) + "!"
		_:
			return "Wow no way, you're so lucky, you've won all 3 juice coins! Congrats!!! Thanks for your ongoing support at our Juice bar! While we don't have any new coins for you to win, you do get 50% off all future juice! Would you like a cup for just $" + str(JUICE_COST_DISCOUNT) + "?"

# Called when the player clicks Yes on the juice greeting.
# Runs the per-tier roll (with pity), deducts cash, awards the coin if any,
# and queues _pending_juice_result so the next OK press shows the result + reveal.
func _handle_juice_purchase() -> void:
	var cost: int = _juice_current_cost()
	if GameState.get_cash() < cost:
		_show_message_with_ok(JUICE_BROKE_MSG)
		return

	GameState.add_cash(-cost)

	var tier: String = _juice_current_tier()
	var reward: String = ""

	match tier:
		"silver":
			var attempts_s: int = int(GameState.progress.get("juice_silver_attempts", 0)) + 1
			GameState.progress["juice_silver_attempts"] = attempts_s
			if randi() % 100 < JUICE_SILVER_CHANCE or attempts_s >= JUICE_SILVER_PITY:
				reward = JUICE_COIN_SILVER
		"gold":
			var attempts_g: int = int(GameState.progress.get("juice_gold_attempts", 0)) + 1
			GameState.progress["juice_gold_attempts"] = attempts_g
			if randi() % 100 < JUICE_GOLD_CHANCE or attempts_g >= JUICE_GOLD_PITY:
				reward = JUICE_COIN_GOLD
		"blue":
			var attempts_b: int = int(GameState.progress.get("juice_blue_attempts", 0)) + 1
			GameState.progress["juice_blue_attempts"] = attempts_b
			if randi() % 100 < JUICE_BLUE_CHANCE or attempts_b >= JUICE_BLUE_PITY:
				reward = JUICE_COIN_BLUE
		_:
			# tier == "done" — no reward possible, just enjoy the cheap juice
			pass

	if reward != "":
		GameState.add_coin_to_collection(reward)
		_pending_juice_result = {"text": JUICE_COIN_MSG, "reward_coin": reward}
	else:
		_pending_juice_result = {"text": JUICE_NORMAL_MSG, "reward_coin": ""}

	_apply_cash_chip()   # ISSUE #122: refresh the cash chip after the cup is paid for
	GameState.save_progress()

	# Chain to the result message via the existing OK pipeline
	_on_ok_pressed()

# ============================================================
# COIN FLIPPER
# ------------------------------------------------------------
# $50 buys one go. Five coins are laid out over a dimmed screen showing heads,
# then launched a fifth of a second apart, briefly leaving all five in the air
# together; they land in the same order. Five heads wins the Gold Pokeball coin,
# once per save, and the 20th paid go wins it outright (COINFLIP_PITY).
#
# The whole run is one await chain hanging off _run_coinflip_sequence(), driven
# by the existing message pipeline at these points:
#   Yes on the offer      -> _handle_coinflip_entry()   (pays, builds the row, music on)
#   OK on "good luck!"    -> _run_coinflip_sequence()   (via _pending_ok_action)
#   OK on the win message -> _on_coinflip_prize_ack()   (fades out, then gifts)
# A loss keeps the coins on screen and asks "try again?" over them:
#   Yes -> _handle_coinflip_entry() pays and flips again straight away
#   No  -> _coinflip_walk_away()    (fades out, the map's music comes back)
# ============================================================

func _coinflip_already_won() -> bool:
	return bool(GameState.progress.get(COINFLIP_WON_FLAG, false))

# Yes on the offer. Charges the fee and puts the coin row on screen behind the
# "good luck" message, which is what actually starts the flips when dismissed.
## Yes to the Town Hall Receptionist: take the fee, register, then her three closing lines
## and the TCG Tracker App reveal (_reveal_tracker_app). The item is granted with the
## payment, not at the end, so quitting mid-conversation never loses the $50.
func _handle_registration() -> void:
	if _club_membership_on_offer():
		_handle_club_registration()
		return
	if GameState.get_cash() < REGISTRATION_FEE:
		_show_message_with_ok(REGISTRAR_BROKE_MSG)
		return
	GameState.add_cash(-REGISTRATION_FEE)            # saves progress itself
	GameState.add_item_to_collection(TRACKER_ITEM)   # and so does this
	var elder_line := _card_elder_start_line()
	show_message_then(REGISTRAR_THANKS, func():
		show_message_then(REGISTRAR_LEAGUE, func():
			show_message_then(elder_line, func():
				show_message_then(REGISTRAR_LOGIN, _reveal_tracker_app))))


## True while the receptionist is selling TCG club membership: tracker already owned, Gym
## Challenge complete, not a member yet.
func _club_membership_on_offer() -> bool:
	return GameState.has_item(TRACKER_ITEM) \
			and GameState.has_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG) \
			and not GameState.has_flag(GameState.TOWN_HALL_CLUB_FLAG)


## Yes to the club pitch: take the fee, raise the flag, and have the Town Hall open its
## stairs and walk the guard aside while the thank-you is on screen.
func _handle_club_registration() -> void:
	if GameState.get_cash() < CLUB_FEE:
		_show_message_with_ok(REGISTRAR_BROKE_MSG)
		return
	GameState.add_cash(-CLUB_FEE)                          # saves progress itself
	GameState.set_flag(GameState.TOWN_HALL_CLUB_FLAG)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("refresh_club_access"):
		scene.refresh_club_access()
	_show_message_with_ok(CLUB_THANKS)


## Yes to the Gym Receptionist: take the $100, raise the entry flag, and have the reception
## walk its security guard away from the hall door while the thank-you is up.
func _handle_gym_entry() -> void:
	if GameState.get_cash() < GYM_ENTRY_FEE:
		_show_message_with_ok(REGISTRAR_BROKE_MSG)
		return
	GameState.add_cash(-GYM_ENTRY_FEE)                       # saves progress itself
	GameState.set_flag(GameState.GYM_CHALLENGE_ENTRY_FLAG)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("refresh_hall_access"):
		scene.refresh_hall_access()
	_show_message_with_ok(GYM_ENTRY_THANKS)


## "Doesn't start for X days" / "until tomorrow" / "already underway", from today's date and
## the first day the Card Elders battle in TownHall.json (so moving their schedule moves this).
func _card_elder_start_line() -> String:
	var days_left: int = _card_elder_start_day() - GameState.get_date()
	if days_left >= 2:
		return REGISTRAR_ELDER_DAYS % days_left
	if days_left == 1:
		return REGISTRAR_ELDER_TOMORROW
	return REGISTRAR_ELDER_UNDERWAY


func _card_elder_start_day() -> int:
	for day in range(1, 31):
		for time in GameState.TIMES_OF_DAY:
			var cast: Dictionary = CharacterSchedule.cast_for(CARD_ELDER_MAP, day, time, evaluate_condition)
			for entry: Dictionary in cast.get("opponents", []):
				if String(entry.get("name", "")) == CARD_ELDER_NAME:
					return day
	return CARD_ELDER_FALLBACK_START


## The gift moment: instead of an item fading up, the phone map itself opens with the
## "You received" notice over it. The map ignores input until the notice is cleared; after
## that it is the ordinary map, and closing it hands the player back to the overworld.
func _reveal_tracker_app() -> void:
	var host := get_tree().current_scene
	if host == null or _player == null or not is_instance_valid(_player):
		_on_ok_pressed()
		return
	var phone := WorldMap.open(host, _player)
	phone.hold_for_message()
	# The message box lives on the map's UILAYER, under the phone's layer -- lift it over
	# the phone for this one notice, then put it back.
	var old_layer: int = _ui_layer.layer
	_ui_layer.layer = WorldMap.LAYER + 1
	_pending_ok_action = func():
		if _ui_layer != null and is_instance_valid(_ui_layer):
			_ui_layer.layer = old_layer
		if current_npc != null:
			current_npc.refresh_bubble()
		_hide_message()
		# _hide_message hands movement back; the phone is still up and owns the player.
		if _player != null and is_instance_valid(_player) and _player.has_method("lock_movement"):
			_player.lock_movement()
		if is_instance_valid(phone):
			phone.release_hold()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	_show_large_message_with_ok(REGISTRAR_RECEIVED)


func _handle_coinflip_entry() -> void:
	if GameState.get_cash() < COINFLIP_COST:
		_show_message_with_ok(COINFLIP_BROKE_MSG)
		return

	# Count the go here, where the fee is actually taken, so add_cash()'s save
	# below persists the counter in the same write.
	GameState.progress[COINFLIP_ATTEMPTS_KEY] = \
		int(GameState.progress.get(COINFLIP_ATTEMPTS_KEY, 0)) + 1
	GameState.add_cash(-COINFLIP_COST)   # saves progress itself
	# Yes to "try again?": they have already been wished luck, so straight back to flipping.
	# ISSUE #534: a retry KEEPS the coins already on screen (showing the last go's faces) so each
	# tails coin tumbles up from tails. Rebuilding here reset every coin to heads before launch.
	if _coinflip_session_active and _coinflip_rects.size() == COINFLIP_COIN_COUNT \
			and _coinflip_container != null and is_instance_valid(_coinflip_container):
		for child in _coinflip_container.get_children():
			if child is CPUParticles2D:   # last go's heads sparkles
				child.queue_free()
		if message_panel != null and message_panel.get_parent() == _ui_layer:
			_ui_layer.move_child(message_panel, _ui_layer.get_child_count() - 1)
		_run_coinflip_sequence()
		return
	_build_coinflip_display()
	if _coinflip_session_active:
		_run_coinflip_sequence()
		return
	_coinflip_session_active = true
	# ISSUE #533: the flip-5 challenge plays the hard-mode draft's Trick House track (was HGSS Mt Moon).
	SoundManagerScript.crossfade_bgm(SoundManagerScript.BGM_DRAFT_TIME,
			COINFLIP_MUSIC_FADE_OUT, COINFLIP_MUSIC_FADE_IN)
	# The box is shown AFTER the row is built so _apply_cash_chip() reads the
	# post-payment balance and the panel ends up on top of the new overlay.
	_pending_ok_action = _run_coinflip_sequence
	_show_message_with_ok(COINFLIP_START_MSG)


## The flipper's music gives way to whatever this map plays right now (nothing, outdoors at
## Bedtime). Safe to call once per session only: it is what closes the session.
func _coinflip_end_session() -> void:
	_coinflip_session_active = false
	var map: Node = get_tree().current_scene
	var back: String = String(map.call("_bgm_now")) if map != null and map.has_method("_bgm_now") else ""
	if back == "":
		SoundManagerScript.fade_out_bgm(COINFLIP_MUSIC_FADE_OUT)
	else:
		SoundManagerScript.crossfade_bgm(back, COINFLIP_MUSIC_FADE_OUT, COINFLIP_MUSIC_FADE_IN)


## No to "try again?".
func _coinflip_walk_away() -> void:
	message_panel.visible = false
	_coinflip_animating = true   # keep input swallowed across the fade
	_coinflip_end_session()
	await _fade_out_coinflip_display()
	if not _coinflip_still_valid():
		return
	_coinflip_animating = false
	if current_npc != null:
		current_npc.refresh_bubble()
	_hide_message()

# Dim overlay + five coins in a row, all showing heads, sitting above the world
# but below the message box.
func _build_coinflip_display() -> void:
	_clear_coinflip_display()

	_coinflip_dim = ColorRect.new()
	_coinflip_dim.color = Color(0, 0, 0, COINFLIP_DIM_ALPHA)
	_coinflip_dim.anchor_right  = 1.0
	_coinflip_dim.anchor_bottom = 1.0
	# IGNORE, like the gift reveal's dim. A STOP overlay eats mouse buttons before
	# they reach the player's _unhandled_input, which is where a click on the
	# message box is turned into a dismiss -- Space worked, clicking did nothing.
	# Nothing is left exposed by letting them through: while the box is up the
	# click dismisses it, and during the flips can_move is false.
	_coinflip_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_coinflip_dim)

	_coinflip_container = Control.new()
	_coinflip_container.anchor_right  = 1.0
	_coinflip_container.anchor_bottom = 1.0
	_coinflip_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_coinflip_container)

	_ensure_back_textures_loaded()   # the coin back doubles as the tails face
	var heads_tex: Texture2D = load(COINFLIP_HEADS_PATH)

	var total_w: float = COINFLIP_COIN_COUNT * COINFLIP_COIN_SIZE.x \
		+ (COINFLIP_COIN_COUNT - 1) * COINFLIP_SEPARATION
	var start_x: float = get_viewport().get_visible_rect().size.x / 2.0 - total_w / 2.0
	var top_y: float = COINFLIP_ROW_CENTER_Y - COINFLIP_COIN_SIZE.y / 2.0

	_coinflip_rects.clear()
	for i in COINFLIP_COIN_COUNT:
		var rect := TextureRect.new()
		rect.texture             = heads_tex
		# Same forced-size pattern as the gift coin reveal: EXPAND_IGNORE_SIZE plus
		# STRETCH_SCALE with size and custom_minimum_size both set, so the coin
		# renders at exactly COINFLIP_COIN_SIZE whatever the source dimensions are.
		rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode        = TextureRect.STRETCH_SCALE
		rect.custom_minimum_size = COINFLIP_COIN_SIZE
		rect.size                = COINFLIP_COIN_SIZE
		rect.position            = Vector2(start_x + i * (COINFLIP_COIN_SIZE.x + COINFLIP_SEPARATION), top_y)
		# Centre pivot, so the squash reads as a spin about the coin's middle
		# rather than it sliding up off its own top edge.
		rect.pivot_offset        = COINFLIP_COIN_SIZE / 2.0
		rect.mouse_filter        = Control.MOUSE_FILTER_IGNORE
		_coinflip_container.add_child(rect)
		_coinflip_rects.append(rect)

	# Keep the message box above the overlay it was just given.
	if message_panel != null and message_panel.get_parent() == _ui_layer:
		_ui_layer.move_child(message_panel, _ui_layer.get_child_count() - 1)

# The run itself, from the first launch through to the result message.
func _run_coinflip_sequence() -> void:
	message_panel.visible = false
	_coinflip_animating = true

	# Rolled up front so the landing texture is decided before anything moves.
	# The pity go skips the rolls entirely and lands all five heads.
	var forced_win: bool = int(GameState.progress.get(COINFLIP_ATTEMPTS_KEY, 0)) >= COINFLIP_PITY
	var results: Array = []
	var heads: int = 0
	for i in COINFLIP_COIN_COUNT:
		var landed_heads: bool = forced_win or (randi() % 2 == 0)
		results.append(landed_heads)
		if landed_heads:
			heads += 1
	var all_heads: bool = heads == COINFLIP_COIN_COUNT

	# ISSUE #35: both durations go through item_time() so the Options speed preset
	# scales them by the SAME factor and the overlap between coins is preserved.
	var flight: float  = GameState.item_time(COINFLIP_FLIP_DURATION)
	var stagger: float = GameState.item_time(COINFLIP_STAGGER)
	for i in COINFLIP_COIN_COUNT:
		if i >= _coinflip_rects.size():
			_coinflip_animating = false   # display torn down mid-launch — never stay locked
			return
		# Deliberately NOT awaited — each coin owns its own tweens so they overlap.
		_coinflip_launch_one(_coinflip_rects[i], results[i], flight)
		if i < COINFLIP_COIN_COUNT - 1:
			await get_tree().create_timer(stagger).timeout
	# The last coin was launched a moment ago; wait out its whole flight, then
	# hold every face on screen before saying anything about the result. A win
	# earns the full beat; a loss is already obvious and moves on sooner.
	await get_tree().create_timer(flight).timeout
	var hold: float = COINFLIP_HOLD if all_heads else COINFLIP_HOLD_LOSS
	await get_tree().create_timer(GameState.item_time(hold)).timeout

	if not _coinflip_still_valid():
		return

	if all_heads:
		# Win: the coins stay up. Confetti first, then the message over the top.
		await _coinflip_celebrate()
		if not _coinflip_still_valid():
			return
		_coinflip_animating = false
		_pending_ok_action = _on_coinflip_prize_ack
		_show_message_with_ok(COINFLIP_WIN_MSG)
	else:
		# Loss: the coins stay up and the music plays on while they decide.
		_coinflip_animating = false
		_show_message_with_choices(_coinflip_loss_text(COINFLIP_COIN_COUNT - heads) + COINFLIP_RETRY_ASK)

# Guard for every resume point in the chain above. The awaits span seconds, and
# anything that tears the map down in the meantime (a scene change, the message
# box being rebuilt) must abandon the run rather than talk to freed nodes.
func _coinflip_still_valid() -> bool:
	if message_panel == null or not is_instance_valid(message_panel):
		_coinflip_animating = false
		return false
	return true

# One coin: arc up and back down while squashing through COINFLIP_SPINS
# rotations, then settle on its rolled face. Mirrors the in-match flip_coin()
# squash-and-swap, with the arc and the flip tween sharing one duration so the
# coin lands exactly as it stops spinning.
func _coinflip_launch_one(rect: TextureRect, landed_heads: bool, flight: float) -> void:
	if rect == null or not is_instance_valid(rect):
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_coin_flip_sound)

	var heads_tex: Texture2D = load(COINFLIP_HEADS_PATH)
	var tails_tex: Texture2D = _coinback_texture
	var start_y: float = rect.position.y

	var pos_tween := create_tween()
	pos_tween.tween_property(rect, "position:y", start_y - COINFLIP_ARC_HEIGHT, flight / 2.0).set_ease(Tween.EASE_OUT)
	pos_tween.tween_property(rect, "position:y", start_y, flight / 2.0).set_ease(Tween.EASE_IN)

	# 3D COINS (user, 2026-11-30): the coin tumbles end over end as a solid coin (Spin3D, horizontal
	# axis) through the same COINFLIP_SPINS half-turns, landing on its rolled face.
	var spin := Spin3D.overlay_on(rect, heads_tex, tails_tex, "average", true)
	# A retry launches from whatever face the last go left up - a tails coin must not
	# blink to heads as it takes off.
	spin.angle = 0.0 if rect.texture == heads_tex else PI
	var flip_tween := create_tween()
	spin.turn_to(flip_tween, COINFLIP_SPINS, landed_heads, flight)

	await flip_tween.finished
	if rect == null or not is_instance_valid(rect):
		return
	Spin3D.clear(rect)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_coin_land_sound)

	# The spin ends on whichever face the parity landed on, so the result face is
	# always set explicitly rather than left to the loop.
	rect.texture = heads_tex if landed_heads else tails_tex
	rect.scale.y = 1.0
	if landed_heads:
		_start_coinflip_sparkle(rect)

func _coinflip_loss_text(tails: int) -> String:
	match tails:
		1: return "Wow that was so close!!"
		2: return "Very close there, almost had it!"
		3: return "No luck at all this time."
		4: return "That's some tough luck there."
		_: return "Wow incredibly unlucky!!!"

# OK on the win message: fade the coins away, bank the prize, then hand it over
# through the ordinary gift pipeline (_pending_gift_display is what the NEXT OK
# press picks up, giving the usual coin flip reveal and "You received the..." box).
func _on_coinflip_prize_ack() -> void:
	message_panel.visible = false
	_coinflip_animating = true   # keep input swallowed across the fade
	_coinflip_end_session()
	await _fade_out_coinflip_display()
	if not _coinflip_still_valid():
		return
	_coinflip_animating = false

	GameState.add_coin_to_collection(COINFLIP_PRIZE_COIN)
	GameState.progress[COINFLIP_WON_FLAG] = true
	GameState.save_progress()   # add_coin doesn't save if the coin was already owned

	_prepare_gift_display("coin", COINFLIP_PRIZE_COIN)
	_show_message_with_ok(COINFLIP_PRIZE_MSG)

# ------------------------------------------------------------
# COIN FLIPPER — EFFECTS
# ------------------------------------------------------------

# Gold sparkle over a coin that landed heads. Same shape as the gift reveal's
# holo sparkle, but the colour is fixed — every coin here is the gold Pokeball.
func _start_coinflip_sparkle(rect: TextureRect) -> CPUParticles2D:
	if _coinflip_container == null or not is_instance_valid(_coinflip_container):
		return null

	var particles := CPUParticles2D.new()
	_coinflip_container.add_child(particles)
	particles.global_position       = rect.global_position + rect.size / 2.0
	particles.z_index               = 5
	particles.amount                = 20
	particles.lifetime              = 0.9
	particles.one_shot              = false
	particles.explosiveness         = 0.0
	particles.emitting              = true
	particles.emission_shape        = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = rect.size / 2.0
	particles.direction             = Vector2(0, 0)
	particles.initial_velocity_min  = 0.0
	particles.initial_velocity_max  = 0.0
	particles.gravity               = Vector2(0, 0)
	particles.scale_amount_min      = 3.0
	particles.scale_amount_max      = 6.0

	var bright: Color = COINFLIP_SPARKLE_COLOUR.lightened(1)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(bright.r, bright.g, bright.b, 0.0))
	gradient.add_point(0.3, COINFLIP_SPARKLE_COLOUR)
	gradient.add_point(0.5, bright)
	gradient.set_color(3, Color(COINFLIP_SPARKLE_COLOUR.r, COINFLIP_SPARKLE_COLOUR.g, COINFLIP_SPARKLE_COLOUR.b, 0.0))
	particles.color_ramp = gradient

	return particles

# Five heads: applause plus a confetti cannon fired in from each side. Returns
# once the burst has finished climbing, which is when the win message goes up —
# the pixels keep falling behind it.
func _coinflip_celebrate() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_confetti_applause)
	_spawn_confetti_cannon(true)
	_spawn_confetti_cannon(false)
	await get_tree().create_timer(COINFLIP_CONFETTI_LAUNCH).timeout

# ISSUE #516: the rare blue Munchlax coin from the juice bar gets the five-heads party: applause and a
# confetti cannon from each side, over the coin reveal. The holder frees itself once the pixels are gone.
func _juice_blue_celebrate() -> void:
	if _ui_layer == null or not is_instance_valid(_ui_layer):
		return
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = 50
	_ui_layer.add_child(holder)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_confetti_applause)
	_spawn_confetti_cannon(true, holder)
	_spawn_confetti_cannon(false, holder)
	# Bound to the holder, so a scene change that frees it can't leave a timer pointing at it.
	var holder_tw := holder.create_tween()
	holder_tw.tween_interval(COINFLIP_CONFETTI_LIFETIME + 0.5)
	holder_tw.tween_callback(holder.queue_free)

# One party-popper burst: every pixel leaves the muzzle at once (one_shot with
# full explosiveness), angled across the screen and up, and gravity alone turns
# the climb into an arc that drops off the bottom.
func _spawn_confetti_cannon(from_left: bool, parent: Node = null) -> CPUParticles2D:
	if parent == null:
		parent = _coinflip_container
	if parent == null or not is_instance_valid(parent):
		return null

	var screen: Vector2 = get_viewport().get_visible_rect().size
	var particles := CPUParticles2D.new()
	parent.add_child(particles)

	# Muzzle just off the edge, so the pixels fly IN rather than appearing mid-air.
	particles.position = Vector2(
		-40.0 if from_left else screen.x + 40.0,
		screen.y * COINFLIP_CONFETTI_MUZZLE_Y
	)
	particles.z_index               = 6   # over the coins
	particles.amount                = COINFLIP_CONFETTI_AMOUNT
	particles.lifetime              = COINFLIP_CONFETTI_LIFETIME
	particles.one_shot              = true
	particles.explosiveness         = 1.0
	particles.emission_shape        = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 30.0
	particles.direction             = Vector2(1.0 if from_left else -1.0, COINFLIP_CONFETTI_AIM_Y).normalized()
	particles.spread                = COINFLIP_CONFETTI_SPREAD
	particles.initial_velocity_min  = COINFLIP_CONFETTI_SPEED_MIN
	particles.initial_velocity_max  = COINFLIP_CONFETTI_SPEED_MAX
	particles.gravity               = Vector2(0, COINFLIP_CONFETTI_GRAVITY)
	# No texture, so each particle draws as a plain square scaled to this — the
	# "pixel" look, same as the sparkle emitters.
	particles.scale_amount_min      = COINFLIP_CONFETTI_PIXEL_MIN
	particles.scale_amount_max      = COINFLIP_CONFETTI_PIXEL_MAX
	# color_initial_ramp assigns each particle ONE colour at birth;
	# color_ramp is deliberately left unset so that colour never changes.
	particles.color_initial_ramp    = _confetti_colour_ramp()
	particles.emitting              = true

	return particles

# The confetti palette as a Gradient for color_initial_ramp. CONSTANT
# interpolation matters: with the default blend a particle sampling between two
# stops would come out a muddy mix, instead of one of the eight colours.
func _confetti_colour_ramp() -> Gradient:
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	var colours := PackedColorArray()
	var n: int = COINFLIP_CONFETTI_COLOURS.size()
	for i in n:
		offsets.append(float(i) / float(n))
		colours.append(COINFLIP_CONFETTI_COLOURS[i])
	gradient.offsets = offsets
	gradient.colors  = colours
	return gradient

# ------------------------------------------------------------
# COIN FLIPPER — TEARDOWN
# ------------------------------------------------------------

# Fades the dimmed coin screen back to the overworld, then frees it.
func _fade_out_coinflip_display() -> void:
	var has_container: bool = _coinflip_container != null and is_instance_valid(_coinflip_container)
	var has_dim: bool = _coinflip_dim != null and is_instance_valid(_coinflip_dim)
	if not has_container and not has_dim:
		return   # a tween with no tweeners never emits finished

	var duration: float = GameState.item_time(COINFLIP_FADE)
	var tween := create_tween()
	tween.set_parallel(true)
	if has_container:
		tween.tween_property(_coinflip_container, "modulate:a", 0.0, duration)
	if has_dim:
		tween.tween_property(_coinflip_dim, "color:a", 0.0, duration)
	await tween.finished
	_clear_coinflip_display()

# Removes the coin row and its dim overlay. Safe to call when nothing is up —
# _hide_message() runs it on every dismissal.
func _clear_coinflip_display() -> void:
	_coinflip_rects.clear()
	if _coinflip_container != null and is_instance_valid(_coinflip_container):
		_coinflip_container.queue_free()
	_coinflip_container = null
	if _coinflip_dim != null and is_instance_valid(_coinflip_dim):
		_coinflip_dim.queue_free()
	_coinflip_dim = null

# ============================================================
# DECK VALIDATION (opponent restrictions)
# ============================================================

func _current_player_deck_path() -> String:
	var f := FileAccess.open(GameState.PLAYER_CURRENT_DATA_PATH, FileAccess.READ)
	if f == null:
		return ""
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return ""
	var deck_name := String(parsed.get("deck", ""))
	if deck_name == "":
		return ""
	return GameState.PLAYER_DECKS_FOLDER + deck_name + ".json"

# Called when the player's deck fails validation against the opponent's
# restrictions. Picks the most useful display flavour and shows it,
# then releases all interaction state once the popup is closed.
#
# mode == "banned"  → grid of the NPC's banlist           (title: "Banned cards")
# mode == "invalid" → grid of player's offending cards    (title: "Cards in your deck that aren't allowed")
# mode == "missing" → text-only message via the messagebox (no grid)
func _handle_deck_validation_failure(v_result: Dictionary) -> void:
	var mode := String(v_result.get("mode", ""))

	# Missing-only failure: re-use the standard messagebox with OK.
	if mode == "missing":
		var lines: Array = v_result.get("missing_lines", [])
		var body := "You can't battle me yet:\n\n" + "\n".join(lines)
		_show_message_with_ok(body)
		return

	# Banned / invalid → hide the Yes/No box and open the card-grid popup.
	message_panel.visible = false
	_validation_popup_active = true

	var title := ""
	var card_ids: Array = []
	var rule_lines: Array = v_result.get("rule_lines", [])
	var body_lines: Array = []
	for ln in rule_lines:
		body_lines.append(String(ln))

	if mode == "banned":
		title = "Banned cards"
		card_ids = v_result.get("banned_cards", [])
		if body_lines.is_empty():
			body_lines = ["These cards aren't allowed in your deck for this battle."]
	else:
		title = "Cards in your deck that aren't allowed"
		card_ids = v_result.get("invalid_cards", [])

	# If there are also missing-requirement lines, append them so the player
	# sees the full picture in one popup.
	var missing_lines: Array = v_result.get("missing_lines", [])
	for ml in missing_lines:
		body_lines.append(String(ml))

	var on_closed := Callable(self, "_on_validation_popup_closed")
	_validation_popup_node = DeckValidationPopup.show_popup(
		_ui_layer, title, card_ids, body_lines, on_closed
	)

func _on_validation_popup_closed() -> void:
	_validation_popup_active = false
	_validation_popup_node = null
	# Roll the player and opponent back to free-roam — same cleanup as
	# pressing "No" on the original challenge dialog.
	_hide_message()

# ============================================================
# DEBUG / TESTING CHEATS (overworld only)
# ------------------------------------------------------------
# DEL opens the debug menu (Scripts/Utilities/Debug_Menu.gd): time of day, jump
# to a date, set cash, +1 defeated, the TEST match, the placement tool's three
# modes and the name cheats are all buttons on it, and those buttons call the
# debug_* functions below. The most used also keep keys: H/J/K/L time of day,
# 1-0 - = days 1-12, [ day 0, F placement (edit), N placement (create screen).
#
# A date or time change resets the current-period defeated count to 0, then
# reloads the active map scene in place so its date/time characters are
# rebuilt, with the player restored to the exact spot they were standing.
#
# Lives here in the MapManager autoload so it applies to every map
# scene without per-scene duplication. Guarded twice: it fires ONLY in
# overworld map scenes, so it never interferes with battles/menus, and
# ONLY while DebugMode.is_enabled() (Debug_Mode.gd), so a release build
# has no debug menu at all.
# ============================================================

const _MAP_SCENES_PREFIX := "res://Scenes/Map_Scenes/"

var _debug_defeated_label: Label = null
var _debug_label_token: int = 0

## True while the debug placement editor is on screen. BaseMapScene checks this so
## its Escape/Enter menu handling stands down -- both live in _input(), and relying
## on propagation order to decide which one wins would be a coin toss.
func is_placement_tool_open() -> bool:
	return _placement_tool != null and is_instance_valid(_placement_tool)


## True while the DEL debug menu is on screen. BaseMapScene stands down for it the
## same way it does for the placement tool.
func is_debug_menu_open() -> bool:
	return _debug_menu != null and is_instance_valid(_debug_menu)


## The phone map opens only in a map scene, with the player free to walk: not over a
## message, cutscene, the main menu, fishing or either debug tool.
func _can_open_world_map() -> bool:
	# The TCG Tracker App comes from registering at the Town Hall (_handle_registration).
	if not GameState.has_item(TRACKER_ITEM):
		return false
	if WorldMap.is_open() or cutscene_active or overworld_paused:
		return false
	if is_placement_tool_open() or is_debug_menu_open():
		return false
	var current := get_tree().current_scene
	if current == null or not String(current.scene_file_path).begins_with(_MAP_SCENES_PREFIX):
		return false
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return false
	return not ("can_move" in _player) or _player.can_move


## TEMPORARY [MAP] button on the Escape menu (2026-12-09, user: touch play has no M key; a proper
## "phone" button with apps will replace it). `close_menu` is the menu overlay's close callback:
## the menu zooms back out to the map first, then the phone map opens - if it still may.
## Lives here, not on the menu, because the menu is freed while the close runs.
func open_world_map_from_menu(close_menu: Callable) -> void:
	if close_menu.is_valid():
		await close_menu.call()
	await get_tree().process_frame
	if _can_open_world_map():
		WorldMap.open(get_tree().current_scene, _player)


## Open the debug placement editor in one of PlacementTool.Mode's modes. It closes
## itself and restores the camera, the player's movement and any grabbed actor's
## collision on the way out.
func _open_placement_tool(mode: int) -> void:
	if _placement_tool != null and is_instance_valid(_placement_tool):
		return
	if _opponents_container == null or not is_instance_valid(_opponents_container):
		print("PlacementTool: no actor container on this map")
		return
	_placement_tool = PlacementTool.new()
	get_tree().current_scene.add_child(_placement_tool)
	_placement_tool.setup(_map_data, _opponents_container, _player, mode)
	print("PlacementTool: open on %s" % _map_data)


func _unhandled_input(event: InputEvent) -> void:
	# The phone map (World_Map.gd) -- a player feature, so it sits above the debug gate.
	# M, or the pad's Back / View button.
	if UIInput.is_world_map(event) and _can_open_world_map():
		get_viewport().set_input_as_handled()
		WorldMap.open(get_tree().current_scene, _player)
		return

	# Developer-only. Without this gate an exported build would let anyone open the
	# debug menu and mint cash, skip time or launch a test match. See Debug_Mode.gd for
	# how debug mode is switched on and off — in the editor it is always on.
	if not DebugMode.is_enabled():
		return

	if not (event is InputEventKey and event.pressed and not event.is_echo()):
		return

	var current := get_tree().current_scene
	if current == null:
		return
	if not String(current.scene_file_path).begins_with(_MAP_SCENES_PREFIX):
		return

	# The placement tool and the menu own the keyboard while they are open, and both
	# are full of text boxes.
	if is_placement_tool_open() or is_debug_menu_open():
		return

	# Not over a message box, cutscene or the main menu: they hold the player still
	# too, and the debug menu (or a map reload) would let the player walk away from them.
	if _player != null and is_instance_valid(_player) and "can_move" in _player and not _player.can_move:
		return

	# DEL opens the debug menu, which has a button for everything. The most used ones
	# also keep a key of their own:
	#   H J K L ;     time of day: Morning / Afternoon / Evening / Night / Bedtime
	#   1-9 0 - =     day 1-12        [   day 0 (the match-effects test day)
	#   F             placement tool, edit mode
	#   N             placement tool, straight to the create screen
	var new_time := ""
	var new_date := -1
	match event.keycode:
		KEY_DELETE:
			get_viewport().set_input_as_handled()
			_open_debug_menu()
			return
		KEY_F, KEY_N:
			if event.ctrl_pressed:
				return
			get_viewport().set_input_as_handled()
			debug_open_placement_tool(PlacementTool.Mode.EDIT if event.keycode == KEY_F else PlacementTool.Mode.NEW)
			return
		KEY_H: new_time = "Morning"
		KEY_J: new_time = "Afternoon"
		KEY_K: new_time = "Evening"
		KEY_L: new_time = "Night"
		KEY_SEMICOLON: new_time = "Bedtime"
		KEY_1, KEY_KP_1: new_date = 1
		KEY_2, KEY_KP_2: new_date = 2
		KEY_3, KEY_KP_3: new_date = 3
		KEY_4, KEY_KP_4: new_date = 4
		KEY_5, KEY_KP_5: new_date = 5
		KEY_6, KEY_KP_6: new_date = 6
		KEY_7, KEY_KP_7: new_date = 7
		KEY_8, KEY_KP_8: new_date = 8
		KEY_9, KEY_KP_9: new_date = 9
		KEY_0, KEY_KP_0: new_date = 10
		KEY_MINUS:       new_date = 11
		KEY_EQUAL:       new_date = 12
		KEY_BRACKETLEFT: new_date = 0
		_:
			return
	get_viewport().set_input_as_handled()
	if new_date != -1:
		debug_set_date(new_date)
	else:
		debug_set_time(new_time)


# ---- DEL debug menu: opening, closing, and what its buttons call ----------------

func _open_debug_menu() -> void:
	if is_debug_menu_open():
		return
	_debug_menu = DebugMenu.new()
	get_tree().current_scene.add_child(_debug_menu)
	# The player polls WASD straight from the OS, so typing into the cash box would
	# walk them without this.
	if _player != null and is_instance_valid(_player):
		_player.lock_movement()


func close_debug_menu() -> void:
	if not is_debug_menu_open():
		return
	# remove_child before queue_free, so is_debug_menu_open() is false straight away
	# rather than at the end of the frame.
	if _debug_menu.get_parent() != null:
		_debug_menu.get_parent().remove_child(_debug_menu)
	_debug_menu.queue_free()
	_debug_menu = null
	if _player != null and is_instance_valid(_player):
		_player.unlock_movement()


func debug_set_time(time_name: String) -> void:
	_debug_set_date_time(-1, time_name)


func debug_set_date(date: int) -> void:
	_debug_set_date_time(date, "")


## Changing date/time wipes the current-period time points, mirroring what
## advance_time() does, then reloads the map in place so its date/time characters
## are rebuilt with the player standing where they were.
func _debug_set_date_time(new_date: int, new_time: String) -> void:
	var current := get_tree().current_scene
	close_debug_menu()
	if new_date != -1:
		GameState.progress["date"] = new_date
		print("DEBUG: date set to ", new_date)
	else:
		GameState.progress["time"] = new_time
		print("DEBUG: time set to ", new_time)
	GameState.progress["time_points"] = 0
	GameState.save_progress()
	if current != null:
		_debug_reload_map_in_place(current)


func debug_set_cash(amount: int) -> void:
	GameState.add_cash(amount - GameState.get_cash(), false)
	print("DEBUG: cash = ", GameState.get_cash())


func debug_set_fish_coins(amount: int) -> void:
	GameState.add_fish_coins(amount - GameState.get_fish_coins())
	print("DEBUG: fish coins = ", GameState.get_fish_coins())

## Takes the same path as a released fish: the hand and colour move on the spot, and reaching
## the next slot blacks the screen out and rebuilds the map.
func debug_add_time_points() -> void:
	GameState.add_time_points(GameState.TIME_POINTS_FIRST_WIN)
	print("DEBUG: time points = ", GameState.get_time_points(), " of ", GameState.time_points_to_advance())
	if GameState.time_slot_change_due():
		close_debug_menu()
		_change_time_slot_under_fade()
	else:
		_refresh_time_visuals()


## DEBUG: puts the clock at `hours` (8.0 .. 31.9; 22.98 = 10:59pm, 25.0 = 1am). Picks the slot that
## hour falls in and the MOST whole time points that do not pass it, so the next point tips the clock
## over: "10:59pm" on a 40-point day lands on 10:54pm (29 points), and one pack (+1) makes it 11pm.
## Returns false if the hour is out of range. Reloads the map only if the slot changed.
func debug_set_clock(hours: float) -> bool:
	if hours < 8.0 or hours > GameState.CLOCK_LATEST_HOUR:
		return false
	var slot := GameState.clock_slot_at(hours)
	var start: float = GameState.CLOCK_SLOT_START.get(slot, 8.0)
	var target: int = GameState.time_points_to_advance()
	var points := int(floor((hours - start) / GameState.CLOCK_HOURS_PER_SLOT * float(target) + 0.0001))
	points = maxi(points, 0)
	if slot != "Bedtime":
		points = mini(points, target - 1)   # never reach the next slot's first point
	_debug_set_slot_and_points(slot, points)
	return true


## DEBUG: the exact time points in the current slot. Enough to finish the slot moves time on under
## the usual fade (with any spare carried over), like a real win would.
func debug_set_time_points(points: int) -> void:
	GameState.progress["time_points"] = maxi(points, 0)
	GameState.save_progress()
	print("DEBUG: time points = ", GameState.get_time_points(), " of ", GameState.time_points_to_advance())
	if GameState.time_slot_change_due():
		close_debug_menu()
		_change_time_slot_under_fade()
	else:
		_refresh_time_visuals()


func _debug_set_slot_and_points(slot: String, points: int) -> void:
	var changed: bool = GameState.get_time() != slot
	GameState.progress["time"] = slot
	GameState.progress["time_points"] = points
	GameState.save_progress()
	print("DEBUG: clock set to ", slot, " + ", points, " points (", GameState.clock_hours(), "h)")
	if changed:
		var current := get_tree().current_scene
		close_debug_menu()
		if current != null:
			_debug_reload_map_in_place(current)
	else:
		_refresh_time_visuals()


func debug_start_test_match() -> void:
	var current := get_tree().current_scene
	close_debug_menu()
	if current != null:
		_start_test_match(current)


func debug_open_placement_tool(mode: int) -> void:
	close_debug_menu()
	_open_placement_tool(mode)


# ============================================================
# FISHING
# ============================================================
# Started by a FishingZone when the player lets go of Space inside one of its rects
# (`bait`: what they picked from the hold-Space cards, "" = none). The sequence node owns
# itself from there and calls finish_fishing() when it ends.

func start_fishing(direction: String, bait: String = "") -> void:
	if _fishing != null and is_instance_valid(_fishing):
		return
	if _player == null or not is_instance_valid(_player):
		return
	var map_root: Node = _player.get_parent()
	if map_root == null:
		return
	# Both halves of the lock. cutscene_active is what keeps the player frozen while a
	# "the line snapped" box is dismissed mid-retract -- _hide_message() restores
	# can_move as `not cutscene_active`.
	cutscene_active = true
	_player.lock_movement()
	_fishing = FishingMinigame.new()
	_fishing.name = "FISHING"
	_fishing.setup(_player, direction, _map_data, bait)
	map_root.add_child(_fishing)


## `call_delay`: seconds to wait before any FISH milestone call rings -- the minigame
## passes how long its last floating label still has to run, so the phone never
## covers "Maximum X caught".
func finish_fishing(call_delay: float = 0.0) -> void:
	_fishing = null
	# The fish has gone back or been sent, so its point counts from here. Enough points for a
	# new slot rebuilds the map under a blackout, which rings any call itself afterwards.
	if GameState.time_slot_change_due():
		_change_time_slot_under_fade(call_delay)
		return
	cutscene_active = false
	if _player != null and is_instance_valid(_player):
		_player.unlock_movement()
	_refresh_time_visuals()
	ring_fish_shop_calls(call_delay)


## Consumed by the next BaseMapScene._ready(), which fades the rebuilt map up out of black.
var time_fade_in_pending: bool = false
## TWEAKABLE -- seconds to fade to black before a time-slot change rebuilds the map.
const TIME_FADE_OUT_SECONDS := 0.5


## Blacks the screen out, moves the time slot on and rebuilds the map around the player, so
## everyone and everything on it matches the new slot. `delay` lets floating labels finish.
func _change_time_slot_under_fade(delay: float = 0.0) -> void:
	cutscene_active = true
	if _player != null and is_instance_valid(_player):
		_player.lock_movement()
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	var layer := CanvasLayer.new()
	layer.layer = 90
	var sheet := ColorRect.new()
	sheet.color = Color(0, 0, 0, 0)
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(sheet)
	get_tree().current_scene.add_child(layer)
	var fade := sheet.create_tween()
	fade.tween_property(sheet, "color:a", 1.0, TIME_FADE_OUT_SECONDS)
	await fade.finished
	GameState.settle_time_points()
	time_fade_in_pending = true
	reload_map_in_place()


## Points were added while the map stayed loaded: rebuild under a blackout if they reach a new
## slot, otherwise just nudge the colour and lights.
func apply_time_on_map() -> void:
	# A cast paused under the menu: finish_fishing() applies it once the fish has gone.
	if is_fishing():
		return
	if GameState.time_slot_change_due():
		_change_time_slot_under_fade()
	else:
		_refresh_time_visuals()


func _refresh_time_visuals() -> void:
	var map := get_tree().current_scene
	if map != null and map.has_method("refresh_time_visuals"):
		map.refresh_time_visuals()


## Rings every FISH milestone call that is due (FishShopCalls.pending), one after the
## other, with the player frozen from the moment fishing ends until the last one hangs
## up. Each is marked rung BEFORE it plays, so nothing can ring twice. Does nothing
## when no call is due, which is almost every catch.
func ring_fish_shop_calls(delay: float = 0.0) -> void:
	var due := FishShopCalls.pending()
	if due.is_empty() or _player == null or not is_instance_valid(_player):
		return
	cutscene_active = true
	_player.lock_movement()
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	for milestone in due:
		GameState.mark_fish_shop_call_rung(milestone)
		var config := FishShopCalls.build_config(milestone)
		if config.is_empty():
			FishShopCalls.unlock_without_call(milestone)
			continue
		var call := PhoneCall.play_call(get_tree().current_scene, config)
		if call != null and not call.is_finished():
			await call.finished
	cutscene_active = false
	if _player != null and is_instance_valid(_player):
		_player.unlock_movement()


## The map data name of the map currently loaded ("Celeste_Harbour", "Fish_Shop", ...).
func get_map_data() -> String:
	return _map_data


func is_fishing() -> bool:
	return _fishing != null and is_instance_valid(_fishing)

# Launches an instant TEST match from the overworld. Both the player and the
# opponent draw from user://Player_Decks/TEST.json, and the opponent's metadata
# is synthesized (no NPC JSON is consulted). Goes through the normal intro so
# all GameState transition fields are populated the same way a real battle sets
# them up.
func _start_test_match(current: Node) -> void:
	var deck_path := GameState.PLAYER_DECKS_FOLDER + "TEST.json"
	if not FileAccess.file_exists(deck_path):
		print("DEBUG: TEST match aborted — no deck at ", deck_path, " (create one in the deck builder named 'TEST')")
		_debug_flash_defeated_label_text("No TEST deck found!")
		return

	# Capture the player's current spot so returning from the match lands here.
	var pos: Vector2 = _player.position if _player != null else Vector2.ZERO
	var player := current.get_node_or_null("Player")
	if player is Node2D:
		pos = player.position

	GameState.test_match_mode            = true
	GameState.current_opponent_name      = "TEST OPPONENT"
	GameState.current_opponent_deck      = "TEST"
	GameState.current_opponent_map = ""
	GameState.player_position            = pos
	GameState.returning_from_battle      = false
	GameState.return_map_scene_path      = _map_scene_path
	GameState.last_battled_opponent_entry = GameState.build_test_opponent_data()
	GameState.clear_match_series()

	print("DEBUG: launching TEST match (player + opponent both use 'TEST' deck)")

	_hide_message()
	SoundManagerScript.stop_bgm()
	get_tree().call_group(MAP_AMBIENCE_GROUP, "silence", MATCH_START_AMBIENCE_FADE)

	# OLD: the overworld broke into pixels, then the separate intro scene loaded.
	# await PixelDissolve.out_to_scene(MATCH_INTRO_SCENE)
	# One unbroken flow instead: zoom-blur, VS, decks, shuffle, deal (Match_Transition.gd).
	await MatchTransition.start_from_overworld(_player)

# Reloads the supplied map scene, restoring the player to their current
# spot/direction via the same menu-return path every map scene honours
# in its _ready().
# ============================================================
# STORY REMINDER CALLS
# ============================================================
# Checked a couple of times a second: when a reminder is owed (the café breakfast,
# CafeBreakfastCutscene.reminder_due) it rings the moment the player is free -- no
# cutscene, message box, menu, fishing or door transition in the way.

## TWEAKABLE — seconds between checks.
const REMINDER_CHECK_INTERVAL := 0.5
var _reminder_check_timer: float = 0.0
var _ringing_reminder: bool = false


func _process(delta: float) -> void:
	_reminder_check_timer -= delta
	if _reminder_check_timer > 0.0:
		return
	_reminder_check_timer = REMINDER_CHECK_INTERVAL
	_try_story_reminder()


func _try_story_reminder() -> void:
	if _ringing_reminder or cutscene_active or overworld_paused or _validation_popup_active or _fishing != null:
		return
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree() or not _player.can_move:
		return
	if message_panel == null or not is_instance_valid(message_panel) or message_panel.visible:
		return
	var call_id := CafeBreakfastCutscene.reminder_due()
	if call_id == "":
		call_id = RegistrationReminders.reminder_due()   # day 3: get to the Town Hall
	if call_id != "":
		_ring_story_reminder(call_id)


func _ring_story_reminder(call_id: String) -> void:
	_ringing_reminder = true
	var host: Node = _player.get_parent()
	_player.lock_movement()
	cutscene_active = true   # keeps the menu shut for the call
	var call := PhoneCall.play_from_data(host, call_id)
	# Polled rather than awaiting `finished`: a call freed with its map (a quit, a debug jump)
	# never emits it, and this would hang with _ringing_reminder stuck on for the session.
	while call != null and is_instance_valid(call) and call.is_inside_tree() and not call.is_finished():
		await get_tree().process_frame
	_ringing_reminder = false
	# Left the map mid-call (a quit): not marked, so it rings again next time.
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	if RegistrationReminders.is_reminder(call_id):
		RegistrationReminders.reminder_played(call_id)
	else:
		CafeBreakfastCutscene.reminder_played(call_id)
	cutscene_active = false
	if is_instance_valid(_player):
		_player.unlock_movement()


## Reloads the current map with the player standing where they are now, so its
## date/time cast and colour grade are rebuilt (a story beat that moves the clock on).
func reload_map_in_place() -> void:
	var current := get_tree().current_scene
	if current != null:
		_debug_reload_map_in_place(current)


func _debug_reload_map_in_place(current: Node) -> void:
	var scene_path := String(current.scene_file_path)
	var pos: Vector2 = Vector2.ZERO
	var dir: String = "down"
	var player := current.get_node_or_null("Player")
	if player is Node2D:
		pos = player.position
		if player.has_method("get_current_direction"):
			dir = player.get_current_direction()

	GameState.save_menu_return_state(scene_path, pos, dir)
	SceneCache.change_scene(scene_path)

# Shows a big "Time points: N of N" label on the current scene's UI layer
# for 2 seconds. Re-pressing C refreshes the text and restarts the timer.
func _debug_flash_defeated_count() -> void:
	if _ui_layer == null or not is_instance_valid(_ui_layer):
		return

	if _debug_defeated_label == null or not is_instance_valid(_debug_defeated_label):
		_debug_defeated_label = Label.new()
		_debug_defeated_label.name = "DebugDefeatedLabel"
		_debug_defeated_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_debug_defeated_label.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
		_debug_defeated_label.add_theme_font_size_override("font_size", 72)
		_debug_defeated_label.add_theme_color_override("font_color", Color.WHITE)
		_debug_defeated_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_debug_defeated_label.add_theme_constant_override("outline_size", 12)
		_debug_defeated_label.anchor_left   = 0.0
		_debug_defeated_label.anchor_right  = 1.0
		_debug_defeated_label.anchor_top    = 0.0
		_debug_defeated_label.anchor_bottom = 0.0
		_debug_defeated_label.offset_top    = 80
		_debug_defeated_label.offset_bottom = 200
		_debug_defeated_label.mouse_filter  = Control.MOUSE_FILTER_IGNORE
		_ui_layer.add_child(_debug_defeated_label)

	_debug_defeated_label.text = "Time points: %d of %d" % [GameState.get_time_points(), GameState.time_points_to_advance()]
	_debug_flash_defeated_label_finish()

# Flashes arbitrary text using the same big centred label as the defeated counter.
func _debug_flash_defeated_label_text(text: String) -> void:
	if _ui_layer == null or not is_instance_valid(_ui_layer):
		return
	if _debug_defeated_label == null or not is_instance_valid(_debug_defeated_label):
		_debug_flash_defeated_count()
	_debug_defeated_label.text = text
	_debug_flash_defeated_label_finish()

# Shared 2-second teardown timer (token pattern) for the defeated label.
func _debug_flash_defeated_label_finish() -> void:
	_debug_label_token += 1
	var my_token: int = _debug_label_token
	await get_tree().create_timer(2.0).timeout
	# Only the most recent C press tears the label down, so rapid presses
	# keep it visible and just reset the 2s countdown.
	if my_token == _debug_label_token and _debug_defeated_label != null and is_instance_valid(_debug_defeated_label):
		_debug_defeated_label.queue_free()
		_debug_defeated_label = null

