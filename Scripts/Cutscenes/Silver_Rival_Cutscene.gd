class_name SilverRivalCutscene
extends PartyCutscene
## SILVER, twice: he walks into the player and wants a match (silver), and a few days later he has
## something to say to his dad at the tower and doesn't want to go on his own (tower).

const SILVER := "Silver"
const GIOVANNI := "Giovanni"
const STAGE_KEY := "silver_rival_stage"
const RESULT_KEY := "silver_rival_result"
const BATTLE := "battle"
const STRIDE := 130.0
const WALK_OFF := 260.0

const BUMP := [
	[SILVER, "Oi! Watch where you're going! [!]"],
	[SILVER, "You walked into ME. I was standing still. Quickly."],
	[SILVER, "...You. Which way's the tower? The big one. I'm not going up it. I just want to know where it is."],
	[SILVER, "Why? None of your business, that's why. Nobody's up there. Forget I asked."],
	[SILVER, "Are those cards? Right. One game. I've got some time to waste, and you look easy."],
]
const RESULT := {
	"won": "Tch. My hand was rubbish. And it's windy. I'd have won that indoors.",
	"lost": "Thought so. ...You weren't THAT bad. Don't tell anybody I said that.",
}
const LEAVING := [
	[SILVER, "So the tower's over that way, is it? Past the shops? Good. I'm not going today. I've got things to do. Important ones."],
	[SILVER, "...This is the wrong way. I KNOW it's the wrong way. I'm taking the long way round."],
]

const WAITING := [
	[SILVER, "You. Good. You were going to the tower."],
	[SILVER, "Yes you were. You were about to. So I might as well walk with you, since we're both going. It's not like I NEED anybody to come with me."],
]
const ON_THE_PHONE := [
	[GIOVANNI, "No. No, I'm not. I haven't been in it for three years. No, I can't give you your money back. Because it was a RAFFLE, and you didn't WIN. Goodbye."],
	[GIOVANNI, "That's the fourth one today. \"Are you Team Rocket?\" I'm in property. I've got a lanyard."],
]
const FATHER_AND_SON := [
	[GIOVANNI, "[!] ...Silver."],
	[SILVER, "Don't make it weird."],
	[SILVER, "You told me you were the best in the world. You said it every single day. And then you lost to some kid and you just LEFT."],
	[GIOVANNI, "Yes."],
	[SILVER, "\"Yes\"? Is that it?!"],
	[GIOVANNI, "I was embarrassed. I should have come home, and I didn't. That was wrong of me, and I'm sorry."],
]
const WHAT_DECK := [
	[SILVER, "...What deck are you using?"],
	[GIOVANNI, "Nidoqueen. It's always Nidoqueen. And you?"],
	[SILVER, "Sneasel. And a Feraligatr. I'm not telling you the rest."],
	[GIOVANNI, "[NAME], would you mind keeping an eye on things? You've beaten me before, so I know you'll be fair. Heads, and I'll go first. ...Oh, look at that. Heads."],
	[SILVER, "That coin's got two heads! I SAW it! We're using mine!"],
	[GIOVANNI, "...This one's got two tails."],
	[SILVER, "Where do you think I learned it?!"],
]
const REFEREE := "You flipped a normal coin for them. They both looked very disappointed."
const AFTER_THE_GAME := [
	[SILVER, "That was a draw."],
	[GIOVANNI, "It was not a draw."],
	[SILVER, "You answered your PHONE in the middle of it! That's a forfeit!"],
	[GIOVANNI, "\"Are you Team Rocket?\" That's five today."],
]
const HANDSHAKE := "They shook hands. It went on for slightly too long."
const NEXT_WEEK := [
	[GIOVANNI, "Same time next week?"],
	[SILVER, "Whatever."],
	[SILVER, "...Thanks for going that way anyway, [NAME]."],
]
const ABOUT_MEWTWO := [
	[GIOVANNI, "That storm over Celeste Harbour. I gather you met the cause of it. I'm afraid that was my doing."],
	[GIOVANNI, "I only wanted to invite Mewtwo to the Gym Challenge! I sent a proper invitation. And the haulage people at Bakushin went and put it in a CRATE."],
	[GIOVANNI, "I've written a letter to say sorry. I just don't know where you'd post it."],
]
const PROUD := [
	[GIOVANNI, "Two tails. Did you see that? He made that coin himself. ...That's my boy."],
]


