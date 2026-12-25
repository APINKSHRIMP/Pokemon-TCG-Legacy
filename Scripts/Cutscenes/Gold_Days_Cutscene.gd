class_name GoldDaysCutscene
extends PartyCutscene
## The friends' days in Goldridge (GoldDays.SCENES): the arrival, the launch of the e-Cards, getting Bill back, the
## view, the mine, the aquarium at night, and what comes after the Championship.

const GREETER := "Silph Greeter Marcelline"
const BILL := "Bill"
const SLOWPOKE := "Bill The Slowpoke"
const MINER := "Old Miner Jebediah"
const RODS := "Head Of Rods Montague"
const INNKEEPER := "Innkeeper Theodora"
const PRESIDENT := "Silph President"
const GIOVANNI := "Giovanni"
const SILVER := "Silver"
const ROCKETS := ["Rocket Grunt Pip", "Rocket Grunt Mo"]
const SMIHT := "Mr Smiht"
const ELLIE_MATCH := "Ellie On Stage"
const DECK_KEY := "gold_starter_deck"
const RESULT_KEY := "gold_launch_result"
const BATTLE_KEY := "gold_launch_battle"
const DECKS := {"Echo": "ecard1", "Electric Garden": "ecard1"}
const THEME_DECK := "res://NPC_and_Opponent_Data/Theme_Decks/Expedition/%s.json"
const BOX := "res://Image_Assets/Theme_Decks/%s_%s.png"
const BILL_CARD := "ecard1-137"
const CLOUDS_FLAG := "gold_clouds_lifted"
const VIEW := preload("res://Image_Assets/Backgrounds_And_Borders/Lookout_View.webp")
const VIEW_Z := 950
const VIEW_FADE := 1.2
const RUN := 150.0

const ARRIVE := [
	[GREETER, "Hello! Hello! Are you Alexandra's friends?"],
	["Olly", "...Who?"],
	[GREETER, "It's on my sign. \"ALEXANDRA'S FRIENDS\". I've got three biscuits and a pass for the cable car."],
	["Ellie", "That's us. I think. We'll take the biscuits, anyway."],
	["Olly", "Look at this place! It's a whole town going up a hill! Who builds a town going UP?"],
	[GREETER, "They were following the gold. It kept getting higher. Then it ran out, and they were all just stood up here."],
	[GREETER, "Alexandra's waiting at the very top. Shall we?"],
]
const RIDGE := [
	["Ellie", "I can't see my own feet!"],
	["Alexander", "[NAME]! You came! You're all here! Mind the edge. There's an edge."],
	["Alexander", "This is the best view in the country. On a clear day you can see Port Silver."],
	["Olly", "And what can you see today, mate?"],
	["Alexander", "...That's a bench, I think."],
	["Alexander", "Come up to the lab! It's the tall building with the big S on it. If you hit a wall, go left."],
]
const LAB := [
	["Alexander", "This is it. This is where I've been. That's my name on the door!"],
	["Ellie", "It says ALEXANDRA."],
	["Alexander", "I know. They're ever so nice about it. I haven't found the right moment."],
	["Alexander", "Look at this card. See the strip down the side? Now watch the reader."],
	["", "The reader hums. It thinks. It goes \"ping\"."],
	["", "\"PIDGEY. FEELING: FINE. BREAKFAST: A CHIP. NOT ITS OWN CHIP.\""],
	["Olly", "[!] It knows what it had for BREAKFAST?!"],
	["Alexander", "It keeps score, it checks the rules, it knows every card in every deck. It took me four months."],
	["Olly", "What did MINE have for breakfast?"],
	["Alexander", "...Nobody ever asks about the other bits."],
	["Ellie", "And you're telling everybody about it tomorrow night? In front of people?"],
	["Alexander", "Me? No! Bill's doing the speech. He's written 900 words. I'm just stood at the side. I just built it."],
	["Alexander", "You can't play up here without e-Cards, so you two can have the first ones out of the box. One each. You pick, [NAME]."],
]
const SURE := "%s? It suits you. Are you sure?"
const GOT_DECK := "You received the %s deck!"
const LAB_AFTER := [
	["Ellie", "Then I'll have the other one! It's MINE. Nobody touch it. I'm going to learn all of their names."],
	["Olly", "What do I get?"],
	["Alexander", "There's a mug."],
	["Olly", "[!] There's a MUG?!"],
	["Alexander", "We're all staying at the inn, down in the old town. It's one room for the four of us. I hope nobody snores."],
	["Ellie", "He snores."],
	["Olly", "I breathe with confidence."],
]
const INN := [
	[INNKEEPER, "Good [TIME]! Party of four, name of... it says \"Mr A. Lexander\"."],
	["Alexander", "Yes. That's me. That's fine."],
	[INNKEEPER, "One room, two sets of bunks and a proper bed for whoever wins the argument. It's up the ladder."],
	["Olly", "Bagsy top!"],
	["Ellie", "You can't bagsy top, you fell out of the bottom one in Port Silver."],
	["Alexander", "Where's Bill? He said he'd be here by now. He was so excited, he said he'd found a much quicker way than the train."],
	["Olly", "He'll be fine, mate. How lost can you get?"],
]
const INN_NOTICE := "While in Goldridge, you can sleep in the bunk room at the Gold Pan. It's up the ladder."

