class_name SilverDaysCutscene
extends PartyCutscene
## The friends' days in Port Silver (SilverDays.SCENES): dinners, Bill at the docks, the rock pools,
## a night in front of the telly, Silph Co on the phone at breakfast, and Bill's train home.

const WALK_OFF := 220.0
const FROM_FRIENDS_ROOM := SilverDays.FRIENDS_ROOM
const RUN := 150.0
const PYJAMAS := "1Ellie_Pyjamas"
const OLLY_AT_HOME := "1Olly_Jeans"
const BILL_LEFT_FLAG := "bill_left"
## From in front of a platform's gates to behind them.
const THROUGH_THE_GATE := -52.0

const DINNER_ONE := [
	["Olly", "There they are! Sit down, sit down. I've ordered."],
	["Alexander", "You've ordered? You haven't asked anybody what they want."],
	["Olly", "Four of the fish."],
	["Ellie", "[NAME] might not WANT fish!"],
	["Olly", "Four of the fish, and a big bowl of chips in the middle. I'm not a monster."],
	["Alexander", "...I do want the fish."],
	["Ellie", "It's nice, this. I keep forgetting that I'm supposed to be upset. Then I remember, and then a chip arrives."],
	["Alexander", "Bill rang. You know Bill, who I do the fish teleporters with? He's in Port Silver! We've spoken on the phone every Sunday for a year, and I've never once seen his face."],
	["Olly", "What if he hasn't got one?"],
	["Alexander", "I'm meeting him down at the docks. Come along tomorrow, [NAME]. We've got something to show you. I'm not saying what, because I'll say it wrong."],
	["Ellie", "To us lot! And to whoever's got my cards. I hope they stub their toe. Not badly. Just enough."],
]
const DINNER_ONE_LATE := "I'm meeting him down at the docks. Come and find us, [NAME]. We've got something to show you. I'm not saying what, because I'll say it wrong."

const DOCKS_WAIT := [
	["Alexander", "[NAME]! Good, you're here. He's on his way. THE Bill. How do I look? Do I look like somebody who builds things?"],
	["Olly", "You look like somebody who's about to be sick, mate. I only came down here to ask about bait. He's made me stand up straight."],
]
const DOCKS_WRONG := [
	["Bill", "[!] There he is! ALEXANDER! I'd know you anywhere!"],
	["Olly", "...Alright."],
	["Bill", "A whole year of Sundays! And the things you did with the lock code! I cried. I actually cried, on a bus."],
	["Olly", "Cheers. I do my best."],
	["Alexander", "Bill."],
	["Bill", "You're so much taller than you sound!"],
	["Alexander", "BILL. I'm Alexander. That's Olly. Olly does the fish."],
	["Bill", "[!] Oh! Oh no. Sorry! In my head you had a fishing rod."],
	["Alexander", "...Why would I have a fishing rod?"],
]
const DOCKS_UPLINK := [
	["Bill", "And you must be [NAME]! He never stops talking about you. Have you told them? You haven't told them. Tell them!"],
	["Alexander", "Right. So. You know how the rods send a fish straight to the shop? I started thinking, if you can send a fish without a Poké Ball, then why can't you send anybody?"],
	["Bill", "My storage system's never worked without a ball. Fifteen years, and I just thought that was how it was! And then he sorted it out in a fortnight. In his bedroom!"],
	["Alexander", "It was the living room. We've called it the Uplink. There's only room for 3, and it's a bit cosy, but they don't get hungry in there, or tired, or lonely. For them it's like a blink."],
	["Bill", "And it runs on a phone! That bit was him as well. I did the noise it makes."],
	["Bill", "One rule, and it's a big one. POKÉMON ONLY. Never, ever a person. Don't put your hand in. Don't put your sandwich in. I've written it on the lid."],
	["Olly", "What happens if a person goes in?"],
	["Bill", "Best not to ask while there's food about."],
	["Alexander", "You don't keep yours in Poké Balls either, [NAME]. So we'd like you to have the first one. Pass us your phone."],
]
const DOCKS_AFTER := [
	["Bill", "It works! Look at it, it WORKS! I'm around for a few more days if it plays up. Unless I've turned myself into something again."],
	["Alexander", "I've never made anything that other people could use before. ...Right. Good. I'm just going to go and look at the crane for a minute."],
	["Olly", "Are you crying, mate?"],
	["Alexander", "It's windy. It's a dock."],
]

