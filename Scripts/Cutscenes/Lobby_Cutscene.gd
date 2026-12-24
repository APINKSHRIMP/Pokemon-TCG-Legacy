class_name LobbyCutscene
extends PartyCutscene
## Mum and Dad at the hotel desk, playing detective (SilverDays.SCENES "lobby_*"), the party when
## the bag comes back, and the morning Mr Smiht owns up.

const SMIHT := "Mr Smiht"
const TREVOR := "Trevor"
const SMIHT_NPC := "Mr Smiht"
const DESK_GAP := Vector2(0, 40)

const TALKS := {
	"lobby_1": [
		["Dad", "[!] There you are, champ! Have the police rung you yet? They haven't rung here. I've been sat next to the phone since breakfast."],
		["Mum", "I've already questioned two of the guests. One of them cried."],
		["Dad", "That was the postman, love."],
		["Mum", "Well, he was being very suspicious for a postman."],
		["Mum", "Your friends popped in, by the way. They're all having their tea at the restaurant tonight, so don't you be late. Olly's ordering."],
	],
	"lobby_2": [
		["Mum", "[NAME]! Come here. Closer. Don't look round. There's a man staying with us called Mr Smiht."],
		["Dad", "He's a tourist."],
		["Mum", "He came up to the desk this morning and asked if we had any lost property. So I said, what is it you've lost? And he said \"never mind\", and he RAN."],
		["Dad", "He did say thank you first."],
		["Mum", "I don't like it. I don't like it at all. ...Oh, and Alexander's gone down to the docks to meet somebody. He'd ironed his shirt!"],
	],
	"lobby_3": [
		["Dad", "[!] Stop! Don't step there! That's evidence!"],
		["Mum", "He's bought himself a magnifying glass."],
		["Dad", "Somebody came through here in the night, [NAME], and they were in a hurry. Because they dropped THIS."],
		["Dad", "...It's a biscuit."],
		["Mum", "It's YOUR biscuit. You were eating them in bed."],
		["Mum", "Ellie and Olly are down at the rock pools. Go and get some sea air, love, before he starts dusting you for fingerprints."],
	],
	"lobby_4": [
		["Mum", "I asked Mr Smiht what he does for a living."],
		["Dad", "Ooh. And?"],
		["Mum", "\"Tooris.\""],
		["Dad", "Is that a job?"],
		["Mum", "So I said, oh, how lovely, where have you been? And he looked at the wall for ages, and then he said \"about\"."],
		["Dad", "He makes his own bed, mind you. He does the corners and everything."],
	],
	"lobby_6": [
		["Mum", "Mr Smiht's bed hasn't been slept in."],
		["Dad", "How can you tell?"],
		["Mum", "Because it's too neat! Nobody who's slept in a bed can make it that neat. And he's folded all his towels into a swan."],
		["Dad", "It's a very good swan."],
		["Mum", "I'm KEEPING the swan. I'm just saying that I don't trust it."],
	],
	"lobby_7": [
		["Mum", "That nice Bill's going home today. Has he got a coat? It's cold in Goldenrod."],
		["Dad", "He's got a coat. I don't think he knows which way round it goes."],
		["Mum", "Alexander's taken him down to the station. Go and wave him off, love. And do something about that coat."],
	],
	"lobby_8": [
		["Mum", "Mr Giovanni's had a visitor! A lad with red hair. He wouldn't sign the book. He just stood there and glared at my pot plant."],
		["Dad", "Giovanni's stayed with us for years. Lovely man. Tips well. Always has the window table."],
		["Mum", "I said to him, is that your son? And he said he was hoping to find out."],
		["Dad", "He's gone for a walk up to the tower. He goes there when he's got something to say and nobody to say it to."],
	],
}

const PARTY := [
	["Mum", "SURPRISE! Well, not surprise, you live here. But look! I've done sausage rolls!"],
	["Ellie", "[NAME]! He'd put my cards in ORDER! By EVOLUTION! They've never been so neat! I don't know whether to be angry!"],
	["Mum", "Black cap, you said? About this tall? Runs like he's sorry? It was HIM! It was Mr Smiht! I KNEW it! Didn't I say?"],
	["Dad", "You did say, love. You also said it was the postman."],
	["Mum", "And the milkman, and Cornelius. I only had to be right ONCE."],
	["Olly", "I still can't believe I missed it. I was in the queue for a bacon roll."],
	["Alexander", "I made a list of everything that was in the bag so we could check it. There's nothing missing. There's one thing extra, though. He's put in a packet of mints."],
	["Ellie", "...It's got \"sorry\" written on it."],
	["Dad", "Well then! Everybody got a drink? To the bag!"],
	["Olly", "To the bag!"],
	["Ellie", "To the BAG!"],
	["Alexander", "To the bag. And the mints."],
]

