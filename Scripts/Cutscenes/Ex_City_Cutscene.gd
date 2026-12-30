class_name ExCityCutscene
extends ExCutscene
## The old city's five sisters: which Eevee is the sensible one, and which restaurant they've been not going to for 11 years.
## The Eevee is asked several times, and doesn't answer.

const GROUP := "EX LEAGUE — THE OLD CITY"
const SCENES := {
	"city_five": {"title": "Five sisters and one Eevee", "map": "EX_City", "mark": "Gate", "after": "hotel"},
	"city_table": {"title": "A table for five", "map": "EX_City", "mark": "Restaurant", "times": ["Morning", "Afternoon", "Evening"], "after": "city_five", "area_wins": 3},
	"city_noodles": {"title": "The usual, please", "map": "EX_City", "mark": "Noodles", "times": ["Afternoon", "Evening", "Night"], "after": "city_table", "area_wins": 7},
	"city_whisper": {"title": "Don't tell the others", "map": "EX_City", "mark": "Whisper", "times": ["Morning", "Afternoon", "Evening"], "after": "city_noodles", "wins": 2},
	"city_holiday": {"title": "Misty and Sabrina are on holiday", "map": "EX_City", "mark": "Quay", "times": ["Morning", "Afternoon", "Evening"], "after": "city_five", "flag": "ex_minis"},
	"city_rehearsal": {"title": "The rehearsal — somebody wake the Eevee", "map": "EX_City_Theatre", "mark": "Stage_Foot", "times": ["Morning", "Afternoon", "Evening"], "after": "city_holiday", "wins": 2},
	"city_play": {"title": "The Eevee Who Couldn't Decide", "map": "EX_City_Theatre", "mark": "Aisle", "times": ["Evening", "Night"], "after": "city_rehearsal", "wins": 2},
	"city_friday": {"title": "Friday", "map": "EX_City", "mark": "Noodles", "times": ["Afternoon", "Evening", "Night"], "after": "city_play", "flag": "ex_boss_city"},
}

const UMEKO := "Kimono Sister Umeko"
const SAYO := "Kimono Sister Sayo"
const KIKYO := "Kimono Sister Kikyo"
const AZAMI := "Kimono Sister Azami"
const HAGI := "Kimono Sister Hagi"
const SISTERS := [UMEKO, SAYO, KIKYO, AZAMI, HAGI]
const EEVEE := "Eevee"
const MISTY := "City Leader Misty"
const SABRINA := "City Leader Sabrina"
const LANCELOT := "Stage Director Lancelot"
const CLOTHILDE := "Restaurant Owner Clothilde"
const ALF := "Noodle Cook Alf"

const STROLL := 70.0
const HURRY := 130.0
const TINY_STEPS := 60.0
## Seconds between two people who walk one behind the other.
const IN_A_ROW := 0.95
const IN_A_HURRY := 0.4
## Where the five sit at the noodle bar's tables: the maps' own markers.
const SEATS := {UMEKO: ["Umeko", "right"], SAYO: ["Sayo", "left"], KIKYO: ["Kikyo", "right"], AZAMI: ["Azami", "right"], HAGI: ["Hagi", "left"]}
const DECK_FOLDER := "EX Unseen Forces"

const FIVE := [
	[UMEKO, "[!] You there! You've got a sensible face. Settle something for us."],
	[SAYO, "This Eevee's turned up at our door. It's old enough to evolve. It needs advice."],
	[KIKYO, "Quick advice!"],
	[UMEKO, "Flareon. You save a fortune on heating."],
	[SAYO, "Vaporeon. You save a fortune on baths."],
	[KIKYO, "Jolteon! You save TIME!"],
	[AZAMI, "Umbreon. It's dark half of the time. I've counted."],
	[HAGI, "Espeon. I'm not going to say why. You're about to agree with me."],
	[UMEKO, "We've been over it very calmly for a week. There's a vase gone."],
]
const FIVE_EEVEE := [
	["", "Everybody looks at the Eevee. The Eevee looks at everybody, one at a time."],
]
const FIVE_AFTER := [
	["", "It sits down in front of you, scratches its ear, and goes off to look at a tree."],
	[KIKYO, "It's thinking about it! It's thinking about it FAST!"],
	[AZAMI, "It's had a week."],
	[UMEKO, "Then we'll settle it with cards, like grown-ups. Get to know the place, and beat a few people. Then come and find us, and we'll see who's sensible."],
	[HAGI, "You'll want one of these. You were going to ask."],
]
const FIVE_CARD := "ex10-55"
const FIVE_NOTICE := "You received an Eevee! It hasn't decided either."

