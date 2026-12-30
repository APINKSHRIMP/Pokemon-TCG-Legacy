class_name ExDesertCutscene
extends ExCutscene
## The desert's digging club: a tea urn that they're very proud of, a biscuit tin that won't stay put, and three tombs with
## somebody's shopping in.

const GROUP := "EX LEAGUE — THE DESERT"
const SCENES := {
	"desert_urn": {"title": "The digging club — the greatest find of all time", "map": "EX_Desert", "mark": "Camp", "times": ["Morning", "Afternoon", "Evening"], "after": "hotel"},
	"desert_wind": {"title": "The wind's day off", "map": "EX_Desert", "mark": "Wind_2", "times": ["Morning", "Afternoon", "Evening"], "after": "desert_tin_1", "wins": 3},
	"desert_tin_1": {"title": "The biscuit tin — it was here a minute ago", "map": "EX_Desert", "mark": "Camp", "times": ["Morning", "Afternoon", "Evening"], "after": "desert_urn", "wins": 3},
	"desert_weather": {"title": "Sun and rain — one of each, please", "map": "EX_Desert", "mark": "Weather", "times": ["Morning", "Afternoon"], "after": "desert_urn", "area_wins": 6},
	"desert_tin_2": {"title": "The biscuit tin — footprints", "map": "EX_Desert", "mark": "Rock_Front", "times": ["Evening", "Night"], "after": "desert_wind", "wins": 3},
	"desert_keys": {"title": "The three keys", "map": "EX_Desert", "mark": "Steel_Front", "times": ["Morning", "Afternoon", "Evening"], "after": "desert_tin_1", "flag": "ex_minis"},
	"desert_tin_3": {"title": "The biscuit tin — the chocolate ones", "map": "EX_Desert", "mark": "Camp", "times": ["Morning", "Afternoon", "Evening"], "after": "desert_keys", "wins": 5},
	"desert_answer": {"title": "Are the Regis real?", "map": "EX_Desert", "mark": "Urn", "times": ["Morning", "Afternoon", "Evening"], "after": "desert_tin_3", "flag": "ex_boss_desert"},
}

const CASSANDRA := "Dig Leader Cassandra"
const HEPZIBAH := "Tea Maker Hepzibah"
const DUNSTAN := "Club Treasurer Darius"
const PHILBERTA := "Finds Labeller Philberta"
const OSGOOD := "Wind Machine Assistant Osgood"
const BETTINA := "Wind Machine Operator Bettina"
const ROSABEL := "Sun Minder Rosabel"
const CECIL := "Rain Minder Cecil"
const MAURICE := "Shade Renter Maurice"
const OBADIAH := "Tomb Keeper Obadiah"
const ISIDORA := "Tomb Keeper Isidora"
const FERDINAND := "Tomb Keeper Ferdinand"
const KEEPERS := [FERDINAND, ISIDORA, OBADIAH]

const FAST := 120.0
const GUST_TIME := 0.12
const GUST_SWAYS := 14
const GUST_REACH := 7.0

const URN_HELLO := [
	[CASSANDRA, "[!] A visitor! Quick, everybody, look as if you're digging!"],
	[PHILBERTA, "I'm labelling."],
	[CASSANDRA, "Look as if you're labelling! Hello! Welcome to the dig. We've made the greatest find in the history of the desert. Come and see. Don't touch it. You can touch it a bit."],
]
const URN_SHOW := [
	["", "It's a tea urn. It's been polished so much that you can see the whole desert in it."],
	[HEPZIBAH, "Two thousand years old, and the tap still works. It doesn't drip. Mine at home drips."],
	[PHILBERTA, "There was tea in it. It was still warm."],
	[DUNSTAN, "We'd left it in the sun."],
	[CASSANDRA, "Think of it. Two thousand years ago, somebody stood right here and said, \"Is there one left in the pot?\" I cried. Hepzibah cried. We had to have a sit down, and a tea."],
	[CASSANDRA, "Oh, and there's three giant tombs that won't open. They're over there, over there, and over there. They were in the way of the urn."],
	[PHILBERTA, "People say there's a Regi asleep in every one. A rock one, an ice one and a steel one."],
	[CASSANDRA, "Do they drink tea?"],
	[PHILBERTA, "It doesn't say."],
	[CASSANDRA, "Then first things first. Here, have this. It was wrapped round the handle."],
]
const URN_CARD := "ex5-87"
const URN_NOTICE := "You received an Ancient Tomb! It's got a brown ring on it, from a cup."