const POOLS_HELLO := [
	["Olly", "Mate! Perfect! Grab a rod. We're having a day off from our day off."],
]
const POOLS_FIRST_ROD := ["Ellie", "Ooh, what's this? Is it a broom? Which end goes in the water?"]
const POOLS_NEW_ROD := ["Ellie", "Ooh, it's one of these again. Which end goes in the water? Is it the heavy end?"]
const POOLS_LESSON := [
	["Olly", "You KNOW which end. You've lived next door to me for your whole life, El. You've helped me carry them."],
	["Ellie", "And do I shout for the fish, or do they just come?"],
	["Olly", "You don't SHOUT for... You're winding me up. She's winding me up, isn't she?"],
	["Ellie", "It took you ages!"],
]
const POOLS_PATIENCE := [
	["Olly", "The trick is patience. You could be stood here for hours and not get a thing. I once waited two whole days for a..."],
	["Ellie", "I've got one! [!]"],
]
const POOLS_CATCH := [
	["Ellie", "OLLY! It was a DRAGON! I caught a DRAGON! It had such a kind face!"],
	["Olly", "Eleven years I've been fishing. Eleven years."],
	["Ellie", "Is that good? Was that a good one? Or do I throw it back and get a boot?"],
	["Olly", "...Yeah, El. That was a really good one."],
	["Ellie", "We're having noodles in our room tonight, [NAME]. There's a programme on about a man who builds sheds. Come round! We'll leave the door open."],
]

const TELLY_HELLO := [
	["Ellie", "Come in, come in! It's just started. Shoes off, and mind the noodles."],
	["Olly", "He's building a shed."],
	["Ellie", "He builds one every single week. And every week he says it's going to be his last shed."],
]
const TELLY_DOOR := [
	["Olly", "He's put the door on backwards."],
	["Ellie", "He hasn't! He... he HAS!"],
	["Olly", "I could do that. I could build a shed."],
	["Ellie", "You couldn't build a sandwich."],
	["Olly", "I'd keep my rods in it. And there'd be a little chair for you, for when you came to visit."],
	["Ellie", "...I'd visit. I'd bring sandwiches."],
]
const TELLY_ASLEEP := [
	["Olly", "Zzz..."],
	["Ellie", "He does this every time, right before the roof goes on. He's never seen a roof."],
	["Ellie", "Night, [NAME]. Thanks for coming round."],
]

const BREAKFAST_HELLO := [
	["Ellie", "Morning! We saved you a seat. The toast's unlimited. I asked."],
	["Olly", "Mmmf."],
]
const RINGING := "Alexander's phone is ringing."
const BREAKFAST_ONE := [
	["Alexander", "Hello? ...Who? Silph Co? In Saffron City? Oh, right. Very good, Olly."],
	["Alexander", "And you've heard about the Uplink, have you? And you think it's \"remarkable\"? It's a really good voice, that. Bye, Olly."],
	["Ellie", "Olly's sat next to you."],
	["Alexander", "I know he is. He's doing it with his phone under the table."],
	["Olly", "Mm mmf mm mmf."],
	["Ellie", "He's got toast in both hands, Alexander."],
]
const BREAKFAST_TWO := [
	["Alexander", "He's got somebody helping him. HELLO. Yes, it's me again. The PRESIDENT of Silph Co? Course you are. And I'm a Lapras. Bye bye now."],
	["Olly", "...Mate. I've only just swallowed. That wasn't me."],
	["Alexander", "[!] ..."],
	["Ellie", "Alexander. You just hung up on the president of Silph Co."],
	["Olly", "Twice."],
]
const BREAKFAST_THREE := [
	["Alexander", "H-hello! Yes! Speaking! I'm so sorry about that. There was some toast."],
	["Ellie", "He's bowing. He's bowing at a phone."],
	["Alexander", "...They want to meet me. Once the tournament's finished. They want to put money into it. Into the Uplink. Into ME."],
	["Olly", "That's brilliant, mate! Honestly! ...You did think I could do a really good voice, though."],
	["Alexander", "I need to ring Bill. I need to sit down. I'm already sat down. I need to stand up and then sit down."],
]

