class_name ExEliteCutscene
extends ExCutscene
## The Elite Hall: the Elite Four and their one heater, the last final with everybody in it, and what the first player
## does afterwards. "final" plays every time the player comes into the last room until all four finalists are beaten.

const GROUP := "EX LEAGUE — THE ELITE HALL"
const SCENES := {
	"thermostat": {"title": "The hall — four rooms, one heater", "map": "EX_Elite_Hall", "from": "EX_Hub", "flag": "ex_bosses"},
	"meet_sidney": {"title": "Sidney — the hair", "map": "EX_Elite_Sidney", "from": "EX_Elite_Hall", "after": "thermostat", "chain": true},
	"meet_phoebe": {"title": "Phoebe — the sheet", "map": "EX_Elite_Phoebe", "from": "EX_Elite_Sidney", "after": "meet_sidney", "chain": true},
	"meet_glacia": {"title": "Glacia — the ice cube", "map": "EX_Elite_Glacia", "from": "EX_Elite_Phoebe", "after": "meet_phoebe", "chain": true},
	"meet_drake": {"title": "Drake — this big", "map": "EX_Elite_Drake", "from": "EX_Elite_Glacia", "after": "meet_glacia", "chain": true},
	"final": {"title": "The last final — from the door to the trophy", "map": "EX_Elite_Final", "from": "EX_Elite_Drake", "after": "meet_drake", "chain": true, "flag": "ex_elite",
		"variants": {"lost_0": "The last final — after losing to Ellie", "won_1": "The last final — Ellie beaten", "won_2": "The last final — Olly beaten",
			"won_3": "The last final — Alexander beaten", "won_4": "The last final — champion, the bag and the credits"}},
	"letter": {"title": "The hotel — a letter with a map in it", "map": "EX_Hotel", "from": "EX_Hotel_Room", "after": "final", "chain": true, "flag": "ex_champion"},
}

const SIDNEY := "Elite Four Sidney"
const PHOEBE := "Elite Four Phoebe"
const GLACIA := "Elite Four Glacia"
const DRAKE := "Elite Four Drake"
const STEWARD := "Hall Steward Rosamond"
const SCOTT := "League Founder Scott"
const VOICE := "Commentator Gwenda"
const CRESSIDA := "Receptionist Cressida"

const THERMOSTAT := [
	[GLACIA, "18 degrees. Eighteen! I'm practically melting."],
	[PHOEBE, "The ghosts are cold. I'm asking for the ghosts."],
	[SIDNEY, "I don't care what it's on, as long as it doesn't do anything to the hair."],
	[DRAKE, "I once spent nine weeks in an open boat with no heating at all."],
	[SIDNEY, "It was a pedalo, Drake. It was a Sunday."],
	[STEWARD, "[!] Ahem. We've got a visitor. With four badges."],
	[SIDNEY, "Oh, no. We're supposed to be mysterious!"],
	[PHOEBE, "Quick! Everybody go and stand in the middle of something!"],
]
const THERMOSTAT_AFTER := [
	[STEWARD, "...That was the Elite Four."],
	[STEWARD, "One room after the other. There's one heater for the whole building, and whoever wins the most that week gets to choose. They've not had a visitor yet. It's been on 18 since we opened."],
]
const SIDNEY_MEETS := [
	["", "There's a click, and one lamp comes on. It's pointing at somebody's hair."],
	[SIDNEY, "Welcome... to the dark."],
	[SIDNEY, "Good, isn't it? It's one lamp. I did the switch with my foot. It takes 40 minutes to do the hair and four seconds to do the lamp."],
	[SIDNEY, "Come over when you're ready. Don't rush it. I've only got the one entrance."],
]
const PHOEBE_MEETS := [
	["", "There's a sheet in the middle of the room. It's got feet."],
	[PHOEBE, "Whoooo..."],
	[PHOEBE, "Who is it? I can't see. I didn't cut the holes. It's a nice sheet."],
	[PHOEBE, "My gran taught me this. She says that the trick's to believe in it. The other trick's to iron it."],
]
const GLACIA_MEETS := [
	["", "You can see your own breath in here. You can see hers as well. Hers is tidier."],
	[GLACIA, "Good afternoon. Would you care for a drink? I've got ice."],
	[GLACIA, "That's all of it. It's just ice. People always wait for the rest."],
	[GLACIA, "When you've finished shivering, we might begin."],
]
const DRAKE_MEETS := [
	[DRAKE, "...and it was THIS big. And I looked it in the eye. And I said..."],
	["", "There's nobody else in the room."],
	[DRAKE, "[!] Ah. How long have you been there? I was practising. It gets a bit bigger every time. I like to be ready for the next size."],
	[DRAKE, "You want the end of the story? You'll have to win. It's got a very good end. I'll think of it while we play."],
]