const TABLE := [
	[CLOTHILDE, "Ladies! Your table's ready! It's right by the window!"],
	[UMEKO, "Ah. Yes. Not today, thank you. It's a bit... warm, in there. For some of us."],
	[SAYO, "And there's a draught. For some of us."],
	[KIKYO, "And it's slow! I expect! I've never been in!"],
	[AZAMI, "And there's a window. I don't want people to see me chew."],
	[HAGI, "I knew that everybody would say that."],
	[UMEKO, "...The usual, then?"],
	[SAYO, "The usual."],
	[KIKYO, "The usual!"],
]
const TABLE_AFTER := [
	[CLOTHILDE, "Every Friday, for 11 years. They stand there. They can't agree. Then they go and eat at that stall, by the market."],
	[CLOTHILDE, "It isn't Friday today. They've started practising."],
	[CLOTHILDE, "I fold five napkins into swans. Then I unfold them again. I've got very good at swans. Here, this was under one."],
]
const TABLE_CARD := "ex10-91"
const TABLE_NOTICE := "You received a Sitrus Berry. It was wrapped in a swan."

const NOODLES := [
	[ALF, "Five of the usual! Mind the bottom bit, ladies. It's stuck to the bowl. The top bit's stuck to the bottom bit."],
	[UMEKO, "Mm."],
	[SAYO, "Mm! It's... wet."],
	[KIKYO, "It's very quick! It's quick because it's cold!"],
	[AZAMI, "I can't see what's in it. I count that as a kindness."],
	[HAGI, "I knew that it'd taste like this. I came anyway."],
	[ALF, "There's a small one for you, [NAME]. On the house. I can't take money for it. It wouldn't be right."],
	["", "You eat a noodle. It takes a while. It might be string."],
]
const NOODLES_EEVEE := [
	["", "The Eevee has a sniff at it. It picks up the bowl in its teeth, and takes it back to the cook."],
	[ALF, "That's fair."],
	[UMEKO, "Well! That was lovely. Same again on Friday?"],
	[SAYO, "...Lovely."],
	[AZAMI, "Lovely."],
	["", "Nobody looks at anybody."],
]
const NOODLES_CARD := "ex10-85"
const NOODLES_NOTICE := "You received a Fluffy Berry. You found it in the noodles. It's the best part."

const WHISPER := {
	UMEKO: "Psst. Don't tell the others. I can't STAND those noodles. I'd love to go to the nice place, by the theatre. But Sayo's so fond of that stall.",
	SAYO: "Psst! It's a secret. I dream about the nice place, by the theatre. They do swans. I'd never say. It'd break Kikyo's heart. She loves those noodles.",
	KIKYO: "Psst! Quick! Nice place! By the theatre! I've read the menu 40 times! But Azami likes the stall! Don't say! Bye!",
	AZAMI: "...I want a swan. Hagi mustn't know. She's never happier than with that bowl.",
	HAGI: "You're about to tell me that they've all said the same thing. ...Oh. They HAVE. I didn't see that. I don't look when it's family. I thought that it'd be rude.",
}
const WHISPER_ASK := "Are you going to tell them? You are, aren't you? All at once, or one at a time?"
const WHISPER_ALL := [
	["", "You tell them. All of them. All at once."],
	[UMEKO, "..."],
	[SAYO, "..."],
	[KIKYO, "...!"],
	[AZAMI, "Eleven years."],
	[UMEKO, "That's 572 bowls. EACH."],
	[KIKYO, "I had SECONDS! I had seconds to be POLITE!"],
	[SAYO, "Then we're going. We're going to the nice place. Tonight! ...We can't go tonight. I've got nothing to wear."],
	[HAGI, "You're wearing silk down to the floor."],
	[SAYO, "It's my noodle silk."],
	[UMEKO, "We'll go when there's something to celebrate. When somebody's beaten the whole city. We'll go then, all five of us, and [NAME] had better hurry up."],
	[HAGI, "They will. Have these. I already know what you're going to do with them."],
]
const WHISPER_CARDS := ["ex10-91", "ex10-93"]
const WHISPER_NOTICE := "You received a Sitrus Berry and a Warp Point. Neither of them tastes of noodles."

