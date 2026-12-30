class_name SilverArrivalCutscene
extends PartyCutscene
## THE FIRST NIGHT IN PORT SILVER, off the train and as far as the hotel lift. SilverStory's stages
## station, city and hotel, one run_ each; every stage ends by loading the next map, so quitting
## part-way starts that map's piece again.

const OFFICER := "Police Sergeant Bertram"
const POCKET_MONEY := 500
const MONEY_TEXT := "You received $%d!"
const LIFT_PAUSE := 0.9
const OFF_THE_TRAIN := 80.0

const POLICE := [
	["Ellie", "[!] Look, there's a police officer! Come on!"],
]
const REPORT := [
	["Ellie", "Excuse me! Hi! Sorry! We've been ROBBED! Me and [NAME]! On the train!"],
	[OFFICER, "Slow down, take a breath. Was it a bag off the luggage rack, by any chance?"],
	["Ellie", "...Yes! How did you know?"],
	[OFFICER, "It's always the luggage rack. Did they take anything else? Anybody else's bag?"],
	["Alexander", "No. Just the one. They walked straight past my suitcase. I'm almost offended."],
	[OFFICER, "Hmm. Well, the guard did see somebody. Dressed in black from head to toe, black cap, big black bag. They said \"excuse me\" and \"sorry\" all the way to the door."],
	["Alexander", "Black clothes and a black cap? That's not a thief, that's a drawing of a thief."],
	[OFFICER, "I said the same thing. I'll take your names, and if anything turns up then you'll be the first to know."],
	[OFFICER, "Keep your eyes open, and if you do spot them, don't try and be heroes. Have you got somewhere to stay tonight?"],
	["Olly", "[NAME]'s mum and dad have a hotel here. We were heading there anyway."],
	[OFFICER, "The big one? Lovely couple! Straight out of the station and follow the road. You can't miss it."],
	["Ellie", "Thank you. Come on you lot, let's go and find your mum and dad."],
]
const WALK := [
	["Olly", "Wow... look at the size of this place. Everything's so tall!"],
	["Ellie", "It'd be beautiful if I wasn't so cross."],
	["Alexander", "We'll get them back, El. We will."],
	["Olly", "Is it me, or does Bakushin run almost everything here? The trains, the taxis, the tower..."],
	["Alexander", "And they own the other half with Silph Co. They're practically the same company. They share a canteen."],
	["Olly", "Do they do the rock pools?"],
]
const AT_THE_DOOR := [
	["Ellie", "This is it! They told us it was a hotel, they didn't tell us it was a HOTEL hotel!"],
]
const HELLO := [
	["Mum", "[!] They're here! They're HERE! Oh, come here, let me look at you!"],
	["Dad", "There's my champion! We watched the whole thing on the telly. I cried. Your mum'll tell you I didn't, but I did."],
	["Mum", "It's been over a month! You should visit more often, you know. We're always here. We live here."],
	["Mum", "And Ellie! Olly! Alexander, you've grown!"],
	["Alexander", "I haven't grown since I was sixteen."],
	["Dad", "How was the train?"],
	["Ellie", "It was lovely. Right up until somebody stole [NAME]'s bag. With all my things in it too."],
	["Mum", "WHAT?!"],
	["Olly", "Cards, money, both the travel passes. They left me and Alex alone. I don't know why, I've got lovely rods."],
	["Dad", "What an awful thing to do. Who does that to people? Is everybody alright? Nobody's hurt?"],
	["Alexander", "Nobody's hurt. Two of us are just very, very skint."],
	["Mum", "Well you don't need to worry about money while you're under our roof. You're staying here, all of you, for as long as you like."],
	["Ellie", "Oh no, we couldn't! That's far too generous. We'll work something out..."],
	["Mum", "Don't be silly. Any friend of ours... I've wiped jam off your face, Ellie. You're practically mine. Let me get you some keys."],
]
const KEYS := [
	["Dad", "Your rooms get cleaned every day, and if there's anything you need then just shout. There's always one of us at the desk."],
	["Olly", "Oh, this was left on the rack as well. It's not ours, but we didn't like to leave it there on its own."],
	["Dad", "Another black bag! I'll pop it behind the desk with the lost property. Somebody'll be along for it."],
	["Olly", "Is there a restaurant?"],
	["Dad", "Down the road. Tell them we sent you. Actually, that reminds me, the chap who runs the card mart is a good friend of ours."],
	["Dad", "We do each other favours all the time. Head over there tomorrow and say Mum and Dad sent you. I'm sure he'll see you right."],
]
const KEYS_BACK := [
	["Mum", "Here we are, three keys! [NAME], you're the first door out of the lift. Ellie and Olly are next to you, and Alexander's at the end."],
	["Ellie", "Thank you so much. Honestly. I could cry."],
	["Alexander", "Little soaps. I can see little soaps on that trolley."],
	["Olly", "Night everyone! See you in the morning, [NAME]!"],
]
const LAST_WORD := [
	["Mum", "Are you alright, love? Really?"],
	["Mum", "They're only things. You're here and you're safe, and that's all I care about."],
	["Dad", "Here. It's not much, but it'll get you by until your wallet turns up."],
]
const LAST_WORD_AFTER := [
	["Dad", "Don't argue with me, it's pocket money. I'm allowed to give my own kid pocket money."],
	["Mum", "Up you go then. Take the lift, drop your bag off and get some sleep. We're so happy you're here."],
]


