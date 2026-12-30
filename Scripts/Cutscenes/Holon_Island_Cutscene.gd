class_name HolonIslandCutscene
extends ExCutscene
## The crystal island and its cave: the last tournament, which has no prize at all, and everybody who isn't taking it seriously.

const GROUP := "HOLON — THE CRYSTAL ISLAND"
const ISLAND := "Holon_Crystal_Island"
const CAVE := "Holon_Crystal_Cave"
const DAYTIME := ["Morning", "Afternoon", "Evening"]
const SCENES := {
	"island_arrive": {"title": "Arrival — nobody's competing", "map": ISLAND, "mark": "Meet", "region": Travel.HOLON, "flag": "ex_boss_lake"},
	"island_daytrip": {"title": "The beach — Ellie and Olly's day trip", "map": ISLAND, "mark": "Towels", "region": Travel.HOLON, "times": DAYTIME, "after": "island_arrive", "area_wins": 3},
	"island_tune": {"title": "The crystals — one more person to ask", "map": ISLAND, "mark": "Spoon", "region": Travel.HOLON, "times": DAYTIME, "after": "island_daytrip", "area_wins": 6},
	"island_alexander": {"title": "The lookout — what Alexander does next", "map": ISLAND, "mark": "Alexander", "region": Travel.HOLON, "after": "island_daytrip", "area_wins": 10},
	"island_knot": {"title": "The knot — bring a chair", "map": ISLAND, "mark": "Knot", "region": Travel.HOLON, "flag": "ex_boss_island", "chain": true},
	"cave_in": {"title": "The cave — the man with the torch", "map": CAVE, "mark": "Way_In", "region": Travel.HOLON, "after": "island_knot", "chain": true},
	"cave_picnic": {"title": "The sunny spot — twelve minutes", "map": CAVE, "mark": "Sunny", "region": Travel.HOLON, "after": "cave_in", "area_wins": 7},
	"cave_end": {"title": "The end — the next invitation, and the credits", "map": CAVE, "mark": "Champion_Mark", "region": Travel.HOLON, "flag": "holon_champion", "chain": true},
}

const GERVASE := "Scorekeeper Gervase"
const BONIFACE := "Bather Boniface"
const EFFIE := "Spoon Player Effie"
const THESSALY := "Dragon Keeper Thessaly"
const GODWIN := "Torchbearer Godwin"
const JOAN := "Sunbather Joan"
const BERENICE := "Runner-Up Berenice"
const CHAMPION := "Crystal Champion"
const ELLIE := "Ellie"
const OLLY := "Olly"
const ALEXANDER := "Alexander"
const STROLL := 90.0
const HURRY := 160.0
const CHAPTER := 4

const ARRIVE := [
	[GERVASE, "[!] A new one! Name? Don't tell me. [NAME]. I've had a card made. I've had two made, in case the first one was nervous."],
	[GERVASE, "Welcome to the last tournament of the year. It's very informal. There's no prize money, there's no trophy, and nobody minds who wins."],
]
const ARRIVE_BONIFACE := [
	[BONIFACE, "I don't mind who wins. I've only come for the hot water."],
	[GERVASE, "You asked me for the scores at four o'clock this morning, Boniface."],
	[BONIFACE, "I was up."],
	[GERVASE, "You were up a LADDER. You were looking through my window."],
	[BONIFACE, "I'm seventh. Not that anybody's asking."],
]
const ARRIVE_AFTER := [
	[GERVASE, "Everybody you've ever queued behind is here. They come when the tower's off. They say that it's for a rest."],
	[GERVASE, "Play whoever you like. The second half's in the cave, but there's a rope across it, and there's a knot in the rope. That's Thessaly's. Don't say anything about the knot. You'll be there for an hour."],
	[GERVASE, "Here. Everybody gets these. They aren't a prize. I want to be really clear about that."],
]
const ARRIVE_CARDS := ["ex15-74", "ex15-76", "ex15-76"]
const ARRIVE_NOTICE := "You received Holon Legacy and 2 Island Hermit. They aren't a prize."