const HOLIDAY := [
	[MISTY, "Look at that! Boats! And I don't have to do ANYTHING about them! Hello! Are you a trainer? Don't answer that. I'm on my holidays."],
	[SABRINA, "Hello, [NAME]. I'm Sabrina. You were about to tell me your name. Sorry. I do try to wait."],
	[MISTY, "We're not running a Gym this week. We aren't battling anybody. I've brought one deck, for the train. And another, in case that one gets wet."],
	[SABRINA, "A man in a beret is going to run round that corner."],
	[MISTY, "Sabrina. We said no predictions."],
	[SABRINA, "It's not a prediction. I can hear him."],
]
const HOLIDAY_LANCELOT := [
	[LANCELOT, "[!] Disaster! It's a disaster! My two leads have run off! With each other! To sell CHEESE!"],
	[MISTY, "Is it good cheese?"],
	[LANCELOT, "It's VERY good cheese! It opens in three days! The play, not the cheese! I need two people with presence, and big voices, and no plans!"],
	[SABRINA, "We'd love to."],
	[MISTY, "We'd WHAT?"],
	[SABRINA, "I've packed the costumes."],
	[MISTY, "...Is there swimming in it?"],
	[LANCELOT, "There's a blue sheet. Two people wave it."],
	[MISTY, "I'm in. [NAME], come and watch! Oh, and if you've beaten enough people by then, we'll put a real match in it. The front row won't know what's hit them. It'll be water."],
	[SABRINA, "This is for you. You'll sit on it later."],
]
const HOLIDAY_CARD := "ex10-99"
const HOLIDAY_NOTICE := "You received a Cyclone Energy. You make a note not to sit on it."

const REHEARSAL := [
	[LANCELOT, "From the top! It's night. Umbreon comes on. Azami, we can't see you."],
	[AZAMI, "It's night."],
	[LANCELOT, "...Yes. Very good. Now, the five great Pokémon each call to the little Eevee. With feeling!"],
	[UMEKO, "Come to the fire, small one! It's half the price of gas!"],
	[SAYO, "Come to the water! Bring a towel!"],
	[KIKYO, "Come to the lightning it's this way hurry up it's gone!"],
	[HAGI, "You'll come to me. It's on page 40."],
	[LANCELOT, "And NOW, the Eevee walks on, slowly, with the weight of the world on its shoulders!"],
	["", "Nothing happens. A cushion in the third row sneezes."],
]
const REHEARSAL_EEVEE := [
	["", "The Eevee climbs the steps. It stops in the middle of the stage. It turns round three times."],
	["", "It lies down. It's asleep."],
	[MISTY, "Is that in the script?"],
	[LANCELOT, "It is NOW! Did you SEE that? The weariness! The doubt! Don't wake it! Everybody else, act round it!"],
	[SABRINA, "It'll wake up at the end."],
	[MISTY, "Sabrina!"],
	[SABRINA, "I've read the script, Misty. Everybody was given one."],
	[LANCELOT, "[NAME]! You're the audience! How was it? No! Tell me tomorrow! Tell me when it's finished! Come in the evening, and bring your hands. We'll need the clapping."],
]
const REHEARSAL_CARD := "ex10-86"
const REHEARSAL_NOTICE := "You received a Mary's Request. She's asked for a seat near the door."

