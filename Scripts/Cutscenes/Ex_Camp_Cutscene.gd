class_name ExCampCutscene
extends ExCutscene
## The camp: two clubs, one saucepan, one bath, and the businessman who sells everybody a bun.

const GROUP := "EX LEAGUE — THE CAMP"
const DAYTIME := ["Morning", "Afternoon", "Evening"]
const SCENES := {
	"camp_sides": {"title": "Two clubs — you're in both", "map": "EX_Camp", "mark": "Welcome", "after": "hotel"},
	"camp_pan": {"title": "The saucepan — and where the lid is", "map": "EX_Camp", "mark": "Pan", "times": DAYTIME, "after": "camp_sides", "area_wins": 2},
	"camp_bath": {"title": "The bath — whose ring is it?", "map": "EX_Camp", "mark": "Tub", "times": DAYTIME, "after": "camp_pan", "area_wins": 5},
	"camp_turn": {"title": "The line — whose turn was it?", "map": "EX_Camp", "mark": "Line", "times": DAYTIME, "after": "camp_bath", "area_wins": 9},
	"camp_night": {"title": "Night — the loud tent", "map": "EX_Camp", "mark": "Loud", "times": ["Evening", "Night"], "after": "camp_turn"},
	"camp_giovanni": {"title": "Giovanni — nine percent of the buns", "map": "EX_Camp", "mark": "Stall_Front", "times": DAYTIME, "after": "camp_turn", "flag": "ex_minis"},
	"camp_leaflet": {"title": "The leaflet — 12,000 copies", "map": "EX_Camp", "mark": "Black_Tent_Front", "times": ["Morning", "Afternoon"], "after": "camp_giovanni", "wins": 5},
	"camp_end": {"title": "The big fire — soup, with a lid on", "map": "EX_Camp", "mark": "Meet", "times": ["Evening", "Night"], "after": "camp_giovanni", "flag": "ex_boss_camp"},
}

const COLE := "Magma Grunt Cole"
const BROOKE := "Aqua Grunt Brooke"
const ARCHIE := "Rocket Partner Archie"
const MAXIE := "Rocket Partner Maxie"
const GIOVANNI := "Businessman Giovanni"
const COOK := "Magma Cook Ignatia"
const PLUMBER := "Aqua Plumber Walt"
const BERYL := "Stall Holder Beryl"
const ARCHER := "Business Partner Archer"
const ARIANA := "Business Partner Ariana"
const PETREL := "Business Partner Petrel"
const PROTON := "Business Partner Proton"
const STROLL := 110.0
const HURRY := 170.0

const DECK_FOLDER := "EX Team Magma vs Team Aqua"
const COSTUMES := ["TeamAqua_M", "TeamAqua_F", "TeamMagma_M", "TeamMagma_F"]

const SIDES := [
	[COLE, "[!] A new one! A new one with no costume on! Red! Come and be red!"],
	[BROOKE, "BLUE! Don't listen to that one! Come and be blue! We've got a lake!"],
	[COLE, "We've got a volcano."],
	[BROOKE, "It's a PUDDLE. It's a hot puddle."],
	[COLE, "I'm Cole. This is the camp. That half's Team Magma, and we want more land. That half's Team Aqua, and they want more sea."],
	[BROOKE, "What do we do with it when we've got it? Nobody's asked. It's more of a hobby."],
	[COLE, "Here's a costume. There's two shapes. They're both itchy."],
	[BROOKE, "Have ours as well. Both shapes. You can always change your mind. I've changed mine twice, and I was only going to the toilet."],
	[COLE, "If you're dressed as one of us, you battle one of them. If you're dressed as one of them, you battle one of us. If you aren't dressed, we just stare at you."],
	[BROOKE, "And you've got to play the right cards! You can't turn up in blue with a deck full of rocks. Archie cried."],
]
const COSTUME_NOTICE := "You received the costumes of Team Aqua and Team Magma!"
const SIDES_WEAR := "Do you want to put the blue one on now? You can swap in your wardrobe whenever you like."
const SIDES_WEAR_RED := "The red one, then? Go on. It's got a hood. It's got little horns."
const SIDES_AFTER := [
	[COLE, "The big tents belong to the bosses. Maxie's in ours. Archie's in theirs. They used to share a flat."],
	[BROOKE, "Don't mention the flat."],
	[COLE, "Don't mention the saucepan."],
	[BROOKE, "Don't mention the BATH."],
	[COLE, "Have a lovely time!"],
]
const SIDES_NOTICE := "Wear Team Aqua's costume and play only Team Aqua's Pokémon to battle Team Magma, or the other way round.\nYou can change your costume and your deck whenever you like."

