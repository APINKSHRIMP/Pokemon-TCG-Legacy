class_name GoldDaysCutscene
extends PartyCutscene
## The friends' days in Goldridge (GoldDays.SCENES): the arrival, the launch of the e-Cards, getting Bill back, the
## mine, the aquarium at night, and what comes after the Championship.

const BILL := "Bill"
const SLOWPOKE := "Bill The Slowpoke"
const MINER := "Old Miner Jebediah"
const FISH := "Head Of Fish Montague"
const INNKEEPER := "Innkeeper Theodora"
const PRESIDENT := "Silph President"
const GIOVANNI := "Giovanni"
const SILVER := "Silver"
const DECK_KEY := "gold_starter_deck"
const DECKS := {"Echo": "ecard1", "Electric Garden": "ecard1"}
const THEME_DECK := "res://NPC_and_Opponent_Data/Theme_Decks/Expedition/%s.json"
const BOX := "res://Image_Assets/Theme_Decks/%s_%s.png"
const BILL_CARD := "ecard1-137"
const VIEW := preload("res://Image_Assets/Backgrounds_And_Borders/Lookout_View.webp")
const VIEW_Z := 950
const LADDER := Vector2(358, 80)
const VIEW_FADE := 1.2
const RUN := 150.0

const ARRIVE := [
	["Alexander", "You came! All of you! I've been stood here since nine. I've got biscuits. I had more biscuits."],
	["Olly", "Look at this place! It's a whole town going up a hill! Who builds a town going UP?"],
	["Alexander", "They were following the gold. It kept getting higher. Then it ran out, and they were all just stood up here."],
	["Ellie", "And they STAYED?"],
	["Alexander", "Wait until you see why. Come on. We're getting the cable car."],
]
const HAMISH := "Cable Operator Hamish"
## Where they wait and where Hamish stands, from the cabin's doorstep.
const CABLE_QUEUE := {"": Vector2(0, 112), "Olly": Vector2(-13, 62), "Ellie": Vector2(13, 65), "Alexander": Vector2(0, 88)}
const HAMISH_MEETS := Vector2(38, 52)
const HAMISH_WAITS := Vector2(30, 32)
const CABLE_HELLO := [
	[HAMISH, "Good [TIME]! Is it the four of you? It takes four. It took five once, but one of them was a dog."],
	["Olly", "Is it safe?"],
	[HAMISH, "It's been going up and down for 60 years. It's never once gone sideways."],
]
const CABLE_BOARD := [HAMISH, "In you get, one at a time. Mind the step. There isn't one, but people like to be told."]
const CABLE_AFTER := [HAMISH, "There we are. From now on you just walk in and it goes. No ticket, no button. I'm mostly here for the hat."]
const CABLE_CLIMB := [
	["Olly", "It's swinging. Is it meant to swing?"],
	["Alexander", "That's the wind."],
	["Olly", "And the creaking?"],
	["Alexander", "That's also the wind."],
	["Ellie", "There isn't any wind."],
]
const RIDGE := ["Alexander", "I wanted you to see this first, before anything else. Mind the edge. There's an edge."]
const RIDGE_VIEW := [
	["Ellie", "...Oh."],
	["Alexander", "There's the bridge. There's Port Silver. That's the hotel, [NAME]. That's your mum's washing."],
	["Olly", "And that's home, right at the back. That little bit. You can see the harbour."],
	["Ellie", "It looks so small. We came all that way."],
	["Ellie", "Nobody say anything for a minute."],
]
const RIDGE_AFTER := [
	["Olly", "I'm hungry."],
	["Ellie", "That was eleven seconds."],
	["Alexander", "That's the arena, up here with us. It's tomorrow night. I'm trying not to look at it."],
	["Alexander", "We're staying at the Gold Pan, down in the old town. There's something I want to show you when we get there."],
	["Olly", "Is it food?"],
	["Alexander", "It's next to food."],
]
const INN := [
	[INNKEEPER, "Good [TIME]! Party of four? That's one room, two sets of bunks and a proper bed for whoever wins the argument. It's up the ladder."],
	["Olly", "Bagsy top!"],
	["Ellie", "You can't bagsy top, you fell out of the bottom one in Port Silver."],
	["Alexander", "Where's Bill? He said he'd be here by now. He was so excited, he said he'd found a much quicker way than the train."],
	["Olly", "He'll be fine, mate. How lost can you get?"],
]
const INN_NOTICE := "While in Goldridge, you can sleep in the bunk room at the Gold Pan. It's up the ladder."
const READER := [
	["Alexander", "Right. This is it. This is what I've been doing."],
	["", "Alexander puts a little grey box on the table. He moves the ketchup so that the box is in the middle."],
	["Ellie", "It's a box."],
	["Alexander", "It's a reader. See the strip down the side of this card? Every e-Card has one, and no two are the same. Put it through, [NAME]."],
	["", "The reader hums. It thinks. It goes \"ping\"."],
	["", "\"PIDGEY. REGISTERED TO [NAME].\""],
	["Alexander", "And that's it. It's yours. It's yours if you drop it, and it's yours if somebody picks it up. Nobody else can ever play a match with it."],
	["Olly", "What if somebody nicks it?"],
	["Alexander", "Then they've nicked a picture of a Pidgey."],
	["Ellie", "...This is about the bag, isn't it?"],
	["Alexander", "I made a lot of diagrams when that bag went. None of them helped. This would've helped."],
	["Olly", "That's the best box I've ever seen, mate."],
	["Ellie", "And you're telling everybody about it tomorrow night? In front of PEOPLE?"],
	["Alexander", "Me? No! Bill's doing the speech. He's written 900 words. I'm just stood at the side. I just built it."],
	["Alexander", "You can't play up here without e-Cards, so you two can have the first ones out of the box. One each. You pick, [NAME]."],
]
const SURE := "%s? It suits you. Are you sure?"
const GOT_DECK := "You received the %s deck!"
const READER_AFTER := [
	["Ellie", "Then I'll have the other one! It's MINE. It is, look, it says so! \"REGISTERED TO ELLIE\"! I'm going to learn all of their names."],
	["Olly", "What do I get?"],
	["Alexander", "There's a mug."],
	["Olly", "[!] There's a MUG?!"],
	["Alexander", "I'm in a room with all three of you tonight. I hope nobody snores."],
	["Ellie", "He snores."],
	["Olly", "I breathe with confidence."],
]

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
	["Alexander", "Oh no. The Uplink. He's put HIMSELF in the Uplink."],
	["Ellie", "The one on [NAME]'s phone?! You said it was only for Pokémon!"],
	["Alexander", "It IS only for Pokémon! Nobody's EVER meant to put a person in it! He's told me about forty times. He's written it on the lid."],
	["Olly", "He's done alright, though. He's just a bit pink."],
	["Alexander", "He's been so lucky. It didn't know what he was, so it looked for the closest match. It could have been so much worse than this."],
	[SLOWPOKE, "...der."],
	["Olly", "Morning, Bill! Sausage?"],
	["Alexander", "He's got 900 words to say TONIGHT! At this speed that's... he'll finish on Sunday!"],
	["Ellie", "Then somebody else will have to do it. Somebody who knows all about it."],
	["Alexander", "Yes! Good! Who?"],
	["Olly", "..."],
	["Ellie", "..."],
	["Alexander", "...No."],
	["Ellie", "Go upstairs and practise. [NAME] can be the audience."],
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
	[PRESIDENT, "Good evening! I'm the president of Silph Co, and we've come all the way from Kanto for this. Here's the man who built it. ALEXANDER!"],
	["Olly", "WOOO! GO ON, MATE!"],
	["Alexander", "Hello. Thank you. Good evening. If you look at the big screen behind me, you'll see the first..."],
	["Alexander", "...You'd have seen the first of 64 slides."],
	["Ellie", "Oh no. He's got nothing. He's just got cards."],
]
const LAUNCH_THIEF := [
	["Alexander", "...Right. Forget the slides. Is there anybody here who'd like to steal something?"],
	["Olly", "Me! I'll do it! What are we stealing?"],
]
const LAUNCH_STEAL := [
	["Alexander", "This is my Cubone. It's my favourite card. Take it off me."],
	["", "Olly takes the card. He says sorry."],
	["Alexander", "Don't say sorry, you're a thief. Now try and play it."],
]
const LAUNCH_TWO := [
	["Olly", "[!] It won't have it! It KNOWS!"],
	["Alexander", "On the way to Port Silver, somebody picked up the wrong bag. My friends lost every card they had. They got them back. Hardly anybody does. I looked it up."],
	["Alexander", "So that's what it does. That's all it does. It knows whose they are."],
	["Ellie", "I'm not crying. YOU'RE crying. The Slowpoke's crying."],
]
const LAUNCH_CARD := "ecard1-103"
const LAUNCH_POKEMON := preload("res://Image_Assets/Pokemon_Sprites/Field_Guide_Sprites/104_Cubone.webp")
const LAUNCH_ANSWER := ["CUBONE", "REGISTERED TO ALEXANDER\nNOT YOURS, SORRY"]
const LAUNCH_VIEW := Vector2(392, 236)
const SPEECH_VIEW := Vector2(392, 350)
const CARD_WIDTH := 26.0
const LAUNCH_THREE := [PRESIDENT, "Well! I think we'd all like one of those! The readers are ON! Thank you, and mind the step!"]
const LAUNCH_AFTER := [
	["Alexander", "I did it. I did a speech. I don't remember any of it. Was I wearing trousers?"],
	["Olly", "You were brilliant, mate. Three people have asked me how I got into stealing."],
	["Ellie", "They've switched all the readers on! You can sign up for E-Points with Xenia, right outside the doors, and the card shop's open tomorrow!"],
	["Olly", "There was a man at the door giving these out. I got you one. I got me one. I got me two."],
	["Alexander", "And tomorrow I'll start on getting Bill back. I just need a couple of days with his notes. He's got a rosette. He won it at the inn, and he won't take it off."],
]