const BREAKFAST := [
	["Olly", "There's a Slowpoke in that chair."],
	["Ellie", "Aww! Whose is it? Is it yours, [NAME]?"],
	["Olly", "It's had two of my sausages. I didn't see it do it. It just went very slowly from having none to having two."],
	[SLOWPOKE, "...Al..."],
	["Alexander", "[!] It said my name."],
	["Olly", "It didn't. It burped."],
	[SLOWPOKE, "...ex...an..."],
	["Ellie", "Alexander. How was Bill getting here, exactly?"],
	["Alexander", "He said he'd found a way that was free. He said he was going to use the..."],
	["Alexander", "Oh no. The Uplink."],
	["Ellie", "The Uplink that only works on Pokémon?"],
	["Alexander", "It'll have looked for the closest match."],
	[SLOWPOKE, "...der."],
	["Olly", "Morning, Bill! Sausage?"],
	["Alexander", "He's got 900 words to say TONIGHT! At this speed that's... he'll finish on Sunday!"],
	["Ellie", "Then somebody else will have to do it. Somebody who knows all about it."],
	["Alexander", "Yes! Good! Who?"],
	["Olly", "..."],
	["Ellie", "..."],
	["Alexander", "...No."],
	["Ellie", "Go up to the lab and practise. [NAME] can be the audience."],
]
const PRACTICE := [
	["Alexander", "Right. \"Ladies and gentlemen. Hello. I am a man.\" No. That's not in it."],
	["Alexander", "I've written some better ones. You choose. Which one shall I start with?"],
]
const LINE_ONE := "\"Good evening. This is a card with a strip on it.\" Start with that one?"
const LINE_TWO := "Or there's a joke. \"What did the Magikarp say? Nothing. It was asleep.\" Is that better?"
const LINE_ONE_PICKED := ["Alexander", "Simple. I like it. If my mouth stops working I can just hold up the card."]
const LINE_TWO_PICKED := ["Alexander", "Really? OK! I've got 40 more of those. I've got a notebook."]
const LINE_NEITHER := ["Alexander", "Neither. Right. So it's going to be a surprise. For all of us."]
const PRACTICE_END := [
	[SLOWPOKE, "...good..."],
	["Alexander", "Thanks, Bill."],
	[SLOWPOKE, "...luck..."],
	["Alexander", "It's in the arena, tonight. If I'm not there, I've gone to live in the woods."],
]

const LAUNCH_ONE := [
	[PRESIDENT, "Good evening! I'm the president of Silph Co, and it's my great pleasure to introduce the man behind all of this. Mr ALAN DEXTER!"],
	["Olly", "WOOO! GO ON, ALAN!"],
	["Alexander", "Hello. I'm... thank you. Good evening. If you look at the big screen behind me, you'll see the first..."],
	["Alexander", "...You'd have seen the first of 64 slides."],
	["Ellie", "Oh no. He's got nothing. He's just got cards."],
]
const LAUNCH_TWO := [
	["Alexander", "...Right. Forget the slides. Can I just tell you something?"],
	["Alexander", "When I was little, I used to line my cards up on the windowsill before school. And all day long, I'd wonder what they were getting up to."],
	["Alexander", "I'd come home and they'd all be in the same places. But I always thought, well, they WOULD be. They'd have heard me on the stairs."],
	["Alexander", "I never stopped wondering. So I built the thing that asks them."],
	["Olly", "I'm not crying. You're crying. The Slowpoke's crying."],
]
const LAUNCH_CARD := "ecard1-103"
const LAUNCH_POKEMON := preload("res://Image_Assets/Pokemon_Sprites/Field_Guide_Sprites/104_Cubone.webp")
const LAUNCH_ANSWER := ["CUBONE", "FEELING: BRAVE\nBREAKFAST: TOAST, AT THE WINDOW\nIT WAITED FOR YOU"]
const LAUNCH_VIEW := Vector2(320, 226)
const SPEECH_VIEW := Vector2(320, 272)
const CARD_WIDTH := 26.0
const LAUNCH_THREE := [
	[PRESIDENT, "Well! I think we'd all like a go with that! Who'll play the very first match? You two, at the front!"],
	["Ellie", "[!] US?! Come on, [NAME]! I've learned all their names!"],
]
const LAUNCH_WON := ["Ellie", "You got me! On a STAGE! I don't even mind. Did you hear it go \"ping\"?"]
const LAUNCH_LOST := ["Ellie", "I WON! On a STAGE! It went \"ping\"! It went \"ping\" for ME!"]
const LAUNCH_AFTER := [
	["Alexander", "I did it. I did a speech. I don't remember any of it. Was I wearing trousers?"],
	["Olly", "You were brilliant, mate. There's a queue to hold your pen."],
	["Alexander", "I've put something on your phone, [NAME]. It's the Scan app. Point it at any e-Card Pokémon you own. Go on. I know what you're going to ask it."],
	["Ellie", "They've switched all the readers on! You can sign up at Silph Co for E-Points, and the card shop's open tomorrow!"],
	["Alexander", "And tomorrow we'll get Bill back. Or the day after. He's got a rosette. He won it at the inn, and he won't take it off."],
]
const SCAN_NOTICE := "The Scan app has been added to your phone!\nFind out what your e-Card Pokémon have been up to."

