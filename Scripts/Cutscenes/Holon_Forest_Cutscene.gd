class_name HolonForestCutscene
extends ExCutscene
## The forest next to Holon: nobody in it is lost, and nobody can find the way out.

const GROUP := "HOLON — MIRAGE FOREST"
const FOREST := "Holon_Mirage_Forest"
const SCENES := {
	"forest_arrival": {"title": "Arrival — the plane and the cloakroom", "map": FOREST, "region": Travel.HOLON},
	"forest_map": {"title": "The map — which floor are we on?", "map": FOREST, "mark": "Map_Spot", "region": Travel.HOLON, "after": "forest_arrival", "area_wins": 1},
	"forest_string": {"title": "The string — round the Power Tree", "map": FOREST, "mark": "Tree_Front", "region": Travel.HOLON, "after": "forest_map", "area_wins": 4},
	"forest_prints": {"title": "The mud — something with two feet", "map": FOREST, "mark": "Mud_Spot", "region": Travel.HOLON, "after": "forest_string", "area_wins": 8},
	"forest_algernon": {"title": "Algernon — ten minutes away", "map": FOREST, "talk_to": ALGERNON, "region": Travel.HOLON, "after": "forest_arrival", "area_wins": 15},
	"forest_end": {"title": "The edge — they knew all along", "map": FOREST, "mark": "Edge", "region": Travel.HOLON, "after": "forest_algernon", "flag": "ex_mini_forest"},
}

const BESSIE := "Pilot Bessie"
const HOPKIN := "Locker Keeper Hopkin"
const BLANCHE := "Patrol Leader Blanche"
const PERRY := "Scout Perry"
const BIRDIE := "Cub Birdie"
const PATROL := [BLANCHE, PERRY, BIRDIE]
const OLWYN := "Fieldworker Olwyn"
const RAMSAY := "Mud Bather Ramsay"
const ALGERNON := "Nearly There Algernon"
const STROLL := 110.0
const ROW_GAP := 62.0
const HURRY := 160.0
## From where the player stands by the mud.
const ROUND_THE_PUDDLE := [Vector2(10, 22), Vector2(-70, 22), Vector2(-136, 0), Vector2(-136, -92), Vector2(0, -92)]
const STRING_RING := Vector2(258.0, 176.0)
## Where the patrol walks, and where it comes from, stops and goes to, in degrees.
const PATROL_RING := Vector2(250.0, 158.0)
const FROM_WEST := 205.0
const STOPS_AT := 97.0
const TO_EAST := -25.0
const ARC_CORNERS := 12
const STRING_TURNS := 5
const STRING_CORNERS := 64
const STRING_WOBBLE := 9.0
const STRING_WIDTH := 1.0
const STRING_COLOUR := Color("f2e6c4")
const TITLE := "Holon"
## The view goes along the landing strip with the plane, from its far end to where it stops, a bit smaller than usual.
const STRIP_FAR := Vector2(1440.0, 1610.0)
const STRIP_NEAR := Vector2(430.0, 1610.0)
const STRIP_ZOOM := 0.8

const LANDED := [
	[BESSIE, "We're down! Is everybody alright? It's only the two of us. Are YOU alright?"],
	[BESSIE, "You can't land at Holon. The compass goes round and round. So I follow it round until I feel sick, and then I come down."],
	[BESSIE, "It's very nearly always this forest. So somebody built it a runway."],
	[BESSIE, "Holon's out the other side. It's ten minutes. Everybody says that it's ten minutes."],
	[BESSIE, "Go and see Hopkin first. He's in the tree."],
]
const CLOAKROOM := [
	[HOPKIN, "Good [TIME]. Coats, hats and cards, please."],
	[HOPKIN, "I'm sorry, I've got to take the cards. Cards from outside go a bit funny in Holon. Somebody took a Squirtle in last week. It's made of metal now. It's being very brave about it."],
	["", "You hand your cards over. He gives you a ticket. It says \"CARDS (SOME)\"."],
	[HOPKIN, "Third hook, next to the door. You'll want something to play with. These two are from round here, so they're used to it."],
]
const DECKS := {"Groundbreaker": ["EX Legend Maker", "ex12"], "Shadowquake": ["EX Legend Maker", "ex12"]}
const SURE := "%s? It's been in the tree for a while. It's only damp on one side."
const CLOAKROOM_AFTER := [
	[HOPKIN, "One more thing. Nobody in there is lost. They'll all tell you so. Please don't upset them."],
	[HOPKIN, "And if you happen to find the way out, would you come and tell me? I only came in for a walk."],
]
const RULES := "In Holon, you can only play with cards from Holon's own sets, from EX Delta Species to EX Dragon Frontiers, and with basic Energy.\nYour other cards are safe in the tree."

