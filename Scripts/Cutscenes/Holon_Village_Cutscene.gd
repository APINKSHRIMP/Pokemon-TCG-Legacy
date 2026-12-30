class_name HolonVillageCutscene
extends ExCutscene
## Holon has a tower, six theories and one report. Alexander comes to measure it, and has to say out loud what he finds.
## The lake next door is quiet, and everybody there would like to tell you about it.

const GROUP := "HOLON — THE VILLAGE AND THE LAKE"
const VILLAGE := "Holon_Village"
const LAB := "Holon_Lab"
const LAKE := "Holon_Lake"
const SCENES := {
	"village_arrival": {"title": "Arrival — five theories and a biscuit", "map": VILLAGE, "mark": "Arrive", "region": Travel.HOLON, "after": "forest_end"},
	"village_report": {"title": "The report — page one", "map": VILLAGE, "mark": "Tower_Front", "region": Travel.HOLON, "after": "village_arrival", "area_wins": 4},
	"village_alexander": {"title": "Alexander — the man from Silph", "map": VILLAGE, "mark": "Meet", "region": Travel.HOLON, "after": "village_report", "area_wins": 7},
	"village_measure": {"title": "The lab — he measures it four times", "map": LAB, "mark": "Meet", "region": Travel.HOLON, "after": "village_alexander", "area_wins": 10},
	"village_truth": {"title": "The tower — he says it out loud", "map": VILLAGE, "mark": "Tower_Front", "region": Travel.HOLON, "after": "village_measure", "area_wins": 13},
	"village_after": {"title": "The last word — the knob", "map": VILLAGE, "mark": "Circle", "region": Travel.HOLON, "after": "village_truth", "flag": "ex_boss_village"},
	"lake_quiet": {"title": "The lake — isn't it quiet?", "map": LAKE, "mark": "Village_Road", "region": Travel.HOLON, "flag": "ex_boss_village"},
	"lake_level": {"title": "The Warden — one metre forty", "map": LAKE, "mark": "Water_Post", "region": Travel.HOLON, "times": ["Morning", "Afternoon"], "after": "lake_quiet", "area_wins": 3},
	"lake_minute": {"title": "The stones — one minute's quiet", "map": LAKE, "mark": "Isle", "region": Travel.HOLON, "after": "lake_quiet", "area_wins": 8},
	"lake_oars": {"title": "The ferry — the oars go back", "map": LAKE, "mark": "Ferry_Shore", "region": Travel.HOLON, "after": "lake_quiet", "flag": "ex_boss_lake"},
}

const HEAD := "Holon Head Researcher"
const TANSY := "Holon Greeter Tansy"
const AUGUSTIN := "Holon Mentor Augustin"
const ZENOBIA := "Holon Adventurer Zenobia"
const OCTAVIAN := "Holon Researcher Octavian"
const GRISELDA := "Tea Maker Griselda"
const TYPIST := "Report Writer Millicent-Jane"
const LEOFRIC := "Gate Keeper Leofric"
const ALEXANDER := "Alexander"
const ONDINE := "Lake Warden Ondine"
const WYSTAN := "Ferryman Wystan"
const MORTIMER := "Quiet Enthusiast Mortimer"
const CRESSIDA := "Quiet Enthusiast's Wife Cressida"
const ANNELIESE := "Yoga Teacher Anneliese"
const CLEMENTINA := "Bird Imitator Clementina"
const DUDLEY := "Nap Champion Dudley"
const STROLL := 95.0
const HURRY := 150.0

const HELLO_ONE := [
	[TANSY, "Welcome to Holon! The grass is pink, the trees are blue, and the milk's a bit... Water."],
	[TANSY, "Did you bring any cards of your own? You didn't? Oh, good. The last one's still a metal Squirtle. He's opening tins."],
]
const HELLO_TWO := [
	[AUGUSTIN, "[!] A visitor! Tell them that it's the altitude!"],
	[ZENOBIA, "It's the BREAKFASTS!"],
	[OCTAVIAN, "It's leaking out of the ground! I've got it in a bucket!"],
	[HEAD, "Stop it, all of you. You'll put them off their biscuit."],
	["", "She gives you a biscuit. It's faintly magnetic."],
]
const HELLO_THREE := [
	[HEAD, "I'm the Head Researcher. That's the tower. It hums, and Pokémon come out the wrong type. We've been finding out why for eleven years."],
	[HEAD, "We've got a theory each. It's lovely. Nobody's ever had to share."],
	[HEAD, "But we've got to hand in a report, and there's only room for one. So here's what we do. You play them. Everybody plays by their own theory. Whoever's right ought to win."],
	[AUGUSTIN, "That isn't how it works at all."],
	[HEAD, "No, but it's how it works on Thursdays."],
	[HEAD, "Here. You can't work here without a tower. It's a rule. It's a small tower."],
]
const HELLO_CARDS := ["ex11-94", "ex11-95"]
const HELLO_NOTICE := "You received Holon Research Tower and Holon Researcher. One of them's humming."

