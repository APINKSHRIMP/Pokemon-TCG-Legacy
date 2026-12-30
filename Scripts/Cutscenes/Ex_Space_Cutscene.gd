class_name ExSpaceCutscene
extends ExCutscene
## The space centre and the rocket that has been about to start for eleven days.

const GROUP := "EX LEAGUE — SPACE"
const BY_DAY := ["Morning", "Afternoon", "Evening"]
const SCENES := {
	"space_countdown": {"title": "Space — the countdown", "map": "EX_Space", "mark": "Countdown", "times": BY_DAY, "after": "hotel"},
	"space_ladder": {"title": "Space — who has the ladder", "map": "EX_Space", "mark": "Plaza", "times": BY_DAY, "after": "space_countdown", "wins": 2},
	"space_sandwich": {"title": "Space — a sandwich in the navigation", "map": "EX_Space_Centre", "mark": "Meet", "times": BY_DAY, "after": "space_ladder", "area_wins": 12},
	"space_meteorite": {"title": "Space — four billion years old, still warm", "map": "EX_Space", "mark": "Scone_Mark", "times": BY_DAY, "after": "space_countdown", "wins": 2},
	"space_visitor": {"title": "Space — a visitor in the moon garden", "map": "EX_Space", "mark": "Garden_Mark", "times": ["Afternoon", "Evening"], "after": "space_meteorite", "wins": 2},
	"space_rehearsal": {"title": "Space — Tate and Liza, page three", "map": "EX_Space", "mark": "Twins_Mark", "times": BY_DAY, "after": "space_countdown", "flag": "ex_minis", "area_wins": 35},
	"space_launch": {"title": "Space — the rocket goes up", "map": "EX_Space", "mark": "Countdown", "times": BY_DAY, "after": "space_countdown", "flag": "ex_boss_space"},
}

const EUSTACE := "Rocket Engineer Eustace"
const ALOYSIUS := "Countdown Reader Aloysius"
const PERDITA := "Flag Holder Perdita"
const RUDYARD := "Ticket Inspector Rudyard"
const SYBIL := "Late Psychic Sybil"
const NORBERT := "Ladder Man Norbert"
const HORTENSE := "Sandwich Maker Hortense"
const QUIGLEY := "Meteorite Professor Quigley"
const FENWICK := "Crater Inspector Fenwick"
const ZEBEDEE := "Home-Made Alien Zebedee"
const VISITOR := "Definitely Deoxys"
const MINERVA := "Flight Commander Minerva"
const TATE := "Psychic Twin Tate"
const LIZA := "Psychic Twin Liza"
const OCTAVIA := "Mission Controller Octavia"
const IGNATIA := "Navigator Ignatia"
const THOMASINA := "Biscuit Arm Operator Thomasina"
const URSULA := "Button Presser Ursula"

const RUN := 130.0
const PAD_PLAYER := Vector2(526, 744)
const PAD_CROWD := {EUSTACE: Vector2(486, 740), ALOYSIUS: Vector2(570, 734), PERDITA: Vector2(612, 750), RUDYARD: Vector2(446, 748)}
const PAD_LATE := Vector2(680, 744)
const PAD_VIEW := Vector2(350, 514)

const COUNT_ONE := [
	[EUSTACE, "[!] You're just in time! It goes up in ten seconds!"],
	[EUSTACE, "It's been about to go up for eleven days. Stand behind the line. There isn't a line. Stand behind me."],
	[ALOYSIUS, "Ten. Nine. Eight."],
]
const COUNT_TWO := [
	[ALOYSIUS, "Siete. Seis. Cinco."],
	[EUSTACE, "...What's that? What's he doing?"],
	[PERDITA, "Is it going up, or is he ordering?"],
	[ALOYSIUS, "It's the wrong page! It comes in nine languages! The wind turned it over!"],
	[EUSTACE, "The rocket doesn't KNOW that one! It's still waiting for seven!"],
	["", "The rocket does nothing. It does it for quite a long time."],
	[ALOYSIUS, "Shall I go back to eight?"],
	[EUSTACE, "You can't go BACK. That's time travel. That's a different department."],
	[RUDYARD, "And you'd all need new tickets."],
]
const COUNT_LATE := [
	[SYBIL, "[!] STOP! The page is going to turn over! I've SEEN it!"],
	[SYBIL, "..."],
	[SYBIL, "It's already turned over, hasn't it?"],
	[EUSTACE, "That's Sybil. Sybil sees the future. It takes a minute to get here."],
	[EUSTACE, "It's tomorrow, then. It's definitely tomorrow. Here, have one of these, we got them for the party."],
]
const COUNT_GIFT := ["ex8-91"]
const COUNT_NOTICE := "You received Space Center! There's a bit of cake on the back."