const TRIP := [
	[ELLIE, "[!] [NAME]! It's YOU! We're on a DAY TRIP! There was a leaflet! It said \"sand\"!"],
	[OLLY, "Alright, mate? It's three trains, a plane and a ferry. We've got 40 minutes. Then it's a ferry, a plane and three trains."],
	[ELLIE, "It's SO worth it! Look! It's PINK! I've put some in my shoes, to take home!"],
	[OLLY, "You can't not have sand in your shoes, Ellie. That's not taking it home. That's just walking."],
	[ELLIE, "Is it true that there's a tournament? With no prize? So it's only for FUN?"],
	["", "A man on a sunlounger lowers his newspaper. A woman stops digging. It's gone very quiet."],
	[OLLY, "...I don't think that it's for fun, Ellie."],
	[ELLIE, "Well, I'd like a go! I've brought a deck. I wasn't going to say. I've brought four."],
	[OLLY, "I haven't. I've brought ham."],
]
const TRIP_GIFT := [
	[ELLIE, "We bought you something on the ferry! They had two. I couldn't choose, so I've held them both the whole way, and now my arms are stuck."],
	[OLLY, "They're both good. One of them's a bit bendy. That's from the ham."],
]
const DRAGON_FOLDER := "EX Dragon Frontiers"
const DRAGON_DECKS := {"Power Wave": [DRAGON_FOLDER, "ex15"], "Shadow Blaze": [DRAGON_FOLDER, "ex15"]}
const TRIP_SURE := "The %s one? Are you sure? I like that one! I like the other one as well! Don't tell it!"
const TRIP_AFTER := [
	[ELLIE, "I'll keep the other one safe for you! I'm going to go and sign up!"],
	[OLLY, "She'll miss the ferry. We'll be here until Tuesday."],
	[OLLY, "...I did bring a deck. It's under the ham."],
]

const TUNE := [
	[EFFIE, "[!] You! You're the last one! I've asked every single person on this island. IS IT YOUR BIRTHDAY?"],
]
const TUNE_ASK := "Is it? Is it today? You can say yes. I've been practising for three weeks."
const TUNE_YES := [
	[EFFIE, "I KNEW it! I knew that it'd be the last one! Stand there! Don't move! This is the best day of my LIFE, and it's YOURS!"],
]
const TUNE_NO := [
	[EFFIE, "Oh."],
	[EFFIE, "Well, when was the last one? Within a year? That's near enough. You were probably busy. Stand there."],
]
const TUNE_PLAY := [
	["", "\"Mmm-mmm MMM mmm mee MMM...\""],
	["", "The third one's a bit flat. Nobody says anything. A crab stops to listen."],
	["", "All along the beach, very quietly, everybody who isn't competing joins in."],
]
const TUNE_AFTER := [
	[EFFIE, "...They KNEW it! They all knew the words! Even the insurance man!"],
	[EFFIE, "Here's your present. I didn't wrap it. I did wrap it, but then I wanted to see it again."],
]
const TUNE_CARDS := ["ex15-32", "ex15-60", "ex15-60"]
const TUNE_NOTICE := "You received Kirlia and 2 Ralts! Happy birthday, or near enough."