const LAUNCH_COIN := "Deoxys Red"
const LAUNCH_NOTICE := "You received the red Deoxys coin!"
const AQUARIUM := [
	["Olly", "Look at them. Look at them ALL. You could just stand here. All day. They'd just go past."],
	["Ellie", "He hasn't blinked since we came in."],
	[FISH, "Don't tap the glass, please. Don't wave at the glass either. They wave back, and then we're here all day."],
	["Olly", "That Qwilfish has got a sore fin. The left one. He's only turning one way."],
	[FISH, "...He IS only turning one way. I've been looking at him all week. I thought he liked it."],
	[FISH, "You wouldn't, as it happens, be looking for a job? Just while you're here?"],
	["Olly", "[!]"],
	["Ellie", "Oh, he's gone. He's gone, [NAME]. We've lost him. Come on, they've got Aquapolis packs at the desk."],
]
const BILL_HELLO := [
	["Alexander", "Right. I've read every one of his notes. Forty of them are about soup. This one isn't."],
	["Alexander", "\"IF I EVER GET STUCK AS SOMETHING, SEND ME THROUGH AGAIN AND TELL IT MY NAME. DON'T WORRY. I KNOW THE RISKS, AND THEY'RE MINE.\" There's a drawing of him waving."],
	["Ellie", "Is it safe?"],
	["Alexander", "Going in is. He's a Slowpoke, and it's good with Slowpoke. It's the coming out. So I'm asking him, not you. Bill? Are you sure?"],
	[SLOWPOKE, "...yes..."],
	["Olly", "That was quick, for him."],
	["Alexander", "Get your phone out then, [NAME]. Open the Uplink, and send him in."],
]
const BILL_IN := "Slowpoke has been sent to the Uplink."
const BILL_NAME := "\"NAME?\" Alexander types it in for you. B. I. L. L. He checks it twice."
const BILL_BACK := [
	[BILL, "...and in conclusion, thank you all for coming!"],
	["Olly", "Welcome back, mate."],
	[BILL, "[!] Was that it? Did I do it? How did it go?"],
	["Alexander", "It was DAYS ago, Bill. I did it."],
	[BILL, "YOU did? Did you do the bit about the soup?"],
	["Alexander", "There was a bit about soup?"],
	[BILL, "It was MOSTLY soup!"],
	["Ellie", "You got in the UPLINK! You told US that nobody's allowed in the Uplink!"],
	[BILL, "And nobody is! Not you, not him, not one finger! It's for Pokémon. It takes you apart, and it only really knows how to put THEM back together."],
	[BILL, "I've been doing this for fifteen years. I know exactly what can go wrong, so I only ever risk me. Turning into a Slowpoke is the GOOD one."],
	["Olly", "What's the bad one?"],
	[BILL, "Every atom in your body explodes."],
	["Olly", "..."],
	["Alexander", "And you did that to save on a TRAIN TICKET?!"],
	[BILL, "They've gone up AGAIN, Alexander."],
	["Ellie", "What was it like, though? Being a Slowpoke?"],
	[BILL, "Lovely. I had one thought, and I've still got most of it."],
	[BILL, "Here, [NAME], have these. They named a card after me. I turned up to fix something, and they thought I was joking."],
]
const BILL_GIFT := "You received 4 copies of Bill's Maintenance!"
const BILL_BYE := [
	[BILL, "Right, I'd better be off. Can I keep the rosette?"],
	["Alexander", "You earned it. Get the TRAIN, Bill. It's got seats. You come out the same shape."],
	[BILL, "The train. Got it."],
	["Olly", "...He's gone up the ladder."],
	["Alexander", "That's the bunk room."],
	["Alexander", "He'll be fine."],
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
	[GIOVANNI, "On the contrary. My son put one of my cards in his deck this morning."],
	[SILVER, "It was on the floor."],
	[GIOVANNI, "It was in my pocket. And your machine said \"NOT YOURS, SORRY\", out loud, in front of a man with an ice cream."],
	[SILVER, "...It's clever. It's really annoying, but it's clever."],
	[GIOVANNI, "Ten years ago I'd have had that machine dropped in the sea. Now I find I'd quite like to own it."],
	["Alexander", "Own it?"],
	[GIOVANNI, "Hm? Nothing. Carry on. It's very good work, Alexander."],
	[SILVER, "It's STILL your go."],
	["Alexander", "...He knew my name. I'm going to go and sit down. Oh! The last set's in the shop today. Skyridge. I named it after the view."],
]
const MINE := [
	["Ellie", "Shh. I'm sieving."],
	["Alexander", "She's been here since they opened. She's bought the hat."],
	["Ellie", "It's a professional hat. Scoop. Shake. Scoop. You've got to respect the gravel."],
	["Alexander", "Have you found anything?"],
	["Ellie", "A button, and a smaller button."],
	["Olly", "I've brought sandwiches! Mind out, it's a bit bumpy down... whoops."],
	["Ellie", "You've dropped your sandwich in my GRAVEL!"],
	["Olly", "It's alright, I can see it, it's just by this... huh. It's shiny."],
]
const MINE_GOLD := [
	["Alexander", "[!] Is that..."],
	["Ellie", "HOURS. I've been doing this for HOURS, and you did it with CHEESE."],
	["Olly", "It's for you, El. You did all the shaking."],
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
const TUNNEL_NIGHT := [
	["Olly", "Night, Lanturn. Night, Chinchou. Night, other Chinchou."],
	["Ellie", "...Night, Mantine."],
	["Alexander", "Do I say it to all of them, or is one enough?"],
	["Ellie", "Pass the chips."],
]
const LAMP_FISH := ["170_Chinchou", "171_Lanturn"]
const AFTER_CLOSING := Color(0.24, 0.32, 0.56)
const ANNOUNCE := [
	["Ellie", "[NAME]! It's up! It's on the board! The e-CARD CHAMPIONSHIP! 64 players, and only ONE of them wins!"],
	["Olly", "That's 63 people going home sad. I don't like those numbers."],
	["Alexander", "You need 600 E-Points to get in. All three of us have done it. I don't know how you're doing, but Xenia does. She's outside the arena."],
	["Ellie", "If it's you and me in the final, [NAME], I'm not going easy on you. I'm going to be SO nice about it, but I'm not going easy."],
	["Alexander", "The readers have never done 64 people in one go. I've brought spare batteries. I've brought spare spare batteries."],
	["Olly", "Your mum's entered as well, [NAME]. Your dad put her name down. She thinks it's bingo."],
]
const SUNSET := [
	["Alexander", "You WON it. All six. I keep checking the reader. It just says your name."],
	[GIOVANNI, "Good [TIME]. I shan't keep you. Alexander, a question."],
	[GIOVANNI, "What would you make, if nobody ever told you no?"],
	["Alexander", "...Bigger ones."],
	[GIOVANNI, "Bigger cards?"],
	["Alexander", "Bigger Pokémon. On the cards. Ones that count for two. With the numbers so big that they don't fit in the corner."],
	[GIOVANNI, "I bought Silph Co on Tuesday. It came with a desk. I would like you to sit at it and make them for me."],
	["Alexander", "Silph Co's in Saffron City."],
	[GIOVANNI, "It is. There's an aeroplane. Take your time."],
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
	["Alexander", "It's a really long way, though. It's a whole different bit of the map."],
	["Ellie", "Then we'll ring you up every single day. You'll get sick of us."],
	["Alexander", "...I won't."],
	["Alexander", "Yes, please. Sir. Yes. When do I start?"],
	[GIOVANNI, "Monday. I'm told that the canteen's very good."],
	["Olly", "[!] There's a CANTEEN?"],
	["Ellie", "Party! Party at your mum and dad's, [NAME]! In Port Silver! Last one on the train buys the crisps!"],
]
const PARTY := [
	["Ellie", "TO THE CHAMPION! And to Alexander, who's got a proper job! And to Olly, who's got a bucket!"],
	["Olly", "Deputy Head of Crabs. They're keeping it open for me."],
	["Mum", "I got through to the second round, you know. I had a lovely time. I still don't know what an Active is."],
	["Dad", "I turned the banner round and wrote on the back. It was perfectly good fabric."],
	["Alexander", "My plane's in the morning. I've packed. I've unpacked. I've packed again, but with a list."],
	["Olly", "I got you something for the desk. It's a crab. It isn't a real crab."],
	["Alexander", "...I've never lived anywhere that wasn't round the corner from all of you."],
	["Ellie", "It's only Kanto! We'll come and bother you. We'll bring sandwiches."],
	["Alexander", "...Good."],
]
const GOODBYE_ONE := [
	["Alexander", "Right. That's everything. I've got my ticket, my other ticket and the crab."],
	["Mum", "Ring us when you land, love. And when you get there. And when you've had your tea."],
	["Ellie", "Come HERE. All of you. Everybody in."],
	["Alexander", "I'm going to miss the plane."],
	["Ellie", "Ten more seconds."],
]
const GOODBYE_TWO := [
	["Alexander", "Bye, then. ...I don't really know how to do this bit."],
	["Olly", "You just walk out of the door, mate."],
	["Alexander", "Walk out of the door. Right. I can do that."],
]
const GOODBYE_THREE := [
	["Olly", "...Give it a second."],
	["Alexander", "I've left my coat."],
	["Ellie", "It's on you."],
	["Alexander", "So it is. Bye!"],
]
const THE_END := "End of chapter 2.5"
const THE_END_SIZE := 72


static func start(map_scene: Node2D, id: String) -> void:
	var cs := GoldDaysCutscene.new()
	cs.install(map_scene)
	cs.call("run_" + id)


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
	var alex := friend("Alexander")
	_cast.erase("Alexander")
	var there := marker("Welcome")
	alex.global_position = there
	alex.modulate.a = 1.0
	alex.face_position(player.global_position)
	await wait(0.6)
	await walk_party(MapPath.trimmed(player.global_position, MapPath.find(map, player.global_position, there), 40.0)[-1])
	await gather(there)
	_cast["Alexander"] = alex
	alex.face_position(player.global_position)
	await lines(ARRIVE)
	close_box()
	GoldDays.done("arrive")
	await run_cable()


## Everybody's first ride: Hamish sees them in one by one, and the cabin goes up the rope with all four of them in it.
func run_cable() -> void:
	await fade_out()
	var car := map.get_node("Cable_Car")
	var step: Vector2 = car.doorstep()
	take_over([HAMISH])
	add_person(HAMISH, marker("Cable_Operator"))
	player.global_position = step + CABLE_QUEUE[""]
	player_face("up")
	for who: String in ORDER:
		if friend(who) == null:
			add_friend(who, step)
		friend(who).global_position = step + CABLE_QUEUE[who]
		friend(who).modulate.a = 1.0
		friend(who).face("up")
	await fade_in()
	await walk_person(HAMISH, step + HAMISH_MEETS)
	friend(HAMISH).face_position(player.global_position)
	await lines(CABLE_HELLO)
	close_box()
	await walk_person(HAMISH, step + HAMISH_WAITS)
	friend(HAMISH).face("down")
	await line(CABLE_BOARD)
	close_box()
	for who: String in ["Olly", "Ellie", "Alexander"]:
		_get_in(who, step)
		await wait(0.55)
	await nobody_busy()
	await player_walk_to(step)
	for follower: CanvasItem in get_tree().get_nodes_in_group(PokemonFollower.GROUP):
		_vanish(follower)
	await _vanish(player)
	friend(HAMISH).face("left")
	await line(CABLE_AFTER)
	close_box()
	await car.shut_doors()
	car.depart()
	await wait(0.6)
	friend(HAMISH).face("up")
	_follow(car.send_out())
	await wait(2.2)
	await lines(CABLE_CLIMB)
	close_box()
	await wait(BEAT)
	GoldDays.done("cable")
	finish(true)
	Goldridge.ride(Goldridge.RIDGE)


func _get_in(who: String, step: Vector2) -> void:
	_busy += 1
	var actor := friend(who)
	await actor.glide_path([Vector2(step.x, actor.global_position.y), step], PARTY_SPEED)
	await _vanish(actor)
	_busy -= 1


func _vanish(who: CanvasItem) -> void:
	var tween := who.create_tween()
	tween.tween_property(who, "modulate:a", 0.0, 0.2)
	await tween.finished


## The view goes along with `cabin` for as long as the map is there.
func _follow(cabin: Node2D) -> void:
	var view: Camera2D = player.camera
	var share := 0.0
	while is_instance_valid(cabin) and cabin.is_inside_tree() and is_inside_tree():
		share = move_toward(share, 1.0, get_process_delta_time() / 1.2)
		var there: Vector2 = player.camera_middle(cabin.global_position + Vector2(0.0, 40.0))
		view.offset = (there - player.camera_middle(player.global_position)) * smoothstep(0.0, 1.0, share)
		await get_tree().process_frame


func run_ridge() -> void:
	behind_the_door()
	await wait(0.6)
	await walk_party(marker("Lookout_Player"))
	await gather(marker("Lookout_Player") + Vector2(0, 200))
	await line(RIDGE)
	close_box()
	player_face("down")
	for who: String in ORDER:
		friend(who).face("down")
	var view := await _show_view()
	await wait(2.0)
	await lines(RIDGE_VIEW)
	close_box()
	await wait(5.0)
	await _hide_view(view)
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await lines(RIDGE_AFTER)
	close_box()
	GoldDays.done("ridge")
	await everyone_out(ORDER)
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


func run_inn() -> void:
	behind_the_door()
	var door := player.global_position
	var keeper := marker("Innkeeper")
	await walk_party(keeper + Vector2(0, 46))
	await gather(keeper)
	_cast[INNKEEPER] = _on_the_map(INNKEEPER)
	await lines(INN)
	close_box()
	await sit_down("Table")
	await lines(READER)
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
	await lines(READER_AFTER)
	close_box()
	await notice(INN_NOTICE)
	GoldDays.done("inn")
	await _leave_the_table(door)
	finish()


## Up from the table behind a fade: the others are gone and the player stands at `spot`.
func _leave_the_table(spot: Vector2) -> void:
	await fade_out()
	for who: String in ORDER:
		friend(who).visible = false
	player.global_position = spot
	player_face("up")
	await fade_in()
	MapManager.respawn_cast()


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
	await _leave_the_table(door)
	finish()


func run_practice() -> void:
	friends_at({"Alexander": ["Alexander"]})
	var bill := add_person(SLOWPOKE, marker("Bill"))
	var alex := friend("Alexander")
	await come_to(alex.global_position + Vector2(-8, 34), alex.global_position)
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
	await lines(LAUNCH_THIEF)
	close_box()
	var olly := friend("Olly")
	await olly.glide_path([olly.global_position + Vector2(0, 30), stage + Vector2(26, 30), stage + Vector2(26, 2)], PARTY_SPEED)
	olly.face("left")
	alex.face("right")
	await lines(LAUNCH_STEAL)
	close_box()
	look_at_point(LAUNCH_VIEW, 1.4)
	await _scan_a_card(olly)
	map.show_answer(LAUNCH_POKEMON, LAUNCH_ANSWER[0], LAUNCH_ANSWER[1])
	await wait(5.0)
	await line(LAUNCH_TWO[0])
	alex.face("down")
	await lines(LAUNCH_TWO.slice(1))
	close_box()
	celebrate()
	await map.house_lights(hall, 0.8)
	await wait(2.5)
	await line(LAUNCH_THREE)
	close_box()
	await _after_the_launch()


func _after_the_launch() -> void:
	await fade_out()
	map.clear_screen()
	for who: String in [PRESIDENT, SLOWPOKE]:
		friend(who).visible = false
	for who: String in ORDER:
		friend(who).global_position = marker("Waiting_" + who)
		friend(who).face_position(player.global_position)
	player_face_position(marker("Waiting_Olly").lerp(marker("Waiting_Ellie"), 0.5))
	look_at_point(player.global_position, 0.01)
	SoundManagerScript.play_bgm(map.get_bgm_path())
	await fade_in()
	await lines(LAUNCH_AFTER)
	close_box()
	GameState.add_coin_to_collection(LAUNCH_COIN)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(LAUNCH_NOTICE)
	GoldDays.done("launch")
	await everyone_out(ORDER)
	finish()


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


# ============================================================
# THE OLD TOWN AND THE AQUARIUM
# ============================================================

func run_aquarium() -> void:
	take_over(["Olly At The Aquarium"])
	var desk := marker("Rod_Desk")
	_cast[FISH] = _on_the_map(FISH)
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
	take_over([SLOWPOKE, "Olly At The Inn", "Ellie At The Inn", "Alexander At The Inn"])
	var slow := add_person(SLOWPOKE, marker("By_The_Fire"))
	var spot := slow.global_position
	friends_at({"Alexander": ["By_The_Fire", Vector2(-34, 26)], "Ellie": ["By_The_Fire", Vector2(30, 24)],
			"Olly": ["By_The_Fire", Vector2(48, 44)]}, spot)
	await come_to(spot + Vector2(0, 48), spot)
	await lines(BILL_HELLO)
	close_box()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_phone_connecting)
	await wait(0.6)
	var going := slow.create_tween()
	going.tween_property(slow, "modulate:a", 0.0, 0.7)
	await going.finished
	slow.visible = false
	await line(["", BILL_IN])
	await line(["", BILL_NAME])
	close_box()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_phone_connecting)
	await wait(1.4)
	await fade_out(0.25)
	var bill := add_person(BILL, spot)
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
	await send_away(BILL, LADDER)
	await wait(1.2)
	await lines(BILL_BYE.slice(3))
	close_box()
	await everyone_out(["Ellie", "Olly"])
	MapManager.respawn_cast()
	finish()