const MAP_ONE := [
	[BLANCHE, "[!] You there! Are you lost? WE aren't lost."],
	[PERRY, "We're a bit lost."],
	[BLANCHE, "We're having a WALK, Perry. I've got the map. It came with the invitation."],
	["", "She unfolds it. It's a very good map. There's a café on it, and a car park, and a whole floor of curtains."],
	[PERRY, "Miss? I think that's a shop."],
	[BLANCHE, "It's a map of Holon. It says so on the front. H, O, L..."],
	[BIRDIE, "It says \"HOLIDAY SALE\". Your thumb's on it."],
]
const MAP_TWO := [
	["", "She moves her thumb."],
	[BLANCHE, "..."],
	[BLANCHE, "So we're in Gardening."],
	[PERRY, "We've been in Gardening since Sunday."],
	[BIRDIE, "I want to go to Toys."],
	[BLANCHE, "Toys is on the second floor, Birdie. We'll go up as soon as we've found the stairs."],
	[BLANCHE, "Here. These fell out of it. I thought that they were vouchers."],
]
const MAP_CARDS := ["ex12-75", "ex12-73"]
const MAP_NOTICE := "You received Giant Stump and Fieldworker. They aren't valid on curtains."

const STRING_ONE := [
	[OLWYN, "Mind the string."],
	["", "There's a string on the path. It goes round the tree. It goes round the tree quite a lot."],
]
const STRING_TWO := [
	[BLANCHE, "[!] A string! Somebody's been here before us, and they've left a STRING! If we follow it, it'll take us straight out!"],
	[PERRY, "I'm holding the string, Miss."],
	[BLANCHE, "Well done, Perry! Don't let go of it!"],
]
const STRING_THREE := [
	[BLANCHE, "Look! There's TWO strings now! We must be getting close!"],
	[OLWYN, "It was four when I had my breakfast. It's eleven now."],
	[BLANCHE, "Eleven people have come this way? It's practically a road!"],
	[BIRDIE, "I've got the other end."],
	[BLANCHE, "..."],
	[BLANCHE, "Birdie. How long have you had the other end?"],
	[BIRDIE, "Since we started. I thought that it was a game. I thought that I was winning."],
	[OLWYN, "I don't mind. The tree's never looked so safe."],
	[PERRY, "These were on the string. They've been round eleven times. They're a bit dizzy."],
]
const STRING_CARDS := ["ex12-82", "ex12-82"]
const STRING_NOTICE := "You received 2 React Energy. There's a knot in one of them."

const PRINTS_ONE := [
	[RAMSAY, "Shh! Don't move. Look at the mud."],
	["", "There are footprints in it. They go round the puddle, and round again."],
	[RAMSAY, "Something's been here in the night. It's big. It's got two feet. It walks round my puddle, it stops, and it has a think."],
	[PERRY, "I've done a badge in tracks! I'll follow them!"],
]
const PRINTS_TWO := [
	[PERRY, "They're fresh! It came out of your tree!"],
	[RAMSAY, "It's been in my TREE?"],
	[PERRY, "It put a mug down here. And then it went round again, and it stopped just... there."],
	["", "Perry points at Ramsay's feet. Ramsay looks at his feet. They're in slippers. The slippers are full of mud."],
	[RAMSAY, "..."],
	[RAMSAY, "It's had my SLIPPERS on!"],
	[RAMSAY, "It took them off me, it went for a walk, and it put them back! I never felt a thing!"],
	[PERRY, "It's still very close, I think."],
	[RAMSAY, "Take these. They're the only things that it's left me. They were in my pocket."],
]
const PRINTS_CARDS := ["ex12-11", "ex12-54"]
const PRINTS_NOTICE := "You received Muk and Grimer. They'd rather not say what they've seen."