const BENCH := [
	[ALEXANDER, "Oh, hello. Do you want to sit down? You can see the whole island. I've counted the palms. I wasn't asked to. I just did it."],
	[ALEXANDER, "Silph rang again. About the tower. They've read my report. All 40 pages. They've read the one about the kettle as well."],
	[ALEXANDER, "They'd like me to be a manager. I'd have a big desk, on the ninth floor. I'd have a door with my name on it. They spelled it right."],
	[ALEXANDER, "I've made a list. On the left, it's the reasons to say yes. There are 19 of them. There's a pension."],
	[ALEXANDER, "On the right, there's just the one. It says \"I liked the measuring\"."],
]
const BENCH_ASK := "It's 19 to 1. That's not even close. But I keep on looking at the one. Is that silly?"
const BENCH_YES := [
	[ALEXANDER, "It is a bit, isn't it? I thought so as well. I wrote it down. \"Silly.\" And then I underlined it, and I felt much better."],
]
const BENCH_NO := [
	[ALEXANDER, "No. No, I don't think that it is, either. I thought that I'd get somebody else to check. That's two of us. That's a result."],
]
const BENCH_AFTER := [
	[ALEXANDER, "Somebody left that tower on for 30 years, because everybody thought that it was somebody else's job. There'll be others. There'll be a lamp in a cupboard somewhere. There'll be a FAN."],
	[ALEXANDER, "So I rang them back. I said no to the desk. I said that I'd like to go round and look for things that have been left on, and turn them off, and write down what they were."],
	[ALEXANDER, "They said that there isn't a job like that. I said no, I know. I'd noticed."],
	[ALEXANDER, "...And they said \"when can you start?\""],
	["", "He's smiling at a palm tree. He doesn't seem to know that he's doing it."],
	[ALEXANDER, "I start on Monday. I'm getting a bag, and a badge. I asked if I could keep the lamp. Here, I'd like you to have this. It's from the first machine. It's a bit warm. It's been on."],
]
const BENCH_CARDS := ["ex15-1", "ex15-30", "ex15-54"]
const BENCH_NOTICE := "You received Ampharos, Flaaffy and Mareep! They're nice and warm."

const KNOT := [
	[THESSALY, "Right! The knot. Stand back. This is a delicate job. I'll need complete silence, a cushion, and about four hours."],
	["", "Thessaly picks at the knot. The knot doesn't mind."],
	[THESSALY, "It's a double dragon with a half twist. Over, under, round the back... No. That's my sleeve. I've tied my sleeve in."],
]
const KNOT_GERVASE := [
	[GERVASE, "Are you undoing the rope, Thessaly?"],
	[THESSALY, "SILENCE, please!"],
	[GERVASE, "It's only looped over the post at that end."],
	[THESSALY, "..."],
	["", "Gervase lifts the rope off the post. It's very light."],
	[THESSALY, "...I've been climbing over that for two years."],
]
const KNOT_AFTER := [
	[THESSALY, "Well! It's open. In you go. I'll keep the knot. I'm going to have it stuffed."],
	[THESSALY, "These were in the dragon bowl. They ought to go to somebody who's got a dragon. Or somebody who's near one. Go on. And wipe your feet, it's a nice cave."],
]
const KNOT_CARDS := ["ex15-46", "ex15-28", "ex15-91"]
const KNOT_NOTICE := "You received Dratini, Dragonair and Dragonite ex! The bowl's empty again."

const TORCH := [
	[GODWIN, "Welcome to the crystal cave! Stay close to the torch! It's dark, it's dangerous, and you can't see your hand in front of... "],
	["", "You can see your hand. You can see everybody's hands. It's extremely well lit."],
	[GODWIN, "They used to be dimmer. I'm sure that they used to be dimmer."],
	[GODWIN, "There are five rooms, all round the lake. Green's damp, blue's got a duck in it, pink answers back, amber's got the kettle. The violet one at the back's the Champion's."],
	[GODWIN, "The Champion's got the best deck that anybody's ever seen. They've been runner-up nine times. They're ever so nice about it. People have been known to lose on purpose, just to be told \"well played\"."],
	[GODWIN, "Take these. Everybody gets lost once. It isn't a big cave. They just stop to look."],
]
const TORCH_CARDS := ["ex14-79", "ex14-75", "ex14-72"]
const TORCH_NOTICE := "You received Holon Circle, Crystal Beach and Castaway!"

