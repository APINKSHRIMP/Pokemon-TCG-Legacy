class_name FishShopStaffCutscene
extends Cutscene

# ============================================================
# FISH SHOP -- OLLY HIRES TWO, ALEXANDER QUITS (day 9 onwards)
# ============================================================
# The first visit once the Gym Plaza is open. Olly introduces Coral and Finn, and Alexander
# hands in his notice to become a professional card player.
#
# DONE_FLAG puts Coral and Finn behind the counter for good (Characters/Fish_Shop.json).
# ============================================================

const DONE_FLAG := "fish_new_staff"
const FROM_DATE := 9

const OLLY := {"name": "Olly", "sprite": "1Olly_Jeans_Bag", "colour": "aqua"}
const ALEXANDER := {"name": "Alexander", "sprite": "1Alexander", "colour": "light_blue"}
const CORAL := {"name": "Coral", "sprite": "Camper_F", "colour": "green"}
const FINN := {"name": "Finn", "sprite": "TrialGuide_M", "colour": "green"}

## How far each stands from the counter's middle.
const CORAL_X := -26.0
const FINN_X := 26.0
const ALEXANDER_BACK := 34.0
const FEET := 13.5
const HEAD := 9.5
const WALK := 70.0

const OPENING := "[NAME]! Perfect timing! Come and meet the new recruits!"
const OLLY_NEWS := [
	"I've been run off my feet! Between the shop, the fish and the cards I haven't slept since Tuesday, so I've hired some help.",
	"This is Coral, and this is Finn. They'll be running the counter from now on!",
]
const CORAL_HELLO := "Hiya! I can tell you the name of every fish in this room. I can't tell you the price of anything yet."
const FINN_HELLO := "Hey. I'm Finn. Yes, that's my real name. Yes, it helped with the interview."
const ALEX_QUITS := [
	"And I'm leaving! I've decided to turn professional.",
	"I ran the numbers. If I win the Gym Hero Challenge, and then every other tournament after it, I'll never need a job again.",
]
const OLLY_ASKS := "[?]And if you don't win?"
const ALEX_SURE := "I hadn't made a column for that."
const OLLY_WARM := [
	"You only took the job to help me out in the first place, mate. Go for it! You can always come back and fill in for a shift.",
	"That goes for me too, by the way. I've put my name down as well. And so has Ellie!",
]
const ALEX_BYE := "Then I'll see you both at the final. [NAME], do try and make it a close one."
const OLLY_BYE := "He's going to be unbearable if he wins. Right, shout if you need anything, these two will look after you!"


static func should_run() -> bool:
	return GameState.get_date() >= FROM_DATE and GameState.has_flag(GameState.FISH_SHOP_INTRO_FLAG) \
		and not GameState.has_flag(DONE_FLAG) and GameState.get_time() != "Bedtime"


func run() -> void:
	var desk := zone_rect("DeskBottom", Rect2())
	if desk.size == Vector2.ZERO:
		desk = zone_rect("Desk", FishShopIntroCutscene.FALLBACK_DESK)
	var centre := desk.get_center().x
	var behind := desk.position.y - FEET
	var in_front := desk.end.y + HEAD
	for node in get_tree().get_nodes_in_group("npcs"):
		if "npc_name" in node and FishShopDialogue.is_keeper(str(node.npc_name)):
			(node as Node2D).visible = false

	var coral := spawn("Coral", CORAL["sprite"], Vector2(centre + CORAL_X, behind), "down")
	var finn := spawn("Finn", FINN["sprite"], Vector2(centre + FINN_X, behind), "down")
	var olly := spawn("Olly", OLLY["sprite"], Vector2(centre, behind), "down")
	var alex := spawn("Alexander", ALEXANDER["sprite"], Vector2(centre + ALEXANDER_BACK, in_front), "left")
	var olly_says := _speaker(OLLY, olly)
	var alex_says := _speaker(ALEXANDER, alex)

	await wait(0.6)
	await SpeechEmote.play(olly, "!")
	await say(olly_says, OPENING)
	close_box()
	if player != null:
		await player_walk_path([Vector2(centre, player.global_position.y), Vector2(centre, in_front)], WALK)
	player_face("up")
	await say_all(olly_says, OLLY_NEWS)
	player_face("up")
	await say(_speaker(CORAL, coral), CORAL_HELLO)
	await say(_speaker(FINN, finn), FINN_HELLO)
	player_face("right")
	await say_all(alex_says, ALEX_QUITS)
	alex.face("up")
	await say(olly_says, OLLY_ASKS)
	await say(alex_says, ALEX_SURE)
	player_face("up")
	await say_all(olly_says, OLLY_WARM)
	alex.face("left")
	player_face("right")
	await say(alex_says, ALEX_BYE)
	close_box()
	var door_y: float = _spawn_y(in_front)
	await alex.glide_to(Vector2(centre + ALEXANDER_BACK, door_y), WALK, "down")
	alex.visible = false
	player_face("up")
	await say(olly_says, OLLY_BYE)
	close_box()
	await fade_out()
	GameState.set_flag(DONE_FLAG)
	olly.visible = false
	coral.visible = false
	finn.visible = false
	MapManager.respawn_cast()
	await fade_in()
	finish()


func _speaker(who: Dictionary, node: Node2D) -> Dictionary:
	var out := who.duplicate()
	out["node"] = node
	return out


## Off the bottom of the shop floor, by the door the player came in through.
func _spawn_y(fallback: float) -> float:
	var door := map.find_child("DoorArea_CelesteHarbour", true, false) as Node2D
	return door.global_position.y if door != null else fallback + 200.0