const TIN_ONE := [
	[DUNSTAN, "[!] Nobody move! The biscuit tin's gone."],
	[CASSANDRA, "Gone? It was right there. I had my hand in it at eleven."],
	[DUNSTAN, "And at ten past. And at quarter past. I keep a record."],
	[PHILBERTA, "There! It's by the helmets! It's gone all that way, by itself!"],
	[CASSANDRA, "It MOVED. They're awake. The Regis are awake, and they want a custard cream."],
	[HEPZIBAH, "I'll put out more cups."],
]
const TIN_ONE_AFTER := [
	["", "Darius walks all the way there, looks in the tin, and walks all the way back with it. He's gone a bit pink."],
	[DUNSTAN, "It was me."],
	[CASSANDRA, "What was?"],
	[DUNSTAN, "I hid it last night, so that I wouldn't eat them. I left myself a note to say where. The note was in the tin."],
	[PHILBERTA, "So it wasn't a Regi."],
	[CASSANDRA, "We don't KNOW that. He could've been told to do it. In his sleep. By a rock."],
	[DUNSTAN, "...I did have a dream about a wall."],
	[CASSANDRA, "Write that down! Somebody write that down! This is the best day since the urn!"],
]
const TIN_ONE_CARD := "ex5-85"
const TIN_ONE_NOTICE := "You received an Ancient Technical Machine [Rock]. It was under the ginger nuts."

const WIND_ONE := [
	[OSGOOD, "It's her! She's come back to do a big one! Stand there. No, further. Have you got anything in your pockets that you're fond of?"],
	[BETTINA, "The wind's got the day off, so it's me. There's a wedding party coming through at two, and they've asked for \"a bit of a breeze\"."],
	["", "She opens a small suitcase. There's a small fan in it. It's got three buttons. ON, MORE, and SORRY."],
	[BETTINA, "Osgood. Do you want to press it?"],
	[OSGOOD, "[!] ME?"],
	[OSGOOD, "Which one's a bit of a breeze?"],
	[BETTINA, "The middle one. Don't press the one on the right."],
	[OSGOOD, "My right, or your right?"],
	[BETTINA, "...What do you mean, MY right?"],
]
const WIND_TWO := [
	["", "The whole desert gets up, moves over a bit, and sits down again."],
	[OSGOOD, "Is it off? I can't tell. I've got a dune in my ears."],
	[BETTINA, "It's off. That was SORRY. That's the one we don't use."],
	[OSGOOD, "I found the wedding. They're in the oasis. They're having a lovely time. A cactus caught the bouquet."],
	[BETTINA, "Your hair's gone the other way, [NAME]. It suits you. This blew out of something. I think that it's yours now."],
]
const WIND_CARD := "ex5-91"
const WIND_NOTICE := "You received a Magnetic Storm. It hit you in the ear."

const WEATHER_ONE := [
	[ROSABEL, "It's High Pressure until three. It says so on my card."],
	[CECIL, "It's Low Pressure until three. It says so on MY card. And there's only ever one of them out at a time, Rosabel. It's the rules."],
	[ROSABEL, "I've got forty people lying about over there! They've paid for shade! If it clouds over, it's ALL shade!"],
	[MAURICE, "Please don't let it cloud over."],
	[CECIL, "I've carried this umbrella since March. I've never had it open. I don't even know what colour it is inside."],
	[ROSABEL, "I haven't had a drop of anything since March either. I've got a cactus that's asked to be moved."],
	[CECIL, "...Tell you what. We'll both put one down. Same time. And nobody tells the League."],
]
const WEATHER_TWO := [
	["", "It rains, and the sun shines, and there's a rainbow over the tower from one side of the desert to the other. It goes very quiet."],
	[MAURICE, "Oh, that's nice. How much are you charging for that?"],
	[ROSABEL, "It's a bit damp, isn't it? It's lovely."],
	[CECIL, "It's yellow, inside! Look at that! I've been carrying a yellow one!"],
	[ROSABEL, "Same time next week?"],
	[CECIL, "I'll bring two."],
	[ROSABEL, "Here, you were standing in the right place. One from my side, and one from his."],
]
const WEATHER_CARDS := ["ex3-85", "ex3-86"]
const WEATHER_NOTICE := "You received a High Pressure System and a Low Pressure System. Keep them in different pockets."

