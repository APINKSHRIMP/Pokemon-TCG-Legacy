class_name HallCommentary
extends Cutscene
## THE ANNOUNCER of a tournament hall (Tournament.INFO): introduces the player to the crowd the first time they walk in,
## and after every match there, won or lost, has a line about how it went, one about the leader and one about who is
## left. Nothing after the last match of all: the prize-giving has the floor then.

const INTRODUCED := "hall_introduced_%s"
const ANNOUNCERS := {"gym": "Announcer", "neo": "Neo Announcer"}
const BEAT := 0.35
const QUICK_TURNS := 8
const LONG_TURNS := 24

const INTRO := {
	"gym": [
		"[!] Hold everything, everybody! Look who's just come through the doors!",
		"We have a NEW CHALLENGER! From just down the road, right here in Celeste Harbour, please welcome... [NAME]!!!",
		"Eight Gym Leaders. One deck. And not a single one of them is going to go easy.",
		"Who will they challenge first? Let's all keep an eye on that!",
	],
	"neo": [
		"[!] One moment please, Port Silver! We've got a new face on the floor!",
		"Some of you will know this one already. The winner of the Gym Challenge over in Celeste Harbour... it's [NAME]!!!",
		"That's one title in the bag. There are eight leaders from Johto here who'd like to make sure it stays at one.",
		"Who's it going to be first? Keep your eyes on the tables!",
	],
}

## How it went: the first list that fits. %s is the leader.
const WON_QUICK := [
	"Well, that was QUICK! I'd only just sat down!",
	"Blink and you missed it, and I know at least four of you blinked!",
	"I hadn't even finished my sandwich! What a win!",
]
const WON_LONG := [
	"What a MARATHON! I think some of you have grown beards!",
	"That one went on and on, and I'd happily have watched it for another hour!",
	"Turn after turn after turn, and nobody in here dared go to the toilet!",
]
const WON := [
	"And that's the match! [NAME] takes it! Big hands, everybody!",
	"That's the last Prize card! [NAME] has WON it!",
	"It's all over at the table, and it's [NAME] who's smiling!",
	"Oh, very nicely played! Give them a round of applause!",
]
const LOST_CLOSE := [
	"Ohhh, SO close! One more turn and that could have gone the other way!",
	"What a finish! There was nothing in it at all. A big hand for both of them!",
]
const LOST_FAR := [
	"Oof. Not much went [NAME]'s way there. It happens to everybody. It happened to me this morning.",
	"Well, somebody's deck stayed in bed today. Shake it off, [NAME]!",
]
const LOST := [
	"And %s holds the table! A good match all the same. Let's hear it for both of them!",
	"That one goes to %s! No shame in it, there's a reason they're up there.",
]

## leader -> [after the player beats them, after they beat the player].
const LEADERS := {
	"gym": {
		"Brock": ["That's Brock's wall knocked flat! He's taking it well. He's already offered to cook somebody dinner.", "You can throw everything you've got at Brock and he'll still be sat there. That's rock for you!"],
		"Misty": ["Misty's not happy! I'd give her a minute. And maybe a bit of space.", "Misty's all smiles. She's just splashed the front row."],
		"Lt. Surge": ["Surge has gone very quiet. I didn't know he could do that!", "Surge is doing a victory lap. Sir. SIR. Please come down off the table."],
		"Erika": ["Erika says it was a lovely match. She also says she was only resting her eyes.", "Beaten by somebody who yawned twice. That's Erika, everyone!"],
		"Koga": ["Koga's vanished in a puff of smoke! ...No, he's behind the curtain. I can see his feet.", "Nobody saw that coming, and with Koga nobody ever does!"],
		"Sabrina": ["Sabrina says she knew she'd lose. She looked a bit surprised for somebody who knew.", "Sabrina told me the score at breakfast. I should've written it down."],
		"Blaine": ["Blaine's out! His moustache is still smoking a bit. Can somebody check on that?", "Too hot to handle! Blaine's going to be telling that one for weeks."],
		"Giovanni": ["", "And that's why nobody likes sitting across from Giovanni. He hasn't even creased his suit."],
	},
	"neo": {
		"Falkner": ["Falkner's wings are clipped! He's blaming the draught in here.", "Falkner swoops off with that one! Mind your hats."],
		"Bugsy": ["Bugsy's already writing it all down in a little notebook. What a good sport!", "Never, ever call him little. Bugsy takes it!"],
		"Whitney": ["Oh no. Oh no, she's going to... yes. She's crying. Has anybody got a tissue?", "Whitney WINS! And she's still crying. They're happy ones, this time."],
		"Morty": ["Morty says he saw it coming. He says that every time.", "It's gone a bit chilly round that table. Morty wins it!"],
		"Chuck": ["Chuck's doing press-ups about it. That's how he copes.", "Chuck wins, and he's just flexed so hard he's lost a button!"],
		"Jasmine": ["Jasmine whispered something. I think it was 'well played'. She's very quiet.", "Quiet as a mouse and hard as steel. Jasmine takes it!"],
		"Pryce": ["Seventy years of playing cards, and Pryce still stood up to shake hands. Lovely.", "You don't outlast Pryce. Plenty have tried. Some of them are grandparents now."],
		"Clair": ["", "Clair says that was never in doubt. Clair says that a lot."],
	},
}

