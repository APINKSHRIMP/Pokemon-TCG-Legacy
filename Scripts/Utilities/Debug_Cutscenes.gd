class_name DebugCutscenes
extends RefCounted

## The debug menu's CUTSCENES page: every cutscene in the game, every variation, one
## button each.
##
## THIS REWRITES THE OPEN SAVE'S STORY STATE (intro answers, story flags, the date) --
## use a throwaway save slot.
##
## Adding a cutscene: an entry in entries() and a match branch in launch().

const HARBOUR := "res://Scenes/Map_Scenes/Celeste_Harbour.tscn"
const HOUSE_DOWN := "res://Scenes/Map_Scenes/Player_House_Downstairs.tscn"
const CARD_MART := "res://Scenes/Map_Scenes/Card_Mart.tscn"
const FISH_SHOP := "res://Scenes/Map_Scenes/Fish_Shop.tscn"
const WINDMILL := "res://Scenes/Map_Scenes/Windmill.tscn"
const TOWN_HALL := "res://Scenes/Map_Scenes/TownHall.tscn"
const TOWN_HALL_BESIDE_ALEX := Vector2(271.0, 162.0)
const TOWN_HALL_BESIDE_ELLIE := Vector2(195.0, 162.0)

const HALL := "res://Scenes/Map_Scenes/Gym_Challenge_Hall.tscn"
const NEO_HALL := "res://Scenes/Map_Scenes/Neo_Tournament_Hall.tscn"
const AT_CLAIRS_TABLE := Vector2(0.0, 44.0)
const BY_THE_LAKE := Vector2(0.0, 72.0)
const HALL_BY_GIOVANNI := Vector2(413.0, 208.0)
const HOUSE_BY_THE_MAT := Vector2(200.0, 160.0)
const BEDROOM := "res://Scenes/Map_Scenes/Player_House_Upstairs.tscn"
const WINDMILL_PLAYER_POS := Vector2(350.0, 130.0)
const FRIEND_HOUSE := "res://Scenes/Map_Scenes/%s_House_Downstairs.tscn"
const FOREST := "res://Scenes/Map_Scenes/Verdant_Forest.tscn"
const SILVER_CITY := "res://Scenes/Map_Scenes/Port_Silver.tscn"
const PASSPORT := "res://Scenes/Intro_And_Animation_Scenes/Passport_Scene.tscn"
const PLANE := "res://Scenes/Intro_And_Animation_Scenes/Plane_Scene.tscn"
const FOREST_BY_KEY_CAMPER := Vector2(3590.0, 440.0)
const FOREST_BY_WINDMILL_DOOR := Vector2(3516.0, -90.0)
## Seconds after the new map appears before a talk-started cutscene is kicked off.
const AUTO_START_DELAY := 0.7
## Where _go_beside puts the player.
const BESIDE := Vector2(-60.0, 0.0)
## Where somebody stands to be told something.
const IN_FRONT := Vector2(0.0, 34.0)

## Every story key a cutscene reads.
const STORY_KEYS := [
	UITheme.SILVER_GOLD_FLAG, SilverStory.COLOURS_TOLD_FLAG,
	"taxi_intro_pending", "show_intro_house_message", GameState.ARRIVAL_NIGHT_KEY,
	OllyIntroCutscene.STAGE_KEY, OllyIntroCutscene.MEET_KEY, OllyIntroCutscene.GIFT_DONE_KEY,
	GameState.INTRO_RESTART_KEY, "tutorial_tips_armed", GameState.TUTORIAL_TIPS_KEY,
	CafeBreakfastCutscene.STAGE_KEY, CafeBreakfastCutscene.OLLY_RESULT_KEY,
	CafeBreakfastCutscene.ELLIE_RESULT_KEY, CafeBreakfastCutscene.ALEX_RESULT_KEY,
	CafeBreakfastCutscene.OLLY_GONE_FLAG, CafeBreakfastCutscene.CALL_DONE_FLAG,
	CafeBreakfastCutscene.REMINDER_TALKS_KEY, CafeBreakfastCutscene.REMINDER_EXITS_KEY,
	CafeBreakfastCutscene.REMINDER_STEP_KEY, CafeBreakfastCutscene.REMINDER_FISH_KEY,
	CafeBreakfastCutscene.FISH_CALL_DONE_FLAG,
	CardMartDuoCutscene.BOUGHT_FLAG, CardMartDuoCutscene.BONUS_FLAG, CardMartDuoCutscene.GONE_FLAG,
	GameState.FISH_SHOP_INTRO_FLAG, GameState.MEWTWO_VANISHED_FLAG, GameState.MEWTWO_RESULT_KEY,
	GameState.WINDMILL_KEY_FOUND_FLAG,
	TownHallTrioCutscene.STAGE_KEY, TownHallTrioCutscene.SIDE_KEY,
	TownHallTrioCutscene.ELLIE_RESULT_KEY, TownHallTrioCutscene.ALEX_RESULT_KEY,
	RegistrationReminders.TRIO_DONE_FLAG, RegistrationReminders.FIRST_CALL_FLAG,
	RegistrationReminders.STEP_KEY, RegistrationReminders.BATTLES_KEY, RegistrationReminders.TALKS_KEY,
	RegistrationReminders.EXITS_KEY, RegistrationReminders.PACKS_KEY,
	ForestReopening.ENTERED_FLAG, ForestReopening.ELLIE_CALL_FLAG, ForestReopening.LATE_FLAG,
	ForestReopening.HOME_CALL_FLAG, ForestReopening.EXITS_KEY, ForestReopening.TALKS_KEY,
	ForestReopening.FISH_KEY,
	ForestTrioCutscene.STAGE_KEY, ForestTrioCutscene.ELLIE_RESULT_KEY,
	ForestTrioCutscene.ALEX_RESULT_KEY, ForestTrioCutscene.FOREST_TRIO_DONE_FLAG,
	GymChampionCutscene.STAGE_KEY, GymChampionCutscene.RESULT_KEY, GymChampionCutscene.PRIZES_KEY,
	GymChampionCutscene.TRAVEL_FLAG, GameState.TOWN_HALL_CLUB_OPEN_FLAG, ColdWaterCall.ANNOUNCED_FLAG, ColdWaterCall.PLAN_KEY, FishShopStaffCutscene.DONE_FLAG, "phone_log", "phone_read", "phone_said",
	SilverStory.KEY, SilverStory.CALLED_FLAG, TrainDepartureCutscene.WARNED_FLAG, SilverMorningCutscene.DECK_KEY,
	SilverMorningCutscene.GIFT_KEY, PokemonSitter.MODE_KEY, PokemonSitter.NUMBER_FLAG, Travel.REGION_KEY,
	Travel.REGION_CLOCKS, Travel.HOURS_AHEAD, Chapter.TWO_FLAG, Theft.RETURNED_FLAG,
	MewtwoTale.TOLD_FLAG % "Ellie", MewtwoTale.TOLD_FLAG % "Olly", MewtwoTale.TOLD_FLAG % "Alexander",
	NeoChampionCutscene.WON_FLAG, NeoChampionCutscene.CHAMPION_SEEN_FLAG, NeoChampionCutscene.CHAMPION_PACKS_FLAG,
	SilverDays.SLOT_KEY, SilverDays.LOBBY_KEY, SilverDaysCutscene.BILL_LEFT_FLAG, SilverRivalCutscene.STAGE_KEY,
	SilverRivalCutscene.RESULT_KEY, PokemonStorage.FLAG, "neo_tournament_entered",
	IslandStory.ENTERED_FLAG, IslandStory.CROWNED_FLAG, IslandStory.MET_ELLIE_FLAG, IslandStory.FISHED_FLAG,
	IslandStory.OLLY_FISHING_FLAG, IslandStory.OLLY_MATCH_FLAG, IslandStory.DAYS_KEY, IslandStory.LAST_DAY_KEY,
	Goldridge.INVITED_FLAG, GoldDays.SLOT_KEY, GoldDaysCutscene.DECK_KEY,
	GoldCup.STATE_KEY, GoldCup.RESULT_KEY, GoldCup.ENTERED_FLAG, GoldCup.WON_FLAG, League.GOLD_FLAG, Travel.REGION_DECKS,
	"bill_himself_again", "chapter_two_and_a_half_complete", ExDays.SLOT_KEY, ExDays.WHEN_KEY, ExHubCutscene.DECK_KEY, League.EX_FLAG,
	ExLeague.NOTICES, ExLeague.FIRST_MINI_FLAG, ExLeague.MINIS_FLAG, ExLeague.BOSSES_FLAG, ExLeague.ELITE_FLAG, ExLeague.CHAMPION_FLAG,
	ExLeague.HOLON_FLAG, ExLeague.HOLON_DONE_FLAG,
]