const PAGE_ONE := [
	[OCTAVIAN, "Right. Page one. \"It's the energy in the ground.\" There. Done. Shall we have lunch?"],
	[ZENOBIA, "You can't write that! They BEAT you! I saw it! It's the breakfasts. Write \"breakfasts\"."],
	[AUGUSTIN, "They beat you as well. They haven't even HAD breakfast."],
	["", "All three of them look at you."],
	[ZENOBIA, "Have you?"],
]
const PAGE_ATE := "Did you have breakfast?"
const PAGE_YES := [
	[ZENOBIA, "HA! Breakfast! Write it down!"],
	[AUGUSTIN, "What did you have it on? A table? How HIGH was the table?"],
]
const PAGE_NO := [
	[ZENOBIA, "NOTHING? And you still won? Then... it's the breakfasts that you DIDN'T have."],
	[AUGUSTIN, "You can't have a theory about no sausages."],
]
const PAGE_TWO := [
	[OCTAVIAN, "Whose pen is this? It's writing in Fire."],
	["", "There's a small hole in page one, with smoke coming out of it."],
	[AUGUSTIN, "Well, that's further than we got last year."],
	[AUGUSTIN, "Take these. They were for page two."],
]
const PAGE_CARDS := ["ex11-93", "ex11-97"]
const PAGE_NOTICE := "You received Holon Mentor and Holon Scientist. They're a bit warm round the edges."

const SILPH_ONE := [
	[ALEXANDER, "[!] Oh! It's you! You beat me at the last final. I had it at sixty-forty. I've still got the graph."],
	[ALEXANDER, "I'm here for work. Silph's sent me. They asked for somebody who's careful, and I'd already packed."],
]
const SILPH_TWO := [
	[HEAD, "[!] Who's this? Who are YOU? Have you got a theory? We're full."],
	[ALEXANDER, "No. I've got a thermometer, a ruler and a notebook. I thought that I'd measure it first."],
	["", "Nobody says anything for a bit."],
	[HEAD, "Measure it."],
	[OCTAVIAN, "Can you DO that?"],
	[ALEXANDER, "I'm going to do it four times. And then somebody at Silph's going to check it. They've never checked my work before. It's usually just gone out of the window."],
	[HEAD, "And what if it's not a theory that we like?"],
	[ALEXANDER, "Then I'll write that down too. Neatly."],
	[HEAD, "Hm. I don't trust him. He's got a RULER."],
]
const SILPH_THREE := [
	[ALEXANDER, "Would you do me a favour? Keep on playing them. If the numbers change when somebody wins, it's the people. If they don't, it's the tower."],
	[ALEXANDER, "You're my constant. That's the nicest thing that you can call somebody. In a notebook."],
]

const LAB_ONE := [
	[ALEXANDER, "Good, you're here. Look at this. It's the hum. I've measured it at breakfast, lunch, tea and bedtime."],
	[TYPIST, "Is that an ending? Can I type it?"],
	[ALEXANDER, "Not yet. It's the same all day. It isn't the altitude, it isn't the ground, and it isn't the breakfasts. I had nine sausages, to be fair to her."],
	[GRISELDA, "He did. He had to have a lie-down under the machine."],
]
const LAB_TWO := [
	[ALEXANDER, "That's when I saw it. There's a little metal plate under there. There's one on the tower as well. It's got a number on it."],
	[ALEXANDER, "I know that number. It's the same sort of number that's on my chair at work. And my lamp. And my stapler."],
	["", "He turns his notebook round. There's a small drawing of a plate. Under it, very neatly, he's written \"Oh\"."],
	[ALEXANDER, "It's one of ours. The tower's an old Silph transmitter. Somebody put it up, went home, and left it on."],
	[TYPIST, "Shall I type THAT?"],
	[ALEXANDER, "I'm going to measure it once more. That'll be five. I'm not putting it off. I'm being careful."],
	[GRISELDA, "He's putting it off, love."],
	[ALEXANDER, "They sent me here to find out what it was. I don't think that they were hoping it'd be them."],
]
const LAB_THREE := [
	[GRISELDA, "Drink that. You look like a man who's got to tell somebody something."],
	["", "Alexander drinks his tea. His hair goes up a bit."],
	[ALEXANDER, "It's very... awake."],
]