const FEVER := [
	[ROCKETS[0], "Jenuine cards! Get your jenuine Pokeman cards! Cheep!"],
	["Ellie", "This one says CHARZARD."],
	[ROCKETS[1], "Yeah. He's the main one."],
	["Olly", "Is that MEWTHREE?"],
	[ROCKETS[1], "They made another."],
	["", "Ellie holds CHARZARD up to the reader."],
	["", "\"FEELING: PAPER. BREAKFAST: NONE. THIS ISN'T A POKÉMON.\""],
	["Ellie", "You've drawn the strip on. In felt-tip."],
	[ROCKETS[0], "It took ages!"],
	["Olly", "...I'll take a BLASTOYS."],
	["Ellie", "OLLY!"],
	["Olly", "He's got a little hat on!"],
	["Ellie", "The real ones are in the card shop, [NAME]. There's a queue. There's a man in it with a sieve."],
]
const AQUARIUM := [
	[RODS, "Stop right there. What's that?"],
	["Olly", "What's what?"],
	[RODS, "That. The fishing rod. In the aquarium."],
	["Olly", "Oh, this? I didn't even know I had it on me."],
	["Ellie", "You asked me if it matched your shoes."],
	[RODS, "It goes behind the desk with the others. Here's your ticket. Number 14."],
	["Olly", "I've got a ticket for my rod. Like it's a coat."],
	["Olly", "Look at them, though. Look at them all. You could just stand here. All day. They'd just go past."],
	[RODS, "...Would you, as it happens, be looking for a job?"],
	["Olly", "[!]"],
	["Ellie", "Oh, he's gone. He's gone, [NAME]. We've lost him. Come on, they've got Aquapolis packs at the desk."],
]
const BILL_HELLO := [
	["Alexander", "Right, I've worked it out. The Uplink needs to know who he's supposed to be. So I've printed him a strip."],
	["Ellie", "You've made BILL a card?"],
	["Alexander", "It's got everything on it. Height, weight, favourite soup. Point your phone at it, [NAME]. Everybody else stand back. Bill, stay where you are."],
	[SLOWPOKE, "..."],
	["Alexander", "He's very good at that."],
]
const BILL_SCAN := "\"BILL. FEELING: SLOW. BREAKFAST: SAUSAGES. NOT HIS OWN SAUSAGES.\""
const BILL_BACK := [
	[BILL, "...and in conclusion, thank you all for coming!"],
	["Olly", "Welcome back, mate."],
	[BILL, "[!] Was that it? Did I do it? How did it go?"],
	["Alexander", "It was DAYS ago, Bill. I did it."],
	[BILL, "YOU did? Did you do the bit about the soup?"],
	["Alexander", "There was a bit about soup?"],
	[BILL, "It was MOSTLY soup!"],
	["Ellie", "What was it like, being a Slowpoke?"],
	[BILL, "Lovely. I had one thought, and I've still got most of it."],
	[BILL, "Here, [NAME], have these. They named a card after me. I turned up to fix something, and they thought I was joking."],
]
const BILL_GIFT := "You received 4 copies of Bill's Maintenance!"
const BILL_BYE := [
	[BILL, "Right, I'd better be off. Can I keep the rosette?"],
	["Alexander", "You earned it. Get the cable car DOWN, Bill. Down. To the station."],
	[BILL, "Down. Got it. The one with the arrow."],
	["Olly", "...He's got in the one going up."],
	["Alexander", "This is the top. There isn't an up."],
	["Alexander", "He'll be fine."],
]
const CLOUDS := [
	["Olly", "It's moving. Look. The cloud. It's going."],
]
const CLOUDS_VIEW := [
	["Ellie", "...Oh."],
	["Alexander", "There's the bridge. There's Port Silver. That's the hotel, [NAME]. That's your mum's washing."],
	["Olly", "And that's home, right at the back. That little bit. You can see the harbour."],
	["Ellie", "It looks so small. We came all that way."],
	["Alexander", "...I said, didn't I? On a clear day."],
	["Olly", "You did say, mate."],
	["Ellie", "Nobody say anything for a minute."],
]
const CLOUDS_AFTER := [
	["Olly", "I'm hungry."],
	["Ellie", "That was eleven seconds."],
	["Alexander", "Oh! The last set's in the shop today. Skyridge. I named it after this bench."],
]
const TABLE_ONE := [
	[SILVER, "Your go."],
	[GIOVANNI, "I know that it's my go."],
	[SILVER, "It's been your go since Tuesday."],
	[GIOVANNI, "Ah. [NAME]. We play every week now. I happened to be passing. By helicopter."],
	[SILVER, "He rang ahead. He asked what sandwiches they had."],
	[GIOVANNI, "These readers. No cheating. No arguing. It cannot be bribed. I have asked. Who made this?"],
]
const TABLE_TWO := [
	["Alexander", "Um. That was me. Sorry. Is it broken?"],
	[GIOVANNI, "It's Alexander, isn't it?"],
	["Alexander", "[!]"],
	["", "Alexander looks round to see who he means."],
	["Alexander", "...Yes. Yes, it IS. How did you...?"],
	[GIOVANNI, "It's the name on the patent. I read things before I buy them."],
	["Alexander", "Buy them?"],
	[GIOVANNI, "Hm? Nothing. Carry on. It's a very good machine."],
	[SILVER, "It's STILL your go."],
]
const MINE := [
	["Ellie", "Shh. I'm panning."],
	["Alexander", "She's been here since they opened. She's bought the hat."],
	["Ellie", "It's a professional hat. Swirl. Tip. Swirl. You've got to respect the water."],
	["Alexander", "Have you found anything?"],
	["Ellie", "A button, and a smaller button."],
	["Olly", "I've brought sandwiches! Mind out, it's a bit slippy down... whoops."],
	["Ellie", "You've dropped your sandwich in my RIVER!"],
	["Olly", "It's alright, I can see it, it's just by this... huh. It's shiny."],
]
const MINE_GOLD := [
	["Alexander", "[!] Is that..."],
	["Ellie", "HOURS. I've been doing this for HOURS, and you did it with CHEESE."],
	["Olly", "It's for you, El. You did all the swirling."],
	["Ellie", "...Really? ...It's fool's gold, isn't it."],
	["Olly", "Is it? I don't know. You can have it either way."],
	["Ellie", "I'm going to put it on a string."],
]
const MINE_MIRROR := [
	[MINER, "There's never been proper gold on this side. It was the crystal they wanted. Best mirrors in the country came out of this wall."],
	["Alexander", "What happened to them?"],
	[MINER, "People sent them back. They said that their reflections were late."],
	["Olly", "...Late?"],
	[MINER, "One of them went to a hotel in Port Silver. It gave the guests a turn, so they bricked up the room. Lovely frame on it, too."],
]
const TUNNEL := [
	["Olly", "Come in, come in! Shut the door. I've got KEYS! They gave me the KEYS!"],
	["Ellie", "You've worked here for four days."],
	["Olly", "I'm Deputy Head of Crabs. I've got chips, as well. Sit down. Wait. I'll get the lights."],
]
const TUNNEL_DARK := [
	["Ellie", "...They're glowing. Olly. They're all glowing."],
	["Olly", "That's the Chinchou. And the big ones are Lanturn. They come out when it's quiet."],
	["Alexander", "I keep thinking I should build something. And then I think, no. Somebody already did this one."],
	["Olly", "I come and tell them goodnight. I know it's daft."],
	["Ellie", "It's not daft."],
]
const LAMP_FISH := ["170_Chinchou", "171_Lanturn"]
const AFTER_CLOSING := Color(0.24, 0.32, 0.56)
const BIG_SHAPE := preload("res://Image_Assets/Map_Objects/Big_Shape.png")
const BIG_SHAPE_SHADER := preload("res://Scripts/Shaders/Big_Shape.gdshader")
const BIG_LENGTH := 1180.0
const BIG_HEIGHT := 250.0
const BIG_TIME := 8.5
const BIG_Z := 40
const TUNNEL_BIG := [
	["Olly", "...That's not on the list."],
	["Ellie", "Pass the chips."],
]
const ANNOUNCE := [
	["Ellie", "[NAME]! It's up! It's on the board! The e-CARD CHAMPIONSHIP! 64 players, and only ONE of them wins!"],
	["Olly", "That's 63 people going home sad. I don't like those numbers."],
	["Alexander", "You need 600 E-Points to get in. All three of us have done it. I don't know how you're doing, but Xenia does. She's at the desk in the Silph Co lobby."],
	[ROCKETS[0], "Tickets! Get your tickets! We've bought every single one!"],
	["Ellie", "These are for YESTERDAY."],
	[ROCKETS[1], "...That's why they were cheep."],
	[GIOVANNI, "How much for the stall?"],
	[ROCKETS[0], "[!] B-BOSS! Er. All of it? That's five of them at three dollars, and nine at... hang on. Carry the two."],
	[GIOVANNI, "Forty-two dollars. Here's fifty. Buy a dictionary."],
	[ROCKETS[1], "Yes, boss. How do you spell it?"],
	["Olly", "Your mum's entered as well, [NAME]. Your dad put her name down. She thinks it's bingo."],
]
const SUNSET := [
	["Alexander", "You WON it. All six. I keep checking the reader. It just says your name. It's even spelled right."],
	[GIOVANNI, "Good [TIME]. I shan't keep you. Alexander, a question."],
	[GIOVANNI, "What would you make, if nobody ever told you no?"],
	["Alexander", "...Bigger ones."],
	[GIOVANNI, "Bigger cards?"],
	["Alexander", "Bigger Pokémon. On the cards. Ones that count for two. With the numbers so big that they don't fit in the corner."],
	[GIOVANNI, "Bakushin makes the cards. I would like you to make them for me. Take your time."],
	["Alexander", "...Can I ask my friends first?"],
	[GIOVANNI, "I'd think less of you if you didn't."],
]
const SUNSET_ASK := "What do you think, [NAME]? Should I do it?"
const SUNSET_YES := [["Alexander", "...Yeah? Yeah. OK. My hands are shaking. Look at them. That's a yes from my hands as well."]]
const SUNSET_NO := [
	["Alexander", "No? ...You're doing the face. You're joking. Are you joking?"],
	["Ellie", "They're joking. They're so proud that they've gone wrong."],
]
const SUNSET_END := [
	["Ellie", "You've been building it in your head since he asked. I can hear it."],
	["Olly", "Do it, mate. Get me on a card. I don't need to be big. I just want a hat."],
	[GIOVANNI, "Your contract. It's in gold. Do check the name."],
	["", "\"ALEXANDER\"."],
	["Alexander", "...It's right. It's all there. It's got both of the A's."],
	["Ellie", "Party! Party at your mum and dad's, [NAME]! In Port Silver! Last one on the train buys the crisps!"],
]
const PARTY := [
	["Ellie", "TO THE CHAMPION! And to Alexander, who's got a proper job! And to Olly, who's got a hat!"],
	["Olly", "Deputy Head of Crabs. They're keeping it open for me."],
	["Mum", "I got through to the second round, you know. I had a lovely time. I still don't know what an Active is."],
	["Dad", "I turned the banner round and wrote on the back. It was perfectly good fabric."],
	["Alexander", "I start on Monday. In the tower. I've got a desk by the window. I'm going to line some cards up on the sill."],
	["Ellie", "And we'll come and bother you every single lunchtime."],
	["Alexander", "...Good."],
]
const RemovalVan := preload("res://Scripts/Cutscenes/Removal_Van.gd")
const THE_END := "End of chapter 2.5"
const THE_END_SIZE := 72