const LADDER_ONE := [
	[EUSTACE, "[!] You! Have you seen a ladder go past?"],
	[EUSTACE, "It goes up today, but the door's up at the top, and somebody's got the ladder. It's about this long. It's got a man on the end."],
]
const LADDER_TWO := [
	[EUSTACE, "I've looked everywhere. I even looked up. You need a ladder to look up properly."],
	[EUSTACE, "...What? What are you looking at?"],
]
const LADDER_THREE := [
	[EUSTACE, "NORBERT! The LADDER!"],
	[NORBERT, "It's not a ladder, it's a rope. It's a ladder if you believe in it."],
	[EUSTACE, "The commander's got to get in! At the top! Of the rocket!"],
	[NORBERT, "Why don't you take the lift?"],
	[EUSTACE, "..."],
	[EUSTACE, "What lift?"],
	[NORBERT, "The big grey thing next to the rocket. It's got a lift in it. That's all it is. It's a lift, with a lot of confidence."],
	[EUSTACE, "I thought that was holding it UP."],
	[NORBERT, "I've been going up and down in it for my lunch. Lovely view."],
]
const LADDER_LATE := [
	[SYBIL, "[!] The ladder! NORBERT'S got the ladder!"],
	[NORBERT, "Hello, Sybil."],
	[SYBIL, "Oh, you're all here. That's nice."],
	[EUSTACE, "It's too late to go up today. I've got to go and say sorry to a lift. Take these, they were in my ladder pocket."],
]
const LADDER_GIFT := ["ex9-81", "ex9-81"]
const LADDER_NOTICE := "You received 2 PokéNav. They'd have found the ladder."

const CENTRE_VIEW := Vector2(336, 60)
const ROOM_PLAYER := Vector2(336, 340)
const ROOM_URSULA := Vector2(250, 350)
const ROOM_THOMASINA := Vector2(420, 350)
const SANDWICH_ONE := [
	[OCTAVIA, "This is Mission Control. Nobody panic. It goes up today, so nobody panic."],
	[OCTAVIA, "Navigator! Show us the way to the moon, please."],
	[IGNATIA, "Up on the big screen now."],
]
const SANDWICH_TWO := [
	["", "There's a dotted line on the screen. It goes up to the moon, round the back, down again, and into the kitchen."],
	[OCTAVIA, "...Why does it stop in the kitchen?"],
	[IGNATIA, "It's the shortest way to the kitchen."],
	[OCTAVIA, "I'm not panicking. Who told it to go to the KITCHEN?"],
	[IGNATIA, "It goes wherever the thing in the slot says. I put the map in the slot. And I put my lunch... on the plate."],
	[IGNATIA, "..."],
	[IGNATIA, "I had a very chewy lunch."],
]
const SANDWICH_THREE := [
	[THOMASINA, "Stand back, everybody. This is what the arm's FOR."],
	["", "The arm goes in. The arm comes out. It's holding a cheese sandwich as if it were a baby bird."],
	[THOMASINA, "Cheese and pickle. It's done four hundred thousand miles, in its head."],
	[OCTAVIA, "Good. Calm. Somebody put the map in, and nobody touch anything."],
	[URSULA, "..."],
	[URSULA, "I touched something."],
	["", "All the blinds go down."],
	[OCTAVIA, "That's today gone, then. Nobody can see the rocket."],
	[OCTAVIA, "You were very calm. I like that in a visitor. Have these. They were in the sandwich. I didn't ask."],
]
const SANDWICH_GIFT := ["ex9-83", "ex9-83"]
const SANDWICH_NOTICE := "You received 2 Rare Candy. One's got pickle on it."