const TRUTH_ONE := [
	[ALEXANDER, "Excuse me. Hello. Could everybody... thank you. I've finished. I've measured it five times."],
	[HEAD, "And? Is it metal? It's metal, isn't it?"],
	[AUGUSTIN, "Altitude!"],
	[ZENOBIA, "SAUSAGES!"],
	["", "Alexander looks at his notebook. He shuts it."],
]
const TRUTH_TWO := [
	[ALEXANDER, "It's us."],
	[ALEXANDER, "It's Silph. That's our transmitter. It's very old, and somebody left it on. It isn't a mystery. It's a big lamp that nobody switched off."],
	[ALEXANDER, "Nobody told me to say that. I'm fairly sure that somebody's going to ask me not to have said it. But it's what it is. I'm sorry about your milk."],
	["", "It's very quiet. The tower hums."],
]
const TRUTH_THREE := [
	[OCTAVIAN, "So... it wasn't coming out of the ground?"],
	[ALEXANDER, "No."],
	[OCTAVIAN, "What's in my bucket, then?"],
	[ALEXANDER, "I tested it. It's rain."],
	[ZENOBIA, "You had the sausages, though. You gave them a fair go."],
	[ALEXANDER, "I gave them NINE goes."],
	["", "Somebody starts to clap. It's Tansy. Then it's everybody."],
]
const TRUTH_FOUR := [
	[HEAD, "Eleven years. ELEVEN YEARS. And you come in here with a ruler."],
	[HEAD, "Well, it's very good work. It's careful, it's honest, and I hate it."],
	[ALEXANDER, "Would you like to read the report?"],
	[HEAD, "No, I would not. I'd like to have the last word."],
	[HEAD, "You. The one with the biscuit. I'll be in the circle. Beat a few more of them, and then we'll see who puts the full stop on it."],
	[ALEXANDER, "She called it good work. Did you hear that? I'm going to write it down.\nI'd like to remember it exactly."],
]

const KNOB_ONE := [
	[HEAD, "Alright. It's finished. The report says \"It was the transmitter\", and it says it four hundred times, because she'd got the paper in."],
	[ALEXANDER, "Silph rang. I told them. They went quiet, and then they said \"thank you for being thorough\". And then somebody asked who'd left it on."],
	[ALEXANDER, "I said that I'd look into it. They're giving me a lamp. I've already got a lamp. It's a NICER lamp."],
	[LEOFRIC, "So are we switching it off, then?"],
	["", "Everybody looks at the tower. There's a small knob on it. It's been there the whole time."],
]
const KNOB_TWO := [
	[TANSY, "I've just bought the curtains."],
	[OCTAVIAN, "My Mewtwo's only just got used to it."],
	[HEAD, "I'm the Head Researcher, and I say that we should research it. Not \"why\". We know why. I mean \"what happens if you leave it\"."],
	[HEAD, "I'd say that's about another eleven years."],
	[ALEXANDER, "That's not very scientific."],
	[HEAD, "No. But the grass is lovely."],
	[ALEXANDER, "...It IS nice grass. I'll put that in. Under \"other\"."],
]
const KNOB_THREE := [
	[HEAD, "That's for you. We made two, one for each side of the argument. You can only have one. It's a very small budget."],
]
const VILLAGE_DECKS := {"Breakthrough": ["EX Delta Species", "ex11"], "Steeplechase": ["EX Delta Species", "ex11"]}
const DECK_SURE := "%s? You're sure? I'm not allowed to say which one I'd have. It's that one. It might not be."
const KNOB_FOUR := [
	[ALEXANDER, "I'm going to stay for a few days. Somebody's got to measure the kettle."],
	[LEOFRIC, "The gate's open! It's the lake next. It's very quiet down there. You'll be told."],
]