const FINALISTS := {"Ellie In The Final": "Ellie", "Olly In The Final": "Olly", "Alexander In The Final": "Alexander"}
const RESULT_KEY := "ex_final_result"
const FIRST_LOOKS := {"Ellie": "1Ellie_Dress", "Olly": "1Olly_Jeans_Bag", "Alexander": "1Alexander"}
## Who has come to watch, as far as there are seats.
const AUDIENCE := [SIDNEY, "Queuer Marjorie", PHOEBE, "Team Aqua Leader Archie", "Team Magma Leader Maxie", GLACIA, "Lamp Man Keith", DRAKE,
	"Queuer Digory", "Dig Leader Cassandra", "Queuer Ottilie", "Mission Controller Octavia", "Businessman Giovanni", "Kimono Sister Sayo", "Scorekeeper Phineas", "Queuer Clement"]
const WELCOME := [
	[VOICE, "Ladies and gentlemen! Queues of all lengths! Welcome to the very last final of the very first Pokémon EX LEAGUE!"],
	[SCOTT, "There are 800 chairs outside! Everybody in here's sitting on a chair! I've been counting them. I can't stop."],
	[VOICE, "Our challenger flew in with a kettle and a box of cards. Four areas and four badges later, here they are! It's... [NAME]!"],
	[VOICE, "And who's left to play? Scott wouldn't tell us. Scott's cried twice. Bring them in!"],
	["Ellie", "[!] It's US! Surprise! We came on the plane! I sat next to a CELLO!"],
	["Olly", "Alright, mate? You used to sit behind us at the Championship. Row 14. You had good crisps."],
	["Alexander", "Hello. I've read all of your results. I mean it nicely. I've made a graph."],
	["Ellie", "And THIS is [OTHER]! You know [OTHER]! You flew all this way because of [OTHER]! Say hello, [OTHER]!"],
	["", "[OTHER] looks at you for a while."],
	["First", "..."],
	["Olly", "Said all they needed to say."],
	["Alexander", "It's been like that since they won. They're saving it up."],
	[VOICE, "Four finalists! Four matches! One after another, or as many as you can manage before tea. First at the table... ELLIE!"],
]
const BACK_AGAIN := [VOICE, "And the challenger is BACK! Nobody's moved. Some of us have had a sandwich. We carry on where we stopped."]
const CALL := {
	"Olly In The Final": "Second at the table! He's a manager now, but he's brought his own towel. It's OLLY!",
	"Alexander In The Final": "Third! He's written it all down, and he's left the paper at home. It's ALEXANDER!",
	"The First Player": "And that leaves one. The Gym Challenge. The Neo League. The e-Card Championship. They've won all of it. They've never said a word about it. It's... [OTHER]!",
}
const BEFORE := {
	"Ellie In The Final": [["Ellie", "I remember my first big match. I dropped everything, twice. So if you drop something, I'll drop something as well. Then it's fair."]],
	"Olly In The Final": [["Olly", "I taught [OTHER] to play, you know. Well, I was in the room. I was eating."]],
	"Alexander In The Final": [["Alexander", "Statistically, I lose this. I've decided not to look at it statistically."]],
	"The First Player": [
		["", "[OTHER] sits down. They shuffle, for a long time. Nobody in the whole hall is eating anything."],
		["Olly", "They've got their serious face on."],
		["Ellie", "That's their only face, Olly."],
		["First", "..."],
		["Alexander", "That means good luck. I think. Or it's the lights."],
	],
}
const LOST := "Ooh, so close! The audience would like it to be known that they enjoyed that. Do you want to play that one again?"
const LEAVING := [VOICE, "They're going for a breath of air! Very wise. The seats are booked all week. We'll be here."]
const NEWS := {
	"Ellie In The Final": [["Ellie", "You WON! I'm so proud of you, and I've known you for ten minutes!"], ["Olly", "She's going to want to swap numbers. Just let it happen."]],
	"Olly In The Final": [["Olly", "Well, that's me done. Is anybody eating that?"], ["Alexander", "That's my graph, Olly."]],
	"Alexander In The Final": [["Alexander", "I lost, and I've not written it down. I'm just going to remember it. That's new."],
		["Ellie", "So that's... that's only..."], ["Olly", "Yep."]],
}
const WON := [
	["", "It's very quiet. Somebody in row 2 puts down a sandwich."],
	[VOICE, "It's... they've... I've got a line written down for this, and I can't read it. There's something in my eye."],
	[VOICE, "The Pokémon EX League has a CHAMPION! It's [NAME]!!!"],
]
const TALK := [
	["Ellie", "You did it! You really did it! Group hug! You as well! You're in the hug now! It's for life!"],
	["Olly", "Beaten all four of us. In one hall. I'm not even cross. I'm a bit cross. No, it's gone."],
	["Alexander", "Look at [OTHER]. They're smiling. I'm going to write THAT down."],
	["", "[OTHER] gets up, walks round the table, and puts something heavy in front of you. It's a bag. It's THE bag."],
	["Ellie", "[OTHER]? That's... that's all of your cards. That's every single one."],
	["First", "..."],
	["Olly", "They mean it. I've seen that face once. It was about a fishing rod."],
	["Alexander", "I think that they're saying it's your turn. They've got a harbour to look at, and about 40 kinds of fish to catch."],
	["First", "...Look after them."],
	["Ellie", "[!] THEY SAID SOMETHING!"],
	["Olly", "Four years! FOUR YEARS I've been waiting for that, and I was looking at the SANDWICHES!"],
]
const HANDED := "[OTHER] gave you everything: every card, every deck, every coin and every sleeve!\nFrom now on you do the matches, and [OTHER] does the fishing. You can swap between the two of you on the phone whenever you like."
const PRIZES := ["ex16_a", "ex16_b", "ex16_c", "ex16_d", "ex16_a", "ex16_b", "ex16_c", "ex16_d"]
const PRIZE_CASH := 1000
const PRIZE_NOTICE := "You received 8 Power Keepers packs and $1,000!"
const GOODBYE := [
	[SCOTT, "I had a speech. It was four pages. I've cried on it, and now it's one page, and it says \"chairs\"."],
	[SCOTT, "Thank you. That's what was on the other three."],
	["Olly", "Right! Food. Who's coming? There's a lift that does breakfast."],
]