const ROCK_PLAYER := Vector2(1636, 1342)
const ROCK_CROWD := {QUIGLEY: Vector2(1676, 1338), FENWICK: Vector2(1598, 1338)}
const ROCK_FROM := Vector2(1470, 1296)
const ROCK_LATE := Vector2(1440, 1296)
const ROCK_ONE := [
	[QUIGLEY, "[!] Don't breathe! Sorry. Breathe over there."],
	[QUIGLEY, "The big one's old news. Look at THIS. It was right next to it. A little one! It must be four billion years old."],
	[FENWICK, "It's still warm."],
	[QUIGLEY, "It's come a long way, Fenwick. You'd be warm."],
	[FENWICK, "It's got a crust."],
	[QUIGLEY, "All the good ones have a crust. And look, dark bits! Those are from before the sun!"],
	[FENWICK, "There's a paper doily under it."],
	[QUIGLEY, "...We don't know everything about space, do we?"],
]
const ROCK_TWO := [
	[HORTENSE, "Hello! Has anybody seen a scone? I put it down to look at the hole."],
	[QUIGLEY, "Madam, we're in the middle of... what sort of a scone?"],
	[HORTENSE, "Raisins."],
	[QUIGLEY, "..."],
	[HORTENSE, "Oh, there it is! Thank you for looking after it."],
	["", "Hortense eats the early solar system. It takes two bites."],
	[QUIGLEY, "I've written forty pages about that."],
	[HORTENSE, "Is there a page about butter? It wanted butter."],
]
const ROCK_LATE_WORDS := [
	[SYBIL, "[!] Nobody bite the rock! It's a SCONE!"],
	[HORTENSE, "It was, yes."],
	[QUIGLEY, "You might as well have this. I drew it on, over there, by the big one. That one IS a rock. I've licked it twice."],
]
const ROCK_GIFT := ["ex8-89", "ex8-36", "ex8-47"]
const ROCK_NOTICE := "You received Meteor Falls, Lunatone and Solrock! There are crumbs in the envelope."

const VISIT_PLAYER := Vector2(1702, 984)
const VISIT_FROM := Vector2(1800, 872)
const VISIT_ZEBEDEE := Vector2(1697, 1096)
const VISIT_ONE := [
	[VISITOR, "[!] GREETINGS. I am a Deoxys. I am from space."],
	[VISITOR, "Take me to your... is there a toilet?"],
]
const VISIT_TWO := [
	[ZEBEDEE, "[!] It's one of US! GREETINGS! I'm from space as well!"],
	[VISITOR, "Oh no."],
	[ZEBEDEE, "Which way did you come? I came round by the big star, and then the number 40."],
	[VISITOR, "...I got the number 40."],
	[ZEBEDEE, "That's MY BUS!"],
	[VISITOR, "Can I be honest? I'm not a Deoxys. It's a costume. The zip's stuck. I've been a Deoxys since Sunday."],
]
const VISIT_ASK := "Could you have a go at the zip? It's round the back. Mind the tail, it's a sock."
const VISIT_YES := [
	["", "You pull. It goes up. It goes down. It comes off in your hand."],
	[VISITOR, "That's fine. I live in here now."],
]
const VISIT_NO := [
	[VISITOR, "No, you're right. It's gone past zips. I live in here now."],
]
const VISIT_THREE := [
	[VISITOR, "I'm Lancelot. I do the car park. Nobody ever says hello to the car park."],
	[VISITOR, "But everybody says hello to a Deoxys. A lady gave me a cake. I've had my picture taken with a baby."],
	[ZEBEDEE, "I've got a spare antenna at home. It's a spoon, but it's a good spoon."],
	[VISITOR, "...Would it go with the ears?"],
	[ZEBEDEE, "We could get the bus together."],
	[VISITOR, "I'd like that. Here, these are for you. I bought them so I'd know what I looked like."],
]
const VISIT_GIFT := ["ex8-16", "ex8-18"]
const VISIT_NOTICE := "You received 2 Deoxys! Neither of them has a zip."