const BILL_BYE := [
	["Bill", "[NAME]! You came to see me off! I'm going home to Goldenrod. It's my mum's roast tonight, and she'll know if I'm late."],
	["Alexander", "You've got your coat on inside out."],
	["Bill", "Have I? It's been like that since Thursday."],
	["Bill", "Listen, Alexander. I've been at this for fifteen years, and the best idea anybody's ever had for it was yours. You should be doing it all the time. Properly."],
	["Alexander", "...I'll have a think about it."],
	["Bill", "Don't think about it! You're awful when you think about it! Right then. Same time on Sunday!"],
]
const BILL_WRONG := [
	["Alexander", "He's a genius, you know. He invented the entire Pokémon Storage System."],
	["Alexander", "...That's the train to Celeste Harbour."],
]
const BILL_SHOUT := ["Alexander", "BILL! WRONG TRAIN! BILL!!! [!]"]
const BILL_BACK := [
	["Bill", "There was a lovely lady in there. She gave me a mint."],
	["Alexander", "It's the NEXT one. The one that says Goldenrod on the front. In lights."],
	["Bill", "Ohhh. I thought that was an advert."],
	["Bill", "Bye, [NAME]! Look after that Uplink! And if I ever ring you up and I sound like a Pokémon, don't hang up!"],
]
const BILL_GONE := [
	["Alexander", "He'll ring me when he gets there. Or when he gets to wherever it is he gets to."],
	["Alexander", "I'm going to miss him. That's strange, isn't it? I only met him last week."],
]

const DINNER_LAST := [
	["Olly", "I've ordered."],
	["Ellie", "What did you get?"],
	["Olly", "Four of the fish."],
	["Ellie", "The tournament's so close now! My tummy's gone all funny. I've been practising in my sleep."],
	["Olly", "She shouted \"ESPEON\" at four o'clock this morning. I nearly went through the ceiling."],
	["Alexander", "Can I say something? I've spent years thinking that if I wasn't the best at this then I wasn't really anything. And I'm not the best at it. I'm quite good."],
	["Ellie", "You're VERY good!"],
	["Alexander", "I'm quite good. And I've just had the best week of my life. So. That's all it was. Thank you."],
	["Olly", "...Are you going to eat that chip?"],
	["Ellie", "OLLY!"],
	["Alexander", "No, no. He can have it. He's earned it."],
	["Ellie", "To us lot! Whatever happens in there, we're all sitting together. Except when we're sat at different tables. You know what I mean."],
]

const DINNER_SILPH := [
	["Ellie", "To the CHAMPION! Again! Do you ever get bored of it? Don't ever get bored of it."],
	["Olly", "I've ordered. FIVE of the fish. I was hungry."],
	["Alexander", "I've got some news. I went to see Silph Co. And I've signed it."],
	["Ellie", "[!] You've SIGNED it?!"],
	["Alexander", "It's my scanner and their factory. And it isn't for Pokémon this time. It's for cards. There'll be a row of tiny dots down the edge, and when you run it through the scanner, the card knows it's yours."],
	["Ellie", "What do you mean, it KNOWS?!"],
	["Alexander", "If somebody takes it, it won't work for them. Not ever. I started drawing it the night your bag went. They're calling them e-Cards."],
	["Olly", "What's the \"e\" for?"],
	["Alexander", "I've asked four people. Nobody knows. They've already printed the boxes."],
	["Ellie", "You made it because of OUR BAG? I'm going to cry on my fish."],
	["Alexander", "They're nearly ready. And when they are, you three are having the first ones."],
]