const LETTER := [
	[CRESSIDA, "Good morning, Champion! That's what it says on your bill. I've crossed the bill out."],
	[CRESSIDA, "There's a letter for you. It hasn't got your name on it. It says, \"To whoever won the last one.\" I asked round. It's you."],
	["", "There's a card inside, with very neat handwriting on it."],
	["", "\"Dear winner. We do research into Pokémon cards in Holon, and we've got a small problem, and we'd like somebody who's good at them. There's a bed. Please don't bring your own cards. They go wrong here. Nobody knows why. That's the small problem.\""],
	["", "\"P.S. We've drawn you a map. It isn't very good.\""],
	[CRESSIDA, "Holon? That's Orville's plane, the one that nobody's ever been on. He'll be thrilled. He's been warming it up since we opened."],
	["", "You look at the map. It's mostly trees. In the corner, somebody's drawn an arrow, crossed it out, and drawn it again the other way round."],
]
const LETTER_NOTICE := "You've been invited to Holon!\nPilot Orville will take you there from the runway."


func run_thermostat() -> void:
	for i in 4:
		add_person([SIDNEY, PHOEBE, GLACIA, DRAKE][i], marker("Meet") + Vector2(-51 + i * 34, [0, -14, -14, 0][i]), ["right", "right", "left", "left"][i])
	call_on(STEWARD)
	await player_walk_path(MapPath.find(map, player.global_position, marker("Meet") + Vector2(0, 66)))
	player_face("up")
	await talk(THERMOSTAT.slice(0, 5))
	all_face(player.global_position)
	await talk(THERMOSTAT.slice(5))
	var door := marker("Friend_2") + Vector2(0, -22)
	for who: String in [PHOEBE, GLACIA, SIDNEY, DRAKE]:
		send_away(who, door, PARTY_SPEED * 1.5)
		await wait(BEAT)
	await nobody_busy()
	friend(STEWARD).face_position(player.global_position)
	player_face_position(friend(STEWARD).global_position)
	await talk(THERMOSTAT_AFTER)
	end("thermostat")