const QUIET_ONE := [
	[MORTIMER, "[!] Shh!"],
	["", "You haven't said anything."],
	[MORTIMER, "Do you hear that?"],
	["", "You listen. There's nothing."],
	[MORTIMER, "EXACTLY! Isn't it wonderful? Not a sound! I came down here for a bit of peace and quiet, and I've been telling people about it ever since!"],
]
const QUIET_TWO := [
	[CRESSIDA, "Eight years. He used to be a drummer."],
	[MORTIMER, "It's so quiet that you can hear yourself think! I think, \"it's QUIET!\" And then I say so!"],
	[CRESSIDA, "The Lake Warden's asked him to whisper. He whispers louder than he talks."],
	[MORTIMER, "(IT'S ALL IN THE CHEST.)"],
]
const QUIET_THREE := [
	["", "Something flies off, a long way away."],
	[CRESSIDA, "That's the last of the ducks. Here, have this. It's a nice picture of the lake. You can look at it with your fingers in your ears."],
]
const QUIET_CARDS := ["ex13-87"]
const QUIET_NOTICE := "You received Holon Lake. It's very peaceful. It hasn't got anybody in it."

const LEVEL_ONE := [
	[ONDINE, "Stand there. No, there. You're making a ripple."],
	["", "She looks at the pole. She looks at it for a long time."],
	[ONDINE, "One metre forty."],
	["", "She writes it down. It's the same as the line above it. It's the same as all of them."],
	[ONDINE, "Eight thousand and thirty-one mornings. You're thinking \"why does she do it?\" Everybody does. They think it very loudly, some of them."],
]
const LEVEL_TWO := [
	[ONDINE, "[!] Wait."],
	[ONDINE, "One metre forty... and a BIT."],
	[ONDINE, "It's happening. It's HAPPENING! Twenty-two years! Where's my other pen? I've got a red pen! I've never used it!"],
	["", "A Psyduck climbs out from behind the pole, and walks off."],
	[ONDINE, "..."],
	[ONDINE, "One metre forty."],
]
const LEVEL_THREE := [
	[ONDINE, "The ferry's shut, by the way. I've got the oars. He never puts them back where they go. When you've beaten enough of this lot, come and ask me for them. Quietly."],
	[ONDINE, "And take him with you. He's in the way of the numbers."],
]
const LEVEL_CARDS := ["ex13-81", "ex13-43"]
const LEVEL_NOTICE := "You received Psyduck and Golduck. That's about a bit's worth."

const MINUTE_ONE := [
	[ANNELIESE, "Thank you all for coming. We've had some... feedback, about the quiet. There's a lot of people talking about it."],
	[ANNELIESE, "So we're going to try something. One minute. Nobody says anything. Not even about how nice it is."],
	["", "Everybody looks at Mortimer."],
	[MORTIMER, "What? I can do a minute! I can do a minute on my HEAD!"],
	[CLEMENTINA, "I'll do a cuckoo when it's finished."],
	[ANNELIESE, "Starting... now."],
]
const MINUTE_TEN := "Ten seconds. The water's flat. The stones don't do anything. It's lovely."
const MINUTE_THIRTY := "Thirty seconds. Mortimer's going red. He's holding on to a stone."
const MINUTE_FIFTY := "Fifty seconds. He's gone purple. He hasn't made a sound. You've never been so proud of anybody."
const MINUTE_TWO := [
	[CRESSIDA, "He's DOING it! Look at him! Eight YEARS! Oh, well DONE, Mortimer!"],
	[ANNELIESE, "Shh! It's only fifty-one!"],
	[CLEMENTINA, "CUCKOO! ...Is it not time? I got nervous."],
	[DUDLEY, "Zzz... wha... who's making all that NOISE?"],
	["", "Everybody's shouting at everybody. Mortimer puts his hand up."],
	[MORTIMER, "(...Do you mind? Some of us are trying to listen.)"],
]
const MINUTE_THREE := [
	["", "And then it really is quiet. It lasts for four seconds. It's the best four seconds anybody's ever had."],
	[MORTIMER, "It's QUIET, isn't it?"],
	[CRESSIDA, "It was, dear."],
	[ANNELIESE, "We'll try for five next week. Here. It fell off my mat. It's got a bell on it. I don't know what I was thinking."],
]
const MINUTE_CARDS := ["ex13-37"]
const MINUTE_NOTICE := "You received Chimecho. Please carry it carefully."