static func start(map_scene: Node2D, id: String) -> void:
	var cs := GoldDaysCutscene.new()
	cs.install(map_scene)
	cs.call("run_" + id)


static func back_from_match() -> bool:
	return GameState.has_flag(BATTLE_KEY) and GameState.progress.has(RESULT_KEY)


## Everybody the map put here for these names steps out while the scene's own are on.
func take_over(names: Array) -> void:
	MapManager.set_people_visible(names, false)


func friends_at(places: Dictionary, look: Vector2 = Vector2.INF) -> void:
	for who: String in places:
		var at: Array = places[who]
		add_friend(who, marker(at[0]) + (at[1] if at.size() > 1 else Vector2.ZERO))
	if look != Vector2.INF:
		for who: String in places:
			friend(who).face_position(look)


## This one isn't with the others today.
func _leave_out(who: String) -> void:
	friend(who).visible = false
	_cast.erase(who)


## The player comes over to a GLOBAL spot and looks at `at`.
func come_to(spot: Vector2, at: Vector2) -> void:
	await player_walk_path(MapPath.find(map, player.global_position, spot))
	player_face_position(at)


func everyone_out(names: Array) -> void:
	await fade_out()
	for who: String in names:
		friend(who).visible = false
	await fade_in()


# ============================================================
# DAY 1
# ============================================================

func run_arrive() -> void:
	behind_the_door()
	_leave_out("Alexander")
	var greeter := add_person(GREETER, marker("Welcome"), "left")
	await wait(0.6)
	await walk_party(MapPath.trimmed(player.global_position, MapPath.find(map, player.global_position, greeter.global_position), 40.0)[-1])
	await gather(greeter.global_position)
	greeter.face_position(player.global_position)
	await lines(ARRIVE)
	close_box()
	GoldDays.done("arrive")
	finish()
	Goldridge.ride(Goldridge.RIDGE)