const PAN := [
	[COOK, "Mind the pan! Nobody's allowed to touch the pan. I'm the cook, and I'm not allowed to touch the pan."],
	[MAXIE, "Good [TIME]. You're admiring the saucepan. Everybody does. Copper bottom. I bought it for our flat, in our first week."],
	[MAXIE, "I say \"our\". I shared with Archie. Six years, over a launderette. I had the saucepan. HE had a spoon."],
]
const PAN_ARCHIE := [
	[ARCHIE, "[!] I HEARD THAT! I bought HALF of that saucepan!"],
	[MAXIE, "You bought the LID."],
	[ARCHIE, "That's half! It goes up AND down!"],
	[MAXIE, "Then where is it? We've been eating beans for a month. You can't do rice without a lid."],
	[ARCHIE, "I'm using it."],
	[MAXIE, "For what?"],
	[ARCHIE, "...There's a plant in it. She's called Doris. She's doing really well."],
	[COOK, "I'd kill for some rice."],
	[ARCHIE, "And you still owe me for the BATH!"],
]
const PAN_AFTER := [
	["", "He storms off. He comes back, looks at the beans, and storms off again."],
	[MAXIE, "...He's forgotten his gloves. He always forgets his gloves. I'll have somebody post them."],
	[COOK, "Have a bowl. Go on. And there's something for you under it. It was keeping the table level."],
]
const PAN_CARDS := ["ex4-82", "ex4-82"]
const PAN_NOTICE := "You received 2 Team Magma Conspirator. The table's wobbling now."

const BATH := [
	[PLUMBER, "It's not the tap, Archie. It's not the pipe either. You've got no plug in."],
	[ARCHIE, "I KNOW there's no plug in! Maxie's GOT the plug!"],
	[ARCHIE, "Oh. Hello! Look at that. Isn't she lovely? I carried her out of the flat myself. Down four flights. I got stuck on the second one. In her."],
	[ARCHIE, "Maxie says I hogged her. ME! I was in and out. Two hours! In, and out!"],
]
const BATH_MAXIE := [
	[MAXIE, "It was three hours and ten minutes. I had a chart."],
	[ARCHIE, "[!] You're over the LINE!"],
	[MAXIE, "I've brought your gloves back. You'll get cold hands. And there was a RING, Archie. Every Sunday. All the way round the bath."],
	[ARCHIE, "That was YOUR ring!"],
	[MAXIE, "It was BLUE."],
	[ARCHIE, "..."],
	[PLUMBER, "It does look blue."],
	[ARCHIE, "Whose side are you on, Walt?"],
	[MAXIE, "I'll have the bath back, please. Or my half. I'd like the end without the taps."],
	[ARCHIE, "Give me the plug, then!"],
	[MAXIE, "I haven't got the plug! I thought that YOU had the... I'm leaving."],
]
const BATH_AFTER := [
	[ARCHIE, "...Did you see that? He'd washed them. The gloves. They smell of lemons."],
	[ARCHIE, "Don't tell anybody that I smelled them. Here. Have these. I was going to read them in the bath."],
]
const BATH_CARDS := ["ex4-77", "ex4-77"]
const BATH_NOTICE := "You received 2 Team Aqua Conspirator. They're only a bit damp."