const OARS_ONE := [
	[ONDINE, "Wystan. Your oars."],
	[WYSTAN, "[!] My OARS! Both of them! Hello! Hello, you two! Have you been good?"],
	[ONDINE, "Forty days. You left one in the reeds and one in my kitchen. This time you put them BACK."],
	[WYSTAN, "I will. I promise. I'll put them back in the boat, where I always... which one's the boat?"],
]
const OARS_TWO := [
	["", "He puts the oars in the ferry, very gently. Then he starts the engine."],
	[ONDINE, "It's got an ENGINE?"],
	[WYSTAN, "It's always had an engine."],
	[ONDINE, "Then what do you want the oars for?"],
	[WYSTAN, "Company."],
]
const OARS_THREE := [
	["", "Ondine looks at Wystan. Then she looks at the pole. She looks at it again."],
	[ONDINE, "One metre forty-ONE."],
	[WYSTAN, "It'll be the oars. They're heavier than they look."],
	[ONDINE, "Nobody move. NOBODY MOVE. I'm getting the red pen."],
]
const OARS_FOUR := [
	[ONDINE, "It's the best day of my life, and it's only quarter past. Pick one. They're from the lost property. Nobody's lost them. I've been looking after them until somebody did."],
]
const LAKE_DECKS := {"FireMist": ["EX Holon Phantoms", "ex13"], "FloodRush": ["EX Holon Phantoms", "ex13"]}
const LAKE_SURE := "%s? I'll have to write it down. One out, and it's not coming back."
const OARS_FIVE := [
	[WYSTAN, "I'll take you across to the island whenever you like. In the daytime. I'm not being funny, but it's got a lot of island on it, and it's very hard to miss, and I've missed it."],
]


func run_village_arrival() -> void:
	var spot := marker("Arrive")
	take_over([HEAD, AUGUSTIN, ZENOBIA, OCTAVIAN])
	call_on(TANSY, spot + Vector2(60, 60))
	await go_to(TANSY)
	await talk(HELLO_ONE)
	var at := player.global_position
	add_person(AUGUSTIN, marker("Spot_2") + Vector2(-20, -20), "up")
	add_person(ZENOBIA, marker("Spot_2") + Vector2(20, 0), "up")
	add_person(OCTAVIAN, marker("Spot_2") + Vector2(-20, 20), "up")
	add_person(HEAD, marker("Spot_2") + Vector2(60, 20), "up")
	await _walk_over({AUGUSTIN: at + Vector2(-44, 32), ZENOBIA: at + Vector2(0, 52), OCTAVIAN: at + Vector2(-32, 66), HEAD: at + Vector2(38, 38)})
	_all_look([AUGUSTIN, ZENOBIA, OCTAVIAN, HEAD])
	player_face("down")
	await talk(HELLO_TWO)
	await look_at_point(marker("Tower_Front") + Vector2(0, -160))
	await line(HELLO_THREE[0])
	close_box()
	await look_back()
	await talk(HELLO_THREE.slice(1))
	await give_cards(HELLO_CARDS, HELLO_NOTICE)
	end("village_arrival")


## Several people at once, each to a place of their own.
func _walk_over(places: Dictionary) -> void:
	var walking := [places.size()]
	for who: String in places:
		_walk_one(who, places[who], walking)
	while walking[0] > 0:
		await get_tree().process_frame


func _walk_one(who: String, to: Vector2, walking: Array) -> void:
	await walk_person(who, to, HURRY)
	walking[0] -= 1


func _all_look(people: Array) -> void:
	for who: String in people:
		friend(who).face_position(player.global_position)