static func start(map_scene: Node2D) -> void:
	var cs := SilverArrivalCutscene.new()
	cs.install(map_scene)
	match SilverStory.stage():
		"station": cs.run_station()
		"city": cs.run_city()
		"hotel": cs.run_hotel()


func run_station() -> void:
	player.global_position = marker(Travel.TRAIN_MARKER)
	behind_the_door()
	MapManager.set_people_visible([OFFICER], false)
	var officer := add_person(OFFICER, marker("Police_Officer"))
	await wait(0.8)
	await walk_party(player.global_position + Vector2(0, OFF_THE_TRAIN))
	await lines(POLICE)
	close_box()
	var from := player.global_position
	await walk_party(officer.global_position + (from - officer.global_position).normalized() * 34.0)
	await gather(officer.global_position)
	officer.face_position(player.global_position)
	await lines(REPORT)
	_next("city", SilverStory.CITY)


func run_city() -> void:
	player.global_position = marker("Station_Front")
	behind_the_door()
	await wait(1.0)
	var hotel := marker("Hotel_Front")
	var path := MapPath.find(map, player.global_position, hotel)
	await walk_party(MapPath.trimmed(player.global_position, path, MapPath.length(player.global_position, path) * 0.5)[-1])
	await gather(player.global_position + Vector2(0, 100))
	await lines(WALK)
	close_box()
	await walk_party(hotel)
	await lines(AT_THE_DOOR)
	_next("hotel", SilverStory.HOTEL)


func run_hotel() -> void:
	MapManager.set_people_visible(["Mum", "Dad"], false)
	var mum := add_person("Mum", marker("Mum"))
	var dad := add_person("Dad", marker("Dad"))
	var door := player.global_position
	behind_the_door()
	await wait(0.6)
	SpeechEmote.play(mum, "!")
	SpeechEmote.play(dad, "!")
	var desk := mum.global_position.lerp(dad.global_position, 0.5) + Vector2(0, 36)
	await walk_party(desk)
	await gather(desk + Vector2(0, -200))
	await lines(HELLO)
	close_box()
	walk_person("Mum", marker("Reception_Desk"), 60.0)
	await wait(BEAT)
	await lines(KEYS)
	close_box()
	await walk_person("Mum", marker("Mum"), 60.0)
	mum.face("down")
	await lines(KEYS_BACK)
	close_box()
	await _friends_take_the_lift()
	player_face_position(mum.global_position)
	await lines(LAST_WORD)
	close_box()
	GameState.add_cash(POCKET_MONEY, false)
	await notice(MONEY_TEXT % POCKET_MONEY)
	await lines(LAST_WORD_AFTER)
	close_box()
	SilverStory.set_stage("upstairs")
	MapManager.set_people_visible(["Mum", "Dad"], true)
	finish()


func _friends_take_the_lift() -> void:
	var lift := marker("Lift")
	for who in ["Ellie", "Olly"]:
		send_away(who, lift)
		await wait(LIFT_PAUSE)
	await send_away("Alexander", lift)
	await wait(BEAT)


func _next(stage: String, map_name: String) -> void:
	close_box()
	SilverStory.set_stage(stage)
	var here := map as BaseMapScene
	finish(true)
	here.enter_scene(Travel.MAPS % map_name)