func run_meet_sidney() -> void:
	await _enter(SIDNEY, SIDNEY_MEETS)
	end("meet_sidney")


func run_meet_phoebe() -> void:
	await _enter(PHOEBE, PHOEBE_MEETS)
	end("meet_phoebe")


func run_meet_glacia() -> void:
	await _enter(GLACIA, GLACIA_MEETS)
	end("meet_glacia")


## The dragon tamer is telling his story to the wall.
func run_meet_drake() -> void:
	call_on(DRAKE, marker("Elite"), "up")
	friend(DRAKE).face("up")
	await player_walk_path(MapPath.find(map, player.global_position, marker("Player_Stands") + Vector2(0, 26)))
	player_face("up")
	await talk(DRAKE_MEETS.slice(0, 2))
	await wait(BEAT)
	friend(DRAKE).face("down")
	await talk(DRAKE_MEETS.slice(2))
	end("meet_drake")


func _enter(who: String, words: Array) -> void:
	call_on(who, marker("Elite"))
	await player_walk_path(MapPath.find(map, player.global_position, marker("Player_Stands") + Vector2(0, 26)))
	player_face("up")
	await talk(words)


# ============================================================
# THE FINAL
# ============================================================

func run_final() -> void:
	var result := str(GameState.progress.get(RESULT_KEY, ""))
	GameState.progress.erase(RESULT_KEY)
	_fill_the_hall()
	if result == "":
		await _walk_in()
	else:
		player.global_position = marker("Player_Stands")
		player_face("up")
		while MatchTransition.is_returning():
			await get_tree().process_frame
		await wait(BEAT * 2.0)
		if result != "won":
			if not await ask(speaker(VOICE), LOST):
				await _go_out()
				return
			close_box()
		elif not _left().is_empty():
			await talk(NEWS.get(ExLeague.FINALISTS[ExLeague.FINALISTS.find(_left()[0]) - 1], []))
	if _left().is_empty():
		await _champion()
	else:
		await _play(_left()[0])


## The debug menu: "won_2" = just back from beating the second of them.
static func set_up_variant(variant: String) -> void:
	for who: String in ExLeague.FINALISTS.slice(0, int(variant.get_slice("_", 1))):
		GameState.record_opponent_result(who, true)
	GameState.progress[RESULT_KEY] = variant.get_slice("_", 0)


func _left() -> Array:
	return ExLeague.FINALISTS.filter(func(who: String) -> bool: return not ExLeague.has_beaten(who))


func _fill_the_hall() -> void:
	outfits = FIRST_LOOKS.duplicate()
	take_over(ExLeague.FINALISTS + [VOICE])
	add_person(VOICE, marker("Commentator"))
	_cast[SCOTT] = spawn(SCOTT, str(_about(SCOTT)["sprite"]), marker("Scott"))
	var seat := 0
	for who: String in AUDIENCE:
		seat += 1
		var sprite := str(_about(who)["sprite"])
		if sprite != "":
			spawn(who, sprite, marker("Seats/Seat_%d" % seat))
	var first := SecondPlayer.other()
	for who: String in ORDER:
		add_friend(who, marker("Final_" + who))
	_cast["First"] = spawn("First", str(first.get("sprite", FIRST_LOOKS["Alexander"])), marker("Final_First"))