## [group, [[button label, id], ...]] in the order the page shows them.
static func entries() -> Array:
	return [
		["ARRIVAL — THE TAXI HOME", [
			["Taxi + call — New to Pokémon TCG", "taxi_new"],
			["Taxi + call — Know the rules (evening, Olly at the taxi)", "taxi_rules"],
			["Taxi + call — Played before", "taxi_played"],
			["Taxi + call — Experienced", "taxi_expert"],
			["Taxi + call — Hard Mode", "taxi_hard"],
			["Note through the door (arrival night)", "house_note"],
		]],
		["OLLY'S INTRO — ARRIVAL TO THE MATCH", [
			["Olly intro — New (basic deck, newby tutorial)", "olly_new"],
			["Olly intro — Know the rules (evening, pick a starter)", "olly_rules"],
			["Olly intro — Played before (pick a deck)", "olly_played"],
			["Olly intro — Experienced (pick a deck)", "olly_expert"],
			["Olly intro — Hard Mode (draft packs, deck builder)", "olly_hard"],
		]],
		["OLLY'S INTRO — AFTER THE MATCH", [
			["After match — New (won: bonus pack, energy, coin)", "olly_after_new"],
			["After match — Know the rules (won: pair bonus pack)", "olly_after_rules"],
			["After match — Played before, player WON", "olly_after_played_won"],
			["After match — Played before, player LOST", "olly_after_played_lost"],
			["After match — Experienced, player WON", "olly_after_expert_won"],
			["After match — Experienced, player LOST", "olly_after_expert_lost"],
			["After match — Hard Mode, player WON", "olly_after_hard_won"],
			["After match — Hard Mode, player LOST", "olly_after_hard_lost"],
		]],
		["MORNING 2 — CAFÉ BREAKFAST", [
			["Ellie's breakfast call (living room)", "cafe_call"],
			["Café — full scene, Olly at the table (New / Rules)", "cafe_with_olly"],
			["Café — full scene, no Olly (Played before)", "cafe_no_olly"],
			["Café — after Olly's match (his goodbye + exit)", "cafe_after_olly"],
			["Café — after Ellie's match, player WON", "cafe_after_ellie_won"],
			["Café — after Ellie's match, player LOST", "cafe_after_ellie_lost"],
			["Café ending — won vs Ellie, won vs Alexander", "cafe_end_w_w"],
			["Café ending — won vs Ellie, lost vs Alexander", "cafe_end_w_l"],
			["Café ending — lost vs Ellie, won vs Alexander", "cafe_end_l_w"],
			["Café ending — lost vs Ellie, lost vs Alexander", "cafe_end_l_l"],
		]],
		["MORNING 2 — CAFÉ REMINDER CALLS", [
			["Reminder 1 — Olly rings (Ellie invited you)", "remind_olly"],
			["Reminder 1 — Ellie rings (Olly invited you)", "remind_ellie"],
			["Reminder 2 — Alexander rings", "remind_alexander"],
			["Bonus — Olly: \"Are you fishing right now?\"", "remind_fishing"],
		]],
		["MORNING 3 — REGISTRATION DAY (TOWN HALL)", [
			["Alexander's queue call (living room)", "reg_call"],
			["Reminder 2 — Ellie rings (after 1 match)", "reg_remind_ellie"],
			["Reminder 3 — Alexander rings (after 2 matches)", "reg_remind_alexander"],
			["Queue scene — talk to Alexander (full scene)", "reg_queue_alex"],
			["Queue scene — talk to Ellie (full scene)", "reg_queue_ellie"],
			["Queue scene — talk to Alexander, under $50 (Ellie pays)", "reg_queue_broke"],
			["Registered — Ellie's match next (quit/resume)", "reg_ellie_next"],
			["After Ellie's match, player WON (Alexander's match next)", "reg_after_ellie_won"],
			["After Ellie's match, player LOST (Alexander's match next)", "reg_after_ellie_lost"],
			["The SS Anne comes in (outside, first thing)", "ss_anne"],
			["Ending — Alexander WON his match", "reg_end_alex_won"],
			["Ending — Alexander LOST his match", "reg_end_alex_lost"],
		]],
		["MORNING 5 — VERDANT FOREST REOPENS", [
			["Ellie's call (a few steps out into the harbour)", "forest_call_ellie"],
			["Alexander rings (dawdling after Ellie's call)", "forest_remind_alexander"],
			["Crossroad — walk up to Ellie + Alexander", "forest_meet"],
			["Crossroad — walk up, Alexander had to ring (late line)", "forest_meet_late"],
			["After Ellie's match, player WON (Alexander's match next)", "forest_after_ellie_won"],
			["After Ellie's match, player LOST (Alexander's match next)", "forest_after_ellie_lost"],
			["Ending — back from Alexander's match (they head off)", "forest_end"],
			["Afternoon — Ellie rings: gone home", "forest_call_home"],
		]],
		["AFTERNOON 2 — CARD MART", [
			["Ellie + Alexander pack chat (after buying a pack)", "mart_duo"],
		]],
		["FISH SHOP", [
			["FISH intro — Olly behind the counter", "fish_intro_olly"],
			["FISH intro — Alexander behind the counter", "fish_intro_alexander"],
			["Day 9 — new staff, Alexander quits", "fish_staff"],
		]],
		["FISH — MILESTONE CALLS (fish sent to FISH)", _fish_call_entries()],
		["GYM CHALLENGE WON — THE END OF CHAPTER 1", [
			["Walking in for the first time — the Announcer introduces you", "hall_intro"],
			["After a match, WON — applause and the Announcer", "hall_won"],
			["After a match, LOST — the Announcer", "hall_lost"],
			["After the seventh win — only Giovanni left", "hall_boss"],
			["The hall — the Announcer, the prizes, everyone out", "champion_hall"],
			["Right outside the hall — Ellie's match", "champion_ellie"],
			["After Ellie's match, player WON", "champion_ellie_won"],
			["After Ellie's match, player LOST", "champion_ellie_lost"],
			["Bed — the night and the credits", "champion_bed"],
			["The next morning — the travel pass on the mat", "champion_pass"],
			["Outside — Ellie's call about Port Silver", "champion_call"],
			["The next day — Olly's call about the ice floes", "cold_water_call"],
		]],
		["PORT SILVER", [
			["The station — everyone joins you for the train", "silver_departure"],
			["On the train — the ride and the theft", "silver_train"],
			["Port Silver station — the police", "silver_station"],
			["The walk to the hotel", "silver_city"],
			["The hotel — Mum and Dad", "silver_hotel"],
			["First night — the room", "silver_upstairs"],
			["Day 1 — outside the hotel", "silver_morning"],
			["The card mart — Ellie's new deck", "silver_mart"],
			["The card mart — a deck for the player", "silver_deck"],
			["Day 5 — the burglar at the lake", "silver_burglar"],
			["Day 5 — Olly's call about Primrose", "silver_returned"],
			["The Neo tournament — beating Clair", "neo_champion"],
		]],
		["PORT SILVER — DAY BY DAY", [
			["Day 1 — dinner for four", "day_dinner_one"],
			["Day 2 — Alexander meets Bill, the Uplink", "day_docks"],
			["Day 3 — the rock pools", "day_pools"],
			["Day 3 — noodles and telly", "day_telly"],
			["Day 4 — Silver bumps into you", "day_silver"],
			["Day 4 — after Silver's match, player WON", "day_silver_won"],
			["Day 4 — after Silver's match, player LOST", "day_silver_lost"],
			["Day 5 — the lobby party", "day_party"],
			["Day 6 — Silph Co ring at breakfast", "day_breakfast"],
			["Day 7 — Bill goes home", "day_bill_leaves"],
			["Day 8 — Silver and Giovanni at the tower", "day_tower"],
			["Day 9 — Mr Smiht owns up", "day_thief"],
			["Day 9 — the last dinner before the tournament", "day_dinner_last"],
			["After the tournament — Alexander's news", "day_dinner_silph"],
		]],
		["PORT SILVER — MUM AND DAD'S DESK", [
			["Day 1 — the postman", "day_lobby_1"],
			["Day 2 — Mr Smiht and the lost property", "day_lobby_2"],
			["Day 3 — the biscuit", "day_lobby_3"],
			["Day 4 — tooris", "day_lobby_4"],
			["Day 6 — the swan", "day_lobby_6"],
			["Day 7 — Bill's coat", "day_lobby_7"],
			["Day 8 — Giovanni's visitor", "day_lobby_8"],
		]],
		["SOUTHERN ISLAND", [
			["First visit — Ellie off the boat", "island_arrive"],
			["Second day — fishing with Olly and Ellie", "island_fishing"],
			["Third day — Olly wants a match", "island_olly"],
			["All three Kahunas beaten — the kiosk", "island_crowned"],
		]],
		["GOLDRIDGE", [
			["Port Silver — Alexander's call about the launch", "gold_call"],
			["Day 1 — off the train", "gold_arrive"],
			["Day 1 — the first cable car ride", "gold_cable"],
			["Day 1 — the view from the ridge", "gold_ridge"],
			["Day 1 — the Gold Pan, the reader, choose a deck", "gold_inn"],
			["Day 2 — the Slowpoke at breakfast", "gold_breakfast"],
			["Day 2 — Alexander practises", "gold_practice"],
			["Day 2 — the launch", "gold_launch"],
			["Day 3 — Olly and the aquarium", "gold_aquarium"],
			["Day 4 — getting Bill back", "gold_bill"],
			["Day 5 — Giovanni and Silver's table", "gold_giovanni"],
			["Day 6 — looking for gold", "gold_mine"],
			["Day 7 — the aquarium at night", "gold_tunnel"],
			["Day 8 — the Championship is announced", "gold_announce"],
			["After the Championship — Giovanni's offer", "gold_sunset"],
			["Port Silver — the winners' party, Alexander leaves", "gold_party"],
		]],
		["THE e-CARD CHAMPIONSHIP", [
			["The qualifier — walking in", "cup_0"],
			["The qualifier LOST — Retry or Quit", "cup_lost"],
			["The qualifier won — round 1", "cup_won_1"],
			["Round 1 won — Alexander", "cup_won_2"],
			["Last 16 won — the quarter-final", "cup_won_3"],
			["Quarter-final won — Olly", "cup_won_4"],
			["Semi-final won — Ellie in the final", "cup_won_5"],
			["Final won — champion", "cup_won_6"],
		]],
		["THE MIRROR", [
			["The corridor at Bedtime — one door too many", "mirror_door"],
			["Talking to the reflection", "mirror_talk"],
			["After the match, player LOST", "mirror_lost"],
			["After the match, player WON — the grey comes off", "mirror_won"],
		]],
		["CHAPTER 3", [
			["The passport — somebody new", "passport"],
			["The second player in Celeste Harbour, a stranger", "second_harbour"],
			["The second player in Port Silver, a stranger", "second_silver"],
			["The flight to the EX League", "plane"],
			["Everything handed over — swap on the phone", "handed_over"],
		]],
		["WINDMILL", [
			["Verdant Forest — the camper with the key (midnight)", "windmill_key"],
			["Windmill door — midnight, key in the bag", "windmill_door_key"],
			["Windmill door — midnight, no key", "windmill_door_locked"],
			["Windmill door — after Mewtwo (sealed)", "windmill_door_sealed"],
			["Inside — walk up to the twinkle (Mewtwo arrives)", "mewtwo_arrival"],
			["After Mewtwo — player WON (pass out, wake in bed)", "mewtwo_after_won"],
			["After Mewtwo — player LOST (pass out, wake in bed)", "mewtwo_after_lost"],
			["Telling them about Mewtwo — at Alexander's house", "mewtwo_tell_alexander"],
			["Telling them about Mewtwo — Ellie and Olly at home", "mewtwo_tell_couple"],
		]],
	] + _ex_entries() + _small_entries()