func run_ridge() -> void:
	behind_the_door()
	_leave_out("Alexander")
	await wait(0.6)
	var alex := spawn("Alexander", LOOKS["Alexander"], marker("Lookout_Alexander"))
	await walk_party(marker("Lookout_Player"))
	_cast["Alexander"] = alex
	all_face(alex.global_position)
	alex.face_position(player.global_position)
	await lines(RIDGE)
	close_box()
	GoldDays.done("ridge")
	await everyone_out(ORDER)
	finish()


func run_lab() -> void:
	friends_at({"Alexander": ["Alexander"], "Ellie": ["Ellie"], "Olly": ["Olly"]})
	var alex := friend("Alexander")
	await come_to(marker("Player_Stop"), alex.global_position)
	for who: String in ORDER:
		friend(who).face_position(player.global_position if who == "Alexander" else alex.global_position)
	await lines(LAB)
	close_box()
	if not GameState.progress.has(DECK_KEY):
		var deck := await _pick_deck()
		GameState.progress[DECK_KEY] = deck
		GameState.grant_deck_file(THEME_DECK % deck, deck)
		GameState.update_current_data({"deck": deck})
		GameState.save_progress()
		MapManager.show_pack_reveal(GOT_DECK % deck, BOX % [DECKS[deck], deck], func(): line_advanced.emit())
		await line_advanced
		close_box()
	await lines(LAB_AFTER)
	close_box()
	GoldDays.done("lab")
	await everyone_out(["Ellie", "Olly"])
	MapManager.respawn_cast()
	finish()


func _pick_deck() -> String:
	var options: Array = []
	for deck: String in DECKS:
		options.append({"id": deck, "title": deck, "art": BOX % [DECKS[deck], deck], "cards": _showcase(deck)})
	var choice := IntroDeckChoice.show_on(map._ui_layer, options)
	while true:
		var deck: String = await choice.picked
		if await ask(speaker("Alexander"), SURE % deck):
			choice.queue_free()
			return deck
		choice.reoffer()
	return ""


## The four Pokémon with the most HP.
func _showcase(deck: String) -> Array:
	var ids: Array = []
	for row in JSON.parse_string(FileAccess.get_file_as_string(THEME_DECK % deck)):
		if str(GameDataManager.card(row["id"]).get("supertype", "")).begins_with("Pok"):
			ids.append(row["id"])
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(GameDataManager.card(a).get("hp", 0)) > int(GameDataManager.card(b).get("hp", 0)))
	return ids.slice(0, 4)


func run_inn() -> void:
	behind_the_door()
	var keeper := marker("Innkeeper")
	await walk_party(keeper + Vector2(0, 46))
	await gather(keeper)
	_cast[INNKEEPER] = _on_the_map(INNKEEPER)
	await lines(INN)
	close_box()
	await notice(INN_NOTICE)
	GoldDays.done("inn")
	await everyone_out(ORDER)
	MapManager.respawn_cast()
	finish()


## Somebody the map already has standing here, to speak for themselves.
func _on_the_map(who: String) -> Node:
	for node in MapManager._opponents_container.get_children():
		if str(node.get("npc_name")) == who:
			return node
	return null


# ============================================================
# DAY 2
# ============================================================

func run_breakfast() -> void:
	take_over(["Olly At The Inn", "Ellie At The Inn", "Alexander At The Inn"])
	var door := player.global_position
	add_person(SLOWPOKE, marker("Bill"))
	await sit_down("Table")
	await lines(BREAKFAST)
	close_box()
	GoldDays.done("breakfast")
	await fade_out()
	for who: String in ORDER:
		friend(who).visible = false
	player.global_position = door
	player_face("up")
	await fade_in()
	MapManager.respawn_cast()
	finish()


func run_practice() -> void:
	take_over([SLOWPOKE, "Alexander At The Lab"])
	friends_at({"Alexander": ["Alexander"]})
	var bill := add_person(SLOWPOKE, marker("Bill"))
	var alex := friend("Alexander")
	await come_to(marker("Player_Stop"), alex.global_position)
	alex.face_position(player.global_position)
	await lines(PRACTICE)
	if await ask(speaker("Alexander"), LINE_ONE):
		await line(LINE_ONE_PICKED)
	elif await ask(speaker("Alexander"), LINE_TWO):
		await line(LINE_TWO_PICKED)
	else:
		await line(LINE_NEITHER)
	bill.face_position(alex.global_position)
	alex.face_position(bill.global_position)
	await lines(PRACTICE_END)
	close_box()
	GoldDays.done("practice")
	MapManager.respawn_cast()
	finish()