const TIN_TWO := [
	[PHILBERTA, "Shh. Turn your lamp down. Look. It's the tin. It's right in front of the tomb."],
	[CASSANDRA, "And there's FOOTPRINTS. Look at the size of them! They're perfectly round. Nothing's got round feet."],
	[PHILBERTA, "There's three of them, and then three more, and then three more. It's got three feet."],
	[CASSANDRA, "What's got three feet? What walks about at night, on three round feet, with a tin?"],
]
const TIN_TWO_AFTER := [
	[HEPZIBAH, "Has anybody seen my stool?"],
	[CASSANDRA, "..."],
	[HEPZIBAH, "It's got three legs. I bring it here of an evening, with the tin. The door's lovely and cold on your back. I move along a bit when I've warmed it up."],
	[PHILBERTA, "So it wasn't a Regi either."],
	[HEPZIBAH, "No, dear. It knocked, though."],
	[CASSANDRA, "[!] It WHAT?"],
	[HEPZIBAH, "The door. I leaned on it, and it knocked. So I said, \"No thank you, we've got one.\" Is that the time? I've left the urn on."],
]
const TIN_TWO_CARD := "ex5-84"
const TIN_TWO_NOTICE := "You received an Ancient Technical Machine [Ice]. Hepzibah had been sitting on it."

const KEYS_ONE := [
	[CASSANDRA, "Fourteen months, we've been at this door. We've brushed it. We've sung to it. Darius read it some of the accounts."],
	[PHILBERTA, "There's seven dots on it. I think it's a code. I've been pressing them in different orders. I'm on four thousand and six."],
]
const KEYS_TWO := [
	[FERDINAND, "Excuse me. Can I just get past? I've got yoghurts."],
	["", "He puts a key in the door. He turns it. It opens."],
	[CASSANDRA, "..."],
	[PHILBERTA, "Four thousand and seven..."],
	[ISIDORA, "Oh, you're the ones who've been brushing it! We thought that it was a service."],
	[OBADIAH, "Three tombs, three keys. Our aunt left us one each. She said, \"Don't slam the door, and don't let the cold out.\" So we don't."],
	[CASSANDRA, "But what's IN there? What have you been guarding, all this time?"],
	[ISIDORA, "Milk, mainly."],
	[OBADIAH, "And cheese. Our kitchen faces south."],
	[FERDINAND, "[NAME], isn't it? We've heard about you. You've beaten the digging club. We've each got a deck in with the shopping, if you'd like a proper one. Wipe your feet."],
	[CASSANDRA, "Are there... I mean, has anybody ever SEEN... Is there a big one? With dots?"],
	[OBADIAH, "There's a big what?"],
	[CASSANDRA, "Never mind. I'll ask you when I'm sitting down."],
]
const KEYS_CARD := "ex5-88"
const KEYS_NOTICE := "You received Desert Ruins! It had been holding the door open.\nThe three tombs are open now."

const TIN_THREE := [
	[DUNSTAN, "It's gone again. And this time it wasn't me. I've got a witness. It was the cash box."],
	[CASSANDRA, "Where was it?"],
	[DUNSTAN, "In the camp! All night! With a rope round it! I tied it to my own foot!"],
	[PHILBERTA, "The rope's still on your foot."],
	[DUNSTAN, "I KNOW the rope's still on my foot!"],
]
const TIN_THREE_AFTER := [
	[ISIDORA, "Is this one yours? It was out in the sun, so I popped it in the ice one for you. It's got chocolate ones in. They'd have gone all over."],
	[DUNSTAN, "You untied it?"],
	[ISIDORA, "I tied it back again after. You didn't wake up. You said, \"Carry the two.\""],
	[CASSANDRA, "So, just to be clear. It wasn't..."],
	[ISIDORA, "Wasn't what?"],
	[CASSANDRA, "Nothing. It's nothing. It's only that it's never ANYTHING, and I'd got my hopes up."],
	[ISIDORA, "Well, I couldn't get the lid of the milk off, and I turned round, and it was off. Does that help?"],
	[CASSANDRA, "[!] That helps SO much. Have a biscuit."],
]
const TIN_THREE_CARDS := ["ex5-86", "ex5-90", "ex5-90"]
const TIN_THREE_NOTICE := "You received an Ancient Technical Machine [Steel] and 2 Life Herbs. They were in with the chocolate ones, keeping cool."