const NEARLY_ONE := [
	[ALGERNON, "[!] Hello! Come and sit down. I'm Algernon. I'm not lost, you know. I'm nearly there."],
	[ALGERNON, "I set off on Tuesday. A lady told me that it was ten minutes. So I thought, I've got time for a tea."],
	[ALGERNON, "Then it was dark, so I put the tent up. Then it was Wednesday. It's been ten minutes the whole time."],
]
const NEARLY_TWO := [
	["", "Just down the path, the grass is humming. There's a road. Somebody's got a radio on."],
	[ALGERNON, "What are you looking at? Is there something behind me? Don't say. I've got a stiff neck. I'll see it when I see it."],
	[ALGERNON, "It's the best bit, you know, being nearly there. When you ARE there, somebody asks you to carry something upstairs."],
	[ALGERNON, "Have a game with me when you're ready. If you win, you can go on ahead and tell them to put the kettle on."],
]

const EDGE_ONE := [
	["", "The trees stop. The grass is humming. There's a road, and it goes to Holon."],
	[ALGERNON, "Well, there it is. It was forty steps. I went back and counted them."],
	[BLANCHE, "And here's the way out, EXACTLY where I said it was!"],
	[PERRY, "You said that it was behind the curtains."],
	[BIRDIE, "I said that it was by the grass that hums."],
	[BLANCHE, "Did you? You've got to speak UP, Birdie."],
	["", "Birdie has a biscuit."],
]
const EDGE_TWO := [
	[HOPKIN, "[!] Sir! SIR! Your umbrella!"],
	[ALGERNON, "Ah. I said that I'd be ten minutes."],
	[HOPKIN, "You did, sir. I've kept the hook warm."],
	[HOPKIN, "...Is that the way out? Just there? I came in for a walk. That was four years ago."],
	[ALGERNON, "Are you going to go?"],
	[HOPKIN, "I can't go NOW. I've got people's coats."],
]
const EDGE_THREE := [
	[ALGERNON, "I'll stay here for a bit, too. There's no hurry, now that I know where it is."],
	[ALGERNON, "You go on. Have these. I was saving them for when I got there."],
]
const EDGE_CARDS := ["ex12-9", "ex12-88"]
const EDGE_NOTICE := "You received Machamp and Mew ex! They're warm. He'd been sitting on them."


func run_forest_arrival() -> void:
	take_over([BESSIE])
	player.visible = false
	player.global_position = marker("Plane_Arrival")
	await fade_out(0.01)
	await title_card(TITLE, 72)
	await _plane_comes_in()
	player.visible = true
	add_person(BESSIE, marker("Pilot"), "right")
	player_face("left")
	await fade_in()
	await talk(LANDED)
	call_on(HOPKIN, marker("Locker"))
	await go_to(HOPKIN)
	await talk(CLOAKROOM)
	var deck := await pick_deck(DECKS, HOPKIN, SURE)
	await give_deck(DECKS[deck][0], deck)
	await talk(CLOAKROOM_AFTER)
	await notice(RULES)
	end("forest_arrival")