## The EX League and Holon: one group for each class of ExDays, named by its GROUP.
static func _ex_entries() -> Array:
	var groups := {}
	for id: String in ExDays.scenes():
		var scene: Dictionary = ExDays.scenes()[id]
		var group: String = scene["cast"].GROUP
		if not groups.has(group):
			groups[group] = []
		groups[group].append([str(scene["title"]), "ex_" + id])
		var variants: Dictionary = scene.get("variants", {})
		for variant: String in variants:
			groups[group].append([str(variants[variant]), "ex_%s@%s" % [id, variant]])
	groups[ExHubCutscene.GROUP].append(["Talk to Wilma — the plane takes off", "plane_leaves"])
	return groups.keys().map(func(group: String) -> Array: return [group, groups[group]])


## The small scenes of everyday life, one group for each map.
static func _small_entries() -> Array:
	var groups := {}
	for scene: Dictionary in SmallScene.scenes():
		var group := "EVERYDAY — " + str(scene["map"]).replace("_", " ").to_upper()
		groups.get_or_add(group, []).append([scene["title"], "small_" + scene["id"]])
	return groups.keys().map(func(group: String) -> Array: return [group, groups[group]])


## One button per FISH milestone call in Phone_Calls.json, per keeper who has one.
static func _fish_call_entries() -> Array:
	var out: Array = []
	for n in FishShopCalls.milestones():
		for keeper in ["olly", "alexander"]:
			if PhoneCall.load_call_data(FishShopCalls.CALL_ID % [n, keeper]).is_empty():
				continue
			var item: String = FishShopCalls.ITEM_UNLOCKS.get(n, "")
			var extra := (" (unlocks %s)" % FishingRods.label(item)) if item != "" else ""
			out.append(["%d fish — %s rings%s" % [n, keeper.capitalize(), extra], "fish_call_%d_%s" % [n, keeper]])
	return out