const ANSWER_ONE := [
	[CASSANDRA, "[NAME]! All three tombs! Sit down. Hepzibah, tea for everybody. Right. I'm sitting down. I'm going to ask it."],
	[CASSANDRA, "Are the Regis real?"],
	[OBADIAH, "..."],
	[ISIDORA, "..."],
	[FERDINAND, "It's funny that you should ask. When we were little, our aunt used to say..."],
	["", "Something hums. It's low, and it's slow, and it's coming from all three tombs at once. The cups rattle. Then it stops."],
	[OBADIAH, "That'll be the fridge."],
	[PHILBERTA, "It's not plugged in. There's nothing to plug it in TO."],
	[OBADIAH, "It's a very good fridge."],
	[CASSANDRA, "What did she say? Your aunt?"],
]
const ANSWER_TWO := [
	[FERDINAND, "Who?"],
	[CASSANDRA, "Your AUNT!"],
	[FERDINAND, "Oh. She said that a cup of tea's no good if you let it go cold."],
	[CASSANDRA, "..."],
	[CASSANDRA, "Do you know, I don't think I want to find out. If they're real, we'll have to stop looking. If they're not, we'll have to stop looking."],
	[DUNSTAN, "And I've only just bought the new spades."],
	[HEPZIBAH, "I'll tell you what IS real. This."],
	["", "She turns the little tap. Everybody goes quiet, and holds out a cup."],
	[CASSANDRA, "...Greatest find of all time."],
	[ISIDORA, "[NAME], this was at the back, behind the milk. None of us put it there. You'd better have it, before it asks for a shelf."],
]
const ANSWER_CARD := "ex5-98"
const ANSWER_NOTICE := "You received Regirock ex! It's very cold, and it's got a doily stuck to it."


func _at_camp() -> void:
	call_on(CASSANDRA, marker("Dig_Leader"))
	call_on(HEPZIBAH, marker("Tea"))
	call_on(DUNSTAN, marker("Treasurer"))
	call_on(PHILBERTA, marker("Dig"))


func _all_look_at(who: Array, point: Vector2) -> void:
	for name: String in who:
		friend(name).face_position(point)


## Somebody comes along from further off and stops near the player.
func _comes_from(who: String, from: Vector2, distance: float, speed: float = PARTY_SPEED) -> void:
	take_over([who])
	add_person(who, from)
	await come_here(who, distance, speed)


func run_desert_urn() -> void:
	_at_camp()
	await come_here(CASSANDRA, 32.0, FAST)
	await talk(URN_HELLO)
	var urn := marker("Urn")
	walk_person(CASSANDRA, urn + Vector2(-34, 8), FAST)
	walk_person(PHILBERTA, urn + Vector2(-62, 14), FAST)
	walk_person(DUNSTAN, urn + Vector2(-72, -16), FAST)
	await come_to(urn, urn + Vector2(30, -40))
	await wait(1.0)
	_all_look_at([CASSANDRA, PHILBERTA, DUNSTAN, HEPZIBAH], urn + Vector2(42, -40))
	await talk(URN_SHOW)
	await give_cards([URN_CARD], URN_NOTICE)
	end("desert_urn")


func run_desert_tin_1() -> void:
	map.call("put_tin", "Tin_Dig")
	_at_camp()
	await come_here(DUNSTAN, 32.0, FAST)
	await line(TIN_ONE[0])
	close_box()
	await come_here(CASSANDRA, 38.0, FAST)
	await talk(TIN_ONE.slice(1, 3))
	await look_at_point(marker("Tin_Dig"))
	await talk(TIN_ONE.slice(3))
	var back := friend(DUNSTAN).global_position
	await walk_person(DUNSTAN, marker("Tin_Dig") + Vector2(18, 4), FAST)
	friend(DUNSTAN).face_position(marker("Tin_Dig"))
	await wait(0.8)
	map.call("put_tin", "")
	look_at_point(player.global_position)
	await walk_person(DUNSTAN, back, FAST)
	friend(DUNSTAN).face_position(player.global_position)
	await talk(TIN_ONE_AFTER)
	map.call("put_tin", "Tin_Home")
	await give_cards([TIN_ONE_CARD], TIN_ONE_NOTICE)
	end("desert_tin_1")


