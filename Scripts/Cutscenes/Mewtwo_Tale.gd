class_name MewtwoTale
extends PartyCutscene
## Telling a friend about the night in the windmill, once each: the player is asked the next time they
## talk to one of them (MapManager._on_player_npc_interact), and a phone call to one always gets it
## (PhoneContacts.reply).

const TOLD_FLAG := "told_mewtwo_%s"
const ASK := "Tell %s about Mewtwo?"
const WON := "[WON]"

const LINES := {
	"Olly": [
		"A Mewtwo? In the windmill? [!]",
		"...What did it weigh?",
		"You didn't weigh it? You had a legendary Pokémon stood right in front of you and you didn't think, \"I bet that's a big one\"?",
		WON,
		"Did it look hungry? I've got some of the good bait in the back. I'm just saying, if you see it again.",
	],
	"Ellie": [
		"You met MEWTWO?! The actual Mewtwo?! [!]",
		"I believe you. Of course I believe you! Why would you make that up? Was it nice? Did it have a nice voice?",
		WON,
		"It was all on its own in there, wasn't it? All that time, and it just wanted a game. I'm so glad it was you who found it.",
		"I hope it's got somebody to play with, wherever it's gone.",
	],
	"Alexander": [
		"So let me get this straight. Two metres of psychic Pokémon. Playing cards. In a windmill.",
		"[NAME], you've been getting a lot of late nights recently...",
		"...What deck? [?]",
		"No, hang on, that's exactly what a Mewtwo would play. You couldn't have made that up. You'd have given it something flashier.",
		WON,
		"Did it shuffle with its hands or with its mind? Because if it's with its mind then I've got some questions about the rules.",
	],
}
const RESULT := {
	"Olly": {"won": "And you BEAT it? Mate. I lost to a kid with a Magikarp last week.",
		"lost": "And it beat you? I wouldn't lose any sleep over it. It can read minds. That's like fishing with a map."},
	"Ellie": {"won": "And you WON?! I'm going to need to sit down. I am sitting down. I'm going to need to lie down.",
		"lost": "And you lost? To MEWTWO? That's the best loss anyone's ever had!"},
	"Alexander": {"won": "And you won. Naturally. I'd say I was jealous, but I'm trying very hard not to be that person any more. I'm a bit jealous.",
		"lost": "And you lost? Good. I mean, not good. It's just nice to know that somebody can."},
}

static var _said_no_on := {}


static func due(who: String) -> bool:
	return LINES.has(who) and GameState.has_flag(GameState.MEWTWO_VANISHED_FLAG) and not GameState.has_flag(TOLD_FLAG % who)


## The friend this is, when there's something to tell them and they haven't been asked about it today.
static func listener(npc: Node) -> String:
	if SecondPlayer.is_active():
		return ""
	for who: String in LINES:
		if due(who) and _said_no_on.get(who, -1) != GameState.get_date() \
				and PhoneContacts.is_them(who, str(npc.npc_name), str(npc.friendly_name)):
			return who
	return ""


## Their side of it, and they've been told.
static func tell(who: String) -> Array:
	GameState.set_flag(TOLD_FLAG % who)
	var result: String = RESULT[who]["won" if GameState.progress.get(GameState.MEWTWO_RESULT_KEY, "") == "won" else "lost"]
	return LINES[who].map(func(text: String) -> String: return result if text == WON else text)


## `otherwise` is the conversation they'd have had without this.
static func start(who: String, npc: Node, otherwise: Callable) -> void:
	var cs := MewtwoTale.new()
	cs.install(MapManager._player.get_parent())
	cs._cast[who] = npc
	await cs.run(who, otherwise)
	if is_instance_valid(npc):
		npc.resume_movement()


func run(who: String, otherwise: Callable) -> void:
	var yes := await ask({}, ASK % who)
	if yes:
		for text: String in tell(who):
			await line([who, text])
	else:
		_said_no_on[who] = GameState.get_date()
	close_box()
	finish()
	if not yes:
		otherwise.call()