static func launch(id: String) -> void:
	MapManager.close_debug_menu()
	_reset_story()
	var fam := GameState.FAMILIARITY_NEW
	match id:
		# ---- chapter 3 ----
		"passport":
			SceneCache.change_scene(PASSPORT)
		"plane":
			_second_player(fam)
			SceneCache.change_scene(PLANE)
		"plane_leaves":
			_ex(fam, "runway")
			GameState.set_flag(ExDays.SEEN % "runway")
			GameState.set_clock(12, 11.0)
		"second_harbour", "second_silver", "handed_over":
			GameState.give_cards("base1-4, base1-4, base1-58")
			_second_player(fam)
			if id == "second_harbour":
				_go(HARBOUR)
				return
			Travel.pass_hours(Travel.TRAIN_HOURS, Travel.SILVER)
			if id == "handed_over":
				SecondPlayer.hand_over()
			_go(SILVER_CITY)
		# ---- arrival ----
		"taxi_new", "taxi_rules", "taxi_played", "taxi_expert", "taxi_hard":
			var answers := _answers(id.trim_prefix("taxi_"))
			GameState.apply_new_game_answers(answers[0], answers[1])   # start date/time + arrival night
			GameState.progress["taxi_intro_pending"] = true
			_go(HARBOUR)
		"house_note":
			GameState.apply_new_game_answers(GameState.FAMILIARITY_NEW, false)
			GameState.progress["show_intro_house_message"] = true
			_go(HOUSE_DOWN, "Celeste_Harbour")

		# ---- Olly's intro ----
		"olly_new", "olly_rules", "olly_played", "olly_expert", "olly_hard":
			_olly_morning(id.trim_prefix("olly_"))
			GameState.progress["opponents_beaten"].erase(OllyIntroCutscene.OLLY_NAME)
			_go(HARBOUR, "Player_House_Downstairs")
		"olly_after_new", "olly_after_rules", "olly_after_played_won", "olly_after_played_lost", \
				"olly_after_expert_won", "olly_after_expert_lost", "olly_after_hard_won", "olly_after_hard_lost":
			var rest := id.trim_prefix("olly_after_")
			_olly_morning(rest.get_slice("_", 0))
			GameState.progress[OllyIntroCutscene.STAGE_KEY] = OllyIntroCutscene.STAGE_BATTLE
			if not GameState.progress.has(GameState.INTRO_PAIR_KEY):
				GameState.progress[GameState.INTRO_PAIR_KEY] = "Fire Shock"
			_set_beaten(OllyIntroCutscene.OLLY_NAME, not rest.ends_with("_lost"))
			_go(HARBOUR, "Player_House_Downstairs")

		# ---- café breakfast ----
		"cafe_call":
			_cafe_morning(fam)
			GameState.progress.erase(CafeBreakfastCutscene.CALL_DONE_FLAG)   # the call is what's being tested
			_go(HOUSE_DOWN, "Player_House_Upstairs")
		"cafe_with_olly", "cafe_no_olly":
			if id == "cafe_no_olly":
				fam = GameState.FAMILIARITY_PLAYED
			_cafe_morning(fam)
			_go_at(HARBOUR, CafeBreakfastCutscene.STAND_SPOT, "up", _talk_to_table)
		"cafe_after_olly":
			_cafe_morning(fam)
			_cafe_back_from(CafeBreakfastCutscene.STAGE_OLLY_BATTLE, CafeBreakfastCutscene.OLLY_NAME,
				{CafeBreakfastCutscene.OLLY_RESULT_KEY: "won"})
		"cafe_after_ellie_won", "cafe_after_ellie_lost":
			_cafe_morning(fam)
			GameState.progress[CafeBreakfastCutscene.OLLY_GONE_FLAG] = true
			_cafe_back_from(CafeBreakfastCutscene.STAGE_ELLIE_BATTLE, CafeBreakfastCutscene.ELLIE_NAME,
				{CafeBreakfastCutscene.ELLIE_RESULT_KEY: "won" if id.ends_with("won") else "lost"})
		"cafe_end_w_w", "cafe_end_w_l", "cafe_end_l_w", "cafe_end_l_l":
			_cafe_morning(fam)
			GameState.progress[CafeBreakfastCutscene.OLLY_GONE_FLAG] = true
			var code := id.trim_prefix("cafe_end_")
			_cafe_back_from(CafeBreakfastCutscene.STAGE_ALEX_BATTLE, CafeBreakfastCutscene.ALEX_NAME, {
				CafeBreakfastCutscene.ELLIE_RESULT_KEY: "won" if code[0] == "w" else "lost",
				CafeBreakfastCutscene.ALEX_RESULT_KEY: "won" if code[2] == "w" else "lost",
			})

		# ---- café reminder calls (they ring a moment after the map loads) ----
		"remind_olly", "remind_ellie", "remind_alexander", "remind_fishing":
			if id == "remind_ellie":
				fam = GameState.FAMILIARITY_PLAYED
			_cafe_morning(fam)
			match id:
				"remind_alexander":
					GameState.progress[CafeBreakfastCutscene.REMINDER_STEP_KEY] = 1
					GameState.progress[CafeBreakfastCutscene.REMINDER_EXITS_KEY] = CafeBreakfastCutscene.REMINDERS[1]["exits"]
				"remind_fishing":
					GameState.progress[CafeBreakfastCutscene.REMINDER_FISH_KEY] = CafeBreakfastCutscene.FISH_CALL_AT
				_:
					GameState.progress[CafeBreakfastCutscene.REMINDER_EXITS_KEY] = CafeBreakfastCutscene.REMINDERS[0]["exits"]
			_go(HARBOUR, "Player_House_Downstairs")

		# ---- morning 3: registration day ----
		"reg_call":
			_registration_morning(fam, false)
			_go(HOUSE_DOWN, "Player_House_Upstairs")
		"reg_remind_ellie", "reg_remind_alexander":
			_registration_morning(fam, false)
			GameState.progress[RegistrationReminders.FIRST_CALL_FLAG] = true
			var step := 0 if id == "reg_remind_ellie" else 1
			GameState.progress[RegistrationReminders.STEP_KEY] = step
			GameState.progress[RegistrationReminders.BATTLES_KEY] = RegistrationReminders.REMINDERS[step]["battles"]
			_go(HARBOUR, "Player_House_Downstairs")
		"reg_queue_alex", "reg_queue_ellie", "reg_queue_broke":
			_registration_morning(fam, false)
			GameState.progress[RegistrationReminders.FIRST_CALL_FLAG] = true
			if id == "reg_queue_broke":
				GameState.add_cash(-GameState.get_cash())   # nothing left: Ellie pays
			elif GameState.get_cash() < MapManager.REGISTRATION_FEE:
				GameState.add_cash(MapManager.REGISTRATION_FEE)
			var talk_to := TownHallTrioCutscene.ELLIE_NAME if id == "reg_queue_ellie" else TownHallTrioCutscene.ALEX_NAME
			var spot := TOWN_HALL_BESIDE_ELLIE if id == "reg_queue_ellie" else TOWN_HALL_BESIDE_ALEX
			_go_at(TOWN_HALL, spot, "right" if id == "reg_queue_ellie" else "left",
				func(map_scene: Node): _talk_to_npc(map_scene, talk_to))
		"reg_ellie_next", "reg_after_ellie_won", "reg_after_ellie_lost", "reg_end_alex_won", "reg_end_alex_lost":
			_registration_morning(fam, true)
			match id:
				"reg_ellie_next":
					GameState.progress[TownHallTrioCutscene.STAGE_KEY] = TownHallTrioCutscene.STAGE_ELLIE_NEXT
					GameState.progress["time_points"] = TownHallTrioCutscene.REGISTERED_POINTS
				"reg_after_ellie_won", "reg_after_ellie_lost":
					GameState.progress[TownHallTrioCutscene.STAGE_KEY] = TownHallTrioCutscene.STAGE_ELLIE_BATTLE
					GameState.progress[TownHallTrioCutscene.ELLIE_RESULT_KEY] = "won" if id.ends_with("won") else "lost"
					GameState.progress["time_points"] = TownHallTrioCutscene.REGISTERED_POINTS   # her match held the clock
				_:
					# The ending: both matches played, it's 12pm.
					GameState.progress[TownHallTrioCutscene.STAGE_KEY] = TownHallTrioCutscene.STAGE_ALEX_BATTLE
					GameState.progress[TownHallTrioCutscene.ELLIE_RESULT_KEY] = "won"
					GameState.progress[TownHallTrioCutscene.ALEX_RESULT_KEY] = "lost" if id == "reg_end_alex_won" else "won"
					GameState.progress["time"] = "Afternoon"
			_go(TOWN_HALL, "Celeste_Harbour")

		# ---- morning 5: the forest reopens ----
		"forest_call_ellie", "forest_remind_alexander":
			_forest_morning(fam, "Morning")
			if id == "forest_call_ellie":
				ForestReopening.walked = ForestReopening.ELLIE_CALL_STEPS
			else:
				GameState.progress[ForestReopening.ELLIE_CALL_FLAG] = true
				GameState.progress[ForestReopening.EXITS_KEY] = ForestReopening.LATE["exits"]
			_go(HARBOUR, "Player_House_Downstairs")
		"forest_meet", "forest_meet_late":
			_forest_morning(fam, "Morning")
			GameState.progress[ForestReopening.ELLIE_CALL_FLAG] = true
			if id == "forest_meet_late":
				GameState.progress[ForestReopening.LATE_FLAG] = true
			_go(FOREST, "Celeste_Harbour")
		"forest_after_ellie_won", "forest_after_ellie_lost", "forest_end":
			_forest_morning(fam, "Morning")
			GameState.progress[ForestReopening.ENTERED_FLAG] = true
			if id == "forest_end":
				GameState.progress[ForestTrioCutscene.STAGE_KEY] = ForestTrioCutscene.STAGE_ALEX_BATTLE
				GameState.progress[ForestTrioCutscene.ELLIE_RESULT_KEY] = "won"
				GameState.progress[ForestTrioCutscene.ALEX_RESULT_KEY] = "won"
			else:
				GameState.progress[ForestTrioCutscene.STAGE_KEY] = ForestTrioCutscene.STAGE_ELLIE_BATTLE
				GameState.progress[ForestTrioCutscene.ELLIE_RESULT_KEY] = "won" if id.ends_with("won") else "lost"
			_go(FOREST, "Celeste_Harbour")
		"forest_call_home":
			_forest_morning(fam, "Afternoon")
			GameState.progress[ForestReopening.ENTERED_FLAG] = true
			GameState.progress[ForestTrioCutscene.STAGE_KEY] = ForestTrioCutscene.STAGE_DONE
			GameState.progress[ForestTrioCutscene.FOREST_TRIO_DONE_FLAG] = true
			_go(HARBOUR, "Verdant_Forest")

		# ---- Card Mart ----
		"mart_duo":
			_post_intro(fam, CardMartDuoCutscene.DUO_DATE, CardMartDuoCutscene.DUO_TIME)
			GameState.progress[CafeBreakfastCutscene.STAGE_KEY] = CafeBreakfastCutscene.STAGE_DONE
			GameState.progress[CardMartDuoCutscene.BOUGHT_FLAG] = true
			_go(CARD_MART, "Celeste_Harbour")

		# ---- FISH ----
		"fish_staff":
			_fish_shop_shift(fam, "olly")
			GameState.progress["date"] = FishShopStaffCutscene.FROM_DATE
			GameState.progress[GameState.FISH_SHOP_INTRO_FLAG] = true
			_go(FISH_SHOP, "Celeste_Harbour")
		"fish_intro_olly", "fish_intro_alexander":
			_fish_shop_shift(fam, "olly" if id == "fish_intro_olly" else "alexander")
			_go(FISH_SHOP, "Celeste_Harbour")

		"ss_anne":
			_post_intro(fam, SsAnneCutscene.DAY, "Morning")
			_go(HARBOUR, "Player_House_Downstairs")

		# ---- the Gym Challenge ----
		"hall_intro", "hall_won", "hall_lost", "hall_boss":
			_post_intro(fam, 13, "Afternoon")
			GameState.set_flag(Tournament.INFO["gym"]["entry_flag"])
			_hall_after("gym", id.trim_prefix("hall_"))

		# ---- the Gym Challenge won ----
		"champion_hall", "champion_ellie", "champion_ellie_won", "champion_ellie_lost", "champion_bed", \
				"champion_pass", "champion_call", "cold_water_call":
			var morning := id in ["champion_pass", "champion_call", "cold_water_call"]
			_post_intro(fam, 14 if morning else 13, "Morning" if morning else ("Night" if id == "champion_bed" else "Evening"))
			GameState.set_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG)
			_set_beaten("Gym Challenge Giovanni", true)
			match id:
				"champion_hall":
					_go_at(HALL, HALL_BY_GIOVANNI, "up")
				"champion_ellie":
					GameState.progress[GymChampionCutscene.STAGE_KEY] = GymChampionCutscene.STAGE_ELLIE
					_go_at(GymChampionCutscene.PLAZA_SCENE, GymChampionCutscene.PLAYER_ARRIVE, "down")
				"champion_ellie_won", "champion_ellie_lost":
					GameState.progress[GymChampionCutscene.STAGE_KEY] = GymChampionCutscene.STAGE_ELLIE_BATTLE
					GameState.progress[GymChampionCutscene.RESULT_KEY] = id.trim_prefix("champion_ellie_")
					_go_at(GymChampionCutscene.PLAZA_SCENE, GymChampionCutscene.PLAYER_MEET, "down")
				"champion_bed":
					GameState.progress[GymChampionCutscene.STAGE_KEY] = GymChampionCutscene.STAGE_BED
					_go(BEDROOM, "Player_House_Downstairs", func(room: Node): MapManager.confirm_sleep(room._do_sleep))
				"champion_pass":
					GameState.progress[GymChampionCutscene.STAGE_KEY] = GymChampionCutscene.STAGE_PASS
					_go_at(HOUSE_DOWN, HOUSE_BY_THE_MAT, "down")
				"cold_water_call":
					GameState.progress[GymChampionCutscene.STAGE_KEY] = GymChampionCutscene.STAGE_DONE
					GameState.progress[ColdWaterCall.PLAN_KEY] = {"date": 14, "slot": 0}
					_go(HARBOUR, "Player_House_Downstairs")
				_:
					GameState.progress[GymChampionCutscene.STAGE_KEY] = GymChampionCutscene.STAGE_CALL
					_go(HARBOUR, "Player_House_Downstairs")

		# ---- Port Silver ----
		"silver_departure":
			_post_intro(fam, 16, "Morning")
			GameState.set_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG)
			GameState.set_flag(GymChampionCutscene.TRAVEL_FLAG)
			GameState.add_item_to_collection(Travel.PASS_ITEM)
			_go(Travel.MAPS % Travel.HARBOUR_STATION, HARBOUR.get_file().get_basename(),
					func(map: Node2D) -> void: TrainDepartureCutscene.start(map))

		"neo_champion":
			_in_silver(fam, int(Tournament.INFO["neo"]["starts"]), "returned")
			GameState.set_flag(Tournament.INFO["neo"]["entry_flag"])
			GameState.set_flag(NeoChampionCutscene.WON_FLAG)
			_go_beside(NEO_HALL, "Clair", AT_CLAIRS_TABLE)

		# ---- Windmill ----
		"windmill_key":
			_windmill_night(fam)
			GameState.set_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG)
			var short_by: int = int(League.rank_xp()[WINDMILL_RANK - 1]) - GameState.league_xp()
			GameState.league_add(short_by)
			_go_at(FOREST, FOREST_BY_KEY_CAMPER, "up")
		"windmill_door_key", "windmill_door_locked", "windmill_door_sealed":
			_windmill_night(fam)
			if id == "windmill_door_key":
				GameState.set_flag(GameState.WINDMILL_KEY_FOUND_FLAG)
				GameState.add_item_to_collection(GameState.WINDMILL_KEY_ITEM)
			elif id == "windmill_door_sealed":
				GameState.set_flag(GameState.MEWTWO_VANISHED_FLAG)
			_go_at(FOREST, FOREST_BY_WINDMILL_DOOR, "right")
		"mewtwo_arrival":
			_windmill_night(fam)
			_set_beaten("Mewtwo", false)
			_go(WINDMILL, "Verdant_Forest")
		"mewtwo_after_won", "mewtwo_after_lost":
			var won := id == "mewtwo_after_won"
			_windmill_night(fam)
			_set_beaten("Mewtwo", won)
			GameState.progress[GameState.MEWTWO_RESULT_KEY] = "won" if won else "lost"
			GameState.returning_from_battle = true
			GameState.battle_result = ""   # the outro already said its line
			GameState.current_opponent_name = "Mewtwo"
			GameState.player_position = WINDMILL_PLAYER_POS
			GameState.save_progress()
			SceneCache.change_scene(WINDMILL)
			return
		"mewtwo_tell_alexander", "mewtwo_tell_couple":
			var at_alexanders := id == "mewtwo_tell_alexander"
			_post_intro(fam, 7 if at_alexanders else 6, "Morning" if at_alexanders else "Evening")
			GameState.set_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG)
			GameState.set_flag(GameState.MEWTWO_VANISHED_FLAG)
			GameState.progress[GameState.MEWTWO_RESULT_KEY] = "won"
			_go(FRIEND_HOUSE % ("Alexander" if at_alexanders else "Ellie"), "Celeste_Harbour")
		_:
			if id.begins_with("day_"):
				_silver_day(fam, id.trim_prefix("day_"))
			elif id.begins_with("small_"):
				_small(fam, id.trim_prefix("small_"))
			elif id.begins_with("ex_"):
				_ex(fam, id.trim_prefix("ex_"))
			elif id.begins_with("gold_"):
				_gold(fam, id.trim_prefix("gold_"))
			elif id.begins_with("cup_"):
				_cup(fam, id.trim_prefix("cup_"))
			elif id.begins_with("mirror_"):
				_mirror(fam, id.trim_prefix("mirror_"))
			elif id.begins_with("island_"):
				_island(fam, id.trim_prefix("island_"))
			elif id.begins_with("silver_"):
				_silver(fam, id.trim_prefix("silver_"))
			elif id.begins_with("fish_call_"):
				_fish_milestone_call(fam, id)
			else:
				push_error("DebugCutscenes: no launcher for '%s'" % id)
				return