func run_desert_wind() -> void:
	call_on(OSGOOD, marker("Wind"))
	take_over([BETTINA])
	add_person(BETTINA, marker("Wind") + Vector2(44, 6), "left")
	await go_to(OSGOOD, 44.0)
	await talk(WIND_ONE)
	await walk_person(OSGOOD, marker("Wind") + Vector2(20, -4))
	friend(OSGOOD).face("up")
	await wait(0.6)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_select_button)
	await _gust()
	friend(OSGOOD).face_position(player.global_position)
	friend(BETTINA).face_position(player.global_position)
	await talk(WIND_TWO)
	await give_cards([WIND_CARD], WIND_NOTICE)
	end("desert_wind")


## The view leans to and fro while everything goes past, and it all goes the colour of sand.
func _gust() -> void:
	var sand := ColorRect.new()
	sand.color = Color(0.93, 0.76, 0.46, 0.0)
	sand.set_anchors_preset(Control.PRESET_FULL_RECT)
	map._ui_layer.add_child(sand)
	var view: Camera2D = player.camera
	var home := view.offset
	var tween := map.create_tween()
	tween.tween_property(sand, "color:a", 0.94, GUST_TIME * GUST_SWAYS)
	tween.tween_interval(0.8)
	tween.tween_property(sand, "color:a", 0.0, 1.2)
	var lean := map.create_tween()
	for i in GUST_SWAYS:
		lean.tween_property(view, "offset", home + Vector2(GUST_REACH * (1 if i % 2 == 0 else -1), 0), GUST_TIME)
	lean.tween_property(view, "offset", home, GUST_TIME)
	await tween.finished
	sand.queue_free()


func run_desert_weather() -> void:
	var middle := marker("Weather")
	for row: Array in [[ROSABEL, Vector2(-40, -6), "right"], [CECIL, Vector2(40, -6), "left"], [MAURICE, Vector2(-74, 12), "right"]]:
		take_over([row[0]])
		add_person(row[0], middle + row[1], row[2])
	await come_to(middle + Vector2(0, 34), middle)
	await talk(WEATHER_ONE)
	walk_person(ROSABEL, middle + Vector2(-104, 10), FAST)
	await walk_person(CECIL, middle + Vector2(104, 10), FAST)
	await fade_out()
	await wait(0.6)
	friend(ROSABEL).global_position = middle + Vector2(-26, -4)
	friend(CECIL).global_position = middle + Vector2(26, -4)
	var arc := _rainbow(middle + Vector2(0, -10))
	_all_look_at([ROSABEL, CECIL, MAURICE], middle + Vector2(0, -400))
	player_face("up")
	await fade_in()
	await line(WEATHER_TWO[0])
	close_box()
	await wait(1.0)
	friend(ROSABEL).face_position(friend(CECIL).global_position)
	friend(CECIL).face_position(friend(ROSABEL).global_position)
	await talk(WEATHER_TWO.slice(1))
	var tween := arc.create_tween()
	tween.tween_property(arc, "modulate:a", 0.0, 1.5)
	await give_cards(WEATHER_CARDS, WEATHER_NOTICE)
	arc.queue_free()
	end("desert_weather")


const RAINBOW := [Color(0.94, 0.38, 0.36), Color(0.97, 0.63, 0.32), Color(0.98, 0.88, 0.42), Color(0.48, 0.82, 0.46), Color(0.4, 0.66, 0.94), Color(0.66, 0.48, 0.86)]
const RAINBOW_WIDE := 300.0
const RAINBOW_BAND := 9.0

func _rainbow(foot: Vector2) -> Node2D:
	var arc := Node2D.new()
	arc.modulate.a = 0.62
	arc.z_index = 20
	map.add_child(arc)
	arc.global_position = foot
	for i in RAINBOW.size():
		var band := Line2D.new()
		band.width = RAINBOW_BAND
		band.default_color = RAINBOW[i]
		for step in 33:
			band.add_point(Vector2.from_angle(PI + PI * step / 32.0) * (RAINBOW_WIDE - i * RAINBOW_BAND) * Vector2(1.0, 0.9))
		arc.add_child(band)
	return arc