const PICNIC := [
	[ELLIE, "[NAME]! Come and sit down! It's the sunny bit! We've got eleven minutes left of it!"],
	[ALEXANDER, "Ten and a half."],
	[OLLY, "We missed the ferry. We missed the next one as well. That one was on purpose."],
	[ELLIE, "I'm in the tournament! I beat a man with a towel! I said \"good game\", and he said \"you don't mean that\", and I DID mean it! I made him a bracelet!"],
	[OLLY, "I came joint 31st."],
	[ALEXANDER, "There are 31 people."],
	[OLLY, "Joint, though."],
	[ELLIE, "Look at everybody, though. They've won everything, all of them. There's nothing left to win. And they've all come here, and they're all sat in a cave with a kettle."],
	[OLLY, "That's just what you do when you like something."],
	["", "Everybody looks at Olly."],
	[OLLY, "What? I meant the ham."],
]
const PICNIC_GIFT := [
	[ELLIE, "Oh! And there was a man selling these by the lake! There are three. We thought one each, but we want YOU to go first."],
]
const CRYSTAL_FOLDER := "EX Crystal Guardians"
const CRYSTAL_DECKS := {"Earth Shower": [CRYSTAL_FOLDER, "ex14"], "Green Cyclone": [CRYSTAL_FOLDER, "ex14"], "Storm Surge": [CRYSTAL_FOLDER, "ex14"]}
const PICNIC_SURE := "%s? That's the one that I'd have picked! Is it? No, it isn't. It's a good one, though! Is that the one?"
const PICNIC_AFTER := [
	[ALEXANDER, "I'll have the one that nobody wants. I like those."],
	["", "The sun goes behind something. Everybody looks up, and then everybody looks at the ham."],
	[JOAN, "That's it for today. Same time tomorrow? You're in my spot, by the way. I didn't like to say."],
]

const END := [
	[CHAMPION, "Everybody! Everybody, come in! Come and look! I LOST!"],
]
const END_TALK := [
	[CHAMPION, "Ten times! Runner-up TEN times! I can finally have a round number on the cushion!"],
	[BERENICE, "How do you DO that? You're not even pretending!"],
	[CHAMPION, "Somebody's just played the best match that I've ever seen, and I had the best seat. Why would I be cross? I'm going to tell people about this for years."],
	[OLLY, "So what have they won?"],
	[GERVASE, "Nothing."],
	[ELLIE, "Not even a sticker?"],
	[GERVASE, "There's no prize. I've been very clear about it. I had it underlined."],
	["", "Nobody moves. And then somebody at the back starts to clap, and it goes round and round the cave, and it doesn't stop for ages. Some of it's the echo."],
	[ELLIE, "I'm not crying. It's a very shiny cave."],
	[ALEXANDER, "I've got it at 41 seconds. That's the longest one that I've ever measured."],
]
const PEN := [
	[CHAMPION, "There IS one thing. It isn't a prize. It's more of a chore. Whoever wins has to write the next invitation."],
	[GERVASE, "You'll have had one yourself. Some of us have still got ours. Mine's in a frame. It's a small frame."],
	["", "The Champion gives you a pen, and a blank card. Everybody gathers round and pretends that they aren't looking."],
]
const PEN_WHERE := "Where shall we have it? Somewhere warm? I've got a new towel."
const PEN_WARM := "\"Somewhere warm.\" Perfect. Bring a hat. Put that they should bring a hat."
const PEN_COLD := "Somewhere cold, then! Lovely. I've got a scarf that nobody's ever seen."
const PEN_PRIZE := "And shall we have a prize, this time?"
const PEN_YES := [
	[GERVASE, "[!] A PRIZE? Do you want them to go completely MAD?"],
	[CHAMPION, "Perhaps just a biscuit."],
	[GERVASE, "...A plain one."],
]
const PEN_NO := [
	[GERVASE, "No prize. Good. I don't think that they could take it."],
	[OLLY, "I'd have done it for a biscuit."],
]
const PEN_DONE := [
	["", "You write it all down. It takes three goes. Olly gets jam on the first one."],
	["", "\"You're invited. It's only a bit of fun. Please come anyway.\""],
	[CHAMPION, "Oh, that's good. That's very good. I'd come to that."],
	[ELLIE, "Who gets it? Who's it FOR?"],
	["", "You leave that bit empty. Somebody, somewhere, is about to have a very good day."],
	[CHAMPION, "Well played, [NAME]. Now, who'd like a cup of tea?"],
]

## They come up the passage in two lanes, those with the furthest to go first.
const LANE := 22.0
const FILE_GAP := 36.0
const PASSAGE_END := 34.0
## Where everybody stands round the champion's circle at the end, as steps from the player.
const RING := {BERENICE: Vector2(-62, -26), GERVASE: Vector2(66, -12), OLLY: Vector2(-68, 22), ALEXANDER: Vector2(40, 12), ELLIE: Vector2(-36, 14)}