static func start(map_scene: Node2D, id: String) -> void:
	var cs := SilverRivalCutscene.new()
	cs.install(map_scene)
	cs.call("run_" + id)


static func back_from_match() -> bool:
	return GameState.progress.get(STAGE_KEY, "") == BATTLE


func run_silver() -> void:
	var here := player.global_position
	var from := here + Vector2(190 if here.x < marker("Silver_Meet").x else -190, 0)
	var silver := add_person(SILVER, MapPath.find(map, here, from)[-1])
	await silver.glide_path(MapPath.trimmed(silver.global_position, MapPath.find(map, silver.global_position, here), 22.0), STRIDE)
	silver.face_position(here)
	player_face_position(silver.global_position)
	await lines(BUMP)
	close_box()
	var entry := CharacterSchedule.find_opponent(SilverStory.CITY, SILVER, GameState.get_date(),
			GameState.get_time(), MapManager.evaluate_condition)
	GameState.progress.erase(RESULT_KEY)
	GameState.progress[STAGE_KEY] = BATTLE
	GameState.save_current_location(map.get_scene_path(), player.position)
	MapManager.start_forced_battle(entry, {
		"result_key": RESULT_KEY,
		"first_win_text": RESULT["won"],
		"rematch_win_text": RESULT["won"],
		"loss_text": RESULT["lost"],
	})


## Back from the match.
func run_silver_after() -> void:
	var here := player.global_position
	var silver := add_person(SILVER, MapPath.find(map, here, here + Vector2(26, 0))[-1])
	silver.face_position(here)
	player_face_position(silver.global_position)
	while MatchTransition.is_returning():
		await get_tree().process_frame
	await wait(BEAT * 2.0)
	await line(LEAVING[0])
	close_box()
	GameState.progress.erase(STAGE_KEY)
	SilverDays.done("silver")
	await silver.glide_path(MapPath.trimmed(silver.global_position,
			MapPath.find(map, silver.global_position, marker("Hotel_Front")), 0.0).slice(0, 1), PARTY_SPEED)
	silver.face_position(player.global_position)
	await line(LEAVING[1])
	close_box()
	await send_away(SILVER, marker("Station_Front"), STRIDE, WALK_OFF)
	finish()


func run_tower() -> void:
	MapManager.set_people_visible(["Silver In The City"], false)
	var silver := add_person(SILVER, marker("Silver_Meet"))
	var from := player.global_position
	await player_walk_path(MapPath.trimmed(from, MapPath.find(map, from, silver.global_position), 34.0))
	silver.face_position(player.global_position)
	player_face_position(silver.global_position)
	await lines(WAITING)
	close_box()
	await fade_out()
	var tower := marker("Tower_Front")
	player.global_position = tower + Vector2(-34, 34)
	silver.global_position = tower + Vector2(0, 40)
	var giovanni := add_person(GIOVANNI, tower + Vector2(0, -6), "right")
	silver.face("up")
	player_face("up")
	await fade_in()
	await wait(0.6)
	await lines(ON_THE_PHONE)
	close_box()
	giovanni.face("down")
	await SpeechEmote.play(giovanni, "!")
	await lines(FATHER_AND_SON)
	close_box()
	await wait(2.6)
	await lines(WHAT_DECK)
	await say({}, REFEREE)
	close_box()
	await fade_out()
	await wait(0.8)
	await fade_in()
	await lines(AFTER_THE_GAME)
	close_box()
	await silver.glide_path([tower + Vector2(0, 16)], 40.0)
	await wait(1.6)
	await say({}, HANDSHAKE)
	close_box()
	await wait(1.4)
	await lines(NEXT_WEEK)
	close_box()
	SilverDays.done("tower")
	await send_away(SILVER, marker("Silver_Meet"), STRIDE, WALK_OFF)
	giovanni.face_position(player.global_position)
	player_face_position(giovanni.global_position)
	if GameState.has_flag(GameState.MEWTWO_VANISHED_FLAG):
		await lines(ABOUT_MEWTWO)
	await lines(PROUD)
	close_box()
	await send_away(GIOVANNI, marker("Hotel_Front"), PARTY_SPEED, WALK_OFF)
	MapManager.respawn_cast()
	finish()
