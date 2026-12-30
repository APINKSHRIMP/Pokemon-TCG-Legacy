class_name BurglarCutscene
extends PartyCutscene
## PORT SILVER, DAY 5. Ellie is waiting by the way up to the lake; the thief from the train walks
## past, panics and drops the bag. Everything goes back to the player (Theft.give_back) and Ellie.

const ELLIE_NPC := "Ellie At The Lake"
const THIEF := "Burglar"
const NEAR := 78.0
const STROLL := 58.0
## He comes round from just outside the picture to where they can both see him, bag and all.
const COMES_FROM := 250.0
const SEEN_AT := 118.0
const PANIC := 150.0
const CHASE := 125.0
const CHASE_GAP := 30.0
const WALK_OFF := 260.0
const BAG_ART := "res://Image_Assets/Map_Objects/Stolen_Bag.png"
const HOP_HEIGHT := 14.0
const HOP_TIME := 0.45

const HELLO := [
	["Ellie", "Hey [NAME]! There you are! You have to see this lake. They're opening the path today, and apparently it's HUGE."],
	["Ellie", "Olly's been stood at the gate since six. I had to send him to get breakfast."],
	["Ellie", "It's been good here, hasn't it? I'm still gutted about our cards, but I think I'm nearly alright with it. I'd just love to know who..."],
]
const SPOTTED := [
	["Ellie", "...Hang on."],
	["Ellie", "Hey... isn't that... wait... [NAME], look at that bag. It IS!!!"],
]
const SHOUT := ["Ellie", "HEY!!! WAIT!!! THAT'S OUR BAG!!! [!]"]
const THIEF_PANIC := [THIEF, "Oh no. Oh no no no. The LOUD one! I was going to give it... I was only... oh no!"]
const THIEF_DROP := [THIEF, "TAKE IT!!! IT'S YOURS!!! I DON'T EVEN PLAY!!!"]
const BACK := [
	["Ellie", "Got... it...! Did you SEE that?! Straight over the fence! I've never run so fast in my life!"],
	["Ellie", "It's heavy. Let me just... [NAME]. It's all in here! Your cards, my cards, my purse, both the passes, EVERYTHING! He's even... has he TIDIED it?"],
	["Ellie", "Here, this is yours!"],
]
const GOT_BACK := "You got everything back!\nAll of your cards and decks, your travel pass and $%d.\nEllie got her things back too!"
const BYE := [
	["Ellie", "What a strange man, though. He's had it five days and there's not one thing missing. Who steals a bag and then doesn't take anything?"],
	["Ellie", "I'm going to tell the police which way that weasel ran! And then I'm going to go and lie on the floor with my Eevees."],
	["Ellie", "Oh, and your old cards! Watch out, nobody around here will play against the really old ones. It's Team Rocket, the Gym sets and the new Neo cards only, everyone's very strict about it."],
	["Ellie", "And you can get home again now, if you want to! I think I'm going to stay a bit longer though. See you later!"],
]

var _bag: Sprite2D = null


## Keeps an eye out for the player getting close to Ellie.
static func wait_at_the_lake(map_scene: Node2D) -> void:
	SceneTrigger.wait_at(map_scene, "Lake_Entrance", NEAR, func() -> void:
		var cs := BurglarCutscene.new()
		cs.install(map_scene)
		cs.run())


func run() -> void:
	var spot := marker("Lake_Entrance")
	MapManager.set_people_visible([ELLIE_NPC], false)
	var ellie := add_friend("Ellie", spot)
	await SpeechEmote.play(ellie, "!")
	var from := player.global_position
	await player_walk_path(MapPath.trimmed(from, MapPath.find(map, from, spot), 34.0))
	ellie.face_position(player.global_position)
	player_face_position(spot)
	await lines(HELLO)
	close_box()
	var way := spot.direction_to(marker("Burglar_Start"))
	var thief := add_person(THIEF, spot + way * COMES_FROM)
	await walk_person(THIEF, spot + way * SEEN_AT, STROLL)
	ellie.face_position(thief.global_position)
	player_face_position(thief.global_position)
	await lines(SPOTTED)
	await line(SHOUT)
	thief.face_position(spot)
	await SpeechEmote.play(thief, "!")
	await line(THIEF_PANIC)
	close_box()
	await _run_for_it(thief)
	await player_walk_back_to_ellie(ellie)
	await lines(BACK)
	close_box()
	var back := Theft.give_back()
	SilverStory.set_stage("returned")
	await notice(GOT_BACK % int(back.get("cash", 0)))
	await lines(BYE)
	close_box()
	await send_away("Ellie", marker("Station_Front"), PARTY_SPEED, WALK_OFF)
	MapManager.respawn_cast()
	finish()


func _run_for_it(thief: CutsceneActor) -> void:
	var fence := marker("Burglar_Escape")
	var from := thief.global_position
	var path := MapPath.find(map, from, fence)
	var ellie := friend("Ellie")
	var chase := MapPath.find(map, ellie.global_position, fence)
	# He has to get past her first.
	var head_start := MapPath.length(from, path) - MapPath.length(ellie.global_position, chase) + CHASE_GAP
	get_tree().create_timer(maxf(head_start, 0.0) / PANIC).timeout.connect(func() -> void:
		ellie.glide_path(MapPath.trimmed(ellie.global_position, chase, 60.0), CHASE))
	var run := MapPath.trimmed(from, path, 20.0)
	look_at_point(run[-1], MapPath.length(from, run) / PANIC)
	await thief.glide_path(run, PANIC)
	_drop_bag(thief.global_position)
	await _hop_over(thief, thief.global_position + (fence - from).normalized() * 40.0)
	thief.face_position(_bag.global_position)
	await line(THIEF_DROP)
	close_box()
	thief.glide_path([thief.global_position + (fence - from).normalized() * 220.0], PANIC)
	thief.create_tween().tween_property(thief, "modulate:a", 0.0, 0.9)
	while ellie.global_position.distance_to(_bag.global_position) > 80.0:
		await get_tree().process_frame
	await wait(BEAT)
	await ellie.glide_path([_bag.global_position + Vector2(0, 6)], PARTY_SPEED)
	_bag.queue_free()
	await wait(BEAT)
	look_at_point(player.global_position)


func player_walk_back_to_ellie(ellie: CutsceneActor) -> void:
	var at := ellie.global_position
	await ellie.glide_path(MapPath.trimmed(at, MapPath.find(map, at, player.global_position), 30.0), CHASE)
	ellie.face_position(player.global_position)
	player_face_position(ellie.global_position)


func _drop_bag(at: Vector2) -> void:
	_bag = Sprite2D.new()
	_bag.texture = load(BAG_ART)
	_bag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	friend(THIEF).get_parent().add_child(_bag)
	_bag.global_position = at + Vector2(0, 8)


func _hop_over(who: CutsceneActor, to: Vector2) -> void:
	var from := who.global_position
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		who.global_position = from.lerp(to, t) - Vector2(0, sin(t * PI) * HOP_HEIGHT), 0.0, 1.0, HOP_TIME)
	await tween.finished