func run_island_arrive() -> void:
	var spot := marker("Meet")
	take_over([GERVASE, BONIFACE])
	add_person(GERVASE, spot + Vector2(80, -170), "down")
	await come_to(spot, spot + Vector2(0, -40))
	await walk_person(GERVASE, spot + Vector2(0, -34), HURRY)
	friend(GERVASE).face("down")
	await talk(ARRIVE)
	add_person(BONIFACE, spot + Vector2(150, -30), "left")
	await walk_person(BONIFACE, spot + Vector2(36, -20), STROLL)
	friend(BONIFACE).face("left")
	friend(GERVASE).face("right")
	await talk(ARRIVE_BONIFACE)
	await send_away(BONIFACE, spot + Vector2(170, -30), STROLL)
	friend(GERVASE).face("down")
	player_face("up")
	await talk(ARRIVE_AFTER)
	await give_cards(ARRIVE_CARDS, ARRIVE_NOTICE)
	end("island_arrive")


func run_island_daytrip() -> void:
	var spot := marker("Towels")
	outfits = {ELLIE: "1Ellie_Shorts"}
	add_friend(ELLIE, spot + Vector2(-16, -14), "down")
	add_friend(OLLY, spot + Vector2(20, -14), "down")
	await come_to(spot + Vector2(0, 20), spot + Vector2(0, -20))
	await talk(TRIP.slice(0, 7))
	friend(ELLIE).face_position(friend(OLLY).global_position)
	friend(OLLY).face_position(friend(ELLIE).global_position)
	await talk(TRIP.slice(7))
	friend(ELLIE).face("down")
	friend(OLLY).face("down")
	await talk(TRIP_GIFT)
	var deck := await pick_deck(DRAGON_DECKS, ELLIE, TRIP_SURE)
	await give_deck(DRAGON_FOLDER, deck)
	await line(TRIP_AFTER[0])
	close_box()
	await send_away(ELLIE, spot + Vector2(-220, -6), HURRY)
	await talk(TRIP_AFTER.slice(1))
	end("island_daytrip")


func run_island_tune() -> void:
	var spot := marker("Spoon")
	take_over([EFFIE])
	add_person(EFFIE, spot + Vector2(-40, 2), "right")
	await come_to(spot, spot + Vector2(-40, 0))
	await talk(TUNE)
	await talk(TUNE_YES if await ask(speaker(EFFIE), TUNE_ASK) else TUNE_NO)
	await walk_person(EFFIE, spot + Vector2(-24, -8), STROLL)
	friend(EFFIE).face("up")
	player_face("up")
	await talk(TUNE_PLAY)
	friend(EFFIE).face_position(player.global_position)
	player_face_position(friend(EFFIE).global_position)
	await talk(TUNE_AFTER)
	await give_cards(TUNE_CARDS, TUNE_NOTICE)
	end("island_tune")


func run_island_alexander() -> void:
	var spot := marker("Alexander")
	add_friend(ALEXANDER, spot + Vector2(34, -4), "right")
	await come_to(spot, spot + Vector2(34, 0))
	friend(ALEXANDER).face("left")
	await talk(BENCH)
	await talk(BENCH_YES if await ask(speaker(ALEXANDER), BENCH_ASK) else BENCH_NO)
	friend(ALEXANDER).face("down")
	player_face("down")
	await talk(BENCH_AFTER.slice(0, 5))
	friend(ALEXANDER).face_position(player.global_position)
	player_face_position(friend(ALEXANDER).global_position)
	await talk(BENCH_AFTER.slice(5))
	await give_cards(BENCH_CARDS, BENCH_NOTICE)
	end("island_alexander")