const NEXT := [
	"So who's next? %s, by the look of it... or will they surprise us?",
	"There's still %s waiting. Who will it be? Keep watching!",
	"That leaves plenty to do. My money's on %s being next. I've not actually got any money.",
]
const AGAIN := [
	"Will we see a rematch, or is it off to see %s first? Let's find out!",
	"There's no rush. Shuffle up, take a breath, and maybe try %s for a change?",
]
const ONE_TO_GO := "There's only %s left before the big one!"
const BOSS_LEFT := [
	"And do you know what that means? That's all seven! SEVEN! There's only one chair left with anybody in it!",
	"%s. The last match of them all. I've gone all goosebumpy.",
]
const BOSS_AGAIN := "There's still only %s left to beat. Deep breath, [NAME]. We're all right behind you!"

var _hall: BaseMapScene
var _id := ""


## Tournament_Hall.gd, once its cast is up. `fought`: whoever the player has just come back from playing, or "".
static func begin(map: BaseMapScene, id: String, fought: String) -> void:
	if not Tournament.is_registered(id) or Tournament.is_won(id) or MapManager.cutscene_active:
		return
	if Tournament.of_opponent(fought) == id:
		after_match(map, id, fought, GameState.last_match_won)
	elif not GameState.has_flag(INTRODUCED % id):
		_open(map, id).run_intro()


static func after_match(map: BaseMapScene, id: String, who: String, won: bool) -> void:
	_open(map, id).run_after(who, won)


static func _open(map: BaseMapScene, id: String) -> HallCommentary:
	var cs := HallCommentary.new()
	cs._hall = map
	cs._id = id
	map.add_child(cs)
	return cs


func run_intro() -> void:
	install(_hall)
	GameState.set_flag(INTRODUCED % _id)
	var host := _host()
	await wait(BEAT * 3.0)
	allow_skip()
	await look_at_point(_spot(host), 0.9)
	var lines: Array = INTRO[_id]
	await say(host, lines[0])
	look_back(0.8)
	await say(host, lines[1])
	close_box()
	applause()
	player_face("down")
	await wait(1.1)
	await say(host, lines[2])
	await say(host, lines[3])
	close_box()
	finish()


## Waits for the leader's own last words, any medal and any evolution first.
func run_after(who: String, won: bool) -> void:
	await get_tree().process_frame
	while _hall._medal_screen_busy() or BaseMapScene.medals_waiting() or PokemonEvolution.has_pending():
		await get_tree().process_frame
	install(_hall)
	var host := _host()
	var leader := who.trim_prefix(str(Tournament.INFO[_id]["prefix"]))
	allow_skip()
	applause()
	await wait(0.8)
	await say(host, _how_it_went(leader, won))
	var about: String = LEADERS[_id][leader][0 if won else 1]
	if about != "":
		await say(host, about)
	for line: String in _whats_next(who, won):
		await say(host, line)
	close_box()
	finish()


func _host() -> Dictionary:
	var who: String = ANNOUNCERS[_id]
	var host := speaker_for(who, "npcs")
	for node in MapManager._opponents_container.get_children():
		if str(node.get("npc_name")) == who:
			host["node"] = node
	return host


func _spot(host: Dictionary) -> Vector2:
	return (host["node"] as Node2D).global_position if host.get("node") != null else player.global_position


func _how_it_went(leader: String, won: bool) -> String:
	var turns := GameState.last_match_turns
	var lines := WON
	if won and turns > 0 and turns <= QUICK_TURNS:
		lines = WON_QUICK
	elif won and turns >= LONG_TURNS:
		lines = WON_LONG
	elif not won:
		var left := GameState.last_match_prize_total - GameState.last_match_prizes_taken
		lines = LOST_CLOSE if left <= 1 else (LOST_FAR if GameState.last_match_prizes_taken <= 1 else LOST)
	var line: String = lines.pick_random()
	return line % leader if line.contains("%s") else line


func _whats_next(who: String, won: bool) -> Array:
	var info: Dictionary = Tournament.INFO[_id]
	var prefix := str(info["prefix"])
	var boss := str(info["boss"]).trim_prefix(prefix)
	var left: Array = (info["leaders"] as Array).filter(func(l: String) -> bool: return not Tournament.has_beaten(_id, l))
	if left.is_empty():
		return [BOSS_LEFT[0], BOSS_LEFT[1] % boss] if won else [BOSS_AGAIN % boss]
	if left.size() == 1 and won:
		return [ONE_TO_GO % str(left[0]).trim_prefix(prefix)]
	left.erase(who)
	if left.is_empty():
		return []
	return [str((NEXT if won else AGAIN).pick_random()) % str(left.pick_random()).trim_prefix(prefix)]