const TURN := [
	[ARCHIE, "Oh good, it's you! Tell Maxie that I'm not talking to him."],
	[MAXIE, "I'm RIGHT HERE."],
	[ARCHIE, "And tell him that it was HIS turn!"],
]
const TURN_ONE := [
	[MAXIE, "What did he say? No, I heard him. I want to hear it from somebody sensible."],
	[MAXIE, "Tell him that it was a Thursday. I did Tuesdays. I've never done a Thursday in my life."],
]
const TURN_TWO := [
	[ARCHIE, "A THURSDAY? Tell him that we swapped! His mum was coming! I did the Tuesday AND the bins!"],
	[ARCHIE, "And say it louder than you did it last time. I like it when you do the voice."],
]
const TURN_THREE := [
	[MAXIE, "...We did swap."],
	[MAXIE, "I'd forgotten that we swapped. Mum brought a trifle. We ate it out of the saucepan."],
	[ARCHIE, "I heard that! I heard \"we did swap\"!"],
	[MAXIE, "You heard NOTHING! There was a rota! It was on the fridge! If I had the rota, I could prove it!"],
	[ARCHIE, "I've GOT the rota! I kept it! I look at it on my birth... I look at it now and then!"],
]
const TURN_ROTA := [
	["", "Archie unfolds a piece of paper. It's been folded and unfolded a lot. They both look at the Thursday."],
	[ARCHIE, "It says..."],
	[MAXIE, "It says \"BOTH\"."],
	[ARCHIE, "Both of us. It was both our turns."],
	[MAXIE, "Turn at what? It doesn't say at what."],
	[ARCHIE, "Washing-up? Bins? I thought that YOU knew."],
	[MAXIE, "..."],
	[MAXIE, "I'm going back to my volcano."],
	[ARCHIE, "Well, I'm going back to my lake!"],
]
const TURN_AFTER := "They're both walking very slowly, and they're both looking over their shoulders."
const TURN_CARDS := ["ex4-71", "ex4-73"]
const TURN_NOTICE := "They've each dropped a card with their own face on it. You received Archie and Maxie."

const NIGHT := [
	["", "\"...four hundred and six Mareep. Four hundred and seven Mareep. No. That's a bush.\""],
	["", "\"Dear Maxie. No. Hello, Maxie! No. MAXIE. Mate. No...\""],
	["", "\"Sorry about the lid. And the bath. And the time with your slippers. You don't know about your slippers. Leave out the slippers.\""],
	["", "You step on a stick."],
]
const NIGHT_ARCHIE := [
	[ARCHIE, "[!] ...I was snoring."],
	[ARCHIE, "I was. I snore in words. It's a condition."],
	[ARCHIE, "I've got my own tent. I can't sleep in there. It's too quiet. I shared a flat with a man who hums, for six years. You get used to it."],
	["", "It's a very still night. Over on the red side, quite a long way off, somebody's humming."],
	[ARCHIE, "..."],
	[ARCHIE, "That's the hoovering song. He does that when he can't sleep."],
	[ARCHIE, "Go to bed. You haven't seen me. I'm just going to stand here for a bit."],
]

const GIOVANNI_COMES := [
	[BERYL, "They've both come for a bun, and there's only the one bun. I'm not getting involved. I'm getting under the counter."],
	[ARCHIE, "I was first!"],
	[MAXIE, "You were LEANING. That's not a queue."],
	[GIOVANNI, "Gentlemen. Gentlemen. What a marvellous little stall."],
]
const GIOVANNI_DEAL := [
	[ARCHIE, "Who's this?"],
	[GIOVANNI, "Giovanni. I used to run Team Rocket. I had 3,000 staff and a volcano with a lift in it. I've retired. I've never been so happy. I've got a shed."],
	[GIOVANNI, "I've been in that black tent for a week, doing your sums. May I? Magma has a saucepan, and no lid. Aqua has a lid, and no saucepan. Neither of you has had any rice."],
	[MAXIE, "It's a matter of principle."],
	[GIOVANNI, "It's a matter of RICE. Two camps. Two fires. Two people buying beans. One bun."],
	[GIOVANNI, "Here's my offer. One camp. One saucepan, with the lid ON it. One bath, with a rota. My people do the leaflets. And I take nine percent of the stall."],
	[BERYL, "[!] Of MY stall?"],
	[GIOVANNI, "You'd get a second oven."],
	[BERYL, "Where do I sign?"],
	[MAXIE, "And whose saucepan would it be?"],
	[GIOVANNI, "The company's."],
	[ARCHIE, "...Doris could go in a pot. A proper one."],
	[MAXIE, "You could bring her round. If you like. The light's better on our side."],
	[ARCHIE, "I'm sorry about the bath, Maxie."],
	[MAXIE, "I'm sorry that I hid the plug."],
	[ARCHIE, "You HAD the..."],
	[GIOVANNI, "Shake hands, gentlemen. Quickly, please. I've got a bun going cold."],
]
const GIOVANNI_AFTER := [
	[GIOVANNI, "And you've been carrying messages for the pair of them. That's staff. I look after my staff. Have a welcome pack."],
	[GIOVANNI, "We're all very friendly now. I've put it in the contract. If you'd like a proper match, it's Archie, then Maxie, then me. Outside my tent, once you've been round everybody else. We're not savages."],
]
const ROCKET_FOLDER := "EX Team Rocket Returns"
const ROCKET_DECK := "Jessie"
const PEACE_NOTICE := "The camp's at peace! Everybody here will battle you now, whatever you're wearing and whatever you play.\nThe three partners will come out in front of the black tent once you've beaten most of the camp."