## The landing strip, with the blue plane coming down on it. Behind a black sheet before and after.
func _plane_comes_in() -> void:
	var view: Camera2D = player.camera
	var zoom := view.zoom
	view.zoom *= STRIP_ZOOM
	var from: Vector2 = player.camera_middle(player.global_position)
	view.offset = player.camera_middle(STRIP_FAR) - from
	fade_in()
	var along := player.create_tween()
	along.tween_property(view, "offset", player.camera_middle(STRIP_NEAR) - from, LeaguePlane.LANDING_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await map.land()
	await fade_out()
	view.zoom = zoom
	view.offset = Vector2.ZERO


func run_forest_map() -> void:
	take_over(PATROL)
	add_person(BLANCHE, marker("g1"), "up")
	add_person(PERRY, marker("g2"), "up")
	add_person(BIRDIE, marker("g3"), "left")
	await come_to(marker("Map_Spot"), marker("g1"))
	await talk(MAP_ONE)
	await wait(0.8)
	await talk(MAP_TWO)
	await give_cards(MAP_CARDS, MAP_NOTICE)
	end("forest_map")


func run_forest_string() -> void:
	var spot := marker("Tree_Front")
	take_over(PATROL)
	_wind_the_string()
	call_on(OLWYN, marker("w1"))
	await come_to(spot, marker("w1"))
	friend(OLWYN).face_position(spot)
	await talk(STRING_ONE)
	await _walk_in_a_row(FROM_WEST, STOPS_AT)
	await talk(STRING_TWO)
	await _walk_in_a_row(STOPS_AT, TO_EAST)
	_hide_the_patrol()
	await wait(0.6)
	await _walk_in_a_row(FROM_WEST, STOPS_AT)
	await talk(STRING_THREE)
	await give_cards(STRING_CARDS, STRING_NOTICE)
	end("forest_string")


## Round the tree on the path, again and again, and never quite in the same place.
func _wind_the_string() -> void:
	var string := Line2D.new()
	string.width = STRING_WIDTH
	string.default_color = STRING_COLOUR
	for i in STRING_TURNS * STRING_CORNERS:
		var wobble := randf_range(-STRING_WOBBLE, STRING_WOBBLE)
		string.add_point(marker("Power_Tree_Middle") + Vector2.from_angle(TAU * i / STRING_CORNERS) * (STRING_RING + Vector2(wobble, wobble)))
	map.add_child(string)
	map.move_child(string, MapManager._opponents_container.get_index())
	tree_exited.connect(string.queue_free)


## The patrol, one behind the other, and Birdie at the end.
func _walk_in_a_row(from: float, to: float) -> void:
	var way := range(ARC_CORNERS + 1).map(func(i: int) -> Vector2:
		return marker("Power_Tree_Middle") + Vector2.from_angle(deg_to_rad(lerpf(from, to, float(i) / ARC_CORNERS))) * PATROL_RING)
	for i in PATROL.size():
		if friend(PATROL[i]) == null:
			add_person(PATROL[i], way[0])
			friend(PATROL[i]).visible = false
		_follow(friend(PATROL[i]), way, ROW_GAP * i)
	while _busy > 0:
		player_face_position(friend(BLANCHE).global_position)
		await player.get_tree().physics_frame
	for who: String in PATROL:
		friend(who).face_position(player.global_position)


## `behind`: how many pixels after the first one this one sets off, and stops.
func _follow(actor: CutsceneActor, way: Array, behind: float) -> void:
	_busy += 1
	if not actor.visible:
		await wait(behind / STROLL)
		actor.visible = true
		actor.global_position = way[0]
	await actor.glide_path(MapPath.trimmed(actor.global_position, way, behind), STROLL)
	_busy -= 1


func _hide_the_patrol() -> void:
	for who: String in PATROL:
		friend(who).visible = false


func run_forest_prints() -> void:
	var spot := marker("Mud_Spot")
	take_over([PERRY])
	call_on(RAMSAY, marker("w5"), "left")
	add_person(PERRY, spot + Vector2(120, 14), "left")
	await come_to(spot, marker("Puddle"))
	await walk_person(PERRY, spot + Vector2(34, 14), STROLL)
	friend(RAMSAY).face("left")
	await talk(PRINTS_ONE)
	await friend(PERRY).glide_path(ROUND_THE_PUDDLE.map(func(at: Vector2) -> Vector2: return spot + at), HURRY)
	await walk_person(PERRY, friend(RAMSAY).global_position + Vector2(-26, 6), HURRY)
	friend(PERRY).face("right")
	player_face_position(friend(RAMSAY).global_position)
	await talk(PRINTS_TWO)
	await give_cards(PRINTS_CARDS, PRINTS_NOTICE)
	end("forest_prints")


func run_forest_algernon() -> void:
	await talk(NEARLY_ONE + NEARLY_TWO)
	end("forest_algernon")


func run_forest_end() -> void:
	var edge := marker("Edge")
	take_over(PATROL + [ALGERNON, HOPKIN])
	add_person(ALGERNON, edge + Vector2(-30, 10), "right")
	add_person(BLANCHE, edge + Vector2(34, -16), "left")
	add_person(PERRY, edge + Vector2(60, -2), "left")
	add_person(BIRDIE, edge + Vector2(38, 16), "left")
	await come_to(edge, marker("Way_On"))
	await talk(EDGE_ONE)
	add_person(HOPKIN, edge + Vector2(-190, 34), "right")
	player_face("left")
	friend(ALGERNON).face("left")
	await line(EDGE_TWO[0])
	close_box()
	await walk_person(HOPKIN, edge + Vector2(-58, 12), HURRY)
	await talk(EDGE_TWO.slice(1))
	friend(ALGERNON).face_position(edge)
	await talk(EDGE_THREE)
	await give_cards(EDGE_CARDS, EDGE_NOTICE)
	end("forest_end")