static func _mirror(fam: String, id: String) -> void:
	_in_silver(fam, 14, "settled")
	GameState.set_clock(14, 23.5)
	GameState.set_flag(NeoChampionCutscene.CHAMPION_SEEN_FLAG)
	GameState.add_item_to_collection(MirrorMatch.ITEM)
	if id == "door":
		_go_beside(Travel.MAPS % SilverStory.CORRIDOR, "Lift", Vector2.ZERO)
		return
	if id in ["won", "lost"]:
		GameState.progress[MirrorMatch.RESULT_KEY] = id
	_go_beside(Travel.MAPS % MirrorMatch.ROOM, "Centre", Vector2.ZERO)


## One of SilverDays' scenes with everything it needs already seen.
static func _silver_day(fam: String, id: String) -> void:
	var after_match := id.trim_prefix("silver_") if id in ["silver_won", "silver_lost"] else ""
	if after_match != "":
		id = "silver"
	var scene: Dictionary = SilverDays.SCENES[id]
	var returned: bool = int(scene["day"]) > 4 or scene.get("stages", "") == "returned"
	_in_silver(fam, int(scene["day"]), "returned" if returned else "settled")
	var times: Array = scene.get("times", ["Morning"])
	GameState.set_clock(int(scene["day"]), {"Morning": 8.0, "Afternoon": 13.0, "Evening": 18.0, "Night": 21.0}[times[0]])
	if scene.has("after"):
		GameState.set_flag(SilverDays.SEEN % scene["after"])
	if scene.has("flag"):
		GameState.set_flag(scene["flag"])
	if id == "tower":
		GameState.set_flag(GameState.MEWTWO_VANISHED_FLAG)
	var map_path: String = Travel.MAPS % scene["map"]
	if after_match != "":
		GameState.progress[SilverRivalCutscene.STAGE_KEY] = SilverRivalCutscene.BATTLE
		_set_beaten(SilverRivalCutscene.SILVER, after_match == "won")
	if scene.has("mark"):
		_go_beside(map_path, scene["mark"])
	else:
		_go(map_path, SilverStory.CORRIDOR if scene["map"] == SilverStory.HOTEL else SilverStory.CITY)