const LEAFLET := [
	[ARCHER, "It's here! Gather round! Everybody! The LEAFLET!"],
	[ARIANA, "12,000 of them. They're still warm."],
	[PROTON, "I'm excited. This is what it looks like. I know."],
	[PETREL, "I'd like to say something, as Giovanni."],
	[ARIANA, "You're Petrel."],
	[PETREL, "As Petrel, then. I'm very proud."],
	[ARCHER, "\"COME TO THE CAMP! Two sides! One lake! Fresh snakes daily!\""],
	[ARIANA, "..."],
	[ARIANA, "Read that last bit again."],
	[ARCHER, "\"Fresh... snakes... daily.\""],
	[PROTON, "I did the typing. It's a very small keyboard. I've got very big fingers."],
	[ARCHER, "It's fine. It's FINE. Nobody reads a leaflet. Nobody's ever read a leaflet."],
]
const LEAFLET_GIOVANNI := [
	[GIOVANNI, "I've read it."],
	[ARCHER, "[!] Sir! It's a mistake! We'll burn them! We've got a volcano!"],
	[GIOVANNI, "I've had nine telephone calls this morning. Nine. Every one of them wants to know what time the snakes are."],
	[GIOVANNI, "Ariana, you've got an Ekans, haven't you?"],
	[ARIANA, "...I've got six."],
	[GIOVANNI, "Put a bow tie on them."],
	[PETREL, "Can I be a snake?"],
	[GIOVANNI, "Not on a weekday. [NAME], have the first one. It'll be worth something one day. There's a card stuck to it. There's a card stuck to a lot of them. We didn't let the ink dry."],
]
const LEAFLET_CARDS := ["ex7-111", "ex7-89", "ex7-89"]
const LEAFLET_NOTICE := "You received Here Comes Team Rocket! and 2 Rocket's Poké Ball. They're slightly inky."

const FIRE := [
	[ARCHIE, "Here's the winner! Budge up, Maxie. Budge UP."],
	[MAXIE, "I'm budged. There's rice. There's rice, [NAME]. With a LID on. I looked at it for ten minutes before I let anybody in."],
	[COOK, "I did cry in it. It's a bit salty."],
	[GIOVANNI, "I had a headquarters once with a swimming pool under it. It opened if you pressed a button. I never went in it. I was always in a meeting."],
	[GIOVANNI, "This is nicer. The log's damp, and somebody's put me next to a snake."],
	[ARCHIE, "We've done a new rota! For the bath! It's Maxie, and then me, and then Doris."],
	[MAXIE, "And you. You're on it. You get Thursdays. We thought that it was safest if somebody else had Thursdays."],
	["", "Nobody says anything for a while. The fire crackles. Everybody's bowl is empty."],
	[COOK, "...So whose turn is it to wash up?"],
	[ARCHIE, "..."],
	[MAXIE, "..."],
	[GIOVANNI, "I'm retired."],
	["", "Everybody looks at you."],
	[ARCHIE, "What day is it?"],
	[MAXIE, "Thursday. I'm nearly sure that it's Thursday."],
]
const FIRE_WASH := [
	["", "You wash up. It takes 40 minutes. It's a really good saucepan."],
	[ARCHIE, "We kept you these. One from each side. Don't put them near the bath."],
	[MAXIE, "Or the volcano."],
]
const FIRE_CARDS := ["ex4-3", "ex4-9"]
const FIRE_NOTICE := "You received Team Aqua's Kyogre and Team Magma's Groudon! They were next to each other in the box, and they were fine."


func run_camp_sides() -> void:
	call_on(COLE, marker("Red_Giver"), "down")
	call_on(BROOKE, marker("Blue_Giver"), "down")
	await come_to(marker("Welcome"), marker("Line"))
	await _come_in_a_ring({COLE: Vector2(-34, -24), BROOKE: Vector2(34, -24)}, HURRY)
	await talk(SIDES)
	GameState.add_costumes_to_collection(COSTUMES)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(COSTUME_NOTICE)
	await give_deck(DECK_FOLDER, "Team Aqua")
	await give_deck(DECK_FOLDER, "Team Magma")
	if await ask(speaker(BROOKE), SIDES_WEAR):
		_put_on("TeamAqua")
	elif await ask(speaker(COLE), SIDES_WEAR_RED):
		_put_on("TeamMagma")
	await talk(SIDES_AFTER)
	await notice(SIDES_NOTICE)
	end("camp_sides")


