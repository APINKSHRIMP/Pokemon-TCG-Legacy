class_name IslandCutscene
extends PartyCutscene
## SOUTHERN ISLAND: Ellie meeting the player off the boat the first time (arrive), and a day's
## fishing off the beach with her and Olly the second (fishing). IslandStory says when.

const ELLIE_NPC := "Ellie On The Island"
const OLLY_NPC := "Olly On The Beach"
const NEAR := 30.0

const ARRIVE := [
	["Ellie", "[NAME]!!! [!]"],
	["Ellie", "You came! I've been here since the first boat. Look at it! Look at the SEA!"],
	["Ellie", "And guess what? They've got their own tournament! It's called the Kahuna Challenge. There are three of them, and I've already beaten Olivia!"],
	["Ellie", "First try. She said I was a natural. I'm not going to bring it up all the time, but I am going to bring it up now."],
	["Ellie", "You sign up at the kiosk in the middle of the island. Then we can do it together! Well, at the same time. I've got a bit of a head start, what with beating Olivia."],
	["Ellie", "Oh, and Alexander's just sent me a photo. It's a crane. He's not even in it."],
]
const FISHING_HELLO := [
	["Olly", "Look who it is! Pull up a bit of beach, mate, I've brought a spare rod."],
	["Ellie", "He's brought four spare rods."],
	["Olly", "I've been told I'm not allowed to talk about cards today. I'm on holiday. From my holiday."],
]
const FISHING_QUIET := [
	["Olly", "...This is it, this. This is all I've ever wanted."],
	["Ellie", "It really is nice. I might even... oh! [!]"],
	["Ellie", "OH! Something's got hold of it!"],
]
const FISHING_CATCH := [
	["Ellie", "It's HUGE! It's looking right at me! Hello! Sorry! Bye!"],
	["Olly", "Every time. Every single time. I've been stood here since seven o'clock and I've caught a boot."],
	["Ellie", "It was a nice boot."],
	["Olly", "It WAS a nice boot."],
	["Olly", "Right, I'm stopping here for the rest of the day. But I've been putting a deck together, [NAME]. All sea, no land. The next time you're over here, I want a go at you."],
]


static func start(map_scene: Node2D, scene: String) -> void:
	var cs := IslandCutscene.new()
	cs.install(map_scene)
	match scene:
		"arrive": cs.run_arrive()
		"fishing": cs.run_fishing()


func run_arrive() -> void:
	MapManager.set_people_visible([ELLIE_NPC], false)
	await wait(1.0)
	var from := marker("Kiosk") + Vector2(-60, 60)
	var here := player.global_position
	var path := MapPath.trimmed(from, MapPath.find(map, from, here), NEAR)
	var ellie := add_friend("Ellie", path[maxi(path.size() - 2, 0)] if path.size() > 1 else from)
	await ellie.glide_path([path[-1]], PARTY_SPEED * 1.6)
	ellie.face_position(here)
	player_face_position(ellie.global_position)
	await lines(ARRIVE)
	close_box()
	GameState.set_flag(IslandStory.MET_ELLIE_FLAG)
	await send_away("Ellie", from, PARTY_SPEED, 240.0)
	MapManager.respawn_cast()
	finish()


func run_fishing() -> void:
	MapManager.set_people_visible([ELLIE_NPC, OLLY_NPC], false)
	var olly := add_friend("Olly", marker("Fishing_Olly"))
	var ellie := add_friend("Ellie", marker("Fishing_Ellie"))
	await player_walk_path(MapPath.find(map, player.global_position, marker("Fishing_Player")))
	olly.face_position(player.global_position)
	ellie.face_position(player.global_position)
	await lines(FISHING_HELLO)
	close_box()
	await go_fishing(["Olly", "Ellie"])
	await wait(2.0)
	await lines(FISHING_QUIET)
	close_box()
	await land_a_fish("Ellie", "130_Gyarados")
	stop_fishing()
	olly.face_position(ellie.global_position)
	await lines(FISHING_CATCH)
	close_box()
	GameState.set_flag(IslandStory.FISHED_FLAG)
	MapManager.respawn_cast()
	finish()