func run_village_report() -> void:
	var spot := marker("Tower_Front")
	take_over([AUGUSTIN, ZENOBIA, OCTAVIAN])
	add_person(OCTAVIAN, spot + Vector2(44, 0), "left")
	add_person(ZENOBIA, spot + Vector2(76, -8), "left")
	add_person(AUGUSTIN, spot + Vector2(-44, 0), "right")
	await come_to(spot, spot + Vector2(44, 0))
	await talk(PAGE_ONE)
	var ate: bool = await ask(speaker(ZENOBIA), PAGE_ATE)
	await talk(PAGE_YES if ate else PAGE_NO)
	await talk(PAGE_TWO)
	await give_cards(PAGE_CARDS, PAGE_NOTICE)
	end("village_report")


func run_village_alexander() -> void:
	var spot := marker("Meet")
	take_over([HEAD, OCTAVIAN])
	add_friend(ALEXANDER, spot + Vector2(-170, -4), "right")
	await come_to(spot, spot + Vector2(-170, -4))
	await come_here(ALEXANDER)
	await talk(SILPH_ONE)
	add_person(HEAD, spot + Vector2(220, 0), "left")
	add_person(OCTAVIAN, spot + Vector2(250, 16), "left")
	player_face("right")
	await _walk_over({OCTAVIAN: player.global_position + Vector2(72, 14), HEAD: player.global_position + Vector2(40, 0)})
	_all_look([HEAD, OCTAVIAN])
	await talk(SILPH_TWO)
	send_away(OCTAVIAN, spot + Vector2(260, 0), STROLL)
	await send_away(HEAD, spot + Vector2(240, 0), STROLL)
	player_face_position(friend(ALEXANDER).global_position)
	await talk(SILPH_THREE)
	end("village_alexander")


func run_village_measure() -> void:
	var spot := marker("Meet")
	add_friend(ALEXANDER, spot + Vector2(-36, -14), "down")
	call_on(TYPIST, spot + Vector2(80, 10), "left")
	take_over([GRISELDA])
	add_person(GRISELDA, spot + Vector2(38, -12), "left")
	await come_to(spot, spot + Vector2(-36, -14))
	friend(ALEXANDER).face_position(player.global_position)
	await go_near(TYPIST, spot + Vector2(66, 14))
	await talk(LAB_ONE)
	await talk(LAB_TWO)
	await walk_person(GRISELDA, friend(ALEXANDER).global_position + Vector2(-30, 4), STROLL)
	friend(GRISELDA).face("right")
	friend(ALEXANDER).face("left")
	await talk(LAB_THREE)
	end("village_measure")


## Somebody else joins in and looks at the player.
func go_near(who: String, to: Vector2) -> void:
	await walk_person(who, to, HURRY)
	friend(who).face_position(player.global_position)


func run_village_truth() -> void:
	var spot := marker("Tower_Front") + Vector2(0, -34)
	take_over([HEAD, AUGUSTIN, ZENOBIA, OCTAVIAN, TANSY])
	var stands := {HEAD: Vector2(64, 4), AUGUSTIN: Vector2(-64, 6), ZENOBIA: Vector2(98, 10), OCTAVIAN: Vector2(-98, 10), TANSY: Vector2(-130, 2)}
	for who: String in stands:
		add_person(who, spot + stands[who], "right" if stands[who].x < 0 else "left")
	add_friend(ALEXANDER, spot + Vector2(0, -8), "down")
	await come_to(spot + Vector2(-26, 28), spot)
	await talk(TRUTH_ONE)
	await wait(1.0)
	await talk(TRUTH_TWO)
	await wait(1.2)
	await talk(TRUTH_THREE)
	await applause()
	await talk(TRUTH_FOUR.slice(0, -1))
	await send_away(HEAD, spot + Vector2(220, 40), HURRY)
	friend(ALEXANDER).face_position(player.global_position)
	player_face_position(friend(ALEXANDER).global_position)
	await talk(TRUTH_FOUR.slice(-1))
	end("village_truth")


func run_village_after() -> void:
	var spot := marker("Circle")
	take_over([HEAD, OCTAVIAN, TANSY, LEOFRIC])
	add_person(HEAD, spot + Vector2(0, -30), "down")
	add_friend(ALEXANDER, spot + Vector2(-38, -14), "right")
	add_person(LEOFRIC, spot + Vector2(40, -10), "left")
	add_person(TANSY, spot + Vector2(66, 8), "left")
	add_person(OCTAVIAN, spot + Vector2(-66, -24), "right")
	await come_to(spot + Vector2(0, 10), spot + Vector2(0, -30))
	await talk(KNOB_ONE.slice(0, -1))
	await look_at_point(marker("Tower_Front") + Vector2(0, -60))
	await line(KNOB_ONE[-1])
	close_box()
	await wait(0.6)
	await look_back()
	await talk(KNOB_TWO)
	await talk(KNOB_THREE)
	await _choose_deck(VILLAGE_DECKS, HEAD, DECK_SURE)
	await talk(KNOB_FOUR)
	end("village_after")