const AUDIENCE := {
	"Gate Minder Isembard": "Seat_2", "Noodle Cook Alf": "Seat_3", CLOTHILDE: "Seat_5", "Lantern Lighter Myfanwy": "Seat_7", "Goldfish Man Terence": "Seat_9",
	"Boat Hirer Olaf": "Seat_11", "Sand Raker Benedicta": "Seat_14", "Early Riser Noreen": "Seat_18",
}
const PLAY_TITLE := "The Eevee Who Couldn't Decide"
const PLAY_ONE := [
	[LANCELOT, "Shhh! Take your seat! It's started! It's been started for an hour!"],
]
const PLAY_TWO := [
	[MISTY, "Behold, the sea! Swish. Swish. Swish!"],
	[SABRINA, "Little Eevee. Five roads are before you. One of them's got better parking."],
	[UMEKO, "Fire!"],
	[SAYO, "Water!"],
	[KIKYO, "Lightning!"],
	[AZAMI, "Night."],
	[HAGI, "Morning. It comes after night, Azami. I'm only saying."],
	[SABRINA, "And now it wakes. And now, at last, it must choose."],
]
const PLAY_CHOICE := [
	["", "The Eevee wakes up. It looks at Umeko. It looks at Sayo. It looks at Kikyo, who's moved. It looks at Azami, or near her. It looks at Hagi."],
	["", "Nobody in the theatre breathes. Somebody stops halfway through a crisp."],
]
const PLAY_ENDING := [
	["", "It walks down the steps, along the aisle, and sits on your foot."],
	[LANCELOT, "It's not in the script. It's not in ANY script."],
	[UMEKO, "It doesn't want to be any of us."],
	[SAYO, "It wants to be an Eevee."],
	[HAGI, "...I didn't see that coming. Isn't that lovely?"],
	[AZAMI, "It IS the sensible one. It's got fur, and it doesn't glow."],
	[KIKYO, "That took FIVE HOURS! It was WORTH it!"],
]
const PLAY_CURTAIN := [
	[LANCELOT, "They're standing up! They're STANDING! They might be leaving! No, they're CLAPPING!"],
	[MISTY, "I waved the sea! Did you see me wave the sea? [NAME], beat enough people here, and we'll be up on this stage waiting for you. I'm not even tired."],
	[SABRINA, "You sat on it, didn't you?"],
]
const PLAY_CARDS := ["ex10-98", "ex10-55"]
const PLAY_NOTICE := "You received a Boost Energy, and another Eevee. It's the same one, but signed. It's a paw."

const FRIDAY := [
	[ALF, "[!] It's you! They're not here! It's Friday, and they're not HERE. They've gone to the nice place. I'm happy for them. I've cooked five by mistake."],
	[ALF, "11 years. I never got it right, you know. I'd have liked to get it right once."],
]
const FRIDAY_BACK := [
	[KIKYO, "Five of the usual! Quick! We've got to get the taste out!"],
	[ALF, "[!] Out? Was it bad?"],
	[UMEKO, "It was perfect. It was the best dinner that I've ever had. There were swans."],
	[SAYO, "We all sat there being perfect. Nobody pulled a face. Nobody had anything to say."],
	[AZAMI, "I could see everybody. They all looked sad. It was very well lit."],
	[HAGI, "So I said, \"I know what you're all thinking.\" And I did."],
	[UMEKO, "It's horrible, this. It's always been horrible. But it's horrible with you lot. Budge up."],
]
const FRIDAY_OWNER := [
	[CLOTHILDE, "Is there room for one more? I've been looking out of that window at you for 11 years. I had to know."],
	["", "She has a noodle. She thinks about it for a long time."],
	[CLOTHILDE, "It's the worst thing that I've ever eaten. Is it like this EVERY week?"],
	[ALF, "Every week, madam."],
	[CLOTHILDE, "I'll bring the napkins."],
]
const FRIDAY_EEVEE := [
	["", "The Eevee sits down in the middle. It has a noodle. It thinks about it. It has another one."],
	[KIKYO, "It DECIDED something!"],
	[HAGI, "And you beat the whole city, [NAME]. We said that we'd celebrate. So this is from all of us. We couldn't agree on which one."],
]
const FRIDAY_DECKS := ["Golden Sky", "Silvery Ocean"]