static func start(map_scene: Node2D, id: String) -> void:
	var cs := SilverDaysCutscene.new()
	cs.install(map_scene)
	cs.call("run_" + id)


func run_dinner_one() -> void:
	var words := DINNER_ONE.duplicate()
	if GameState.get_date() > 1:
		words[8] = ["Alexander", DINNER_ONE_LATE]
	await _dinner("dinner_one", words)


func run_dinner_last() -> void:
	await _dinner("dinner_last", DINNER_LAST)


func run_dinner_silph() -> void:
	await _dinner("dinner_silph", DINNER_SILPH)


func _dinner(id: String, words: Array) -> void:
	var door := player.global_position
	await sit_down("Table")
	await lines(words)
	close_box()
	SilverDays.done(id)
	await _leave_the_table(door)
	finish()


## The others go, and the player is back on their feet where they came in.
func _leave_the_table(door: Vector2) -> void:
	await fade_out()
	for who in ORDER:
		friend(who).visible = false
	player.global_position = door
	player_face("up")
	await fade_in()


# ============================================================
# BILL
# ============================================================

func run_docks() -> void:
	MapManager.set_people_visible(["Alexander At The Docks", "Olly At The Docks"], false)
	var alex := add_friend("Alexander", marker("Docks_Alexander"))
	var olly := add_friend("Olly", alex.global_position + Vector2(-40, 4))
	await _join(alex.global_position + Vector2(4, 36))
	alex.face_position(player.global_position)
	olly.face_position(player.global_position)
	await lines(DOCKS_WAIT)
	close_box()
	var bill := add_person("Bill", marker("Docks_Bill") + Vector2(170, 0), "left")
	var beside := olly.global_position + Vector2(0, 26)
	SpeechEmote.play(bill, "!")
	await walk_person("Bill", beside, RUN)
	bill.face_position(olly.global_position)
	olly.face_position(bill.global_position)
	alex.face_position(bill.global_position)
	await lines(DOCKS_WRONG)
	close_box()
	await walk_person("Bill", marker("Docks_Bill"))
	bill.face_position(alex.global_position)
	alex.face_position(bill.global_position)
	await wait(BEAT)
	alex.face_position(player.global_position)
	bill.face_position(player.global_position)
	await lines(DOCKS_UPLINK)
	close_box()
	GameState.set_flag(PokemonStorage.FLAG)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(SilverServices.UPLINK_NOTICE)
	await lines(DOCKS_AFTER)
	close_box()
	SilverDays.done("docks")
	await send_away("Olly", marker("Rock_Pool_Olly"), PARTY_SPEED, WALK_OFF)
	MapManager.respawn_cast()
	finish()


func run_bill_leaves() -> void:
	var platform := marker(Travel.TRAIN_MARKER)
	var alex := add_friend("Alexander", platform + Vector2(-26, 62), "right")
	var bill := add_person("Bill", platform + Vector2(14, 62), "left")
	await wait(0.6)
	await _join(platform + Vector2(-6, 94))
	alex.face_position(player.global_position)
	bill.face_position(player.global_position)
	await lines(BILL_BYE)
	close_box()
	await _board(platform)
	alex.face("up")
	await wait(0.8)
	await lines(BILL_WRONG)
	await line(BILL_SHOUT)
	close_box()
	await walk_person("Alexander", platform, RUN)
	alex.visible = false
	await wait(1.2)
	alex.visible = true
	bill.visible = true
	bill.modulate.a = 1.0
	walk_person("Alexander", platform + Vector2(-26, 62))
	await walk_person("Bill", platform + Vector2(14, 62))
	bill.face_position(player.global_position)
	alex.face_position(bill.global_position)
	await lines(BILL_BACK)
	close_box()
	await _board(marker(Travel.PLATFORM_2_MARKER))
	alex.face_position(player.global_position)
	await lines(BILL_GONE)
	close_box()
	GameState.set_flag(BILL_LEFT_FLAG)
	SilverDays.done("bill_leaves")
	await send_away("Alexander", map.to_global(map.get_default_spawn()))
	finish()