func run_island_knot() -> void:
	var rope := marker("Rope")
	take_over([THESSALY, GERVASE])
	add_person(THESSALY, rope + Vector2(26, 34), "left")
	await come_to(rope + Vector2(-8, 64), rope)
	friend(THESSALY).face_position(player.global_position)
	await line(KNOT[0])
	close_box()
	await walk_person(THESSALY, rope + Vector2(0, 26), STROLL)
	friend(THESSALY).face("up")
	await talk(KNOT.slice(1))
	add_person(GERVASE, rope + Vector2(0, 210), "up")
	await walk_person(GERVASE, rope + Vector2(-38, 34), STROLL)
	friend(GERVASE).face("right")
	await talk(KNOT_GERVASE.slice(0, 4))
	friend(GERVASE).face("up")
	await wait(0.4)
	map.call("drop_rope")
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await talk(KNOT_GERVASE.slice(4))
	friend(THESSALY).face("down")
	player_face("up")
	await talk(KNOT_AFTER)
	await give_cards(KNOT_CARDS, KNOT_NOTICE)
	end("island_knot")


func run_cave_in() -> void:
	var spot := marker("Way_In")
	take_over([GODWIN])
	add_person(GODWIN, spot + Vector2(86, -40), "left")
	await come_to(spot, spot + Vector2(0, -40))
	await walk_person(GODWIN, spot + Vector2(0, -34), HURRY)
	friend(GODWIN).face("down")
	await talk(TORCH)
	await give_cards(TORCH_CARDS, TORCH_NOTICE)
	end("cave_in")


func run_cave_picnic() -> void:
	var spot := marker("Sunny")
	take_over([JOAN])
	outfits = {ELLIE: "1Ellie_Shorts"}
	add_friend(ELLIE, spot + Vector2(-32, -18), "right")
	add_friend(OLLY, spot + Vector2(0, -30), "down")
	add_friend(ALEXANDER, spot + Vector2(34, -14), "left")
	await come_to(spot + Vector2(0, 10), spot + Vector2(0, -20))
	all_face(player.global_position)
	await talk(PICNIC)
	await talk(PICNIC_GIFT)
	var deck := await pick_deck(CRYSTAL_DECKS, ELLIE, PICNIC_SURE)
	await give_deck(CRYSTAL_FOLDER, deck)
	await talk(PICNIC_AFTER.slice(0, 2))
	add_person(JOAN, spot + Vector2(-110, 8), "right")
	await walk_person(JOAN, spot + Vector2(-34, 12), STROLL)
	all_face(friend(JOAN).global_position)
	friend(JOAN).face("right")
	await talk(PICNIC_AFTER.slice(2))
	end("cave_picnic")


func run_cave_end() -> void:
	var spot := marker("Champion_Mark")
	take_over([CHAMPION, GERVASE, BERENICE])
	outfits = {ELLIE: "1Ellie_Shorts"}
	add_person(CHAMPION, spot + Vector2(0, -36), "down")
	await come_to(spot, spot + Vector2(0, -36))
	await talk(END)
	await _gather_round(spot)
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_VICTORY)
	await talk(END_TALK)
	await talk(PEN)
	await talk([[CHAMPION, PEN_WARM if await ask(speaker(CHAMPION), PEN_WHERE) else PEN_COLD]])
	await talk(PEN_YES if await ask(speaker(CHAMPION), PEN_PRIZE) else PEN_NO)
	await talk(PEN_DONE)
	SoundManagerScript.fade_out_bgm(FADE_TIME)
	await fade_out()
	ExDays.done("cave_end")
	GameState.save_progress()
	await ChapterCredits.play(map, CHAPTER)
	finish(true)
	GameState.entering_from = CAVE
	SceneCache.change_scene(Travel.MAPS % ISLAND)


## They all come running up the passage from the lake, each to their own place.
func _gather_round(spot: Vector2) -> void:
	var from := marker("Champion_Mark") + Vector2(0, 170)
	var places := RING.keys()
	for i: int in places.size():
		var who: String = places[i]
		var start := from + Vector2(signf(RING[who].x) * LANE, floorf(i / 2.0) * FILE_GAP)
		var actor := add_friend(who, start, "up") if who in ORDER else add_person(who, start, "up")
		actor.walk_path([Vector2(start.x, spot.y + PASSAGE_END), spot + RING[who]], HURRY)
	while RING.keys().any(func(who: String) -> bool: return friend(who).is_walking()):
		await player.get_tree().physics_frame
	for who: String in RING:
		friend(who).face_position(spot)
