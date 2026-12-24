class_name TrainRideCutscene
extends PartyCutscene
## THE TRAIN TO PORT SILVER (Train_Interior). The four of them talk about the last few weeks while,
## behind them, somebody in black lifts the player's bag, with Ellie's cards in it too, off the luggage rack.
## They only find out when the train stops.

const THIEF := "Burglar"
const CREEP_SPEED := 26.0
const RUN_SPEED := 130.0
const BAG := preload("res://Image_Assets/Map_Objects/Black_Bag.png")
const LATER_TEXT := "Later that night..."
const STOLEN_NOTICE := "Your cards, your money and your travel pass have all been stolen!\nAnd so have all of Ellie's."

const TALK := [
	["Olly", "Four whole hours with nothing to do but look at the sea. This might be the best day of my life."],
	["Alexander", "You can't fish out of a train window, Olly."],
	["Olly", "Not with THAT attitude."],
	["Ellie", "What a mad few weeks it's been though. It feels like [NAME] only just moved in!"],
	["Ellie", "First that storm, then all those Sharpedo getting washed in, and the forest was wrecked..."],
	["Olly", "Don't. I still have nightmares about the Sharpedo. One of them ate my best net."],
	["Ellie", "And then we all got our first decks, and none of us had the faintest idea what we were doing!"],
	["Alexander", "Speak for yourself. I knew exactly what I was doing."],
	["Ellie", "You attached a Water Energy to a Growlithe."],
	["Alexander", "...I was testing something."],
	["Olly", "And now one of us has only gone and won the entire Gym Challenge! We're sat with a champion!"],
	["Ellie", "I still can't believe it. I've told everybody on this train. Twice."],
]
const HEART := [
	["Alexander", "Can I say something? And nobody's allowed to laugh."],
	["Olly", "I can't promise that."],
	["Alexander", "I was a complete idiot about all of this. I quit my job because I was so sure I'd win. I'd already decided where the trophy was going."],
	["Alexander", "I thought if I wasn't the best at it then there wasn't any point doing it. And then I got knocked out, and the next morning I woke up and I just... wanted to play again."],
	["Alexander", "It's fun. It was fun the whole time and I was too busy being big-headed to notice. So, sorry. To all of you."],
	["Ellie", "Oh, Alex... come here."],
	["Alexander", "Do NOT hug me on a train."],
	["Ellie", "I'm really proud of you, you know. You're still one of the best players I've ever seen. You're just a lot nicer to sit next to now."],
	["Alexander", "Well, I'm proud of you too. You kept saying you weren't any good, and then you came second in the whole thing. I watched you get within one Prize card of beating GIOVANNI. I couldn't stop smiling."],
	["Ellie", "...You never told me that!"],
	["Alexander", "I'm telling you now. Don't get used to it."],
]
const PLANS := [
	["Olly", "Right, before anybody cries. What's everyone doing first when we get there?"],
	["Olly", "I'm finding the rock pools. Then the restaurant. Then the rock pools again. No shop, no till, no stock list. Just me and a rod."],
	["Alexander", "I'm going to have a bath and not smell of fish for the first time in a year."],
	["Olly", "You said you liked working at FISH!"],
	["Alexander", "I did like it. I really did. I just want my evenings back for a bit. I might wander about and look at things. People do that, don't they?"],
	["Ellie", "I want to see the card shop. I've heard they've got cards in Port Silver that nobody back home has even seen yet!"],
	["Ellie", "And I can't wait to see your mum and dad, [NAME]! They used to make us all those huge breakfasts when we were little, do you remember?"],
	["Olly", "Your dad taught me how to tie a hook. I tied it to his coat."],
	["Alexander", "And we get to stay in their hotel. An actual hotel! With little soaps!"],
	["Ellie", "Hey, look out of the window. You can see the lights already..."],
]
const STOPPING := [
	["Ellie", "We're here! Come on, grab your bags everyone."],
	["Olly", "Rods, bait, socks... that's me!"],
	["Alexander", "Wait. Where's your bag, [NAME]? The black one?"],
	["Ellie", "It was right here. I put it on the rack myself. My cards are in it... There's only this other black one, and that's not ours."],
]
const GONE := [
	["Ellie", "[!] It's GONE! Somebody's taken it! All of your cards! All of MY cards! My purse, your wallet, EVERYTHING was in there!"],
	["Alexander", "Mine are here. They're in my coat. Oh, I feel terrible. Why are mine still here?"],
	["Olly", "Who does that?! Who robs people on a TRAIN?"],
	["Ellie", "[NAME], your winnings were in there! And both of our travel passes! I only put mine in for SAFETY!"],
	["Alexander", "Did anybody see anything? Anyone walk past?"],
	["Olly", "I was looking out of the window. I'm so sorry, you two. I'd swap you my rods if it helped. ...Most of my rods."],
	["Ellie", "We were all talking. They must have been stood right behind us the whole time. What a horrible, horrible thing to do."],
	["Alexander", "They can't have gone far. Come on, let's get off and find somebody who can help."],
]