# ============================================================
# THE RIDGE
# ============================================================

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
	await lines(TABLE_TWO.slice(0, 5))
	alex.face_position(silver.global_position)
	await line(TABLE_TWO[5])
	alex.face_position(gio.global_position)
	await lines(TABLE_TWO.slice(6, 9))
	alex.face_position(player.global_position)
	player_face_position(alex.global_position)
	await line(TABLE_TWO[9])
	close_box()
	GoldDays.done("giovanni")
	await everyone_out(["Alexander"])
	MapManager.respawn_cast()
	finish()


# ============================================================
# THE MINE, THE BIG TANK AND THE BOARD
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
	await wait(3.0)
	await lines(TUNNEL_NIGHT)
	close_box()
	await wait(1.6)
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


func run_announce() -> void:
	var board := marker("Notice_Board")
	friends_at({"Ellie": ["Notice_Board", Vector2(-28, 10)], "Olly": ["Notice_Board", Vector2(28, 10)], "Alexander": ["Notice_Board", Vector2(54, 16)]})
	await come_to(board + Vector2(0, 26), board)
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await lines(ANNOUNCE)
	close_box()
	GoldDays.done("announce")
	await everyone_out(ORDER)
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
	await lines(SUNSET_END.slice(0, 5))
	all_face(gio.global_position)
	await lines(SUNSET_END.slice(5, 7))
	await lines(SUNSET_END.slice(7))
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
	await fade_out(1.2)
	if not GameState.is_night_time():
		GameState.advance_time("Night")
	GameState.sleep_until_next_day()
	map.refresh_time_visuals()
	await _see_him_off(door)
	SoundManagerScript.fade_out_bgm(2.0)
	await fade_out(1.6)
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