func _choose_deck(decks: Dictionary, who: String, sure: String) -> void:
	var deck := await pick_deck(decks, who, sure)
	await give_deck(decks[deck][0], deck)


func run_lake_quiet() -> void:
	var spot := marker("Village_Road")
	take_over([MORTIMER, CRESSIDA])
	add_person(MORTIMER, spot + Vector2(150, 16), "left")
	add_person(CRESSIDA, spot + Vector2(186, 22), "left")
	await come_to(spot, spot + Vector2(150, 16))
	await walk_person(MORTIMER, player.global_position + Vector2(34, 0), HURRY)
	await talk(QUIET_ONE)
	await walk_person(CRESSIDA, player.global_position + Vector2(68, 10), STROLL)
	friend(CRESSIDA).face("left")
	await talk(QUIET_TWO)
	await wait(0.8)
	await talk(QUIET_THREE)
	await give_cards(QUIET_CARDS, QUIET_NOTICE)
	end("lake_quiet")


func run_lake_level() -> void:
	var spot := marker("Water_Post")
	take_over([ONDINE])
	add_person(ONDINE, marker("Pole"), "up")
	await come_to(spot, marker("Pole"))
	await talk(LEVEL_ONE)
	friend(ONDINE).face("up")
	await wait(0.8)
	await talk(LEVEL_TWO)
	friend(ONDINE).face_position(player.global_position)
	await talk(LEVEL_THREE)
	await give_cards(LEVEL_CARDS, LEVEL_NOTICE)
	end("lake_level")


func run_lake_minute() -> void:
	var spot := marker("Isle")
	take_over([MORTIMER, CRESSIDA, ANNELIESE, CLEMENTINA, DUDLEY])
	var stands := {ANNELIESE: Vector2(40, -4), MORTIMER: Vector2(-40, -4), CRESSIDA: Vector2(-72, -10), CLEMENTINA: Vector2(74, -12), DUDLEY: Vector2(-104, -22)}
	for who: String in stands:
		add_person(who, spot + stands[who], "right" if stands[who].x < 0 else "left")
	await come_to(spot + Vector2(0, 8), spot + stands[ANNELIESE])
	await talk(MINUTE_ONE)
	player_face_position(friend(MORTIMER).global_position)
	for words: String in [MINUTE_TEN, MINUTE_THIRTY, MINUTE_FIFTY]:
		await wait(1.2)
		await talk([["", words]])
	await wait(0.8)
	await talk(MINUTE_TWO)
	await wait(1.6)
	await talk(MINUTE_THREE)
	await give_cards(MINUTE_CARDS, MINUTE_NOTICE)
	end("lake_minute")


func run_lake_oars() -> void:
	var spot := marker("Ferry_Shore")
	take_over([ONDINE])
	call_on(WYSTAN, marker("Ferry"))
	add_person(ONDINE, spot + Vector2(-36, 0), "up")
	await come_to(spot, marker("Ferry"))
	await walk_person(WYSTAN, spot + Vector2(0, -44), HURRY)
	friend(WYSTAN).face("down")
	player_face("up")
	await talk(OARS_ONE)
	await walk_person(WYSTAN, marker("Ferry"), STROLL)
	friend(WYSTAN).face("right")
	await wait(0.5)
	friend(WYSTAN).face("down")
	await talk(OARS_TWO)
	await look_at_point(marker("Pole") + Vector2(-34, -40))
	await talk(OARS_THREE)
	await look_back()
	friend(ONDINE).face_position(player.global_position)
	player_face_position(friend(ONDINE).global_position)
	await talk(OARS_FOUR)
	await _choose_deck(LAKE_DECKS, ONDINE, LAKE_SURE)
	player_face_position(friend(WYSTAN).global_position)
	await talk(OARS_FIVE)
	end("lake_oars")