static func leave_harbour() -> void:
	SilverStory.set_stage("train")
	Travel.pass_hours(Travel.TRAIN_HOURS, Travel.SILVER)
	Travel.leave_for(Travel.TRAIN_INTERIOR, "Seat_Player", TravelCrossing.TRAIN, "")


static func start(map_scene: Node2D) -> void:
	var cs := TrainRideCutscene.new()
	cs.install(map_scene)
	cs.run()


func run() -> void:
	var rack := marker("Luggage_Rack")
	var seats := {"": marker("Seat_Player"), "Ellie": marker("Seat_Ellie"), "Olly": marker("Seat_Olly"),
			"Alexander": marker("Seat_Alexander")}
	var middle: Vector2 = seats.values().reduce(func(sum: Vector2, at: Vector2) -> Vector2: return sum + at) / seats.size()
	player.global_position = seats[""]
	player_face("right" if seats[""].x < middle.x else "left")
	for who in ORDER:
		add_friend(who, seats[who], "right" if seats[who].x < middle.x else "left")
	var bag := Sprite2D.new()
	bag.texture = BAG
	bag.z_index = -2
	map.add_child(bag)
	bag.global_position = marker("Player_Bag")
	await wait(1.2)
	await lines(TALK)
	var stolen := [false]
	_steal_the_bag(rack, bag, stolen)
	await lines(HEART)
	await lines(PLANS)
	close_box()
	while not stolen[0]:
		await get_tree().process_frame
	await wait(BEAT)
	await fade_out(1.0)
	await map.show_next_morning(_fade_layer, LATER_TEXT)
	player.global_position = rack + Vector2(-16, 30)
	friend("Ellie").global_position = rack + Vector2(8, 30)
	friend("Alexander").global_position = rack + Vector2(-40, 34)
	friend("Olly").global_position = rack + Vector2(-64, 30)
	all_face(rack)
	await fade_in(0.8)
	await lines(STOPPING)
	close_box()
	for who in ORDER:
		SpeechEmote.play(friend(who), "!")
	await wait(0.8)
	Theft.steal()
	for who in ORDER:
		friend(who).face_position(player.global_position)
	await lines(GONE)
	close_box()
	await notice(STOLEN_NOTICE)
	await fade_out()
	SilverStory.set_stage("station")
	Chapter.begin_two()
	GameState.arrive_at_marker = Travel.TRAIN_MARKER
	GameState.entering_from = ""
	SceneCache.change_scene(Travel.MAPS % SilverStory.STATION)


func _steal_the_bag(rack: Vector2, bag: Sprite2D, done: Array) -> void:
	var way_in := marker("Thief_Enter")
	var thief := add_person(THIEF, way_in)
	thief.modulate.a = 0.0
	thief.create_tween().tween_property(thief, "modulate:a", 1.0, 0.4)
	var beside := rack + Vector2(0, 24)
	await walk_person(THIEF, way_in.lerp(beside, 0.5), CREEP_SPEED)
	await _look_about(thief, ["left", "right", "left"])
	await walk_person(THIEF, beside, CREEP_SPEED)
	thief.face("down")
	await _look_about(thief, ["left", "right", "down"])
	thief.face("up")
	await wait(1.2)
	bag.queue_free()
	await _look_about(thief, ["down", "left", "right"])
	await send_away(THIEF, marker("Thief_Exit"), RUN_SPEED)
	done[0] = true


func _look_about(who: CutsceneActor, ways: Array) -> void:
	for way in ways:
		who.face(way)
		await wait(0.55)