const TWINS_PLAYER := Vector2(1750, 772)
const TWINS_LATE := Vector2(1802, 881)
const TWINS_ONE := [
	[TATE, "We've been..."],
	[LIZA, "...expecting you."],
	[TATE, "We are two people, with..."],
	[LIZA, "...one mind."],
	[TATE, "We've never had to ask each other..."],
	[LIZA, "...what's for tea."],
	[TATE, "And our favourite thing in all the world is..."],
	[LIZA, "Cheese."],
	[TATE, "...Swimming. It says swimming."],
	[LIZA, "Swimming's page FOUR. We're on page THREE."],
	[TATE, "I've only GOT page four! You had page three! It was on the fridge!"],
	["", "A lot of paper falls out of Tate's sleeve."],
	[LIZA, "..."],
	[TATE, "It isn't telepathy."],
	[LIZA, "We rehearse."],
	[TATE, "Tuesdays and Thursdays."],
	[LIZA, "In the kitchen."],
	[TATE, "[!] Liza! We didn't rehearse THAT!"],
	[LIZA, "[!] We finished each other's sentence! For REAL!"],
]
const TWINS_TWO := [
	[SYBIL, "[!] Don't believe them! They've got it all written down!"],
	[TATE, "We've just told them, Sybil."],
	[SYBIL, "I know. I'm just seeing it now. You were very brave."],
	[LIZA, "Sybil's the only real one here. It's a shame about the minute."],
	[TATE, "We'd love a match with you. One each. You can start with..."],
	[LIZA, "...either of us!"],
	[TATE, "I was going to say me."],
	[LIZA, "Have a page. We've got lots. There's a card stuck to that one."],
]
const TWINS_GIFT := ["ex9-4"]
const TWINS_NOTICE := "You received Gardevoir! It was holding page three together."

const LAUNCH_CROWD := {EUSTACE: Vector2(486, 740), ALOYSIUS: Vector2(570, 734), PERDITA: Vector2(644, 744), RUDYARD: Vector2(446, 748), NORBERT: Vector2(406, 736), HORTENSE: Vector2(606, 758),
		TATE: Vector2(470, 776), LIZA: Vector2(504, 778)}
const LAUNCH_LATE := Vector2(710, 744)
const LAUNCH_ONE := [
	[EUSTACE, "[!] [NAME]! It's today! It's REALLY today!"],
	[EUSTACE, "The ladder's a lift. The sandwich is on a plate. And I've glued the pages together."],
	[NORBERT, "The commander's in. She took the lift. She said that it was the best bit."],
	["", "\"This is Mission Control,\" says the loudspeaker. \"Nobody panic. You can panic a LITTLE.\""],
	[ALOYSIUS, "Ten. Nine. Eight. Seven."],
	[ALOYSIUS, "I've never got to seven. It's lovely here. Six. Five. Four. Three."],
	[TATE, "Two..."],
	[LIZA, "...one!"],
	[ALOYSIUS, "That was MY one!"],
]
const LAUNCH_TWO := [
	[PERDITA, "It's gone! It's really GONE! And so's my flag!"],
	[HORTENSE, "There were six sandwiches in that."],
	[EUSTACE, "Eleven days. I don't know what to do with my hands."],
	["", "Four minutes go by. Somebody passes the toffee apples round."],
]
const LAUNCH_THREE := [
	[SYBIL, "[!] Everybody get back! It's about to go UP!"],
	[RUDYARD, "It's coming down, Sybil."],
	[SYBIL, "Is it? Already?"],
]
const LAUNCH_FOUR := [
	[TATE, "It's come down..."],
	[LIZA, "...exactly where it was."],
	[RUDYARD, "So where did it go?"],
	[EUSTACE, "Up!"],
	[RUDYARD, "And now it's come back."],
	[EUSTACE, "Well, YES. We LIVE here. What would we want it up THERE for?"],
]
const LAUNCH_FIVE := [
	[MINERVA, "Four minutes! I finished the crossword! The last one was \"UP\"!"],
	[MINERVA, "I looked out of the window, and you could see everything. The hotel, and the desert, and all of you. You were all waving. So I waved."],
	[MINERVA, "I dropped my pen. It didn't fall. I laughed so much that I missed the moon."],
	[EUSTACE, "Same time tomorrow?"],
	[MINERVA, "Can't. I've got a cold coming."],
	[EUSTACE, "This is for you, [NAME]. We made one for everybody who was here at the start. You were here at the start of the end. That counts."],
]
const LAUNCH_COIN := "Deoxys Espeon Silver"
const LAUNCH_NOTICE := "You received a silver Deoxys coin! It's been to space. It was in the commander's shoe."
const LAUNCH_DECK := ["EX Deoxys", "Starcharge"]