func _board(at: Vector2) -> void:
	var bill := friend("Bill")
	await walk_person("Bill", at)
	await bill.glide_path([bill.global_position + Vector2(0, THROUGH_THE_GATE)], PARTY_SPEED)
	var tween := bill.create_tween()
	tween.tween_property(bill, "modulate:a", 0.0, 0.25)
	await tween.finished
	bill.visible = false


# ============================================================
# OLLY AND ELLIE
# ============================================================

func run_pools() -> void:
	MapManager.set_people_visible(["Olly At The Rock Pools", "Ellie At The Rock Pools"], false)
	var olly := add_friend("Olly", marker("Rock_Pool_Olly"))
	var ellie := add_friend("Ellie", marker("Rock_Pool_Ellie"))
	await player_walk_path(MapPath.find(map, player.global_position, marker("Rock_Pool_Player")))
	player_face_position(olly.global_position)
	olly.face_position(player.global_position)
	ellie.face_position(player.global_position)
	await lines(POOLS_HELLO)
	await line(POOLS_NEW_ROD if GameState.has_flag(IslandStory.FISHED_FLAG) else POOLS_FIRST_ROD)
	await lines(POOLS_LESSON)
	close_box()
	await go_fishing(["Olly", "Ellie"])
	await wait(2.0)
	await lines(POOLS_PATIENCE)
	close_box()
	await land_a_fish("Ellie", "130_Gyarados")
	stop_fishing()
	player_face_position(ellie.global_position)
	olly.face_position(ellie.global_position)
	ellie.face_position(olly.global_position)
	await lines(POOLS_CATCH)
	close_box()
	SilverDays.done("pools")
	await send_away("Ellie", marker("Hotel_Front"), PARTY_SPEED, WALK_OFF)
	MapManager.respawn_cast()
	finish()


func run_telly() -> void:
	MapManager.set_people_visible(["Ellie At The Hotel", "Olly At The Hotel"], false)
	outfits = {"Ellie": PYJAMAS, "Olly": OLLY_AT_HOME}
	var olly := add_friend("Olly", marker("Olly"))
	var ellie := add_friend("Ellie", marker("Ellie"))
	await wait(0.6)
	ellie.face_position(player.global_position)
	olly.face_position(player.global_position)
	await player_walk_path(MapPath.find(map, player.global_position, marker("Visitor")))
	player_face("up")
	await lines(TELLY_HELLO)
	close_box()
	ellie.face("up")
	olly.face("up")
	await wait(2.0)
	await lines(TELLY_DOOR)
	close_box()
	await wait(2.0)
	ellie.face_position(olly.global_position)
	await line(TELLY_ASLEEP[0])
	ellie.face_position(player.global_position)
	await lines(TELLY_ASLEEP.slice(1))
	close_box()
	SilverDays.done("telly")
	await fade_out()
	finish()
	GameState.entering_from = FROM_FRIENDS_ROOM
	SceneCache.change_scene(Travel.MAPS % SilverStory.CORRIDOR)


# ============================================================
# SILPH CO
# ============================================================

func run_breakfast() -> void:
	var door := player.global_position
	await sit_down("Breakfast")
	await lines(BREAKFAST_HELLO)
	await _ring()
	await lines(BREAKFAST_ONE)
	await _ring()
	await lines(BREAKFAST_TWO)
	await _ring()
	await lines(BREAKFAST_THREE)
	close_box()
	SilverDays.done("breakfast")
	await _leave_the_table(door)
	finish()


func _ring() -> void:
	close_box()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_phone_connecting)
	await SpeechEmote.play(friend("Alexander"), "!")
	await say({}, RINGING)


## The player comes over to a GLOBAL spot and looks up at whoever is standing above it.
func _join(spot: Vector2) -> void:
	await player_walk_path(MapPath.find(map, player.global_position, spot))
	player_face("up")