## A tournament's hall: walking in ("intro"), or just back from a match there.
static func _hall_after(id: String, what: String) -> void:
	var info: Dictionary = Tournament.INFO[id]
	var leaders: Array = info["leaders"]
	var hall: String = Travel.MAPS % info["map"]
	if what == "intro":
		_go(hall, str(info["map"]).replace("Hall", "Reception"))
		return
	GameState.set_flag(HallCommentary.INTRODUCED % id)
	for leader: String in leaders.slice(0, 7 if what == "boss" else 1):
		Tournament.note_result(leader, true)
	var who: String = leaders[6 if what == "boss" else (0 if what == "won" else 2)]
	_go(hall, "", func(map: BaseMapScene) -> void: HallCommentary.after_match(map, id, who, what != "lost"))


## Goldridge on `day` at `time`, with every scene before `id` seen.
static func _in_gold(fam: String, id: String, day: int, time: String) -> void:
	_in_silver(fam, 11, "returned")
	for before: String in SilverDays.SCENES:
		GameState.set_flag(SilverDays.SEEN % before)
	GameState.set_flag(Goldridge.INVITED_FLAG)
	GameState.add_item_to_collection(Travel.PASS_ITEM)
	Travel.pass_hours(Travel.TRAIN_HOURS, Travel.GOLD)
	GameState.set_clock(day, {"Morning": 11.0, "Afternoon": 13.0, "Evening": 18.0, "Night": 21.0}[time])
	for before: String in GoldDays.SCENES:
		if before == id:
			break
		GameState.set_flag(GoldDays.SEEN % before)
	if day > 1 or GoldDays.seen("inn"):
		GameState.progress[GoldDaysCutscene.DECK_KEY] = "Echo"
		GameState.grant_deck_file(GoldDaysCutscene.THEME_DECK % "Echo", "Echo")
		GameState.update_current_data({"deck": "Echo"})
	if GoldDays.seen("launch"):
		GameState.set_flag(League.GOLD_FLAG)


static func _gold(fam: String, id: String) -> void:
	if id == "call":
		_in_silver(fam, 12, "returned")
		GameState.set_flag(SilverDays.SEEN % "dinner_silph")
		_go(Travel.MAPS % SilverStory.CITY, SilverStory.HOTEL)
		return
	var scene: Dictionary = GoldDays.SCENES[id]
	_in_gold(fam, id, int(scene["day"]), str(scene.get("times", ["Morning"])[0]))
	if scene.has("flag"):
		GameState.set_flag(scene["flag"])
	if scene.has("silver"):
		Travel.pass_hours(Travel.TRAIN_HOURS, Travel.SILVER)
		GameState.set_clock(GameState.get_date(), 18.0)
	var map_path: String = Travel.MAPS % scene["map"]
	if scene.has("mark"):
		_go_beside(map_path, scene["mark"])
	elif id == "arrive":
		_go_beside(map_path, Travel.TRAIN_MARKER, Vector2.ZERO)
	elif id in ["cable", "ridge"]:
		_go_beside(map_path, Goldridge.CABLE_MARKER, Vector2.ZERO)
	else:
		_go(map_path, {Goldridge.INN_ROOM: Goldridge.INN, Goldridge.INN: Goldridge.HARBOUR, Goldridge.ARENA: Goldridge.RIDGE,
				Goldridge.AQUARIUM: Goldridge.HARBOUR, Goldridge.TUNNEL: Goldridge.AQUARIUM, SilverStory.HOTEL: SilverStory.CITY}[scene["map"]])


## Somebody new on the EX island, the morning after 2.5.
static func _second_player(fam: String) -> void:
	_in_silver(fam, 12, "returned")
	SecondPlayer.begin({"name": "Number Nine", "sprite": "1BrendanEmerald", "date_of_birth": "09/09"})


## One small scene on the first day it can happen, with the player a few steps away.
static func _small(fam: String, id: String) -> void:
	var scene: Dictionary = SmallScene.scenes().filter(func(entry: Dictionary) -> bool: return entry["id"] == id)[0]
	var day := int(str(scene.get("days", "2")).get_slice("-", 0))
	var region: String = scene.get("region", Travel.HARBOUR)
	if region == Travel.SILVER:
		_in_silver(fam, maxi(day, 2), "settled")
	elif region == Travel.GOLD:
		_in_gold(fam, "aquarium", maxi(day, 2), "Morning")
	elif region in [Travel.EX, Travel.HOLON]:
		_second_player(fam)
		_ex_deck()
		GameState.set_flag(ExDays.SEEN % "arrive")
		GameState.set_flag(ExDays.SEEN % "hotel")
		if region == Travel.HOLON:
			Travel.pass_hours(ExLeague.PLANE_HOURS, Travel.HOLON)
			for other: String in ExDays.scenes():
				GameState.set_flag(ExDays.SEEN % other, ExDays.scenes()[other].get("region", "") == Travel.HOLON or ExDays.seen(other))
	else:
		_post_intro(fam, day, "Morning")
	var letter: String = str(scene.get("times", "M"))[0]
	GameState.set_clock(GameState.get_date(), {"M": 9.0, "A": 13.0, "E": 18.0, "N": 21.0}[letter])
	GameState.set_flag(SsAnneCutscene.SEEN_FLAG)
	for other: Dictionary in SmallScene.scenes():
		GameState.set_flag(SmallScene.SEEN % other["id"], other["id"] != id)
	var at: Array = scene["at"]
	var map_path: String = Travel.MAPS % scene["map"]
	_go_at(map_path, _place_of(map_path).affine_inverse() * (Vector2(at[0], at[1]) + Vector2(0.0, 40.0)), "up")


## Where a map lies in the world: the old rooms aren't at its (0, 0), and the café is drawn at half its size.
static func _place_of(map_path: String) -> Transform2D:
	var state := (load(map_path) as PackedScene).get_state()
	var about := {"position": Vector2.ZERO, "scale": Vector2.ONE}
	for i in state.get_node_property_count(0):
		about[str(state.get_node_property_name(0, i))] = state.get_node_property_value(0, i)
	return Transform2D(0.0, about["scale"], 0.0, about["position"])


## The first deck of the League, so that there is one to play with.
static func _ex_deck() -> void:
	var deck: String = ExHubCutscene.DECKS.keys()[0]
	GameState.grant_deck_file(ExCutscene.THEME_DECK % [ExHubCutscene.DECKS[deck][0], deck], deck)
	GameState.update_current_data({"deck": deck})
	GameState.set_flag(League.EX_FLAG)