func run_launch() -> void:
	friends_at({"Olly": ["Waiting_Olly"], "Ellie": ["Waiting_Ellie"]})
	var president := add_person(PRESIDENT, marker("President"))
	add_person(SLOWPOKE, marker("Waiting_Alexander"), "up")
	var alex := add_friend("Alexander", marker("Stage_Alexander") + Vector2(-60, 0), "right")
	var stage := marker("Stage_Alexander")
	await come_to(marker("Waiting_Player"), stage)
	for who: String in ["Olly", "Ellie"]:
		friend(who).face_position(stage)
	await line(LAUNCH_ONE[0])
	close_box()
	celebrate()
	await line(LAUNCH_ONE[1])
	close_box()
	president.face_position(stage)
	await alex.glide_to(stage, PARTY_SPEED)
	alex.face("down")
	await wait(0.8)
	look_at_point(LAUNCH_VIEW, 1.4)
	await lines(LAUNCH_ONE.slice(2, 3))
	close_box()
	alex.face("up")
	await wait(0.5)
	SoundManagerScript.fade_out_bgm(0.6)
	await map.screen_fails()
	await wait(0.7)
	look_at_point(SPEECH_VIEW, 1.4)
	var hall: ColorRect = map.spotlight(stage + Vector2(0, 6), 1.2)
	await wait(1.4)
	alex.face("down")
	await lines(LAUNCH_ONE.slice(3))
	close_box()
	await wait(1.2)
	await lines(LAUNCH_TWO.slice(0, -1))
	close_box()
	look_at_point(LAUNCH_VIEW, 1.4)
	await _scan_a_card(alex)
	map.show_answer(LAUNCH_POKEMON, LAUNCH_ANSWER[0], LAUNCH_ANSWER[1])
	await wait(6.5)
	await line(LAUNCH_TWO[-1])
	close_box()
	celebrate()
	await map.house_lights(hall, 0.8)
	await wait(2.5)
	await lines(LAUNCH_THREE)
	close_box()
	await fade_out()
	GameState.set_flag(BATTLE_KEY)
	GameState.progress.erase(RESULT_KEY)
	GameState.save_current_location(map.get_scene_path(), player.position)
	await fade_in(0.1)
	var other: String = DECKS.keys().filter(func(deck: String) -> bool: return deck != GameState.progress.get(DECK_KEY, "Echo"))[0]
	MapManager.start_forced_battle(CharacterSchedule.merge_constants({"name": ELLIE_MATCH}, "opponents", ELLIE_MATCH), {
		"result_key": RESULT_KEY, "deck": "Ellie's " + other, "no_time_advance": true,
		"first_win_text": "How did you DO that? In front of all these people!",
		"rematch_win_text": "How did you DO that? In front of all these people!",
		"loss_text": "I'm not even going to pretend to be calm about this!"})


## A card is held up in the light, and then it goes through the reader.
func _scan_a_card(who: CutsceneActor) -> void:
	var card := Sprite2D.new()
	card.texture = load(MapManager._get_card_image_path(LAUNCH_CARD))
	card.scale = Vector2.ONE * CARD_WIDTH / card.texture.get_width()
	card.z_index = map.SPOT_Z + 1
	card.modulate.a = 0.0
	map.add_child(card)
	card.global_position = who.global_position + Vector2(0, -16)
	var up := card.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	up.tween_property(card, "modulate:a", 1.0, 0.25)
	up.tween_property(card, "global_position:y", who.global_position.y - 42.0, 0.6)
	await up.finished
	await wait(1.3)
	var through := card.create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	through.tween_property(card, "global_position:x", who.global_position.x + 26.0, 0.35)
	through.tween_property(card, "global_position:x", who.global_position.x - 26.0, 0.45)
	through.parallel().tween_property(card, "modulate:a", 0.0, 0.2).set_delay(0.25)
	await through.finished
	card.queue_free()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select, 1.6)
	await wait(0.6)


func run_launch_after() -> void:
	friends_at({"Olly": ["Waiting_Olly"], "Ellie": ["Waiting_Ellie"], "Alexander": ["Waiting_Alexander"]})
	player.global_position = marker("Waiting_Player")
	var middle := marker("Waiting_Olly").lerp(marker("Waiting_Ellie"), 0.5)
	while MatchTransition.is_returning():
		await get_tree().process_frame
	await wait(BEAT * 2.0)
	all_face(middle)
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await line(LAUNCH_WON if GameState.progress.get(RESULT_KEY, "") == "won" else LAUNCH_LOST)
	await lines(LAUNCH_AFTER)
	close_box()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(SCAN_NOTICE)
	GameState.progress.erase(BATTLE_KEY)
	GoldDays.done("launch")
	await everyone_out(ORDER)
	finish()


# ============================================================
# THE OLD TOWN AND THE AQUARIUM
# ============================================================

func run_fever() -> void:
	take_over(ROCKETS)
	add_person(ROCKETS[0], marker("Rocket_1"))
	add_person(ROCKETS[1], marker("Rocket_2"))
	var stall := marker("Rocket_1").lerp(marker("Rocket_2"), 0.5)
	add_friend("Ellie", marker("Rocket_Stall") + Vector2(-26, 4), "up")
	add_friend("Olly", marker("Rocket_Stall") + Vector2(26, 4), "up")
	await come_to(marker("Rocket_Stall") + Vector2(0, 8), stall)
	await lines(FEVER)
	close_box()
	GoldDays.done("fever")
	await everyone_out(["Ellie", "Olly"])
	MapManager.respawn_cast()
	finish()


func run_aquarium() -> void:
	take_over(["Olly At The Aquarium"])
	var desk := marker("Rod_Desk")
	_cast[RODS] = _on_the_map(RODS)
	add_friend("Ellie", player.global_position).modulate.a = 0.0
	add_friend("Olly", player.global_position).modulate.a = 0.0
	await walk_party(desk + Vector2(0, 50))
	friend("Olly").face_position(desk)
	friend("Ellie").face_position(desk)
	player_face_position(desk)
	await lines(AQUARIUM)
	close_box()
	GoldDays.done("aquarium")
	await everyone_out(["Ellie", "Olly"])
	MapManager.respawn_cast()
	finish()


func run_bill() -> void:
	take_over([SLOWPOKE, "Alexander At The Lab"])
	friends_at({"Alexander": ["Alexander"], "Ellie": ["Ellie"], "Olly": ["Olly"]})
	var slow := add_person(SLOWPOKE, marker("Pod_2") + Vector2(0, 34))
	await come_to(marker("Player_Stop"), slow.global_position)
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await lines(BILL_HELLO)
	close_box()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_phone_connecting)
	await wait(1.0)
	await say({}, BILL_SCAN)
	close_box()
	await fade_out(0.25)
	slow.visible = false
	var bill := add_person(BILL, slow.global_position)
	await fade_in(0.25)
	await SpeechEmote.play(bill, "!")
	for who: String in ORDER:
		friend(who).face_position(bill.global_position)
	await lines(BILL_BACK)
	close_box()
	GameState.give_cards(",".join([BILL_CARD, BILL_CARD, BILL_CARD, BILL_CARD]))
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	MapManager.show_card_reveal(BILL_GIFT, [BILL_CARD], func(): line_advanced.emit(), true)
	await line_advanced
	close_box()
	await lines(BILL_BYE.slice(0, 3))
	close_box()
	GameState.set_flag("bill_himself_again")
	GoldDays.done("bill")
	await send_away(BILL, map.to_global(map.get_default_spawn()))
	await wait(1.2)
	await lines(BILL_BYE.slice(3))
	close_box()
	await everyone_out(["Ellie", "Olly"])
	MapManager.respawn_cast()
	finish()