## The sisters, each at their own place round `middle`, looking at it.
func _place(places: Dictionary, middle: Vector2, look: Vector2) -> void:
	for who: String in places:
		add_person(who, middle + places[who]).face_position(look)


func _all_look_at(who: Array, at: Vector2) -> void:
	for name_of: String in who:
		friend(name_of).face_position(at)


## One after another down the same path, so that they walk in a row.
func _file_off(who: Array, to: Vector2) -> void:
	for name_of: String in who.slice(0, -1):
		send_away(name_of, to, STROLL)
		await wait(IN_A_ROW)
	await send_away(who[-1], to, STROLL)


## Everybody to their own place, {who: where}, each a little after the one before.
func _all_walk(places: Dictionary, speed: float) -> void:
	var on_the_way := {}
	for who: String in places:
		on_the_way[who] = true
		_one_walks(who, places[who], speed, on_the_way)
		await wait(IN_A_HURRY)
	while not on_the_way.is_empty():
		await player.get_tree().process_frame


func _one_walks(who: String, to: Vector2, speed: float, on_the_way: Dictionary) -> void:
	await walk_person(who, to, speed)
	on_the_way.erase(who)


func _sit_at_the_bar() -> void:
	for who: String in SEATS:
		add_person(who, marker(SEATS[who][0]), SEATS[who][1])


func run_city_five() -> void:
	var gate := marker("Gate")
	take_over(SISTERS + [EEVEE])
	_place({UMEKO: Vector2(-34, 36), SAYO: Vector2(-17, 58), KIKYO: Vector2(4, 72), AZAMI: Vector2(25, 58), HAGI: Vector2(42, 36)}, gate, gate + Vector2(4, 40))
	add_person(EEVEE, gate + Vector2(4, 36), "up")
	await come_to(gate + Vector2(4, -8), gate + Vector2(4, 60))
	_all_look_at(SISTERS, player.global_position)
	await talk(FIVE)
	var small := friend(EEVEE)
	_all_look_at(SISTERS, small.global_position)
	await line(FIVE_EEVEE[0])
	close_box()
	for who: String in SISTERS:
		small.face_position(friend(who).global_position)
		await wait(0.5)
	await small.glide_to(gate + Vector2(4, 22), TINY_STEPS)
	small.face("up")
	await line(FIVE_AFTER[0])
	close_box()
	await send_away(EEVEE, gate + Vector2(-90, 30), TINY_STEPS)
	_all_look_at(SISTERS, player.global_position)
	await talk(FIVE_AFTER.slice(1))
	await give_cards([FIVE_CARD], FIVE_NOTICE)
	await _file_off([KIKYO, AZAMI, SAYO, UMEKO, HAGI], gate + Vector2(4, 260))
	end("city_five")


func run_city_table() -> void:
	var front := marker("Restaurant")
	take_over(SISTERS)
	add_person(CLOTHILDE, front, "down")
	_place({UMEKO: Vector2(-52, 40), SAYO: Vector2(-27, 48), KIKYO: Vector2(0, 52), AZAMI: Vector2(27, 48), HAGI: Vector2(52, 40)}, front, front)
	await come_to(front + Vector2(-70, 12), front)
	await talk(TABLE)
	await _file_off([UMEKO, SAYO, KIKYO, AZAMI, HAGI], front + Vector2(-214, 170))
	friend(CLOTHILDE).face_position(player.global_position)
	player_face_position(front)
	await talk(TABLE_AFTER)
	await give_cards([TABLE_CARD], TABLE_NOTICE)
	end("city_table")