## One of ExDays' scenes, with every scene and flag it needs behind it.
static func _ex(fam: String, which: String) -> void:
	_second_player(fam)
	var id := which.get_slice("@", 0)
	var scene: Dictionary = ExDays.scenes()[id]
	if id != "arrive":
		_ex_deck()
	var region: String = scene.get("region", Travel.EX)
	if region == Travel.HOLON:
		GameState.set_flag(ExLeague.HOLON_FLAG)
		GameState.set_flag(ExLeague.CHAMPION_FLAG)
		Travel.pass_hours(ExLeague.PLANE_HOURS, Travel.HOLON)
	GameState.set_clock(12, {"Morning": 11.0, "Afternoon": 13.0, "Evening": 18.0, "Night": 21.0}[scene.get("times", ["Morning"])[0]])
	if id != "arrive":
		GameState.set_flag(ExDays.SEEN % "arrive")
		GameState.set_flag(ExDays.SEEN % "hotel", id != "hotel")
	var before: String = scene.get("after", "")
	while before != "":
		GameState.set_flag(ExDays.SEEN % before)
		before = ExDays.scenes()[before].get("after", "")
	var flags: Variant = scene.get("flag", [])
	for flag: String in (flags if flags is Array else [flags]):
		GameState.set_flag(flag)
	if which.contains("@"):
		scene["cast"].set_up_variant(which.get_slice("@", 1))
	_win_some(ExLeague.area_of(scene["map"]), maxi(int(scene.get("wins", 0)), int(scene.get("area_wins", 0))))
	var map_path: String = Travel.MAPS % scene["map"]
	if id == "arrive":
		_go_beside(map_path, ExLeague.PLANE_MARKER, Vector2.ZERO)
	elif scene.has("talk_to"):
		_go(map_path, str(scene.get("from", "")), func(map: Node) -> void:
			var who := MapManager.person_called(scene["talk_to"])
			map.get_node("Player").global_position = who.global_position + IN_FRONT
			MapManager._story_talk(who, scene["talk_to"]))
	elif scene.has("mark"):
		_go_beside(map_path, scene["mark"], scene.get("debug_from", BESIDE))
	else:
		_go(map_path, str(scene.get("from", "")))


## The first `how_many` people of an area have been beaten.
static func _win_some(area: String, how_many: int) -> void:
	var record: Dictionary = GameState.progress.get_or_add(GameState.OPPONENT_RECORD_KEY, {})
	for who: String in ExLeague._players(area).keys().slice(0, how_many):
		record[who] = {"w": 1}


static func _cup(fam: String, id: String) -> void:
	_in_gold(fam, "sunset", GoldCup.FIRST_DAY, "Afternoon")
	GameState.progress.erase(GoldCup.STATE_KEY)
	GoldCup.enter()
	if id != "0":
		GoldCup._state()["round"] = maxi(int(id.trim_prefix("won_")) - 1, 0)
		GoldCup._state()["playing"] = true
		GameState.progress[GoldCup.RESULT_KEY] = "lost" if id == "lost" else "won"
	_go(Travel.MAPS % Goldridge.ARENA, Goldridge.RIDGE)


static func _island(fam: String, id: String) -> void:
	_post_intro(fam, 16, "Morning")
	GameState.set_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG)
	GameState.add_item_to_collection(Travel.PASS_ITEM)
	for who in IslandStory.KAHUNAS + ["Olly 9"]:
		_set_beaten(who, id == "crowned" and who in IslandStory.KAHUNAS)
	if id != "arrive":
		GameState.set_flag(IslandStory.MET_ELLIE_FLAG)
		GameState.set_flag(IslandStory.ENTERED_FLAG)
		GameState.progress[IslandStory.DAYS_KEY] = 1
	if id == "olly":
		GameState.set_flag(IslandStory.FISHED_FLAG)
	var marks := {"arrive": Travel.BOAT_MARKER, "fishing": "Fishing_Player", "olly": "Fishing_Olly", "crowned": "Kiosk"}
	_go_beside(Travel.MAPS % IslandStory.MAPS, marks[id], Vector2.ZERO if id == "arrive" else BESIDE)


## Onto a map a few steps from one of its Marker2Ds.
static func _go_beside(map_path: String, marker_name: String, offset: Vector2 = BESIDE) -> void:
	var nodes: SceneState = (load(map_path) as PackedScene).get_state()
	for i in nodes.get_node_count():
		if nodes.get_node_name(i) == marker_name:
			for p in nodes.get_node_property_count(i):
				if nodes.get_node_property_name(i, p) == "position":
					_go_at(map_path, nodes.get_node_property_value(i, p) + offset, "right")


## [map, the map the player comes from] for each Port Silver stage.
const SILVER_MAPS := {
	"train": [Travel.TRAIN_INTERIOR, ""], "station": [SilverStory.STATION, ""],
	"city": [SilverStory.CITY, SilverStory.STATION], "hotel": [SilverStory.HOTEL, SilverStory.CITY],
	"upstairs": [SilverStory.CORRIDOR, SilverStory.HOTEL], "morning": [SilverStory.CITY, SilverStory.HOTEL],
	"mart": [SilverStory.MART, SilverStory.CITY], "deck": [SilverStory.MART, SilverStory.CITY],
	"burglar": [SilverStory.CITY, SilverStory.HOTEL], "returned": [SilverStory.CITY, SilverStory.HOTEL],
}

static func _silver(fam: String, stage: String) -> void:
	var day := 0
	if stage in ["morning", "mart", "deck"]:
		day = 1
	elif stage in ["burglar", "returned"]:
		day = SilverStory.BURGLAR_DAY
	_in_silver(fam, day, stage)
	if stage == "returned":
		PokemonSitter.set_mode(PokemonSitter.FREE)
	if stage == "burglar":
		_go_beside(Travel.MAPS % SILVER_MAPS[stage][0], "Lake_Entrance", BY_THE_LAKE)
	else:
		_go(Travel.MAPS % SILVER_MAPS[stage][0], SILVER_MAPS[stage][1])


## Off the train in Port Silver with chapter 1 finished, on the morning of `day` (0 = just arrived).
static func _in_silver(fam: String, day: int, stage: String) -> void:
	_post_intro(fam, 16, "Morning")
	GameState.set_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG)
	GameState.set_flag(GymChampionCutscene.TRAVEL_FLAG)
	Travel.pass_hours(Travel.TRAIN_HOURS, Travel.SILVER)
	Chapter.begin_two()
	if day > 0:
		GameState.set_clock(day, 8.0)
	SilverStory.set_stage(stage)


# ============================================================
# STATE SET-UP
# ============================================================

static func _reset_story() -> void:
	for key in STORY_KEYS:
		GameState.progress.erase(key)
	for id: String in SilverDays.SCENES:
		GameState.progress.erase(SilverDays.SEEN % id)
	for id: String in GoldDays.SCENES:
		GameState.progress.erase(GoldDays.SEEN % id)
	for id: String in ExDays.scenes():
		GameState.progress.erase(ExDays.SEEN % id)
	for scene: Dictionary in SmallScene.scenes():
		GameState.progress.erase(SmallScene.SEEN % scene["id"])
	GameState.progress.erase(SmallScene.SLOT_KEY)
	GameState.progress["time_points"] = 0
	GameState.forced_opponent_overrides = {}
	GameState.clear_menu_return_state()
	GameState.use_spawn_position = false
	GameState.returning_from_battle = false
	GameState.battle_result = ""
	GameState.entering_from = ""
	if not (GameState.progress.get("opponents_beaten") is Array):
		GameState.progress["opponents_beaten"] = []


## "new" / "rules" / "played" / "expert" / "hard" -> [familiarity, hard_mode].
static func _answers(kind: String) -> Array:
	match kind:
		"rules":  return [GameState.FAMILIARITY_RULES, false]
		"played": return [GameState.FAMILIARITY_PLAYED, false]
		"expert": return [GameState.FAMILIARITY_EXPERT, false]
		"hard":   return [GameState.FAMILIARITY_EXPERT, true]
	return [GameState.FAMILIARITY_NEW, false]