# ============================================================
# THE RIDGE
# ============================================================

func run_clouds() -> void:
	friends_at({"Olly": ["Lookout_Olly"], "Ellie": ["Lookout_Ellie"], "Alexander": ["Lookout_Alexander"]})
	await come_to(marker("Lookout_Player"), marker("Lookout_Player") + Vector2(0, 200))
	for who: String in ORDER:
		friend(who).face("down")
	await lines(CLOUDS)
	close_box()
	GameState.set_flag(CLOUDS_FLAG)
	var cover := map.get_node_or_null("Clouds") as CanvasItem
	if cover != null:
		var tween := cover.create_tween()
		tween.tween_property(cover, "modulate:a", 0.0, 4.0)
		tween.tween_callback(cover.queue_free)
	await wait(3.0)
	var view := await _show_view()
	await wait(2.0)
	await lines(CLOUDS_VIEW)
	close_box()
	await wait(5.0)
	await _hide_view(view)
	await lines(CLOUDS_AFTER)
	close_box()
	GoldDays.done("clouds")
	await everyone_out(ORDER)
	MapManager.respawn_cast()
	finish()


## What they can see from the railing, over the whole screen.
func _show_view() -> Sprite2D:
	var camera: Camera2D = player.camera
	var screen := map.get_viewport_rect().size / camera.zoom
	var view := Sprite2D.new()
	view.texture = VIEW
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.scale = Vector2.ONE * maxf(screen.x / VIEW.get_width(), screen.y / VIEW.get_height())
	view.z_index = VIEW_Z
	view.modulate.a = 0.0
	map.add_child(view)
	view.global_position = camera.get_screen_center_position()
	var tween := view.create_tween()
	tween.tween_property(view, "modulate:a", 1.0, VIEW_FADE)
	await tween.finished
	return view


func _hide_view(view: Sprite2D) -> void:
	var tween := view.create_tween()
	tween.tween_property(view, "modulate:a", 0.0, VIEW_FADE)
	await tween.finished
	view.queue_free()


func run_giovanni() -> void:
	take_over([GIOVANNI, SILVER, "Giovanni On The Ridge", "Silver On The Ridge"])
	var table := marker("Card_Table")
	var gio := add_person(GIOVANNI, marker("Giovanni"))
	var silver := add_person(SILVER, marker("Silver"))
	gio.face_position(silver.global_position)
	silver.face_position(gio.global_position)
	await come_to(table + Vector2(0, 40), table)
	await lines(TABLE_ONE.slice(0, 3))
	gio.face_position(player.global_position)
	await lines(TABLE_ONE.slice(3))
	close_box()
	var alex := add_friend("Alexander", player.global_position + Vector2(90, 10), "left")
	await alex.glide_to(player.global_position + Vector2(26, 0), PARTY_SPEED)
	alex.face_position(gio.global_position)
	await lines(TABLE_TWO.slice(0, 3))
	close_box()
	alex.face("down")
	await wait(0.6)
	alex.face("right")
	await wait(0.6)
	await line(TABLE_TWO[3])
	alex.face_position(gio.global_position)
	await lines(TABLE_TWO.slice(4))
	close_box()
	GoldDays.done("giovanni")
	await everyone_out(["Alexander"])
	MapManager.respawn_cast()
	finish()


# ============================================================
# THE MINE, THE TUNNEL AND THE BOARD
# ============================================================

func run_mine() -> void:
	take_over([MINER])
	var ellie := add_friend("Ellie", marker("Pan_Ellie"), "down")
	var alex := add_friend("Alexander", marker("Pan_Ellie") + Vector2(-28, 6))
	alex.face_position(ellie.global_position)
	await come_to(marker("Pan_Player"), ellie.global_position)
	alex.face_position(player.global_position)
	await lines(MINE.slice(0, 5))
	close_box()
	var olly := add_friend("Olly", MapPath.find(map, marker("Pan_Olly"), marker("Old_Miner"))[0])
	await walk_person("Olly", marker("Pan_Olly"), RUN)
	ellie.face_position(olly.global_position)
	player_face_position(olly.global_position)
	await lines(MINE.slice(5))
	close_box()
	await SpeechEmote.play(ellie, "!")
	await lines(MINE_GOLD)
	close_box()
	var miner := add_person(MINER, player.global_position + Vector2(0, 40), "up")
	for person: String in ORDER:
		friend(person).face_position(miner.global_position)
	player_face_position(miner.global_position)
	await lines(MINE_MIRROR)
	close_box()
	GoldDays.done("mine")
	await everyone_out(ORDER + [MINER])
	MapManager.respawn_cast()
	finish()


func run_tunnel() -> void:
	for node in MapManager._opponents_container.get_children():
		node.visible = false
	friends_at({"Olly": ["Bench_Olly"], "Ellie": ["Bench_Ellie"], "Alexander": ["Bench_Alexander"]})
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await wait(0.5)
	await lines(TUNNEL)
	close_box()
	await fade_out()
	player.global_position = marker("Bench_Player")
	player_face("up")
	for who: String in ORDER:
		friend(who).face("up")
	var night := CanvasModulate.new()
	night.color = AFTER_CLOSING
	map.add_child(night)
	(map.get_node("LIGHTS") as Node2D).visible = false
	_only_lamp_fish(true)
	SoundManagerScript.fade_out_bgm(1.5)
	await fade_in()
	await wait(2.0)
	await lines(TUNNEL_DARK)
	close_box()
	await wait(1.8)
	await _something_big()
	await wait(1.6)
	await lines(TUNNEL_BIG)
	close_box()
	GoldDays.done("tunnel")
	await fade_out()
	night.queue_free()
	(map.get_node("LIGHTS") as Node2D).visible = true
	_only_lamp_fish(false)
	for who: String in ORDER:
		friend(who).visible = false
	SoundManagerScript.play_bgm(map.get_bgm_path())
	MapManager.respawn_cast()
	await fade_in()
	finish()