func run_desert_tin_2() -> void:
	var door := marker("Rock_Front")
	map.call("put_tin", "Tin_Rock")
	take_over([PHILBERTA, CASSANDRA, HEPZIBAH])
	add_person(PHILBERTA, door + Vector2(-34, 4), "up")
	add_person(CASSANDRA, door + Vector2(-60, 14), "up")
	await come_to(door + Vector2(0, 18), marker("Tin_Rock"))
	await talk(TIN_TWO)
	await _comes_from(HEPZIBAH, marker("Tea"), 34.0)
	_all_look_at([PHILBERTA, CASSANDRA], friend(HEPZIBAH).global_position)
	await talk(TIN_TWO_AFTER)
	await give_cards([TIN_TWO_CARD], TIN_TWO_NOTICE)
	map.call("put_tin", "")
	await send_away(HEPZIBAH, marker("Tea"))
	map.call("put_tin", "Tin_Home")
	end("desert_tin_2")


func run_desert_keys() -> void:
	var door := marker("Steel_Front")
	take_over([CASSANDRA, PHILBERTA])
	add_person(CASSANDRA, door + Vector2(-40, -20), "up")
	add_person(PHILBERTA, door + Vector2(-16, -36), "up")
	await come_to(door + Vector2(-8, 16), door + Vector2(-20, -30))
	await talk(KEYS_ONE)
	var lane := [door + Vector2(26, -12), door + Vector2(54, 2), door + Vector2(80, 12)]
	for i in KEEPERS.size():
		add_person(KEEPERS[i], door + Vector2(230 + i * 30, 2))
	for i in KEEPERS.size():
		var last := i == KEEPERS.size() - 1
		if last:
			await walk_person(KEEPERS[i], lane[i])
		else:
			walk_person(KEEPERS[i], lane[i])
	player_face_position(friend(FERDINAND).global_position)
	_all_look_at(KEEPERS + [CASSANDRA, PHILBERTA], player.global_position)
	await line(KEYS_TWO[0])
	close_box()
	await walk_person(PHILBERTA, door + Vector2(-66, -22))
	await walk_person(FERDINAND, door + Vector2(0, -34))
	friend(FERDINAND).face("up")
	await talk(KEYS_TWO.slice(1, 4))
	friend(FERDINAND).face_position(player.global_position)
	await talk(KEYS_TWO.slice(4))
	await give_cards([KEYS_CARD], KEYS_NOTICE)
	end("desert_keys")


func run_desert_tin_3() -> void:
	_at_camp()
	await come_here(DUNSTAN, 32.0, FAST)
	await line(TIN_THREE[0])
	close_box()
	await come_here(CASSANDRA, 40.0, FAST)
	await talk(TIN_THREE.slice(1))
	await _comes_from(ISIDORA, player.global_position + Vector2(150, 90), 36.0)
	_all_look_at([DUNSTAN, CASSANDRA], friend(ISIDORA).global_position)
	map.call("put_tin", "Tin_Home")
	await talk(TIN_THREE_AFTER)
	await give_cards(TIN_THREE_CARDS, TIN_THREE_NOTICE)
	end("desert_tin_3")


func run_desert_answer() -> void:
	var urn := marker("Urn")
	take_over([CASSANDRA, HEPZIBAH, DUNSTAN, PHILBERTA])
	for row: Array in [[CASSANDRA, Vector2(-36, 6), "right"], [PHILBERTA, Vector2(-62, 22), "right"], [DUNSTAN, Vector2(-40, 42), "right"], [HEPZIBAH, Vector2(86, 2), "left"],
			[OBADIAH, Vector2(22, 56), "up"], [ISIDORA, Vector2(50, 48), "up"], [FERDINAND, Vector2(76, 34), "left"]]:
		add_person(row[0], urn + row[1], row[2])
	await come_to(urn + Vector2(0, 14), urn + Vector2(-30, 10))
	await talk(ANSWER_ONE.slice(0, 2))
	player_face_position(friend(OBADIAH).global_position)
	await talk(ANSWER_ONE.slice(2, 5))
	await _hum()
	await talk(ANSWER_ONE.slice(5))
	await wait(0.6)
	await talk(ANSWER_TWO)
	await give_cards([ANSWER_CARD], ANSWER_NOTICE)
	end("desert_answer")


const HUM_TIME := 0.05
const HUM_SHAKES := 22
const HUM_REACH := 1.6

## The ground hums: the view trembles for a moment.
func _hum() -> void:
	var view: Camera2D = player.camera
	var home := view.offset
	var tween := map.create_tween()
	for i in HUM_SHAKES:
		tween.tween_property(view, "offset", home + Vector2(0, HUM_REACH * (1 if i % 2 == 0 else -1)), HUM_TIME)
	tween.tween_property(view, "offset", home, HUM_TIME)
	await tween.finished