## The intro answers set and the clock on the moment Olly meets them: the morning after a
## bedtime arrival, or the "rules" arrival evening itself.
static func _olly_morning(kind: String) -> void:
	var answers := _answers(kind)
	GameState.apply_new_game_answers(answers[0], answers[1])
	var profile := GameState.get_intro_profile()
	if profile["start_time"] == "Bedtime":
		GameState.progress["date"] = int(profile["start_date"]) + 1
		GameState.progress["time"] = "Morning"
	GameState.progress.erase(GameState.ARRIVAL_NIGHT_KEY)
	GameState.progress.erase(GameState.INTRO_DONE_FLAG)
	GameState.progress[OllyIntroCutscene.STAGE_KEY] = OllyIntroCutscene.STAGE_NONE


## Past Olly's intro, on `date` at `time`, with the given intro answers.
static func _post_intro(familiarity: String, date: int, time: String) -> void:
	GameState.progress["familiarity"] = familiarity
	GameState.progress["hard_mode"] = false
	GameState.progress["date"] = date
	GameState.progress["time"] = time
	GameState.progress[OllyIntroCutscene.STAGE_KEY] = OllyIntroCutscene.STAGE_DONE
	GameState.progress[GameState.INTRO_DONE_FLAG] = true
	if not GameState.progress.has(GameState.INTRO_PAIR_KEY):
		GameState.progress[GameState.INTRO_PAIR_KEY] = "Fire Shock"


## The café morning, invited and not sat down: "new"/"rules" have had Ellie's call (except
## the call itself, which clears it again); "played" met Olly outside, so he isn't there.
static func _cafe_morning(familiarity: String) -> void:
	_post_intro(familiarity, CafeBreakfastCutscene.CAFE_DATE, CafeBreakfastCutscene.CAFE_TIME)
	if familiarity == GameState.FAMILIARITY_PLAYED:
		GameState.progress[CafeBreakfastCutscene.OLLY_GONE_FLAG] = true
	else:
		GameState.progress[CafeBreakfastCutscene.CALL_DONE_FLAG] = true


## As if just back from one of the café matches, still sat at the table.
static func _cafe_back_from(battle_stage: String, opponent: String, results: Dictionary) -> void:
	GameState.progress[CafeBreakfastCutscene.STAGE_KEY] = battle_stage
	for key in results:
		GameState.progress[key] = results[key]
	GameState.returning_from_battle = true
	GameState.battle_result = ""   # the outro already said its line
	GameState.current_opponent_name = opponent
	GameState.player_position = CafeBreakfastCutscene.SEAT_PLAYER
	GameState.save_progress()
	SceneCache.change_scene(HARBOUR)


## "fish_call_<N>_<keeper>": exactly N fish sent, every milestone below N already rung (its
## item on the shelf), N itself due -- then the harbour loads and it rings, as after a catch.
static func _fish_milestone_call(familiarity: String, id: String) -> void:
	var parts := id.trim_prefix("fish_call_").split("_")
	var n := int(parts[0])
	_fish_shop_shift(familiarity, parts[1])
	GameState.progress[GameState.FISH_SHOP_INTRO_FLAG] = true
	FishShopCalls.debug_set_sent(n - 1)   # below N rung + revealed, N and up reset
	var rung: Array = FishShopCalls.milestones().filter(func(m): return int(m) < n)
	GameState.debug_set_fish_sent(n, null, rung)
	_go(HARBOUR, "Fish_Shop", func(_map): MapManager.ring_fish_shop_calls())


## A plain post-story day with `keeper` ("olly" / "alexander") behind the FISH counter.
const FISH_DAY := 4
static func _fish_shop_shift(familiarity: String, keeper: String) -> void:
	_post_intro(familiarity, FISH_DAY, "Morning" if keeper == "olly" else "Evening")
	GameState.progress[CafeBreakfastCutscene.STAGE_KEY] = CafeBreakfastCutscene.STAGE_DONE


## Morning 5 (or `time`) with days 2-3 done: the forest has just reopened.
static func _forest_morning(familiarity: String, time: String) -> void:
	_post_intro(familiarity, ForestReopening.DAY, time)
	GameState.progress[CafeBreakfastCutscene.STAGE_KEY] = CafeBreakfastCutscene.STAGE_DONE
	GameState.progress[TownHallTrioCutscene.STAGE_KEY] = TownHallTrioCutscene.STAGE_DONE
	GameState.progress[RegistrationReminders.TRIO_DONE_FLAG] = true
	var items: Array = GameState.progress.get("items", [])
	if not items.has(MapManager.TRACKER_ITEM):
		items.append(MapManager.TRACKER_ITEM)
	GameState.progress["items"] = items
	ForestReopening.walked = 0.0


## Midnight, the windmill story not started.
const WINDMILL_DAY := 12
const WINDMILL_RANK := 5
static func _windmill_night(familiarity: String) -> void:
	_post_intro(familiarity, maxi(GameState.get_date(), WINDMILL_DAY), "Bedtime")
	GameState.progress[CafeBreakfastCutscene.STAGE_KEY] = CafeBreakfastCutscene.STAGE_DONE
	GameState.progress[TownHallTrioCutscene.STAGE_KEY] = TownHallTrioCutscene.STAGE_DONE
	GameState.remove_item_from_collection(GameState.WINDMILL_KEY_ITEM)


static func _set_beaten(opponent: String, beaten: bool) -> void:
	var list: Array = GameState.progress["opponents_beaten"]
	if beaten and not list.has(opponent):
		list.append(opponent)
	elif not beaten:
		list.erase(opponent)


# ============================================================
# GOING THERE
# ============================================================

## Load `scene` as though arriving through its door from `from_map` ("" = default spawn),
## then call `after(scene_root)` once it is up (optional).
static func _go(scene: String, from_map: String = "", after: Callable = Callable()) -> void:
	GameState.entering_from = from_map
	GameState.save_progress()
	var tree := Engine.get_main_loop() as SceneTree
	var old := tree.current_scene
	SceneCache.change_scene(scene)
	if not after.is_valid():
		return
	while tree.current_scene == old or tree.current_scene == null:
		await tree.process_frame
	await tree.create_timer(AUTO_START_DELAY).timeout
	if is_instance_valid(tree.current_scene):
		after.call(tree.current_scene)


## Load `scene` with the player at `pos` facing `facing`, then call `after(scene_root)`.
static func _go_at(scene: String, pos: Vector2, facing: String, after: Callable = Callable()) -> void:
	GameState.save_menu_return_state(scene, pos, facing)
	GameState.save_progress()
	var tree := Engine.get_main_loop() as SceneTree
	var old := tree.current_scene
	SceneCache.change_scene(scene)
	if not after.is_valid():
		return
	while tree.current_scene == old or tree.current_scene == null:
		await tree.process_frame
	await tree.create_timer(AUTO_START_DELAY).timeout
	if is_instance_valid(tree.current_scene):
		after.call(tree.current_scene)


## Morning 3 with Olly's intro long done ("new" - Olly told them on day 1).
static func _registration_morning(familiarity: String, registered: bool) -> void:
	_post_intro(familiarity, TownHallTrioCutscene.DAY, TownHallTrioCutscene.MORNING)
	GameState.progress[CafeBreakfastCutscene.STAGE_KEY] = CafeBreakfastCutscene.STAGE_DONE
	var items: Array = GameState.progress.get("items", [])
	items.erase(MapManager.TRACKER_ITEM)
	if registered:
		items.append(MapManager.TRACKER_ITEM)
		GameState.progress[RegistrationReminders.TRIO_DONE_FLAG] = true
		GameState.progress[RegistrationReminders.FIRST_CALL_FLAG] = true
	GameState.progress["items"] = items


## Talk to the NPC called `npc_name` for the player (the real talk path, overrides and all).
static func _talk_to_npc(map_scene: Node, npc_name: String) -> void:
	for n in map_scene.get_tree().get_nodes_in_group("npcs"):
		if str(n.get("npc_name")) == npc_name:
			MapManager._on_player_npc_interact(n)
			return
	push_warning("DebugCutscenes: no '%s' on this load" % npc_name)


## The café starts when the table is talked to: do that for the player.
static func _talk_to_table(map_scene: Node) -> void:
	var override: Callable = MapManager.opponent_interact_overrides.get(CafeBreakfastCutscene.ELLIE_NAME, Callable())
	if not override.is_valid():
		push_warning("DebugCutscenes: the café isn't active on this load")
		return
	for n in map_scene.get_tree().get_nodes_in_group("opponents"):
		if str(n.get("opponent_name")) == CafeBreakfastCutscene.ELLIE_NAME:
			override.call(n)
			return