const PUFF := preload("res://Image_Assets/Map_Objects/EX_Space_Puff.png")
const TOWER := Vector2(538, 684)
const ROCKET_FOOT := 146.0
const ROCKET_HIGH := 980.0
const SHAKE := 1.5
const SHAKE_TIME := 1.6
const UP_TIME := 5.0
const DOWN_TIME := 5.5
const SMOKE_COLOUR := Color(0.93, 0.93, 0.98, 0.9)
const FLAME_COLOUR := Color(1.0, 0.72, 0.25)


## The people of a scene, each in a place of their own, looking at `at`.
func _stand(people: Dictionary, at: Vector2) -> void:
	take_over(people.keys())
	for who: String in people:
		add_person(who, people[who]).face_position(at)


func _arrive(who: String, from: Vector2, distance: float = 34.0, speed: float = PARTY_SPEED) -> void:
	take_over([who])
	add_person(who, from)
	await come_here(who, distance, speed)


## Sybil, about a minute after it would have been any use.
func _too_late(from: Vector2, words: Array, distance: float = 44.0) -> void:
	await _arrive(SYBIL, from, distance, RUN)
	for who: String in _cast:
		if who != SYBIL and is_instance_valid(friend(who)) and friend(who).visible:
			friend(who).face_position(friend(SYBIL).global_position)
	await talk(words)


func _look_back() -> void:
	look_at_point(player.global_position)


func run_space_countdown() -> void:
	_stand(PAD_CROWD, PAD_VIEW)
	await come_to(PAD_PLAYER, PAD_VIEW)
	friend(EUSTACE).face_position(player.global_position)
	await talk(COUNT_ONE)
	friend(EUSTACE).face("up")
	look_at_point(PAD_VIEW)
	await wait(1.4)
	await line(COUNT_TWO[0])
	close_box()
	await wait(0.8)
	_look_back()
	friend(EUSTACE).face_position(friend(ALOYSIUS).global_position)
	friend(ALOYSIUS).face_position(friend(EUSTACE).global_position)
	await talk(COUNT_TWO.slice(1))
	await _too_late(PAD_LATE, COUNT_LATE)
	await give_cards(COUNT_GIFT, COUNT_NOTICE)
	end("space_countdown")


func run_space_ladder() -> void:
	var spot := marker("Plaza")
	await come_to(spot, spot + Vector2(0, 40))
	await _arrive(EUSTACE, spot + Vector2(-190, -36), 34.0, RUN)
	await talk(LADDER_ONE)
	take_over([NORBERT])
	add_person(NORBERT, spot + Vector2(-190, 20), "right")
	_pass_by(spot + Vector2(190, -30))
	await talk(LADDER_TWO)
	await nobody_busy()
	friend(EUSTACE).face_position(friend(NORBERT).global_position)
	await line(LADDER_THREE[0])
	close_box()
	await come_here(NORBERT, 32.0, PARTY_SPEED)
	friend(EUSTACE).face_position(friend(NORBERT).global_position)
	await talk(LADDER_THREE.slice(1))
	await _too_late(spot + Vector2(-190, 0), LADDER_LATE, 58.0)
	await give_cards(LADDER_GIFT, LADDER_NOTICE)
	end("space_ladder")