func run_city_noodles() -> void:
	var front := marker("Noodles")
	call_on(ALF, marker("Cook"))
	take_over(SISTERS + [EEVEE])
	_sit_at_the_bar()
	await come_to(front + Vector2(34, 20), front + Vector2(0, 50))
	await talk(NOODLES)
	add_person(EEVEE, front + Vector2(150, 2), "left")
	await friend(EEVEE).glide_to(front + Vector2(58, 26), TINY_STEPS)
	await wait(0.6)
	await line(NOODLES_EEVEE[0])
	close_box()
	await walk_person(EEVEE, front + Vector2(-12, 2), TINY_STEPS)
	friend(EEVEE).face("left")
	friend(ALF).face_position(friend(EEVEE).global_position)
	await talk(NOODLES_EEVEE.slice(1))
	await give_cards([NOODLES_CARD], NOODLES_NOTICE)
	end("city_noodles")


func run_city_whisper() -> void:
	var spot := marker("Whisper")
	take_over(SISTERS)
	await come_to(spot, spot + Vector2(0, 40))
	var from := {UMEKO: Vector2(-170, 30), SAYO: Vector2(170, 30), KIKYO: Vector2(-170, 30), AZAMI: Vector2(170, 30), HAGI: Vector2(-170, 30)}
	for who: String in SISTERS:
		var actor := add_person(who, spot + from[who])
		var side := 24.0 * signf(from[who].x)
		await walk_person(who, spot + Vector2(side, 0), HURRY)
		actor.face_position(spot)
		player_face_position(actor.global_position)
		await line([who, WHISPER[who]])
		close_box()
		if who != HAGI:
			await send_away(who, spot + from[who], HURRY)
	await ask(speaker(HAGI), WHISPER_ASK)
	close_box()
	player_face("down")
	var ring := {KIKYO: spot + Vector2(-16, 50), AZAMI: spot + Vector2(16, 50), UMEKO: spot + Vector2(-46, 36), SAYO: spot + Vector2(46, 36)}
	for who: String in ring:
		friend(who).visible = true
		friend(who).modulate.a = 1.0
	friend(UMEKO).global_position.x -= PARTY_GAP
	friend(SAYO).global_position.x += PARTY_GAP
	await _all_walk(ring, HURRY)
	_all_look_at(SISTERS, spot)
	await talk(WHISPER_ALL)
	await give_cards(WHISPER_CARDS, WHISPER_NOTICE)
	end("city_whisper")


func run_city_holiday() -> void:
	var quay := marker("Quay")
	take_over([MISTY, SABRINA, LANCELOT])
	add_person(MISTY, quay + Vector2(-24, 24), "down")
	add_person(SABRINA, quay + Vector2(24, 24), "down")
	await come_to(quay + Vector2(0, -6), quay + Vector2(0, 40))
	_all_look_at([MISTY, SABRINA], player.global_position)
	await talk(HOLIDAY)
	add_person(LANCELOT, quay + Vector2(-210, -30), "right")
	await walk_person(LANCELOT, quay + Vector2(-34, -12), HURRY)
	friend(LANCELOT).face("right")
	_all_look_at([MISTY, SABRINA], friend(LANCELOT).global_position)
	player_face_position(friend(LANCELOT).global_position)
	await talk(HOLIDAY_LANCELOT.slice(0, 8))
	_all_look_at([MISTY, SABRINA], player.global_position)
	player_face("down")
	await talk(HOLIDAY_LANCELOT.slice(8))
	await give_cards([HOLIDAY_CARD], HOLIDAY_NOTICE)
	send_away(LANCELOT, quay + Vector2(-210, -30), HURRY)
	await wait(0.4)
	await send_away(MISTY, quay + Vector2(-210, -20), STROLL)
	end("city_holiday")


## The five of them in a row along the front of the stage, with the two leaders behind.
func _on_stage() -> void:
	take_over(SISTERS + [MISTY, SABRINA, EEVEE, LANCELOT])
	var middle := marker("Stage_Middle")
	_place({UMEKO: Vector2(-60, 6), SAYO: Vector2(-36, 8), AZAMI: Vector2(36, 8), HAGI: Vector2(60, 6)}, middle, middle + Vector2(0, 200))
	add_person(KIKYO, middle + Vector2(16, 10), "down")
	add_person(MISTY, middle + Vector2(-46, -12), "down")
	add_person(SABRINA, middle + Vector2(46, -12), "down")
	_all_look_at(SISTERS, middle + Vector2(0, 2000))