## The shape that goes with what the player walks about as.
func _put_on(club: String) -> void:
	var girl := NpcConditions.worn_sprite().to_lower().contains("ellie") or NpcConditions.worn_sprite().to_lower().trim_suffix(".webp").ends_with("_f")
	GameState.update_current_data({"sprite": club + ("_F" if girl else "_M")})
	player.refresh_sprite()


## Several people walk up at once, each to their own place around the player, and look at them.
func _come_in_a_ring(places: Dictionary, speed: float = STROLL) -> void:
	var here := player.global_position
	for who: String in places:
		var actor := friend(who)
		actor.walk_path(MapPath.find(map, actor.global_position, here + places[who]), speed)
	while places.keys().any(func(who: String) -> bool: return friend(who).is_walking()):
		await player.get_tree().physics_frame
	for who: String in places:
		friend(who).face_position(here)


func _look_at_each_other(one: String, other: String) -> void:
	friend(one).face_position(friend(other).global_position)
	friend(other).face_position(friend(one).global_position)


func run_camp_pan() -> void:
	var pan := marker("Pan")
	take_over([MAXIE, COOK, ARCHIE])
	add_person(COOK, pan + Vector2(-44, -14), "right")
	add_person(MAXIE, pan + Vector2(44, -14), "left")
	await come_to(pan + Vector2(0, 26), pan)
	await talk(PAN)
	add_person(ARCHIE, pan + Vector2(210, 40), "left")
	await line(PAN_ARCHIE[0])
	close_box()
	await walk_person(ARCHIE, pan + Vector2(46, 26), HURRY)
	_look_at_each_other(ARCHIE, MAXIE)
	await talk(PAN_ARCHIE.slice(1))
	await walk_person(ARCHIE, pan + Vector2(190, 40), HURRY)
	await walk_person(ARCHIE, pan + Vector2(46, 26), HURRY)
	friend(ARCHIE).face_position(pan)
	await wait(0.8)
	await send_away(ARCHIE, pan + Vector2(210, 40), HURRY)
	friend(MAXIE).face("down")
	await talk(PAN_AFTER)
	await give_cards(PAN_CARDS, PAN_NOTICE)
	end("camp_pan")


func run_camp_bath() -> void:
	var tub := marker("Tub")
	take_over([MAXIE, ARCHIE])
	add_person(PLUMBER, tub + Vector2(-46, -10), "right")
	add_person(ARCHIE, tub + Vector2(46, -4), "left")
	await come_to(tub + Vector2(0, 26), tub)
	await line(BATH[0])
	await line(BATH[1])
	friend(ARCHIE).face_position(player.global_position)
	await talk(BATH.slice(2))
	add_person(MAXIE, tub + Vector2(-190, 34), "right")
	await walk_person(MAXIE, tub + Vector2(0, 60), STROLL)
	_look_at_each_other(ARCHIE, MAXIE)
	player_face("down")
	await talk(BATH_MAXIE)
	await send_away(MAXIE, tub + Vector2(-190, 34), HURRY)
	friend(ARCHIE).face_position(player.global_position)
	player_face_position(friend(ARCHIE).global_position)
	await talk(BATH_AFTER)
	await give_cards(BATH_CARDS, BATH_NOTICE)
	end("camp_bath")


func run_camp_turn() -> void:
	var middle := marker("Line")
	take_over([MAXIE, ARCHIE])
	add_person(MAXIE, middle + Vector2(-78, 0), "left")
	add_person(ARCHIE, middle + Vector2(78, 0), "right")
	var by_archie := middle + Vector2(44, 0)
	var by_maxie := middle + Vector2(-44, 0)
	await come_to(by_archie, middle + Vector2(78, 0))
	friend(ARCHIE).face("left")
	await talk(TURN)
	await come_to(by_maxie, middle + Vector2(-78, 0))
	friend(MAXIE).face("right")
	await talk(TURN_ONE)
	await come_to(by_archie, middle + Vector2(78, 0))
	await talk(TURN_TWO)
	await come_to(by_maxie, middle + Vector2(-78, 0))
	await talk(TURN_THREE)
	await player_walk_path(MapPath.find(map, player.global_position, middle + Vector2(0, 34)))
	player_face("up")
	await walk_person(ARCHIE, middle + Vector2(16, 0), STROLL)
	await walk_person(MAXIE, middle + Vector2(-16, 0), STROLL)
	_look_at_each_other(ARCHIE, MAXIE)
	await talk(TURN_ROTA)
	friend(ARCHIE).walk_path([middle + Vector2(150, 0)], STROLL * 0.4)
	friend(MAXIE).walk_path([middle + Vector2(-150, 0)], STROLL * 0.4)
	await wait(2.0)
	await notice(TURN_AFTER)
	await give_cards(TURN_CARDS, TURN_NOTICE)
	end("camp_turn")


