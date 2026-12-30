class_name TrainRideCutscene
extends PartyCutscene
## THE TRAIN TO PORT SILVER (Train_Interior). The sea goes by outside and evening falls (Train_View.gd) while the
## four of them talk about the last few weeks and, behind them, somebody in black lifts the player's bag, with
## Ellie's cards in it too, off the luggage rack. The train slows, the guard speaks, everyone gets up for their
## bags, the platform comes to a stop outside, and only then do they find out.

const LEAVES_AT := 19.0
const TALK_UNTIL := 19.4
const HEART_UNTIL := 19.7
const THIEF := "Burglar"
const CREEP_SPEED := 26.0
const RUN_SPEED := 130.0
## The bags on the rack (markers "Bag_<owner>"). Everybody but the player and the sleeper gets theirs down.
const BAG := "res://Image_Assets/Map_Objects/Train_Bags/%s.png"
const RACK := {"Alexander": "Brown", "Passenger_4": "Green", "Ellie": "Pink", "Passenger_Asleep": "Black",
		"Player": "Black", "Passenger_2": "Red", "Olly": "Blue"}
const BAG_DOWN := Vector2(0.0, 50.0)
const BAG_TIME := 0.5
## Close enough for the carriage to fill the screen above the message box.
const ZOOM := 4.0
## Where the four stand to reach theirs.
const UNDER_THE_RACK := {"Alexander": 221.0, "Ellie": 250.0, "": 279.0, "Olly": 308.0}
## Seconds each of the others waits before they get up, so nobody walks into anybody.
const GETS_UP := {"Olly": 0.0, "Alexander": 0.8, "Ellie": 1.4}
const AISLE_Y := 78.0
const SLOW := 0.45
const SLOW_TIME := 3.0
const CHIME := "res://Audio/SFX/TrainChime.ogg"
const CHIME_TIME := 2.4
const STOP_TIME := 9.0
const DOORS := "res://Audio/SFX/TrainDoors.ogg"
const LURCH := [2.5, -1.5, 0.0]
## Marker -> who sits there and which way they look. They turn up in the city later on.
const PASSENGERS := {"Passenger_1": ["Reporter Fenella", "right"], "Passenger_2": ["Camper Elspeth", "left"],
		"Passenger_3": ["Cameraman Ivor", "right"], "Passenger_4": ["Skier Solveig", "left"],
		"Passenger_Asleep": ["Veteran Wilfred", "left"]}
## Who waits at which door for the train to stop, the first one nearest to it.
const WAIT_AT := {"Door_Left": ["Passenger_1", "Passenger_3"], "Door_Right": ["Passenger_2", "Passenger_4"]}
const DOOR_GAP := 24.0
const DOOR_STEP := Vector2(0.0, 26.0)
const GUARD := {"name": "Guard", "sprite": "DepotAgent", "colour": "dark_green"}
const STOLEN_NOTICE := "Your cards, your money and your travel pass have all been stolen!\nAnd so have all of Ellie's."