## The next morning, by the hotel's front door: the plane.
func _see_him_off(door: Vector2) -> void:
	var stand := door + Vector2(0, -74)
	player.global_position = stand
	var spots := {"Alexander": Vector2(0, 34), "Ellie": Vector2(-26, 0), "Olly": Vector2(26, 0), "Mum": Vector2(-14, -28), "Dad": Vector2(14, -28)}
	var alex := friend("Alexander")
	for who: String in spots:
		friend(who).global_position = stand + spots[who]
		friend(who).face("up" if who == "Alexander" else "down")
	player_face("down")
	await fade_in(1.2)
	await lines(GOODBYE_ONE.slice(0, 3))
	close_box()
	for who: String in ["Ellie", "Olly"]:
		friend(who).glide_to(alex.global_position + Vector2(-13 if who == "Ellie" else 13, -4), PARTY_SPEED)
	await wait(0.8)
	await lines(GOODBYE_ONE.slice(3))
	await lines(GOODBYE_TWO)
	close_box()
	await send_away("Alexander", door)
	await wait(1.4)
	await line(GOODBYE_THREE[0])
	close_box()
	alex.visible = true
	alex.modulate.a = 1.0
	await alex.glide_to(door + Vector2(0, -14), PARTY_SPEED)
	await lines(GOODBYE_THREE.slice(1))
	close_box()
	await send_away("Alexander", door)
	await wait(2.0)