func _pass_by(to: Vector2) -> void:
	_busy += 1
	await walk_person(NORBERT, to, PARTY_SPEED)
	_busy -= 1


func run_space_sandwich() -> void:
	var octavia := call_on(OCTAVIA, marker("Octavia"))
	call_on(IGNATIA, marker("Desk_Left"))
	call_on(THOMASINA, marker("Arm"))
	take_over([URSULA])
	add_person(URSULA, ROOM_URSULA, "up")
	await come_to(ROOM_PLAYER, octavia.global_position)
	await line(SANDWICH_ONE[0])
	octavia.face("left")
	friend(IGNATIA).face_position(octavia.global_position)
	await talk(SANDWICH_ONE.slice(1))
	for who: String in [OCTAVIA, IGNATIA, THOMASINA]:
		friend(who).face("up")
	look_at_point(CENTRE_VIEW)
	await wait(1.4)
	await line(SANDWICH_TWO[0])
	close_box()
	_look_back()
	octavia.face_position(friend(IGNATIA).global_position)
	friend(IGNATIA).face_position(octavia.global_position)
	await talk(SANDWICH_TWO.slice(1))
	await walk_person(THOMASINA, ROOM_THOMASINA)
	friend(THOMASINA).face_position(octavia.global_position)
	await line(SANDWICH_THREE[0])
	close_box()
	await walk_person(THOMASINA, marker("Desk_Left_2"))
	friend(THOMASINA).face("left")
	await wait(0.6)
	octavia.face("down")
	await talk(SANDWICH_THREE.slice(1))
	await give_cards(SANDWICH_GIFT, SANDWICH_NOTICE)
	end("space_sandwich")


func run_space_meteorite() -> void:
	_stand(ROCK_CROWD, ROCK_PLAYER)
	await come_to(ROCK_PLAYER, ROCK_CROWD[QUIGLEY])
	await talk(ROCK_ONE)
	await _arrive(HORTENSE, ROCK_FROM, 62.0, PARTY_SPEED)
	friend(QUIGLEY).face_position(friend(HORTENSE).global_position)
	friend(FENWICK).face_position(friend(HORTENSE).global_position)
	await talk(ROCK_TWO)
	await _too_late(ROCK_LATE, ROCK_LATE_WORDS, 90.0)
	await give_cards(ROCK_GIFT, ROCK_NOTICE)
	end("space_meteorite")


func run_space_visitor() -> void:
	await come_to(VISIT_PLAYER, VISIT_FROM)
	await _arrive(VISITOR, VISIT_FROM)
	await talk(VISIT_ONE)
	await _arrive(ZEBEDEE, VISIT_ZEBEDEE, 30.0, RUN)
	friend(VISITOR).face_position(friend(ZEBEDEE).global_position)
	await talk(VISIT_TWO)
	friend(VISITOR).face_position(player.global_position)
	var helped := await ask(speaker(VISITOR), VISIT_ASK)
	if helped:
		friend(VISITOR).face("up")
		await wait(0.6)
	await talk(VISIT_YES if helped else VISIT_NO)
	friend(VISITOR).face_position(player.global_position)
	await talk(VISIT_THREE)
	await give_cards(VISIT_GIFT, VISIT_NOTICE)
	_leave(VISITOR)
	await send_away(ZEBEDEE, VISIT_ZEBEDEE)
	await nobody_busy()
	end("space_visitor")


func _leave(who: String) -> void:
	_busy += 1
	await send_away(who, VISIT_ZEBEDEE, PARTY_SPEED, 120.0)
	_busy -= 1


func run_space_rehearsal() -> void:
	call_on(TATE, marker("Tate"))
	call_on(LIZA, marker("Liza"))
	await come_to(TWINS_PLAYER, marker("Tate").lerp(marker("Liza"), 0.5))
	await line(TWINS_ONE[0])
	var turned := TWINS_ONE.size() - 2
	await talk(TWINS_ONE.slice(1, turned))
	friend(TATE).face_position(friend(LIZA).global_position)
	friend(LIZA).face_position(friend(TATE).global_position)
	await talk(TWINS_ONE.slice(turned))
	await _too_late(TWINS_LATE, TWINS_TWO, 40.0)
	await give_cards(TWINS_GIFT, TWINS_NOTICE)
	end("space_rehearsal")