const TALK := [
	["Olly", "Half an hour with nothing to do but look at the sea. This might be the best day of my life."],
	["Alexander", "You can't fish out of a train window, Olly."],
	["Olly", "Not with THAT attitude."],
	["Ellie", "What a mad few weeks it's been though. We've lived next door to each other our whole lives, and I don't think Celeste's ever been this busy!"],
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
const ARRIVING := [
	"This is your guard speaking. We're now arriving at Port Silver. All change, please. All change.",
	"Please check the racks and make sure you've got all of your bags with you. We've already got four hundred umbrellas.",
]
const UP := ["Ellie", "That's us! Come on, grab your bags everyone."]
const STOPPING := [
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
	["Ellie", "What about him? Excuse me! Did you see who took our bag?"],
	["Olly", "He's asleep. He's been asleep since Celeste."],
	["Olly", "I was looking out of the window. I'm so sorry, you two. I'd swap you my rods if it helped. ...Most of my rods."],
	["Ellie", "We were all talking. They must have been stood right behind us the whole time. What a horrible, horrible thing to do."],
	["Alexander", "They can't have gone far. Come on, let's get off and find somebody who can help."],
]


var _view: TrainView = null
var _hour := LEAVES_AT
var _bags := {}
var _sitting := true


static func leave_harbour() -> void:
	SilverStory.set_stage("train")
	Travel.pass_hours(Travel.TRAIN_HOURS, Travel.SILVER)
	Travel.leave_for(Travel.TRAIN_INTERIOR, "Seat_Player", TravelCrossing.TRAIN, LEAVES_AT - 0.1, 0.1)


static func start(map_scene: Node2D) -> void:
	var cs := TrainRideCutscene.new()
	cs.install(map_scene)
	cs.run()


func run() -> void:
	_view = TrainView.open(map, LEAVES_AT)
	_hold_the_camera()
	_take_seats()
	await wait(1.2)
	await _talk_until(TALK, TALK_UNTIL)
	_steal_the_bag()
	await _talk_until(HEART, HEART_UNTIL)
	_view.land_ahead()
	await _talk_until(PLANS.slice(0, -2), Travel.FIRST_ARRIVAL[Travel.SILVER][1])
	_view.town_ahead()
	await line(PLANS[-2])
	close_box()
	await nobody_busy()
	await wait(BEAT)
	_all_look_out()
	await line(PLANS[-1])
	close_box()
	await _view.slow_to(SLOW, SLOW_TIME)
	SoundManagerScript.play_sfx_from_path(CHIME)
	await wait(CHIME_TIME)
	_sitting = false
	_others_get_ready()
	await say_all(GUARD, ARRIVING)
	await line(UP)
	close_box()
	await nobody_busy()
	_view.stop_at_station(STOP_TIME)
	await _all_get_up()
	if _view.moving():
		await _view.stopped
	await _doors_open()
	await lines(STOPPING)
	close_box()
	for who in ORDER:
		SpeechEmote.play(friend(who), "!")
	await wait(0.8)
	Theft.steal()
	for who in ORDER:
		friend(who).face_position(player.global_position)
	await _find_it_gone()
	await notice(STOLEN_NOTICE)
	await _all_leave()
	SilverStory.set_stage("station")
	Chapter.begin_two()
	GameState.arrive_at_marker = Travel.TRAIN_MARKER
	GameState.entering_from = ""
	SceneCache.change_scene(Travel.MAPS % SilverStory.STATION)


# ============================================================
# ON THE WAY
# ============================================================

func _hold_the_camera() -> void:
	var view: Camera2D = player.camera
	view.limit_enabled = false
	view.top_level = true
	view.global_position = map.get_camera_room().get_center()
	view.zoom = Vector2.ONE * ZOOM
	view.reset_smoothing()


func _take_seats() -> void:
	var middle := marker("Seat_Player").lerp(marker("Seat_Ellie"), 0.5)
	player.global_position = marker("Seat_Player")
	player_face("right" if player.global_position.x < middle.x else "left")
	for who in ORDER:
		var seat := marker("Seat_" + who)
		add_friend(who, seat, "right" if seat.x < middle.x else "left")
	for seat: String in PASSENGERS:
		var who: String = PASSENGERS[seat][0]
		_cast[seat] = spawn(who, str(speaker_for(who)["sprite"]), marker(seat), PASSENGERS[seat][1])
	SleepZ.over(friend("Passenger_Asleep"), Vector2(4.0, -26.0))
	for owner: String in RACK:
		var bag := Sprite2D.new()
		bag.texture = load(BAG % RACK[owner])
		bag.z_index = -2
		map.add_child(bag)
		bag.global_position = marker("Bag_" + owner)
		_bags[owner] = bag
	_somebody_looks_out()


## Lines said while the evening goes by outside: it is `hour` with the last of them.
func _talk_until(pairs: Array, hour: float) -> void:
	var from := _hour
	for i in pairs.size():
		_hour = lerpf(from, hour, float(i + 1) / pairs.size())
		_view.clock_to(_hour)
		await line(pairs[i])


## One passenger after another looks out of the window for a while.
func _somebody_looks_out() -> void:
	while _sitting:
		await wait(randf_range(1.5, 4.0))
		var who := friend(["Passenger_1", "Passenger_2", "Passenger_3", "Passenger_4"].pick_random())
		if not _sitting:
			return
		var was := who.current_facing
		who.face("up")
		await wait(2.5)
		if _sitting:
			who.face(was)


func _all_look_out() -> void:
	player_face("up")
	for who in ORDER:
		friend(who).face("up")


func _steal_the_bag() -> void:
	_busy += 1
	var way_in := marker("Thief_Enter")
	var thief := add_person(THIEF, way_in)
	thief.modulate.a = 0.0
	thief.create_tween().tween_property(thief, "modulate:a", 1.0, 0.4)
	var beside := Vector2(marker("Bag_Player").x, way_in.y)
	await walk_person(THIEF, way_in.lerp(beside, 0.5), CREEP_SPEED)
	await _look_about(thief, ["left", "right", "left"])
	await walk_person(THIEF, beside, CREEP_SPEED)
	thief.face("down")
	await _look_about(thief, ["left", "right", "down"])
	thief.face("up")
	await wait(0.6)
	await _take_down("Player")
	await _look_about(thief, ["down", "left", "right"])
	await send_away(THIEF, marker("Thief_Exit"), RUN_SPEED)
	_busy -= 1


func _look_about(who: CutsceneActor, ways: Array) -> void:
	for way in ways:
		who.face(way)
		await wait(0.55)


## A bag comes down off the rack behind whoever stands there reaching for it.
func _take_down(owner: String) -> void:
	var bag: Sprite2D = _bags[owner]
	_bags.erase(owner)
	var tween := bag.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(bag, "position", bag.position + BAG_DOWN, BAG_TIME)
	await tween.finished
	bag.queue_free()


# ============================================================
# PULLING IN
# ============================================================

## The other passengers fetch their bags and wait by the doors.
func _others_get_ready() -> void:
	for door: String in WAIT_AT:
		var inward := 1.0 if marker(door).x < marker("Luggage_Rack").x else -1.0
		for i in WAIT_AT[door].size():
			var place := Vector2(marker(door).x + inward * DOOR_GAP * (i + 0.7), AISLE_Y)
			_get_ready(WAIT_AT[door][i], place, i * 0.9)


func _get_ready(seat: String, place: Vector2, after: float) -> void:
	_busy += 1
	await wait(after)
	if RACK.has(seat):
		await walk_person(seat, Vector2(marker("Bag_" + seat).x, AISLE_Y))
		friend(seat).face("up")
		await _take_down(seat)
	await walk_person(seat, place)
	friend(seat).face("up")
	_busy -= 1


func _all_get_up() -> void:
	for who: String in GETS_UP:
		_reach_up(who, GETS_UP[who])
	await player_walk_path(MapPath.find(map, player.global_position, Vector2(UNDER_THE_RACK[""], AISLE_Y)))
	player_face("up")
	await nobody_busy()


func _reach_up(who: String, after: float) -> void:
	_busy += 1
	await wait(after)
	await walk_person(who, Vector2(UNDER_THE_RACK[who], AISLE_Y))
	friend(who).face("up")
	await _take_down(who)
	_busy -= 1


## The train stands still: it lurches, the doors slide open and the others get off.
func _doors_open() -> void:
	var view: Camera2D = player.camera
	var lurch := view.create_tween().set_trans(Tween.TRANS_SINE)
	for x: float in LURCH:
		lurch.tween_property(view, "offset:x", x, 0.16)
	await wait(0.8)
	SoundManagerScript.play_sfx_from_path(DOORS)
	for door: String in WAIT_AT:
		_view.open_door(marker(door))
	await wait(TrainView.DOOR_TIME)
	for door: String in WAIT_AT:
		for i in WAIT_AT[door].size():
			_step_off(WAIT_AT[door][i], door, i * 0.3)
	await nobody_busy()


func _step_off(who: String, door: String, after: float = 0.0) -> void:
	_busy += 1
	await wait(after)
	var actor := friend(who)
	var step := marker(door) + DOOR_STEP
	await actor.glide_path([Vector2(step.x, actor.global_position.y), step], PARTY_SPEED)
	var tween := actor.create_tween()
	tween.tween_property(actor, "modulate:a", 0.0, 0.25)
	await tween.finished
	actor.visible = false
	_busy -= 1


func _find_it_gone() -> void:
	for pair in GONE:
		if pair[1].begins_with("What about him?"):
			all_face(marker("Passenger_Asleep"))
		await line(pair)
	close_box()


func _all_leave() -> void:
	for who in ORDER:
		_step_off(who, "Door_Right")
	var step := marker("Door_Right") + DOOR_STEP
	get_tree().create_timer(1.2).timeout.connect(fade_out)
	await player_walk_path([Vector2(step.x, AISLE_Y), step])
	player.modulate.a = 0.0
	await nobody_busy()