func run_city_rehearsal() -> void:
	_on_stage()
	var foot := marker("Stage_Foot")
	add_person(LANCELOT, foot + Vector2(-28, 6), "up")
	await come_to(foot + Vector2(6, 18), foot + Vector2(6, -60))
	await talk(REHEARSAL)
	var small := add_person(EEVEE, foot + Vector2(80, 58), "left")
	await wait(0.4)
	await small.glide_path([foot + Vector2(36, 24), foot + Vector2(24, -4), foot + Vector2(0, -34), marker("Stage_Middle") + Vector2(-8, 16)], TINY_STEPS)
	await line(REHEARSAL_EEVEE[0])
	close_box()
	for facing: String in ["left", "up", "right", "down", "left", "up", "right", "down"]:
		small.face(facing)
		await wait(0.16)
	await talk(REHEARSAL_EEVEE.slice(1, 7))
	friend(LANCELOT).face_position(player.global_position)
	player_face_position(friend(LANCELOT).global_position)
	await line(REHEARSAL_EEVEE[7])
	close_box()
	await give_cards([REHEARSAL_CARD], REHEARSAL_NOTICE)
	end("city_rehearsal")


func run_city_play() -> void:
	take_over([LANCELOT, EEVEE])
	var aisle := marker("Aisle")
	add_person(LANCELOT, aisle + Vector2(26, -8), "left")
	await come_to(aisle, aisle + Vector2(26, -8))
	await talk(PLAY_ONE)
	await fade_out()
	_on_stage()
	for who: String in AUDIENCE:
		add_person(who, marker(AUDIENCE[who]), "up")
	friend(LANCELOT).global_position = marker("Stage_Foot") + Vector2(-26, 0)
	friend(LANCELOT).face("up")
	var small := add_person(EEVEE, marker("Stage_Middle") + Vector2(-8, 16), "down")
	player.global_position = aisle + Vector2(0, -60)
	player_face("up")
	await title_card(PLAY_TITLE, 60)
	await fade_in()
	await talk(PLAY_TWO)
	for who: String in SISTERS:
		small.face_position(friend(who).global_position)
		await wait(0.4)
	small.face("down")
	await talk(PLAY_CHOICE)
	await wait(1.0)
	await small.glide_path([marker("Stage_Foot") + Vector2(0, -30), marker("Stage_Foot"), player.global_position + Vector2(0, -16)], TINY_STEPS)
	small.face("down")
	await talk(PLAY_ENDING)
	await celebrate()
	await talk(PLAY_CURTAIN)
	await give_cards(PLAY_CARDS, PLAY_NOTICE)
	end("city_play")


func run_city_friday() -> void:
	var front := marker("Noodles")
	call_on(ALF, marker("Cook"))
	take_over(SISTERS + [EEVEE])
	await come_to(front + Vector2(-8, 4), marker("Cook"))
	friend(ALF).face_position(player.global_position)
	await talk(FRIDAY)
	var gate := front + Vector2(132, 24)
	var seats := {}
	for who: String in SISTERS:
		add_person(who, gate + Vector2(PARTY_GAP * seats.size(), 0), "left")
		seats[who] = marker(SEATS[who][0])
	player_face("down")
	await _all_walk(seats, HURRY)
	for who: String in SEATS:
		friend(who).face(SEATS[who][1])
	await talk(FRIDAY_BACK)
	add_person(CLOTHILDE, gate, "left")
	await walk_person(CLOTHILDE, front + Vector2(34, 14), STROLL)
	friend(CLOTHILDE).face("down")
	await talk(FRIDAY_OWNER)
	add_person(EEVEE, gate, "left")
	await walk_person(EEVEE, front + Vector2(66, 40), TINY_STEPS)
	friend(EEVEE).face("down")
	await line(FRIDAY_EEVEE[0])
	close_box()
	_all_look_at(SISTERS, player.global_position)
	await talk(FRIDAY_EEVEE.slice(1))
	for deck: String in FRIDAY_DECKS:
		await give_deck(DECK_FOLDER, deck)
	end("city_friday")