## The others have gone to sleep: only the ones that glow are about.
func _only_lamp_fish(on: bool) -> void:
	for node in map.get_children():
		if node is PokemonFishTank and not node.species in LAMP_FISH:
			node.visible = not on


## Something swims over the tunnel, head first and longer than the tunnel itself, and takes its time.
func _something_big() -> void:
	var tanks: Dictionary = map.TANKS
	var windows: Array[Rect2] = []
	for tank in ["Tank_1", "Tank_2"]:
		windows.append(Rect2(marker(tank) - tanks[tank][0] * 0.5, tanks[tank][0]).grow_individual(26, 4, 26, 4))
	var look := ShaderMaterial.new()
	look.shader = BIG_SHAPE_SHADER
	look.set_shader_parameter("upper", Vector2(windows[0].position.y, windows[0].end.y))
	look.set_shader_parameter("lower", Vector2(windows[1].position.y, windows[1].end.y))
	look.set_shader_parameter("sides", Vector2(windows[0].position.x, windows[0].end.x))
	var shape := Sprite2D.new()
	shape.name = "Big_Shape"
	shape.texture = BIG_SHAPE
	shape.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shape.material = look
	shape.scale = Vector2(BIG_LENGTH, BIG_HEIGHT) / BIG_SHAPE.get_size()
	shape.z_index = BIG_Z
	map.add_child(shape)
	shape.global_position = Vector2(windows[0].position.x - BIG_LENGTH * 0.5, windows[0].position.lerp(windows[1].end, 0.5).y)
	var swim := shape.create_tween()
	swim.tween_property(shape, "global_position:x", windows[0].end.x + BIG_LENGTH * 0.5, BIG_TIME)
	await swim.finished
	shape.queue_free()


func run_announce() -> void:
	take_over(ROCKETS)
	add_person(ROCKETS[0], marker("Rocket_1"))
	add_person(ROCKETS[1], marker("Rocket_2"))
	var stall := marker("Rocket_Stall")
	friends_at({"Ellie": ["Rocket_Stall", Vector2(-28, 10)], "Olly": ["Rocket_Stall", Vector2(28, 10)], "Alexander": ["Rocket_Stall", Vector2(54, 16)]})
	await come_to(stall + Vector2(0, 26), stall)
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await lines(ANNOUNCE.slice(0, 3))
	for who: String in ORDER:
		friend(who).face("up")
	await lines(ANNOUNCE.slice(3, 6))
	close_box()
	var gio := add_person(GIOVANNI, stall + Vector2(-140, 20), "right")
	await gio.glide_to(stall + Vector2(-56, 14), PARTY_SPEED)
	gio.face("up")
	await lines(ANNOUNCE.slice(6, 10))
	close_box()
	await send_away(GIOVANNI, stall + Vector2(-240, 20), PARTY_SPEED, 160.0)
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await line(ANNOUNCE[10])
	close_box()
	GoldDays.done("announce")
	await everyone_out(ORDER + ROCKETS)
	MapManager.respawn_cast()
	finish()


# ============================================================
# AFTERWARDS
# ============================================================

func run_sunset() -> void:
	take_over(["Giovanni On The Ridge", "Silver On The Ridge"])
	friends_at({"Olly": ["Lookout_Olly"], "Ellie": ["Lookout_Ellie"], "Alexander": ["Lookout_Alexander"]})
	await come_to(marker("Lookout_Player"), marker("Lookout_Player") + Vector2(0, 200))
	friend("Alexander").face_position(player.global_position)
	await line(SUNSET[0])
	close_box()
	var gio := add_person(GIOVANNI, player.global_position + Vector2(0, -150))
	await gio.glide_to(player.global_position + Vector2(0, -44), PARTY_SPEED)
	all_face(gio.global_position)
	await lines(SUNSET.slice(1))
	friend("Alexander").face_position(player.global_position)
	player_face_position(friend("Alexander").global_position)
	await lines(SUNSET_YES if await ask(speaker("Alexander"), SUNSET_ASK) else SUNSET_NO)
	await lines(SUNSET_END.slice(0, 2))
	all_face(gio.global_position)
	await lines(SUNSET_END.slice(2))
	close_box()
	GoldDays.done("sunset")
	await everyone_out(ORDER + [GIOVANNI])
	MapManager.respawn_cast()
	finish()


func run_party() -> void:
	take_over(["Mum", "Dad", "Ellie At The Hotel", "Olly At The Hotel", "Alexander At The Hotel"])
	var door := player.global_position
	await sit_down("Breakfast")
	var middle := marker("Breakfast_Player").lerp(marker("Breakfast_Alexander"), 0.5)
	add_person("Mum", middle + Vector2(-16, -52))
	add_person("Dad", middle + Vector2(16, -52))
	celebrate()
	await lines(PARTY)
	close_box()
	SoundManagerScript.fade_out_bgm(2.0)
	await fade_out(1.2)
	var van := RemovalVan.new()
	van.set_up(map)
	await fade_in(1.6)
	await van.play()
	await fade_out(1.6)
	van.queue_free()
	player.camera.make_current()
	map.refresh_time_visuals()
	await title_card(THE_END, THE_END_SIZE)
	GoldDays.done("party")
	GameState.set_flag("chapter_two_and_a_half_complete")
	for who: String in ORDER + ["Mum", "Dad"]:
		friend(who).visible = false
	player.global_position = door
	SoundManagerScript.play_bgm(map.get_bgm_path())
	await fade_in()
	MapManager.respawn_cast()
	finish()