func run_camp_night() -> void:
	var tent := marker("Loud")
	take_over([ARCHIE])
	await come_to(tent + Vector2(0, 34), tent)
	await talk(NIGHT)
	await wait(0.6)
	add_person(ARCHIE, tent, "down")
	await talk(NIGHT_ARCHIE)
	friend(ARCHIE).face("left")
	await wait(1.4)
	end("camp_night")


func run_camp_giovanni() -> void:
	var stall := marker("Stall_Front")
	call_on(BERYL, marker("Stall"))
	take_over([MAXIE, ARCHIE, GIOVANNI])
	add_person(MAXIE, stall + Vector2(-26, 0), "right")
	add_person(ARCHIE, stall + Vector2(26, 0), "left")
	await come_to(stall + Vector2(0, 46), stall)
	await talk(GIOVANNI_COMES.slice(0, 3))
	add_person(GIOVANNI, stall + Vector2(-60, -210), "down")
	await walk_person(GIOVANNI, stall + Vector2(-62, 34), STROLL)
	friend(GIOVANNI).face("right")
	friend(MAXIE).face_position(friend(GIOVANNI).global_position)
	friend(ARCHIE).face_position(friend(GIOVANNI).global_position)
	player_face_position(friend(GIOVANNI).global_position)
	await line(GIOVANNI_COMES[3])
	await lines(GIOVANNI_DEAL.slice(0, 11))
	_look_at_each_other(ARCHIE, MAXIE)
	await talk(GIOVANNI_DEAL.slice(11))
	await walk_person(ARCHIE, stall + Vector2(10, 0), STROLL)
	await wait(0.8)
	friend(GIOVANNI).face_position(player.global_position)
	await line(GIOVANNI_AFTER[0])
	close_box()
	await give_deck(ROCKET_FOLDER, ROCKET_DECK)
	await line(GIOVANNI_AFTER[1])
	close_box()
	await notice(PEACE_NOTICE)
	end("camp_giovanni")


func run_camp_leaflet() -> void:
	var front := marker("Black_Tent_Front")
	take_over([ARCHER, ARIANA, PETREL, PROTON, GIOVANNI, ARCHIE, MAXIE])
	add_person(ARCHER, front + Vector2(0, 14), "down")
	add_person(ARIANA, front + Vector2(-40, 30), "right")
	add_person(PETREL, front + Vector2(40, 30), "left")
	add_person(PROTON, front + Vector2(-44, 62), "right")
	await come_to(front + Vector2(0, 66), front)
	await talk(LEAFLET)
	add_person(GIOVANNI, front + Vector2(46, 150), "up")
	await walk_person(GIOVANNI, front + Vector2(44, 66), STROLL)
	for who: String in [ARCHER, ARIANA, PETREL, PROTON]:
		friend(who).face_position(friend(GIOVANNI).global_position)
	friend(GIOVANNI).face("left")
	player_face("right")
	await talk(LEAFLET_GIOVANNI)
	await give_cards(LEAFLET_CARDS, LEAFLET_NOTICE)
	end("camp_leaflet")


func run_camp_end() -> void:
	var fire := marker("Meet") - Vector2(0, 58)
	take_over([ARCHIE, MAXIE, GIOVANNI])
	await fade_out()
	player.global_position = fire
	add_person(ARCHIE, fire + Vector2(-38, -6), "right")
	add_person(MAXIE, fire + Vector2(-70, -26), "right")
	add_person(GIOVANNI, fire + Vector2(42, -6), "left")
	add_person(COOK, fire + Vector2(76, -28), "left")
	player_face("up")
	await fade_in()
	await talk(FIRE)
	await fade_out()
	await wait(1.0)
	player_face("left")
	await fade_in()
	await talk(FIRE_WASH)
	await give_cards(FIRE_CARDS, FIRE_NOTICE)
	end("camp_end")