const OWNING_UP := [
	["Mum", "Good [TIME], Mr Smiht."],
	[SMIHT, "I'm not Mr Smiht. I'm not even a tooris. It was me. I took the bag."],
	["Mum", "I know, love."],
	[SMIHT, "You KNOW? [!]"],
	["Mum", "I've known since the swan."],
	[SMIHT, "It was an accident! I had a black bag, and they had a black bag. I got off the train, and I opened it up, and it was full of Eevees!"],
	[SMIHT, "I wanted to bring it straight back. But by the morning there was a drawing of me in every window in town. And I couldn't get changed, because all my clothes were in the OTHER bag. So I bought this shirt. The moustache was free."],
	["Dad", "Hang on a minute. [?]"],
	["Dad", "A black bag? Off that train?"],
]
const LOST_PROPERTY := [
	["Dad", "This one? It's been behind the desk since the first night! Olly handed it in. We were wondering when somebody would come and ask for it."],
	[SMIHT, "I DID ask for it. She said \"what is it you've lost?\", and I panicked."],
	["Dad", "Let's have a look, then. One pair of pyjamas. One toothbrush. And a book. \"How To Run A Shop\"."],
	[SMIHT, "I left Team Rocket ages ago. I was no good at it. I kept saying sorry. I just want a little shop. One with a bell on the door."],
	["Mum", "...What's your real name, love?"],
	[TREVOR, "Trevor."],
	["Mum", "Well, Trevor. You've upset my [NAME]. You've upset Ellie, although by the sounds of it she upset you right back. And you've made my husband buy a magnifying glass."],
	["Mum", "So you can do the washing up. ALL of it. And then I'm making you a packed lunch, because there's nothing of you."],
	[TREVOR, "...Is that it?"],
	["Dad", "Have you SEEN how much washing up there is?"],
	[TREVOR, "I'm really sorry about your bag. I never looked at your things. I looked at one card. It was a really nice one."],
]


static func start(map_scene: Node2D, id: String) -> void:
	var cs := LobbyCutscene.new()
	cs.install(map_scene)
	match id:
		"party": cs.run_party()
		"thief": cs.run_thief()
		_: cs.run_talk(id)


## Mum and Dad where they always stand, and the player up to the desk.
func _at_the_desk() -> void:
	MapManager.set_people_visible(["Mum", "Dad"], false)
	var mum := add_person("Mum", marker("Mum"))
	var dad := add_person("Dad", marker("Dad"))
	await wait(0.6)
	var desk := mum.global_position.lerp(dad.global_position, 0.5) + DESK_GAP
	await player_walk_path(MapPath.find(map, player.global_position, desk))
	player_face("up")


func run_talk(id: String) -> void:
	await _at_the_desk()
	await lines(TALKS[id])
	_end(id)


func run_party() -> void:
	var desk := marker("Mum").lerp(marker("Dad"), 0.5) + DESK_GAP
	add_friend("Ellie", desk + Vector2(-46, 6))
	add_friend("Olly", desk + Vector2(46, 6))
	add_friend("Alexander", desk + Vector2(72, 12))
	await _at_the_desk()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	for who in ORDER:
		friend(who).face_position(player.global_position)
	await lines(PARTY)
	close_box()
	SilverDays.done("party")
	await fade_out()
	for who in ORDER + ["Mum", "Dad"]:
		friend(who).visible = false
	MapManager.respawn_cast()
	await fade_in()
	finish()


func run_thief() -> void:
	MapManager.set_people_visible([SMIHT_NPC], false)
	await _at_the_desk()
	var desk := player.global_position
	var smiht := add_person(SMIHT, marker("Mr_Smiht"), "up")
	_cast[TREVOR] = smiht
	player_face("down")
	await walk_person(SMIHT, desk + Vector2(34, 8), 50.0)
	player_face_position(smiht.global_position)
	smiht.face("up")
	await lines(OWNING_UP)
	close_box()
	await walk_person("Dad", marker("Dad") + Vector2(30, 0), 60.0)
	friend("Dad").face("up")
	await wait(0.6)
	await walk_person("Dad", marker("Dad"), 60.0)
	friend("Dad").face("down")
	await lines(LOST_PROPERTY)
	_end("thief")


func _end(id: String) -> void:
	close_box()
	SilverDays.done(id)
	MapManager.respawn_cast()
	finish()