func run_space_launch() -> void:
	_stand(LAUNCH_CROWD, PAD_VIEW)
	await come_to(PAD_PLAYER, PAD_VIEW)
	friend(EUSTACE).face_position(player.global_position)
	await line(LAUNCH_ONE[0])
	await talk(LAUNCH_ONE.slice(1, 4))
	friend(EUSTACE).face("up")
	look_at_point(PAD_VIEW)
	await talk(LAUNCH_ONE.slice(4))
	var rocket := map.get_node("TILE_MAPS/Rocket") as Sprite2D
	var home := rocket.position
	var fire := _fire_under(rocket)
	await _trembles(rocket, home)
	await _fly(rocket, home - Vector2(0, ROCKET_HIGH), UP_TIME, Tween.EASE_IN)
	_burn(fire, false)
	_look_back()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_confetti_applause)
	await celebrate()
	await talk(LAUNCH_TWO)
	take_over([SYBIL])
	add_person(SYBIL, LAUNCH_LATE)
	await come_here(SYBIL, 60.0, RUN)
	await talk(LAUNCH_THREE)
	for who: String in _cast:
		friend(who).face_position(PAD_VIEW)
	player_face("up")
	look_at_point(PAD_VIEW)
	_burn(fire, true)
	await _fly(rocket, home, DOWN_TIME, Tween.EASE_OUT)
	_burn(fire, false)
	await wait(1.2)
	await talk(LAUNCH_FOUR)
	await _arrive(MINERVA, TOWER, 30.0, RUN)
	_look_back()
	await talk(LAUNCH_FIVE)
	GameState.add_coin_to_collection(LAUNCH_COIN)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(LAUNCH_NOTICE)
	await give_deck(LAUNCH_DECK[0], LAUNCH_DECK[1])
	for burner: Node in fire:
		burner.queue_free()
	end("space_launch")


func _trembles(rocket: Sprite2D, home: Vector2) -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_taxi_intro)
	var over := Time.get_ticks_msec() + int(SHAKE_TIME * 1000.0)
	while Time.get_ticks_msec() < over:
		rocket.position = home + Vector2(randf_range(-SHAKE, SHAKE), 0.0).round()
		await get_tree().process_frame
	rocket.position = home


func _fly(rocket: Sprite2D, to: Vector2, seconds: float, way: Tween.EaseType) -> void:
	var tween := rocket.create_tween()
	tween.tween_property(rocket, "position", to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(way)
	await tween.finished


## Smoke and flames that go up and down with the rocket.
func _fire_under(rocket: Sprite2D) -> Array:
	var out := []
	for flame: bool in [false, true]:
		var puffs := CPUParticles2D.new()
		puffs.texture = PUFF
		puffs.show_behind_parent = true
		puffs.position = Vector2(0, ROCKET_FOOT)
		puffs.amount = 40 if flame else 70
		puffs.lifetime = 0.45 if flame else 2.2
		puffs.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		puffs.emission_rect_extents = Vector2(22 if flame else 48, 4)
		puffs.direction = Vector2.DOWN
		puffs.spread = 14.0 if flame else 80.0
		puffs.gravity = Vector2.ZERO
		puffs.initial_velocity_min = 90.0 if flame else 20.0
		puffs.initial_velocity_max = 150.0 if flame else 60.0
		puffs.scale_amount_min = 0.7 if flame else 1.0
		puffs.scale_amount_max = 1.3 if flame else 2.6
		puffs.color = FLAME_COLOUR if flame else SMOKE_COLOUR
		var fades := Gradient.new()
		fades.set_color(0, Color.WHITE)
		fades.set_color(1, Color(1, 1, 1, 0))
		puffs.color_ramp = fades
		rocket.add_child(puffs)
		out.append(puffs)
	return out


func _burn(fire: Array, on: bool) -> void:
	for burner: CPUParticles2D in fire:
		burner.emitting = on