func speaker(who: String) -> Dictionary:
	if who == "First":
		return {"name": first_player(), "sprite": str(SecondPlayer.other().get("sprite", "")), "colour": "white", "node": _cast["First"]}
	return super(who)


func _walk_in() -> void:
	var friends := ORDER + ["First"]
	var new := _left().size() == ExLeague.FINALISTS.size()
	if new:
		for who: String in friends:
			friend(who).visible = false
	await player_walk_path(MapPath.find(map, player.global_position, marker("Player_Stands")))
	player_face("up")
	if not new:
		await talk([BACK_AGAIN])
		return
	await talk(WELCOME.slice(0, 4))
	var door := player.global_position + Vector2(0, 110)
	for who: String in friends:
		var spot := friend(who).global_position
		friend(who).global_position = door
		friend(who).visible = true
		walk_person(who, spot)
		await wait(BEAT)
	await wait(1.2)
	player_face("down")
	for who: String in friends:
		friend(who).face_position(player.global_position)
	await talk(WELCOME.slice(4, 12))
	player_face("up")
	await talk(WELCOME.slice(12))


func _play(who: String) -> void:
	if CALL.has(who):
		await talk([[VOICE, CALL[who]]])
	var name: String = FINALISTS.get(who, "First")
	await friend(name).glide_path([marker("Elite")], PARTY_SPEED)
	friend(name).face("down")
	player_face("up")
	await talk(BEFORE[who])
	GameState.save_current_location(map.get_scene_path(), player.position)
	var entry := CharacterSchedule.merge_constants({"name": who}, "opponents", who)
	ExLeague.dress_first_player(entry)
	MapManager.start_forced_battle(entry, {"result_key": RESULT_KEY, "no_time_advance": true,
		"friendly_name": entry["friendly_name"], "sprite": entry["sprite"]})


func _go_out() -> void:
	await talk([LEAVING])
	var room := map
	finish(true)
	room.enter_scene(Travel.MAPS % ExLeague.ELITE_HALL)


func _champion() -> void:
	SoundManagerScript.stop_bgm()
	friend("First").global_position = marker("Elite")
	friend("First").face("down")
	await talk(WON)
	celebrate()
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_VICTORY)
	await wait(1.5)
	player_face("down")
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await talk(TALK.slice(0, 3))
	var beside := player.global_position + Vector2(28, 0)
	await friend("First").glide_path([marker("Elite") + Vector2(86, 0), marker("Elite") + Vector2(86, 38), beside], PARTY_SPEED * 0.8)
	friend("First").face("left")
	player_face("right")
	await talk(TALK.slice(3))
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	var words := HANDED.replace("[OTHER]", first_player())
	SecondPlayer.hand_over()
	await notice(words)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(PRIZE_NOTICE)
	GameState.add_cash(PRIZE_CASH)
	PackOpeningManager.open_packs(PRIZES)
	await PackOpeningManager.all_packs_opened
	await talk(GOODBYE)
	SoundManagerScript.fade_out_bgm(FADE_TIME)
	await fade_out()
	ExDays.done("final")
	GameState.set_flag(ExLeague.CHAMPION_FLAG)
	GameState.save_progress()
	var room := map
	await ChapterCredits.play(room, 3)
	finish(true)
	GameState.entering_from = ExLeague.ELITE_HALL
	SceneCache.change_scene(Travel.MAPS % ExLeague.HUB)


func run_letter() -> void:
	call_on(CRESSIDA)
	await go_to(CRESSIDA, 40.0)
	await talk(LETTER)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	GameState.set_flag(ExLeague.HOLON_FLAG)
	await notice(LETTER_NOTICE)
	end("letter")
